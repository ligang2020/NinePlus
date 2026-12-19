import SceneKit
import UIKit
import simd

/// The charger and the charge port share the car's turntable coordinate space.
@MainActor
final class HighlandChargingStation {
    let node = SCNNode()
    init() {
        let shell = Self.material(UIColor(white: 0.78, alpha: 1), roughness: 0.40)
        let trim = Self.material(UIColor(white: 0.13, alpha: 1), roughness: 0.48)
        let rubber = Self.material(UIColor(white: 0.075, alpha: 1), roughness: 0.72)
        let mint = UIColor(red: 0.29, green: 0.96, blue: 0.72, alpha: 1)
        let indicator = Self.material(mint, roughness: 0.26)
        indicator.emission.contents = mint
        indicator.emission.intensity = 0.85

        // Keep the post near the rear quarter, inside the parked-car framing.
        let tower = SCNNode()
        tower.position = SCNVector3(-2.13, 0, -0.94)
        tower.eulerAngles.y = -0.59
        node.addChildNode(tower)
        Self.box(in: tower, size: SIMD3(0.27, 0.055, 0.21), at: SIMD3(0, 0.028, 0), radius: 0.022, material: trim)
        Self.box(in: tower, size: SIMD3(0.20, 0.97, 0.16), at: SIMD3(0, 0.53, 0), radius: 0.047, material: shell)
        Self.box(in: tower, size: SIMD3(0.145, 0.27, 0.022), at: SIMD3(0, 0.83, -0.076), radius: 0.015, material: trim)
        Self.box(in: tower, size: SIMD3(0.068, 0.011, 0.004), at: SIMD3(0, 0.907, -0.089), radius: 0.003, material: indicator)

        // The plug stays at the original vehicle port. Only the post and the
        // free span of the cable have moved; neither changes the camera.
        let port = SIMD3<Float>(-1.894, 0.865, -0.791)
        let plugTip = SIMD3<Float>(-1.93, 0.855, -0.955)
        let outlet = node.simdConvertPosition(SIMD3(0.055, 0.45, -0.085), from: tower)
        let low = SIMD3<Float>(-2.03, 0.19, -1.10)
        let points = Self.bezier(outlet, SIMD3(-2.10, 0.29, -1.13), SIMD3(-2.11, 0.19, -1.12), low)
            + Self.bezier(low, SIMD3(-1.91, 0.19, -1.07), SIMD3(-1.95, 0.72, -1.03), plugTip).dropFirst()
        let cable = SCNNode(geometry: Self.tube(points: points, radius: 0.015, material: rubber))
        cable.castsShadow = false
        node.addChildNode(cable)

        let plug = SCNNode()
        plug.simdPosition = (port + plugTip) * 0.5
        plug.look(at: SCNVector3(port.x, port.y, port.z))
        node.addChildNode(plug)
        Self.box(in: plug, size: SIMD3(0.073, 0.056, 0.18), at: .zero, radius: 0.017, material: trim)
        Self.box(in: plug, size: SIMD3(0.041, 0.005, 0.041), at: SIMD3(0, 0.029, -0.033), radius: 0.002, material: indicator)
    }

    private static func material(_ color: UIColor, roughness: CGFloat) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = color
        material.roughness.contents = roughness
        return material
    }

    private static func box(in parent: SCNNode, size: SIMD3<Float>, at position: SIMD3<Float>,
                            radius: CGFloat, material: SCNMaterial) {
        let shape = SCNBox(width: CGFloat(size.x), height: CGFloat(size.y), length: CGFloat(size.z), chamferRadius: radius)
        shape.firstMaterial = material
        let node = SCNNode(geometry: shape)
        node.simdPosition = position
        node.castsShadow = false
        parent.addChildNode(node)
    }

    private static func bezier(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>, _ d: SIMD3<Float>) -> [SIMD3<Float>] {
        (0...28).map { step in
            let t = Float(step) / 28
            let u = 1 - t
            return a * (u * u * u) + b * (3 * u * u * t) + c * (3 * u * t * t) + d * (t * t * t)
        }
    }

    private static func tube(points: [SIMD3<Float>], radius: Float, material: SCNMaterial) -> SCNGeometry {
        let sides = 10
        var vertices = [SCNVector3]()
        var normals = [SCNVector3]()
        var triangles = [UInt16]()
        for index in points.indices {
            let tangent = simd_normalize(points[min(index + 1, points.count - 1)] - points[max(index - 1, 0)])
            let u = simd_normalize(simd_cross(tangent, SIMD3(1, 0, 0)))
            let v = simd_cross(tangent, u)
            for side in 0..<sides {
                let angle = 2 * Float.pi * Float(side) / Float(sides)
                let normal = u * cos(angle) + v * sin(angle)
                let point = points[index] + normal * radius
                vertices.append(SCNVector3(point.x, point.y, point.z))
                normals.append(SCNVector3(normal.x, normal.y, normal.z))
                guard index > 0 else { continue }
                let a = UInt16((index - 1) * sides + side)
                let b = UInt16((index - 1) * sides + (side + 1) % sides)
                let c = UInt16(index * sides + side)
                let d = UInt16(index * sides + (side + 1) % sides)
                triangles += [a, b, c, b, d, c]
            }
        }
        let element = SCNGeometryElement(indices: triangles, primitiveType: .triangles)
        let geometry = SCNGeometry(sources: [.init(vertices: vertices), .init(normals: normals)], elements: [element])
        geometry.firstMaterial = material
        return geometry
    }
}

