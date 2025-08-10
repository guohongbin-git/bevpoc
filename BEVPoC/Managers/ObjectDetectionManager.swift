import Foundation
import CoreML
import Vision
import UIKit
import Combine
import simd

struct DetectionResult: Identifiable {
    let id = UUID()
    let boundingBox: CGRect
    let confidence: Float
    let label: String
    var distance: Float? // Will be deprecated
    var worldPosition: simd_float3?
}

class ObjectDetectionManager: ObservableObject {
    static let shared = ObjectDetectionManager()
    private var model: VNCoreMLModel?
    @Published var detectionResults: [DetectionResult] = []
    
    private init() {
        loadYOLOv8Model()
    }
    
    private func loadYOLOv8Model() {
        // Try Bundle first, then fallback to direct path
        var modelURL: URL?
        
        modelURL = Bundle.main.url(forResource: "yolov8s", withExtension: "mlmodelc")
        
        guard let finalModelURL = modelURL else {
            print("❌ 无法找到 yolov8s.mlpackage 文件")
            return
        }
        
        do {
            let mlModel = try MLModel(contentsOf: finalModelURL)
            self.model = try VNCoreMLModel(for: mlModel)
            print("✅ YOLOv8 模型加载成功")
            print("模型输入描述: \(mlModel.modelDescription.inputDescriptionsByName)")
            print("模型输出描述: \(mlModel.modelDescription.outputDescriptionsByName)")
        } catch {
            print("❌ YOLOv8 模型加载失败: \(error)")
        }
    }
    
    func detectObjects(in pixelBuffer: CVPixelBuffer, completion: @escaping ([DetectionResult]) -> Void) {
        guard let model = self.model else {
            completion([])
            return
        }

        let request = VNCoreMLRequest(model: model) { [weak self] request, error in
            if let error = error {
                print("❌ Detection error: \(error.localizedDescription)")
                completion([])
                return
            }
            let results = self?.processYOLOv8Results(request.results) ?? []
            // The caller is responsible for any main thread dispatch of the results.
            completion(results)
        }

        request.imageCropAndScaleOption = .scaleFill

        // The actual work is performed on whatever thread the caller is on.
        do {
            try VNImageRequestHandler(cvPixelBuffer: pixelBuffer, options: [:]).perform([request])
        } catch {
            print("❌ Failed to perform detection: \(error.localizedDescription)")
            completion([])
        }
    }
    
    private func processYOLOv8Results(_ results: [VNObservation]?) -> [DetectionResult] {
        guard let observations = results as? [VNRecognizedObjectObservation] else {
            return []
        }

        let detections = observations.compactMap { observation -> DetectionResult? in
            guard let topLabel = observation.labels.first, topLabel.confidence > 0.3 else {
                return nil
            }
            return DetectionResult(
                boundingBox: observation.boundingBox,
                confidence: topLabel.confidence,
                label: topLabel.identifier
            )
        }.sorted { $0.confidence > $1.confidence }

        if !detections.isEmpty {
            print("✅ Detected \(detections.count) objects")
        }
        return detections
    }
    
    // 获取 COCO 数据集的类别名称
    private func getCocoClassName(for index: Int) -> String {
        let cocoClasses = [
            "person", "bicycle", "car", "motorcycle", "airplane", "bus", "train", "truck",
            "boat", "traffic light", "fire hydrant", "stop sign", "parking meter", "bench",
            "bird", "cat", "dog", "horse", "sheep", "cow", "elephant", "bear", "zebra",
            "giraffe", "backpack", "umbrella", "handbag", "tie", "suitcase", "frisbee",
            "skis", "snowboard", "sports ball", "kite", "baseball bat", "baseball glove",
            "skateboard", "surfboard", "tennis racket", "bottle", "wine glass", "cup",
            "fork", "knife", "spoon", "bowl", "banana", "apple", "sandwich", "orange",
            "broccoli", "carrot", "hot dog", "pizza", "donut", "cake", "chair", "couch",
            "potted plant", "bed", "dining table", "toilet", "tv", "laptop", "mouse",
            "remote", "keyboard", "cell phone", "microwave", "oven", "toaster", "sink",
            "refrigerator", "book", "clock", "vase", "scissors", "teddy bear", "hair drier",
            "toothbrush"
        ]
        
        if index >= 0 && index < cocoClasses.count {
            return cocoClasses[index]
        }
        return "unknown"
    }
    
    // 测试模型是否正常工作
    func testModel() {
        guard self.model != nil else {
            print("❌ 模型未加载")
            return
        }
        
        print("✅ YOLOv8 模型已加载，可以进行对象检测")
        print("模型信息:")
        // Fix: VNCoreMLModel doesn't expose the underlying MLModel directly
        // We can only access basic information through VNCoreMLModel
        print("  - 模型类型: VNCoreMLModel")
        print("  - 模型已成功加载并可用于推理")
    }
}
