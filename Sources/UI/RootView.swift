import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct RootView: View {
    private enum AppTab: String, CaseIterable {
        case vehicle = "车辆"
        case tools = "诊断"
    }

    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("dismissedReleaseUpdate") private var dismissedRelease = ""
    @State private var availableUpdate: ReleaseUpdate?
    @State private var nextUpdateCheck: Date = .distantPast

    private let installedVersion = AppVersion(
        version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
        build: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
    )
    @State private var importingDIS = false
    @State private var importingTFT = false
    @State private var showLog = false
    @State private var showHashes = false
    @State private var showDiff = false
    @State private var selectedTab: AppTab = .vehicle
    @State private var vehiclePowered = false
    @State private var vehicleLocked = true
    @State private var climateOn = false
    @State private var isFindingVehicle = false
    @State private var isCharging = false
    @State private var showVehicleSettings = false

    var body: some View {
        NavigationStack {
            ZStack {
                GradientBackground()
                VStack(spacing: 0) {
                    if selectedTab == .vehicle {
                        vehicleDashboard
                    } else {
                        ScrollViewReader { proxy in
                            ScrollView {
                                VStack(spacing: 16) {
                                    if !model.busy, let update = availableUpdate, update.tagName != dismissedRelease,
                                       let version = AppVersion(tag: update.tagName), let url = update.releaseURL {
                                        updateBanner(update, version: version, url: url)
                                    }
                                    stageBar
                                    heroCard
                                    authCard
                                    firmwareCard
                                    writeCard
                                    if model.profile.hasTFT { tftCard }
                                    lightCard
                                    if model.busy || !model.stage.isEmpty { progressCard }
                                    logCard
                                    aboutCard
                                }
                                .frame(maxWidth: 680)
                                .frame(maxWidth: .infinity)
                                .padding(.horizontal, 16)
                                .padding(.top, 8)
                                .padding(.bottom, 28)
                            }
                            .scrollIndicators(.hidden)
                            .onChange(of: model.authenticated) { ok in
                                guard ok else { return }
                                withAnimation(.easeInOut(duration: 0.35)) {
                                    proxy.scrollTo("write", anchor: .top)
                                }
                            }
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                appTabBar
            }
            .navigationTitle(selectedTab == .vehicle ? "" : "诊断工具")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .alert(item: $model.alert) { state in
                Alert(title: Text(state.title), message: Text(state.message), dismissButton: .default(Text("好")))
            }
        }
        .tint(.nbAccent)
        .preferredColorScheme(model.appearance.colorScheme)
        .sheet(isPresented: $model.showScanSheet) {
            ScanSheet(model: model)
        }
        .sheet(isPresented: $showHashes) {
            FirmwareHashSheet(model: model)
        }
        .sheet(isPresented: $showDiff) {
            FirmwareDiffSheet(model: model)
        }
        .fullScreenCover(isPresented: $model.showDisclaimer) {
            DisclaimerView(
                onAccept: { model.acceptDisclaimer() },
                onCancel: { model.showDisclaimer = false },
                colorScheme: model.appearance.colorScheme
            )
        }
        .alert(item: $model.confirm) { state in
            Alert(
                title: Text(state.title),
                message: Text(state.message),
                primaryButton: state.destructive
                    ? .destructive(Text(state.confirmLabel)) { state.onConfirm() }
                    : .default(Text(state.confirmLabel)) { state.onConfirm() },
                secondaryButton: .cancel(Text("取消"))
            )
        }
        .fileImporter(
            isPresented: $importingDIS,
            allowedContentTypes: [.data],
            allowsMultipleSelection: false
        ) { result in
            handleImport(result, isTFT: false)
        }
        .fileImporter(
            isPresented: $importingTFT,
            allowedContentTypes: [.data],
            allowsMultipleSelection: false
        ) { result in
            handleImport(result, isTFT: true)
        }
        .onAppear { model.verifyProfile() }
        .task(id: scenePhase) {
            guard scenePhase == .active, let installedVersion, Date() >= nextUpdateCheck else { return }
            do {
                let update = try await ReleaseUpdate.check(newerThan: installedVersion)
                try Task.checkCancellation()
                availableUpdate = update
                nextUpdateCheck = Date().addingTimeInterval(60 * 60)
            } catch {
                if !Task.isCancelled {
                    nextUpdateCheck = Date().addingTimeInterval(5 * 60)
                }
            }
        }
    }

    // MARK: - v67 沉浸式车辆首页

    private var vehicleName: String {
        guard model.connected else { return "九号车辆" }
        if !model.deviceTitle.isEmpty, model.deviceTitle != "未连接" { return model.deviceTitle }
        return "九号车辆"
    }

    private var vehicleStatus: String {
        if isCharging { return "正在充电" }
        if isFindingVehicle { return "寻车闪灯中" }
        if vehiclePowered { return "已开机 · 灯光已开启" }
        if model.authenticated { return "已认证 · 可用" }
        if model.connected { return "已连接 · 待认证" }
        return "停车中 · 模拟数据"
    }

    private var vehicleStatusColor: Color {
        if isFindingVehicle { return .nbWarn }
        if isCharging || vehiclePowered || model.authenticated { return .nbAccent }
        return .nbTextDim
    }

    private var vehicleDashboard: some View {
        ScrollView {
            VStack(spacing: 18) {
                vehicleHeader
                vehicleHero
                vehicleQuickActions
                vehicleMetrics
                connectionSummary
            }
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 18)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .sheet(isPresented: $showVehicleSettings) {
            vehicleSettingsSheet
        }
    }

    private var vehicleHeader: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(vehicleName)
                        .font(.system(size: 25, weight: .bold, design: .rounded))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color.nbTextDim)
                }
                Text("MAX G2 · v67 车辆中控")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.nbTextDim)
                HStack(spacing: 7) {
                    Circle().fill(vehicleStatusColor).frame(width: 7, height: 7)
                    Text(vehicleStatus)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(vehicleStatusColor)
                }
            }
            Spacer()
            Button { showVehicleSettings = true } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.nbText)
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(Color.nbCard))
                    .overlay(Circle().stroke(Color.nbStroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("车辆设置")
        }
        .padding(.top, 6)
    }

    private var vehicleHero: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("预计续航")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.nbTextDim)
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(model.connected ? "62" : "--")
                            .font(.system(size: 48, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.nbText)
                        Text("km")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(Color.nbTextDim)
                    }
                }
                Spacer()
                StatusPill(text: model.connected ? "电量 78%" : "等待连接", color: model.connected ? .nbAccent : .nbTextDim)
            }

            GeometryReader { proxy in
                Capsule()
                    .fill(Color.nbCardDeep)
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(LinearGradient(colors: [.nbAccent, .nbAccent.opacity(0.48)], startPoint: .leading, endPoint: .trailing))
                            .frame(width: model.connected ? proxy.size.width * 0.78 : proxy.size.width * 0.38)
                    }
            }
            .frame(height: 5)

            CarHeroGraphic(
                isPoweredOn: vehiclePowered,
                isFinding: isFindingVehicle,
                isCharging: isCharging
            )
            .frame(maxWidth: .infinity)
            .frame(height: 244)
            .padding(.top, 4)

            HStack {
                Label(vehiclePowered ? "前灯已开启" : "前灯关闭", systemImage: vehiclePowered ? "lightbulb.fill" : "lightbulb")
                Spacer()
                Text(isFindingVehicle ? "双闪开启" : "停车中 · 模拟数据")
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(Color.nbTextDim)
        }
        .padding(.top, 2)
    }

    private var vehicleQuickActions: some View {
        HStack(spacing: 8) {
            VehicleActionTile(title: vehicleLocked ? "已锁车" : "已解锁", subtitle: "车锁", icon: vehicleLocked ? "lock.fill" : "lock.open.fill", active: vehicleLocked) {
                withAnimation(.easeInOut(duration: 0.2)) { vehicleLocked.toggle() }
                model.appendLog(vehicleLocked ? "[CONTROL] 车辆已锁定" : "[CONTROL] 车辆已解锁")
            }
            VehicleActionTile(title: "车灯", subtitle: vehiclePowered ? "已开启" : "已关闭", icon: vehiclePowered ? "lightbulb.fill" : "lightbulb", active: vehiclePowered) {
                withAnimation(.easeInOut(duration: 0.2)) { vehiclePowered.toggle() }
                model.appendLog(vehiclePowered ? "[CONTROL] 车灯已开启" : "[CONTROL] 车灯已关闭")
            }
            VehicleActionTile(title: "寻车", subtitle: isFindingVehicle ? "双闪中" : "双闪提醒", icon: "location.viewfinder", active: isFindingVehicle) {
                withAnimation(.easeInOut(duration: 0.2)) { isFindingVehicle.toggle() }
                if isFindingVehicle { vehiclePowered = true }
                model.appendLog(isFindingVehicle ? "[CONTROL] 寻车双闪已开启" : "[CONTROL] 寻车双闪已关闭")
            }
            VehicleActionTile(title: climateOn ? "保暖" : "环境", subtitle: climateOn ? "已开启" : "舒适模式", icon: "fan.fill", active: climateOn) {
                withAnimation(.easeInOut(duration: 0.2)) { climateOn.toggle() }
                model.appendLog(climateOn ? "[CONTROL] 舒适模式已开启" : "[CONTROL] 舒适模式已关闭")
            }
        }
    }

    private var vehicleMetrics: some View {
        HStack(alignment: .top, spacing: 12) {
            MetricCard(title: "电池状态", value: model.connected ? "78%" : "--", detail: isCharging ? "充电中 · 3.2 kW" : "剩余约 62 km", icon: "battery.75.fill", accent: .nbAccent)
            VStack(spacing: 12) {
                MetricCard(title: "累计里程", value: model.connected ? "4,912" : "--", detail: "km · 本次 12.8 km", icon: "road.lanes", accent: .nbText)
                MetricCard(title: "系统状态", value: model.authenticated ? "正常" : "待连接", detail: "BLE · Encryption2", icon: "antenna.radiowaves.left.and.right", accent: model.authenticated ? .nbAccent : .nbTextDim)
            }
        }
    }

    private var connectionSummary: some View {
        Card(padding: 14) {
            HStack(spacing: 12) {
                Image(systemName: model.connected ? "antenna.radiowaves.left.and.right" : "antenna.radiowaves.left.and.right.slash")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(model.connected ? Color.nbAccent : Color.nbTextDim)
                VStack(alignment: .leading, spacing: 3) {
                    Text(model.connected ? "车辆已连接" : "连接你的九号车辆")
                        .font(.system(size: 14, weight: .semibold))
                    Text(model.connected ? model.deviceMeta : "连接后可查看认证状态、灯条和固件能力")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(Color.nbTextDim)
                        .lineLimit(2)
                }
                Spacer()
                Button(model.connected ? "断开" : "连接车辆") {
                    if model.connected { model.disconnect() } else { model.showScanner() }
                }
                .font(.system(size: 12, weight: .semibold))
                .buttonStyle(.bordered)
                .tint(.nbAccent)
            }
        }
    }

    private var appTabBar: some View {
        HStack(spacing: 8) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { selectedTab = tab }
                } label: {
                    Label(tab.rawValue, systemImage: tab == .vehicle ? "scooter" : "wrench.and.screwdriver")
                        .font(.system(size: 13, weight: selectedTab == tab ? .semibold : .medium))
                        .foregroundStyle(selectedTab == tab ? Color.nbOnAccent : Color.nbTextDim)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Capsule().fill(selectedTab == tab ? Color.nbAccent : Color.clear))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.nbStroke, lineWidth: 1))
        .padding(.horizontal, 46)
        .padding(.vertical, 8)
    }

    private var vehicleSettingsSheet: some View {
        NavigationStack {
            List {
                Section("车辆信息") {
                    LabeledContent("名称", value: vehicleName)
                    LabeledContent("版本", value: "v67")
                    LabeledContent("连接", value: model.connected ? "已连接" : "未连接")
                }
                Section("显示与反馈") {
                    Toggle("开机自动显示车灯", isOn: $vehiclePowered)
                    Toggle("充电场景", isOn: $isCharging)
                }
                Section {
                    Button("打开诊断工具") {
                        selectedTab = .tools
                        showVehicleSettings = false
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.nbBackground)
            .navigationTitle("车辆设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("完成") { showVehicleSettings = false } }
            }
        }
        .preferredColorScheme(model.appearance.colorScheme)
    }

    // MARK: - 顶部

    private func updateBanner(_ update: ReleaseUpdate, version: AppVersion, url: URL) -> some View {
        Card(padding: 12) {
            HStack(spacing: 10) {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.title2)
                    .foregroundStyle(Color.nbAccent)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("发现新版本 \(version.label)")
                        .font(.subheadline.weight(.semibold))
                    if let installedVersion {
                        Text("当前 \(installedVersion.label)")
                            .font(.caption)
                            .foregroundStyle(Color.nbTextDim)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Link("更新", destination: url)
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(.borderedProminent)
                    .foregroundStyle(Color.nbOnAccent)
                    .accessibilityHint("打开 GitHub 发布页")
                Button {
                    dismissedRelease = update.tagName
                } label: {
                    Image(systemName: "xmark")
                        .foregroundStyle(Color.nbTextDim)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("关闭此版本的更新提醒")
            }
        }
    }

    private var heroCard: some View {
        Card(padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    StatusPill(text: connectionLabel, color: connectionColor)
                    Spacer()
                    Text("v\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "-") · iOS")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(Color.nbTextDim)
                }

                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color.nbAccent.opacity(0.22), Color.nbAccent.opacity(0.06)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 56, height: 56)
                        Image(systemName: model.connected ? "scooter" : "antenna.radiowaves.left.and.right")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(Color.nbAccent)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(model.deviceTitle)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .lineLimit(1)
                        Text(model.deviceMeta)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(Color.nbTextDim)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 0)
                }

                HStack(alignment: .top, spacing: 7) {
                    Circle()
                        .fill(connectionColor)
                        .frame(width: 6, height: 6)
                        .padding(.top, 5)
                    Text(model.status)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Color.nbText.opacity(0.72))
                        .fixedSize(horizontal: false, vertical: true)
                }

                if !model.connected {
                    HStack(spacing: 10) {
                        Button {
                            model.startScan()
                        } label: {
                            Label(model.scanning ? "扫描中…" : "扫描车辆",
                                  systemImage: "dot.radiowaves.left.and.right")
                                .font(.system(size: 15, weight: .semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.nbAccent)
                        .foregroundStyle(Color.nbOnAccent)
                        .disabled(model.scanning)

                        Button {
                            model.showScanner()
                        } label: {
                            Image(systemName: "list.bullet")
                                .font(.system(size: 15, weight: .semibold))
                                .frame(width: 52, height: 46)
                        }
                        .buttonStyle(.bordered)
                        .tint(.nbStroke)
                        .disabled(model.scanning)
                    }
                } else {
                    HStack(spacing: 10) {
                        Image(systemName: model.authenticated ? "checkmark.seal.fill" : "key.horizontal")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(model.authenticated ? Color.nbAccent : Color.nbWarn)
                        Text(model.authenticated ? "已认证，向下滚动选择固件并写入" : "下一步：完成认证后可写入固件")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Color.nbTextDim)
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.down")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Color.nbTextDim)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 13).fill(Color.nbCardDeep))
                }

                HStack(spacing: 16) {
                    if model.connected {
                        InlineAction(title: "断开连接", icon: "bolt.slash") { model.disconnect() }
                    } else if model.lastDeviceID != nil {
                        InlineAction(title: "直连上次设备", icon: "arrow.triangle.2.circlepath") { model.reconnectLast() }
                    }
                    Spacer()
                    if let identity = model.identity {
                        Text(identity.savedKey ? "车辆已存密钥" : "车辆无密钥")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(Color.nbTextDim)
                    }
                }
                if model.selfTestOK != true {
                    Text("协议自检未通过前，写入按钮不可用（在「关于」里运行）")
                        .font(.system(size: 10))
                        .foregroundStyle(Color.nbWarn)
                }
            }
        }
    }

    private var stageIndex: Int {
        if model.authenticated { return 2 }
        if model.connected { return 1 }
        return 0
    }

    private var stageBar: some View {
        HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { index in
                let title = ["连接", "认证", "写入"][index]
                HStack(spacing: 6) {
                    ZStack {
                        Circle()
                            .fill(index <= stageIndex ? Color.nbAccent : Color.nbCardDeep)
                            .frame(width: 20, height: 20)
                        if index < stageIndex {
                            Image(systemName: "checkmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(Color.nbOnAccent)
                        } else {
                            Text("\(index + 1)")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .foregroundStyle(index == stageIndex ? Color.nbOnAccent : Color.nbTextDim)
                        }
                    }
                    Text(title)
                        .font(.system(size: 11, weight: index == stageIndex ? .semibold : .regular))
                        .foregroundStyle(index == stageIndex ? Color.nbText : Color.nbTextDim)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.nbCard))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.nbStroke, lineWidth: 1))
    }

    private var connectionLabel: String {
        if model.authenticated { return "已认证" }
        if model.connected { return "已连接" }
        return model.bluetoothState == .poweredOn ? "蓝牙就绪" : "未连接"
    }

    private var connectionColor: Color {
        if model.authenticated { return .nbAccent }
        if model.connected { return .nbWarn }
        return .nbTextDim
    }

    // MARK: - 认证

    private var authCard: some View {
        Card {
            if model.authenticated {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(Color.nbAccent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Encryption2 已认证")
                            .font(.system(size: 13, weight: .semibold))
                        Text(model.identity?.maskedSerial ?? "")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(Color.nbTextDim)
                    }
                    Spacer()
                    InlineAction(title: "重新认证", icon: "arrow.clockwise") { model.loginWithSavedKey() }
                }
            } else {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(text: "连接与认证", trailing: model.identity?.maskedSerial)

                VStack(spacing: 12) {
                    StepRow(
                        index: 1,
                        title: "读取车辆身份",
                        detail: model.identity.map { "SN \($0.serial)" } ?? "连接后自动读取（precomm / 0x5B）",
                        state: model.identity == nil ? .current : .done
                    )
                    StepRow(
                        index: 2,
                        title: "Encryption2 认证",
                        detail: model.authenticated
                            ? "已认证，可以执行固件写入"
                            : (model.hasSavedKey ? "本机 Keychain 已保存密钥" : "需要临时配对，按车上按键确认"),
                        state: model.authenticated ? .done : (model.identity == nil ? .idle : .current)
                    )
                }

                Divider().overlay(Color.nbStroke)

                ActionButton(
                    title: model.authenticated ? "已认证" : "临时配对",
                    subtitle: model.identity == nil
                        ? "先连接车辆"
                        : "60 秒内按下车辆按键确认，成功后密钥存 Keychain",
                    icon: "key.horizontal",
                    style: model.authenticated ? .ghost : .secondary,
                    enabled: model.identity != nil && !model.busy && !model.authenticated
                ) { model.pair() }

                ActionButton(
                    title: "使用本机密钥登录",
                    subtitle: model.hasSavedKey ? "发送 0x5D 认证帧" : "本机还没有这台车的密钥",
                    icon: "person.badge.key",
                    enabled: model.hasSavedKey && !model.busy
                ) { model.loginWithSavedKey() }

                HStack(spacing: 14) {
                    InlineAction(title: "重新读取身份", icon: "arrow.clockwise") {
                        Task {
                            do { _ = try await model.client.readIdentity() }
                            catch { model.alert = AlertState(title: "读取失败", message: error.localizedDescription) }
                        }
                    }
                    if model.hasSavedKey {
                        InlineAction(title: "删除本机密钥", icon: "trash", destructive: true) { model.forgetKey() }
                    }
                    Spacer()
                    if model.lastDeviceID != nil {
                        InlineAction(title: "直连上次设备", icon: "link") { model.reconnectLast() }
                    }
                }
            }
            }
        }
    }

    // MARK: - 固件方案

    private var firmwareCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: "固件方案", trailing: model.profile.hasTFT ? "DIS + TFT" : "仅 DIS")

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(FirmwareProfile.allCases) { profile in
                            Chip(
                                title: profile.rawValue,
                                subtitle: profile.subtitle,
                                selected: model.profile == profile
                            ) {
                                model.profile = profile
                                model.persistProfile()
                                model.verifyProfile()
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }

                VStack(spacing: 7) {
                    ForEach(firmwareRows, id: \.fileName) { asset in
                        HStack(spacing: 8) {
                            Circle()
                                .fill(checkColor(asset).opacity(0.9))
                                .frame(width: 5, height: 5)
                            Text(asset.label)
                                .font(.system(size: 11))
                                .foregroundStyle(Color.nbText.opacity(0.82))
                            Spacer(minLength: 6)
                            Text(checkText(asset))
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundStyle(checkColor(asset))
                                .lineLimit(1)
                        }
                    }
                }

                HStack(spacing: 14) {
                    InlineAction(title: "查看固件哈希", icon: "number") { showHashes = true }
                    InlineAction(title: "固件对比", icon: "arrow.left.arrow.right") { showDiff = true }
                    InlineAction(title: "重新校验", icon: "checkmark.shield") { model.verifyProfile() }
                    Spacer()
                }
            }
        }
    }

    private var firmwareRows: [FirmwareAsset] {
        [
            FirmwareCatalog.stock(for: model.profile),
            FirmwareCatalog.speed(for: model.profile),
            FirmwareCatalog.voltage(for: model.profile, stock: true),
            FirmwareCatalog.voltage(for: model.profile, stock: false),
            FirmwareCatalog.rescue(for: model.profile),
            FirmwareCatalog.tft(for: model.profile),
        ].compactMap { $0 }
    }

    private func checkText(_ asset: FirmwareAsset) -> String {
        guard let value = model.checks[asset.fileName] else { return "待校验" }
        return value == "OK" ? "SHA OK" : "校验失败"
    }

    private func checkColor(_ asset: FirmwareAsset) -> Color {
        guard let value = model.checks[asset.fileName] else { return .nbTextDim }
        return value == "OK" ? .nbAccent : .nbDanger
    }

    // MARK: - 写入

    private var writeCard: some View {
        Card {
            if !model.authenticated {
                HStack(spacing: 12) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(Color.nbTextDim)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("写入操作已锁定")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color.nbTextDim)
                        Text("完成上一步的 Encryption2 认证后解锁")
                            .font(.system(size: 10))
                            .foregroundStyle(Color.nbTextDim)
                    }
                    Spacer()
                }
            } else {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: "写入操作", trailing: "DIS 板 0x01")

                ActionButton(
                    title: "恢复原厂固件",
                    subtitle: FirmwareCatalog.stock(for: model.profile).fileName,
                    icon: "arrow.down.doc",
                    enabled: canWrite && model.profile != .f2z110max2401
                ) { model.requestWrite(.disStock) }

                ActionButton(
                    title: "写入显示解锁",
                    subtitle: model.profile.isThirdPartySpeed
                        ? "第三方用户上传固件 · 仅改显示限速"
                        : "只解除速度显示上限，不含时间电压/灯条修改",
                    icon: "speedometer",
                    style: .danger,
                    enabled: canWrite && model.profile != .f2z110max2401
                ) { model.requestWrite(.disSpeed) }

                if model.profile == .f2z110max2401 {
                    Text("DIS 2401 目前仅供校验和比较。上游尚未提供独立的车型序列号前缀。")
                        .font(.footnote)
                        .foregroundStyle(Color.nbTextDim)
                }

                if model.profile == .f2z110 {
                    ActionButton(
                        title: "写入 F2Z 救砖固件",
                        subtitle: "MZ2024 兼容层 · 仅用于被引导层拒绝 raw F2ZVCU 时",
                        icon: "bandage",
                        style: .danger,
                        enabled: canWrite
                    ) { model.requestWrite(.disRescue) }
                }

                if model.profile.hasVoltageOptions {
                    Divider().overlay(Color.nbStroke)
                    Text("时间电压变体")
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(1)
                        .foregroundStyle(Color.nbTextDim)
                    ActionButton(
                        title: "原厂 + 时间电压",
                        subtitle: FirmwareCatalog.voltage(for: model.profile, stock: true)?.fileName,
                        icon: "clock", enabled: canWrite
                    ) { model.requestWrite(.disVoltageStock) }
                    ActionButton(
                        title: "显示解锁 + 时间电压",
                        subtitle: FirmwareCatalog.voltage(for: model.profile, stock: false)?.fileName,
                        icon: "clock.badge.checkmark", style: .danger, enabled: canWrite
                    ) { model.requestWrite(.disVoltageUnlock) }
                }

                Divider().overlay(Color.nbStroke)

                HStack(spacing: 10) {
                    Button {
                        importingDIS = true
                    } label: {
                        Label(model.customDIS.map { "\($0.name) · \($0.size) B" } ?? "选择自定义 DIS 文件…",
                              systemImage: "folder")
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 9)
                    }
                    .buttonStyle(.bordered)
                    .tint(.nbStroke)

                    Button("写入") { model.requestWrite(.customDIS) }
                        .font(.system(size: 12, weight: .semibold))
                        .buttonStyle(.bordered)
                        .tint(.nbDanger)
                        .disabled(!canWrite || model.customDIS == nil)
                }
                Text("自定义文件不经哈希白名单，只校验 8 字节对齐。")
                    .font(.system(size: 9))
                    .foregroundStyle(Color.nbTextDim)
            }
            }
        }
        .id("write")
    }

    private var tftCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: "TFT 彩屏", trailing: "板 0x23")

                ActionButton(
                    title: "恢复 TFT 原厂",
                    subtitle: FirmwareCatalog.tft(for: model.profile)?.fileName ?? "当前型号无内置 TFT 固件",
                    icon: "rectangle.on.rectangle",
                    enabled: canWrite && FirmwareCatalog.tft(for: model.profile) != nil
                ) { model.requestWrite(.tftStock) }

                HStack(spacing: 10) {
                    Button {
                        importingTFT = true
                    } label: {
                        Label(model.customTFT.map { "\($0.name) · \($0.size) B" } ?? "选择自定义 TFT 文件…",
                              systemImage: "folder")
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 9)
                    }
                    .buttonStyle(.bordered)
                    .tint(.nbStroke)

                    Button("写入") { model.requestWrite(.customTFT) }
                        .font(.system(size: 12, weight: .semibold))
                        .buttonStyle(.bordered)
                        .tint(.nbDanger)
                        .disabled(!canWrite || model.customTFT == nil)
                }
                Text("TFT 写错可能导致仪表无法启动。")
                    .font(.system(size: 9))
                    .foregroundStyle(Color.nbDanger.opacity(0.8))
            }
        }
    }


    // MARK: - 灯条

    private var lightCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: "灯条颜色", trailing: "handle 142 / 157")
                HStack(spacing: 12) {
                    ColorPicker("颜色", selection: $model.lastRGB, supportsOpacity: false)
                        .labelsHidden()
                    Text("两侧 RGB 灯条")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.nbTextDim)
                    Spacer()
                    Button("发送") { model.setHandleLight(model.lastRGB) }
                        .font(.system(size: 12, weight: .semibold))
                        .buttonStyle(.borderedProminent)
                        .tint(.nbAccent)
                        .foregroundStyle(Color.nbOnAccent)
                        .disabled(!model.authenticated)
                }

                HStack(spacing: 16) {
                    Text("测试色")
                        .font(.system(size: 10))
                        .foregroundStyle(Color.nbTextDim)
                    presetDot("白", .white)
                    presetDot("红", .red)
                    presetDot("绿", .green)
                    presetDot("蓝", .blue)
                    presetDot("关", .black)
                    Spacer()
                }

                DisclosureGroup("高级") {
                    VStack(spacing: 6) {
                        Toggle("第 4 字节固定 255（可能是开关位而非白通道）", isOn: $model.rgbForceWhiteChannel)
                            .font(.system(size: 11))
                            .tint(.nbAccent)
                        Toggle("使用无应答写（和安卓一致）", isOn: Binding(
                            get: { !model.rgbUseResponseWrite },
                            set: { model.rgbUseResponseWrite = !$0 }
                        ))
                        .font(.system(size: 11))
                        .tint(.nbAccent)
                    }
                    .padding(.top, 6)
                }
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color.nbTextDim)
                Text("彩色不亮、白色能亮：把「第 4 字节固定 255」关掉再试。两种都不亮：先在仪表菜单里把灯效切到自定义/蓝牙模式。")
                    .font(.system(size: 9))
                    .foregroundStyle(Color.nbTextDim)
            }
        }
    }

    private func presetDot(_ name: String, _ color: Color) -> some View {
        Button {
            model.lastRGB = color
            model.setHandleLight(color)
        } label: {
            VStack(spacing: 4) {
                Circle()
                    .fill(color)
                    .frame(width: 22, height: 22)
                    .overlay(Circle().stroke(Color.nbStroke, lineWidth: 1))
                Text(name)
                    .font(.system(size: 9))
                    .foregroundStyle(Color.nbTextDim)
            }
        }
        .buttonStyle(.plain)
        .disabled(!model.authenticated)
    }

    // MARK: - 进度 / 日志

    private var progressCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(Int(model.progress * 100))%")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.nbAccent)
                    Spacer()
                    Text(model.progressDetail)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(Color.nbTextDim)
                }
                ProgressView(value: model.progress)
                    .tint(.nbAccent)
                Text(model.stage)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Color.nbText.opacity(0.7))
            }
        }
    }

    private var logCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SectionTitle(text: "运行日志", trailing: "\(model.logLines.count) 行")
                    Button(showLog ? "收起" : "展开") {
                        withAnimation(.easeInOut(duration: 0.2)) { showLog.toggle() }
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .buttonStyle(.plain)
                    .foregroundStyle(Color.nbAccent)
                }
                if showLog {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 4) {
                                ForEach(model.logLines.indices, id: \.self) { index in
                                    Text(model.logLines[index])
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(Color.nbText.opacity(0.7))
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .id(index)
                                }
                            }
                        }
                        .frame(height: 190)
                        .onChange(of: model.logLines.count) { count in
                            withAnimation(.linear(duration: 0.15)) {
                                proxy.scrollTo(max(0, count - 1), anchor: .bottom)
                            }
                        }
                    }
                    HStack(spacing: 16) {
                        InlineAction(title: "复制日志", icon: "doc.on.doc") {
                            UIPasteboard.general.string = model.logLines.joined(separator: "\n")
                        }
                        InlineAction(title: "清空日志", icon: "trash") { model.clearLog() }
                        Spacer()
                    }
                } else {
                    Text(model.logLines.last ?? "还没有日志")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(Color.nbTextDim)
                        .lineLimit(1)
                }
            }
        }
    }

    // MARK: - 关于

    private var aboutCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(text: "关于", trailing: "v67")

                HStack(spacing: 10) {
                    Text("外观")
                        .font(.system(size: 11))
                        .foregroundStyle(Color.nbTextDim)
                    Picker("外观", selection: Binding(
                        get: { model.appearance },
                        set: { model.appearance = $0; model.persistAppearance() }
                    )) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 170)
                    Spacer()
                }

                HStack(spacing: 10) {
                    InlineAction(title: "协议自检", icon: "checkmark.seal") { model.runSelfTest() }
                    InlineAction(title: "免责声明", icon: "exclamationmark.shield") { model.showDisclaimer = true }
                    Spacer()
                }

                if !model.selfTestLines.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(model.selfTestLines.indices, id: \.self) { index in
                            Text(model.selfTestLines[index])
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundStyle(Color.nbTextDim)
                        }
                        if let ok = model.selfTestOK {
                            Text(ok ? "自检通过 · 可以继续" : "自检失败 · 禁止写入")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(ok ? Color.nbAccent : Color.nbDanger)
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.nbCardDeep))
                }

                Text("v67 · SwiftUI + CoreBluetooth。车辆中控、车辆展示和状态动画为独立 UI 层；固件写入仍沿用原有认证与二次确认流程。")
                    .font(.system(size: 9))
                    .foregroundStyle(Color.nbTextDim)
            }
        }
    }

    private var canWrite: Bool {
        model.authenticated && !model.busy && model.selfTestOK == true
    }

    // MARK: - 文件导入

    private func handleImport(_ result: Result<[URL], Error>, isTFT: Bool) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            do {
                let data = try FirmwareCatalog.loadExternal(url: url)
                if isTFT {
                    model.customTFT = CustomFirmware(name: url.lastPathComponent, data: data)
                } else {
                    model.customDIS = CustomFirmware(name: url.lastPathComponent, data: data)
                }
                model.appendLog("[FW] 加载\(isTFT ? "TFT" : "DIS") \(url.lastPathComponent) (\(data.count) 字节)")
            } catch {
                model.alert = AlertState(title: "无法读取文件", message: error.localizedDescription)
            }
        case .failure(let error):
            model.alert = AlertState(title: "选择文件失败", message: error.localizedDescription)
        }
    }
}

