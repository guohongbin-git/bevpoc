import SwiftUI

struct DetectionOverlayView: View {
    let detections: [DetectionResult]
    let imageSize: CGSize
    
    var body: some View {
        ZStack {
            ForEach(Array(detections.enumerated()), id: \.offset) { index, detection in
                DetectionBoxView(detection: detection, imageSize: imageSize)
            }
        }
    }
}

struct DetectionBoxView: View {
    let detection: DetectionResult
    let imageSize: CGSize
    
    var body: some View {
        let box = detection.boundingBox
        // Vision框架使用的坐标系：原点在左下角，需要转换为SwiftUI坐标系（原点在左上角）
        let x = box.origin.x * imageSize.width
        let y = (1 - box.origin.y - box.height) * imageSize.height
        let width = box.width * imageSize.width
        let height = box.height * imageSize.height
        
        Rectangle()
            .stroke(colorForLabel(detection.label), lineWidth: 2)
            .frame(width: width, height: height)
            .position(x: x + width/2, y: y + height/2)
            .overlay(
                Text("\(detection.label) \(String(format: "%.2f", detection.confidence))")
                    .font(.caption)
                    .foregroundColor(.white)
                    .background(colorForLabel(detection.label).opacity(0.8))
                    .cornerRadius(4)
                    .position(x: x + width/2, y: max(10, y - 5))
            )
    }
    
    private func colorForLabel(_ label: String) -> Color {
        switch label.lowercased() {
        case "car", "bus", "truck":
            return .red
        case "person":
            return .green
        case "bicycle", "motorcycle":
            return .blue
        case "traffic light":
            return .yellow
        case "stop sign":
            return .orange
        default:
            return .purple
        }
    }
}

#Preview {
    DetectionOverlayView(
        detections: [
            DetectionResult(
                boundingBox: CGRect(x: 0.2, y: 0.3, width: 0.3, height: 0.4),
                confidence: 0.85,
                label: "car"
            )
        ],
        imageSize: CGSize(width: 400, height: 300)
    )
}