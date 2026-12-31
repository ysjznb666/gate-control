import SwiftUI

struct ContentView: View {
    @EnvironmentObject var api: APIService

    var body: some View {
        if api.token.isEmpty {
            LoginView()
        } else {
            TabView {
                HomeView()
                    .tabItem { Label("开门", systemImage: "door.left.hand.open") }
                QRCodeView()
                    .tabItem { Label("开门码", systemImage: "qrcode") }
                RecordsView()
                    .tabItem { Label("记录", systemImage: "list.bullet.rectangle") }
                MineView()
                    .tabItem { Label("我的", systemImage: "person.crop.circle") }
            }
        }
    }
}
