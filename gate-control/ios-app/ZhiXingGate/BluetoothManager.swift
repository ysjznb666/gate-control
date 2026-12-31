import Foundation
import CoreBluetooth

struct DiscoveredDevice: Identifiable, Hashable {
    let id: UUID
    var name: String
    var rssi: Int
    var guess: String
}

/// CoreBluetooth 蓝牙开门管理器：扫描 → 连接 → 按预置模块参数找服务/特征 → 写开门帧 → 接收通知回执
@MainActor
final class BluetoothManager: NSObject, ObservableObject {
    @Published var stateText = "未连接"
    @Published var scanning = false
    @Published var devices: [DiscoveredDevice] = []
    @Published var connectedId: UUID?
    @Published var connectedName = ""
    @Published var lastReply = ""
    @Published var bluetoothOn = false

    private var central: CBCentralManager!
    private var peripherals: [UUID: CBPeripheral] = [:]
    private var connected: CBPeripheral?
    private var writeChar: CBCharacteristic?
    private var profile: BLEProfile = BLEProfiles.all[0]
    private var customUUIDs: (service: String, write: String, notify: String) = ("", "", "")
    private var pendingFrame: Data?
    private var writeCompletion: ((Result<Void, Error>) -> Void)?

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    func setProfile(_ p: BLEProfile, custom: (service: String, write: String, notify: String)) {
        profile = p
        customUUIDs = custom
    }

    private var serviceUUID: String { profile.id == "custom" ? customUUIDs.service : profile.serviceUUID }
    private var writeUUID: String { profile.id == "custom" ? customUUIDs.write : profile.writeUUID }
    private var notifyUUID: String { profile.id == "custom" ? customUUIDs.notify : profile.notifyUUID }

    func startScan() {
        guard central.state == .poweredOn else {
            stateText = "蓝牙未开启，请在系统设置中打开蓝牙并允许本 App 使用"
            return
        }
        devices = []
        peripherals = [:]
        scanning = true
        stateText = "扫描中…"
        central.scanForPeripherals(withServices: nil,
                                   options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 15_000_000_000)
            if scanning { stopScan() }
        }
    }

    func stopScan() {
        central.stopScan()
        scanning = false
        if connectedId == nil { stateText = "扫描结束" }
    }

    func connect(_ device: DiscoveredDevice) {
        stopScan()
        guard let p = peripherals[device.id] else { return }
        connectedName = device.name
        stateText = "连接中…"
        central.connect(p, options: nil)
    }

    func disconnect() {
        if let p = connected { central.cancelPeripheralConnection(p) }
        connected = nil
        connectedId = nil
        writeChar = nil
        stateText = "未连接"
    }

    /// 发送开门帧（自动发现服务/特征后分包写入）
    func sendFrame(_ frame: Data) async throws {
        guard let p = connected, connectedId != nil else {
            throw NSError(domain: "BLE", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "请先扫描并连接门闸蓝牙"])
        }
        pendingFrame = frame
        return try await withCheckedThrowingContinuation { cont in
            writeCompletion = { cont.resume(with: $0) }
            if let ch = writeChar {
                writeChunks(p, ch, frame)
            } else {
                // 触发服务发现，回调里继续写入
                p.discoverServices(serviceUUID.isEmpty ? nil : [CBUUID(string: serviceUUID)])
            }
        }
    }

    private func writeChunks(_ p: CBPeripheral, _ ch: CBCharacteristic, _ frame: Data) {
        let type: CBCharacteristicWriteType = ch.properties.contains(.write) ? .withResponse : .withoutResponse
        let mtu = max(20, p.maximumWriteValueLength(for: type))
        var offset = 0
        while offset < frame.count {
            let end = min(offset + mtu, frame.count)
            p.writeValue(frame.subdata(in: offset..<end), for: ch, type: type)
            offset = end
        }
        stateText = "开门指令已发送"
        writeCompletion?(.success(()))
        writeCompletion = nil
        pendingFrame = nil
    }

    private func failPending(_ message: String) {
        writeCompletion?(.failure(NSError(domain: "BLE", code: 2,
                                          userInfo: [NSLocalizedDescriptionKey: message])))
        writeCompletion = nil
        pendingFrame = nil
    }
}

extension BluetoothManager: CBCentralManagerDelegate, CBPeripheralDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        Task { @MainActor in
            bluetoothOn = central.state == .poweredOn
            if central.state != .poweredOn { stateText = "蓝牙未开启或未授权" }
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager,
                                    didDiscover peripheral: CBPeripheral,
                                    advertisementData: [String: Any],
                                    rssi RSSI: NSNumber) {
        let name = peripheral.name
            ?? advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? ""
        let svcUUIDs = (advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? [])
            .map { $0.uuidString }
        let rssi = RSSI.intValue
        if name.isEmpty && rssi < -90 { return }
        Task { @MainActor in
            peripherals[peripheral.identifier] = peripheral
            let guess = BLEProfiles.guess(deviceName: name, advertisedServiceUUIDs: svcUUIDs)?.name ?? ""
            let dev = DiscoveredDevice(id: peripheral.identifier,
                                       name: name.isEmpty ? "(无名称)" : name,
                                       rssi: rssi, guess: guess)
            if let i = devices.firstIndex(where: { $0.id == dev.id }) {
                devices[i] = dev
            } else {
                devices.append(dev)
            }
            devices.sort { $0.rssi > $1.rssi }
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        Task { @MainActor in
            connected = peripheral
            connectedId = peripheral.identifier
            peripheral.delegate = self
            stateText = "已连接：\(connectedName)"
            peripheral.discoverServices(serviceUUID.isEmpty ? nil : [CBUUID(string: serviceUUID)])
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager,
                                    didFailToConnect peripheral: CBPeripheral, error: Error?) {
        Task { @MainActor in
            stateText = "连接失败，请靠近门闸重试；设备开启配对时请在系统弹窗输入匹配码"
            failPending(stateText)
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager,
                                    didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        Task { @MainActor in
            if connectedId == peripheral.identifier {
                connected = nil
                connectedId = nil
                writeChar = nil
                stateText = "已断开"
            }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        Task { @MainActor in
            guard let services = peripheral.services, !services.isEmpty else {
                failPending("未找到服务 \(serviceUUID)，请核对模块类型/UUID")
                return
            }
            for s in services { peripheral.discoverCharacteristics(nil, for: s) }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral,
                                didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        Task { @MainActor in
            for ch in service.characteristics ?? [] {
                if ch.uuid.uuidString.uppercased() == writeUUID.uppercased(),
                   ch.properties.contains(.write) || ch.properties.contains(.writeWithoutResponse) {
                    writeChar = ch
                }
                if ch.uuid.uuidString.uppercased() == notifyUUID.uppercased(),
                   ch.properties.contains(.notify) || ch.properties.contains(.indicate) {
                    peripheral.setNotifyValue(true, for: ch)
                }
            }
            if let frame = pendingFrame {
                if let ch = writeChar {
                    writeChunks(peripheral, ch, frame)
                } else {
                    failPending("未找到可写特征 \(writeUUID)，请核对模块类型/UUID")
                }
            }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral,
                                didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value else { return }
        let text = String(decoding: data, as: UTF8.self)
        let hex = data.map { String(format: "%02X", $0) }.joined(separator: " ")
        Task { @MainActor in lastReply = "\(text)  [\(hex)]" }
    }
}
