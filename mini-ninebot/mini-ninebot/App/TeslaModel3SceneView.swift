import CoreLocation
import SceneKit
import SwiftUI
import UIKit

enum TeslaWeather: String, CaseIterable, Identifiable {
    case clear, cloudy, rain, ice, snow, blizzard, storm

    // Preserve the previous manual setting as ordinary rain.
    init?(rawValue: String) {
        guard let condition = Self.allCases.first(where: { $0.rawValue == (rawValue == "drizzle" ? "rain" : rawValue) }) else {
            return nil
        }
        self = condition
    }
    var id: String { rawValue }
    var isWet: Bool { self == .rain || self == .ice || self == .storm }
    var title: String {
        switch self {
        case .clear: "晴天"
        case .cloudy: "多云"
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
    var livery: GarageLivery = .plain
    var caliper: GarageCaliper = .original
    var cabin = HighlandCabin()
    var onPanelTap: ((HighlandPanel) -> Void)? = nil
    var onScreenTap: (() -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> SCNView {
        let view = StageView(frame: .zero)
        view.coordinator = context.coordinator
        view.backgroundColor = .clear
        view.isOpaque = false
        view.antialiasingMode = .multisampling2X
        context.coordinator.installInteractions(on: view)
        view.scene = context.coordinator.scene
        view.pointOfView = context.coordinator.camera
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        context.coordinator.setPartActions(on: view, onPanelTap: onPanelTap, onScreenTap: onScreenTap)
        context.coordinator.update(
            view, driving: isDriving, speed: speed, charging: isCharging, weather: weather,
            isDay: isDay, motion: !reduceMotion && scenePhase == .active, entranceID: entranceID,
            backdrop: backdrop, paintHex: paintHex, paintFinish: paintFinish, livery: livery, caliper: caliper, cabin: cabin
        )
    }

    private final class StageView: SCNView {
        weak var coordinator: Coordinator?

        override func layoutSubviews() {
            super.layoutSubviews()
            coordinator?.resize(to: bounds.size)
        }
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
        private let groundNode = SCNNode()
        private var groundWeather: TeslaWeather?
        private var groundOpacity: CGFloat?
        private let contact = SCNNode()
        private static let asphaltTexture = groundTexture("GarageAsphalt")
        private static let snowTexture = groundTexture("GarageSnow")
        private static let iceTexture = groundTexture("GarageIce")

        private static func groundTexture(_ name: String) -> UIImage? {
            let image = UIImage(named: name)
            return image?.preparingForDisplay() ?? image
        }
        private var allowsMomentum = true
        private var heading: CGFloat = 0
        private var zoom: CGFloat = 1
        private var viewport = CGSize(width: 370, height: 298)
        private var lastPaint: PaintAppearance?
        private let key = SCNLight()
        private let fill = SCNLight()
        private let caliperMaterial = SCNMaterial()
        private var lastCaliper: GarageCaliper?
        var onPanelTap: ((HighlandPanel) -> Void)?
        var onScreenTap: (() -> Void)?
        private let chargingStation = HighlandChargingStation()
        private let drivingEffects = HighlandDrivingEffects()
        private let cabinLight = SCNLight()
        private var lastCabin = HighlandCabin()
        private let headlightStrips = SCNNode()
        private let headlightPools = SCNNode()
        private var spotlights = [SCNLight]()
        private var lastEntranceID: String?
        private var lastAppearance: Appearance?
        private var driveSpeed = 0.0

        private struct PaintAppearance: Equatable {
            let hex: Int
            let finish: GaragePaintFinish
            let weather: TeslaWeather?
            let isDay: Bool
            let livery: GarageLivery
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
            scene.background.contents = UIColor.clear
            scene.rootNode.addChildNode(turntable)
            // Keep the road in place while the car and its contact shadows enter together.
            turntable.addChildNode(rig)
            if let mesh {
                rig.addChildNode(mesh.car)
                installCalipers(on: mesh)
            }
            turntable.addChildNode(drivingEffects.node)
            turntable.addChildNode(chargingStation.node)
            cabinLight.type = .omni
            cabinLight.color = UIColor(red: 0.87, green: 0.91, blue: 1, alpha: 1)
            cabinLight.attenuationEndDistance = 1.55
            cabinLight.intensity = 0
            let cabinLightNode = SCNNode()
            cabinLightNode.position = SCNVector3(0.02, 1.25, 0)
            cabinLightNode.light = cabinLight
            rig.addChildNode(cabinLightNode)

            target.position = SCNVector3(0.04, 0.35, 0.04)
            scene.rootNode.addChildNode(target)
            camera.camera = SCNCamera()
            camera.camera?.fieldOfView = 33
            camera.camera?.projectionDirection = .horizontal
            camera.camera?.wantsHDR = true
            camera.camera?.bloomIntensity = 0.08
            camera.camera?.bloomThreshold = 1.25
            camera.position = SCNVector3(4.50, 2.45, -7.42)
            let lookAt = SCNLookAtConstraint(target: target)
            lookAt.isGimbalLockEnabled = true
            camera.constraints = [lookAt]
            scene.rootNode.addChildNode(camera)

            let ground = SCNPlane(width: 12, height: 11)
            // The matte texture includes a soft falloff to blend into the SwiftUI backdrop.
            // Contact planes below handle grounding without highlights around the faded edge.
            floor.lightingModel = .constant
            floor.diffuse.contents = Self.asphaltTexture
            // Decode the three small ground maps at scene setup, before vehicle selection.
            _ = Self.snowTexture
            _ = Self.iceTexture
            floor.diffuse.mipFilter = .linear
            floor.blendMode = .alpha
            floor.writesToDepthBuffer = false
            floor.shaderModifiers = [.surface: Self.stageSurface]
            ground.firstMaterial = floor
            groundNode.geometry = ground
            groundNode.eulerAngles.x = -.pi / 2
            groundNode.position.y = -0.017
            groundNode.renderingOrder = -30
            groundNode.castsShadow = false
            scene.rootNode.addChildNode(groundNode)

            // Layer chassis and tyre contact shadows on the same plane as the asphalt.
            let shadowMaterial = SCNMaterial()
            shadowMaterial.lightingModel = .constant
            shadowMaterial.diffuse.contents = Self.softPool(color: .black, centerOpacity: 0.77, midOpacity: 0.47)
            shadowMaterial.blendMode = .alpha
            shadowMaterial.writesToDepthBuffer = false
            let shadow = SCNPlane(width: 5.5, height: 2.9)
            shadow.firstMaterial = shadowMaterial
            contact.geometry = shadow
            contact.eulerAngles.x = -.pi / 2
            contact.position.y = -0.012
            contact.renderingOrder = -20
            contact.castsShadow = false
            rig.addChildNode(contact)
            for wheel in mesh?.wheels ?? [] {
                let tirePatch = SCNPlane(width: 0.96, height: 0.62)
                tirePatch.firstMaterial = shadowMaterial
                let patch = SCNNode(geometry: tirePatch)
                patch.position = SCNVector3(wheel.position.x, -0.010, wheel.position.z)
                patch.eulerAngles.x = -.pi / 2
                patch.castsShadow = false
                patch.renderingOrder = -15
                rig.addChildNode(patch)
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

            headlightStrips.isHidden = true
            headlightPools.isHidden = true
            rig.addChildNode(headlightStrips)
            rig.addChildNode(headlightPools)
            if mesh != nil { installHeadlightEffects() }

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
                rig.addChildNode(node)
                spotlights.append(light)
            }

        }

        func update(_ view: SCNView, driving: Bool, speed: Double?, charging: Bool,
                    weather: TeslaWeather?, isDay: Bool, motion: Bool, entranceID: String?,
                    backdrop: GarageBackdrop, paintHex: Int, paintFinish: GaragePaintFinish,
                    livery: GarageLivery, caliper: GarageCaliper, cabin: HighlandCabin) {
            let driving = driving && !charging
            allowsMomentum = motion
            let charging = charging && !driving
            if lastCaliper != caliper {
                lastCaliper = caliper
                caliperMaterial.diffuse.contents = caliper.color
            }
            let cabin = driving ? HighlandCabin() : cabin
            if cabin != lastCabin { applyCabin(cabin, motion: motion) }
            let paint = PaintAppearance(hex: paintHex, finish: paintFinish, weather: weather, isDay: isDay, livery: livery)
            if paint != lastPaint {
                applyPaint(paint)
                lastPaint = paint
            }
            let appearance = Appearance(driving: driving, charging: charging, weather: weather, isDay: isDay, motion: motion, backdrop: backdrop)
            if lastAppearance != appearance {
                let previous = lastAppearance
                lastAppearance = appearance
                SCNTransaction.begin()
                SCNTransaction.disableActions = true
                let wet = weather?.isWet == true
                let snowy = weather == .snow || weather == .blizzard
                let surface: TeslaWeather? = weather == .ice ? .ice : snowy ? .snow : nil
                if groundWeather != surface {
                    groundWeather = surface
                    switch surface {
                    case .ice: floor.diffuse.contents = Self.iceTexture ?? Self.asphaltTexture
                    case .snow: floor.diffuse.contents = Self.snowTexture ?? Self.asphaltTexture
                    default: floor.diffuse.contents = Self.asphaltTexture
                    }
                }
                floor.multiply.contents = GaragePaint.color(
                    surface == nil ? (isDay ? (wet ? 0xBAC7D3 : 0xE3E8EC) : 0x92A3B5) : (isDay ? 0xFFFFFF : 0x74869A)
                )
                floor.roughness.contents = wet ? 0.41 : 0.94
                let overcast = snowy || wet || weather == .cloudy
                key.intensity = isDay ? (overcast ? 565 : 660) : 400
                key.color = isDay ? UIColor(red: 1, green: 0.99, blue: 0.96, alpha: 1) : UIColor(red: 0.80, green: 0.87, blue: 1, alpha: 1)
                fill.color = isDay ? UIColor(white: 0.95, alpha: 1) : backdrop.reflectionTint
                fill.intensity = isDay ? 285 : 195
                scene.lightingEnvironment.intensity = isDay ? 0.47 : 0.27
                contact.opacity = 0.93
                if previous?.backdrop != backdrop || previous?.isDay != isDay {
                    scene.lightingEnvironment.contents = Self.environment(for: backdrop, daylight: isDay)
                }
                mesh?.lamps.forEach { $0.emission.intensity = driving ? 2.8 : 0 }
                headlightStrips.isHidden = !driving
                headlightPools.isHidden = !driving
                headlightPools.opacity = isDay ? 0.33 : 0.67
                mesh?.tailLamps.forEach { $0.emission.intensity = driving || charging ? (isDay ? 2.2 : 2.8) : 0 }
                spotlights.forEach { $0.intensity = driving ? (isDay ? 350 : 920) : 0 }
                SCNTransaction.commit()
                // Selection can change the vehicle state. Keep the base floor under its rig
                // at the same opacity while the road markings and wheels change independently.
                let opacity: CGFloat = surface == .ice ? 0.94 : snowy ? 0.78 : wet ? 0.61 : 0.60
                if groundOpacity != opacity || !motion {
                    let visibleOpacity = groundNode.presentation.opacity
                    groundNode.removeAction(forKey: "surfaceOpacity")
                    groundOpacity = opacity
                    if previous == nil || !motion {
                        groundNode.opacity = opacity
                    } else {
                        groundNode.opacity = visibleOpacity
                        let blend = SCNAction.fadeOpacity(to: opacity, duration: 0.22)
                        blend.timingMode = .easeInEaseOut
                        groundNode.runAction(blend, forKey: "surfaceOpacity")
                    }
                }
                drivingEffects.setDrive(active: driving, metersPerSecond: visualSpeed(driving: driving, speed: speed, motion: motion), isDay: isDay)
                chargingStation.setActive(charging, motion: motion)
                updateCameraFraming(charging: charging)
                if charging {
                    rig.removeAction(forKey: "arrival")
                    rig.position = SCNVector3Zero
                    mesh?.wheels.forEach { $0.removeAction(forKey: "rollIn") }
                }
                if !motion { applyCabin(cabin, motion: false) }
            }

            if let entranceID, entranceID != lastEntranceID {
                lastEntranceID = entranceID
                turntable.removeAction(forKey: "coast")
                heading = 0
                turntable.eulerAngles.y = 0
                zoom = 1
                updateCameraFraming(charging: charging)
                rig.removeAction(forKey: "arrival")
                mesh?.wheels.forEach { $0.removeAction(forKey: "rollIn") }
                if motion && !charging {
                    let distance = 2.9
                    let duration = 0.72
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
                } else {
                    rig.position = SCNVector3Zero
                }
            }

            if !motion {
                rig.removeAction(forKey: "arrival")
                rig.position = SCNVector3Zero
                turntable.removeAction(forKey: "coast")
                mesh?.wheels.forEach { $0.removeAction(forKey: "rollIn") }
            }

            let metersPerSecond = visualSpeed(driving: driving, speed: speed, motion: motion)
            if driveSpeed != metersPerSecond {
                driveSpeed = metersPerSecond
                drivingEffects.setDrive(active: driving, metersPerSecond: metersPerSecond, isDay: isDay)
                let circumference = 2 * Double.pi * 0.345
                let revolutionsPerSecond = CGFloat(metersPerSecond / circumference)
                for wheel in mesh?.wheels ?? [] {
                    if revolutionsPerSecond == 0 {
                        wheel.removeAction(forKey: "drive")
                    } else if let rotation = wheel.action(forKey: "drive") {
                        rotation.speed = revolutionsPerSecond
                    } else {
                        wheel.removeAction(forKey: "rollIn")
                        let turn = SCNAction.rotateBy(x: 0, y: 0, z: -2 * CGFloat.pi, duration: 1)
                        let rotation = SCNAction.repeatForever(turn)
                        rotation.speed = revolutionsPerSecond
                        wheel.runAction(rotation, forKey: "drive")
                    }
                }
            }
            view.preferredFramesPerSecond = 60
            view.rendersContinuously = driving && motion
            // SceneKit must render manual gestures even with Reduce Motion enabled.
            view.isPlaying = true
        }

        private func visualSpeed(driving: Bool, speed: Double?, motion: Bool) -> Double {
            guard driving, motion else { return 0 }
            let kmh = speed.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil } ?? 13
            // Keep the road moving while unlocked at 0 km/h, and cap visual motion
            // so the spokes and lane markers remain legible at higher GPS speeds.
            let roundedSpeed = (min(kmh, 68) / 2).rounded() * 2
            return max(roundedSpeed, 11) / 3.6
        }

        private func applyPaint(_ paint: PaintAppearance) {
            let wet = paint.weather?.isWet == true
            if paint.hex != lastPaint?.hex || paint.livery != lastPaint?.livery {
                let color = paint.livery.texture(paint: paint.hex)
                mesh?.paint.forEach { $0.diffuse.contents = color }
            }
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

        private func installCalipers(on mesh: HighlandMesh) {
            caliperMaterial.lightingModel = .physicallyBased
            caliperMaterial.roughness.contents = 0.30
            caliperMaterial.metalness.contents = 0.24
            caliperMaterial.clearCoat.contents = 0.5
            let shape = SCNBox(width: 0.105, height: 0.153, length: 0.061, chamferRadius: 0.025)
            shape.firstMaterial = caliperMaterial
            for wheel in mesh.wheels {
                let side: Float = wheel.position.z < 0 ? -1 : 1
                let caliper = SCNNode(geometry: shape)
                caliper.position = SCNVector3(wheel.position.x - 0.177, wheel.position.y + 0.075,
                                              wheel.position.z + side * 0.076)
                caliper.eulerAngles.z = 0.36
                // Brake calipers stay attached to the chassis while rotors turn with the hubs.
                mesh.car.addChildNode(caliper)
            }
        }

        @objc private func tapPanel(_ tap: UITapGestureRecognizer) {
            guard let view = tap.view as? SCNView, let mesh, let onPanelTap else { return }
            let options: [SCNHitTestOption: Any] = [.rootNode: mesh.car,
                                                    .searchMode: SCNHitTestSearchMode.closest.rawValue,
                                                    .ignoreHiddenNodes: true]
            var node = view.hitTest(tap.location(in: view), options: options).first?.node
            while let current = node {
                if current.name == "screen" {
                    onScreenTap?()
                    return
                }
                if let name = current.name, let panel = HighlandPanel(rawValue: name) {
                    onPanelTap(panel)
                    return
                }
                node = current.parent
            }
        }

        func installInteractions(on view: SCNView) {
            let pan = UIPanGestureRecognizer(target: self, action: #selector(dragCar(_:)))
            pan.maximumNumberOfTouches = 1
            pan.delegate = self
            view.addGestureRecognizer(pan)
            let pinch = UIPinchGestureRecognizer(target: self, action: #selector(zoomCar(_:)))
            view.addGestureRecognizer(pinch)
            let tap = UITapGestureRecognizer(target: self, action: #selector(tapPanel(_:)))
            tap.require(toFail: pan)
            tap.require(toFail: pinch)
            view.addGestureRecognizer(tap)
            view.isAccessibilityElement = true
            view.accessibilityLabel = "Tesla Model 3 三维车模"
            updateAccessibilityActions(on: view)
        }

        func setPartActions(on view: SCNView, onPanelTap: ((HighlandPanel) -> Void)?, onScreenTap: (() -> Void)?) {
            let availabilityChanged = (self.onPanelTap == nil) != (onPanelTap == nil) ||
                                      (self.onScreenTap == nil) != (onScreenTap == nil)
            self.onPanelTap = onPanelTap
            self.onScreenTap = onScreenTap
            if availabilityChanged { updateAccessibilityActions(on: view) }
        }

        private func updateAccessibilityActions(on view: SCNView) {
            var actions = [
                UIAccessibilityCustomAction(name: "向左旋转", target: self, selector: #selector(rotateLeft(_:))),
                UIAccessibilityCustomAction(name: "向右旋转", target: self, selector: #selector(rotateRight(_:))),
                UIAccessibilityCustomAction(name: "恢复初始视角", target: self, selector: #selector(resetAngle(_:))),
            ]
            if onPanelTap != nil {
                for panel in HighlandPanel.allCases {
                    actions.append(UIAccessibilityCustomAction(name: "开合\(panel.title)") { [weak self] _ in
                        guard let openOrClose = self?.onPanelTap else { return false }
                        openOrClose(panel)
                        return true
                    })
                }
            }
            if onScreenTap != nil {
                actions.append(UIAccessibilityCustomAction(name: "切换中控屏") { [weak self] _ in
                    guard let toggle = self?.onScreenTap else { return false }
                    toggle()
                    return true
                })
            }
            view.accessibilityCustomActions = actions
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

        @objc private func zoomCar(_ pinch: UIPinchGestureRecognizer) {
            guard pinch.state == .changed, pinch.scale.isFinite, pinch.scale > 0 else { return }
            zoom = min(max(zoom * pinch.scale, 0.90), 1.85)
            pinch.scale = 1
            updateCameraFraming(charging: lastAppearance?.charging == true)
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
            zoom = 1
            updateCameraFraming(charging: lastAppearance?.charging == true)
            return true
        }

        func resize(to size: CGSize) {
            guard size.width > 0, size.height > 0, size != viewport else { return }
            viewport = size
            updateCameraFraming(charging: lastAppearance?.charging == true)
        }

        private func updateCameraFraming(charging: Bool) {
            // Horizontal FOV keeps the default car width stable across phones.
            // Reserve vertical room in wide previews and room for the charger.
            let aspect = viewport.width / viewport.height
            let baseAngle: CGFloat = charging ? 44 : 33
            let horizontalTangent = tan(baseAngle * .pi / 360)
            let fitted = horizontalTangent * max(1, aspect / (charging ? 1.7 : 1.65))
            let fieldOfView = 360 * atan(fitted / zoom) / .pi
            SCNTransaction.begin()
            SCNTransaction.disableActions = true
            camera.camera?.fieldOfView = fieldOfView
            SCNTransaction.commit()
        }

        private func installHeadlightEffects() {
            let strip = SCNMaterial()
            strip.lightingModel = .constant
            strip.diffuse.contents = UIColor(red: 0.89, green: 0.96, blue: 1, alpha: 1)
            strip.emission.contents = UIColor(red: 0.62, green: 0.81, blue: 1, alpha: 1)
            strip.emission.intensity = 1.3
            strip.isDoubleSided = true

            let pool = SCNMaterial()
            pool.lightingModel = .constant
            pool.diffuse.contents = Self.softPool(
                color: UIColor(red: 0.74, green: 0.86, blue: 1, alpha: 1), centerOpacity: 0.75, midOpacity: 0.26
            )
            pool.blendMode = .add
            pool.writesToDepthBuffer = false
            let footprint = SCNPlane(width: 3.60, height: 1.07)
            footprint.firstMaterial = pool

            // Follow the outward-facing edge of the factory lens, clear of the hood.
            let edge: [(Float, Float, Float)] = [
                (1.806, 0.690, 0.847), (1.850, 0.673, 0.845), (1.901, 0.653, 0.840),
                (1.955, 0.637, 0.819), (2.000, 0.631, 0.797), (2.045, 0.625, 0.757),
                (2.088, 0.621, 0.715), (2.126, 0.615, 0.675), (2.162, 0.609, 0.624),
                (2.198, 0.604, 0.566), (2.232, 0.599, 0.505)
            ]
            for side: Float in [-1, 1] {
                let vertices = edge.enumerated().flatMap { index, point -> [SCNVector3] in
                    let width: Float = index == 0 || index == edge.count - 1 ? 0.003 : 0.009
                    return [SCNVector3(point.0 + 0.012, point.1 + width, side * (point.2 + 0.010)),
                            SCNVector3(point.0 + 0.012, point.1 - width, side * (point.2 + 0.010))]
                }
                let indices: [UInt16] = (0..<(edge.count - 1)).flatMap { index in
                    let start = UInt16(index * 2)
                    return [start, start + 1, start + 2, start + 2, start + 1, start + 3]
                }
                let geometry = SCNGeometry(sources: [SCNGeometrySource(vertices: vertices)],
                                           elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)])
                geometry.firstMaterial = strip
                let light = SCNNode(geometry: geometry)
                light.castsShadow = false
                headlightStrips.addChildNode(light)

                // The matte stage is unlit, so project a feathered footprint onto it.
                let reflection = SCNNode(geometry: footprint)
                reflection.position = SCNVector3(3.70, -0.014, side * 0.63)
                reflection.eulerAngles.x = -.pi / 2
                reflection.renderingOrder = -25
                reflection.castsShadow = false
                headlightPools.addChildNode(reflection)
            }
        }

        private func applyCabin(_ cabin: HighlandCabin, motion: Bool) {
            SCNTransaction.begin()
            SCNTransaction.disableActions = !motion
            SCNTransaction.animationDuration = motion ? 0.28 : 0
            SCNTransaction.animationTimingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1, 0.32, 1)
            for (panel, node) in mesh?.panels ?? [:] {
                let isOpen = cabin.openPanels.contains(panel)
                if !motion || isOpen != lastCabin.openPanels.contains(panel) {
                    node.eulerAngles = isOpen ? panel.openRotation : SCNVector3Zero
                }
            }
            mesh?.screen?.emission.intensity = cabin.screenOn ? 2.2 : 0
            let doorsOpen = cabin.openPanels.contains { $0 != .frunk && $0 != .trunk }
            cabinLight.intensity = doorsOpen ? 76 : (cabin.screenOn ? 24 : 0)
            SCNTransaction.commit()
            lastCabin = cabin
        }

        private static func softPool(color: UIColor, centerOpacity: CGFloat, midOpacity: CGFloat) -> UIImage {
            let size = CGSize(width: 128, height: 128)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            return UIGraphicsImageRenderer(size: size, format: format).image { context in
                let colorSpace = CGColorSpaceCreateDeviceRGB()
                let colors = [color.withAlphaComponent(centerOpacity).cgColor,
                              color.withAlphaComponent(midOpacity).cgColor,
                              color.withAlphaComponent(0).cgColor] as CFArray
                guard let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0, 0.57, 1]) else { return }
                let center = CGPoint(x: 64, y: 64)
                context.cgContext.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: 64, options: [])
            }
        }

        private static let environmentCache = NSCache<NSString, UIImage>()

        private static func environment(for backdrop: GarageBackdrop, daylight: Bool) -> UIImage {
            let key = "\(backdrop.rawValue):\(daylight)" as NSString
            if let image = environmentCache.object(forKey: key) { return image }
            environmentCache.countLimit = 8
            let image = studioEnvironment(tint: backdrop.reflectionTint, isDay: daylight)
            environmentCache.setObject(image, forKey: key)
            return image
        }

        private static func studioEnvironment(tint: UIColor, isDay: Bool) -> UIImage {
            let size = CGSize(width: 512, height: 256)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
                let context = renderer.cgContext
                let space = CGColorSpaceCreateDeviceRGB()
                let sky = UIColor(white: isDay ? 0.56 : 0.22, alpha: 1)
                let horizon = UIColor(white: isDay ? 0.31 : 0.23, alpha: 1)
                let ground = UIColor(white: isDay ? 0.15 : 0.10, alpha: 1)
                if let gradient = CGGradient(colorsSpace: space, colors: [sky.cgColor, horizon.cgColor, ground.cgColor] as CFArray, locations: [0, 0.50, 1]) {
                    context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
                }
                let key = UIColor(white: isDay ? 0.89 : 0.67, alpha: 0.84)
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
