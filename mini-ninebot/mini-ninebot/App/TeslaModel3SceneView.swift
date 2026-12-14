import CoreLocation
import SceneKit
import SwiftUI
import UIKit

enum TeslaWeather: String, CaseIterable, Identifiable {
    case clear, cloudy, drizzle, rain, ice, snow, blizzard, storm
    var id: String { rawValue }
    var isWet: Bool { self == .rain || self == .drizzle || self == .ice || self == .storm }
    var title: String {
        switch self {
        case .clear: "晴天"
        case .cloudy: "多云"
        case .drizzle: "毛毛雨"
        case .rain: "下雨"
        case .ice: "冻雨 / 路面结冰"
        case .snow: "下雪"
        case .blizzard: "暴风雪"
        case .storm: "暴雨"
        }
    }
    var systemImage: String {
        switch self {
        case .clear: "sun.max.fill"
        case .cloudy: "cloud.fill"
        case .drizzle: "cloud.drizzle.fill"
        case .rain: "cloud.rain.fill"
        case .ice: "cloud.sleet.fill"
        case .snow: "snowflake"
        case .blizzard: "wind.snow"
        case .storm: "cloud.bolt.rain.fill"
        }
    }
    var tint: Color {
        switch self {
        case .clear: Color(red: 0.96, green: 0.72, blue: 0.22)
        case .cloudy: .gray
        case .drizzle: .cyan
        case .rain: Color(red: 0.30, green: 0.68, blue: 1)
        case .ice: Color(red: 0.55, green: 0.84, blue: 1)
        case .snow: .white
        case .blizzard, .storm: .purple
        }
    }
}

