import SwiftUI
import UIKit
import QuartzCore
import CoreText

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
    private var isDriving: Bool { !isCharging && state.isLocked == false }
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
        .overlay {
            GaragePrecipitation(weather: weather, wind: appearance.isManual ? nil : liveWeather?.windSpeed, foreground: true)
        }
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
    }
}

private struct GarageStageBackdrop: View {
    let appearance: GarageAppearance
    let liveWeather: NinebotWeather?
    let isDay: Bool

    var body: some View {
        let weather = appearance.weather(liveWeather)
        GarageStudioArt(theme: appearance.backdrop, isDay: isDay)
            .overlay { GarageSkyWeather(weather: weather, isDay: isDay) }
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
        .overlay {
            GaragePrecipitation(weather: draft.weather(liveWeather), wind: draft.isManual ? nil : liveWeather?.windSpeed, foreground: true)
        }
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
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 10)], spacing: 10) {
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
                Color.clear
                    .aspectRatio(1.50, contentMode: .fit)
                    .background { GarageStudioArt(theme: backdrop, isDay: isDay) }
                    .overlay(alignment: .bottom) {
                        Image(draft.livery.previewAsset)
                            .resizable()
                            .scaledToFit()
                            .brightness(isDay ? 0 : -0.17)
                            .padding(.horizontal, 4)
                            .accessibilityHidden(true)
                    }
                    .clipShape(.rect(cornerRadius: 11))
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
    case radish, encore, glowstick, ghost, panda, koi, orca, tiger, milano, atelier, alpine
    case martini, grid, rally, numberZero, numberEight, typeR, polaroid, sakura, comet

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
        default: collection?.title ?? rawValue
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
        } else if let collection {
            collection.drawHood(in: context)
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
            default:
                collection?.draw(in: context, mirrored: mirror)

            }
            context.restoreGState()
        }
    }
}


private extension GarageLivery {
    var collection: GarageWrap? {
        switch self {
        case .radish: .init("萝卜乐队", .radish, 0xE9628E, 0x63BF86, "MAY")
        case .encore: .init("五月安可", .sound, 0x8A6EE2, 0xEDBCE3, "ENCORE")
        case .glowstick: .init("蓝色荧光海", .pulse, 0x425BCC, 0x86F1EF, "LIVE")
        case .ghost: .init("软糖幽灵", .ghost, 0x8D76B3, 0xF4ECF4, "BOO")
        case .panda: .init("熊猫急送", .panda, 0x305C43, 0xDEF4B5, "PANDA")
        case .koi: .init("锦鲤来信", .koi, 0xB94047, 0xF8D098, "KOI")
        case .orca: .init("深海虎鲸", .orca, 0x244A76, 0x89DAEC, "ORCA")
        case .tiger: .init("山林虎纹", .tiger, 0xD58236, 0xF9D676, "WILD")
        case .milano: .init("米兰社团", .monogram, 0x74364E, 0xF6C590, "MLN")
        case .atelier: .init("巴黎工坊", .signature, 0x303841, 0xDFC49B, "ATELIER")
        case .alpine: .init("北境户外", .mountain, 0x345E70, 0xD5ECE4, "NORTH")
        case .martini: .init("意式车队", .belt, 0x2657B1, 0x63D6ED, "33")
        case .grid: .init("格旗起跑", .checker, 0x292D3B, 0xE5FD67, "GRID")
        case .rally: .init("尘土拉力", .rally, 0xA64432, 0xFBD08A, "19")
        case .numberZero: .init("零号原型", .number, 0x273832, 0xB1DE83, "00")
        case .numberEight: .init("八号领跑", .roundel, 0xB84347, 0xFFDBA1, "08")
        case .typeR: .init("R 字档案", .letter, 0x3B4380, 0xD4C9F3, "R")
        case .polaroid: .init("彩色底片", .film, 0x3E556B, 0xEAAE5A, "35")
        case .sakura: .init("樱吹雪", .blossom, 0x9D466D, 0xFFC9DC, "SAKURA")
        case .comet: .init("银尾彗星", .comet, 0x425384, 0xABDDF2, "COMET")
        default: nil
        }
    }
}

