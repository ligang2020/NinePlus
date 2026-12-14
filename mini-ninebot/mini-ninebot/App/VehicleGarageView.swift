import SwiftUI
import UIKit
import QuartzCore

enum GarageBackdrop: String, CaseIterable, Identifiable {
    // Keep the stored identifiers so existing selections migrate in place.
    case studio = "Studio"
    case pearl, titanium, obsidian, jade, glacier, amber, violet
    case cobalt, gallery, retro, concrete

    var id: Self { self }

    var title: String {
        switch self {
        case .studio: "云白展台"
        case .pearl: "砂岩拱廊"
        case .titanium: "银色百叶"
        case .obsidian: "暗室灯环"
        case .jade: "青瓷天井"
        case .glacier: "冰蓝折面"
        case .amber: "落日窗"
        case .violet: "紫光方舱"
        case .cobalt: "钴蓝展台"
        case .gallery: "双色画廊"
        case .retro: "复古日晕"
        case .concrete: "清水混凝土"
        }
    }

    var accent: Int {
        switch self {
        case .studio: 0xB7CFE1
        case .pearl: 0xDBAD93
        case .titanium: 0xA5B1C1
        case .obsidian: 0x8FACC9
        case .jade: 0x69B6A2
        case .glacier: 0x70C3E8
        case .amber: 0xEE9D58
        case .violet: 0xB594EF
        case .cobalt: 0x6A92FB
        case .gallery: 0xEE9CA4
        case .retro: 0xF88B84
        case .concrete: 0x9B9C95
        }
    }

    var reflectionTint: UIColor { GaragePaint.color(accent) }
}

private struct GarageStudioArt: View {
    var theme: GarageBackdrop
    var isDay: Bool

    var body: some View {
        let tint = Color(uiColor: theme.reflectionTint)
        let base = Color(white: isDay ? 0.87 : 0.065)
        ZStack {
            base
            LinearGradient(colors: [tint.opacity(isDay ? 0.46 : 0.23), base, base],
                           startPoint: .topTrailing, endPoint: .bottomLeading)
            architecture(tint: tint, base: base)
        }
        .accessibilityHidden(true)
    }