@MainActor
final class HighlandDrivingEffects {
    let node = SCNNode()
    private let road = SCNNode()
    private let wind = SCNNode()
    private let laneCycle: Float = 13.2
    private let laneStart: Float = 6.6

    init() {
        node.isHidden = true
        node.addChildNode(road)
        node.addChildNode(wind)

        let marking = SCNMaterial()
        marking.lightingModel = .constant
        marking.diffuse.contents = UIColor(red: 0.92, green: 0.93, blue: 0.90, alpha: 1)
        marking.blendMode = .alpha
        marking.writesToDepthBuffer = false
        let dash = SCNPlane(width: 1.32, height: 0.095)
        dash.firstMaterial = marking
        for side: Float in [-1.57, 1.57] {
            for index in 0..<6 {
                let stripe = SCNNode(geometry: dash)
                let offset = Float(index) * laneCycle / 6 + 0.65
                stripe.eulerAngles.x = -.pi / 2
                stripe.position = SCNVector3(laneStart - offset, -0.013, side)
                stripe.opacity = Self.stripeOpacity(offset, cycle: laneCycle)
                stripe.renderingOrder = -24
                stripe.castsShadow = false
                road.addChildNode(stripe)
                let start = laneStart, cycle = laneCycle
                let loop = SCNAction.customAction(duration: Double(cycle)) { stripe, elapsed in
                    let phase = (offset + Float(elapsed)).truncatingRemainder(dividingBy: cycle)
                    stripe.simdPosition.x = start - phase
                    stripe.opacity = Self.stripeOpacity(phase, cycle: cycle)
                }
                stripe.runAction(.repeatForever(loop), forKey: "road")
            }
        }

        let air = SCNMaterial()
        air.lightingModel = .constant
        air.diffuse.contents = UIColor(red: 0.78, green: 0.88, blue: 1, alpha: 1)
        air.blendMode = .add
        air.writesToDepthBuffer = false
        let streak = SCNCapsule(capRadius: 0.006, height: 0.74)
        streak.radialSegmentCount = 6
        streak.heightSegmentCount = 1
        streak.firstMaterial = air
        for index in 0..<8 {
            let line = SCNNode(geometry: streak)
            line.eulerAngles.z = .pi / 2
            line.simdPosition.y = 0.40 + Float(index % 3) * 0.32
            line.simdPosition.z = (index < 4 ? -1 : 1) * (1.19 + Float(index % 3) * 0.11)
            line.castsShadow = false
            wind.addChildNode(line)
            let offset = (Float(index) * 2.22).truncatingRemainder(dividingBy: 5.8)
            line.simdPosition.x = 2.8 - offset
            let loop = SCNAction.customAction(duration: 5.8) { line, elapsed in
                let phase = (offset + Float(elapsed)).truncatingRemainder(dividingBy: 5.8) / 5.8
                line.simdPosition.x = 2.8 - 5.8 * phase
                line.opacity = CGFloat(sin(Float.pi * phase)) * 0.27
            }
            line.runAction(.repeatForever(loop), forKey: "wind")
        }
        setDrive(active: false, metersPerSecond: 0, isDay: true)
    }

    private nonisolated static func stripeOpacity(_ phase: Float, cycle: Float) -> CGFloat {
        CGFloat(max(0, min(1, phase / 2.4, (cycle - phase) / 2.4))) * 0.78
    }

    func setDrive(active: Bool, metersPerSecond: Double, isDay: Bool) {
        let moving = active && metersPerSecond > 0
        node.isHidden = !active
        node.isPaused = !moving
        wind.isHidden = !moving
        road.opacity = isDay ? 0.82 : 0.68
        guard moving else { return }
        let roadSpeed = CGFloat(metersPerSecond)
        let windSpeed = CGFloat(max(3, min(18, metersPerSecond * 0.96)))
        // Keep the action phase as the GPS speed changes.
        for stripe in road.childNodes { stripe.action(forKey: "road")?.speed = roadSpeed }
        for line in wind.childNodes { line.action(forKey: "wind")?.speed = windSpeed }
    }
}
