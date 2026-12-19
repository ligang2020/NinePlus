import SceneKit
import UIKit

enum HighlandPanel: String, CaseIterable, Identifiable {
    case frontLeft, frontRight, rearLeft, rearRight, frunk, trunk

    var id: Self { self }

    var title: String {
        switch self {
        case .frontLeft: "左前门"
        case .frontRight: "右前门"
        case .rearLeft: "左后门"
        case .rearRight: "右后门"
        case .frunk: "前备厢"
        case .trunk: "尾门"
        }
    }

    var openRotation: SCNVector3 {
        switch self {
        case .frontLeft: SCNVector3(0, -Float.pi / 3, 0)
        case .frontRight: SCNVector3(0, Float.pi / 3, 0)
        case .rearLeft: SCNVector3(0, -Float.pi / 3.5, 0)
        case .rearRight: SCNVector3(0, Float.pi / 3.5, 0)
        case .frunk: SCNVector3(0, 0, Float.pi / 3.2)
        case .trunk: SCNVector3(0, 0, -Float.pi / 2.6)
        }
    }
}

struct HighlandCabin: Equatable {
    var openPanels: Set<HighlandPanel> = []
    var screenOn = false
}

/// Mesh and texture data from the bundled CC BY 4.0 Highland model.
@MainActor
struct HighlandMesh {
    private struct Manifest: Decodable {
        let mesh: [Part]
        let textures: [[Int]]
        let pivots: [[Float]]
        let hinges: [String: [Float]]
        let materials: [Material]
    }

    private struct Part: Decodable {
        let part: String
        let material: Int
        let vertices: [Int]
        let indices: [Int]
    }

    private struct Texture: Decodable { let index: Int }

    private struct Material: Decodable {
        struct Surface: Decodable {
            let baseColorFactor: [CGFloat]?
            let baseColorTexture: Texture?
            let metallicFactor: CGFloat?
            let roughnessFactor: CGFloat?
        }
        let pbrMetallicRoughness: Surface
        let alphaMode: String?
        let normalTexture: Texture?
    }

    let car = SCNNode()
    let wheels: [SCNNode] = (0..<4).map { _ in SCNNode() }
    var panels: [HighlandPanel: SCNNode] = [:]
    var screen: SCNMaterial?
    var lamps = [SCNMaterial]()
    var headlightLenses = [SCNMaterial]()
    var tailLamps = [SCNMaterial]()
    var glass = [SCNMaterial]()
    var paint = [SCNMaterial]()

    // Each view owns its node hierarchy and editable materials. Mesh buffers and
    // source textures can be shared without rebuilding them for the editor.
    private struct Assets {
        let manifest: Manifest
        let textures: [UIImage?]
        let sources: [[SCNGeometrySource]]
        let elements: [SCNGeometryElement]
    }

    private static let assets: Assets? = {
        guard let data = NSDataAsset(name: "HighlandModel")?.data, data.count > 4 else { return nil }
        let length = data.withUnsafeBytes { Int(UInt32(littleEndian: $0.loadUnaligned(as: UInt32.self))) }
        guard length <= data.count - 4,
              let manifest = try? JSONDecoder().decode(Manifest.self, from: data.subdata(in: 4..<(4 + length))) else {
            return nil
        }
        let start = 4 + length
        func bytes(_ span: [Int]) -> Data { data.subdata(in: (start + span[0])..<(start + span[0] + span[1])) }
        let textures = manifest.textures.map { UIImage(data: bytes($0)) }

        let buffers = manifest.mesh.map { part in
            let vertexData = bytes(part.vertices)
            let indices = bytes(part.indices)
            let count = vertexData.count / 32
            let sources = [
                SCNGeometrySource(data: vertexData, semantic: .vertex, vectorCount: count, usesFloatComponents: true, componentsPerVector: 3, bytesPerComponent: 4, dataOffset: 0, dataStride: 32),
                SCNGeometrySource(data: vertexData, semantic: .normal, vectorCount: count, usesFloatComponents: true, componentsPerVector: 3, bytesPerComponent: 4, dataOffset: 12, dataStride: 32),
                SCNGeometrySource(data: vertexData, semantic: .texcoord, vectorCount: count, usesFloatComponents: true, componentsPerVector: 2, bytesPerComponent: 4, dataOffset: 24, dataStride: 32),
            ]
            let element = SCNGeometryElement(data: indices, primitiveType: .triangles, primitiveCount: indices.count / 6, bytesPerIndex: 2)
            return (sources, element)
        }
        return Assets(manifest: manifest, textures: textures, sources: buffers.map(\.0), elements: buffers.map(\.1))
    }()