    private func architecture(tint: Color, base: Color) -> some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let horizon: CGFloat = 0.69
            let light = Color.white.opacity(isDay ? 0.54 : 0.27)
            let accent = tint.opacity(isDay ? 0.66 : 0.44)
            let shade = Color.black.opacity(isDay ? 0.15 : 0.37)
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * w, y: y * h) }
            func box(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> CGRect {
                CGRect(x: x * w, y: y * h, width: width * w, height: height * h)
            }
            func wall(_ path: Path, _ colors: [Color], from: CGPoint, to: CGPoint) {
                context.fill(path, with: .linearGradient(Gradient(colors: colors), startPoint: from, endPoint: to))
            }
            func line(_ points: [CGPoint], _ color: Color, width: CGFloat = 1) {
                var path = Path()
                path.addLines(points)
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            }
            func arch(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> Path {
                var path = Path()
                path.move(to: pt(x, y + height))
                path.addLine(to: pt(x, y + height * 0.41))
                path.addCurve(to: pt(x + width, y + height * 0.41), control1: pt(x, y - height * 0.10), control2: pt(x + width, y - height * 0.10))
                path.addLine(to: pt(x + width, y + height))
                path.closeSubpath()
                return path
            }
            func polygon(_ points: [CGPoint]) -> Path {
                var path = Path()
                path.addLines(points)
                path.closeSubpath()
                return path
            }

            switch theme {
            case .studio:
                context.fill(Path(box(0, 0, 1, 1)), with: .radialGradient(
                    Gradient(colors: [light, accent.opacity(0.36), .clear]),
                    center: pt(0.63, 0.39), startRadius: 0, endRadius: w * 0.52
                ))
            case .pearl:
                wall(arch(0.23, 0.08, 0.68, 0.61), [accent, shade], from: pt(0.3, 0.12), to: pt(0.83, horizon))
                wall(arch(0.34, 0.15, 0.51, 0.54), [shade, light], from: pt(0.38, 0.20), to: pt(0.84, 0.61))
            case .titanium:
                for index in 0..<9 {
                    let x = CGFloat(index) * 0.095 + 0.19
                    let panel = polygon([pt(x, 0.12), pt(x + 0.037, 0.10), pt(x + 0.079, horizon), pt(x + 0.031, horizon)])
                    wall(panel, [light, shade], from: pt(x, 0.15), to: pt(x + 0.06, 0.5))
                }
            case .obsidian:
                let ring = Path(ellipseIn: box(0.12, 0.15, 0.88, 0.28))
                context.stroke(ring, with: .linearGradient(Gradient(colors: [light, accent, .clear]),
                                                           startPoint: pt(0.6, 0.10), endPoint: pt(0.6, 0.45)), lineWidth: max(1, w * 0.008))
            case .jade:
                wall(Path(box(0.38, 0.13, 0.48, 0.56)), [shade, accent, light], from: pt(0.39, 0.16), to: pt(0.84, horizon))
                line([pt(0.40, horizon), pt(0.40, 0.16), pt(0.87, 0.16)], light)
                line([pt(0.57, 0.17), pt(0.57, horizon)], shade)
            case .glacier:
                let facet = polygon([pt(0.22, 0), pt(0.85, 0), pt(0.65, horizon), pt(0.36, horizon)])
                wall(facet, [light, accent, .clear], from: pt(0.27, 0), to: pt(0.75, horizon))
                let shadow = polygon([pt(1, 0.15), pt(1, horizon), pt(0.49, horizon)])
                wall(shadow, [shade, .clear], from: pt(0.99, 0.3), to: pt(0.49, horizon))
            case .amber:
                let window = Path(box(0.36, 0.12, 0.43, 0.53))
                wall(window, [light, accent, tint.opacity(0.16)], from: pt(0.57, 0.12), to: pt(0.57, 0.66))
                line([pt(0.57, 0.12), pt(0.57, 0.65)], base, width: max(1, w * 0.010))
                line([pt(0.36, 0.39), pt(0.79, 0.39)], base, width: max(1, w * 0.008))
            case .violet:
                for index in 0..<3 {
                    let shift = CGFloat(index) * 0.05
                    let frame = Path(roundedRect: box(0.35 - shift, 0.15 + shift, 0.55 + 2 * shift, 0.49), cornerRadius: w * 0.035)
                    context.stroke(frame, with: .linearGradient(Gradient(colors: [light, accent, .clear]),
                                                               startPoint: pt(0.58, 0.13), endPoint: pt(0.57, horizon)), lineWidth: max(1, w * 0.006))
                }
            case .cobalt:
                let panel = polygon([pt(0.59, 0), pt(1, 0), pt(1, horizon), pt(0.35, horizon)])
                wall(panel, [accent, tint.opacity(isDay ? 0.40 : 0.12)], from: pt(0.90, 0.13), to: pt(0.37, horizon))
                line([pt(0.60, 0.1), pt(0.38, horizon)], light)
            case .gallery:
                wall(Path(box(0.48, 0.05, 0.52, 0.64)), [accent, shade], from: pt(0.95, 0.07), to: pt(0.49, horizon))
                wall(Path(box(0.57, 0.16, 0.36, 0.36)), [shade, light], from: pt(0.63, 0.17), to: pt(0.94, 0.56))
            case .retro:
                let sun = Path(ellipseIn: box(0.45, 0.11, 0.32, min(0.50, w / h * 0.32)))
                wall(sun, [light, accent, tint.opacity(0.10)], from: pt(0.62, 0.11), to: pt(0.62, 0.62))
                line([pt(0.11, 0.60), pt(0.89, 0.60)], tint.opacity(0.37))
            case .concrete:
                wall(Path(box(0.28, 0, 0.43, horizon)), [shade, .clear], from: pt(0.28, 0.3), to: pt(0.71, 0.3))
                for x in [0.27, 0.50, 0.72, 0.92] {
                    line([pt(x, 0), pt(x, horizon)], shade.opacity(0.55))
                    context.fill(Path(ellipseIn: box(x + 0.016, 0.23, 0.006, 0.007)), with: .color(shade))
                }
            }

            wall(Path(box(0, horizon, 1, 1 - horizon)), [base, tint.opacity(isDay ? 0.32 : 0.19), base],
                 from: pt(0.55, horizon), to: pt(0.55, 1))
            // Scale the gradient with its ellipse to avoid a visible edge at the horizon.
            var floorLight = context
            floorLight.translateBy(x: w * 0.50, y: h * 0.77)
            floorLight.scaleBy(x: w * 0.49, y: h * 0.14)
            let pool = Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2))
            let floorGlow = tint.opacity(isDay ? 0.23 : 0.17)
            floorLight.fill(pool, with: .radialGradient(Gradient(colors: [floorGlow, .clear]),
                                                        center: .zero, startRadius: 0, endRadius: 1))
        }
    }
}

enum GarageLighting: String, CaseIterable, Identifiable {
    case automatic, daylight, day, night

    var id: Self { self }

    var title: String {
        switch self {
        case .automatic: "跟随 App"
        case .daylight: "随日夜"
        case .day: "白天"
        case .night: "夜晚"
        }
    }

    func isDay(at date: Date, weather: NinebotWeather?, colorScheme: ColorScheme) -> Bool {
        switch self {
        case .day: return true
        case .night: return false
        case .automatic: return colorScheme == .light
        case .daylight:
            if let weather, abs(date.timeIntervalSince(weather.observedAt)) < 3600 {
                return weather.isDay
            }
            return NinebotDaylight.isDay(at: date)
        }
    }
}

enum GaragePaintFinish: String, CaseIterable, Identifiable {
    case glossy, satin, matte

    var id: Self { self }

    var title: String {
        switch self {
        case .glossy: "亮面"
        case .satin: "缎面"
        case .matte: "哑光"
        }
    }
}

private struct GarageAppearance: Equatable {
    var backdrop: GarageBackdrop
    var lighting: GarageLighting
    var paintHex: Int
    var finish: GaragePaintFinish
    var livery: GarageLivery
    var caliper: GarageCaliper
    var isManual: Bool
    var manualWeather: TeslaWeather

