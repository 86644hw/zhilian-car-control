#if BLUETOOTH_KEYS_ENABLED
import SwiftUI
struct IngeekVendorView: View {
    var authorizationOnly = false
    @EnvironmentObject private var model: AppModel
    @State private var json = ""
    @State private var status = ""
    @StateObject private var bridge = IngeekVendorBridge.shared
    var body: some View {
        Form {
            Section("本地蓝牙配置") {
                Text("无开发者授权码、云端配置或设备绑定。配置保存到本机钥匙串；车辆钥匙仍需官方账号和合法签发材料。")
                TextEditor(text: $json).frame(minHeight: 220).autocorrectionDisabled().textInputAutocapitalization(.never)
                Button("保存当前车辆配置") {
                    do {
                        guard let car = model.selected else { throw VehicleShortcutError("请先选择车辆。") }
                        let profile = try JSONDecoder().decode(DKProfile.self, from: Data(json.utf8))
                        try DKProfileStore.saveLocal(profile, expectedVIN: car.vin)
                        status = "已保存本地配置；不代表车辆钥匙认证成功。"
                    } catch { status = error.localizedDescription }
                }
                Text(status).font(.caption)
            }
            Section("自研连接") {
                NavigationLink("蓝牙钥匙与配对") { SelfKeyView().environmentObject(model) }
                NavigationLink("官方授权材料检查与领取") { DigitalKeyView().environmentObject(model) }
                NavigationLink("实验协议诊断") { DigitalKeyBLEView().environmentObject(model) }
            }
            if !authorizationOnly {
                Section("原厂 SDK 桥接（需自行合法提供厂商库）") {
                    Button("初始化厂商 SDK") { Task { await bridge.loadAndInitialize() } }
                    Button("连接当前车辆") {
                        guard let vin = model.selected?.vin else { return }
                        Task { await bridge.connectVehicle(vin: vin) }
                    }
                    Text("未包含厂商二进制；无厂商库时此路径不可用。配对和实际车控须由使用者明确发起。")
                }
            }
        }
        .navigationTitle("蓝牙钥匙本地配置")
        .onAppear {
            if let car = model.selected, let profile = DKProfileStore.authorizedProfile(vin: car.vin),
               let data = try? JSONEncoder().encode(profile) { json = String(decoding: data, as: UTF8.self) }
        }
    }
}
#endif
