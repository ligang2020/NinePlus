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

struct GaragePreferences: DynamicProperty {
    @AppStorage("NinePlus.garage.stageBackdrop") var backdrop: GarageBackdrop = .studio
    @AppStorage("NinePlus.garage.lighting") var lighting: GarageLighting = .automatic
    @AppStorage("NinePlus.garage.paint") var paintHex: Int = GaragePaint.defaultHex
    @AppStorage("NinePlus.garage.manual") var isManual = false
    @AppStorage("NinePlus.garage.weather") var manualWeather: TeslaWeather = .clear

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
    private var preferences = GaragePreferences()

    init(snapshot: NinebotVehicleSnapshot, liveWeather: NinebotWeather?, chargingPage: Bool = false, entranceID: String? = nil) {
        self.snapshot = snapshot
        self.liveWeather = liveWeather
        self.chargingPage = chargingPage
        self.entranceID = entranceID
    }

    private var state: NinebotVehicleState { snapshot.state }
    private var isCharging: Bool { state.isCharging == true }
    private var isDriving: Bool { !isCharging && state.isRiding == true }
    private var weather: TeslaWeather? { preferences.weather(liveWeather) }
    private var range: Double? { state.localEstimatedMileage ?? state.endurance ?? state.aiEstimatedMileage }
    private var accent: Color { isCharging ? Color(red: 0.53, green: 1, blue: 0.78) : .white }

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            let isDay = preferences.lighting.isDay(at: timeline.date, weather: liveWeather)
            VStack(spacing: 0) {
                header.padding(.horizontal, 18).padding(.top, 18)
                    .zIndex(1)
                car(isDay: isDay).frame(height: chargingPage ? 265 : 298)
                footer.padding(.horizontal, 18).padding(.bottom, 17)
            }
            .frame(maxWidth: .infinity)
            .background { backdrop(isDay: isDay) }
        }
        .clipShape(.rect(cornerRadius: 30))
        .overlay {
            RoundedRectangle(cornerRadius: 30)
                .strokeBorder(.white.opacity(0.13), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .sheet(isPresented: $showsAppearance) {
            GarageAppearanceView()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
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
                Text(preferences.isManual ? "手动" : "实时")
            }
            .font(.footnote.weight(.semibold))
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(.ultraThinMaterial, in: .capsule)
            .environment(\.colorScheme, .dark)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("场景与外观")
        .accessibilityValue(preferences.isManual ? "手动天气" : "实时天气")
    }

    private func car(isDay: Bool) -> some View {
        TeslaModel3SceneView(
            isDriving: isDriving,
            speed: isDriving ? state.currentSpeedKmh : nil,
            isCharging: isCharging,
            weather: weather,
            isDay: isDay,
            entranceID: entranceID,
            backdrop: preferences.backdrop,
            paintHex: preferences.paintHex
        )
        .mask {
            // Blend the asphalt into the card above and below the SceneKit viewport.
            LinearGradient(stops: [
                .init(color: .clear, location: 0),
                .init(color: .black, location: 0.12),
                .init(color: .black, location: 0.86),
                .init(color: .clear, location: 1)
            ], startPoint: .top, endPoint: .bottom)
        }
        .overlay {
            GaragePrecipitation(weather: weather, wind: preferences.isManual ? nil : liveWeather?.windSpeed, foreground: true)
                .allowsHitTesting(false)
        }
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
                    Label("拖动查看 3D", systemImage: "rotate.3d")
                    Spacer(minLength: 5)
                    if weather == .ice {
                        Label("路面结冰风险", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(Color(red: 1, green: 0.82, blue: 0.50))
                    }
                }
            }
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(.white.opacity(0.88))
        .frame(maxWidth: .infinity, alignment: .leading)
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

    private func backdrop(isDay: Bool) -> some View {
        GeometryReader { proxy in
            ZStack {
                let stageColor = isDay ? Color(red: 0.16, green: 0.18, blue: 0.20) : Color(white: 0.047)
                stageColor
                if let asset = preferences.backdrop.photoAsset {
                    Image(asset)
                        .resizable()
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .clipped()
                        .saturation(isDay ? 0.52 : 0.24)
                        .overlay(.black.opacity(isDay ? 0.38 : 0.62))
                        .mask {
                            LinearGradient(stops: [
                                .init(color: .black, location: 0),
                                .init(color: .black.opacity(0.72), location: 0.33),
                                .init(color: .clear, location: 0.65)
                            ], startPoint: .top, endPoint: .bottom)
                        }
                }
                LinearGradient(
                    colors: [.black.opacity(0.48), .clear, .black.opacity(0.50)],
                    startPoint: .top, endPoint: .bottom
                )
                GaragePrecipitation(weather: weather, wind: preferences.isManual ? nil : liveWeather?.windSpeed, foreground: false)
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

private struct GarageAppearanceView: View {
    @Environment(\.dismiss) private var dismiss
    private var preferences = GaragePreferences()
    private let swatches = [0xAEB0B2, GaragePaint.defaultHex, 0x171B22, 0x902133, 0x244E87]

    var body: some View {
        NavigationStack {
            Form {
                Section("背景") {
                    ScrollView(.horizontal) {
                        HStack(spacing: 10) {
                            ForEach(GarageBackdrop.allCases) { backdrop in
                                Button { preferences.backdrop = backdrop } label: {
                                    VStack(alignment: .leading, spacing: 5) {
                                        backdropPreview(backdrop)
                                            .frame(width: 78, height: 56)
                                            .clipShape(.rect(cornerRadius: 10))
                                            .overlay {
                                                if backdrop == preferences.backdrop {
                                                    RoundedRectangle(cornerRadius: 10).strokeBorder(Color.accentColor, lineWidth: 2)
                                                }
                                            }
                                        Text(backdrop.title).font(.footnote.weight(.semibold))
                                    }
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(backdrop.title)
                                .accessibilityAddTraits(backdrop == preferences.backdrop ? .isSelected : [])
                            }
                        }
                        .padding(.vertical, 3)
                    }
                    .scrollIndicators(.hidden)
                }
                Section("场景光线") {
                    Picker("场景光线", selection: preferences.$lighting) {
                        ForEach(GarageLighting.allCases) { lighting in
                            Text(lighting.title).tag(lighting)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                Section("车漆") {
                    ColorPicker("自定义颜色", selection: paint, supportsOpacity: false)
                    HStack(spacing: 0) {
                        ForEach(Array(swatches.enumerated()), id: \.offset) { index, hex in
                            Button { preferences.paintHex = hex } label: {
                                Circle()
                                    .fill(Color(uiColor: GaragePaint.color(hex)))
                                    .overlay { Circle().strokeBorder(.primary.opacity(0.22), lineWidth: 1) }
                                    .overlay {
                                        if preferences.paintHex == hex {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundStyle(.white, .black.opacity(0.65))
                                        }
                                    }
                                    .frame(width: 30, height: 30)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(["银色", "白色", "黑色", "红色", "蓝色"][index])
                            .accessibilityAddTraits(preferences.paintHex == hex ? .isSelected : [])
                        }
                    }
                }
                Section("天气") {
                    Picker("天气模式", selection: preferences.$isManual) {
                        Text("实时").tag(false)
                        Text("手动").tag(true)
                    }
                    .pickerStyle(.segmented)
                    if preferences.isManual {
                        Picker("模拟天气", selection: preferences.$manualWeather) {
                            ForEach(TeslaWeather.allCases) { weather in
                                Label(weather.title, systemImage: weather.systemImage).tag(weather)
                            }
                        }
                    }
                }
            }
            .navigationTitle("车辆外观")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
    }

    @ViewBuilder private func backdropPreview(_ backdrop: GarageBackdrop) -> some View {
        if let asset = backdrop.photoAsset {
            Image(asset).resizable().scaledToFill()
        } else {
            ZStack {
                Color(white: 0.10)
                Image(systemName: "car.side.fill")
                    .foregroundStyle(.white.opacity(0.88))
            }
        }
    }

    private var paint: Binding<Color> {
        Binding {
            Color(uiColor: GaragePaint.color(preferences.paintHex))
        } set: { color in
            var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 1
            if UIColor(color).getRed(&red, green: &green, blue: &blue, alpha: &alpha) {
                let bytes = [red, green, blue].map { Int((min(max($0, 0), 1) * 255).rounded()) }
                preferences.paintHex = (bytes[0] << 16) | (bytes[1] << 8) | bytes[2]
            }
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