    func weather(_ latest: NinebotWeather?) -> TeslaWeather? {
        isManual ? manualWeather : latest?.condition
    }
}

struct VehicleGarageView: View {
    let snapshot: NinebotVehicleSnapshot
    let liveWeather: NinebotWeather?
    var chargingPage = false
    var entranceID: String? = nil

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var showsAppearance = false
    @State private var cabin = HighlandCabin()
    @AppStorage("NinePlus.garage.stageBackdrop") private var backdrop: GarageBackdrop = .studio
    @AppStorage("NinePlus.garage.lighting") private var lighting: GarageLighting = .automatic
    @AppStorage("NinePlus.garage.paint") private var paintHex = GaragePaint.defaultHex
    @AppStorage("NinePlus.garage.paintFinish") private var finish: GaragePaintFinish = .glossy
    @AppStorage("NinePlus.garage.livery") private var livery: GarageLivery = .plain
    @AppStorage("NinePlus.garage.caliper") private var caliper: GarageCaliper = .original
    @AppStorage("NinePlus.garage.manual") private var isManual = false
    @AppStorage("NinePlus.garage.weather") private var manualWeather: TeslaWeather = .clear

    private var appearance: GarageAppearance {
        GarageAppearance(backdrop: backdrop, lighting: lighting, paintHex: paintHex,
                         finish: finish, livery: livery, caliper: caliper, isManual: isManual, manualWeather: manualWeather)
    }

    init(snapshot: NinebotVehicleSnapshot, liveWeather: NinebotWeather?, chargingPage: Bool = false, entranceID: String? = nil) {
        self.snapshot = snapshot
        self.liveWeather = liveWeather
        self.chargingPage = chargingPage
        self.entranceID = entranceID
    }

    private var state: NinebotVehicleState { snapshot.state }
    private var isCharging: Bool { state.isCharging == true }
    private var isDriving: Bool { !isCharging && state.isRiding == true }
    private var weather: TeslaWeather? { appearance.weather(liveWeather) }
    private var range: Double? { state.localEstimatedMileage ?? state.endurance ?? state.aiEstimatedMileage }
    private var foreground: Color { Color(uiColor: GaragePaint.color(0x19242D)) }

    private func ink(_ isDay: Bool) -> Color { isDay ? foreground : .white }