struct CarHeroGraphic: View {
    let isPoweredOn: Bool
    let isFinding: Bool
    let isCharging: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0)) { context in
            let pulse = isFinding && sin(context.date.timeIntervalSinceReferenceDate * 5) > 0
            ZStack(alignment: .bottom) {
                Ellipse()
                    .fill(Color.black.opacity(0.52))
                    .frame(width: 300, height: 30)
                    .blur(radius: 12)
                    .offset(y: -12)

                Image("CarHero")
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 365)
                    .shadow(color: Color.red.opacity(isPoweredOn ? 0.20 : 0.12), radius: 18, y: 8)

                if isPoweredOn {
                    // A low, soft beam follows the car's left-facing headlights without a stage-light flare.
                    Ellipse()
                        .fill(RadialGradient(
                            colors: [Color(red: 1.0, green: 0.88, blue: 0.58).opacity(0.28), .clear],
                            center: .trailing,
                            startRadius: 2,
                            endRadius: 90
                        ))
                        .frame(width: 142, height: 38)
                        .rotationEffect(.degrees(-7))
                        .offset(x: -145, y: 8)
                        .blendMode(.screen)

                    Capsule()
                        .fill(Color(red: 1.0, green: 0.94, blue: 0.72).opacity(0.85))
                        .frame(width: 16, height: 3)
                        .blur(radius: 1.5)
                        .shadow(color: Color(red: 1.0, green: 0.86, blue: 0.52).opacity(0.5), radius: 5)
                        .offset(x: -166, y: -7)
                }

                if isCharging {
                    ChargerStation(isActive: true)
                        .scaleEffect(0.76)
                        .offset(x: 148, y: 17)
                        .transition(.opacity.combined(with: .move(edge: .trailing)))
                }

                if isFinding {
                    HStack(spacing: 8) {
                        Circle().fill(pulse ? Color.orange : Color.orange.opacity(0.16)).frame(width: 8, height: 8)
                        Circle().fill(pulse ? Color.orange : Color.orange.opacity(0.16)).frame(width: 8, height: 8)
                    }
                    .shadow(color: .orange.opacity(pulse ? 0.9 : 0), radius: 8)
                    .offset(y: -33)
                }

                if isCharging {
                    Label("充电中", systemImage: "bolt.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.nbOnAccent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(Color.nbAccent))
                        .offset(x: 112, y: -22)
                }
            }
        }
        .accessibilityLabel("红色 3D 车辆展示")
    }
}


