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
    // Use movement telemetry even if lock status is stale or unavailable.
    private var isDriving: Bool { state.isRideActive }
    private var weather: TeslaWeather? { appearance.weather(liveWeather) }
    private var range: Double? { state.localEstimatedMileage ?? state.endurance ?? state.aiEstimatedMileage }
    private var ink: Color { .white }
    private var accent: Color { isCharging ? Color(uiColor: GaragePaint.color(0x87FFC7)) : ink }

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
        .onChange(of: isDriving || isCharging) { _, inUse in
            if inUse { cabin = HighlandCabin() }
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
            header
                .padding(.horizontal, 18)
                .padding(.top, 18)
                .zIndex(1)
            // Match the home stage on the charging tab as well, including wide layouts.
            stage.frame(height: 298)
            footer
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
        if chargingPage || isDriving || isCharging {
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
            cabin: (isDriving || isCharging) ? HighlandCabin() : cabin,
            onPanelTap: onPanelTap,
            onScreenTap: screenTap
        )
    }

    private var header: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 12) {
                reading
                Spacer(minLength: 4)
                appearanceButton
            }
            VStack(alignment: .leading, spacing: 10) {
                appearanceButton
                reading
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(ink)
    }

    private var reading: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(chargingPage ? (isCharging ? "正在充电" : "当前电量") : "预估续航")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(ink.opacity(0.85))
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(readingValue)
                    .font(.system(size: typeSize.isAccessibilitySize ? 44 : 52, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text(chargingPage ? "%" : "km")
                    .font(.title3.weight(.semibold))
            }
            .lineLimit(1)
            .foregroundStyle(accent)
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
                .foregroundStyle(ink.opacity(0.85))
        }
        .shadow(color: .black.opacity(0.44), radius: 8, y: 2)
    }

    private var readingValue: String {
        if chargingPage { return state.battery?.formatted() ?? "--" }
        return range.flatMap { $0.isFinite && $0 >= 0 ? $0.formatted(.number.precision(.fractionLength(0))) : nil } ?? "--"
    }

    private var appearanceButton: some View {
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
            .environment(\.colorScheme, .dark)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("场景与外观")
        .accessibilityValue(isManual ? "手动天气" : "实时天气")
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 9) {
            if chargingPage {
                ProgressView(value: state.batteryFraction)
                    .tint(accent)
                    .accessibilityLabel("当前电量")
                    .accessibilityValue(state.batteryText)
                if isCharging {
                    ViewThatFits(in: .horizontal) {
                        HStack { timeToCharge; Spacer(minLength: 12); fullRange }
                        VStack(alignment: .leading, spacing: 5) { timeToCharge; fullRange }
                    }
                } else {
                    Text("预估续航 \(state.localEstimatedMileageText)")
                }
            } else if weather == .ice {
                Label("路面结冰风险", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Color(uiColor: GaragePaint.color(0xFFD280)))
            }
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(ink.opacity(0.90))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func togglePanel(_ panel: HighlandPanel) {
        guard !isDriving, !isCharging else { return }
        if cabin.openPanels.contains(panel) {
            cabin.openPanels.remove(panel)
        } else {
            cabin.openPanels.insert(panel)
        }
    }

    private var timeToCharge: some View {
        Text("预计充满 \(state.estimatedFullChargeTimeText)")
    }

    @ViewBuilder private var fullRange: some View {
        if let range = eliteFullChargeRange(for: state) {
            Text("满电约 \(range.formatted(.number.precision(.fractionLength(0)))) km")
                .foregroundStyle(accent)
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
                ProgressView().tint(.white)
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
                .foregroundStyle(.white)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(.black.opacity(0.52), in: .capsule)
                .padding(10)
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
                        Image("GarageCarPreview")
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
            Text("车身拉花 · 20 套").font(.subheadline.weight(.semibold)).accessibilityAddTraits(.isHeader)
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
                    .aspectRatio(1.72, contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .background(Color(uiColor: GaragePaint.color(0x171B24)), in: .rect(cornerRadius: 10))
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
    case plain
    case volt, lunar, carbon, gulf, rally, endurance, vector, turbo
    case midnight, rose, chrome, mint, ultramarine, koi, tiger, orca
    case panda, radish, ghost, astro

    var id: Self { self }
    var previewAsset: String { "LiveryPreview-\(rawValue)" }
    var title: String { design?.title ?? "原色车漆" }

    private var design: GarageWrap? {
        switch self {
        case .plain: nil
        case .volt: .init("荧光切线", .slash, 0x171B22, 0xC8FF30, "VOLT")
        case .lunar: .init("月面勘测", .racing, 0xDAE0E6, 0xFF663A, "17")
        case .carbon: .init("赤焰碳黑", .flame, 0x141318, 0xFF4A3D, "IGNITE")
        case .gulf: .init("海湾复古", .roundel, 0x9FD4ED, 0xF98C35, "07")
        case .rally: .init("荒原拉力", .racing, 0xCCB89B, 0xAD5839, "52")
        case .endurance: .init("耐力 24", .roundel, 0x124C47, 0xE5BA69, "24")
        case .vector: .init("紫电矢量", .slash, 0x291E57, 0xCC8DFF, "VX")
        case .turbo: .init("蓝线疾驰", .racing, 0x2450A6, 0x62DFF3, "81")
        case .midnight: .init("午夜声波", .wave, 0x1B2140, 0x68F5D8, "FM")
        case .rose: .init("玫瑰花火", .petals, 0x65243E, 0xF8C5CF, "ROSE")
        case .chrome: .init("银弧反射", .wave, 0x344153, 0xDEEAF5, "CHROME")
        case .mint: .init("薄荷汽水", .bubbles, 0x147F70, 0xBAF3BA, "POP")
        case .ultramarine: .init("克莱因蓝", .type, 0x233ABD, 0xEEEFFF, "BLUE")
        case .koi: .init("红锦入浪", .koi, 0xDAD8C9, 0xD7444B, "KOI")
        case .tiger: .init("橘虎疾影", .tiger, 0xE8803E, 0x272125, "TIGER")
        case .orca: .init("黑白虎鲸", .orca, 0x111F32, 0x63D5E9, "ORCA")
        case .panda: .init("熊猫特快", .mascot, 0x31574C, 0xE0F5A4, "PANDA")
        case .radish: .init("萝卜安可", .mascot, 0x692C5C, 0xF690B7, "ENCORE")
        case .ghost: .init("幽灵夜班", .mascot, 0x453477, 0xCAA8FF, "BOO")
        case .astro: .init("星际漫游", .stars, 0x1C2D66, 0xFFA773, "ASTRO")
        }
    }

    func texture(paint hex: Int) -> Any {
        let paint = GaragePaint.color(hex)
        guard let design else { return paint }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let size = CGSize(width: 1024, height: 512)
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            let context = renderer.cgContext
            context.setFillColor(paint.cgColor)
            context.fill(CGRect(origin: .zero, size: size))
            context.scaleBy(x: size.width, y: size.height)
            design.draw(in: context)
        }
    }
}

private struct GarageWrap {
    enum Motif {
        case slash, racing, flame, roundel, wave, petals, bubbles, type
        case koi, tiger, orca, mascot, stars
    }

    let title: String
    let motif: Motif
    let primary: Int
    let accent: Int
    let mark: String
    private let ink = 0x161A25
    private let paper = 0xF3F2E9

    init(_ title: String, _ motif: Motif, _ primary: Int, _ accent: Int, _ mark: String) {
        self.title = title
        self.motif = motif
        self.primary = primary
        self.accent = accent
        self.mark = mark
    }

    func draw(in context: CGContext) {
        let hood = WrapCanvas(context: context, mirrored: true)
        // Body-space UVs continue over the panel seams and both halves of the hood.
        hood.polygon(primary, [(0.70, 0.45), (0.93, 0.415), (1, 0.44), (1, 0.56), (0.93, 0.585), (0.70, 0.55), (0.79, 0.50)])
        hood.polygon(accent, [(0.78, 0.492), (0.88, 0.474), (1, 0.485), (1, 0.502), (0.89, 0.487)])
        hood.polygon(accent, [(0.83, 0.513), (0.94, 0.51), (1, 0.52), (1, 0.533), (0.91, 0.524)])
        if motif == .roundel || motif == .racing {
            hood.oval(paper, 0.855, 0.476, 0.070, 0.052)
            hood.text(mark, x: 0.890, y: 0.502, size: 0.037, color: ink)
        } else if motif == .mascot {
            character(hood, x: 0.88, y: 0.505, width: 0.092, height: 0.064)
        } else {
            hood.spark(accent, x: 0.885, y: 0.535, size: 0.022)
        }

        for mirrored in [false, true] {
            context.saveGState()
            if mirrored {
                context.translateBy(x: 0, y: 1)
                context.scaleBy(x: 1, y: -1)
            }
            drawFlank(WrapCanvas(context: context, mirrored: mirrored))
            context.restoreGState()
        }
    }

    private func drawFlank(_ canvas: WrapCanvas) {
        canvas.polygon(primary, [(0, 0.16), (0.08, 0.34), (0.24, 0.38), (0.44, 0.329),
                                 (0.63, 0.353), (0.79, 0.429), (1, 0.451), (1, 0.306),
                                 (0.82, 0.27), (0.66, 0.215), (0.36, 0.185), (0.12, 0.15)])
        switch motif {
        case .slash:
            canvas.polygon(accent, [(0.08, 0.329), (0.26, 0.370), (0.49, 0.308), (0.64, 0.312),
                                    (0.95, 0.418), (0.78, 0.337), (0.56, 0.270), (0.36, 0.301)])
            canvas.polygon(paper, [(0.31, 0.285), (0.48, 0.224), (0.65, 0.239), (0.89, 0.322), (0.59, 0.254)])
            canvas.text(mark, x: 0.53, y: 0.300, size: 0.068, color: ink)
        case .racing, .roundel:
            canvas.ribbon(accent, lift: -0.009, thickness: 0.037)
            canvas.ribbon(paper, lift: -0.022, thickness: 0.009)
            if motif == .roundel {
                canvas.oval(paper, 0.40, 0.251, 0.17, 0.110)
            } else {
                canvas.polygon(paper, [(0.39, 0.252), (0.54, 0.243), (0.58, 0.338), (0.43, 0.349)])
                for index in 0..<5 {
                    canvas.oval(accent, 0.15 + CGFloat(index) * 0.026, 0.303, 0.016, 0.017)
                }
            }
            canvas.text(mark, x: 0.485, y: 0.302, size: 0.105, color: ink)
        case .wave, .flame:
            canvas.ribbon(accent, lift: 0.016, thickness: 0.066)
            canvas.ribbon(motif == .flame ? 0xFFAD5B : paper, lift: 0.023, thickness: 0.012)
            canvas.ribbon(ink, lift: -0.015, thickness: 0.023)
            if motif == .flame {
                for index in 0..<4 {
                    let x = 0.19 + CGFloat(index) * 0.12
                    canvas.polygon(accent, [(x, 0.264), (x - 0.072, 0.338), (x + 0.096, 0.293)])
                }
            }
            canvas.text(mark, x: 0.57, y: 0.297, size: 0.058, color: ink)
        case .type:
            canvas.ribbon(accent, lift: -0.027, thickness: 0.046)
            canvas.text(mark, x: 0.50, y: 0.301, size: 0.108, color: paper)
        case .petals, .bubbles, .stars:
            canvas.ribbon(accent, lift: -0.034, thickness: 0.017)
            for index in 0..<14 {
                let x = 0.19 + CGFloat(index) * 0.049
                let y = 0.251 + CGFloat((index * 7) % 9) * 0.012
                let size = 0.012 + CGFloat(index % 3) * 0.006
                if motif == .stars {
                    canvas.spark(index.isMultiple(of: 2) ? accent : paper, x: x, y: y, size: size)
                } else {
                    canvas.oval(accent, x, y, size, size * (motif == .petals ? 0.54 : 0.86))
                    canvas.oval(paper, x + size * 0.2, y + size * 0.13, size * 0.29, size * 0.26)
                }
            }
            canvas.text(mark, x: 0.51, y: 0.306, size: 0.060, color: paper)
        case .koi, .orca:
            canvas.ribbon(motif == .koi ? 0x356C8C : accent, lift: -0.006, thickness: 0.066)
            canvas.ribbon(paper, lift: -0.015, thickness: 0.013)
            canvas.oval(motif == .koi ? accent : ink, 0.40, 0.266, 0.21, 0.074)
            canvas.polygon(motif == .koi ? accent : ink, [(0.41, 0.293), (0.33, 0.267), (0.35, 0.311), (0.32, 0.333)])
            canvas.polygon(motif == .koi ? 0xF48976 : ink, [(0.47, 0.327), (0.51, 0.366), (0.54, 0.327)])
            canvas.oval(paper, 0.542, 0.288, 0.028, 0.015)
            canvas.oval(ink, 0.565, 0.309, 0.010, 0.011)
            canvas.text(mark, x: 0.69, y: 0.291, size: 0.047, color: paper)
        case .tiger:
            for index in 0..<9 {
                let x = 0.13 + CGFloat(index) * 0.082
                canvas.polygon(accent, [(x, 0.377), (x + 0.055, 0.349), (x + 0.035, 0.306), (x + 0.097, 0.255), (x + 0.011, 0.285)])
            }
            canvas.ribbon(ink, lift: -0.029, thickness: 0.041)
            canvas.text(mark, x: 0.51, y: 0.257, size: 0.064, color: paper)
        case .mascot:
            canvas.ribbon(accent, lift: 0.005, thickness: 0.049)
            character(canvas, x: 0.49, y: 0.31, width: 0.192, height: 0.105)
            canvas.spark(paper, x: 0.33, y: 0.343, size: 0.020)
            canvas.spark(paper, x: 0.65, y: 0.35, size: 0.016)
            canvas.text(mark, x: 0.69, y: 0.291, size: 0.056, color: ink)
        }
    }

    private func character(_ canvas: WrapCanvas, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) {
        if mark == "PANDA" {
            canvas.oval(ink, x - width * 0.52, y + height * 0.30, width * 0.33, height * 0.40)
            canvas.oval(ink, x + width * 0.20, y + height * 0.30, width * 0.33, height * 0.40)
        } else if mark == "ENCORE" {
            canvas.oval(0x91D47C, x - width * 0.26, y + height * 0.35, width * 0.29, height * 0.48)
            canvas.oval(0x42AA73, x + width * 0.02, y + height * 0.35, width * 0.32, height * 0.40)
        }
        canvas.oval(mark == "ENCORE" ? accent : paper, x - width / 2, y - height / 2, width, height)
        if mark == "BOO" {
            canvas.polygon(paper, [(x - width / 2, y), (x - width * 0.50, y - height * 0.65),
                                   (x - width * 0.19, y - height * 0.38), (x + width * 0.03, y - height * 0.61),
                                   (x + width * 0.23, y - height * 0.38), (x + width * 0.50, y - height * 0.62), (x + width / 2, y)])
        } else if mark == "ENCORE" {
            canvas.polygon(accent, [(x - width * 0.39, y - height * 0.19), (x - width * 0.10, y - height * 0.73), (x + width * 0.37, y - height * 0.26)])
        }
        for offset: CGFloat in [-0.26, 0.13] {
            canvas.oval(ink, x + width * offset, y - height * 0.06, width * (mark == "PANDA" ? 0.21 : 0.12), height * 0.24)
        }
        canvas.oval(ink, x - width * 0.06, y - height * 0.22, width * 0.12, height * 0.09)
    }
}

private struct WrapCanvas {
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

    func text(_ value: String, x: CGFloat, y: CGFloat, size: CGFloat, color: Int) {
        let fontName = "HelveticaNeue-CondensedBlack" as CFString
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
