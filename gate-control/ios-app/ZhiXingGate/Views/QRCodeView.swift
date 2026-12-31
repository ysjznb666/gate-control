import SwiftUI
import CoreImage.CIFilterBuiltins

struct QRCodeView: View {
    @EnvironmentObject var api: APIService
    @State private var gates: [Gate] = []
    @State private var selectedId = ""
    @State private var payload = ""
    @State private var countdown = 0
    @State private var message = ""
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Text("动态开门码").font(.title2.bold())
                Text("对准门禁扫码头，\(countdown) 秒后自动刷新")
                    .foregroundColor(.secondary)

                HStack(spacing: 12) {
                    ForEach(gates) { gate in
                        Button(gate.name) {
                            selectedId = gate.id
                            refresh()
                        }
                        .padding(.horizontal, 16).padding(.vertical, 8)
                        .background(selectedId == gate.id ? Color.blue : Color(.systemGray6))
                        .foregroundColor(selectedId == gate.id ? .white : .primary)
                        .clipShape(Capsule())
                    }
                }

                if let img = qrImage(payload) {
                    Image(uiImage: img)
                        .interpolation(.none)
                        .resizable()
                        .frame(width: 260, height: 260)
                        .padding()
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                } else {
                    Text(message.isEmpty ? "加载中…" : message)
                        .foregroundColor(.secondary)
                        .frame(height: 260)
                }
                Spacer()
            }
            .padding()
            .navigationTitle("开门码")
            .task { loadGates() }
            .onReceive(timer) { _ in
                if countdown > 0 { countdown -= 1 }
                if countdown == 0 && !selectedId.isEmpty { refresh() }
            }
        }
    }

    private func loadGates() {
        Task {
            do {
                gates = try await api.gates().list
                selectedId = gates.first?.id ?? ""
                refresh()
            } catch { message = error.localizedDescription }
        }
    }

    private func refresh() {
        guard !selectedId.isEmpty else { return }
        Task {
            do {
                let r = try await api.qrPayload(gateId: selectedId)
                payload = r.payload
                countdown = r.expireSeconds
            } catch { message = error.localizedDescription }
        }
    }

    private func qrImage(_ text: String) -> UIImage? {
        guard !text.isEmpty else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        guard let cg = CIContext().createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}
