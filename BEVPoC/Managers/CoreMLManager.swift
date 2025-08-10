import CoreML
import CoreVideo
import UIKit

class CoreMLManager {
    static let shared = CoreMLManager()
    private var model: DepthAnythingV2SmallF16P6?

    // Define the exact input size and format the model expects
    private let modelInputWidth = 518
    private let modelInputHeight = 392
    private let modelInputFormat = kCVPixelFormatType_32BGRA // 改为BGRA格式

    private init() {
        loadModel()
    }

    private func loadModel() {
        do {
            self.model = try DepthAnythingV2SmallF16P6(configuration: MLModelConfiguration())
            print("DepthAnythingV2SmallF16P6 model loaded successfully.")
        } catch {
            print("Error loading Core ML model: \(error.localizedDescription)")
            self.model = nil
        }
    }

    func predictDepth(pixelBuffer: CVPixelBuffer) -> CVPixelBuffer? {
        guard let model = self.model else {
            print("Model is not loaded.")
            return nil
        }

        // 1. Preprocess the input CVPixelBuffer to the format the model expects (size and pixel format).
        guard let preprocessedPixelBuffer = preprocess(pixelBuffer: pixelBuffer) else {
            print("[Error] Failed to preprocess pixel buffer for model input.")
            return nil
        }

        do {
            // 2. Directly use the CoreML generated input class with the correctly formatted buffer.
            let input = DepthAnythingV2SmallF16P6Input(image: preprocessedPixelBuffer)
            
            print("[Debug] Performing direct CoreML prediction...")
            let prediction = try model.prediction(input: input)
            print("[Debug] Successfully performed prediction.")
            
            // 直接返回 CVPixelBuffer，无需转换
            return prediction.depth

        } catch {
            print("[Critical Error] Failed to perform direct CoreML prediction: \(error.localizedDescription)")
            return nil
        }
    }
    
    // Helper function to resize AND convert pixel format.
    private func preprocess(pixelBuffer: CVPixelBuffer) -> CVPixelBuffer? {
        // Create a new CVPixelBuffer with the target format.
        var newPixelBuffer: CVPixelBuffer?
        let options: [String: Any] = [
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:]
        ]
        
        let status = CVPixelBufferCreate(kCFAllocatorDefault,
                                           modelInputWidth,
                                           modelInputHeight,
                                           kCVPixelFormatType_32BGRA, // 明确指定BGRA格式
                                           options as CFDictionary,
                                           &newPixelBuffer)
        
        guard status == kCVReturnSuccess, let createdPixelBuffer = newPixelBuffer else {
            print("[Error] Failed to create target format pixel buffer.")
            return nil
        }
        
        // 使用CIImage进行缩放和格式转换
        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        let scaledImage = ciImage.transformed(by: CGAffineTransform(scaleX: CGFloat(modelInputWidth) / ciImage.extent.width,
                                                                   y: CGFloat(modelInputHeight) / ciImage.extent.height))
        
        let ciContext = CIContext()
        ciContext.render(scaledImage, to: createdPixelBuffer)
        
        return createdPixelBuffer
    }

    private func convertMLMultiArrayToGrayscalePixelBuffer(_ multiArray: MLMultiArray) -> CVPixelBuffer? {
        // This function remains the same
        guard multiArray.shape.count >= 2 else { return nil }
        let height = multiArray.shape[multiArray.shape.count - 2].intValue
        let width = multiArray.shape[multiArray.shape.count - 1].intValue
        var pixelBuffer: CVPixelBuffer?
        let attributes = [kCVPixelBufferCGImageCompatibilityKey: kCFBooleanTrue, kCVPixelBufferCGBitmapContextCompatibilityKey: kCFBooleanTrue]
        let status = CVPixelBufferCreate(kCFAllocatorDefault, width, height, kCVPixelFormatType_OneComponent8, attributes as CFDictionary, &pixelBuffer)
        guard status == kCVReturnSuccess, let outputPixelBuffer = pixelBuffer else { return nil }
        CVPixelBufferLockBaseAddress(outputPixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(outputPixelBuffer, .readOnly) }
        guard let baseAddress = CVPixelBufferGetBaseAddress(outputPixelBuffer) else { return nil }
        let buffer = baseAddress.assumingMemoryBound(to: UInt8.self)
        let ptr = UnsafeMutablePointer<Float32>(OpaquePointer(multiArray.dataPointer))
        var minVal: Float32 = .greatestFiniteMagnitude
        var maxVal: Float32 = -.greatestFiniteMagnitude
        for i in 0..<(width * height) {
            let val = ptr[i]
            if val < minVal { minVal = val }
            if val > maxVal { maxVal = val }
        }
        let range = maxVal - minVal
        print("[Debug] Depth stats: min=\(minVal), max=\(maxVal), range=\(range)")
        if range > 0 {
            for i in 0..<(width * height) {
                let normalized = (ptr[i] - minVal) / range
                buffer[i] = UInt8(normalized * 255.0)
            }
        } else {
            print("[Warning] Depth range is 0. Output will be black.")
            for i in 0..<(width * height) {
                buffer[i] = 0
            }
        }
        return outputPixelBuffer
    }
}
