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
    var backdrop: GarageBackdrop = .road
    var paintHex: Int = 0xC7CFDA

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
            backdrop: backdrop, paintHex: paintHex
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
        private let contact = SCNNode()
        private var allowsMomentum = true
        private var heading: CGFloat = 0
        private var lastPaintHex: Int?
        private let key = SCNLight()
        private let fill = SCNLight()
        private let charge = SCNLight()
        private var spotlights = [SCNLight]()
        private var rings = [SCNNode]()
        private var lastEntranceID: String?
        private var lastAppearance: Appearance?
        private var spinDuration: Double?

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
            scene.lightingEnvironment.contents = Self.studioEnvironment(tint: GarageBackdrop.road.reflectionTint)
            scene.lightingEnvironment.intensity = 0.9
            scene.background.contents = UIColor.clear
            scene.rootNode.addChildNode(rig)
            rig.addChildNode(turntable)
            if let mesh { turntable.addChildNode(mesh.car) }

            target.position = SCNVector3(0, 0.58, 0)
            scene.rootNode.addChildNode(target)
            camera.camera = SCNCamera()
            camera.camera?.fieldOfView = 42
            camera.camera?.projectionDirection = .horizontal
            camera.camera?.wantsHDR = true
            camera.camera?.bloomIntensity = 0.32
            camera.camera?.bloomThreshold = 0.9
            camera.position = SCNVector3(4.35, 1.72, 5.25)
            let lookAt = SCNLookAtConstraint(target: target)
            lookAt.isGimbalLockEnabled = true
            camera.constraints = [lookAt]
            scene.rootNode.addChildNode(camera)

            let shadow = SCNPlane(width: 5.6, height: 2.9)
            let shadowMaterial = SCNMaterial()
            shadowMaterial.lightingModel = .constant
            shadowMaterial.diffuse.contents = Self.contactShadow()
            shadowMaterial.blendMode = .alpha
            shadowMaterial.writesToDepthBuffer = false
            shadow.materials = [shadowMaterial]
            contact.geometry = shadow
            contact.eulerAngles.x = -.pi / 2
            contact.position.y = 0.006
            contact.renderingOrder = -10
            turntable.addChildNode(contact)

            key.type = .directional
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
                scene.rootNode.addChildNode(node)
                rings.append(node)
            }
        }

        func update(_ view: SCNView, driving: Bool, speed: Double?, charging: Bool,
                    weather: TeslaWeather?, isDay: Bool, motion: Bool, entranceID: String?,
                    backdrop: GarageBackdrop, paintHex: Int) {
            allowsMomentum = motion
            if paintHex != lastPaintHex {
                lastPaintHex = paintHex
                mesh?.paint.forEach { $0.diffuse.contents = GaragePaint.color(paintHex) }
            }
            let appearance = Appearance(driving: driving, charging: charging, weather: weather, isDay: isDay, motion: motion, backdrop: backdrop)
            if lastAppearance != appearance {
                let previous = lastAppearance
                lastAppearance = appearance
                let clear = weather == .clear || weather == nil
                key.intensity = isDay ? (clear ? 1020 : 720) : 380
                key.color = clear && isDay ? backdrop.reflectionTint : UIColor(red: 0.82, green: 0.89, blue: 1, alpha: 1)
                fill.intensity = isDay ? 460 : 580
                scene.lightingEnvironment.intensity = isDay ? (clear ? 0.92 : 0.74) : 0.60
                contact.opacity = clear ? 0.92 : 0.67
                if previous?.backdrop != backdrop || previous?.isDay != isDay {
                    let tint = isDay ? backdrop.reflectionTint : UIColor(red: 0.50, green: 0.64, blue: 0.92, alpha: 1)
                    scene.lightingEnvironment.contents = Self.studioEnvironment(tint: tint)
                }
                mesh?.paint.forEach { $0.roughness.contents = weather?.isWet == true ? 0.14 : 0.23 }
                let headlightsOn = driving || !isDay
                let headlightEmission = headlightsOn ? 1.65 : 0.04
                mesh?.lamps.forEach { $0.emission.intensity = headlightEmission }
                spotlights.forEach { $0.intensity = headlightsOn ? 1250 : 0 }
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
                    let distance = 4.8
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

        private static func studioEnvironment(tint: UIColor) -> UIImage {
            let size = CGSize(width: 512, height: 256)
            return UIGraphicsImageRenderer(size: size).image { context in
                UIColor(red: 0.15, green: 0.19, blue: 0.26, alpha: 1).setFill()
                context.fill(CGRect(origin: .zero, size: size))
                UIColor(white: 0.92, alpha: 1).setFill()
                context.fill(CGRect(x: 35, y: 38, width: 240, height: 20))
                context.fill(CGRect(x: 354, y: 100, width: 116, height: 8))
                tint.withAlphaComponent(0.78).setFill()
                context.fill(CGRect(x: 45, y: 98, width: 138, height: 40))
            }
        }
    }
}
