import Foundation
import CoreML
import Vision
import UIKit

class DepthAnythingManager {
    static let shared = DepthAnythingManager()
    private var model: VNCoreMLModel?
    
    private let predictionQueue = DispatchQueue(label: "com.yourapp.depthPredictionQueue", qos: .userInitiated)

    private init() {
        loadModel()
    }

    private func loadModel() {
        guard let modelURL = Bundle.main.url(forResource: "DepthAnythingV2SmallF16P6", withExtension: "mlmodelc") else {
            print("❌ DepthAnythingV2 model not found.")
            return
        }

        do {
            let mlModel = try MLModel(contentsOf: modelURL)
            model = try VNCoreMLModel(for: mlModel)
            print("✅ DepthAnythingV2 model loaded successfully.")
        } catch {
            print("❌ Failed to load DepthAnythingV2 model: \(error)")
        }
    }

    func predictDepth(for pixelBuffer: CVPixelBuffer, completion: @escaping (CVPixelBuffer?) -> Void) {
        print("🔎 [DEPTH PROBE] 1. predictDepth called.")
        guard let model = model else {
            print("❌ [DEPTH PROBE] ERROR: Model is nil.")
            completion(nil)
            return
        }

        predictionQueue.async {
            print("🔎 [DEPTH PROBE] 2. Starting prediction on background queue.")
            let request = VNCoreMLRequest(model: model) { request, error in
                print("🔎 [DEPTH PROBE] 3. VNCoreMLRequest completion handler called.")
                if let error = error {
                    print("❌ [DEPTH PROBE] ERROR in request completion: \(error.localizedDescription)")
                    completion(nil)
                    return
                }
                
                guard let results = request.results as? [VNPixelBufferObservation],
                      let depthObservation = results.first else {
                    print("❌ [DEPTH PROBE] ERROR: Failed to cast results or get first observation. Results: \(String(describing: request.results))")
                    completion(nil)
                    return
                }
                
                print("✅ [DEPTH PROBE] 4. Successfully got depth observation.")
                completion(depthObservation.pixelBuffer)
            }

            request.imageCropAndScaleOption = .scaleFill

            do {
                let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, options: [:])
                print("🔎 [DEPTH PROBE] 2a. Performing request handler.")
                try handler.perform([request])
                print("🔎 [DEPTH PROBE] 2b. Request handler perform completed without throwing.")
            } catch {
                print("❌ [DEPTH PROBE] ERROR: handler.perform failed: \(error.localizedDescription)")
                completion(nil)
            }
        }
    }
}