private struct ChargerStation: View {
    let isActive: Bool

    var body: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 3)
                .fill(Color.black.opacity(0.3))
                .frame(width: 31, height: 7)
                .offset(y: 81)
                .blur(radius: 3)

            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(LinearGradient(
                    colors: [Color(red: 0.22, green: 0.27, blue: 0.30), Color(red: 0.08, green: 0.11, blue: 0.13)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
                .frame(width: 27, height: 70)
                .overlay(alignment: .top) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.nbCardDeep)
                        .frame(width: 18, height: 21)
                        .overlay {
                            Image(systemName: "bolt.fill")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(isActive ? Color.nbAccent : Color.nbTextDim)
                                .shadow(color: isActive ? Color.nbAccent.opacity(0.32) : .clear, radius: 4)
                        }
                        .padding(.top, 7)
                }
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.white.opacity(0.12), lineWidth: 1))

            Path { path in
                path.move(to: CGPoint(x: 13, y: 51))
                path.addCurve(to: CGPoint(x: -23, y: 35), control1: CGPoint(x: 18, y: 76), control2: CGPoint(x: -20, y: 72))
                path.addCurve(to: CGPoint(x: -41, y: 43), control1: CGPoint(x: -29, y: 28), control2: CGPoint(x: -42, y: 31))
            }
            .stroke(Color(red: 0.31, green: 0.37, blue: 0.40), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            .overlay {
                Path { path in
                    path.move(to: CGPoint(x: 13, y: 51))
                    path.addCurve(to: CGPoint(x: -23, y: 35), control1: CGPoint(x: 18, y: 76), control2: CGPoint(x: -20, y: 72))
                    path.addCurve(to: CGPoint(x: -41, y: 43), control1: CGPoint(x: -29, y: 28), control2: CGPoint(x: -42, y: 31))
                }
                .stroke(Color.white.opacity(0.08), style: StrokeStyle(lineWidth: 1, lineCap: .round))
            }

            Capsule()
                .fill(Color(red: 0.30, green: 0.36, blue: 0.38))
                .frame(width: 7, height: 12)
                .rotationEffect(.degrees(-23))
                .offset(x: -40, y: 43)
        }
        .frame(width: 60, height: 90)
        .accessibilityLabel("充电桩")
    }
}

