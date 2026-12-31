import SwiftUI

struct CommunityView: View {
    @EnvironmentObject var api: APIService
    @Environment(\.dismiss) var dismiss
    var onDone: () -> Void = {}

    @State private var communities: [Community] = []
    @State private var selectedId = ""
    @State private var building = ""
    @State private var room = ""
    @State private var message = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("选择小区") {
                    ForEach(communities) { c in
                        Button {
                            selectedId = c.id
                        } label: {
                            HStack {
                                Text(c.name).foregroundColor(.primary)
                                Spacer()
                                if selectedId == c.id {
                                    Image(systemName: "checkmark").foregroundColor(.blue)
                                }
                            }
                        }
                    }
                }
                Section("房屋绑定") {
                    TextField("楼栋（如 1号楼）", text: $building)
                    TextField("房号（如 101）", text: $room)
                }
                if !message.isEmpty {
                    Section { Text(message).font(.footnote) }
                }
                Button("注册到小区") { join() }
                    .disabled(selectedId.isEmpty)
            }
            .navigationTitle("注册到小区")
            .task {
                do {
                    communities = try await api.communities()
                    selectedId = communities.first?.id ?? ""
                } catch { message = error.localizedDescription }
            }
        }
    }

    private func join() {
        Task {
            do {
                try await api.joinCommunity(id: selectedId, building: building, room: room)
                onDone()
                dismiss()
            } catch { message = error.localizedDescription }
        }
    }
}
