import AVFoundation
import Combine
import UIKit
import CoreImage
import CoreMedia
import CoreVideo
import ARKit

class CameraManager: NSObject, ARSessionDelegate {
    static let shared = CameraManager()
    
    private let arSession = ARSession()
    let framePublisher = PassthroughSubject<(CIImage, matrix_float3x3, matrix_float4x4), Never>()
    
    private override init() {
        super.init()
        arSession.delegate = self // Set ARSession delegate
    }
    
    func startSession() {
        DispatchQueue.global(qos: .userInitiated).async {
            let configuration = ARWorldTrackingConfiguration()
            configuration.frameSemantics = .sceneDepth // Request scene depth for depth data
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
        guard let pixelBuffer = copyPixelBuffer(frame.capturedImage) else { return }
        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        let intrinsics = frame.camera.intrinsics
        let transform = frame.camera.transform
        
        framePublisher.send((ciImage, intrinsics, transform))
    }

    private func copyPixelBuffer(_ pixelBuffer: CVPixelBuffer) -> CVPixelBuffer? {
        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        
        // 获取原始CVPixelBuffer的属性
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let pixelFormat = CVPixelBufferGetPixelFormatType(pixelBuffer)
        
        var newPixelBuffer: CVPixelBuffer?
        let status = CVPixelBufferCreate(kCFAllocatorDefault,
                                         width,
                                         height,
                                         pixelFormat,
                                         nil, // 可以传递nil，或者原始pixelBuffer的属性字典
                                         &newPixelBuffer)
        
        guard status == kCVReturnSuccess, let outputPixelBuffer = newPixelBuffer else {
            print("Failed to create new pixel buffer: \(status)")
            return nil
        }
        
        // 使用CIContext将CIImage渲染到新的CVPixelBuffer中
        let ciContext = CIContext()
        ciContext.render(ciImage, to: outputPixelBuffer)
        
        return outputPixelBuffer
    }
    
    func session(_ session: ARSession, didFailWithError error: Error) {
        print("❌ ARSession failed: \(error.localizedDescription)")
    }
    
    func sessionWasInterrupted(_ session: ARSession) {
        print("⚠️ ARSession was interrupted.")
    }
    
    func sessionInterruptionEnded(_ session: ARSession) {
        print("✅ ARSession interruption ended.")
        // Optionally resume the session
        // self.arSession.run(self.arSession.configuration!)
    }
}