struct MetricCard: View {
    let title: String
    let value: String
    let detail: String
    let icon: String
    let accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.nbTextDim)
                Spacer()
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(accent)
            }
            Text(value)
                .font(.system(size: 25, weight: .bold, design: .rounded))
                .foregroundStyle(Color.nbText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(detail)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(Color.nbTextDim)
                .lineLimit(1)
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 19, style: .continuous).fill(Color.nbCard))
        .overlay(RoundedRectangle(cornerRadius: 19, style: .continuous).stroke(Color.nbStroke, lineWidth: 1))
    }
}

struct VehicleActionTile: View {
    let title: String
    let subtitle: String
    let icon: String
    let active: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 42, height: 42)
                    .foregroundStyle(active ? Color.nbOnAccent : Color.nbText)
                    .background(Circle().fill(active ? Color.nbAccent : Color.nbCardDeep))
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.nbText)
                Text(subtitle)
                    .font(.system(size: 9))
                    .foregroundStyle(active ? Color.nbAccent : Color.nbTextDim)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.nbCard))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(active ? Color.nbAccent.opacity(0.45) : Color.nbStroke, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

struct ChargeRing: View {
    let isCharging: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
            let pulse = isCharging ? 0.74 + sin(context.date.timeIntervalSinceReferenceDate * 2.2) * 0.018 : 0
            ZStack {
                Circle()
                    .stroke(Color.nbCardDeep, lineWidth: 7)
                Circle()
                    .trim(from: 0, to: pulse)
                    .stroke(
                        AngularGradient(colors: [.nbAccent, .nbAccent.opacity(0.35), .nbAccent], center: .center),
                        style: StrokeStyle(lineWidth: 7, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.25), value: pulse)
                Image(systemName: isCharging ? "bolt.fill" : "bolt")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(isCharging ? Color.nbAccent : Color.nbTextDim)
            }
        }
        .accessibilityLabel(isCharging ? "充电百分之七十四" : "未在充电")
    }
}

