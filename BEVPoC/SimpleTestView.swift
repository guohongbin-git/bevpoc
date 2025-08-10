import SwiftUI
import AVFoundation

struct SimpleTestView: View {
    @State private var hasPermission = false
    @State private var permissionStatus = "检查中..."
    
    var body: some View {
        VStack(spacing: 20) {
            Text("相机权限测试")
                .font(.title)
            
            Text("状态: \(permissionStatus)")
                .foregroundColor(hasPermission ? .green : .red)
            
            if hasPermission {
                Text("✅ 相机权限正常")
                    .foregroundColor(.green)
            } else {
                Button("请求相机权限") {
                    requestCameraPermission()
                }
            }
        }
        .onAppear {
            checkCameraPermission()
        }
    }
    
    private func checkCameraPermission() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            hasPermission = true
            permissionStatus = "已授权"
        case .denied:
            hasPermission = false
            permissionStatus = "被拒绝"
        case .restricted:
            hasPermission = false
            permissionStatus = "受限制"
        case .notDetermined:
            hasPermission = false
            permissionStatus = "未确定"
        @unknown default:
            hasPermission = false
            permissionStatus = "未知"
        }
    }
    
    private func requestCameraPermission() {
        AVCaptureDevice.requestAccess(for: .video) { granted in
            DispatchQueue.main.async {
                hasPermission = granted
                permissionStatus = granted ? "已授权" : "被拒绝"
            }
        }
    }
}