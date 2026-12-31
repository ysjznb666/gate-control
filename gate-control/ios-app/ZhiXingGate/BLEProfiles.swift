import Foundation

/// 市面主流 BLE 串口透传模块匹配参数预置表（与小程序 config/ble-profiles.js 一致）
/// 说明：为各模块公开资料中的出厂默认 GATT 参数，用于连接自有门闸设备；
/// 不同批次/固件/定制版可能不同，使用前以设备手册为准核对。
/// 匹配码/开门指令不在预置之列，请填写自己设备设置的匹配码与指令。
struct BLEProfile: Identifiable, Hashable {
    let id: String
    let name: String
    let broadcastNames: [String]
    let serviceUUID: String
    let writeUUID: String
    let notifyUUID: String
    let pairingNote: String
    let commandFormat: String // ascii / hex
    let commandExample: String
}

enum BLEProfiles {
    static let all: [BLEProfile] = [
        .init(id: "hm10", name: "HM-10 / HM-11（CC2540/CC2541）",
              broadcastNames: ["HMSoft", "HM-10", "HM-11", "BT05"],
              serviceUUID: "0000FFE0-0000-1000-8000-00805F9B34FB",
              writeUUID: "0000FFE1-0000-1000-8000-00805F9B34FB",
              notifyUUID: "0000FFE1-0000-1000-8000-00805F9B34FB",
              pairingNote: "出厂默认无配对；设备端开启配对时按其设置的匹配码输入",
              commandFormat: "ascii", commandExample: "OPEN"),
        .init(id: "cc2541", name: "CC2541 通用透传模块",
              broadcastNames: ["BT05", "CC2541", "BLE-CC41", "MLT-BT05"],
              serviceUUID: "0000FFE0-0000-1000-8000-00805F9B34FB",
              writeUUID: "0000FFE1-0000-1000-8000-00805F9B34FB",
              notifyUUID: "0000FFE1-0000-1000-8000-00805F9B34FB",
              pairingNote: "多数无配对透传；个别固件需系统配对确认",
              commandFormat: "ascii", commandExample: "OPEN"),
        .init(id: "hc08", name: "HC-08（CC2541）",
              broadcastNames: ["HC-08"],
              serviceUUID: "0000FFE0-0000-1000-8000-00805F9B34FB",
              writeUUID: "0000FFE1-0000-1000-8000-00805F9B34FB",
              notifyUUID: "0000FFE1-0000-1000-8000-00805F9B34FB",
              pairingNote: "默认无配对；可通过 AT 指令开启配对并设置匹配码",
              commandFormat: "ascii", commandExample: "OPEN"),
        .init(id: "jdy08", name: "JDY-08 / JDY-10（透传）",
              broadcastNames: ["JDY-08", "JDY-10", "JDY-16", "JDY"],
              serviceUUID: "0000FFE0-0000-1000-8000-00805F9B34FB",
              writeUUID: "0000FFE1-0000-1000-8000-00805F9B34FB",
              notifyUUID: "0000FFE1-0000-1000-8000-00805F9B34FB",
              pairingNote: "默认无配对；部分固件支持连接密码，请按手册核对",
              commandFormat: "ascii", commandExample: "OPEN"),
        .init(id: "jdy-fff0", name: "JDY 系列（FFF0 服务版）",
              broadcastNames: ["JDY-16", "JDY-18", "JDY-19", "JDY"],
              serviceUUID: "0000FFF0-0000-1000-8000-00805F9B34FB",
              writeUUID: "0000FFF1-0000-1000-8000-00805F9B34FB",
              notifyUUID: "0000FFF1-0000-1000-8000-00805F9B34FB",
              pairingNote: "默认无配对；以设备手册为准",
              commandFormat: "hex", commandExample: "A1 01 01 A3"),
        .init(id: "esp32-nus", name: "ESP32 / ESP32-C3（Nordic UART）",
              broadcastNames: ["ESP32", "ESP32C3", "Nordic_UART", "UART Service"],
              serviceUUID: "6E400001-B5A3-F393-E0A9-E50E24DCCA9E",
              writeUUID: "6E400002-B5A3-F393-E0A9-E50E24DCCA9E",
              notifyUUID: "6E400003-B5A3-F393-E0A9-E50E24DCCA9E",
              pairingNote: "取决于固件：多数无配对或系统配对确认",
              commandFormat: "ascii", commandExample: "OPEN\n"),
        .init(id: "at09", name: "AT-09（HM-10 兼容）",
              broadcastNames: ["AT-09", "HMSoft"],
              serviceUUID: "0000FFE0-0000-1000-8000-00805F9B34FB",
              writeUUID: "0000FFE1-0000-1000-8000-00805F9B34FB",
              notifyUUID: "0000FFE1-0000-1000-8000-00805F9B34FB",
              pairingNote: "默认无配对，AT 指令集与 HM-10 相近",
              commandFormat: "ascii", commandExample: "OPEN"),
        .init(id: "dxbt05", name: "DX-BT05 / BT05 系列",
              broadcastNames: ["DX-BT05", "BT05"],
              serviceUUID: "0000FFE0-0000-1000-8000-00805F9B34FB",
              writeUUID: "0000FFE1-0000-1000-8000-00805F9B34FB",
              notifyUUID: "0000FFE1-0000-1000-8000-00805F9B34FB",
              pairingNote: "默认无配对透传",
              commandFormat: "ascii", commandExample: "OPEN"),
        .init(id: "nrf52-nus", name: "nRF52 系列（Nordic UART）",
              broadcastNames: ["Nordic_UART", "nRF52", "UART"],
              serviceUUID: "6E400001-B5A3-F393-E0A9-E50E24DCCA9E",
              writeUUID: "6E400002-B5A3-F393-E0A9-E50E24DCCA9E",
              notifyUUID: "6E400003-B5A3-F393-E0A9-E50E24DCCA9E",
              pairingNote: "视固件：多数示例无配对或系统配对确认",
              commandFormat: "ascii", commandExample: "OPEN\n"),
        .init(id: "custom", name: "自定义设备（手动填 UUID）",
              broadcastNames: [], serviceUUID: "", writeUUID: "", notifyUUID: "",
              pairingNote: "按设备手册选择配对方式",
              commandFormat: "ascii", commandExample: "")
    ]