struct NinebotVehicleGraphic: View {
    let isPoweredOn: Bool
    let isFinding: Bool
    let isCharging: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
            let seconds = context.date.timeIntervalSinceReferenceDate
            let wheelAngle = (isPoweredOn || isCharging) ? seconds * 145 : 0
            let blinkOn = isFinding && sin(seconds * 5.0) > 0

            ZStack {
                Ellipse()
                    .fill(Color.black.opacity(0.22))
                    .frame(width: 224, height: 26)
                    .blur(radius: 6)
                    .offset(y: 55)

                WheelGraphic(rotation: wheelAngle)
                    .offset(x: -78, y: 35)
                WheelGraphic(rotation: wheelAngle)
                    .offset(x: 74, y: 35)

                // Scooter deck and rear body, kept deliberately simple so the vehicle is readable at every size.
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(LinearGradient(colors: [Color.white, Color(red: 0.76, green: 0.82, blue: 0.85)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 176, height: 50)
                    .rotationEffect(.degrees(-5))
                    .offset(x: -4, y: 13)
                    .shadow(color: .black.opacity(0.25), radius: 4, y: 5)

                Capsule()
                    .fill(Color(red: 0.14, green: 0.19, blue: 0.22))
                    .frame(width: 132, height: 15)
                    .rotationEffect(.degrees(-5))
                    .offset(x: -14, y: 31)

                Capsule()
                    .fill(Color(red: 0.10, green: 0.14, blue: 0.16))
                    .frame(width: 10, height: 91)
                    .rotationEffect(.degrees(-13))
                    .offset(x: 80, y: -14)

                Capsule()
                    .fill(Color(red: 0.10, green: 0.14, blue: 0.16))
                    .frame(width: 54, height: 8)
                    .offset(x: 88, y: -57)

                Capsule()
                    .fill(Color(red: 0.20, green: 0.25, blue: 0.28))
                    .frame(width: 40, height: 12)
                    .rotationEffect(.degrees(-8))
                    .offset(x: 71, y: -37)

                Capsule()
                    .fill(isPoweredOn ? Color.white : Color.white.opacity(0.24))
                    .frame(width: 38, height: 7)
                    .rotationEffect(.degrees(-7))
                    .offset(x: 88, y: 13)
                    .shadow(color: isPoweredOn ? Color.white.opacity(0.95) : .clear, radius: 10)

                HStack(spacing: 54) {
                    Circle().fill(blinkOn ? Color.orange : Color.orange.opacity(0.18)).frame(width: 9, height: 9)
                    Circle().fill(blinkOn ? Color.orange : Color.orange.opacity(0.18)).frame(width: 9, height: 9)
                }
                .offset(y: 36)
                .shadow(color: blinkOn ? Color.orange.opacity(0.9) : .clear, radius: 8)

                if isCharging {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Color.nbAccent)
                        .padding(9)
                        .background(Circle().fill(Color.nbCard))
                        .overlay(Circle().stroke(Color.nbAccent.opacity(0.45), lineWidth: 1))
                        .offset(x: -10, y: -2)
                }
            }
            .frame(width: 280, height: 170)
        }
        .accessibilityLabel("九号电动车")
    }
}

