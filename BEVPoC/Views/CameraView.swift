import SwiftUI

struct CameraView: View {
    var image: CGImage?

    var body: some View {
        if let image = image {
            Image(image, scale: 1.0, label: Text("Camera Feed"))
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            Color.black
        }
    }
}