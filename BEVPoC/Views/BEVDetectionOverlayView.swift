import SwiftUI

struct BEVDetectionOverlayView: View {
    let detections: [DetectionResult]
    let frameSize: CGSize
    let videoSize: CGSize

    var body: some View {
        let _ = print("[LOG] BEVDetectionOverlayView updating. FrameSize: \(frameSize), VideoSize: \(videoSize)")
        ZStack {
            ForEach(detections) { detection in
                let boundingBox = detection.boundingBox
                
                // Calculate the scaled rect
                let rect = self.scaledRect(for: boundingBox)
                
                DetectionInfoView(detection: detection)
                    .position(x: rect.midX, y: rect.minY - 20) // Position above the box
            }
        }
        .frame(width: frameSize.width, height: frameSize.height)
    }
    
    private func scaledRect(for boundingBox: CGRect) -> CGRect {
        let videoAspectRatio = videoSize.width / videoSize.height
        let frameAspectRatio = frameSize.width / frameSize.height
        
        var scale: CGFloat
        var offsetX: CGFloat = 0
        var offsetY: CGFloat = 0

        // .fill logic
        if frameAspectRatio > videoAspectRatio {
            // Frame is wider than video (e.g. landscape phone, portrait video)
            // Video is scaled to fill height, width is cropped
            scale = frameSize.height / videoSize.height
            offsetX = (frameSize.width - videoSize.width * scale) / 2.0
        } else {
            // Frame is taller than video (e.g. portrait phone, landscape video)
            // Video is scaled to fill width, height is cropped
            scale = frameSize.width / videoSize.width
            offsetY = (frameSize.height - videoSize.height * scale) / 2.0
        }

        return CGRect(
            x: (boundingBox.minX * videoSize.width * scale) + offsetX,
            y: (boundingBox.minY * videoSize.height * scale) + offsetY,
            width: boundingBox.width * videoSize.width * scale,
            height: boundingBox.height * videoSize.height * scale
        )
    }
}

struct DetectionInfoView: View {
    let detection: DetectionResult
    
    private var baseColor: Color {
        getColorForLabel(detection.label)
    }

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                Text(getChineseLabel(for: detection.label))
                    .font(.system(size: 12, weight: .bold))
                Text(String(format: "%.0f%%", detection.confidence * 100))
                    .font(.system(size: 10, weight: .regular))
            }
            .foregroundColor(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(baseColor)
            .cornerRadius(5)
            
            if let distance = detection.distance {
                Text(String(format: "%.1fm", distance))
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.yellow)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.black.opacity(0.7))
                    .cornerRadius(5)
            }
        }
    }
}


// --- 辅助函数 ---
fileprivate func getColorForLabel(_ label: String) -> Color {
    switch label.lowercased() {
    case "person": return .red
    case "car", "truck", "bus": return .cyan
    case "bicycle", "motorbike": return .green
    default: return .purple
    }
}

fileprivate func getChineseLabel(for label: String) -> String {
    switch label.lowercased() {
    case "person": return "行人"
    case "car": return "汽车"
    case "truck": return "卡车"
    case "bus": return "公交车"
    case "bicycle": return "自行车"
    case "motorbike": return "摩托车"
    default: return label
    }
}
