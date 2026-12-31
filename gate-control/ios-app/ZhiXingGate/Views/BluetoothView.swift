import SwiftUI

struct BluetoothView: View {
    @EnvironmentObject var api: APIService
    @StateObject private var ble = BluetoothManager()

    let gates: [Gate]
    var initialGateId: String = ""

    @State private var gateId = ""
    @State private var profileId = BLEProfiles.all[0].id
    @State private var matchCode = ""
    @State private var command = ""
    @State private var commandFormat = "ascii"
    @State private var customService = ""
    @State private var customWrite = ""
    @State private var customNotify = ""
    @State private var sending = false
    @State private var message = ""
    @State private var autoOpen = true
    @State private var autoBusy = false

    private var profile: BLEProfile { BLEProfiles.profile(profileId) }

    var body: some View {
        Form {
            Section("状态") {
                Text(ble.stateText)
                if !ble.lastReply.isEmpty {
                    Text("设备回执：\(ble.lastReply)").font(.footnote)
                }
            }

            Section("门闸与模块") {
                Picker("门闸", selection: $gateId) {
                    ForEach(gates) { Text($0.name).tag($0.id) }
                }
                .onChange(of: gateId) { _ in applyBinding() }

                Picker("蓝牙模块类型", selection: $profileId) {
                    ForEach(BLEProfiles.all) { Text($0.name).tag($0.id) }
                }
                .onChange(of: profileId) { _ in
                    commandFormat = profile.commandFormat
                    if command.isEmpty { command = profile.commandExample }
                    syncProfile()
                }
                Text(profile.pairingNote).font(.footnote).foregroundColor(.secondary)
                Text("服务 \(profile.serviceUUID.isEmpty ? "自定义" : profile.serviceUUID)")
                    .font(.caption).foregroundColor(.secondary)
                Text("写特征 \(profile.writeUUID.isEmpty ? "自定义" : profile.writeUUID)")
                    .font(.caption).foregroundColor(.secondary)

                if profileId == "custom" {
                    TextField("服务 UUID", text: $customService).autocapitalization(.none)
                    TextField("写特征 UUID", text: $customWrite).autocapitalization(.none)
                    TextField("通知特征 UUID（可空）", text: $customNotify).autocapitalization(.none)
                }
            }

            Section("我的匹配码与开门指令") {
                TextField("匹配码（设备端设置的，选填）", text: $matchCode)
                    .autocapitalization(.none)
                Picker("指令格式", selection: $commandFormat) {
                    Text("ASCII 文本").tag("ascii")
                    Text("十六进制").tag("hex")
                }
                .pickerStyle(.segmented)
                TextField(commandFormat == "hex" ? "如 A1 01 01 A3" : "如 OPEN 或 {code}OPEN",
                          text: $command)
                    .autocapitalization(.none)
                Text("指令中写 {code} 会替换为匹配码；不写且填了匹配码时自动拼在指令前。")
                    .font(.footnote).foregroundColor(.secondary)
                Button("保存匹配码与指令") { saveBinding() }
            }

            Section("附近蓝牙设备") {
                Toggle("靠近自动匹配开门", isOn: $autoOpen)
                Text("首次手动连接并保存匹配码后，之后扫描到该门闸设备会自动识别模块协议、自动连接并发送已保存匹配码开门。")
                    .font(.footnote).foregroundColor(.secondary)
                Button(ble.scanning ? "停止扫描" : "扫描附近蓝牙设备") {
                    ble.scanning ? ble.stopScan() : ble.startScan()
                }
                ForEach(ble.devices) { dev in
                    Button {
                        if let guess = BLEProfiles.guess(deviceName: dev.name) {
                            profileId = guess.id
                            commandFormat = guess.commandFormat
                            if command.isEmpty { command = guess.commandExample }
                        }
                        syncProfile()
                        ble.connect(dev)
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(dev.name).foregroundColor(.primary)
                                Text("\(dev.guess.isEmpty ? "未知模块，可选自定义" : "疑似 \(dev.guess)") · 信号 \(dev.rssi) dBm")
                                    .font(.footnote).foregroundColor(.secondary)
                            }
                            Spacer()
                            Text(ble.connectedId == dev.id ? "已连接" : "连接 ›")
                                .foregroundColor(.blue)
                        }
                    }
                }
                if ble.devices.isEmpty {
                    Text("暂无设备。点扫描后靠近门闸，信号最强的通常就是门闸。")
                        .font(.footnote).foregroundColor(.secondary)
                }
                if ble.connectedId != nil {
                    Button("断开连接") { ble.disconnect() }
                }
            }

