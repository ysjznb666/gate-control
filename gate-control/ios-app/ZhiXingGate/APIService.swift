import Foundation

/// 对接与小程序同一套后端 API。服务器地址可在「我的」里配置（存 UserDefaults）。
/// 注意：iOS 默认要求 HTTPS；本地调试 http 需在 Info.plist 放行（已为局域网调试预置例外说明，见 README）。
@MainActor
final class APIService: ObservableObject {
    static let shared = APIService()

    @Published var baseURL: String {
        didSet { UserDefaults.standard.set(baseURL, forKey: "baseURL") }
    }
    @Published var token: String {
        didSet { UserDefaults.standard.set(token, forKey: "token") }
    }
    @Published var user: User?

    private init() {
        baseURL = UserDefaults.standard.string(forKey: "baseURL") ?? "http://localhost:3000"
        token = UserDefaults.standard.string(forKey: "token") ?? ""
    }

    struct APIError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    private func request<T: Decodable>(_ path: String, method: String = "GET", body: [String: Any]? = nil) async throws -> T {
        guard let url = URL(string: baseURL.trimmingCharacters(in: .whitespaces) + path) else {
            throw APIError(message: "服务器地址不正确")
        }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !token.isEmpty { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let body { req.httpBody = try JSONSerialization.data(withJSONObject: body) }
        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(code) else {
            let msg = (try? JSONDecoder().decode([String: String].self, from: data))?["error"] ?? "请求失败（\(code)）"
            throw APIError(message: msg)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private struct OkResp: Decodable { let ok: Bool?; let hint: String? }
    private struct LoginResp: Decodable { let token: String; let user: User }
    private struct CommunitiesResp: Decodable { let list: [Community] }
    private struct JoinResp: Decodable { let user: User; let community: Community }
    private struct GatesResp: Decodable { let list: [Gate]; let community: Community? }
    private struct QRResp: Decodable { let payload: String; let expireSeconds: Int }
    private struct Visitor: Decodable { let code: String }
    private struct VisitorResp: Decodable { let visitor: Visitor; let expireAt: String }
    private struct RecordsResp: Decodable { let list: [OpenRecord] }
    private struct BindingsResp: Decodable { let list: [BLEBinding] }

    func sendCode(phone: String) async throws -> String? {
        let r: OkResp = try await request("/api/auth/send-code", method: "POST", body: ["phone": phone])
        return r.hint
    }

    func login(phone: String, code: String) async throws {
        let r: LoginResp = try await request("/api/auth/login", method: "POST", body: ["phone": phone, "code": code])
        token = r.token
        user = r.user
    }

    func logout() { token = ""; user = nil }

    func communities() async throws -> [Community] {
        try await request("/api/communities", as: CommunitiesResp.self).list
    }

    func joinCommunity(id: String, building: String, room: String) async throws {
        let r: JoinResp = try await request("/api/community/join", method: "POST",
                                            body: ["communityId": id, "building": building, "room": room])
        user = r.user
    }

    func gates() async throws -> (list: [Gate], community: Community?) {
        let r: GatesResp = try await request("/api/gates")
        return (r.list, r.community)
    }

    func openGate(id: String) async throws {
        let _: OkResp = try await request("/api/gates/\(id)/open", method: "POST", body: [:])
    }

    func qrPayload(gateId: String) async throws -> (payload: String, expireSeconds: Int) {
        let r: QRResp = try await request("/api/qrcode?gateId=\(gateId)")
        return (r.payload, r.expireSeconds)
    }

    func createVisitor(gateId: String, name: String, hours: Int) async throws -> (code: String, expireAt: String) {
        let r: VisitorResp = try await request("/api/visitor", method: "POST",
                                               body: ["gateId": gateId, "name": name, "hours": hours])
        return (r.visitor.code, r.expireAt)
    }

    func records() async throws -> [OpenRecord] {
        try await request("/api/records", as: RecordsResp.self).list
    }

    func bleBindings() async throws -> [BLEBinding] {
        try await request("/api/bluetooth/bindings", as: BindingsResp.self).list
    }

    func saveBLEBinding(_ b: BLEBinding) async throws {
        let _: OkResp = try await request("/api/bluetooth/bind", method: "POST", body: [
            "gateId": b.gateId, "deviceId": b.deviceId, "deviceName": b.deviceName,
            "profileId": b.profileId, "matchCode": b.matchCode, "command": b.command,
            "commandFormat": b.commandFormat, "serviceUUID": b.serviceUUID,
            "writeUUID": b.writeUUID, "notifyUUID": b.notifyUUID
        ])
    }

    func reportBLEOpen(gateId: String, success: Bool, detail: String, deviceName: String) async {
        let _: OkResp? = try? await request("/api/bluetooth/open-report", method: "POST", body: [
            "gateId": gateId, "success": success, "detail": detail, "deviceName": deviceName
        ])
    }

    // 泛型小助手（避免上面每个调用都写类型推断细节）
    private func request<T: Decodable>(_ path: String, as type: T.Type) async throws -> T {
        try await request(path)
    }
}
