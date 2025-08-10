import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = BEVViewModel()
    @State private var isFullscreen = false

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                if isFullscreen {
                    // Fullscreen Mode: Only show the BEV view
                    bevViewContent(geometry: geometry, isFullscreen: true)
                } else {
                    // Split-screen Mode
                    HStack(spacing: 0) {
                        // Left Side: Live Camera Feed with 2D Overlays
                        cameraViewContent(geometry: geometry)
                            .frame(width: geometry.size.width / 2)
                        
                        // Right Side: BEV/3D View
                        bevViewContent(geometry: geometry, isFullscreen: false)
                            .frame(width: geometry.size.width / 2)
                    }
                }
            }
            .edgesIgnoringSafeArea(.all)
        }
        .onAppear {
            viewModel.startCamera()
        }
        .onDisappear {
            viewModel.stopCamera()
        }
    }
    
    // Extracted view for the left side (Camera)
    @ViewBuilder
    private func cameraViewContent(geometry: GeometryProxy) -> some View {
        ZStack {
            CameraView(session: CameraManager.shared.arSession)
            
            BEVDetectionOverlayView(
                detections: viewModel.objectDetections,
                frameSize: CGSize(width: geometry.size.width / 2, height: geometry.size.height),
                videoSize: CGSize(width: 1920, height: 1080)
            )
        }
        .clipped()
    }
    
    // Extracted view for the right side (BEV/3D)
    @ViewBuilder
    private func bevViewContent(geometry: GeometryProxy, isFullscreen: Bool) -> some View {
        ZStack(alignment: .bottom) {
            // The 3D AR View
            BEVView(viewModel: viewModel)
                .clipped()
            
            // 2D Overlay for the user's position marker
            Image(systemName: "plus.circle")
                .font(.system(size: 24, weight: .light))
                .foregroundColor(.red)
                .padding(.bottom, 30) // Position it near the bottom
            
            // Fullscreen button in the top right
            VStack {
                HStack {
                    Spacer()
                    Button(action: { 
                        withAnimation { self.isFullscreen.toggle() } 
                    }) {
                        Image(systemName: isFullscreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.white)
                            .padding()
                            .background(Color.black.opacity(0.5))
                            .clipShape(Circle())
                    }
                    .padding()
                }
                Spacer()
            }
        }
    }
}
