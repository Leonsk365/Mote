import AppKit
import MoteCore

private final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

@MainActor
final class SettingsViewController: NSViewController {
    private let model: AppModel
    private let scrollEnabledButton = NSButton(
        checkboxWithTitle: "启用自然滚动", target: nil, action: nil
    )
    private let invertVerticalButton = NSButton(
        checkboxWithTitle: "反转纵向滚轮", target: nil, action: nil
    )
    private let invertHorizontalButton = NSButton(
        checkboxWithTitle: "反转横向滚轮", target: nil, action: nil
    )
    private let durationPopup = NSPopUpButton()
    private let keyboardButton = NSButton(title: "开始键盘清洁", target: nil, action: nil)
    private let blackButton = NSButton(title: "黑屏清洁", target: nil, action: nil)
    private let lockedLabel = moteLabel("", size: 12, color: .systemOrange)
    private let launchButton = NSButton(
        checkboxWithTitle: "登录时启动", target: nil, action: nil
    )
    private let permissionValue = moteLabel("", size: 12)
    private let inputValue = moteLabel("", size: 12)
    private let permissionNote = moteLabel(
        "macOS 27.3 及以上将滚轮修改与按键拦截归到“系统与 App 保护覆盖”。请点“＋”添加 Mote，需要完整拦截时选择“覆盖系统保护”。监控与黑屏不需要此权限。",
        size: 11,
        color: .secondaryLabelColor
    )
    private let footprintRow = NSView()
    private let footprintValue = moteLabel("", size: 12)

