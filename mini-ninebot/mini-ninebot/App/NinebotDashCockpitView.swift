import SwiftUI
import UIKit

/// NinePlus-native cockpit inspired by NinebotDash's telemetry-first layouts.
/// Existing cloud telemetry remains the data source; the community project is linked below.
struct NinebotDashCockpitView: View {
    @ObservedObject var model: NinebotViewModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedTheme = 0

    private var accents: [Color] {
        if colorScheme == .dark {
            return [Color(red: 0.30, green: 0.83, blue: 1), Color(red: 1, green: 0.69, blue: 0.25), Color(red: 0.59, green: 0.94, blue: 0.68)]
        }
        return [Color(red: 0.03, green: 0.36, blue: 0.65), Color(red: 0.54, green: 0.30, blue: 0.02), Color(red: 0.07, green: 0.39, blue: 0.25)]
    }
    private var snapshot: NinebotVehicleSnapshot? { model.dashboard.primaryVehicle }
    private var state: NinebotVehicleState? { snapshot?.state }
    private var speed: Double { state?.currentSpeedKmh ?? 0 }
    private var accent: Color { accents[selectedTheme] }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                header
                speedometer
                HStack(spacing: 10) {
                    metric(title: "电池电量", value: state?.batteryText ?? "--%", icon: "battery.75percent")
                    metric(title: "可行驶里程", value: state?.localEstimatedMileageText ?? "-- km", icon: "point.topleft.down.curvedto.point.bottomright.up")
                }
                HStack(spacing: 10) {
                    metric(title: "当前速度", value: state?.currentSpeedText ?? "0 km/h", icon: "speedometer")
                    metric(title: "车辆状态", value: vehicleStatus, icon: statusIcon)
                }
                routeCard
                styleSelector
                attribution
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 30)
        }
        .background(Color.eliteBackground)
        .refreshable { await model.refreshDashboard() }
        .navigationTitle("骑行仪表")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 5) {
                Text(snapshot?.vehicle.name ?? "车辆仪表").font(.system(size: 24, weight: .bold, design: .rounded)).foregroundStyle(Color.elitePrimaryText)
                Text(state == nil ? "等待车辆同步" : "车况数据来自车辆云端").font(.system(size: 12, weight: .medium)).foregroundStyle(Color.eliteSecondaryText)
            }
            Spacer(minLength: 8)
            Button { Task { await model.refreshDashboard() } } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 42, height: 42)
                    .background(accent.opacity(0.11), in: Circle())
            }
            .accessibilityLabel("刷新车况")
        }
        .padding(.top, 6)
    }

    private var speedometer: some View {
        VStack(spacing: 0) {
            GeometryReader { proxy in
                let diameter = max(1, min(proxy.size.width - 28, 272))
                ZStack {
                    Circle()
                        .fill(RadialGradient(colors: [accent.opacity(0.10), .clear], center: .center, startRadius: diameter * 0.24, endRadius: diameter * 0.76))
                        .frame(width: diameter, height: diameter)
                    Circle().stroke(Color.eliteTrack, lineWidth: 16).frame(width: diameter * 0.73, height: diameter * 0.73)
                    Circle()
                        .trim(from: 0, to: min(max(speed / 80, 0), 1) * 0.76)
                        .stroke(AngularGradient(colors: [accent.opacity(0.30), accent, accent], center: .center, startAngle: .degrees(-224), endAngle: .degrees(49)), style: StrokeStyle(lineWidth: 16, lineCap: .round))
                        .frame(width: diameter * 0.73, height: diameter * 0.73)
                        .rotationEffect(.degrees(-47))
                        .shadow(color: accent.opacity(0.38), radius: 13)
                    ForEach(0..<9, id: \.self) { tick in
                        Capsule().fill(Color.elitePrimaryText.opacity(speed >= Double(tick + 1) * 10 ? 0.78 : 0.38))
                            .frame(width: tick % 2 == 0 ? 2 : 1, height: tick % 2 == 0 ? 9 : 5)
                            .offset(y: -diameter * 0.397)
                            .rotationEffect(.degrees(Double(tick) * 30 - 133))
                    }
                    VStack(spacing: 3) {
                        Image(systemName: "bolt.horizontal.circle.fill").font(.system(size: 18, weight: .medium)).foregroundStyle(accent)
                        Text(state?.currentSpeedKmh.map { $0.formatted(.number.precision(.fractionLength(0))) } ?? "—")
                            .font(.system(size: diameter * 0.24, weight: .medium, design: .rounded))
                            .monospacedDigit().contentTransition(.numericText())
                            .foregroundStyle(Color.elitePrimaryText)
                            .minimumScaleFactor(0.65)
                        Text("KM / H").font(.system(size: 10, weight: .bold, design: .rounded)).tracking(2.5).foregroundStyle(Color.eliteSecondaryText)
                    }
                    .offset(y: 5)
                }
                .frame(width: diameter, height: diameter)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(height: 264)
        }
        .frame(maxWidth: .infinity)
        .eliteCard(cornerRadius: 28)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: speed)
    }

    private func metric(title: String, value: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            Image(systemName: icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(accent)
            Text(title).font(.system(size: 11, weight: .medium)).foregroundStyle(Color.eliteSecondaryText)
            Text(value).font(.system(size: 17, weight: .bold, design: .rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(Color.elitePrimaryText)
        }
        .frame(maxWidth: .infinity, minHeight: 94, alignment: .leading)
        .padding(15)
        .eliteCard(cornerRadius: 20)
    }

    private var routeCard: some View {
        HStack(spacing: 13) {
            Image(systemName: "location.north.circle.fill").font(.system(size: 33, weight: .medium)).foregroundStyle(accent)
            VStack(alignment: .leading, spacing: 4) {
                Text(state?.locationDescription ?? "车辆位置").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.elitePrimaryText).lineLimit(1)
                Text(state.map { "最近同步 · \($0.updatedAt.formatted(date: .omitted, time: .shortened))" } ?? "刷新后同步车辆位置")
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(Color.eliteSecondaryText)
            }
            Spacer(minLength: 0)
            Image(systemName: "dot.radiowaves.left.and.right").font(.system(size: 14, weight: .medium)).foregroundStyle(accent.opacity(0.82))
        }
        .padding(16)
        .eliteCard(cornerRadius: 20)
    }

    private var styleSelector: some View {
        HStack(spacing: 9) {
            Text("仪表样式").font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.eliteSecondaryText)
            Spacer(minLength: 0)
            ForEach(accents.indices, id: \.self) { index in
                Button { selectedTheme = index } label: {
                    Circle().fill(accents[index]).frame(width: 19, height: 19)
                        .padding(4)
                        .overlay(Circle().stroke(selectedTheme == index ? accents[index] : .clear, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("切换仪表主题 \(index + 1)")
            }
        }
        .padding(.horizontal, 2)
    }

    private var attribution: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("仪表灵感来自 NinebotDash").font(.system(size: 11, weight: .medium)).foregroundStyle(Color.eliteSecondaryText)
                Text("打开 zyfzsi / NinebotDash 项目").font(.system(size: 10, weight: .regular)).foregroundStyle(Color.eliteSecondaryText)
            }
            Spacer(minLength: 0)
            Button {
                UIApplication.shared.open(URL(string: "https://github.com/zyfzsi/NinebotDash")!)
            } label: {
                Image(systemName: "arrow.up.right").font(.system(size: 12, weight: .bold)).foregroundStyle(accent)
                    .frame(width: 34, height: 34).background(accent.opacity(0.12), in: Circle())
            }
            .accessibilityLabel("在 GitHub 查看 NinebotDash")
        }
        .padding(.horizontal, 3).padding(.top, 2)
    }

    private var vehicleStatus: String {
        guard let state else { return "待连接" }
        if state.isCharging == true { return "充电中" }
        if state.isRiding == true { return "行驶中" }
        return state.primaryStatusText
    }

    private var statusIcon: String {
        state?.isCharging == true ? "bolt.fill" : (state?.isLocked == true ? "lock.fill" : "antenna.radiowaves.left.and.right")
    }
}