struct TeslaModel3SceneView: UIViewRepresentable {
    var isDriving: Bool
    var speed: Double? = nil
    var isCharging: Bool
    var weather: TeslaWeather?
    var isDay: Bool = true
    var entranceID: Int? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        view.backgroundColor = .clear
        view.isOpaque = false
        view.antialiasingMode = .multisampling2X
        view.isUserInteractionEnabled = false
        view.scene = context.coordinator.scene
        view.pointOfView = context.coordinator.camera
        updateUIView(view, context: context)
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        context.coordinator.update(
            view, driving: isDriving, speed: speed, charging: isCharging, weather: weather,
            isDay: isDay, motion: !reduceMotion && scenePhase == .active, entranceID: entranceID
        )
    }

    @MainActor
    final class Coordinator {
        let scene = SCNScene()
        let camera = SCNNode()
        private let mesh = HighlandMesh()
        private let rig = SCNNode()
        private let target = SCNNode()
        private let floor = SCNFloor()
        private let key = SCNLight()
        private let fill = SCNLight()
        private let charge = SCNLight()
        private var spotlights = [SCNLight]()
        private var rings = [SCNNode]()
        private var lastEntranceID: Int?
        private var lastAppearance: Appearance?
        private var spinDuration: Double?

        private struct Appearance: Equatable {
            let driving: Bool
            let charging: Bool
            let weather: TeslaWeather?
            let isDay: Bool
            let motion: Bool
        }

        init() {
            scene.lightingEnvironment.contents = Self.studioEnvironment()
            scene.lightingEnvironment.intensity = 0.9
            scene.background.contents = UIColor.clear
            scene.rootNode.addChildNode(rig)
            if let mesh { rig.addChildNode(mesh.car) }

            target.position = SCNVector3(0, 0.58, 0)
            scene.rootNode.addChildNode(target)
            camera.camera = SCNCamera()
            camera.camera?.fieldOfView = 41
            camera.camera?.projectionDirection = .horizontal
            camera.camera?.wantsHDR = true
            camera.camera?.bloomIntensity = 0.32
            camera.camera?.bloomThreshold = 0.9
            camera.position = SCNVector3(4.65, 1.92, 5.8)
            let lookAt = SCNLookAtConstraint(target: target)
            lookAt.isGimbalLockEnabled = true
            camera.constraints = [lookAt]
            scene.rootNode.addChildNode(camera)

            let ground = SCNNode(geometry: floor)
            floor.reflectivity = 0.18
            floor.reflectionFalloffStart = 0.3
            floor.reflectionFalloffEnd = 2.8
            floor.reflectionResolutionScaleFactor = 0.5
            floor.firstMaterial?.diffuse.contents = UIColor(red: 0.04, green: 0.055, blue: 0.075, alpha: 1)
            ground.position.y = -0.012
            scene.rootNode.addChildNode(ground)

            key.type = .directional
            key.castsShadow = true
            key.shadowRadius = 5
            key.shadowSampleCount = 8
            key.shadowColor = UIColor.black.withAlphaComponent(0.6)
            let keyNode = SCNNode()
            keyNode.light = key
            keyNode.eulerAngles = SCNVector3(-0.95, 0.62, 0)
            scene.rootNode.addChildNode(keyNode)

            fill.type = .directional
            fill.color = UIColor(red: 0.52, green: 0.77, blue: 1, alpha: 1)
            let fillNode = SCNNode()
            fillNode.light = fill
            fillNode.eulerAngles = SCNVector3(-0.45, -2.5, 0)
            scene.rootNode.addChildNode(fillNode)

            for z: Float in [-0.66, 0.66] {
                let light = SCNLight()
                light.type = .spot
                light.spotInnerAngle = 17
                light.spotOuterAngle = 38
                light.attenuationStartDistance = 0.1
                light.attenuationEndDistance = 6
                light.color = UIColor(red: 0.74, green: 0.89, blue: 1, alpha: 1)
                let node = SCNNode()
                node.light = light
                node.position = SCNVector3(2.29, 0.62, z)
                node.eulerAngles = SCNVector3(-0.17, -Float.pi / 2, 0)
                rig.addChildNode(node)
                spotlights.append(light)
            }

            charge.type = .omni
            charge.color = UIColor(red: 0.15, green: 1, blue: 0.71, alpha: 1)
            charge.attenuationEndDistance = 3.5
            let charger = SCNNode()
            charger.position = SCNVector3(-1.8, 0.28, 1.28)
            charger.light = charge
            scene.rootNode.addChildNode(charger)

            for _ in 0..<3 {
                let band = SCNTorus(ringRadius: 1.05, pipeRadius: 0.006)
                let material = SCNMaterial()
                material.lightingModel = .constant
                material.diffuse.contents = UIColor(red: 0.43, green: 1, blue: 0.78, alpha: 1)
                material.blendMode = .add
                material.writesToDepthBuffer = false
                band.firstMaterial = material
                let node = SCNNode(geometry: band)
                node.position.y = 0.014
                scene.rootNode.addChildNode(node)
                rings.append(node)
            }
        }

        func update(_ view: SCNView, driving: Bool, speed: Double?, charging: Bool,
                    weather: TeslaWeather?, isDay: Bool, motion: Bool, entranceID: Int?) {
            let appearance = Appearance(driving: driving, charging: charging, weather: weather, isDay: isDay, motion: motion)
            if lastAppearance != appearance {
                let previous = lastAppearance
                lastAppearance = appearance
                let clear = weather == .clear || weather == nil
                key.intensity = isDay ? (clear ? 1020 : 720) : 380
                key.color = clear && isDay ? UIColor(red: 1, green: 0.91, blue: 0.77, alpha: 1) : .white
                fill.intensity = isDay ? 460 : 580
                floor.reflectivity = weather?.isWet == true ? 0.36 : 0.12
                mesh?.paint.forEach { $0.roughness.contents = weather?.isWet == true ? 0.14 : 0.23 }
                mesh?.lamps.forEach { $0.emission.intensity = driving ? 1.65 : 0.04 }
                spotlights.forEach { $0.intensity = driving ? 1250 : 0 }
                charge.intensity = charging ? 150 : 0
                if previous?.charging != charging || previous?.motion != motion {
                    setChargeAnimation(charging: charging, motion: motion)
                }
            }

            if motion, let entranceID, entranceID != lastEntranceID {
                lastEntranceID = entranceID
                rig.removeAction(forKey: "arrival")
                rig.position = SCNVector3(-2.7, 0, -0.2)
                rig.eulerAngles.y = -0.11
                let approach = SCNAction.customAction(duration: 1.35) { node, elapsed in
                    let progress = min(max(Double(elapsed) / 1.35, 0), 1)
                    let remaining = Float(pow(1 - progress, 3))
                    node.position = SCNVector3(-2.7 * remaining, 0, -0.2 * remaining)
                    node.eulerAngles.y = -0.11 * remaining
                }
                rig.runAction(approach, forKey: "arrival")
                if !driving {
                    for wheel in mesh?.wheels ?? [] {
                        let roll = SCNAction.rotateBy(x: 0, y: 0, z: -2.7 / 0.34, duration: 1.35)
                        roll.timingMode = .easeOut
                        wheel.runAction(roll, forKey: "rollIn")
                    }
                }
            }

            if !motion {
                rig.removeAction(forKey: "arrival")
                rig.position = SCNVector3Zero
                rig.eulerAngles.y = 0
                mesh?.wheels.forEach { $0.removeAction(forKey: "rollIn") }
            }

            // Quantizing updates prevents jitter when the GPS speed fluctuates.
            let roundedSpeed = ((max(0, min(speed ?? 15, 120)) / 2).rounded() * 2)
            let duration = driving && motion && roundedSpeed > 0 ? 2.0 * Double.pi * 0.34 / (roundedSpeed / 3.6) : nil
            if spinDuration != duration {
                spinDuration = duration
                for wheel in mesh?.wheels ?? [] {
                    wheel.removeAction(forKey: "drive")
                    if let duration {
                        wheel.removeAction(forKey: "rollIn")
                        let rotation = SCNAction.rotateBy(x: 0, y: 0, z: -2 * CGFloat.pi, duration: duration)
                        wheel.runAction(.repeatForever(rotation), forKey: "drive")
                    }
                }
            }
            view.preferredFramesPerSecond = driving || rig.action(forKey: "arrival") != nil ? 60 : 30
            view.rendersContinuously = false
            view.isPlaying = motion
        }

        private func setChargeAnimation(charging: Bool, motion: Bool) {
            for (index, node) in rings.enumerated() {
                node.removeAllActions()
                node.opacity = 0
                guard charging else { continue }
                node.scale = SCNVector3(1.12 + Float(index) * 0.20, 1, 0.7 + Float(index) * 0.14)
                if motion {
                    let reset = SCNAction.run { node in
                        node.scale = SCNVector3(1.0, 1, 0.62)
                        node.opacity = 0.63
                    }
                    let spread = SCNAction.scale(by: 2.5, duration: 2.4)
                    let fade = SCNAction.fadeOut(duration: 2.4)
                    let wave = SCNAction.sequence([reset, .group([spread, fade])])
                    node.runAction(.sequence([.wait(duration: Double(index) * 0.8), .repeatForever(wave)]))
                } else {
                    node.opacity = 0.38 - CGFloat(index) * 0.1
                }
            }
        }

        private static func studioEnvironment() -> UIImage {
            let size = CGSize(width: 512, height: 256)
            return UIGraphicsImageRenderer(size: size).image { context in
                UIColor(red: 0.15, green: 0.19, blue: 0.26, alpha: 1).setFill()
                context.fill(CGRect(origin: .zero, size: size))
                UIColor(white: 0.92, alpha: 1).setFill()
                context.fill(CGRect(x: 35, y: 38, width: 240, height: 20))
                context.fill(CGRect(x: 354, y: 100, width: 116, height: 8))
                UIColor(red: 0.43, green: 0.62, blue: 0.88, alpha: 1).setFill()
                context.fill(CGRect(x: 45, y: 98, width: 138, height: 40))
            }
        }
    }
}