struct WheelGraphic: View {
    let rotation: Double

    var body: some View {
        ZStack {
            Circle().fill(Color(red: 0.06, green: 0.08, blue: 0.09)).frame(width: 43, height: 43)
            Circle().stroke(Color.white.opacity(0.22), lineWidth: 2).frame(width: 30, height: 30)
            Circle().fill(Color(red: 0.40, green: 0.46, blue: 0.49)).frame(width: 8, height: 8)
            ForEach(0..<5, id: \.self) { index in
                Capsule()
                    .fill(Color.white.opacity(0.55))
                    .frame(width: 2, height: 12)
                    .offset(y: -8)
                    .rotationEffect(.degrees(Double(index) * 72 + rotation))
            }
        }
    }
}

// MARK: - 固件哈希

struct FirmwareHashSheet: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    private var assets: [FirmwareAsset] {
        [
            FirmwareCatalog.stock(for: model.profile),
            FirmwareCatalog.speed(for: model.profile),
            FirmwareCatalog.voltage(for: model.profile, stock: true),
            FirmwareCatalog.voltage(for: model.profile, stock: false),
            FirmwareCatalog.rescue(for: model.profile),
            FirmwareCatalog.tft(for: model.profile),
        ].compactMap { $0 }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.nbBackground.ignoresSafeArea()
                List {
                    ForEach(assets, id: \.fileName) { asset in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(asset.label)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Color.nbText)
                            Text(asset.fileName)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(Color.nbTextDim)
                            Text("\(asset.size) B · \(asset.sha256)")
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundStyle(Color.nbTextDim)
                                .lineLimit(3)
                            Text(model.checks[asset.fileName] ?? "待校验")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(model.checks[asset.fileName] == "OK" ? Color.nbAccent : Color.nbWarn)
                        }
                        .listRowBackground(Color.nbCard)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("固件哈希")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .preferredColorScheme(model.appearance.colorScheme)
    }
}


