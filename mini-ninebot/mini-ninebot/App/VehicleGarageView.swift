import SwiftUI
import UIKit

enum GarageBackdrop: String, CaseIterable, Identifiable {
    case studio = "Studio"
    case road = "Road", desert = "Desert", forest = "Forest", city = "City"

    var id: Self { self }
    var photoAsset: String? { self == .studio ? nil : "Garage\(rawValue)" }
    var title: String {
        switch self {
        case .studio: "展台"
        case .road: "公路"
        case .desert: "沙漠"
        case .forest: "森林"
        case .city: "城市"
        }
    }

    var reflectionTint: UIColor {
        switch self {
        case .studio: UIColor(white: 0.78, alpha: 1)
        case .road: UIColor(red: 0.68, green: 0.80, blue: 1, alpha: 1)
        case .desert: UIColor(red: 1, green: 0.73, blue: 0.49, alpha: 1)
        case .forest: UIColor(red: 0.69, green: 0.82, blue: 0.66, alpha: 1)
        case .city: UIColor(red: 0.79, green: 0.84, blue: 0.97, alpha: 1)
        }
    }
}

enum GarageLighting: String, CaseIterable, Identifiable {
    case automatic, day, night

    var id: Self { self }

    var title: String {
        switch self {
        case .automatic: "自动"
        case .day: "白天"
        case .night: "夜晚"
        }
    }

    func isDay(at date: Date, weather: NinebotWeather?) -> Bool {
        switch self {
        case .day: return true
        case .night: return false
        case .automatic:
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

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var showsAppearance = false
    @State private var showsCabinControls = false
    @State private var cabin = HighlandCabin()
    @AppStorage("NinePlus.garage.stageBackdrop") private var backdrop: GarageBackdrop = .studio
    @AppStorage("NinePlus.garage.lighting") private var lighting: GarageLighting = .automatic
    @AppStorage("NinePlus.garage.paint") private var paintHex = GaragePaint.defaultHex
    @AppStorage("NinePlus.garage.paintFinish") private var finish: GaragePaintFinish = .glossy
    @AppStorage("NinePlus.garage.manual") private var isManual = false
    @AppStorage("NinePlus.garage.weather") private var manualWeather: TeslaWeather = .clear

    private var appearance: GarageAppearance {
        GarageAppearance(backdrop: backdrop, lighting: lighting, paintHex: paintHex,
                         finish: finish, isManual: isManual, manualWeather: manualWeather)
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
    private var accent: Color { isCharging ? Color(red: 0.53, green: 1, blue: 0.78) : .white }

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            let isDay = lighting.isDay(at: timeline.date, weather: liveWeather)
            VStack(spacing: 0) {
                header.padding(.horizontal, 18).padding(.top, 18)
                    .zIndex(1)
                GarageCarStage(appearance: appearance, liveWeather: liveWeather, isDay: isDay,
                               isDriving: isDriving, speed: state.currentSpeedKmh, isCharging: isCharging,
                               entranceID: entranceID, cabin: isDriving ? HighlandCabin() : cabin)
                    .frame(height: chargingPage ? 265 : 298)
                footer.padding(.horizontal, 18).padding(.bottom, 17)
                if !chargingPage && showsCabinControls && !isDriving {
                    cabinControls.padding(.horizontal, 18).padding(.bottom, 16)
                }
            }
            .frame(maxWidth: .infinity)
            .background { GarageStageBackdrop(appearance: appearance, liveWeather: liveWeather, isDay: isDay) }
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
                isManual = selection.isManual
                manualWeather = selection.manualWeather
            }
            .presentationDragIndicator(.hidden)
        }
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
        .foregroundStyle(.white)
    }

