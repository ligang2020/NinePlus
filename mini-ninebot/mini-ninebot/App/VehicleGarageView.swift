import SwiftUI
import UIKit
import QuartzCore

enum GarageBackdrop: String, CaseIterable, Identifiable {
    case studio = "Studio"
    case pearl, titanium, obsidian, jade, glacier, amber, violet

    var id: Self { self }
    var title: String {
        switch self {
        case .studio: "云灰展厅"
        case .pearl: "珍珠画廊"
        case .titanium: "钛银工坊"
        case .obsidian: "曜石展台"
        case .jade: "青瓷空间"
        case .glacier: "冰川穹顶"
        case .amber: "琥珀光廊"
        case .violet: "暮紫光棚"
        }
    }

    var tone: Int {
        switch self {
        case .studio: 0xA6BBCB
        case .pearl: 0xF1DFCA
        case .titanium: 0x9EA9B4
        case .obsidian: 0x77869B
        case .jade: 0x7DBAB0
        case .glacier: 0x8EC8EC
        case .amber: 0xE5A26C
        case .violet: 0xBFA4DB
        }
    }

    var reflectionTint: UIColor { GaragePaint.color(tone) }
}

// These are lighting treatments for the same virtual studio, aligned to its ground plane.
private struct GarageStudioArt: View {
    var theme: GarageBackdrop
    var isDay: Bool

