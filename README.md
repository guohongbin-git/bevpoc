# BEV PoC (Bird's-Eye View Proof of Concept)

This project is a proof-of-concept application for iOS that demonstrates real-time object detection and depth estimation from the device's camera, presenting the information in a split-screen view.

## Key Features

- **Split-Screen Display**: The application presents a 1:1 split-screen view in landscape mode:
    - **Left Side**: A 2D Bird's-Eye View (BEV) representation with a black background. Detected objects are visualized with overlays showing their type and estimated distance.
    - **Right Side**: A live feed from the device's camera.
- **Real-time Object Detection**: Utilizes the YOLOv8 model to detect objects such as people, cars, etc., in the camera feed.
- **Depth Estimation**: Employs the DepthAnythingV2 model to estimate the distance to detected objects.
- **ARKit Integration**: Uses ARKit to get the camera's intrinsic and extrinsic parameters for potential future 3D calculations.

## Tech Stack

- **UI Framework**: SwiftUI
- **Augmented Reality**: ARKit
- **Machine Learning**: Core ML & Vision
- **Programming Language**: Swift

## How to Run

1.  **Open the Project**: Open the `BEVPoC.xcodeproj` file in Xcode.
2.  **Select a Target Device**: Choose a physical iOS device (iPhone or iPad) as the target. This project requires a device with a camera and ARKit support; it will not run on the simulator.
3.  **Build and Run**: Build and run the application on your device.
4.  **Permissions**: Grant camera access permissions when prompted.
5.  **Orientation**: The application is designed to be used in landscape mode.
