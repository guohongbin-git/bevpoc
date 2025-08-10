import AVFoundation
import Combine
import UIKit
import CoreImage
import CoreMedia
import CoreVideo
import ARKit

class CameraManager: NSObject, ARSessionDelegate {
    static let shared = CameraManager()
    
    let arSession = ARSession()
    let framePublisher = PassthroughSubject<ARFrame, Never>()
    
    private override init() {
        super.init()
        arSession.delegate = self
    }
    
    func startSession() {
        DispatchQueue.global(qos: .userInitiated).async {
            let configuration = ARWorldTrackingConfiguration()
            if ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) {
                configuration.frameSemantics = .sceneDepth
            }
            self.arSession.run(configuration)
            print("📹 [CameraManager] Starting ARSession...")
        }
    }
    
    func stopSession() {
        self.arSession.pause()
        print("📹 [CameraManager] ARSession paused.")
    }
    
    // MARK: - ARSessionDelegate
    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        framePublisher.send(frame)
    }
    
    func session(_ session: ARSession, didFailWithError error: Error) {
        print("❌ ARSession failed: \(error.localizedDescription)")
    }
    
    func sessionWasInterrupted(_ session: ARSession) {
        print("⚠️ ARSession was interrupted.")
    }
    
    func sessionInterruptionEnded(_ session: ARSession) {
        print("✅ ARSession interruption ended.")
    }
}