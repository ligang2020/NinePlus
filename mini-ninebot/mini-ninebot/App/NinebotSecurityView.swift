import CoreLocation
import MapKit
import SwiftUI
import UIKit

/// Vehicle location and security status for the Map tab.
struct NinebotSecurityView: View {
    @ObservedObject var model: NinebotViewModel

    private var snapshot: NinebotVehicleSnapshot? {
        model.dashboard.primaryVehicle
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SecurityLocationCard(
                    vehicleName: snapshot?.vehicle.name,
                    address: snapshot.flatMap { model.resolvedAddressText(for: $0) },
                    vehicleCoordinate: snapshot.flatMap { securityCoordinate(for: $0.state) }
                )

                if let snapshot {
                    SecurityStatusCard(snapshot: snapshot) {
                        Task { await model.refreshDashboard() }
                    }
                }

                SecurityGuidanceCard()
            }
            .padding(16)
            .padding(.bottom, 20)
        }
        .background(Color.teslaPageBackground.ignoresSafeArea())
        .refreshable { await model.refreshDashboard() }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if model.isLoading { ProgressView() }
            }
        }
    }
}

private struct SecurityStatusCard: View {
    var snapshot: NinebotVehicleSnapshot
    var onRefresh: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("防盗状态", systemImage: "lock.shield.fill")
                    .font(.headline.weight(.semibold))
                Spacer()
                Text(statusTitle)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(statusColor)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(statusColor.opacity(0.13), in: Capsule())
            }

            HStack(spacing: 10) {
                SecurityMetric(title: "锁车", value: snapshot.state.lockText, systemImage: snapshot.state.isLocked == true ? "lock.fill" : "lock.open.fill", tint: statusColor)
                SecurityMetric(title: "电源", value: snapshot.state.powerText, systemImage: "power", tint: snapshot.state.isPoweredOn == true ? .orange : .secondary)
                SecurityMetric(title: "更新", value: securityTime(snapshot.state.updatedAt), systemImage: "clock.fill", tint: .secondary)
            }

            Button(action: onRefresh) {
                Label("刷新安全状态", systemImage: "arrow.clockwise")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.teslaGreen)
        }
        .padding(16)
        .ninePlusCard(cornerRadius: 24)
    }

    private var statusTitle: String {
        if snapshot.state.isLocked == true { return "已保护" }
        if snapshot.state.isPoweredOn == true { return "请注意" }
        return "状态未知"
    }

    private var statusColor: Color {
        if snapshot.state.isLocked == true { return Color.teslaGreen }
        if snapshot.state.isPoweredOn == true { return .orange }
        return .secondary
    }
}

private struct SecurityMetric: View {
    var title: String
    var value: String
    var systemImage: String
    var tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Image(systemName: systemImage)
                .foregroundStyle(tint)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(11)
        .background(Color.teslaControlBackground, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
    }
}

private struct SecurityLocationCard: View {
    var vehicleName: String?
    var address: String?
    var vehicleCoordinate: CLLocationCoordinate2D?

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var phoneLocation = VehicleMapUserLocationProvider()
    @State private var camera: MapCameraPosition = .automatic
    @State private var isFollowingPhone = false