private struct GarageWrap {
    enum Motif {
        case radish, sound, pulse, ghost, panda, koi, orca, tiger, monogram, signature, mountain
        case belt, checker, rally, number, roundel, letter, film, blossom, comet
    }

    let title: String
    let motif: Motif
    let primary: Int
    let accent: Int
    let mark: String

    init(_ title: String, _ motif: Motif, _ primary: Int, _ accent: Int, _ mark: String) {
        self.title = title
        self.motif = motif
        self.primary = primary
        self.accent = accent
        self.mark = mark
    }

    func drawHood(in context: CGContext) {
        let canvas = DoorCanvas(context: context, mirrored: false)
        if [.belt, .checker, .rally, .roundel, .number].contains(motif) {
            canvas.polygon(primary, [(0.72, 0.479), (1, 0.470), (1, 0.503), (0.79, 0.508)])
            canvas.polygon(accent, [(0.77, 0.515), (1, 0.511), (1, 0.524), (0.80, 0.530)])
        } else {
            canvas.spark(accent, x: 0.89, y: 0.50, size: 0.035)
        }
    }

    func draw(in context: CGContext, mirrored: Bool) {
        let canvas = DoorCanvas(context: context, mirrored: mirrored)
        let cream = 0xFFF5E5
        let black = 0x252331
        switch motif {
        case .radish, .ghost, .panda:
            canvas.ribbon(motif == .ghost ? primary : accent, lift: 0.019, thickness: motif == .ghost ? 0.13 : 0.066)
            canvas.ribbon(motif == .ghost ? 0xC2AADF : primary, lift: -0.019, thickness: 0.049)
            canvas.oval(motif == .radish ? 0xF68BAC : cream, 0.40, 0.249, 0.18, 0.096)
            if motif == .radish {
                canvas.oval(accent, 0.46, 0.329, 0.037, 0.060)
                canvas.oval(0x378B68, 0.50, 0.326, 0.061, 0.036)
                canvas.polygon(0xF68BAC, [(0.439, 0.271), (0.471, 0.221), (0.535, 0.264)])
            } else if motif == .panda {
                canvas.oval(black, 0.409, 0.316, 0.050, 0.037)
                canvas.oval(black, 0.521, 0.316, 0.050, 0.037)
                canvas.oval(black, 0.438, 0.275, 0.034, 0.028)
                canvas.oval(black, 0.510, 0.275, 0.034, 0.028)
            } else {
                canvas.polygon(cream, [(0.41, 0.279), (0.401, 0.229), (0.465, 0.247), (0.513, 0.225), (0.575, 0.252), (0.568, 0.292)])
            }
            canvas.oval(black, 0.446, 0.283, 0.013, 0.013)
            canvas.oval(black, 0.519, 0.283, 0.013, 0.013)
            canvas.spark(cream, x: 0.62, y: 0.316, size: 0.018)
            canvas.spark(cream, x: 0.35, y: 0.295, size: 0.015)
            canvas.text(mark, x: 0.68, y: 0.275, size: 0.030, color: black)
        case .sound, .pulse:
            canvas.ribbon(primary, lift: 0.013, thickness: 0.090)
            for index in 0..<25 {
                let x = 0.20 + CGFloat(index) * 0.024
                let envelope = 1 - CGFloat(abs(index - 12)) / 15
                let h = 0.009 + abs(sin(CGFloat(index) * 1.9)) * (0.016 + 0.054 * envelope)
                canvas.oval(index.isMultiple(of: 3) ? cream : accent, x, 0.26 - h / 2, 0.007, h)
            }
            canvas.text(mark, x: 0.49, y: 0.321, size: 0.034, color: cream)
        case .koi, .orca:
            canvas.ribbon(primary, lift: -0.014, thickness: 0.080)
            canvas.ribbon(accent, lift: -0.003, thickness: 0.013)
            for i in 0..<(motif == .koi ? 3 : 2) {
                let x = 0.33 + CGFloat(i) * 0.145
                let y = i.isMultiple(of: 2) ? 0.300 : 0.253
                canvas.oval(cream, x, y, 0.128, 0.045)
                canvas.oval(primary, x + 0.029, y + 0.013, 0.069, 0.031)
                canvas.polygon(accent, [(x + 0.020, y + 0.022), (x - 0.027, y + 0.041), (x - 0.023, y + 0.005)])
                canvas.oval(black, x + 0.104, y + 0.024, 0.009, 0.010)
            }
        case .tiger:
            canvas.ribbon(accent, lift: 0.010, thickness: 0.105)
            for i in 0..<9 {
                let x = 0.13 + CGFloat(i) * 0.078
                let y = 0.24 + sin(CGFloat(i) * 0.84) * 0.038
                canvas.polygon(i.isMultiple(of: 3) ? black : primary,
                               [(x, y + 0.071), (x + 0.066, y + 0.063), (x + 0.027, y - 0.015), (x + 0.025, y + 0.038)])
            }
        case .monogram, .signature, .letter:
            canvas.ribbon(primary, lift: 0.014, thickness: 0.104)
            canvas.ribbon(accent, lift: 0.066, thickness: 0.012)
            if motif == .monogram {
                for row in 0..<2 {
                    for col in 0..<8 {
                        canvas.spark(accent, x: 0.22 + CGFloat(col) * 0.078, y: 0.241 + CGFloat(row) * 0.045, size: 0.010)
                    }
                }
            }
            canvas.text(mark, x: 0.49, y: 0.286, size: motif == .letter ? 0.108 : 0.054, color: cream, serif: motif == .signature)
        case .mountain, .rally:
            canvas.polygon(primary, [(0.08, 0.180), (0.23, 0.222), (0.39, 0.345), (0.49, 0.294), (0.59, 0.347), (0.70, 0.269), (0.89, 0.281), (0.78, 0.181)])
            canvas.polygon(accent, [(0.30, 0.272), (0.39, 0.345), (0.47, 0.303), (0.40, 0.307), (0.36, 0.275)])
            canvas.polygon(accent, [(0.51, 0.300), (0.59, 0.347), (0.67, 0.290), (0.60, 0.309), (0.58, 0.294)])
            canvas.text(mark, x: 0.56, y: 0.252, size: 0.044, color: cream)
        case .belt, .checker, .number, .roundel:
            canvas.polygon(primary, [(0.05, 0.205), (0.38, 0.245), (0.89, 0.337), (0.81, 0.277), (0.52, 0.212), (0.06, 0.175)])
            canvas.polygon(accent, [(0.09, 0.222), (0.39, 0.261), (0.90, 0.356), (0.88, 0.338), (0.38, 0.246), (0.06, 0.210)])
            if motif == .checker {
                for row in 0..<3 {
                    for col in 0..<9 where (row + col).isMultiple(of: 2) {
                        let x = 0.16 + CGFloat(col) * 0.038
                        let y = 0.22 + CGFloat(row) * 0.020 + CGFloat(col) * 0.007
                        canvas.polygon(cream, [(x, y), (x + 0.034, y + 0.006), (x + 0.043, y + 0.025), (x + 0.009, y + 0.019)])
                    }
                }
                canvas.text(mark, x: 0.61, y: 0.284, size: 0.042, color: black)
            } else {
                if motif == .roundel { canvas.oval(cream, 0.407, 0.228, 0.170, 0.124) }
                if motif == .number { canvas.polygon(primary, [(0.37, 0.224), (0.56, 0.224), (0.61, 0.347), (0.42, 0.347)]) }
                canvas.text(mark, x: 0.49, y: 0.292, size: 0.090, color: motif == .roundel ? black : motif == .number ? accent : cream)
            }
        case .film:
            canvas.ribbon(primary, lift: 0.01, thickness: 0.105)
            for i in 0..<12 {
                let x = 0.18 + CGFloat(i) * 0.053
                let color = [accent, 0xF17C83, 0x68C7AC, 0x72B7E6][i % 4]
                canvas.polygon(color, [(x, 0.231), (x + 0.045, 0.231), (x + 0.063, 0.303), (x + 0.018, 0.303)])
                canvas.oval(cream, x + 0.020, 0.312, 0.014, 0.007)
            }
        case .blossom, .comet:
            canvas.ribbon(primary, lift: 0.010, thickness: 0.105)
            canvas.ribbon(accent, lift: 0.004, thickness: 0.032)
            for i in 0..<13 {
                let x = 0.19 + CGFloat(i) * 0.052
                let y = 0.268 + sin(CGFloat(i) * 2.37) * 0.057
                let size: CGFloat = i.isMultiple(of: 3) ? 0.020 : 0.010
                if motif == .blossom {
                    for petal in 0..<5 {
                        let angle = CGFloat(petal) * 2 * .pi / 5
                        canvas.oval(accent, x + cos(angle) * size, y + sin(angle) * size * 0.64, size, size * 0.64)
                    }
                    canvas.oval(cream, x, y, size * 0.65, size * 0.46)
                } else {
                    canvas.spark(i.isMultiple(of: 3) ? accent : cream, x: x, y: y, size: size)
                }
            }
        }
    }
}