struct TeslaWeatherOverlay: View {
    let weather: TeslaWeather?
    let detailed: NinebotWeather?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let weather {
                if weather == .storm || weather == .blizzard {
                    LinearGradient(colors: [Color.indigo.opacity(0.22), .clear, .black.opacity(0.25)], startPoint: .top, endPoint: .bottom)
                } else if weather == .ice {
                    LinearGradient(colors: [Color.cyan.opacity(0.18), .clear, Color.blue.opacity(0.12)], startPoint: .top, endPoint: .bottom)
                } else if weather == .cloudy {
                    LinearGradient(colors: [Color.blue.opacity(0.12), .clear, Color.gray.opacity(0.12)], startPoint: .top, endPoint: .bottom)
                }
                if [.rain, .drizzle, .ice, .storm, .snow, .blizzard].contains(weather) {
                    TimelineView(.animation(minimumInterval: reduceMotion ? 1 : 1.0 / 30, paused: reduceMotion)) { timeline in
                        Canvas { context, size in draw(weather, context: context, size: size, time: timeline.date.timeIntervalSinceReferenceDate) }
                    }
                }
                Label(detailed?.title ?? weather.title, systemImage: weather.systemImage)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white).padding(.horizontal, 10).padding(.vertical, 7)
                    .background(.black.opacity(0.42), in: Capsule()).padding(12)
            }
        }
        .allowsHitTesting(false)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func draw(_ weather: TeslaWeather, context: GraphicsContext, size: CGSize, time: Double) {
        if [.rain, .drizzle, .ice, .storm].contains(weather) {
            let count = weather == .storm ? 82 : (weather == .drizzle ? 24 : (weather == .ice ? 36 : 48))
            for index in 0..<count {
                let seed = Double((index * 47) % 101) / 100
                let x = CGFloat((index * 71) % 100) / 100 * size.width
                let travel = (time * (weather == .storm ? 235 : weather == .drizzle ? 92 : 155) + seed * size.height * 1.7).truncatingRemainder(dividingBy: size.height + 50)
                var path = Path()
                path.move(to: CGPoint(x: x, y: CGFloat(travel) - 25))
                path.addLine(to: CGPoint(x: x - (weather == .storm ? 24 : 12), y: CGFloat(travel) + (weather == .drizzle ? 14 : 33)))
                context.stroke(path, with: .color(.white.opacity(weather == .storm ? 0.32 : (weather == .ice ? 0.34 : 0.19))), lineWidth: 0.9)
            }
        } else {
            let blizzard = weather == .blizzard
            for index in 0..<(blizzard ? 90 : 32) {
                let seed = Double((index * 37) % 101) / 100
                let x = CGFloat((index * 61) % 100) / 100 * size.width
                let travel = (time * (blizzard ? 72 : 23) + seed * size.height * 1.5).truncatingRemainder(dividingBy: size.height + 22)
                let diameter = 1.7 + CGFloat(index % 4)
                let rect = CGRect(x: x, y: CGFloat(travel) - 12, width: diameter, height: diameter)
                context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(blizzard ? 0.8 : 0.58)))
            }
        }
    }
}
