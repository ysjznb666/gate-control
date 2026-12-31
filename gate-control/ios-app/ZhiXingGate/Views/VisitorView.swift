import SwiftUI

struct VisitorView: View {
    @EnvironmentObject var api: APIService
    @State private var gates: [Gate] = []
    @State private var selectedId = ""
    @State private var name = ""
    @State private var hours = 4
    @State private var result = ""
    @State private var message = ""

    var body: some View {
        Form {
            Section("访客邀请") {
                Picker("门闸", selection: $selectedId) {
                    ForEach(gates) { Text($0.name).tag($0.id) }
                }
                TextField("访客姓名", text: $name)
                Stepper("有效期 \(hours) 小时", value: $hours, in: 1...72)
                Button("生成访客码") { create() }
                    .disabled(selectedId.isEmpty)
            }
            if !result.isEmpty {
                Section("访客码（在门禁键盘输入）") {
                    Text(result).font(.system(size: 36, weight: .bold, design: .monospaced))
                }
            }
            if !message.isEmpty {
                Section { Text(message).font(.footnote) }
            }
        }
        .navigationTitle("访客邀请")
        .task {
            do {
                gates = try await api.gates().list
                selectedId = gates.first?.id ?? ""
            } catch { message = error.localizedDescription }
        }
    }

    private func create() {
        Task {
            do {
                let r = try await api.createVisitor(gateId: selectedId,
                                                    name: name.isEmpty ? "访客" : name,
                                                    hours: hours)
                result = r.code
                message = "有效期至 \(r.expireAt)，最多使用 3 次"
            } catch { message = error.localizedDescription }
        }
    }
}