    init(model: AppModel) {
        self.model = model
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 540, height: 560))
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        moteFill(scroll, in: view)

        let document = FlippedView()
        document.translatesAutoresizingMaskIntoConstraints = false
        scroll.documentView = document
        document.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor).isActive = true
        let stack = moteStack(spacing: 18)
        moteFill(stack, in: document, inset: 16)
        moteAddFullWidth(buildMouseSection(), to: stack)
        moteAddFullWidth(buildCleaningSection(), to: stack)
        moteAddFullWidth(buildGeneralSection(), to: stack)
        moteAddFullWidth(buildPrivacySection(), to: stack)
        reload()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        NotificationCenter.default.addObserver(
            self, selector: #selector(reload), name: .moteStateDidChange, object: model
        )
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    private func section(_ title: String, rows: [NSView]) -> NSView {
        let box = NSBox()
        box.title = title
        box.titleFont = .systemFont(ofSize: 13, weight: .semibold)
        box.contentViewMargins = NSSize(width: 12, height: 10)
        let stack = moteStack(spacing: 10)
        for row in rows {
            moteAddFullWidth(row, to: stack)
        }
        if let content = box.contentView {
            moteFill(stack, in: content)
        }
        return box
    }

    private func labeledRow(_ title: String, value: NSView) -> NSView {
        let label = moteLabel(title, size: 12)
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let row = NSStackView(views: [label, spacer, value])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 8
        return row
    }

    private func buttonRow(_ buttons: [NSButton]) -> NSView {
        let row = NSStackView(views: buttons)
        row.orientation = .horizontal
        row.spacing = 8
        return row
    }

    private func buildMouseSection() -> NSView {
        scrollEnabledButton.target = self
        scrollEnabledButton.action = #selector(changeScrollEnabled)
        invertVerticalButton.target = self
        invertVerticalButton.action = #selector(changeInvertVertical)
        invertHorizontalButton.target = self
        invertHorizontalButton.action = #selector(changeInvertHorizontal)
        return section("外接鼠标", rows: [
            scrollEnabledButton,
            invertVerticalButton,
            invertHorizontalButton,
            moteLabel(
                "只处理离散滚轮事件；触控板和 Magic Mouse 等连续滚动设备不受影响。部分厂商驱动或高精度滚轮也可能发送连续事件，这类设备会被保留原样。请勿与 Mos 等滚轮工具同时启用反转，否则会相互抵消。",
                size: 11,
                color: .secondaryLabelColor
            )
        ])
    }

    private func buildCleaningSection() -> NSView {
        for (title, seconds) in [("1 分钟", 60), ("2 分钟", 120), ("5 分钟", 300)] {
            durationPopup.addItem(withTitle: title)
            durationPopup.lastItem?.tag = seconds
        }
        durationPopup.target = self
        durationPopup.action = #selector(changeDuration)
        keyboardButton.target = self
        keyboardButton.action = #selector(toggleKeyboardCleaning)
        blackButton.target = self
        blackButton.action = #selector(toggleBlackScreen)
        return section("清洁", rows: [
            labeledRow("自动解锁时间", value: durationPopup),
            buttonRow([keyboardButton, blackButton]),
            lockedLabel,
            moteLabel(
                "拦截普通键盘按键，不卸载或断开真实设备。鼠标可用，Esc 可随时退出；Touch ID、电源键和系统安全输入行为仍由 macOS 控制。",
                size: 11,
                color: .secondaryLabelColor
            ),
            moteLabel(
                "黑屏时自动将内置显示器亮度降到最低，退出恢复原亮度；外接显示器只使用纯黑遮罩。若强制退出 Mote，下次启动会重试恢复亮度。",
                size: 11,
                color: .secondaryLabelColor
            )
        ])
    }

    private func buildGeneralSection() -> NSView {
        launchButton.target = self
        launchButton.action = #selector(changeLaunchAtLogin)
        let requestControl = NSButton(
            title: "请求控制权限", target: self, action: #selector(requestAccessibility)
        )
        let controlSettings = NSButton(
            title: "控制权限设置", target: self, action: #selector(openAccessibilitySettings)
        )
        let requestInput = NSButton(
            title: "请求键盘监听", target: self, action: #selector(requestInputMonitoring)
        )
        let inputSettings = NSButton(
            title: "输入监听设置", target: self, action: #selector(openInputMonitoringSettings)
        )
        let refresh = NSButton(title: "重新检查", target: self, action: #selector(refreshPermissions))
        return section("通用", rows: [
            launchButton,
            labeledRow(PermissionCenter.permissionName, value: permissionValue),
            permissionNote,
            labeledRow("输入监听", value: inputValue),
            buttonRow([requestControl, controlSettings]),
            buttonRow([requestInput, inputSettings, refresh])
        ])
    }

    private func buildPrivacySection() -> NSView {
        let footprintLabel = moteLabel("Mote 物理内存（本次打开）", size: 12)
        let spacer = NSView()
        let row = NSStackView(views: [footprintLabel, spacer, footprintValue])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 8
        moteFill(row, in: footprintRow)
        return section("隐私与资源", rows: [
            labeledRow("网络请求", value: moteLabel("无", size: 12)),
            labeledRow("第三方依赖", value: moteLabel("无", size: 12)),
            labeledRow("历史采样", value: moteLabel("不保存", size: 12)),
            footprintRow,
            moteLabel(
                "系统内存每 3 秒采样一次，温度每 9 秒采样一次，只保留最新值。Mote 自身占用仅在打开面板或设置时读取一次，不参与周期采样。Apple Silicon 温度依赖系统热传感器接口；不可用时显示原因，不生成估算值。",
                size: 11,
                color: .secondaryLabelColor
            )
        ])
    }

    @objc private func reload() {
        scrollEnabledButton.state = model.scrollEnabled ? .on : .off
        invertVerticalButton.state = model.invertVertical ? .on : .off
        invertHorizontalButton.state = model.invertHorizontal ? .on : .off
        invertVerticalButton.isEnabled = model.scrollEnabled
        invertHorizontalButton.isEnabled = model.scrollEnabled
        durationPopup.selectItem(withTag: model.cleaningDurationSeconds)
        keyboardButton.title = model.isKeyboardLocked ? "立即解锁" : "开始键盘清洁"
        blackButton.title = model.isBlackScreenVisible ? "退出黑屏" : "黑屏清洁"
        lockedLabel.isHidden = !model.isKeyboardLocked
        lockedLabel.stringValue = "键盘已锁定 · \(model.remainingSeconds) 秒后自动解锁 · Esc 立即结束"
        launchButton.state = model.launchAtLogin ? .on : .off
        permissionValue.stringValue = model.accessibilityGranted ? "已授权" : "未授权"
        permissionValue.textColor = model.accessibilityGranted ? .systemGreen : .systemOrange
        inputValue.stringValue = model.inputMonitoringGranted ? "已授权" : "未授权"
        inputValue.textColor = model.inputMonitoringGranted ? .systemGreen : .systemOrange
        permissionNote.isHidden = !PermissionCenter.requiresSystemProtectionOverride
        footprintRow.isHidden = model.processFootprintBytes == nil
        if let bytes = model.processFootprintBytes {
            footprintValue.stringValue = ByteFormatting.string(bytes)
        }
    }

    @objc private func changeScrollEnabled() { model.scrollEnabled = scrollEnabledButton.state == .on }
    @objc private func changeInvertVertical() { model.invertVertical = invertVerticalButton.state == .on }
    @objc private func changeInvertHorizontal() { model.invertHorizontal = invertHorizontalButton.state == .on }
    @objc private func changeDuration() {
        if let seconds = durationPopup.selectedItem?.tag { model.cleaningDurationSeconds = seconds }
    }
    @objc private func toggleKeyboardCleaning() { model.toggleKeyboardCleaning() }
    @objc private func toggleBlackScreen() { model.toggleBlackScreen() }
    @objc private func changeLaunchAtLogin() { model.setLaunchAtLogin(launchButton.state == .on) }
    @objc private func requestAccessibility() { model.requestAccessibility() }
    @objc private func openAccessibilitySettings() { model.openAccessibilitySettings() }
    @objc private func requestInputMonitoring() { model.requestInputMonitoring() }
    @objc private func openInputMonitoringSettings() { model.openInputMonitoringSettings() }
    @objc private func refreshPermissions() { model.refreshPermissions() }
}
