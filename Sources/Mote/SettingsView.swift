import MoteCore
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Section("外接鼠标") {
                Toggle("启用自然滚动", isOn: $model.scrollEnabled)
                Toggle("反转纵向滚轮", isOn: $model.invertVertical)
                    .disabled(!model.scrollEnabled)
                Toggle("反转横向滚轮", isOn: $model.invertHorizontal)
                    .disabled(!model.scrollEnabled)
                Text("只处理离散滚轮事件；触控板和 Magic Mouse 等连续滚动设备不受影响。部分厂商驱动或高精度滚轮也可能发送连续事件，这类设备会被保留原样。请勿与 Mos 等滚轮工具同时启用反转，否则会相互抵消。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("清洁") {
                Picker("自动解锁时间", selection: $model.cleaningDurationSeconds) {
                    Text("1 分钟").tag(60)
                    Text("2 分钟").tag(120)
                    Text("5 分钟").tag(300)
                }
                HStack {
                    Button(model.isKeyboardLocked ? "立即解锁" : "开始键盘清洁") {
                        model.toggleKeyboardCleaning()
                    }
                    Button(model.isBlackScreenVisible ? "退出黑屏" : "黑屏清洁") {
                        model.toggleBlackScreen()
                    }
                }
                if model.isKeyboardLocked {
                    Text("键盘已锁定 · \(model.remainingSeconds) 秒后自动解锁 · Esc 立即结束")
                        .foregroundStyle(.orange)
                }
                Text("拦截普通键盘按键，不卸载或断开真实设备。鼠标可用，Esc 可随时退出； Touch ID、电源键和系统安全输入行为仍由 macOS 控制。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("黑屏时自动将内置显示器亮度降到最低，退出恢复原亮度；外接显示器只使用纯黑遮罩。若强制退出 Mote，下次启动会重试恢复亮度。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("通用") {
                Toggle("登录时启动", isOn: Binding(
                    get: { model.launchAtLogin },
                    set: { model.setLaunchAtLogin($0) }
                ))
                LabeledContent(PermissionCenter.permissionName) {
                    Text(model.accessibilityGranted ? "已授权" : "未授权")
                        .foregroundStyle(model.accessibilityGranted ? .green : .orange)
                }
                if PermissionCenter.requiresSystemProtectionOverride {
                    Text("macOS 27.3 及以上将滚轮修改与按键拦截归到“系统与 App 保护覆盖”。请点“＋”添加 Mote，需要完整拦截时选择“覆盖系统保护”。监控与黑屏不需要此权限。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                LabeledContent("输入监听") {
                    Text(model.inputMonitoringGranted ? "已授权" : "未授权")
                        .foregroundStyle(model.inputMonitoringGranted ? .green : .orange)
                }
                HStack {
                    Button("请求控制权限") { model.requestAccessibility() }
                    Button("控制权限设置") { model.openAccessibilitySettings() }
                }
                HStack {
                    Button("请求键盘监听") { model.requestInputMonitoring() }
                    Button("输入监听设置") { model.openInputMonitoringSettings() }
                    Button("重新检查") { model.refreshPermissions() }
                }
            }

            Section("隐私与资源") {
                LabeledContent("网络请求", value: "无")
                LabeledContent("第三方依赖", value: "无")
                LabeledContent("历史采样", value: "不保存")
                if let footprint = model.processFootprintBytes {
                    LabeledContent("Mote 物理内存（本次打开）", value: ByteFormatting.string(footprint))
                }
                Text("系统内存每 3 秒采样一次，温度每 9 秒采样一次，只保留最新值。Mote 自身占用仅在打开面板或设置时读取一次，不参与周期采样。Apple Silicon 温度依赖系统热传感器接口；不可用时显示原因，不生成估算值。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 540, height: 560)
        .navigationTitle("Mote 设置")
    }
}