private struct DoorCanvas {
    let context: CGContext
    let mirrored: Bool

    func polygon(_ color: Int, _ points: [(CGFloat, CGFloat)]) {
        let path = CGMutablePath()
        path.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
        path.closeSubpath()
        context.setFillColor(GaragePaint.color(color).cgColor)
        context.addPath(path)
        context.fillPath()
    }

    func oval(_ color: Int, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) {
        context.setFillColor(GaragePaint.color(color).cgColor)
        context.fillEllipse(in: CGRect(x: x, y: y, width: width, height: height))
    }

    func spark(_ color: Int, x: CGFloat, y: CGFloat, size: CGFloat) {
        let height = size * 0.74
        polygon(color, [(x - size, y), (x - 0.23 * size, y - 0.23 * height), (x, y - height),
                        (x + 0.23 * size, y - 0.23 * height), (x + size, y), (x + 0.23 * size, y + 0.23 * height),
                        (x, y + height), (x - 0.23 * size, y + 0.23 * height)])
    }

    func ribbon(_ color: Int, lift: CGFloat, thickness: CGFloat) {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0.08, y: 0.18 + lift))
        path.addCurve(to: CGPoint(x: 0.89, y: 0.29 + lift), control1: CGPoint(x: 0.35, y: 0.30 + lift), control2: CGPoint(x: 0.62, y: 0.19 + lift))
        path.addCurve(to: CGPoint(x: 0.08, y: 0.18 + lift), control1: CGPoint(x: 0.61, y: 0.23 + lift + thickness), control2: CGPoint(x: 0.32, y: 0.25 + lift + thickness))
        context.setFillColor(GaragePaint.color(color).cgColor)
        context.addPath(path)
        context.fillPath()
    }

    func text(_ value: String, x: CGFloat, y: CGFloat, size: CGFloat, color: Int, serif: Bool = false) {
        let fontName = (serif ? "Georgia-BoldItalic" : "HelveticaNeue-CondensedBlack") as CFString
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName(fontName, 64, nil),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): GaragePaint.color(color).cgColor,
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: value, attributes: attributes))
        let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        let scaleX = size / 84
        let scaleY = size / 60
        context.saveGState()
        context.translateBy(x: x, y: y)
        context.scaleBy(x: mirrored ? scaleX : -scaleX, y: scaleY)
        context.textMatrix = .identity
        context.textPosition = CGPoint(x: -bounds.midX, y: -bounds.midY)
        CTLineDraw(line, context)
        context.restoreGState()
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