            Section {
                Button {
                    openByBle()
                } label: {
                    Text(sending ? "发送中…" : "蓝牙开门")
                        .frame(maxWidth: .infinity)
                        .font(.headline)
                }
                .disabled(sending)
                if !message.isEmpty { Text(message).font(.footnote) }
            }
        }
        .navigationTitle("蓝牙开门")
        .onAppear {
            gateId = initialGateId.isEmpty ? (gates.first?.id ?? "") : initialGateId
            applyBinding()
            syncProfile()
            syncFromServer()
        }
        .onChange(of: ble.devices) { _ in tryAutoMatch() }
        .onChange(of: ble.connectedId) { newId in
            if newId != nil && autoBusy {
                Task {
                    try? await Task.sleep(nanoseconds: 600_000_000)
                    openByBle()
                    autoBusy = false
                }
            }
        }
        .onDisappear {
            ble.stopScan()
            ble.disconnect()
        }
    }

    private func syncProfile() {
        ble.setProfile(profile, custom: (customService, customWrite, customNotify))
    }

    // 本地保存（UserDefaults，按门闸）+ 同步后端
    private func localBindings() -> [String: BLEBinding] {
        guard let data = UserDefaults.standard.data(forKey: "bleBindings"),
              let dict = try? JSONDecoder().decode([String: BLEBinding].self, from: data)
        else { return [:] }
        return dict
    }

    private func applyBinding() {
        guard let b = localBindings()[gateId] else { return }
        profileId = b.profileId
        matchCode = b.matchCode
        command = b.command
        commandFormat = b.commandFormat
        customService = b.serviceUUID
        customWrite = b.writeUUID
        customNotify = b.notifyUUID
        syncProfile()
    }

    private func syncFromServer() {
        Task {
            guard let list = try? await api.bleBindings() else { return }
            var local = localBindings()
            for b in list where local[b.gateId] == nil { local[b.gateId] = b }
            if let data = try? JSONEncoder().encode(local) {
                UserDefaults.standard.set(data, forKey: "bleBindings")
            }
            applyBinding()
        }
    }

    private func saveBinding() {
        syncProfile()
        let uuids: (String, String, String) = profileId == "custom"
            ? (customService, customWrite, customNotify)
            : (profile.serviceUUID, profile.writeUUID, profile.notifyUUID)
        let binding = BLEBinding(
            gateId: gateId,
            deviceId: ble.connectedId?.uuidString ?? "",
            deviceName: ble.connectedName,
            profileId: profileId,
            matchCode: matchCode,
            command: command,
            commandFormat: commandFormat,
            serviceUUID: uuids.0, writeUUID: uuids.1, notifyUUID: uuids.2
        )
        var local = localBindings()
        local[gateId] = binding
        if let data = try? JSONEncoder().encode(local) {
            UserDefaults.standard.set(data, forKey: "bleBindings")
        }
        Task { try? await api.saveBLEBinding(binding) }
        message = "已保存到本机并同步"
    }

    /// 自动匹配：扫描到本门闸已保存设备（按名称绑定，iOS 设备标识为系统 UUID）且信号足够强时
    /// 自动套用保存的模块协议与匹配码，连接后自动发送开门指令。
    private func tryAutoMatch() {
        guard autoOpen, !autoBusy, ble.connectedId == nil,
              let b = localBindings()[gateId], !b.command.isEmpty,
              let hit = ble.devices.first(where: { $0.rssi > -75 && $0.name == b.deviceName })
        else { return }
        autoBusy = true
        applyBinding()
        syncProfile()
        message = "已自动匹配门闸设备：\(hit.name)，连接开门中…"
        ble.connect(hit)
    }

    private func openByBle() {
        guard !command.isEmpty else { message = "请填写开门指令（设备手册）"; return }
        guard let frame = BLEFrame.build(command: command, format: commandFormat, matchCode: matchCode) else {
            message = "指令格式不正确（十六进制需偶数位）"
            return
        }
        syncProfile()
        sending = true
        Task {
            var ok = false
            var detail = ""
            do {
                try await ble.sendFrame(frame)
                ok = true
                detail = "蓝牙指令已发送"
                message = "开门指令已发送"
                saveBinding()
            } catch {
                detail = error.localizedDescription
                message = "蓝牙开门失败：\(detail)"
            }
            sending = false
            await api.reportBLEOpen(gateId: gateId, success: ok,
                                    detail: detail, deviceName: ble.connectedName)
        }
    }
}