    init?() {
        guard let assets = Self.assets else { return nil }
        let manifest = assets.manifest
        let textures = assets.textures
        for (wheel, pivot) in zip(wheels, manifest.pivots) {
            wheel.position = SCNVector3(pivot[0], pivot[1], pivot[2])
            car.addChildNode(wheel)
        }

        for panel in HighlandPanel.allCases {
            guard let pivot = manifest.hinges[panel.rawValue], pivot.count == 3 else { continue }
            let node = SCNNode()
            node.name = panel.rawValue
            node.position = SCNVector3(pivot[0], pivot[1], pivot[2])
            car.addChildNode(node)
            panels[panel] = node
        }

        var materials = [String: SCNMaterial]()
        for (index, part) in manifest.mesh.enumerated() {
            let isTailLamp = part.part == "taillight"
            let isLamp = part.part == "headlight"
            let isScreen = part.part == "screen"
            let isDoorGlass = manifest.materials[part.material].alphaMode == "BLEND" && HighlandPanel(rawValue: part.part) != nil
            let key = isTailLamp || isLamp || isScreen || part.part == "headlightLens" || isDoorGlass
                ? "\(part.material)-\(part.part)" : String(part.material)
            let material: SCNMaterial
            if let existing = materials[key] {
                material = existing
            } else {
                let source = manifest.materials[part.material]
                let surface = source.pbrMetallicRoughness
                material = SCNMaterial()
                material.lightingModel = .physicallyBased
                material.isDoubleSided = true
                material.metalness.contents = surface.metallicFactor ?? 0.6
                material.roughness.contents = max(surface.roughnessFactor ?? 0.45, 0.18)
                if let texture = surface.baseColorTexture, let image = textures[texture.index] {
                    material.diffuse.contents = image
                } else if let rgba = surface.baseColorFactor {
                    material.diffuse.contents = UIColor(red: rgba[0], green: rgba[1], blue: rgba[2], alpha: 1)
                }
                if let normal = source.normalTexture, let image = textures[normal.index] {
                    material.normal.contents = image
                }
                material.diffuse.wrapS = .repeat
                material.diffuse.wrapT = .repeat
                material.diffuse.mipFilter = .linear

                if source.alphaMode == "BLEND" {
                    material.diffuse.contents = UIColor(red: 0.021, green: 0.025, blue: 0.029, alpha: 1)
                    if part.part == "headlightLens" {
                        material.transparency = 0.35
                        material.writesToDepthBuffer = false
                    } else if HighlandPanel(rawValue: part.part) != nil {
                        material.transparency = surface.baseColorFactor?.last ?? 0.52
                        material.writesToDepthBuffer = false
                    }
                    material.metalness.contents = 0.04
                    material.roughness.contents = 0.22
                    if part.part == "headlightLens" {
                        headlightLenses.append(material)
                    } else {
                        glass.append(material)
                    }
                }
                // The exterior panels use material 9. Material 10 is used by the badges.
                if part.material == 9 {
                    material.normal.contents = nil
                    material.diffuse.contents = GaragePaint.color(GaragePaint.defaultHex)
                    material.metalness.contents = 0.08
                    material.roughness.contents = 0.41
                    material.clearCoat.contents = 0.18
                    material.clearCoatRoughness.contents = 0.36
                    paint.append(material)
                }
                if part.material == 10 {
                    material.diffuse.contents = UIColor(white: 0.49, alpha: 1)
                }
                if isLamp {
                    material.diffuse.contents = UIColor(red: 0.10, green: 0.11, blue: 0.12, alpha: 1)
                    material.metalness.contents = 0.18
                    material.roughness.contents = 0.31
                    material.emission.contents = UIColor(red: 0.74, green: 0.9, blue: 1, alpha: 1)
                    material.emission.intensity = 0
                    lamps.append(material)
                }
                if isTailLamp {
                    material.diffuse.contents = UIColor(red: 0.27, green: 0.010, blue: 0.024, alpha: 1)
                    material.metalness.contents = 0.1
                    material.roughness.contents = 0.23
                    material.clearCoat.contents = 0.7
                    material.emission.contents = UIColor(red: 1, green: 0.035, blue: 0.07, alpha: 1)
                    material.emission.intensity = 0
                    tailLamps.append(material)
                }
                if isScreen {
                    material.diffuse.contents = UIColor(white: 0.018, alpha: 1)
                    material.roughness.contents = 0.30
                    material.emission.contents = surface.baseColorTexture.flatMap { textures[$0.index] }
                    material.emission.intensity = 0
                    screen = material
                }
                materials[key] = material
            }

            let geometry = SCNGeometry(sources: assets.sources[index], elements: [assets.elements[index]])
            geometry.firstMaterial = material
            let node = SCNNode(geometry: geometry)
            if isScreen { node.name = part.part }
            if isTailLamp, let hinge = panels[.trunk] {
                // Converter keeps this light in body coordinates. Parent it to the lid.
                node.position = SCNVector3(-hinge.position.x, -hinge.position.y, -hinge.position.z)
                hinge.addChildNode(node)
            } else if part.part.hasPrefix("wheel"), let index = part.part.last?.wholeNumberValue {
                wheels[index].addChildNode(node)
            } else if let panel = HighlandPanel(rawValue: part.part), let hinge = panels[panel] {
                hinge.addChildNode(node)
            } else {
                car.addChildNode(node)
            }
        }
    }
}
