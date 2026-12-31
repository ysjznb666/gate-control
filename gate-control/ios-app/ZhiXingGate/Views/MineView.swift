import SwiftUI

struct MineView: View {
    @EnvironmentObject var api: APIService
    @State private var server = ""
    @State private var showCommunity = false
    @State private var message = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("账号") {
                    Text(api.user?.phone ?? "已登录")
                    if let house = api.user?.house {
                        Text("房屋绑定：\(house.building) \(house.room)")
                    }
                    Text("已授权闸口：\(api.user?.gateIds.count ?? 0) 个")
                }
                Section {
                    NavigationLink("访客邀请") { VisitorView() }
                    Button("切换/注册小区") { showCommunity = true }
                    Text("家人管理（占位，后续版本）").foregroundColor(.secondary)
                }
                Section("服务器设置") {
                    TextField("后端地址，如 https://gate.example.com", text: $server)
                        .autocapitalization(.none)
                        .keyboardType(.URL)
                    Button("保存服务器地址") {
                        api.baseURL = server.trimmingCharacters(in: .whitespaces)
                        message = "已保存，重新打开页面生效"
                    }
                    if !message.isEmpty { Text(message).font(.footnote) }
                }
                Section {
                    Button("退出登录", role: .destructive) { api.logout() }
                }
            }
            .navigationTitle("我的")
            .sheet(isPresented: $showCommunity) { CommunityView() }
            .onAppear { server = api.baseURL }
        }
    }
}
