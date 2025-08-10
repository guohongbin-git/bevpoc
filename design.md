# BEV PoC 项目技术设计文档

## 1. 综述

本文档根据《iOS 单摄像头 BEV PoC 项目产品需求文档》编写，旨在为该项目的开发提供具体的技术实现方案和架构指导。

### 1.1. 项目目标

在 iOS 设备上，利用单个后置摄像头，结合深度学习与计算机视觉技术，实现一个实时的鸟瞰图（BEV）视觉系统。

### 1.2. 核心挑战

- **性能:** 在移动端设备上实时处理视频流、深度估计和 BEV 投影，需要极致的性能优化。
- **精度:** 单目深度估计的准确性和稳定性直接影响 BEV 视图的质量。
- **几何变换:** 需要精确的相机内外参数以及稳健的投影算法，以确保 BEV 视图的几何正确性。

## 2. 技术架构

我们将采用一个模块化的、基于苹果原生框架的架构，以最大限度地利用硬件加速并减少第三方依赖。

### 2.1. 技术栈

- **UI 框架:** SwiftUI
- **相机控制:** AVFoundation
- **深度学习推理:** Core ML
- **图形与计算:** Metal
- **编程语言:** Swift

### 2.2. 数据流

```
[摄像头] -> AVFoundation -> [CVPixelBuffer: 视频帧] -> CoreMLManager -> [CVPixelBuffer: 深度图] -> BEVViewModel -> Metal Renderer -> [MTLTexture: BEV图像] -> SwiftUI View -> [屏幕]
```

## 3. 模块详细设计

### 3.1. `CameraManager` (相机管理模块)

- **职责:** 配置并管理 `AVCaptureSession`，从后置摄像头捕获实时视频流。
- **状态:** <span style="color:green;">已完成</span>

### 3.2. `CoreMLManager` (深度估计模块)

- **职责:** 加载 Core ML 模型，接收视频帧，通过手动预处理（缩放、格式转换）后进行推理，输出代表深度的 `CVPixelBuffer`。
- **状态:** <span style="color:green;">已完成</span>

### 3.3. `BEVViewModel` (核心业务逻辑模块)

- **职责:** 作为应用的核心协调器，从 `CameraManager` 获取视频帧，交给 `CoreMLManager` 处理，并将最终的原始图像和深度图发布给 UI。
- **状态:** <span style="color:green;">已完成</span>

### 3.4. `BEVView` & Metal Renderer (BEV 渲染模块)

- **职责:** 接收原始视频帧纹理和深度图纹理，使用 Metal Compute Shader 执行 BEV 投影算法，并将结果渲染到屏幕上。
- **状态:** <span style="color:orange;">进行中</span>

#### 3.4.1. Uniforms 数据结构

为了进行 BEV 变换，我们需要从 CPU 传递一个包含所有必要矩阵的结构体给 GPU。我们将在 Swift 和 Metal 中定义一个共享的结构体：

```c
// Shared Header File (e.g., SharedTypes.h)
#ifndef SharedTypes_h
#define SharedTypes_h

#include <simd/simd.h>

struct BEVUniforms {
    matrix_float3x3 homographyMatrix;      // 单应性矩阵 H
    matrix_float3x3 inverseHomographyMatrix; // 逆单应性矩阵 H_inv
    matrix_float3x3 cameraIntrinsics;      // 相机内参矩阵 K
    matrix_float3x3 inverseCameraIntrinsics; // 逆相机内参矩阵 K_inv
};

#endif
```

#### 3.4.2. BEV 投影算法详解 (在 Metal Shader 中实现)

BEV 变换的核心思想是**逆向渲染**。我们遍历输出的 BEV 图像的每一个像素 `(u_bev, v_bev)`，然后反向追溯，去寻找它应该从原始图像的哪个像素 `(u_orig, v_orig)` 采样颜色。

**算法步骤:**

1.  **从 BEV 像素到世界坐标:**
    -   获取当前线程在 BEV 输出纹理中的像素坐标 `(u_bev, v_bev)`。
    -   将其转换为归一化的齐次坐标 `p_bev = (u_bev, v_bev, 1)`。
    -   使用**逆单应性矩阵 (H_inv)**，将这个 2D BEV 点变换为世界坐标系中的 3D 点（在地面 z=0 平面上）：`p_world = H_inv * p_bev`。

2.  **从世界坐标到相机坐标:**
    -   此时得到的 `p_world` 是一个 3D 点。我们需要将其从世界坐标系转换到相机坐标系。在我们的简化场景中，可以假设相机坐标系与世界坐标系之间只有一个简单的平移和旋转，这一步可以被包含在单应性矩阵中。

3.  **从相机坐标到原始图像像素:**
    -   使用**相机内参矩阵 (K)**，将 3D 相机坐标点 `p_camera` 投影回 2D 图像平面：`p_image_homogeneous = K * p_camera`。
    -   通过除以其 z 分量，将齐次坐标转换为非齐次坐标：`u_orig = p_image_homogeneous.x / p_image_homogeneous.z`，`v_orig = p_image_homogeneous.y / p_image_homogeneous.z`。

4.  **深度验证 (可选但推荐):**
    -   在 `(u_orig, v_orig)` 处对**深度图纹理**进行采样，得到一个深度值 `d_sampled`。
    -   将这个采样得到的深度与我们从 `p_camera` 中得到的深度 `p_camera.z` 进行比较。如果差异很大，说明这个点可能不属于地面，可以将其丢弃（例如，渲染为黑色）。

5.  **颜色采样与写入:**
    -   如果坐标有效，就在 `(u_orig, v_orig)` 处对**原始彩色图像纹理**进行采样，得到最终的颜色 `color`。
    -   将 `color` 写入到 BEV 输出纹理的 `(u_bev, v_bev)` 位置。

## 5. 开发与实施计划

- **阶段一: 环境搭建与数据流**
    - [x] 创建 Xcode 项目，集成 SwiftUI。
    - [x] 实现 `CameraManager`，确保能实时显示摄像头画面。
    - [x] 转换深度模型为 Core ML 格式并集成。
    - [x] 实现 `CoreMLManager`，并验证能够输出深度图。

- **阶段二: BEV 核心实现 (验证阶段)**
    - [x] 实现 `BEVView` 并集成到 SwiftUI。
    - [x] 编写 Metal 着色器，实现“直通”渲染和深度图显示。
    - [x] 验证从 ViewModel 到 Metal 的数据管线通畅。

- **阶段三: BEV 算法实现**
    - [ ] 在 Swift 中定义 `BEVUniforms` 结构体，并计算相机和单应性矩阵（及其逆矩阵）。
    - [ ] 将 `BEVUniforms` 数据传入 Metal Shader。
    - [ ] 在 `BEVPoC.metal` 中，根据“BEV 投影算法详解”实现完整的逆向渲染算法。
    - [ ] 调试 BEV 视图的几何失真、拉伸等问题。

- **阶段四: 优化与调试**
    - [ ] 优化 Metal 性能，确保实时帧率。
    - [ ] 完善 UI 和用户交互。