    static func profile(_ id: String) -> BLEProfile {
        all.first { $0.id == id } ?? all[all.count - 1]
    }

    /// 自动识别模块类型：先按广播名，再按广播携带的服务 UUID 识别协议族
    static func guess(deviceName: String, advertisedServiceUUIDs: [String] = []) -> BLEProfile? {
        let n = deviceName.lowercased()
        if !n.isEmpty, let hit = all.first(where: { p in
            p.id != "custom" && p.broadcastNames.contains { n.contains($0.lowercased()) }
        }) { return hit }
        let svcs = advertisedServiceUUIDs.map { $0.uppercased() }
        if svcs.contains(where: { $0.contains("6E400001") }) { return profile("esp32-nus") }
        if svcs.contains(where: { $0.contains("FFF0") }) { return profile("jdy-fff0") }
        if svcs.contains(where: { $0.contains("FFE0") }) { return profile("hm10") }
        return nil
    }
}

/// 开门帧组装：与小程序 utils/ble.js 规则一致
enum BLEFrame {
    static func build(command: String, format: String, matchCode: String) -> Data? {
        if format == "hex" {
            var hex = command
            if hex.contains("{code}") {
                let codeHex = matchCode.utf8.map { String(format: "%02x", $0) }.joined()
                hex = hex.replacingOccurrences(of: "{code}", with: codeHex)
            }
            return hexData(hex)
        }
        var text = command
            .replacingOccurrences(of: "\\n", with: "\n")
            .replacingOccurrences(of: "\\r", with: "\r")
        if text.contains("{code}") {
            text = text.replacingOccurrences(of: "{code}", with: matchCode)
        } else if !matchCode.isEmpty {
            text = matchCode + text
        }
        return Data(text.utf8)
    }

    static func hexData(_ str: String) -> Data? {
        let clean = str.replacingOccurrences(of: "0x", with: "", options: .caseInsensitive)
            .filter { !$0.isWhitespace && $0 != "," }
        guard !clean.isEmpty, clean.count % 2 == 0 else { return nil }
        var data = Data()
        var idx = clean.startIndex
        while idx < clean.endIndex {
            let next = clean.index(idx, offsetBy: 2)
            guard let byte = UInt8(clean[idx..<next], radix: 16) else { return nil }
            data.append(byte)
            idx = next
        }
        return data
    }
}
