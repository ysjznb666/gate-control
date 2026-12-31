import SwiftUI

struct LoginView: View {
    @EnvironmentObject var api: APIService
    @State private var phone = ""
    @State private var code = ""
    @State private var agreed = true
    @State private var message = ""
    @State private var busy = false

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "door.left.hand.open")
                .font(.system(size: 64))
                .foregroundColor(.blue)
            Text("智行门闸").font(.largeTitle.bold())
            Text("即刻开启智慧通行体验").foregroundColor(.secondary)

            TextField("手机号", text: $phone)
                .keyboardType(.phonePad)
                .textFieldStyle(.roundedBorder)
            HStack {
                TextField("验证码", text: $code)
                    .keyboardType(.numberPad)
                    .textFieldStyle(.roundedBorder)
                Button("获取验证码") { sendCode() }
                    .disabled(busy || phone.count != 11)
            }
            Toggle("阅读并同意《用户协议》与《隐私政策》", isOn: $agreed)
                .font(.footnote)
            Button {
                login()
            } label: {
                Text(busy ? "登录中…" : "手机验证登录")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(agreed ? Color.blue : Color.gray)
                    .foregroundColor(.white)
                    .clipShape(Capsule())
            }
            .disabled(busy || !agreed)

            if !message.isEmpty {
                Text(message).font(.footnote).foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            Spacer()
            Text("服务器地址可在登录后「我的」中修改；首次调试请先确认后端已启动")
                .font(.caption).foregroundColor(.secondary)
        }
        .padding(28)
    }

    private func sendCode() {
        busy = true
        Task {
            do {
                let hint = try await api.sendCode(phone: phone)
                message = hint ?? "验证码已发送"
            } catch { message = error.localizedDescription }
            busy = false
        }
    }

    private func login() {
        busy = true
        Task {
            do { try await api.login(phone: phone, code: code) }
            catch { message = error.localizedDescription }
            busy = false
        }
    }
}
