import SwiftUI
import RealityKit
import ARKit
import Combine
import simd

struct BEVView: UIViewRepresentable {
    @ObservedObject var viewModel: BEVViewModel

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero)
        arView.session = viewModel.cameraManager.arSession
        arView.environment.background = .color(.black)

        // Add lighting
        let lightEntity = Entity()
        lightEntity.components.set(PointLightComponent(color: .white, intensity: 1_000_000, attenuationRadius: 10.0))
        let lightAnchor = AnchorEntity(world: .zero)
        lightAnchor.addChild(lightEntity)
        arView.scene.addAnchor(lightAnchor)

        context.coordinator.arView = arView
        context.coordinator.setupSubscriptions(viewModel: viewModel)
        
        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    // MARK: - Coordinator
    class Coordinator {
        weak var arView: ARView?
        private var cancellables = Set<AnyCancellable>()
        
        private var detectionAnchors: [UUID: AnchorEntity] = [:]
        private var lineAnchors: [UUID: AnchorEntity] = [:]

        func setupSubscriptions(viewModel: BEVViewModel) {
            viewModel.$objectDetections
                .combineLatest(viewModel.$latestFrame)
                .receive(on: RunLoop.main)
                .sink { [weak self] (detections, frame) in
                    guard let self = self, let frame = frame else { return }
                    self.updateScene(with: detections, in: frame)
                }
                .store(in: &cancellables)
        }

        private func updateScene(with detections: [DetectionResult], in frame: ARFrame) {
            guard let arView = self.arView else { return }
            let viewSize = arView.bounds.size
            var updatedDetectionIDs = Set<UUID>()

            for detection in detections {
                let screenPos = CGPoint(x: detection.boundingBox.midX * viewSize.width,
                                      y: detection.boundingBox.midY * viewSize.height)
                
                if let worldTransform = self.findTransform(at: screenPos, in: arView) {
                    let worldPosition = simd_make_float3(worldTransform.columns.3)
                    
                    // Create or update the main object model (cube or stick figure)
                    let anchor = self.createOrUpdateAnchor(for: detection, at: worldPosition)
                    if anchor.scene == nil { arView.scene.addAnchor(anchor) }
                    
                    // Create or update the radar line
                    self.createOrUpdateLine(to: worldPosition, for: detection.id)
                    
                    updatedDetectionIDs.insert(detection.id)
                }
            }
            
            // --- Cleanup Stale Entities ---
            let oldIDs = Set(detectionAnchors.keys)
            let staleIDs = oldIDs.subtracting(updatedDetectionIDs)
            for id in staleIDs {
                if let anchor = detectionAnchors.removeValue(forKey: id) { anchor.removeFromParent() }
                if let lineAnchor = lineAnchors.removeValue(forKey: id) { lineAnchor.removeFromParent() }
            }
        }
        
        private func findTransform(at point: CGPoint, in view: ARView) -> simd_float4x4? {
            let planeResults = view.raycast(from: point, allowing: .estimatedPlane, alignment: .any)
            if let firstResult = planeResults.first { return firstResult.worldTransform }
            
            guard let currentFrame = view.session.currentFrame else { return nil }
            let hitTestResults = currentFrame.hitTest(point, types: .featurePoint)
            return hitTestResults.first?.worldTransform
        }
        
        // MARK: - Entity Creation / Update
        private func createOrUpdateAnchor(for detection: DetectionResult, at position: simd_float3) -> AnchorEntity {
            if let existingAnchor = detectionAnchors[detection.id] {
                let transform = Transform(scale: .one, rotation: simd_quatf(), translation: position)
                existingAnchor.move(to: transform, relativeTo: nil, duration: 0.1, timingFunction: .easeInOut)
                
                if let distanceEntity = existingAnchor.findEntity(named: "distanceLabel") as? ModelEntity,
                   let arView = self.arView {
                    let cameraPosition = arView.cameraTransform.translation
                    let distance = length(position - cameraPosition)
                    let distanceText = String(format: "%.1fm", distance)
                    let newMesh = MeshResource.generateText(distanceText, extrusionDepth: 0.005, font: .systemFont(ofSize: 0.04))
                    distanceEntity.model?.mesh = newMesh
                }
                return existingAnchor
            } else {
                let model: ModelEntity
                if detection.label.lowercased() == "person" {
                    model = self.createStickFigure(color: .white)
                } else {
                    let material = SimpleMaterial(color: getColorForLabel(detection.label), isMetallic: false)
                    let mesh = MeshResource.generateBox(size: 0.3, cornerRadius: 0.05)
                    model = ModelEntity(mesh: mesh, materials: [material])
                }
                model.name = detection.label
                
                let textBlock = self.makeTextBlockEntity(label: detection.label, distance: "...")
                model.addChild(textBlock)
                // Position the text block on the front surface of the model
                textBlock.position = [0, 0, 0.155] // Slightly in front of the model's surface

                let newAnchor = AnchorEntity(world: position)
                newAnchor.addChild(model)
                detectionAnchors[detection.id] = newAnchor
                return newAnchor
            }
        }
        
        private func createOrUpdateLine(to endPoint: simd_float3, for detectionID: UUID) {
            guard let arView = self.arView else { return }
            let startPoint = arView.cameraTransform.translation
            
            let distance = length(endPoint - startPoint)
            let midpoint = (startPoint + endPoint) / 2
            
            let directionVector = normalize(endPoint - startPoint)
            
            let orientation: simd_quatf
            // Check for the edge case where the direction is nearly parallel to the Y-axis.
            if abs(dot(directionVector, [0, 1, 0])) > 0.99 {
                // If the line is almost vertical, use a simple rotation.
                orientation = simd_quatf(from: [0, 1, 0], to: directionVector)
            } else {
                orientation = simd_quatf(from: [0, 1, 0], to: directionVector)
            }
            
            if let lineAnchor = lineAnchors[detectionID] {
                // Update existing line
                if let lineModel = lineAnchor.children.first as? ModelEntity {
                    lineModel.transform.scale.y = distance
                }
                lineAnchor.transform.translation = midpoint
                lineAnchor.transform.rotation = orientation
            } else {
                // Create new line
                let lineMaterial = UnlitMaterial(color: .cyan.withAlphaComponent(0.5))
                let lineMesh = MeshResource.generateBox(width: 0.01, height: 1.0, depth: 0.01)
                let lineModel = ModelEntity(mesh: lineMesh, materials: [lineMaterial])
                lineModel.transform.scale.y = distance
                
                let lineAnchor = AnchorEntity()
                lineAnchor.addChild(lineModel)
                lineAnchor.transform.translation = midpoint
                lineAnchor.transform.rotation = orientation
                
                lineAnchors[detectionID] = lineAnchor
                arView.scene.addAnchor(lineAnchor)
            }
        }
        
        private func makeTextBlockEntity(label: String, distance: String) -> Entity {
            let textBlock = Entity()

            // Background plane
            let panelMesh = MeshResource.generatePlane(width: 0.2, height: 0.1, cornerRadius: 0.02)
            let panelMaterial = UnlitMaterial(color: .black.withAlphaComponent(0.6))
            let panel = ModelEntity(mesh: panelMesh, materials: [panelMaterial])
            textBlock.addChild(panel)

            // Label text
            let labelMesh = MeshResource.generateText(label, extrusionDepth: 0.005, font: .systemFont(ofSize: 0.04))
            let labelMaterial = SimpleMaterial(color: .white, isMetallic: false)
            let labelEntity = ModelEntity(mesh: labelMesh, materials: [labelMaterial])
            labelEntity.position = [0, 0.015, 0.005] // Position within the panel
            panel.addChild(labelEntity)

            // Distance text
            let distanceMesh = MeshResource.generateText(distance, extrusionDepth: 0.005, font: .systemFont(ofSize: 0.04))
            let distanceMaterial = SimpleMaterial(color: .yellow, isMetallic: false)
            let distanceEntity = ModelEntity(mesh: distanceMesh, materials: [distanceMaterial])
            distanceEntity.name = "distanceLabel"
            distanceEntity.position = [0, -0.025, 0.005] // Position within the panel
            panel.addChild(distanceEntity)

            return textBlock
        }

        private func createStickFigure(color: UIColor) -> ModelEntity {
            let person = ModelEntity()
            let material = SimpleMaterial(color: color, isMetallic: false)
            let head = ModelEntity(mesh: .generateSphere(radius: 0.1), materials: [material])
            head.position = [0, 0.5, 0]
            let torso = ModelEntity(mesh: .generateBox(width: 0.25, height: 0.4, depth: 0.1), materials: [material])
            torso.position = [0, 0.2, 0]
            person.addChild(head)
            person.addChild(torso)
            // Simplified for brevity
            return person
        }
        
        private func getColorForLabel(_ label: String) -> UIColor {
            switch label.lowercased() {
            case "person": return .red
            case "car", "truck", "bus": return .cyan
            case "bicycle", "motorbike": return .green
            default: return .purple
            }
        }
    }
}