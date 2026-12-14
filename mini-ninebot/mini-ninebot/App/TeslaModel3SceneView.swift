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
    var entranceID: String? = nil
    var backdrop: GarageBackdrop = .studio
    var paintHex: Int = GaragePaint.defaultHex

    var paintFinish: GaragePaintFinish = .glossy

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        view.backgroundColor = .clear
        view.isOpaque = false
        view.antialiasingMode = .multisampling2X
        context.coordinator.installInteractions(on: view)
        view.scene = context.coordinator.scene
        view.pointOfView = context.coordinator.camera
        updateUIView(view, context: context)
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        context.coordinator.update(
            view, driving: isDriving, speed: speed, charging: isCharging, weather: weather,
            isDay: isDay, motion: !reduceMotion && scenePhase == .active, entranceID: entranceID,
            backdrop: backdrop, paintHex: paintHex, paintFinish: paintFinish
        )
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        let scene = SCNScene()
        let camera = SCNNode()
        private let mesh = HighlandMesh()
        private let rig = SCNNode()
        private let target = SCNNode()
        private let turntable = SCNNode()
        private let floor = SCNMaterial()
        private let contact = SCNNode()
        private static let asphaltTexture = UIImage(named: "GarageAsphalt")
        private static let snowTexture = UIImage(named: "GarageSnow")
        private var allowsMomentum = true
        private var heading: CGFloat = 0
        private var lastPaint: PaintAppearance?
        private let key = SCNLight()
        private let fill = SCNLight()
        private let charge = SCNLight()
        private var spotlights = [SCNLight]()
        private var rings = [SCNNode]()
        private var lastEntranceID: String?
        private var lastAppearance: Appearance?
        private var spinDuration: Double?

        private struct PaintAppearance: Equatable {
            let hex: Int
            let finish: GaragePaintFinish
            let weather: TeslaWeather?
            let isDay: Bool
        }

        private struct Appearance: Equatable {
            let driving: Bool
            let charging: Bool
            let weather: TeslaWeather?
            let isDay: Bool
            let motion: Bool
            let backdrop: GarageBackdrop
        }

        override init() {
            super.init()
            scene.lightingEnvironment.contents = Self.studioEnvironment(tint: GarageBackdrop.studio.reflectionTint, isDay: false)
            scene.lightingEnvironment.intensity = 0.36
            scene.background.contents = UIColor.clear
            scene.rootNode.addChildNode(rig)
            rig.addChildNode(turntable)
            if let mesh { turntable.addChildNode(mesh.car) }

            target.position = SCNVector3(0, 0.35, 0)
            scene.rootNode.addChildNode(target)
            camera.camera = SCNCamera()
            camera.camera?.fieldOfView = 38
            camera.camera?.projectionDirection = .horizontal
            camera.camera?.wantsHDR = true
            camera.camera?.bloomIntensity = 0.08
            camera.camera?.bloomThreshold = 1.25
            camera.position = SCNVector3(5.7, 2.45, -6.5)
            let lookAt = SCNLookAtConstraint(target: target)
            lookAt.isGimbalLockEnabled = true
            camera.constraints = [lookAt]
            scene.rootNode.addChildNode(camera)

            let ground = SCNPlane(width: 12, height: 11)
            // The matte texture includes a soft falloff to blend into the SwiftUI backdrop.
            // Contact planes below handle grounding without highlights around the faded edge.
            floor.lightingModel = .constant
            floor.diffuse.contents = Self.asphaltTexture
            floor.diffuse.mipFilter = .linear
            floor.blendMode = .alpha
            floor.writesToDepthBuffer = false
            floor.shaderModifiers = [.surface: Self.stageSurface]
            ground.firstMaterial = floor
            let groundNode = SCNNode(geometry: ground)
            groundNode.eulerAngles.x = -.pi / 2
            groundNode.position.y = -0.017
            groundNode.renderingOrder = -30
            groundNode.castsShadow = false
            scene.rootNode.addChildNode(groundNode)

            // Layer chassis and tyre contact shadows on the same plane as the asphalt.
            let shadowMaterial = SCNMaterial()
            shadowMaterial.lightingModel = .constant
            shadowMaterial.diffuse.contents = Self.contactShadow()
            shadowMaterial.blendMode = .alpha
            shadowMaterial.writesToDepthBuffer = false
            let shadow = SCNPlane(width: 5.5, height: 2.9)
            shadow.firstMaterial = shadowMaterial
            contact.geometry = shadow
            contact.eulerAngles.x = -.pi / 2
            contact.position.y = -0.012
            contact.renderingOrder = -20
            contact.castsShadow = false
            turntable.addChildNode(contact)
            for wheel in mesh?.wheels ?? [] {
                let tirePatch = SCNPlane(width: 0.96, height: 0.62)
                tirePatch.firstMaterial = shadowMaterial
                let patch = SCNNode(geometry: tirePatch)
                patch.position = SCNVector3(wheel.position.x, -0.010, wheel.position.z)
                patch.eulerAngles.x = -.pi / 2
                patch.castsShadow = false
                patch.renderingOrder = -15
                turntable.addChildNode(patch)
            }

            key.type = .spot
            key.spotInnerAngle = 44
            key.spotOuterAngle = 85
            key.attenuationStartDistance = 5
            key.attenuationEndDistance = 13.5
            key.castsShadow = true
            key.shadowMode = .forward
            key.shadowColor = UIColor.black.withAlphaComponent(0.62)
            key.shadowMapSize = CGSize(width: 1024, height: 1024)
            key.shadowSampleCount = 8
            key.shadowRadius = 5
            key.zNear = 0.8
            key.zFar = 17
            let keyNode = SCNNode()
            keyNode.light = key
            keyNode.position = SCNVector3(0.7, 6.0, -4.5)
            keyNode.look(at: SCNVector3(-0.3, 0, 0))
            scene.rootNode.addChildNode(keyNode)

            fill.type = .directional
            fill.color = UIColor(white: 0.95, alpha: 1)
            let fillNode = SCNNode()
            fillNode.light = fill
            fillNode.eulerAngles = SCNVector3(-0.53, 2.25, 0)
            scene.rootNode.addChildNode(fillNode)

            for z: Float in [-0.66, 0.66] {
                let light = SCNLight()
                light.type = .spot
                light.spotInnerAngle = 17
                light.spotOuterAngle = 38
                light.attenuationStartDistance = 0.1
                light.attenuationEndDistance = 6
                light.color = UIColor(red: 0.91, green: 0.95, blue: 1, alpha: 1)
                let node = SCNNode()
                node.light = light
                node.position = SCNVector3(2.29, 0.62, z)
                node.eulerAngles = SCNVector3(-0.17, -Float.pi / 2, 0)
                turntable.addChildNode(node)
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
                node.opacity = 0
                node.castsShadow = false
                scene.rootNode.addChildNode(node)
                rings.append(node)
            }
        }

        func update(_ view: SCNView, driving: Bool, speed: Double?, charging: Bool,
                    weather: TeslaWeather?, isDay: Bool, motion: Bool, entranceID: String?,
                    backdrop: GarageBackdrop, paintHex: Int, paintFinish: GaragePaintFinish) {
            allowsMomentum = motion
            let paint = PaintAppearance(hex: paintHex, finish: paintFinish, weather: weather, isDay: isDay)
            if paint != lastPaint {
                lastPaint = paint
                applyPaint(paint)
            }
            let appearance = Appearance(driving: driving, charging: charging, weather: weather, isDay: isDay, motion: motion, backdrop: backdrop)
            if lastAppearance != appearance {
                let previous = lastAppearance
                lastAppearance = appearance
                let wet = weather?.isWet == true
                let snowy = weather == .snow || weather == .blizzard
                floor.diffuse.contents = snowy ? Self.snowTexture : Self.asphaltTexture
                floor.diffuse.intensity = snowy ? 0.62 : wet ? 0.30 : 0.40
                floor.roughness.contents = wet ? 0.41 : 0.94
                let overcast = snowy || wet || weather == .cloudy
                key.intensity = isDay ? (overcast ? 580 : 735) : 465
                key.color = UIColor(red: 1, green: 0.99, blue: 0.96, alpha: 1)
                fill.intensity = isDay ? 290 : 215
                scene.lightingEnvironment.intensity = isDay ? 0.42 : 0.30
                contact.opacity = 0.93
                if previous?.backdrop != backdrop || previous?.isDay != isDay {
                    scene.lightingEnvironment.contents = Self.studioEnvironment(tint: backdrop.reflectionTint, isDay: isDay)
                }
                // The parked car in the reference uses dark lenses. Lamps illuminate while riding.
                let headlightEmission = driving ? 1.15 : 0.0
                mesh?.lamps.forEach { $0.emission.intensity = headlightEmission }
                spotlights.forEach { $0.intensity = driving ? 720 : 0 }
                charge.intensity = charging ? 150 : 0
                if previous?.charging != charging || previous?.motion != motion {
                    setChargeAnimation(charging: charging, motion: motion)
                }
            }

            if let entranceID, entranceID != lastEntranceID {
                lastEntranceID = entranceID
                turntable.removeAction(forKey: "coast")
                heading = 0
                turntable.eulerAngles.y = 0
                rig.removeAction(forKey: "arrival")
                if motion {
                    let distance = 3.7
                    let duration = 1.2
                    rig.position = SCNVector3(-distance, 0, 0)
                    let approach = SCNAction.move(to: SCNVector3Zero, duration: duration)
                    approach.timingMode = .easeOut
                    rig.runAction(approach, forKey: "arrival")
                    if !driving {
                        for wheel in mesh?.wheels ?? [] {
                            wheel.removeAction(forKey: "rollIn")
                            let roll = SCNAction.rotateBy(x: 0, y: 0, z: -distance / 0.34, duration: duration)
                            roll.timingMode = .easeOut
                            wheel.runAction(roll, forKey: "rollIn")
                        }
                    }
                }
            }

            if !motion {
                rig.removeAction(forKey: "arrival")
                rig.position = SCNVector3Zero
                turntable.removeAction(forKey: "coast")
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
            view.preferredFramesPerSecond = 60
            view.rendersContinuously = false
            // SceneKit must render manual gestures even with Reduce Motion enabled.
            view.isPlaying = true
        }

        private func applyPaint(_ paint: PaintAppearance) {
            let wet = paint.weather?.isWet == true
            let snowCoverage: Float = paint.weather == .blizzard ? 0.88 : paint.weather == .snow ? 0.52 : 0
            let roughness: Double
            let coat: Double
            switch paint.finish {
            case .glossy: (roughness, coat) = (0.29, 0.60)
            case .satin: (roughness, coat) = (0.44, 0.28)
            case .matte: (roughness, coat) = (0.63, 0.07)
            }
            SCNTransaction.begin()
            SCNTransaction.disableActions = true
            for material in mesh?.paint ?? [] {
                material.diffuse.contents = GaragePaint.color(paint.hex)
                material.diffuse.intensity = paint.isDay ? 0.76 : 0.65
                material.roughness.contents = wet ? max(roughness - 0.10, 0.22) : roughness
                material.clearCoat.contents = wet ? max(0.55, coat) : coat
                material.clearCoatRoughness.contents = wet ? 0.22 : roughness * 0.76
                material.shaderModifiers = snowCoverage > 0 ? [.surface: Self.snowSurface] : nil
                if snowCoverage > 0 { material.setValue(NSNumber(value: snowCoverage), forKey: "snowCoverage") }
            }
            for material in mesh?.glass ?? [] {
                material.shaderModifiers = snowCoverage > 0 ? [.surface: Self.snowSurface] : nil
                if snowCoverage > 0 { material.setValue(NSNumber(value: snowCoverage * 0.55), forKey: "snowCoverage") }
            }
            SCNTransaction.commit()
        }

        private static let stageSurface = """
        #pragma transparent
        #pragma body
        // Hide the finite plane's edges and let the horizon blend with the backdrop.
        float2 uv = (_surface.diffuseTexcoord - float2(0.5f)) * 2.0f;
        _surface.diffuse.a *= 1.0f - smoothstep(0.53f, 0.94f, length(uv));
        """

        private static let snowSurface = """
        #pragma arguments
        float snowCoverage;
        #pragma declaration
        float snowHash(float2 point) {
            return fract(sin(dot(point, float2(127.1f, 311.7f))) * 43758.5453f);
        }
        float snowNoise(float2 point) {
            float2 cell = floor(point);
            float2 fraction = fract(point);
            float2 weight = fraction * fraction * (3.0f - 2.0f * fraction);
            float nearEdge = mix(snowHash(cell), snowHash(cell + float2(1.0f, 0.0f)), weight.x);
            float farEdge = mix(snowHash(cell + float2(0.0f, 1.0f)), snowHash(cell + 1.0f), weight.x);
            return mix(nearEdge, farEdge, weight.y);
        }
        #pragma body
        float3 normal = normalize((scn_frame.inverseViewTransform * float4(_surface.geometryNormal, 0.0f)).xyz);
        float3 position = (scn_frame.inverseViewTransform * float4(_surface.position, 1.0f)).xyz;
        float patches = (snowNoise(position.xz * 7.0f) - 0.5f) * 0.28f;
        patches += (snowNoise(position.xz * 42.0f) - 0.5f) * 0.08f;
        float deposit = smoothstep(1.08f - snowCoverage * 0.58f, 1.21f - snowCoverage * 0.58f, normal.y + patches);
        float grains = snowHash(floor(position.xz * 260.0f));
        float3 snow = float3(0.66f, 0.74f, 0.83f) * (0.84f + 0.16f * grains);
        _surface.diffuse.rgb = mix(_surface.diffuse.rgb, snow, deposit);
        _surface.roughness = mix(_surface.roughness, 0.86f, deposit);
        _surface.metalness *= 1.0f - deposit;
        _surface.clearCoat *= 1.0f - deposit;
        """

        func installInteractions(on view: SCNView) {
            let pan = UIPanGestureRecognizer(target: self, action: #selector(dragCar(_:)))
            pan.maximumNumberOfTouches = 1
            pan.delegate = self
            view.addGestureRecognizer(pan)
            view.isAccessibilityElement = true
            view.accessibilityLabel = "Tesla Model 3 三维车模"
            view.accessibilityCustomActions = [
                UIAccessibilityCustomAction(name: "向左旋转", target: self, selector: #selector(rotateLeft(_:))),
                UIAccessibilityCustomAction(name: "向右旋转", target: self, selector: #selector(rotateRight(_:))),
                UIAccessibilityCustomAction(name: "恢复初始视角", target: self, selector: #selector(resetAngle(_:))),
            ]
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return true }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y)
        }

        @objc private func dragCar(_ pan: UIPanGestureRecognizer) {
            let width = max(pan.view?.bounds.width ?? 0, 1)
            let radiansPerPoint = 2 * CGFloat.pi / width
            switch pan.state {
            case .began:
                captureAngle()
                fallthrough
            case .changed:
                heading += pan.translation(in: pan.view).x * radiansPerPoint
                turntable.eulerAngles.y = Float(heading)
                pan.setTranslation(.zero, in: pan.view)
            case .ended:
                let glide = pan.velocity(in: pan.view).x * radiansPerPoint * 0.115
                if allowsMomentum { rotate(to: heading + min(max(glide, -1.30), 1.30)) }
            default:
                break
            }
        }

        private func captureAngle() {
            heading = CGFloat(turntable.presentation.eulerAngles.y)
            turntable.removeAction(forKey: "coast")
            turntable.eulerAngles.y = Float(heading)
        }

        private func rotate(to angle: CGFloat) {
            if allowsMomentum {
                let action = SCNAction.rotateTo(x: 0, y: angle, z: 0, duration: 0.34, usesShortestUnitArc: true)
                action.timingMode = .easeOut
                turntable.runAction(action, forKey: "coast")
            } else {
                turntable.eulerAngles.y = Float(angle)
            }
            heading = angle
        }

        @objc private func rotateLeft(_ action: UIAccessibilityCustomAction) -> Bool {
            captureAngle()
            rotate(to: heading - .pi / 4)
            return true
        }

        @objc private func rotateRight(_ action: UIAccessibilityCustomAction) -> Bool {
            captureAngle()
            rotate(to: heading + .pi / 4)
            return true
        }

        @objc private func resetAngle(_ action: UIAccessibilityCustomAction) -> Bool {
            captureAngle()
            rotate(to: 0)
            return true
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

        private static func contactShadow() -> UIImage {
            let size = CGSize(width: 128, height: 128)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            return UIGraphicsImageRenderer(size: size, format: format).image { context in
                let colorSpace = CGColorSpaceCreateDeviceRGB()
                let colors = [UIColor.black.withAlphaComponent(0.77).cgColor,
                              UIColor.black.withAlphaComponent(0.47).cgColor,
                              UIColor.clear.cgColor] as CFArray
                guard let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0, 0.57, 1]) else { return }
                let center = CGPoint(x: 64, y: 64)
                context.cgContext.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: 64, options: [])
            }
        }

        private static func studioEnvironment(tint: UIColor, isDay: Bool) -> UIImage {
            let size = CGSize(width: 512, height: 256)
            return UIGraphicsImageRenderer(size: size).image { renderer in
                let context = renderer.cgContext
                let space = CGColorSpaceCreateDeviceRGB()
                let sky = UIColor(white: isDay ? 0.45 : 0.35, alpha: 1)
                let horizon = UIColor(white: isDay ? 0.31 : 0.23, alpha: 1)
                let ground = UIColor(white: isDay ? 0.15 : 0.10, alpha: 1)
                if let gradient = CGGradient(colorsSpace: space, colors: [sky.cgColor, horizon.cgColor, ground.cgColor] as CFArray, locations: [0, 0.50, 1]) {
                    context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
                }
                let key = UIColor(white: 0.80, alpha: 0.84)
                if let softbox = CGGradient(colorsSpace: space, colors: [key.cgColor, UIColor.clear.cgColor] as CFArray, locations: [0.06, 1]) {
                    context.drawRadialGradient(softbox, startCenter: CGPoint(x: 140, y: 70), startRadius: 14, endCenter: CGPoint(x: 140, y: 70), endRadius: 115, options: [])
                }
                if let edge = CGGradient(colorsSpace: space, colors: [tint.withAlphaComponent(0.26).cgColor, UIColor.clear.cgColor] as CFArray, locations: [0, 1]) {
                    context.drawRadialGradient(edge, startCenter: CGPoint(x: 405, y: 113), startRadius: 0, endCenter: CGPoint(x: 405, y: 113), endRadius: 79, options: [])
                }
            }
        }
    }
}
