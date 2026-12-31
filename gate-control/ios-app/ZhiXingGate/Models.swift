import Foundation

struct Community: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let address: String?
}

struct Gate: Codable, Identifiable, Hashable {
    let id: String
    let communityId: String
    let name: String
    let type: String?
    let online: Bool?
}

struct House: Codable, Hashable {
    let building: String
    let room: String
}

struct User: Codable, Identifiable, Hashable {
    let id: String
    let phone: String
    let communityId: String?
    let house: House?
    let gateIds: [String]
}

struct OpenRecord: Codable, Identifiable, Hashable {
    let id: String
    let time: String
    let gateName: String
    let via: String
    let success: Bool
    let detail: String?

    var viaLabel: String {
        switch via {
        case "app-remote": return "远程开门"
        case "bluetooth": return "蓝牙开门"
        case "qrcode": return "动态码开门"
        case "visitor-code": return "访客码开门"
        case "admin-manual": return "物业手动开门"
        default: return via
        }
    }
}

struct BLEBinding: Codable, Hashable {
    var gateId: String
    var deviceId: String
    var deviceName: String
    var profileId: String
    var matchCode: String
    var command: String
    var commandFormat: String
    var serviceUUID: String
    var writeUUID: String
    var notifyUUID: String
}