    private func accent(_ isDay: Bool) -> Color {
        isCharging ? Color(uiColor: GaragePaint.color(isDay ? 0x08634A : 0x87FFC7)) : ink(isDay)
    }

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            garageCard(at: timeline.date)
        }
        .clipShape(.rect(cornerRadius: 30))
        .overlay {
            RoundedRectangle(cornerRadius: 30)
                .strokeBorder(.white.opacity(0.13), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .onChange(of: isDriving) { _, driving in
            if driving { cabin = HighlandCabin() }
        }
        .onChange(of: entranceID) { _, _ in cabin = HighlandCabin() }
        .sheet(isPresented: $showsAppearance) {
            GarageAppearanceView(appearance: appearance, liveWeather: liveWeather) { selection in
                backdrop = selection.backdrop
                lighting = selection.lighting
                paintHex = selection.paintHex
                finish = selection.finish
                livery = selection.livery
                caliper = selection.caliper
                isManual = selection.isManual
                manualWeather = selection.manualWeather
            }
            .presentationDragIndicator(.hidden)
        }
    }

    private func garageCard(at date: Date) -> some View {
        let isDay = lighting.isDay(at: date, weather: liveWeather, colorScheme: colorScheme)
        let stage = carStage(isDay: isDay)
        let backdrop = GarageStageBackdrop(appearance: appearance, liveWeather: liveWeather, isDay: isDay)

        return VStack(spacing: 0) {
            header(isDay: isDay)
                .padding(.horizontal, 18)
                .padding(.top, 18)
                .zIndex(1)
            stage.frame(height: chargingPage ? 265 : 298)
            footer(isDay: isDay)
                .padding(.horizontal, 18)
                .padding(.bottom, 17)
        }
        .frame(maxWidth: .infinity)
        .background { backdrop }
    }

    private func carStage(isDay: Bool) -> GarageCarStage {
        let onPanelTap: ((HighlandPanel) -> Void)?
        let screenTap: (() -> Void)?
        if chargingPage || isDriving {
            onPanelTap = nil
            screenTap = nil
        } else {
            onPanelTap = { panel in togglePanel(panel) }
            screenTap = { cabin.screenOn.toggle() }
        }
        return GarageCarStage(
            appearance: appearance,
            liveWeather: liveWeather,
            isDay: isDay,
            isDriving: isDriving,
            speed: state.currentSpeedKmh,
            isCharging: isCharging,
            entranceID: entranceID,
            cabin: isDriving ? HighlandCabin() : cabin,
            onPanelTap: onPanelTap,
            onScreenTap: screenTap
        )
    }

    private func header(isDay: Bool) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 12) {
                reading(isDay: isDay)
                Spacer(minLength: 4)
                appearanceButton(isDay: isDay)
            }
            VStack(alignment: .leading, spacing: 10) {
                appearanceButton(isDay: isDay)
                reading(isDay: isDay)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(ink(isDay))
    }

    private func reading(isDay: Bool) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(chargingPage ? (isCharging ? "正在充电" : "当前电量") : "预估续航")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(ink(isDay).opacity(0.85))
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(readingValue)
                    .font(.system(size: typeSize.isAccessibilitySize ? 44 : 52, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text(chargingPage ? "%" : "km")
                    .font(.title3.weight(.semibold))
            }
            .lineLimit(1)
            .foregroundStyle(accent(isDay))
            .accessibilityElement(children: .combine)
            if !chargingPage, state.battery != nil {
                ProgressView(value: state.batteryFraction)
                    .tint(Color(red: 0.35, green: 0.91, blue: 0.59))
                    .frame(width: 68)
                    .padding(.vertical, 3)
                    .accessibilityHidden(true)
            }
            Text(chargingPage ? (isCharging ? state.chargingPowerText : "未连接充电器") : "\(state.primaryStatusText) · \(state.batteryText)")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(ink(isDay).opacity(0.85))
        }
        .shadow(color: .black.opacity(isDay ? 0 : 0.35), radius: 8, y: 2)
    }

    private var readingValue: String {
        if chargingPage { return state.battery?.formatted() ?? "--" }
        return range.flatMap { $0.isFinite && $0 >= 0 ? $0.formatted(.number.precision(.fractionLength(0))) : nil } ?? "--"
    }

    private func appearanceButton(isDay: Bool) -> some View {
        Button {
            showsAppearance = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "slider.horizontal.3")
                Text(isManual ? "手动" : "实时")
            }
            .font(.footnote.weight(.semibold))
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(.ultraThinMaterial, in: .capsule)
            .environment(\.colorScheme, isDay ? .light : .dark)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("场景与外观")
        .accessibilityValue(isManual ? "手动天气" : "实时天气")
    }

    private func footer(isDay: Bool) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            if chargingPage {
                ProgressView(value: state.batteryFraction)
                    .tint(accent(isDay))
                    .accessibilityLabel("当前电量")
                    .accessibilityValue(state.batteryText)
                if isCharging {
                    ViewThatFits(in: .horizontal) {
                        HStack { timeToCharge; Spacer(minLength: 12); fullRange(isDay: isDay) }
                        VStack(alignment: .leading, spacing: 5) { timeToCharge; fullRange(isDay: isDay) }
                    }
                } else {
                    Text("预估续航 \(state.localEstimatedMileageText)")
                }
            } else if weather == .ice {
                Label("路面结冰风险", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Color(uiColor: GaragePaint.color(isDay ? 0x82501A : 0xFFD280)))
            }
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(ink(isDay).opacity(0.90))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func togglePanel(_ panel: HighlandPanel) {
        guard !isDriving else { return }
        if cabin.openPanels.contains(panel) {
            cabin.openPanels.remove(panel)
        } else {
            cabin.openPanels.insert(panel)
        }
    }

    private var timeToCharge: some View {
        Text("预计充满 \(state.estimatedFullChargeTimeText)")
    }

    @ViewBuilder private func fullRange(isDay: Bool) -> some View {
        if let range = eliteFullChargeRange(for: state) {
            Text("满电约 \(range.formatted(.number.precision(.fractionLength(0)))) km")
                .foregroundStyle(accent(isDay))
        }
    }

}

private struct GarageCarStage: View {
    let appearance: GarageAppearance
    let liveWeather: NinebotWeather?
    let isDay: Bool
    var isDriving = false
    var speed: Double? = nil
    var isCharging = false
    var entranceID: String? = nil
    var cabin = HighlandCabin()
    var onPanelTap: ((HighlandPanel) -> Void)? = nil
    var onScreenTap: (() -> Void)? = nil

    var body: some View {
        let weather = appearance.weather(liveWeather)
        TeslaModel3SceneView(
            isDriving: isDriving,
            speed: isDriving ? speed : nil,
            isCharging: isCharging,
            weather: weather,
            isDay: isDay,
            entranceID: entranceID,
            backdrop: appearance.backdrop,
            paintHex: appearance.paintHex,
            paintFinish: appearance.finish,
            livery: appearance.livery,
            caliper: appearance.caliper,
            cabin: cabin,
            onPanelTap: onPanelTap,
            onScreenTap: onScreenTap
        )
        .mask {
            LinearGradient(stops: [
                .init(color: .clear, location: 0),
                .init(color: .black, location: 0.10),
                .init(color: .black, location: 0.87),
                .init(color: .clear, location: 1)
            ], startPoint: .top, endPoint: .bottom)
        }
        .overlay {
            GaragePrecipitation(weather: weather, wind: appearance.isManual ? nil : liveWeather?.windSpeed, foreground: true)
        }
    }
}

private struct GarageStageBackdrop: View {
    let appearance: GarageAppearance
    let liveWeather: NinebotWeather?
    let isDay: Bool