// MARK: - 固件对比

struct FirmwareDiffSheet: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var comparisons: [FirmwareDiff.Comparison] = []
    @State private var loading = true

    var body: some View {
        NavigationStack {
            ZStack {
                Color.nbBackground.ignoresSafeArea()
                if loading {
                    VStack(spacing: 10) {
                        ProgressView().tint(.nbAccent)
                        Text("正在解密并逐字节对比…")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(Color.nbTextDim)
                    }
                } else {
                    List {
                        Section {
                            Text("基线：\(FirmwareCatalog.stock(for: model.profile).fileName)")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(Color.nbTextDim)
                            Text("对比在手机本地完成：先用 TEA 解密，再逐字节比较，不上传任何数据。")
                                .font(.system(size: 10))
                                .foregroundStyle(Color.nbTextDim)
                        }
                        .listRowBackground(Color.nbCard)

                        ForEach(comparisons) { item in
                            DisclosureGroup {
                                if item.samples.isEmpty {
                                    Text(item.failed ? "无法对比" : "无差异样本")
                                        .font(.system(size: 10))
                                        .foregroundStyle(Color.nbTextDim)
                                } else {
                                    ForEach(item.samples) { sample in
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(String(format: "偏移 0x%05X", sample.offset))
                                                .font(.system(size: 9, design: .monospaced))
                                                .foregroundStyle(Color.nbWarn)
                                            Text("基线  \(sample.baseHex)")
                                                .font(.system(size: 9, design: .monospaced))
                                                .foregroundStyle(Color.nbTextDim)
                                            Text("变体  \(sample.variantHex)")
                                                .font(.system(size: 9, design: .monospaced))
                                                .foregroundStyle(Color.nbAccent)
                                        }
                                        .padding(.vertical, 2)
                                    }
                                }
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.title)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(Color.nbText)
                                    Text(item.variantName)
                                        .font(.system(size: 9, design: .monospaced))
                                        .foregroundStyle(Color.nbTextDim)
                                    Text(item.summary)
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(item.failed ? Color.nbDanger : Color.nbAccent.opacity(0.9))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .padding(.vertical, 3)
                            }
                            .listRowBackground(Color.nbCard)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("固件对比")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            .task {
                let profile = model.profile
                let result = await Task.detached(priority: .userInitiated) {
                    FirmwareDiff.compareAll(profile: profile)
                }.value
                comparisons = result
                loading = false
            }
        }
        .preferredColorScheme(model.appearance.colorScheme)
    }
}
