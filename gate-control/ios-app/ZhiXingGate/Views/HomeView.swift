import SwiftUI

struct HomeView: View {
    @EnvironmentObject var api: APIService
    @State private var gates: [Gate] = []
    @State private var community: Community?
    @State private var selectedId = ""
    @State private var opening = false
    @State private var message = ""
    @State private var showCommunity = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Text(community?.name ?? "我的小区").font(.title2.bold())
                Text("选择门闸，点击开门").foregroundColor(.secondary)

                HStack(spacing: 12) {
                    ForEach(gates) { gate in
                        Button(gate.name) { selectedId = gate.id }
                            .padding(.horizontal, 18).padding(.vertical, 10)
                            .background(selectedId == gate.id ? Color.blue : Color(.systemGray6))
                            .foregroundColor(selectedId == gate.id ? .white : .primary)
                            .clipShape(Capsule())
                    }
                }

                Button {
                    open()
                } label: {
                    Text(opening ? "开门中…" : "开门")
                        .font(.system(size: 34, weight: .bold))
                        .frame(width: 200, height: 200)
                        .background(LinearGradient(colors: [.blue, .cyan],
                                                   startPoint: .top, endPoint: .bottom))
                        .foregroundColor(.white)
                        .clipShape(Circle())
                        .shadow(color: .blue.opacity(0.35), radius: 20, y: 10)
                }
                .disabled(opening || selectedId.isEmpty)

                Text("远程开门指令经服务器校验权限后下发到门闸控制器")
                    .font(.footnote).foregroundColor(.secondary)

                NavigationLink {
                    BluetoothView(gates: gates, initialGateId: selectedId)
                } label: {
                    Label("蓝牙开门（靠近门闸直连）", systemImage: "antenna.radiowaves.left.and.right")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(.systemGray6))
                        .clipShape(Capsule())
                }

                if !message.isEmpty { Text(message).font(.footnote) }
                Spacer()
            }
            .padding()
            .navigationTitle("开门")
            .sheet(isPresented: $showCommunity) { CommunityView { load() } }
            .task { load() }
            .refreshable { load() }
        }
    }

    private func load() {
        Task {
            do {
                let r = try await api.gates()
                gates = r.list
                community = r.community
                if selectedId.isEmpty { selectedId = r.list.first?.id ?? "" }
                if r.list.isEmpty { showCommunity = true }
            } catch { message = error.localizedDescription }
        }
    }

    private func open() {
        opening = true
        Task {
            do {
                try await api.openGate(id: selectedId)
                message = "开门成功"
            } catch { message = error.localizedDescription }
            opening = false
        }
    }
}
