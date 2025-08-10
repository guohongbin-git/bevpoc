import SwiftUI

struct DistanceOverlayView: View {
    let frameSize: CGSize
    
    var body: some View {
        ZStack {
            // 确保frameSize有效
            if frameSize.width > 0 && frameSize.height > 0 {
                // 距离网格 - 增强可见性
                ForEach(1..<6) { ring in // 增加到5个环
                    let distance = ring * 3 // 改为3米间隔
                    let maxRadius = min(frameSize.width, frameSize.height) / 2 - 30
                    let calculatedRadius = CGFloat(distance * 15) // 增大比例因子
                    let radius = min(calculatedRadius, maxRadius)
                    
                    if radius > 10 { // 确保最小可见半径
                        Circle()
                            .stroke(Color.green.opacity(0.8), lineWidth: 2) // 增加透明度和线宽
                            .frame(width: radius * 2, height: radius * 2)
                            .overlay(
                                Text("\(distance)m")
                                    .foregroundColor(.green)
                                    .font(.system(size: 14, weight: .bold)) // 增大字体
                                    .background(
                                        RoundedRectangle(cornerRadius: 6)
                                            .fill(Color.black.opacity(0.9))
                                            .frame(width: 35, height: 20)
                                    )
                                    .offset(y: -radius)
                            )
                    }
                }
                
                // 添加十字准线
                Path { path in
                    let centerX = frameSize.width / 2
                    let centerY = frameSize.height / 2
                    
                    // 垂直线
                    path.move(to: CGPoint(x: centerX, y: centerY - 50))
                    path.addLine(to: CGPoint(x: centerX, y: centerY + 50))
                    
                    // 水平线
                    path.move(to: CGPoint(x: centerX - 50, y: centerY))
                    path.addLine(to: CGPoint(x: centerX + 50, y: centerY))
                }
                .stroke(Color.yellow.opacity(0.8), lineWidth: 2)
                
                // 车辆位置指示器 - 增强可见性
                Circle()
                    .fill(Color.yellow)
                    .frame(width: 12, height: 12) // 增大尺寸
                    .overlay(
                        Circle()
                            .stroke(Color.black, lineWidth: 2)
                    )
                    .overlay(
                        Text("车辆")
                            .foregroundColor(.yellow)
                            .font(.system(size: 12, weight: .bold))
                            .background(
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(Color.black.opacity(0.9))
                                    .frame(width: 30, height: 16)
                            )
                            .offset(y: 20)
                    )
                
                // 添加调试信息
                VStack {
                    HStack {
                        Text("距离网格: \(Int(frameSize.width))x\(Int(frameSize.height))")
                            .foregroundColor(.white)
                            .font(.caption)
                            .background(Color.black.opacity(0.8))
                            .cornerRadius(4)
                        Spacer()
                    }
                    Spacer()
                }
                .padding(8)
            }
        }
        .frame(width: frameSize.width, height: frameSize.height)
        .clipped()
    }
}