    var body: some View {
        let weather = appearance.weather(liveWeather)
        GarageStudioArt(theme: appearance.backdrop, isDay: isDay)
            .overlay {
                GaragePrecipitation(weather: weather, wind: appearance.isManual ? nil : liveWeather?.windSpeed, foreground: false)
            }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

private struct GarageAppearanceView: View {
    private enum Panel: String, CaseIterable, Identifiable {
        case scene = "场景", weather = "天气", paint = "车漆", trim = "拉花与卡钳"
        var id: Self { self }
    }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.dismiss) private var dismiss
    @Environment(\.self) private var environment
    @State private var draft: GarageAppearance
    @State private var previewReady = false
    @State private var panel: Panel = .scene
    let liveWeather: NinebotWeather?
    let onApply: (GarageAppearance) -> Void

    private let swatches = [0xE6E5E2, 0xAEB0B2, 0x282B33, 0x962636, 0x225799, 0x49706A, 0xBC7345]
    private var selectionTint: Color { colorScheme == .dark ? Color(uiColor: GaragePaint.color(0x98CBFF)) : Color(uiColor: GaragePaint.color(0x215DA2)) }

    init(appearance: GarageAppearance, liveWeather: NinebotWeather?, onApply: @escaping (GarageAppearance) -> Void) {
        _draft = State(initialValue: appearance)
        self.liveWeather = liveWeather
        self.onApply = onApply
    }

    var body: some View {
        VStack(spacing: 10) {
            preview
                .padding(.horizontal, 18)
                .padding(.top, 8)
            Picker("外观类别", selection: $panel) {
                ForEach(Panel.allCases) { panel in Text(panel.rawValue).tag(panel) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 18)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    switch panel {
                    case .scene: sceneControls
                    case .weather: weatherControls
                    case .paint: paintControls
                    case .trim: trimControls
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
            }
            .id(panel)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .task {
            // Let the sheet finish presenting before creating a second Metal view.
            do { try await Task.sleep(for: .milliseconds(350)) } catch { return }
            previewReady = true
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                Button("取消") { dismiss() }
                    .foregroundStyle(.secondary)
                    .frame(minHeight: 44)
                Spacer()
                Text("场景与外观").font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                Button("应用") { onApply(draft); dismiss() }
                    .fontWeight(.semibold)
                    .foregroundStyle(colorScheme == .dark ? .black : .white)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 44)
                    .background(selectionTint, in: .capsule)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .background(.regularMaterial)
        }
    }

    private var preview: some View {
        TimelineView(.everyMinute) { timeline in
            previewCard(isDay: draft.lighting.isDay(at: timeline.date, weather: liveWeather, colorScheme: colorScheme))
        }
    }

    private func previewCard(isDay: Bool) -> some View {
        let stage = GarageCarStage(appearance: draft, liveWeather: liveWeather, isDay: isDay)
        let backdrop = GarageStageBackdrop(appearance: draft, liveWeather: liveWeather, isDay: isDay)
        return Group {
            if previewReady {
                stage
            } else {
                ProgressView().tint(isDay ? .black : .white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityLabel("正在载入车模")
            }
        }
        .frame(maxWidth: verticalSizeClass == .compact ? 340 : 600)
        .frame(height: verticalSizeClass == .compact ? 128 : 252)
        .background { backdrop }
        .clipShape(.rect(cornerRadius: 24))
        .overlay(alignment: .bottomLeading) {
            Text(panel == .trim ? draft.livery.title : draft.backdrop.title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isDay ? .black : .white)
                .padding(12)
                .allowsHitTesting(false)
        }
        .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.12)).allowsHitTesting(false) }
    }

