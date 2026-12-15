import SceneKit
import UIKit
import simd

/// The charger and the charge port share the car's turntable coordinate space.
@MainActor
final class HighlandChargingStation {
    let node = SCNNode()
    let light = SCNLight()
    private let pulses = SCNNode()

    init() {
        node.isHidden = true
        let shell = Self.material(UIColor(white: 0.60, alpha: 1), roughness: 0.36)
        let trim = Self.material(UIColor(white: 0.10, alpha: 1), roughness: 0.48)
        let rubber = Self.material(UIColor(white: 0.045, alpha: 1), roughness: 0.72)
        let mint = UIColor(red: 0.24, green: 1, blue: 0.72, alpha: 1)
        let indicator = Self.material(mint, roughness: 0.28)
        indicator.emission.contents = mint
        indicator.emission.intensity = 0.9

        let tower = SCNNode()
        tower.position = SCNVector3(-2.30, 0, -1.86)
        tower.eulerAngles.y = -0.59
        node.addChildNode(tower)
        Self.box(in: tower, size: SIMD3(0.35, 0.07, 0.25), at: SIMD3(0, 0.035, 0), radius: 0.027, material: trim)
        Self.box(in: tower, size: SIMD3(0.26, 1.30, 0.19), at: SIMD3(0, 0.69, 0), radius: 0.060, material: shell)
        Self.box(in: tower, size: SIMD3(0.193, 0.43, 0.033), at: SIMD3(0, 1.06, -0.088), radius: 0.015, material: trim)
        Self.box(in: tower, size: SIMD3(0.108, 0.096, 0.006), at: SIMD3(0, 1.12, -0.108), radius: 0.012, material: rubber)
        Self.box(in: tower, size: SIMD3(0.075, 0.009, 0.006), at: SIMD3(0, 1.19, -0.110), radius: 0.003, material: indicator)

        // The Model 3 port sits at the outer edge of the left rear light.
        let port = SIMD3<Float>(-1.894, 0.865, -0.791)
        let plugTip = SIMD3<Float>(-1.93, 0.855, -0.955)
        let outlet = node.simdConvertPosition(SIMD3(0, 0.59, -0.095), from: tower)
        let low = SIMD3<Float>(-1.93, 0.108, -1.58)
        let points = Self.bezier(outlet, SIMD3(-2.11, 0.40, -2.04), SIMD3(-2.17, 0.108, -1.79), low)
            + Self.bezier(low, SIMD3(-1.69, 0.108, -1.37), SIMD3(-1.98, 0.82, -1.14), plugTip).dropFirst()
        let cable = SCNNode(geometry: Self.tube(points: points, radius: 0.019, material: rubber))
        node.addChildNode(cable)

        let plug = SCNNode()
        plug.simdPosition = (port + plugTip) * 0.5
        plug.look(at: SCNVector3(port.x, port.y, port.z))
        node.addChildNode(plug)
        Self.box(in: plug, size: SIMD3(0.088, 0.061, 0.18), at: .zero, radius: 0.022, material: trim)
        Self.box(in: plug, size: SIMD3(0.052, 0.005, 0.047), at: SIMD3(0, 0.031, -0.035), radius: 0.002, material: indicator)

        light.type = .omni
        light.color = mint
        light.attenuationStartDistance = 0
        light.attenuationEndDistance = 1.6
        let lightNode = SCNNode()
        lightNode.simdPosition = port + SIMD3(0, 0.045, -0.12)
        lightNode.light = light
        node.addChildNode(lightNode)

        // Short glowing segments follow the cable, with overlapping fades at each end.
        let glow = SCNMaterial()
        glow.lightingModel = .constant
        glow.diffuse.contents = mint
        glow.emission.contents = mint
        glow.emission.intensity = 1.4
        glow.blendMode = .add
        glow.writesToDepthBuffer = false
        let lengths = zip(points, points.dropFirst()).reduce(into: [Float(0)]) { sums, pair in
            sums.append(sums[sums.count - 1] + simd_distance(pair.0, pair.1))
        }
        let pulseLength: Float = 0.19
        let totalLength = lengths[lengths.count - 1]
        for index in 0..<3 {
            let packet = SCNNode()
            for dotIndex in 0..<8 {
                let dot = SCNSphere(radius: CGFloat(0.025 - Float(dotIndex) * 0.0014))
                dot.segmentCount = 8
                dot.firstMaterial = glow
                let marker = SCNNode(geometry: dot)
                marker.castsShadow = false
                marker.renderingOrder = 2
                packet.addChildNode(marker)
            }
            pulses.addChildNode(packet)
            let travel = SCNAction.customAction(duration: 1.55) { packet, elapsed in
                let phase = (Float(elapsed) / 1.55 + Float(index) / 3).truncatingRemainder(dividingBy: 1)
                let head = phase * (totalLength + pulseLength)
                for (dotIndex, dot) in packet.childNodes.enumerated() {
                    let distance = head - pulseLength * Float(dotIndex) / 7
                    let opacity = max(0, min(1, distance / 0.09, (totalLength - distance) / 0.09))
                    dot.opacity = CGFloat(opacity * (1 - Float(dotIndex) * 0.085))
                    guard opacity > 0, let end = lengths.firstIndex(where: { $0 >= distance }) else { continue }
                    let start = end - 1
                    let fraction = (distance - lengths[start]) / (lengths[end] - lengths[start])
                    dot.simdPosition = points[start] + (points[end] - points[start]) * fraction
                }
            }
            packet.runAction(.repeatForever(travel))
        }
        node.addChildNode(pulses)
        setActive(false, motion: false)
    }

    func setActive(_ active: Bool, motion: Bool) {
        node.isHidden = !active
        light.intensity = active ? 55 : 0
        pulses.isHidden = !active || !motion
        pulses.isPaused = pulses.isHidden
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
