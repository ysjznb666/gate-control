import SwiftUI

struct ContentView: View {
    // 免登录版：打开直接蓝牙开门，匹配码只存本机，不连后端
    private let gates = [
        Gate(id: "gate-main", communityId: "local", name: "小区大门", type: "gate", online: true),
        Gate(id: "gate-west", communityId: "local", name: "西门", type: "gate", online: true),
        Gate(id: "gate-unit", communityId: "local", name: "单元门", type: "unit", online: true)
    ]

    var body: some View {
        NavigationView {
            BluetoothView(gates: gates)
        }
        .navigationViewStyle(.stack)
    }
}
