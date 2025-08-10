import SwiftUI
import ARKit
import simd

struct ContentView: View {
    @StateObject private var viewModel = BEVViewModel()
    @State private var isFullscreen = false

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                if isFullscreen {
                    bevViewContent(geometry: geometry, isFullscreen: true)
                } else {
                    HStack(spacing: 0) {
                        cameraViewContent(geometry: geometry)
                            .frame(width: geometry.size.width / 2)
                        bevViewContent(geometry: geometry, isFullscreen: false)
                            .frame(width: geometry.size.width / 2)
                    }
                }
            }
            .edgesIgnoringSafeArea(.all)
        }
        .onAppear { viewModel.startCamera() }
        .onDisappear { viewModel.stopCamera() }
    }
    
    @ViewBuilder
    private func cameraViewContent(geometry: GeometryProxy) -> some View {
        ZStack {
            CameraView(session: CameraManager.shared.arSession)
            BEVDetectionOverlayView(
                detections: viewModel.objectDetections,
                frameSize: CGSize(width: geometry.size.width / 2, height: geometry.size.height),
                videoSize: CGSize(width: 1920, height: 1080)
            )
        }.clipped()
    }
    
    @ViewBuilder
    private func bevViewContent(geometry: GeometryProxy, isFullscreen: Bool) -> some View {
        ZStack(alignment: .bottom) {
            BEVView(viewModel: viewModel).clipped()
            
            // --- OVERLAYS ---
            // User's position marker
            Image(systemName: "plus.circle")
                .font(.system(size: 24, weight: .light))
                .foregroundColor(.red)
                .padding(.bottom, 30)

            // Fullscreen Button
            VStack {
                HStack {
                    Spacer()
                    Button(action: { withAnimation { self.isFullscreen.toggle() } }) {
                        Image(systemName: isFullscreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 18, weight: .bold)).foregroundColor(.white).padding()
                            .background(Color.black.opacity(0.5)).clipShape(Circle())
                    }.padding()
                }
                Spacer()
            }
            
            // 2D Radar View
            VStack {
                Spacer()
                HStack {
                    RadarView(
                        detections: viewModel.objectDetections,
                        cameraTransform: viewModel.latestFrame?.camera.transform
                    )
                    .frame(width: 150, height: 150)
                    .padding()
                    Spacer()
                }
            }
        }
    }
}

// MARK: - RadarView
private struct RadarView: View {
    let detections: [DetectionResult]
    let cameraTransform: matrix_float4x4?
    
    private var cameraYaw: Double {
        guard let transform = cameraTransform else { return 0 }
        // Extract the yaw angle from the camera's transform matrix
        return Double(atan2(transform.columns.2.x, transform.columns.2.z))
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.black.opacity(0.5))
                .overlay(Circle().stroke(Color.white.opacity(0.5), lineWidth: 1))

            // Radar lines (crosshairs)
            Path { path in
                let center = CGPoint(x: 75, y: 75)
                path.move(to: CGPoint(x: 75, y: 0))
                path.addLine(to: CGPoint(x: 75, y: 150))
                path.move(to: CGPoint(x: 0, y: 75))
                path.addLine(to: CGPoint(x: 150, y: 75))
            }.stroke(Color.white.opacity(0.2), lineWidth: 1)

            // Center point for user
            Circle()
                .fill(Color.red)
                .frame(width: 5, height: 5)

            // Detected objects
            ForEach(detections) { detection in
                if let position = detection.worldPosition {
                    let radarPoint = self.worldToRadar(worldPoint: position, radius: 70, scale: 5.0)
                    
                    Circle()
                        .fill(getColorForLabel(detection.label))
                        .frame(width: 8, height: 8)
                        .position(x: radarPoint.x + 75, y: radarPoint.y + 75)
                }
            }
        }
        .rotationEffect(.degrees(-cameraYaw * 180 / .pi)) // Rotate the dots to be forward-facing
    }
    
    private func worldToRadar(worldPoint: simd_float3, radius: CGFloat, scale: CGFloat) -> CGPoint {
        // Z is forward, X is right
        let x = CGFloat(worldPoint.x) * scale
        let y = CGFloat(worldPoint.z) * -1 * scale // Invert Z so forward is up
        return CGPoint(x: x, y: y)
    }
    
    private func getColorForLabel(_ label: String) -> Color {
        switch label.lowercased() {
        case "person": return .white
        case "car", "truck", "bus": return .cyan
        default: return .purple
        }
    }
}