    private var reading: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(chargingPage ? (isCharging ? "正在充电" : "当前电量") : "预估续航")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.83))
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
                .foregroundStyle(.white.opacity(0.83))
        }
        .shadow(color: .black.opacity(0.35), radius: 8, y: 2)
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
            } else {
                HStack(spacing: 6) {
                    Label("拖动旋转 · 双指缩放", systemImage: "rotate.3d")
                    Spacer(minLength: 5)
                    Button {
                        showsCabinControls.toggle()
                    } label: {
                        Label("车模控制", systemImage: showsCabinControls ? "chevron.up" : "chevron.down")
                            .labelStyle(.titleAndIcon)
                            .padding(.horizontal, 11)
                            .frame(minHeight: 44)
                            .background(.white.opacity(0.11), in: .capsule)
                    }
                    .buttonStyle(.plain)
                    .disabled(isDriving)
                    .opacity(isDriving ? 0.45 : 1)
                    .accessibilityValue(isDriving ? "行驶中不可用" : showsCabinControls ? "已展开" : "已折叠")
                }
                if weather == .ice {
                    Label("路面结冰风险", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Color(red: 1, green: 0.82, blue: 0.50))
                }
            }
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(.white.opacity(0.88))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var cabinControls: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 134 : 85), spacing: 7)], spacing: 7) {
            ForEach(HighlandPanel.allCases) { panel in
                let opened = cabin.openPanels.contains(panel)
                cabinButton(panel.title, image: panel == .frunk ? "car.front.fill" : panel == .trunk ? "car.rear.fill" : "door.left.hand.open",
                            selected: opened, value: opened ? "已打开" : "已关闭") {
                    if opened { cabin.openPanels.remove(panel) } else { cabin.openPanels.insert(panel) }
                }
            }
            cabinButton("中控屏", image: "display", selected: cabin.screenOn, value: cabin.screenOn ? "已点亮" : "已熄灭") {
                cabin.screenOn.toggle()
            }
        }
    }

    private func cabinButton(_ title: String, image: String, selected: Bool, value: String,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: image)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(selected ? Color(red: 0.64, green: 1, blue: 0.84) : .white)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(.white.opacity(selected ? 0.19 : 0.09), in: .rect(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityValue(value)
        .accessibilityAddTraits(selected ? .isSelected : [])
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
            cabin: cabin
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
        GeometryReader { proxy in
            ZStack {
                Color(white: isDay ? 0.078 : 0.039)
                if let asset = appearance.backdrop.photoAsset {
                    Image(asset)
                        .resizable()
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .clipped()
                        .saturation(isDay ? 0.72 : 0.28)
                        .overlay(.black.opacity(isDay ? 0.31 : 0.62))
                        .mask {
                            LinearGradient(stops: [
                                .init(color: .black, location: 0.18),
                                .init(color: .black.opacity(0.9), location: 0.42),
                                .init(color: .clear, location: 0.76)
                            ], startPoint: .top, endPoint: .bottom)
                        }
                } else {
                    RadialGradient(colors: [Color(white: isDay ? 0.24 : 0.16), .clear],
                                   center: UnitPoint(x: 0.47, y: 0.53), startRadius: 6,
                                   endRadius: proxy.size.width * 0.71)
                }
                LinearGradient(colors: [.black.opacity(0.44), .clear, .black.opacity(0.49)],
                               startPoint: .top, endPoint: .bottom)
                GaragePrecipitation(weather: weather, wind: appearance.isManual ? nil : liveWeather?.windSpeed, foreground: false)
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

private struct GarageAppearanceView: View {
    private enum Panel: String, CaseIterable, Identifiable {
        case scene = "场景", weather = "天气", paint = "车漆"
        var id: Self { self }
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.self) private var environment
    @State private var draft: GarageAppearance
    @State private var panel: Panel = .scene
    let liveWeather: NinebotWeather?
    let onApply: (GarageAppearance) -> Void

    private let swatches = [0xE6E5E2, 0xAEB0B2, 0x282B33, 0x962636, 0x225799, 0x49706A, 0xBC7345]
    private let selectionTint = Color(red: 0.59, green: 0.82, blue: 1)

    init(appearance: GarageAppearance, liveWeather: NinebotWeather?, onApply: @escaping (GarageAppearance) -> Void) {
        _draft = State(initialValue: appearance)
        self.liveWeather = liveWeather
        self.onApply = onApply
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                TimelineView(.everyMinute) { timeline in
                    let isDay = draft.lighting.isDay(at: timeline.date, weather: liveWeather)
                    GarageCarStage(appearance: draft, liveWeather: liveWeather, isDay: isDay)
                        .frame(height: 288)
                        .background { GarageStageBackdrop(appearance: draft, liveWeather: liveWeather, isDay: isDay) }
                        .clipShape(.rect(cornerRadius: 24))
                        .overlay(alignment: .bottomLeading) {
                            Label(draft.backdrop.title, systemImage: "rotate.3d")
                                .font(.caption.weight(.semibold))
                                .padding(12)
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
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .background(Color(white: 0.055).ignoresSafeArea())
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                Button("取消") { dismiss() }
                    .foregroundStyle(.white.opacity(0.72))
                    .frame(minHeight: 44)
                Spacer()
                Text("场景与外观").font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                Button("应用") { onApply(draft); dismiss() }
                    .fontWeight(.semibold)
                    .foregroundStyle(.black)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 44)
                    .background(selectionTint, in: .capsule)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .background(.regularMaterial)
        }
        .environment(\.colorScheme, .dark)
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
                                backdropPreview(backdrop)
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
                            .background(.white.opacity(0.06), in: .rect(cornerRadius: 14))
                            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(selected ? selectionTint : .white.opacity(0.12)) }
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
                            .foregroundStyle(selected ? selectionTint : .white.opacity(0.8))
                            .background(.white.opacity(selected ? 0.10 : 0.055), in: .rect(cornerRadius: 14))
                            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(selected ? selectionTint : .clear) }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            } else {
                Label(liveWeather?.condition.title ?? "暂未获取车辆位置的天气", systemImage: liveWeather?.condition.systemImage ?? "location.slash")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.7))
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
                .background(.white.opacity(0.06), in: .rect(cornerRadius: 13))
            Picker("车漆质感", selection: $draft.finish) {
                ForEach(GaragePaintFinish.allCases) { finish in Text(finish.title).tag(finish) }
            }
            .pickerStyle(.segmented)
        }
    }

    @ViewBuilder private func backdropPreview(_ backdrop: GarageBackdrop) -> some View {
        if let asset = backdrop.photoAsset {
            GeometryReader { proxy in
                Image(asset).resizable().scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipped()
            }
        } else {
            ZStack {
                RadialGradient(colors: [Color(white: 0.26), Color(white: 0.055)], center: .center, startRadius: 2, endRadius: 54)
                Image(systemName: "car.side.fill")
                    .foregroundStyle(.white.opacity(0.85))
            }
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