    private var sceneControls: some View {
        Group {
            Picker("场景光线", selection: $draft.lighting) {
                ForEach(GarageLighting.allCases) { lighting in Text(lighting.title).tag(lighting) }
            }
            .pickerStyle(.segmented)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 10)], spacing: 10) {
                ForEach(GarageBackdrop.allCases) { backdrop in
                    sceneOption(backdrop)
                }
            }
        }
    }

    private func sceneOption(_ backdrop: GarageBackdrop) -> some View {
        let selected = draft.backdrop == backdrop
        let isDay = draft.lighting.isDay(at: Date(), weather: liveWeather, colorScheme: colorScheme)
        return Button {
            draft.backdrop = backdrop
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                GarageStudioArt(theme: backdrop, isDay: isDay)
                    .aspectRatio(1.65, contentMode: .fit)
                    .clipShape(.rect(cornerRadius: 9))
                HStack(spacing: 4) {
                    Text(backdrop.title)
                    Spacer(minLength: 0)
                    if selected { Image(systemName: "checkmark.circle.fill").foregroundStyle(selectionTint) }
                }
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 3)
            }
            .padding(6)
            .background(.primary.opacity(selected ? 0.08 : 0.04), in: .rect(cornerRadius: 15))
            .overlay { RoundedRectangle(cornerRadius: 15).strokeBorder(selected ? selectionTint : .primary.opacity(0.12)) }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var weatherControls: some View {
        Group {
            Picker("天气模式", selection: $draft.isManual) {
                Text("实时").tag(false)
                Text("手动").tag(true)
            }
            .pickerStyle(.segmented)

            if draft.isManual {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: 8)], spacing: 8) {
                    ForEach(TeslaWeather.allCases) { weather in
                        let selected = draft.manualWeather == weather
                        Button {
                            draft.manualWeather = weather
                        } label: {
                            VStack(spacing: 6) {
                                Image(systemName: weather.systemImage).font(.title3)
                                Text(weather.title).font(.caption.weight(.medium))
                            }
                            .frame(maxWidth: .infinity, minHeight: 65)
                            .foregroundStyle(selected ? selectionTint : .primary)
                            .background(.primary.opacity(selected ? 0.10 : 0.055), in: .rect(cornerRadius: 14))
                            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(selected ? selectionTint : .clear) }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            } else {
                Label(liveWeather?.condition.title ?? "暂未获取车辆位置的天气", systemImage: liveWeather?.condition.systemImage ?? "location.slash")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var paintControls: some View {
        Group {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(swatches, id: \.self) { hex in
                        let selected = draft.paintHex == hex
                        Button {
                            draft.paintHex = hex
                        } label: {
                            Circle()
                                .fill(Color(uiColor: GaragePaint.color(hex)))
                                .overlay {
                                    Circle().fill(RadialGradient(colors: [.white.opacity(0.8), .white.opacity(0.23), .clear, .black.opacity(0.64)],
                                                                 center: .topLeading, startRadius: 3, endRadius: 46))
                                }
                                .frame(width: 42, height: 42)
                                .padding(4)
                                .overlay { Circle().strokeBorder(selected ? selectionTint : .clear, lineWidth: 2) }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(String(format: "车漆 #%06X", hex))
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            }
            .scrollIndicators(.hidden)
            ColorPicker("自定义颜色", selection: paint, supportsOpacity: false)
                .padding(12)
                .background(.primary.opacity(0.06), in: .rect(cornerRadius: 13))
            Picker("车漆质感", selection: $draft.finish) {
                ForEach(GaragePaintFinish.allCases) { finish in Text(finish.title).tag(finish) }
            }
            .pickerStyle(.segmented)
        }
    }

    private var trimControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("车身拉花").font(.subheadline.weight(.semibold)).accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 10)], spacing: 10) {
                ForEach(GarageLivery.allCases) { livery in
                    liveryOption(livery)
                }
            }
            Text("制动卡钳").font(.subheadline.weight(.semibold)).accessibilityAddTraits(.isHeader)
            Picker("制动卡钳", selection: $draft.caliper) {
                ForEach(GarageCaliper.allCases) { caliper in Text(caliper.title).tag(caliper) }
            }
            .pickerStyle(.segmented)
        }
    }

    private func liveryOption(_ livery: GarageLivery) -> some View {
        let isSelected = draft.livery == livery
        return Button {
            draft.livery = livery
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Image(livery.previewAsset)
                    .resizable()
                    .aspectRatio(2.35, contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .background(.gray.opacity(colorScheme == .dark ? 0.23 : 0.13), in: .rect(cornerRadius: 10))
                    .accessibilityHidden(true)
                HStack(spacing: 4) {
                    Text(livery.title)
                    Spacer(minLength: 0)
                    if isSelected { Image(systemName: "checkmark.circle.fill").foregroundStyle(selectionTint) }
                }
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 3)
            }
            .padding(6)
            .padding(.bottom, 2)
            .background(.primary.opacity(isSelected ? 0.08 : 0.04), in: .rect(cornerRadius: 15))
            .overlay { RoundedRectangle(cornerRadius: 15).strokeBorder(isSelected ? selectionTint : .primary.opacity(0.12)) }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var paint: Binding<Color> {
        Binding {
            Color(uiColor: GaragePaint.color(draft.paintHex))
        } set: { color in
            let resolved = color.resolve(in: environment)
            let bytes = [resolved.red, resolved.green, resolved.blue].map { Int((min(max($0, 0), 1) * 255).rounded()) }
            draft.paintHex = (bytes[0] << 16) | (bytes[1] << 8) | bytes[2]
        }
    }
}

enum GaragePaint {
    static let defaultHex = 0xE6E5E2

    static func color(_ hex: Int) -> UIColor {
        UIColor(red: CGFloat((hex >> 16) & 255) / 255,
                green: CGFloat((hex >> 8) & 255) / 255,
                blue: CGFloat(hex & 255) / 255, alpha: 1)
    }
}

// The model wraps this texture around the body. U runs from the tail to the nose.
// V=0.5 is the centerline and V=0.25 and 0.75 are the visible door faces.
enum GarageLivery: String, CaseIterable, Identifiable {
    case plain, sprint, touring, apex, tide, copper, prism, circuit, heritage, pulse, frost

    var id: Self { self }
    var previewAsset: String { "LiveryPreview-\(rawValue)" }

    var title: String {
        switch self {
        case .plain: "原色车漆"
        case .sprint: "液态铬银"
        case .touring: "午夜电台"
        case .apex: "街头闪电"
        case .tide: "青柠涂鸦"
        case .copper: "橘猫出逃"
        case .prism: "糖果魔方"
        case .circuit: "像素幽灵"
        case .heritage: "复古漫画"
        case .pulse: "霓虹夜跑"
        case .frost: "极地豹纹"
        }
    }

