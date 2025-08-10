import SwiftUI
import Combine
import CoreImage
import UIKit
import AVFoundation
import VideoToolbox
import simd

class BEVViewModel: ObservableObject {
    @Published var cameraImage: CGImage?
    @Published var intrinsicMatrix: matrix_float3x3 = matrix_float3x3()
    @Published var cameraTransform: matrix_float4x4 = matrix_float4x4()
    @Published var detections: [DetectionResult] = []
    
    private let cameraManager = CameraManager.shared
    private let objectDetectionManager = ObjectDetectionManager.shared
    private let depthAnythingManager = DepthAnythingManager.shared
    private var cancellables = Set<AnyCancellable>()
    private let ciContext = CIContext(options: [.cacheIntermediates: false])
    private var isProcessingFrame = false
    private let frameProcessingQueue = DispatchQueue(label: "com.yourapp.frameProcessingQueue", qos: .userInitiated)

    public let imageWidth = 1920
    public let imageHeight = 1080

    private var pixelBufferPool: CVPixelBufferPool?

    init() {
        setupSubscriptions()
        createPixelBufferPool()
    }

    private func createPixelBufferPool() {
        let poolAttributes = [kCVPixelBufferPoolMinimumBufferCountKey: 1] as CFDictionary
        let pixelBufferAttributes = [
            kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey: imageWidth,
            kCVPixelBufferHeightKey: imageHeight,
            kCVPixelBufferIOSurfacePropertiesKey: [:]
        ] as CFDictionary
        CVPixelBufferPoolCreate(kCFAllocatorDefault, poolAttributes, pixelBufferAttributes, &pixelBufferPool)
    }

    private func setupSubscriptions() {
        cameraManager.framePublisher
            .sink { [weak self] (ciImage, intrinsics, transform) in
                guard let self = self, !self.isProcessingFrame else { return }
                
                self.isProcessingFrame = true
                self.intrinsicMatrix = intrinsics
                self.cameraTransform = transform

                self.frameProcessingQueue.async {
                    self.processFrame(ciImage: ciImage)
                }
            }
            .store(in: &cancellables)
    }

    private func processFrame(ciImage: CIImage) {
        guard let pool = self.pixelBufferPool,
              let pixelBuffer = createPixelBuffer(from: pool) else {
            self.isProcessingFrame = false
            return
        }
        
        self.ciContext.render(ciImage, to: pixelBuffer)
        
        let cgImage = self.ciContext.createCGImage(ciImage, from: ciImage.extent)

        self.depthAnythingManager.predictDepth(for: pixelBuffer) { depthMap in
            guard let depthMap = depthMap else {
                DispatchQueue.main.async {
                    self.cameraImage = cgImage
                    self.detections = []
                    self.isProcessingFrame = false
                }
                return
            }

            self.objectDetectionManager.detectObjects(in: pixelBuffer) { detections in
                let finalDetections = self.updateDetectionsWithDistance(detections: detections, depthBuffer: depthMap)
                DispatchQueue.main.async {
                    self.cameraImage = cgImage
                    self.detections = finalDetections
                    self.isProcessingFrame = false
                }
            }
        }
    }
    
    private func createPixelBuffer(from pool: CVPixelBufferPool) -> CVPixelBuffer? {
        var pixelBuffer: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pixelBuffer)
        return pixelBuffer
    }

    private func updateDetectionsWithDistance(detections: [DetectionResult], depthBuffer: CVPixelBuffer) -> [DetectionResult] {
        CVPixelBufferLockBaseAddress(depthBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(depthBuffer, .readOnly) }

        guard let baseAddress = CVPixelBufferGetBaseAddress(depthBuffer) else {
            return detections
        }

        let depthWidth = CVPixelBufferGetWidth(depthBuffer)
        let depthHeight = CVPixelBufferGetHeight(depthBuffer)
        let modelInputWidth = 640
        let modelInputHeight = 640
        let bytesPerRow = CVPixelBufferGetBytesPerRow(depthBuffer)
        
        guard CVPixelBufferGetPixelFormatType(depthBuffer) == kCVPixelFormatType_OneComponent32Float else {
            return detections
        }

        let depthData = baseAddress.assumingMemoryBound(to: Float16.self)
        let elementsPerRow = bytesPerRow / MemoryLayout<Float16>.stride

        var minDepth: Float32 = .greatestFiniteMagnitude
        var maxDepth: Float32 = -.greatestFiniteMagnitude
        for i in 0..<(depthWidth * depthHeight) {
            let pixel = depthData[i]
            let pixelFloat32 = Float32(pixel)
            if pixelFloat32.isFinite {
                if pixelFloat32 < minDepth { minDepth = pixelFloat32 }
                if pixelFloat32 > maxDepth { maxDepth = pixelFloat32 }
            }
        }
        let depthRange = maxDepth - minDepth
        guard depthRange > 1e-6 else {
            return detections
        }

        var updatedDetections = [DetectionResult]()
        for var detection in detections {
            let boundingBox = detection.boundingBox
            let pixelRect = CGRect(x: boundingBox.minX * CGFloat(modelInputWidth),
                                   y: boundingBox.minY * CGFloat(modelInputHeight),
                                   width: boundingBox.width * CGFloat(modelInputWidth),
                                   height: boundingBox.height * CGFloat(modelInputHeight))

            let depthX = Int((pixelRect.midX / CGFloat(modelInputWidth)) * CGFloat(depthWidth))
            let depthY = Int((pixelRect.midY / CGFloat(modelInputHeight)) * CGFloat(depthHeight))

            let sampleSize = 2
            var depthValues: [Float] = []

            for i in -sampleSize...sampleSize {
                for j in -sampleSize...sampleSize {
                    let sampleX = depthX + i
                    let sampleY = depthY + j

                    guard sampleX >= 0 && sampleX < depthWidth && sampleY >= 0 && sampleY < depthHeight else { continue }
                    
                    let index = sampleY * elementsPerRow + sampleX
                    let rawDepth = depthData[index]
                    let rawDepthFloat32 = Float32(rawDepth)
                    
                    if rawDepthFloat32.isFinite {
                        let normalizedDepth = (rawDepthFloat32 - minDepth) / depthRange
                        let scaledDepth = normalizedDepth * 15.0 // Scale to meters
                        depthValues.append(scaledDepth)
                    }
                }
            }

            if !depthValues.isEmpty {
                let averageDepth = depthValues.reduce(0, +) / Float(depthValues.count)
                detection.distance = averageDepth
            }
            
            updatedDetections.append(detection)
        }

        return updatedDetections
    }
    
    func startCamera() {
        cameraManager.startSession()
    }

    func stopCamera() {
        cameraManager.stopSession()
    }
}
    