    private static let defaultSpan = MKCoordinateSpan(latitudeDelta: 0.008, longitudeDelta: 0.008)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("车辆当前位置")
                    .font(.headline.weight(.semibold))
                Text(addressText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Map(position: $camera) {
                if let vehicleCoordinate {
                    Marker(vehicleName ?? "车辆", systemImage: "scooter", coordinate: vehicleCoordinate)
                        .tint(Color.elitePrimary)
                }
                if let coordinate = phoneLocation.coordinate {
                    Annotation("我的位置", coordinate: coordinate) {
                        Circle()
                            .fill(.blue)
                            .padding(3)
                            .background(.white, in: .circle)
                            .padding(5)
                            .background(.blue.opacity(0.23), in: .circle)
                            .frame(width: 27, height: 27)
                            .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
                    }
                    .annotationTitles(.hidden)
                }
            }
            .frame(height: 292)
            .clipShape(.rect(cornerRadius: 18))
            .onChange(of: camera.positionedByUser) { _, movedByUser in
                if movedByUser { isFollowingPhone = false }
            }
            .overlay(alignment: .topTrailing) {
                if let vehicleCoordinate {
                    Button {
                        isFollowingPhone = false
                        moveCamera(to: vehicleCoordinate)
                    } label: {
                        Image(systemName: "scooter")
                            .font(.headline)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .background(.regularMaterial, in: .circle)
                    .padding(10)
                    .accessibilityLabel("回到车辆位置")
                }
            }

            if let vehicleCoordinate {
                HStack(spacing: 8) {
                    SecurityCoordinatePill(title: "车辆纬度", value: securityCoordinateText(vehicleCoordinate.latitude))
                    SecurityCoordinatePill(title: "车辆经度", value: securityCoordinateText(vehicleCoordinate.longitude))
                }
            }

            HStack {
                Label("我的位置", systemImage: "location.circle.fill")
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 8)
                Button(action: toggleFollow) {
                    Label(followButtonTitle, systemImage: isFollowingPhone ? "location.fill" : "location")
                        .font(.subheadline.weight(.semibold))
                        .padding(.vertical, 4)
                }
                .buttonStyle(.bordered)
                .tint(Color.elitePrimaryLight)
                .accessibilityAddTraits(isFollowingPhone ? .isSelected : [])
            }

            if let coordinate = phoneLocation.location?.coordinate {
                HStack(spacing: 8) {
                    SecurityCoordinatePill(title: "手机纬度", value: securityCoordinateText(coordinate.latitude))
                    SecurityCoordinatePill(title: "手机经度", value: securityCoordinateText(coordinate.longitude))
                }
            } else if phoneLocation.authorizationStatus == .denied || phoneLocation.authorizationStatus == .restricted {
                Text("定位权限未开启，请在系统设置中允许 NinePlus 使用位置。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else if isFollowingPhone {
                Text(phoneLocation.isUnavailable ? "暂时无法获取手机位置，正在等待定位信号。" : "正在获取手机 GPS 坐标…")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if let vehicleCoordinate {
                Button {
                    let item = MKMapItem(placemark: MKPlacemark(coordinate: vehicleCoordinate))
                    item.name = vehicleName
                    item.openInMaps()
                } label: {
                    Label("在 Apple 地图中查看车辆", systemImage: "map.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(Color.elitePrimaryLight)
            }
        }
        .padding(16)
        .ninePlusCard(cornerRadius: 24)
        .onAppear {
            if let vehicleCoordinate { camera = .region(region(at: vehicleCoordinate)) }
            updateLocationMonitoring()
        }
        .onDisappear { phoneLocation.stop() }
        .onChange(of: scenePhase) { updateLocationMonitoring() }
        .onChange(of: phoneLocation.locationVersion) {
            if isFollowingPhone, let coordinate = phoneLocation.coordinate {
                moveCamera(to: coordinate)
            }
        }
        .onChange(of: phoneLocation.authorizationStatus) { _, status in
            if status == .denied || status == .restricted { isFollowingPhone = false }
        }
        .onChange(of: vehicleCoordinate?.latitude) { refreshVehicleCamera() }
        .onChange(of: vehicleCoordinate?.longitude) { refreshVehicleCamera() }
    }

    private var addressText: String {
        if vehicleCoordinate == nil { return "暂未收到车辆 GPS 坐标" }
        let value = address?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value.isEmpty ? "已获取车辆 GPS 坐标" : value
    }

    private var followButtonTitle: String {
        switch phoneLocation.authorizationStatus {
        case .denied: "定位设置"
        case .restricted: "定位受限"
        default: isFollowingPhone ? "停止跟随" : "跟随手机"
        }
    }

    private func toggleFollow() {
        if phoneLocation.authorizationStatus == .denied || phoneLocation.authorizationStatus == .restricted {
            if let settings = URL(string: UIApplication.openSettingsURLString) { openURL(settings) }
            return
        }
        isFollowingPhone.toggle()
        guard isFollowingPhone else { return }
        phoneLocation.start()
        if let coordinate = phoneLocation.coordinate { moveCamera(to: coordinate) }
    }

    private func updateLocationMonitoring() {
        if scenePhase == .active { phoneLocation.start(requestPermission: false) }
        else { phoneLocation.stop() }
    }

    private func refreshVehicleCamera() {
        if !isFollowingPhone, !camera.positionedByUser, let vehicleCoordinate {
            moveCamera(to: vehicleCoordinate)
        }
    }

    private func region(at coordinate: CLLocationCoordinate2D) -> MKCoordinateRegion {
        MKCoordinateRegion(center: coordinate, span: Self.defaultSpan)
    }

    private func moveCamera(to coordinate: CLLocationCoordinate2D) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.26)) {
            camera = .region(region(at: coordinate))
        }
    }
}

private struct SecurityCoordinatePill: View {
    var title: String
    var value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.caption.monospacedDigit().weight(.semibold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color.teslaControlBackground, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
    }
}

private struct SecurityGuidanceCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("安全提示", systemImage: "lightbulb.fill")
                .font(.headline.weight(.semibold))
            Text("离开车辆前请确认已熄火并锁车。云端定位可能受网络、卫星信号和车辆休眠策略影响，请以最新更新时间为准。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(Color.orange.opacity(0.09), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

private func securityCoordinate(for state: NinebotVehicleState) -> CLLocationCoordinate2D? {
    guard let latitude = state.latitude, let longitude = state.longitude,
          (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
    return NinebotCoordinateTransform.mapKitCoordinate(latitude: latitude, longitude: longitude)
}

private func securityCoordinateText(_ value: Double) -> String {
    String(format: "%.5f", value)
}

private func securityTime(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.dateFormat = "HH:mm"
    return formatter.string(from: date)
}
