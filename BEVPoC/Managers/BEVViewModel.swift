import SwiftUI
import Combine
import ARKit
import simd

class BEVViewModel: ObservableObject {
    // Input from the CameraManager
    let cameraManager = CameraManager.shared
    private var cancellables = Set<AnyCancellable>()

    // Input from the ObjectDetectionManager
    private let objectDetectionManager = ObjectDetectionManager.shared

    // Output for the Views
    @Published var latestFrame: ARFrame? // The most recent frame from ARKit
    @Published var objectDetections: [DetectionResult] = [] // The 2D results from YOLO

    private var isProcessingFrame = false
    private let frameProcessingQueue = DispatchQueue(label: "com.bev.frameProcessingQueue", qos: .userInitiated)

    init() {
        setupSubscriptions()
    }

    private func setupSubscriptions() {
        cameraManager.framePublisher
            // Process frames at a max rate of 10fps to avoid overwhelming the system.
            .throttle(for: .milliseconds(100), scheduler: RunLoop.main, latest: true)
            .sink { [weak self] frame in
                guard let self = self, !self.isProcessingFrame else { return }
                
                self.isProcessingFrame = true
                self.frameProcessingQueue.async {
                    self.processFrame(frame)
                }
            }
            .store(in: &cancellables)
    }

    private func processFrame(_ frame: ARFrame) {
        // 1. Hold onto the latest frame
        DispatchQueue.main.async {
            self.latestFrame = frame
        }
        
        // 2. Run object detection on the frame's image
        objectDetectionManager.detectObjects(in: frame.capturedImage) { detections in
            // 3. Publish the 2D detection results
            DispatchQueue.main.async {
                self.objectDetections = detections
                self.isProcessingFrame = false
            }
        }
    }
    
    func startCamera() {
        cameraManager.startSession()
    }

    func stopCamera() {
        cameraManager.stopSession()
    }
    
    /// Updates a specific detection result with its calculated 3D world position.
    /// This method is called from the BEVView coordinator after a successful raycast.
    func updateWorldPosition(for detectionID: UUID, position: simd_float3) {
        // This operation needs to be on the main thread as it will trigger UI updates.
        DispatchQueue.main.async {
            if let index = self.objectDetections.firstIndex(where: { $0.id == detectionID }) {
                self.objectDetections[index].worldPosition = position
            }
        }
    }
}
    
