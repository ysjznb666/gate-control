import SwiftUI

struct RecordsView: View {
    @EnvironmentObject var api: APIService
    @State private var list: [OpenRecord] = []
    @State private var message = ""

    var body: some View {
        NavigationStack {
            List {
                if list.isEmpty {
                    Text(message.isEmpty ? "暂无记录" : message)
                        .foregroundColor(.secondary)
                }
                ForEach(list) { r in
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(r.gateName) · \(r.success ? "成功" : "失败")")
                        Text("\(r.time) · \(r.viaLabel)")
                            .font(.footnote).foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("开门记录")
            .task { load() }
            .refreshable { load() }
        }
    }

    private func load() {
        Task {
            do { list = try await api.records() }
            catch { message = error.localizedDescription }
        }
    }
}