    func texture(paint hex: Int) -> Any {
        let paint = GaragePaint.color(hex)
        guard self != .plain else { return paint }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let size = CGSize(width: 1024, height: 512)
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            let context = renderer.cgContext
            context.setFillColor(paint.cgColor)
            context.fill(CGRect(origin: .zero, size: size))
            context.scaleBy(x: size.width, y: size.height)
            drawDecals(in: context)
        }
    }

    private func drawDecals(in context: CGContext) {
        let ink = 0x1D2031, cream = 0xFFF0DA
        func polygon(_ hex: Int, _ coordinates: [(CGFloat, CGFloat)]) {
            context.setFillColor(GaragePaint.color(hex).cgColor)
            context.beginPath()
            context.addLines(between: coordinates.map { CGPoint(x: $0.0, y: $0.1) })
            context.closePath()
            context.fillPath()
        }
        func oval(_ hex: Int, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) {
            context.setFillColor(GaragePaint.color(hex).cgColor)
            context.fillEllipse(in: CGRect(x: x, y: y, width: width, height: height))
        }
        func swoosh(_ hex: Int, _ offset: CGFloat = 0) {
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 0.07, y: 0.22 + offset))
            path.addCurve(to: CGPoint(x: 0.88, y: 0.33 + offset),
                          control1: CGPoint(x: 0.50, y: 0.40 + offset), control2: CGPoint(x: 0.52, y: 0.22 + offset))
            path.addCurve(to: CGPoint(x: 0.07, y: 0.22 + offset),
                          control1: CGPoint(x: 0.57, y: 0.30 + offset), control2: CGPoint(x: 0.48, y: 0.41 + offset))
            context.addPath(path)
            context.setFillColor(GaragePaint.color(hex).cgColor)
            context.fillPath()
        }
        func star(_ hex: Int, _ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) {
            let ry = radius * 0.68
            polygon(hex, [(x - radius, y), (x - radius * 0.22, y - ry * 0.22), (x, y - ry),
                          (x + radius * 0.22, y - ry * 0.22), (x + radius, y), (x + radius * 0.22, y + ry * 0.22),
                          (x, y + ry), (x - radius * 0.22, y + ry * 0.22)])
        }
        if self == .apex {
            polygon(0xF58245, [(0.74, 0.49), (1, 0.45), (1, 0.55), (0.84, 0.52), (0.90, 0.51)])
        } else if self == .pulse {
            star(0xBB6BFF, 0.88, 0.50, 0.069)
        }
        for mirror in [false, true] {
            context.saveGState()
            if mirror {
                context.translateBy(x: 0, y: 1)
                context.scaleBy(x: 1, y: -1)
            }
            switch self {
            case .plain: break
            case .sprint:
                swoosh(0x182736, -0.012)
                swoosh(0x2D5875, 0.005)
                swoosh(0xABC9DC, 0.022)
                swoosh(0xF0F8FF, 0.030)
                star(0x6889A7, 0.48, 0.306, 0.038)
                star(0x7D9CB5, 0.61, 0.342, 0.018)
            case .touring:
                polygon(0x24263F, [(0, 0.32), (0.22, 0.35), (0.65, 0.26), (0.87, 0.24), (1, 0.27), (1, 0.16), (0, 0.16)])
                for index in 0..<18 {
                    let x = 0.25 + CGFloat(index) * 0.026
                    let height = 0.016 + abs(sin(Double(index) * 0.77)) * 0.055
                    let y = 0.246 - height / 2
                    context.setFillColor(GaragePaint.color(index.isMultiple(of: 3) ? 0xD78CF8 : 0x55CBDB).cgColor)
                    context.fill(CGRect(x: x, y: y, width: 0.010, height: height))
                }
                star(0xE7DCFC, 0.77, 0.282, 0.033)
            case .apex:
                polygon(ink, [(0.05, 0.16), (0.41, 0.35), (0.62, 0.34), (0.54, 0.29), (0.93, 0.30), (0.59, 0.14)])
                polygon(0xFF7738, [(0.14, 0.185), (0.43, 0.328), (0.57, 0.325), (0.48, 0.269), (0.87, 0.284), (0.55, 0.182)])
                polygon(cream, [(0.29, 0.22), (0.43, 0.31), (0.50, 0.31), (0.42, 0.255), (0.68, 0.268), (0.52, 0.224)])
            case .tide:
                swoosh(ink, -0.052)
                swoosh(0x6EEC9C, -0.045)
                swoosh(0xC7F750, -0.021)
                for (x, y, radius) in [(0.27, 0.30, 0.05), (0.47, 0.31, 0.026), (0.58, 0.24, 0.048), (0.70, 0.29, 0.032)] {
                    star(0x358D70, x, y, radius)
                }
            case .copper:
                swoosh(0xDB8269, -0.065)
                // The sill cuts off the low-V part of the door texture.
                context.translateBy(x: 0, y: 0.035)
                oval(ink, 0.40, 0.235, 0.23, 0.109)
                polygon(ink, [(0.410, 0.266), (0.420, 0.354), (0.483, 0.323), (0.553, 0.330), (0.600, 0.354), (0.621, 0.270)])
                oval(0xF99D54, 0.408, 0.241, 0.214, 0.096)
                polygon(0xF99D54, [(0.420, 0.268), (0.429, 0.343), (0.488, 0.315), (0.546, 0.322), (0.593, 0.343), (0.613, 0.273)])
                oval(cream, 0.455, 0.246, 0.115, 0.040)
                oval(ink, 0.461, 0.282, 0.017, 0.012)
                oval(ink, 0.549, 0.282, 0.017, 0.012)
                oval(ink, 0.502, 0.264, 0.022, 0.010)
                star(0xD56272, 0.69, 0.307, 0.032)
                star(0xD56272, 0.32, 0.279, 0.023)
            case .prism:
                polygon(0xAD7AE4, [(0, 0.20), (0.25, 0.32), (0.44, 0.26), (0.37, 0.17)])
                polygon(0xE981AA, [(0.28, 0.34), (0.55, 0.32), (0.62, 0.23), (0.44, 0.22)])
                polygon(0xF1AE62, [(0.55, 0.32), (0.80, 0.34), (0.93, 0.27), (0.63, 0.23)])
                polygon(0x66C2BE, [(0.43, 0.21), (0.62, 0.22), (0.75, 0.14), (0.55, 0.12)])
                star(0xFFF3DD, 0.57, 0.27, 0.052)
            case .circuit:
                polygon(0x684FC6, [(0.12, 0.17), (0.24, 0.325), (0.67, 0.325), (0.72, 0.27), (0.84, 0.25), (0.84, 0.18)])
                let sprite = ["..####..", ".######.", "##.##.##", "##.##.##", "########", "########", "##.##.##", "#...#..#"]
                for (row, pixels) in sprite.enumerated() {
                    for (column, pixel) in pixels.enumerated() where pixel == "#" {
                        context.setFillColor(GaragePaint.color(0xB7FAE5).cgColor)
                        context.fill(CGRect(x: 0.43 + CGFloat(column) * 0.024, y: 0.338 - CGFloat(row) * 0.013, width: 0.024, height: 0.013))
                    }
                }
                star(0xFFD496, 0.32, 0.275, 0.026)
                star(0xFFD496, 0.68, 0.287, 0.024)
            case .heritage:
                polygon(ink, [(0.09, 0.19), (0.2, 0.30), (0.34, 0.26), (0.41, 0.36), (0.50, 0.31), (0.59, 0.35), (0.59, 0.29), (0.89, 0.27), (0.73, 0.22), (0.80, 0.17)])
                polygon(0xEAB655, [(0.13, 0.20), (0.22, 0.285), (0.35, 0.25), (0.42, 0.34), (0.50, 0.296), (0.57, 0.329), (0.56, 0.278), (0.83, 0.263), (0.70, 0.224), (0.75, 0.18)])
                for row in 0..<3 {
                    for column in 0..<8 {
                        oval(0xB6645D, 0.27 + CGFloat(column) * 0.020, 0.208 + CGFloat(row) * 0.011, 0.007, 0.0045)
                    }
                }
                star(cream, 0.51, 0.25, 0.055)
            case .pulse:
                polygon(0x292240, [(0, 0.16), (1, 0.16), (1, 0.30), (0.66, 0.25), (0.50, 0.34), (0.36, 0.26), (0, 0.29)])
                swoosh(0xC355E9, -0.047)
                swoosh(0xFC94DB, -0.035)
                swoosh(0x56DFD9, -0.020)
                star(0xF9CDFA, 0.61, 0.28, 0.028)
            case .frost:
                polygon(0x6EACBF, [(0, 0.13), (1, 0.13), (0.78, 0.29), (0.61, 0.26), (0.43, 0.36), (0.20, 0.34), (0, 0.29)])
                for (x, y, width) in [(0.19, 0.265, 0.075), (0.26, 0.304, 0.054), (0.29, 0.237, 0.070), (0.36, 0.278, 0.069), (0.42, 0.316, 0.056), (0.45, 0.230, 0.071), (0.52, 0.268, 0.061), (0.59, 0.211, 0.051), (0.62, 0.246, 0.058), (0.70, 0.214, 0.060)] {
                    oval(0x254D61, x, y, width, width * 0.52)
                    oval(0xBDE7E9, x + width * 0.22, y + width * 0.13, width * 0.64, width * 0.28)
                }
            }
            context.restoreGState()
        }
    }
}

enum GarageCaliper: String, CaseIterable, Identifiable {
    case original, red, green, blue

    var id: Self { self }
    var title: String {
        switch self {
        case .original: "原厂银"
        case .red: "红色"
        case .green: "绿色"
        case .blue: "蓝色"
        }
    }

    var color: UIColor {
        switch self {
        case .original: GaragePaint.color(0x939BA2)
        case .red: GaragePaint.color(0xD92238)
        case .green: GaragePaint.color(0x50B93D)
        case .blue: GaragePaint.color(0x2969E3)
        }
    }
}