    var body: some View {
        let tint = Color(uiColor: theme.reflectionTint)
        let base = Color(white: isDay ? (theme == .obsidian ? 0.75 : 0.90) : 0.045)
        ZStack {
            base
            RadialGradient(colors: [tint.opacity(isDay ? 0.62 : 0.27), .clear],
                           center: UnitPoint(x: 0.63, y: 0.44), startRadius: 0, endRadius: 290)
            Canvas { context, size in
                let w = size.width, h = size.height
                let horizon = h * 0.65
                let light = isDay ? Color.white.opacity(0.42) : tint.opacity(0.19)
                let shade = isDay ? tint.opacity(0.33) : Color.black.opacity(0.45)
                var floor = Path()
                floor.addRect(CGRect(x: 0, y: horizon, width: w, height: h - horizon))
                context.fill(floor, with: .linearGradient(Gradient(colors: [shade, .clear]),
                                                           startPoint: CGPoint(x: 0, y: horizon), endPoint: CGPoint(x: 0, y: h)))
                switch theme {
                case .studio, .pearl:
                    let dome = Path(ellipseIn: CGRect(x: w * 0.14, y: h * 0.06, width: w * 0.77, height: h * 0.69))
                    context.fill(dome, with: .linearGradient(Gradient(colors: [light, .clear]),
                                                           startPoint: CGPoint(x: w * 0.5, y: 0), endPoint: CGPoint(x: w * 0.5, y: horizon)))
                    if theme == .pearl { context.stroke(dome, with: .color(light), lineWidth: 1) }
                case .titanium, .amber:
                    let count = theme == .titanium ? 7 : 4
                    for index in 0..<count {
                        let x = w * (0.29 + CGFloat(index) * (0.60 / CGFloat(count)))
                        var beam = Path()
                        beam.move(to: CGPoint(x: x, y: h * 0.16))
                        beam.addLine(to: CGPoint(x: x + w * 0.06, y: horizon))
                        context.stroke(beam, with: .linearGradient(Gradient(colors: [light, .clear]),
                                       startPoint: CGPoint(x: 0, y: h * 0.16), endPoint: CGPoint(x: 0, y: horizon)),
                                       lineWidth: theme == .titanium ? 1 : max(w * 0.019, 2))
                    }
                case .obsidian, .violet:
                    for index in 0..<(theme == .obsidian ? 1 : 3) {
                        let offset = CGFloat(index) * h * 0.06
                        let beam = Path(roundedRect: CGRect(x: w * 0.20, y: h * 0.19 + offset,
                                                           width: w * 0.72, height: 2), cornerRadius: 1)
                        context.fill(beam, with: .linearGradient(Gradient(colors: [.clear, light, .clear]),
                                     startPoint: CGPoint(x: w * 0.20, y: 0), endPoint: CGPoint(x: w * 0.92, y: 0)))
                    }
                case .jade, .glacier:
                    for index in 0..<3 {
                        let expand = CGFloat(index) * w * 0.13
                        let arch = Path(roundedRect: CGRect(x: w * 0.34 - expand / 2, y: h * 0.13 - expand / 4,
                                                           width: w * 0.49 + expand, height: h * 0.50 + expand / 4),
                                        cornerRadius: theme == .jade ? w * 0.21 : w * 0.03)
                        context.stroke(arch, with: .linearGradient(Gradient(colors: [light, .clear]),
                                       startPoint: CGPoint(x: 0, y: h * 0.11), endPoint: CGPoint(x: 0, y: horizon)), lineWidth: 1.4)
                    }
                }
            }
            LinearGradient(colors: [base.opacity(0.7), .clear, base.opacity(0.85)],
                           startPoint: .top, endPoint: .bottom)
        }
        .accessibilityHidden(true)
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
    @State private var showsCabinControls = false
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
            if !chargingPage && showsCabinControls && !isDriving {
                cabinControls(isDay: isDay)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 16)
            }
        }
        .frame(maxWidth: .infinity)
        .background { backdrop }
    }

    private func carStage(isDay: Bool) -> GarageCarStage {
        let onPanelTap: ((HighlandPanel) -> Void)?
        if chargingPage || isDriving {
            onPanelTap = nil
        } else {
            onPanelTap = { panel in togglePanel(panel) }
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
            onPanelTap: onPanelTap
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
            } else {
                HStack(spacing: 6) {
                    Label(isDriving ? "拖动旋转" : "点绿点开合 · 拖动旋转", systemImage: "rotate.3d")
                    Spacer(minLength: 5)
                    Button {
                        showsCabinControls.toggle()
                    } label: {
                        Label("车模控制", systemImage: showsCabinControls ? "chevron.up" : "chevron.down")
                            .labelStyle(.titleAndIcon)
                            .padding(.horizontal, 11)
                            .frame(minHeight: 44)
                            .background(ink(isDay).opacity(0.10), in: .capsule)
                    }
                    .buttonStyle(.plain)
                    .disabled(isDriving)
                    .opacity(isDriving ? 0.45 : 1)
                    .accessibilityValue(isDriving ? "行驶中不可用" : showsCabinControls ? "已展开" : "已折叠")
                }
                if weather == .ice {
                    Label("路面结冰风险", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Color(uiColor: GaragePaint.color(isDay ? 0x82501A : 0xFFD280)))
                }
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

    private func cabinControls(isDay: Bool) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 134 : 85), spacing: 7)], spacing: 7) {
            ForEach(HighlandPanel.allCases) { panel in
                let opened = cabin.openPanels.contains(panel)
                cabinButton(panel.title, image: panel == .frunk ? "car.front.fill" : panel == .trunk ? "car.rear.fill" : "door.left.hand.open",
                            isDay: isDay, selected: opened, value: opened ? "已打开" : "已关闭") {
                    togglePanel(panel)
                }
            }
            cabinButton("中控屏", image: "display", isDay: isDay, selected: cabin.screenOn, value: cabin.screenOn ? "已点亮" : "已熄灭") {
                cabin.screenOn.toggle()
            }
        }
    }

    private func cabinButton(_ title: String, image: String, isDay: Bool, selected: Bool, value: String,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: image)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(selected ? Color(uiColor: GaragePaint.color(isDay ? 0x08634A : 0xA3FFD6)) : ink(isDay))
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(ink(isDay).opacity(selected ? 0.14 : 0.08), in: .rect(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityValue(value)
        .accessibilityAddTraits(selected ? .isSelected : [])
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
            onPanelTap: onPanelTap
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
        ScrollView {
            VStack(spacing: 16) {
                TimelineView(.everyMinute) { timeline in
                    let isDay = draft.lighting.isDay(at: timeline.date, weather: liveWeather, colorScheme: colorScheme)
                    Group {
                        if previewReady {
                            GarageCarStage(appearance: draft, liveWeather: liveWeather, isDay: isDay)
                        } else {
                            ProgressView().tint(isDay ? .black : .white)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .accessibilityLabel("正在载入车模")
                        }
                    }
                        .frame(height: 288)
                        .background { GarageStageBackdrop(appearance: draft, liveWeather: liveWeather, isDay: isDay) }
                        .clipShape(.rect(cornerRadius: 24))
                        .overlay(alignment: .bottomLeading) {
                            Label(draft.backdrop.title, systemImage: "rotate.3d")
                                .font(.caption.weight(.semibold))
                                .padding(12)
                                .foregroundStyle(isDay ? .black : .white)
                                .allowsHitTesting(false)
                        }
                        .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.09)).allowsHitTesting(false) }
                }
                Picker("外观类别", selection: $panel) {
                    ForEach(Panel.allCases) { panel in Text(panel.rawValue).tag(panel) }
                }
                .pickerStyle(.segmented)

                VStack(alignment: .leading, spacing: 16) {
                    switch panel {
                    case .scene: sceneControls
                    case .weather: weatherControls
                    case .paint: paintControls
                    case .trim: trimControls
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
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

    private var sceneControls: some View {
        Group {
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(GarageBackdrop.allCases) { backdrop in
                        let selected = draft.backdrop == backdrop
                        Button {
                            draft.backdrop = backdrop
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                GarageStudioArt(theme: backdrop, isDay: draft.lighting.isDay(at: Date(), weather: liveWeather, colorScheme: colorScheme))
                                    .frame(width: 108, height: 70)
                                    .clipShape(.rect(cornerRadius: 9))
                                HStack {
                                    Text(backdrop.title)
                                    Spacer(minLength: 0)
                                    if selected { Image(systemName: "checkmark.circle.fill").foregroundStyle(selectionTint) }
                                }
                                .font(.caption.weight(.semibold))
                            }
                            .padding(5)
                            .background(.primary.opacity(0.06), in: .rect(cornerRadius: 14))
                            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(selected ? selectionTint : .primary.opacity(0.12)) }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            }
            .scrollIndicators(.hidden)
            Picker("场景光线", selection: $draft.lighting) {
                ForEach(GarageLighting.allCases) { lighting in Text(lighting.title).tag(lighting) }
            }
            .pickerStyle(.segmented)
        }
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
        Group {
            Picker("车身拉花", selection: $draft.livery) {
                ForEach(GarageLivery.allCases) { livery in Text(livery.title).tag(livery) }
            }
            .pickerStyle(.menu)
            Picker("制动卡钳", selection: $draft.caliper) {
                ForEach(GarageCaliper.allCases) { caliper in Text(caliper.title).tag(caliper) }
            }
            .pickerStyle(.segmented)
        }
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

// The paint UVs in the bundled model wrap across the hood and around both flanks.
enum GarageLivery: String, CaseIterable, Identifiable {
    case plain, sprint, touring, apex, tide, copper, prism, circuit, heritage, pulse, frost

    var id: Self { self }
    var title: String {
        switch self {
        case .plain: "无拉花"
        case .sprint: "双线竞速"
        case .touring: "旅行腰线"
        case .apex: "弯心切线"
        case .tide: "潮汐斜纹"
        case .copper: "赤铜侧裙"
        case .prism: "棱镜拼色"
        case .circuit: "赛道棋格"
        case .heritage: "复古三色"
        case .pulse: "荧光脉冲"
        case .frost: "冰蓝渐变"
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
            func band(_ y: CGFloat, _ width: CGFloat, _ hex: Int) {
                context.setFillColor(GaragePaint.color(hex).cgColor)
                context.fill(CGRect(x: 0, y: y, width: 1, height: width))
            }
            func flanks(_ color: Int, _ points: [CGPoint]) {
                context.setFillColor(GaragePaint.color(color).cgColor)
                for mirror in [false, true] {
                    context.beginPath()
                    context.addLines(between: points.map { CGPoint(x: $0.x, y: mirror ? 1 - $0.y : $0.y) })
                    context.closePath()
                    context.fillPath()
                }
            }
            let white = 0xF4F0E5, slate = 0x212936
            let luminance = ((hex >> 16 & 255) * 3 + (hex >> 8 & 255) * 6 + (hex & 255)) / 10
            let contrast = luminance > 140 ? slate : white
            switch self {
            case .plain: break
            case .sprint:
                band(0.417, 0.064, contrast)
                band(0.519, 0.064, contrast)
            case .touring:
                band(0.280, 0.037, contrast)
                band(0.683, 0.037, contrast)
                band(0.263, 0.008, 0xE88857)
                band(0.729, 0.008, 0xE88857)
            case .apex:
                flanks(0xBF253D, [CGPoint(x: 0.05, y: 0.20), CGPoint(x: 0.32, y: 0.20), CGPoint(x: 0.77, y: 0.39), CGPoint(x: 0.62, y: 0.39)])
                flanks(white, [CGPoint(x: 0.08, y: 0.18), CGPoint(x: 0.33, y: 0.18), CGPoint(x: 0.74, y: 0.35), CGPoint(x: 0.70, y: 0.35)])
            case .tide:
                for index in 0..<4 {
                    let x = CGFloat(index) * 0.15 + 0.12
                    flanks(index.isMultiple(of: 2) ? 0x166C86 : 0x61CBCB, [CGPoint(x: x, y: 0.16), CGPoint(x: x + 0.08, y: 0.16), CGPoint(x: x + 0.21, y: 0.36), CGPoint(x: x + 0.16, y: 0.36)])
                }
            case .copper:
                band(0, 0.242, 0x663627)
                band(0.758, 0.242, 0x663627)
                band(0.242, 0.021, 0xF4A368)
                band(0.737, 0.021, 0xF4A368)
            case .prism:
                flanks(0x563995, [CGPoint(x: 0, y: 0.16), CGPoint(x: 0.58, y: 0.16), CGPoint(x: 0.42, y: 0.38), CGPoint(x: 0, y: 0.31)])
                flanks(0xC065AC, [CGPoint(x: 0.44, y: 0.29), CGPoint(x: 0.73, y: 0.15), CGPoint(x: 1, y: 0.25), CGPoint(x: 0.90, y: 0.33)])
            case .circuit:
                for column in 0..<9 {
                    let x = 0.19 + CGFloat(column) * 0.065
                    let y: CGFloat = column.isMultiple(of: 2) ? 0.24 : 0.29
                    flanks(contrast, [CGPoint(x: x, y: y), CGPoint(x: x + 0.065, y: y), CGPoint(x: x + 0.065, y: y + 0.05), CGPoint(x: x, y: y + 0.05)])
                }
            case .heritage:
                band(0.395, 0.058, 0x286C93)
                band(0.453, 0.074, white)
                band(0.527, 0.058, 0xA52C3D)
            case .pulse:
                flanks(0x273127, [CGPoint(x: 0, y: 0.12), CGPoint(x: 1, y: 0.13), CGPoint(x: 1, y: 0.22), CGPoint(x: 0.49, y: 0.345), CGPoint(x: 0.39, y: 0.275), CGPoint(x: 0, y: 0.295)])
                flanks(0xADF540, [CGPoint(x: 0, y: 0.28), CGPoint(x: 0.39, y: 0.26), CGPoint(x: 0.49, y: 0.33), CGPoint(x: 1, y: 0.21), CGPoint(x: 1, y: 0.23), CGPoint(x: 0.49, y: 0.35), CGPoint(x: 0.39, y: 0.28), CGPoint(x: 0, y: 0.30)])
            case .frost:
                if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [GaragePaint.color(0x2E87BD).cgColor, paint.cgColor] as CFArray, locations: [0, 1]) {
                    for mirror in [false, true] {
                        context.saveGState()
                        context.clip(to: CGRect(x: 0, y: mirror ? 0.50 : 0, width: 1, height: 0.50))
                        context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: mirror ? 0.79 : 0.21),
                                                   end: CGPoint(x: 0, y: mirror ? 0.62 : 0.38), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                        context.restoreGState()
                    }
                }
            }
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
