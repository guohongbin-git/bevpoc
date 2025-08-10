import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = BEVViewModel()

    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 0) {
                ZStack {
                    BEVView()
                    
                    DistanceOverlayView(frameSize: CGSize(width: geometry.size.width / 2, height: geometry.size.height))
                    
                    BEVDetectionOverlayView(
                        detections: viewModel.detections,
                        frameSize: CGSize(width: geometry.size.width / 2, height: geometry.size.height),
                        videoSize: CGSize(width: viewModel.imageWidth, height: viewModel.imageHeight)
                    )
                }
                .frame(width: geometry.size.width / 2)
                .clipped()

                // Right Side: Live Camera Feed
                CameraView(image: viewModel.cameraImage)
                    .frame(width: geometry.size.width / 2)
                    .clipped()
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
}