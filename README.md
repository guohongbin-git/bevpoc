# BEV PoC - Augmented Reality Object Visualizer

This project is an advanced proof-of-concept application for iOS that demonstrates real-time 3D object detection and visualization using ARKit and RealityKit.

## Key Features

- **Split-Screen Display**: The application presents a dual view:
    - **Left Side**: A live, real-time feed from the device's camera with 2D bounding box overlays for detected objects.
    - **Right Side**: A 3D Augmented Reality scene with a black background, visualizing detected objects in real-world space.
- **Real-time 3D Object Detection**: Utilizes the YOLOv8 model with ARKit's depth data (from LiDAR) to detect objects and place them in the 3D scene at their correct real-world position and distance.
- **Advanced Visualizations**:
    - **Custom 3D Models**: Detected people are represented by white "stick figure" models, while other objects are shown as colored cubes.
    - **3D Data Labels**: Each 3D model has a text label attached to its surface, showing the object's class and its real-time distance from the user. A background panel ensures text is always readable.
    - **"Ego" Avatar**: A red 2D crosshair is fixed at the bottom of the 3D view to represent the user's position.
    - **Radar Lines**: A semi-transparent cyan line is drawn from the user to each detected object, visualizing the direction and connection.
- **Interactive UI**:
    - **Fullscreen Mode**: The 3D view can be expanded to fill the entire screen for a more immersive experience via a toggle button.

## Tech Stack

- **UI Framework**: SwiftUI
- **Augmented Reality**: ARKit & RealityKit
- **Machine Learning**: Core ML & Vision
- **Programming Language**: Swift

## How to Run

1.  **Open the Project**: Open the `BEVPoC.xcodeproj` file in Xcode.
2.  **Select a Target Device**: Choose a physical iOS device with LiDAR support (e.g., iPhone 12 Pro or newer) for the best experience. The project requires a device with a camera and ARKit support; it will not run on the simulator.
3.  **Build and Run**: Build and run the application on your device.
4.  **Permissions**: Grant camera access permissions when prompted.
5.  **Get Started**: Point your device at your surroundings. Move it around slowly to allow ARKit to detect surfaces. Detected objects will then appear in the 3D view on the right.