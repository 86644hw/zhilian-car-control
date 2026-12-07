#if BLUETOOTH_KEYS_ENABLED
import SwiftUI

/// 数字钥匙领取页。日常使用一键领取，技术分步仅供 Debug 排障。
/// 领取不会自动连接车辆，也不代表已经通过实车解锁验证。
struct DigitalKeyView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var service = DigitalKeyService()
    @State private var confirmingInitialize = false
    @State private var confirmingClaim = false
    @State private var confirmingClaimAll = false
    @State private var showSteps = false

    private var vin: String { model.selected?.vin ?? "" }
    private var licenseReady: Bool { KeyAccessGate.unlocked(vin: vin) }
    /// 这台车在当前账号的车辆列表里，才允许领料。
    /// 防御性校验：VIN 来自选中的车，正常不会不匹配；但换号、列表缓存过期时能挡住误领。
    private var vinAuthorized: Bool {
        guard !vin.isEmpty else { return false }
        return model.vehicles.contains { $0.vin == vin }
    }
    private var carName: String {
        guard let car = model.selected else { return "未选择车辆" }
        let name = car.name.isEmpty ? car.vin : car.name
        return name
    }

    var body: some View {
        Form {
            Section {
                Text("首次使用时联网领取本机钥匙，之后返回数字钥匙页面连接车辆。钥匙能否使用取决于当前车辆授权。")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("当前车辆") {
                LabeledContent("车辆", value: carName)
                if !vin.isEmpty {
                    LabeledContent("VIN 尾号", value: String(vin.suffix(4)))
                } else {
                    Text("回主界面选中一台车后再进来。").font(.caption).foregroundStyle(.orange)
                }
                #if DEBUG
                if !service.accountTail.isEmpty {
                    LabeledContent("账号尾号", value: service.accountTail)
                }
                #endif
                LabeledContent("车辆关联") {
                    Text(vinAuthorized ? "已关联当前账号" : "不在当前车辆列表")
                        .foregroundStyle(vinAuthorized ? Color.secondary : Color.orange)
                }
            }

            Section {
                if service.hasMaterial {
                    Label("已保存本机钥匙", systemImage: "checkmark.seal.fill")
                        .foregroundStyle(.green)
                    Text("本机保存情况不代表当前车辆授权已通过。请返回数字钥匙页面连接车辆，并在车旁确认实际使用结果。")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Button {
                        confirmingClaimAll = true
                    } label: {
                        Label("领取钥匙", systemImage: "arrow.down.circle.fill")
                            .font(.body.weight(.medium))
                    }
                    .disabled(service.busy || vin.isEmpty || !vinAuthorized || model.isDemo || !licenseReady)
                }

                if service.busy {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("正在处理，请稍候…").font(.caption).foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("本机钥匙")
            } footer: {
                Text("领取需要联网并登记本机身份。请确认登录的是拥有这辆车钥匙权限的账号。")
            }

            Section("当前状态") {
                Text(userMessage).font(.callout)
                Button("重新检查领取状态") {
                    Task {
                        await service.syncAccount(vin: vin)
                        if service.step != .idle, service.step != .uncertain, vinAuthorized {
                            await service.queryKeyStatus(vin: vin)
                        }
                    }
                }
                .disabled(service.busy || vin.isEmpty || !vinAuthorized || model.isDemo || !licenseReady)
            }

            if service.hasMaterial {
                Section {
                    DisclosureGroup("钥匙需要重新领取？") {
                        Text("仅在钥匙失效或账号授权变更后使用。先核对当前账号和车辆，避免重复操作。")
                            .font(.caption).foregroundStyle(.secondary)
                        Button("重新领取钥匙") { confirmingClaimAll = true }
                            .disabled(service.busy || vin.isEmpty || !vinAuthorized || model.isDemo || !licenseReady)
                    }
                }
            }

            Section {
                Button {
                    dismiss()
                } label: {
                    Label("返回数字钥匙", systemImage: "key.horizontal.fill")
                }
                .disabled(service.busy)
            }

            #if DEBUG
            Section {
                DisclosureGroup("开发诊断", isExpanded: $showSteps) {
                    LabeledContent("公钥指纹", value: service.fingerprint.isEmpty ? "尚未生成" : String(service.fingerprint.prefix(16)) + "…")
                    LabeledContent("开通阶段", value: service.step.title)
                    if let status = service.keyStatus {
                        LabeledContent("云端钥匙状态", value: "\(status)")
                    }
                    LabeledContent("允许领取", value: service.allowsDownload ? "是" : "否")
                    stepsContent
                    Button("清理开通会话", role: .destructive) {
                        service.resetProvisioningSession()
                    }
                    Text("只清理本机保存的开通会话；保留私钥和钥匙材料，不代表删除云端钥匙。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .font(.footnote)
            }
            #endif
        }
        .navigationTitle(pageTitle)
        .navigationBarTitleDisplayMode(.inline)
        .scrollContentBackground(.hidden)
        .background(StudioTheme(scheme: colorScheme).background)
        .task {
            service.loadLocalState()
            if !model.isDemo { await service.syncAccount(vin: vin) }
        }
        .confirmationDialog("初始化本机蓝牙钥匙身份？", isPresented: $confirmingInitialize, titleVisibility: .visible) {
            Button("确认初始化") { Task { await service.initializeIdentity(vin: vin) } }
            Button("取消", role: .cancel) {}
        } message: {
            Text("这一步会把本机公钥注册到奇瑞钥匙服务，每台设备只应发送一次，重复发送会被服务端拒绝。")
        }
        .confirmationDialog("领取钥匙材料？", isPresented: $confirmingClaim, titleVisibility: .visible) {
            Button("确认领取") { Task { await service.claimKey(vin: vin) } }
            Button("取消", role: .cancel) {}
        } message: {
            Text("会向钥匙服务请求并在本机保存钥匙材料。请确认账号和车辆正确，并保持设备解锁。")
        }
        .confirmationDialog("领取这台车的钥匙？", isPresented: $confirmingClaimAll, titleVisibility: .visible) {
            Button("确认领取") { Task { await claimAll() } }
            Button("取消", role: .cancel) {}
        } message: {
            Text("会联网读取授权状态，按需登记本机身份并领取钥匙。若已有钥匙，请仅在失效或授权变更后重新领取。不会自动连接车辆。")
        }
    }

    private var pageTitle: String { "领取钥匙" }

    private var userMessage: String {
        if model.isDemo { return "演示模式不领取钥匙。请登录拥有车辆钥匙权限的账号后使用。" }
        if service.message.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "unavailable" {
            return "当前账号的钥匙服务暂不可用，请检查登录状态后重试。"
        }
        if service.message.hasPrefix("✅ 钥匙材料已下载") {
            return "钥匙已保存到本机。请返回数字钥匙页面连接车辆。"
        }
        if service.message.hasPrefix("本机还没有注册蓝牙钥匙身份") {
            return "尚未领取钥匙。确认当前账号和车辆后，点击「领取钥匙」。"
        }
        if service.message.hasPrefix("本机保存的开通会话属于另一个账号") {
            return "账号或设备信息已变化，暂时不能继续领取。请通过「问题反馈」提供记录后处理。"
        }
        return service.message
    }

    // MARK: - 开发诊断中的分步操作

    private var stepsContent: some View {
        Group {
            Button {
                Task { await service.syncAccount(vin: vin) }
            } label: {
                Label("① 用当前登录态读取开通状态", systemImage: "person.badge.key")
            }
            .disabled(service.busy)

            Button {
                confirmingInitialize = true
            } label: {
                Label("② 初始化本机身份（每台设备只发一次）", systemImage: "key.horizontal")
            }
            .disabled(service.busy || service.step != .idle)

            Button {
                guard !vin.isEmpty else { return }
                Task { await service.queryKeyStatus(vin: vin) }
            } label: {
                Label("③ 查询这台车的钥匙状态", systemImage: "magnifyingglass")
            }
            .disabled(service.busy || vin.isEmpty || service.step == .idle)

            Button {
                confirmingClaim = true
            } label: {
                Label("④ 领取钥匙材料到本机", systemImage: "arrow.down.circle")
            }
            .disabled(service.busy || !service.allowsDownload || vin.isEmpty || !vinAuthorized)
        }
    }

    /// 一键走完 ①②③④：每步都还是原来的接口，只是按顺序等上一步跑完；
    /// 任何一步没能推进（阶段没变、不允许领取、曾经结果不确定）就停在这里，
    /// 不硬着头皮往下写，避免把一次性的领料做重。
    private func claimAll() async {
        guard !vin.isEmpty, vinAuthorized, !service.busy, !model.isDemo, licenseReady else { return }
        await service.syncAccount(vin: vin)
        guard service.step != .uncertain else { return }
        if service.step == .idle {
            await service.initializeIdentity(vin: vin)
        }
        guard service.step != .idle, service.step != .uncertain else { return }
        await service.queryKeyStatus(vin: vin)
        guard service.allowsDownload, service.step != .uncertain else { return }
        await service.claimKey(vin: vin)
    }
}

#endif
