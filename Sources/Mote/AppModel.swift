import Foundation
import MoteCore
import ServiceManagement

extension Notification.Name {
    static let moteStateDidChange = Notification.Name("app.mote.state-did-change")
}

@MainActor
final class AppModel {
    var memory: MemorySnapshot? { didSet { publishState() } }
    private(set) var processFootprintBytes: UInt64? { didSet { publishState() } }
    var temperature = TemperatureSnapshot(samples: [], message: "正在读取…") {
        didSet { publishState() }
    }
    var notice: String? { didSet { publishState() } }
    var accessibilityGranted = false { didSet { publishState() } }
    var inputMonitoringGranted = false { didSet { publishState() } }
    var isKeyboardLocked = false { didSet { publishState() } }
    var remainingSeconds = 0 { didSet { publishState() } }
    var isBlackScreenVisible = false { didSet { publishState() } }
    var launchAtLogin = false { didSet { publishState() } }
    var cleaningDurationSeconds = 120 {
        didSet {
            defaults.set(cleaningDurationSeconds, forKey: "cleaningDurationSeconds")
            publishState()
        }
    }

    var scrollEnabled = true {
        didSet {
            defaults.set(scrollEnabled, forKey: "scrollEnabled")
            applyScrollSettings()
            publishState()
        }
    }
    var invertVertical = true {
        didSet {
            defaults.set(invertVertical, forKey: "invertVertical")
            applyScrollSettings()
            publishState()
        }
    }
    var invertHorizontal = false {
        didSet {
            defaults.set(invertHorizontal, forKey: "invertHorizontal")
            applyScrollSettings()
            publishState()
        }
    }

    private func publishState() {
        onStatusItemUpdate?()
        NotificationCenter.default.post(name: .moteStateDidChange, object: self)
    }

    var onStatusItemUpdate: (() -> Void)?
    let scrollReverser = ScrollReverser()
    private let keyboardLock = KeyboardLock()
    private let systemMonitor = SystemMonitor()
    private let blackScreen = BlackScreenController()
    private let settingsWindow = SettingsWindowController()
    private let defaults = UserDefaults.standard
    private var countdownTimer: Timer?
    private var cleaningEndDate: Date?
    private var didStart = false

    init() {
        scrollEnabled = defaults.object(forKey: "scrollEnabled") as? Bool ?? true
        invertVertical = defaults.object(forKey: "invertVertical") as? Bool ?? true
        invertHorizontal = defaults.object(forKey: "invertHorizontal") as? Bool ?? false
        let savedDuration = defaults.integer(forKey: "cleaningDurationSeconds")
        cleaningDurationSeconds = savedDuration > 0 ? savedDuration : 120
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    func start() {
        guard !didStart else {
            refreshPermissions()
            return
        }
        didStart = true

        scrollReverser.onFailure = { [weak self] in
            self?.handleEventTapFailure(isKeyboard: false)
        }
        keyboardLock.onFailure = { [weak self] in
            self?.handleEventTapFailure(isKeyboard: true)
        }
        keyboardLock.onEscape = { [weak self] in
            self?.handleEscape()
        }
        systemMonitor.onSample = { [weak self] sample in
            DispatchQueue.main.async {
                self?.memory = sample.memory
                self?.temperature = sample.temperature
            }
        }

        blackScreen.restoreBrightnessAfterRelaunch()
        refreshPermissions()
        applyScrollSettings()
        systemMonitor.start()
    }

    func applyScrollSettings() {
        scrollReverser.isEnabled = scrollEnabled
        scrollReverser.invertVertical = invertVertical
        scrollReverser.invertHorizontal = invertHorizontal
        if scrollEnabled {
            _ = scrollReverser.start()
        } else {
            scrollReverser.stop()
        }
    }

    func refreshPermissions() {
        accessibilityGranted = PermissionCenter.accessibilityGranted
        inputMonitoringGranted = PermissionCenter.inputMonitoringGranted
        if accessibilityGranted, scrollEnabled, !scrollReverser.isRunning {
            _ = scrollReverser.start()
        }
    }

    func requestAccessibility() {
        PermissionCenter.requestAccessibility()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.refreshPermissions()
        }
    }

    func requestInputMonitoring() {
        PermissionCenter.requestInputMonitoring()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.refreshPermissions()
        }
    }

    func openAccessibilitySettings() {
        PermissionCenter.openAccessibilitySettings()
    }

    func openInputMonitoringSettings() {
        PermissionCenter.openInputMonitoringSettings()
    }

    func showSettings() {
        settingsWindow.show(model: self)
        // Measure after the new window has had one turn to lay out. This is a
        // one-shot read, not part of the recurring system-memory sampler.
        DispatchQueue.main.async { [weak self] in
            self?.refreshProcessFootprint()
        }
    }

    func refreshProcessFootprint() {
        let bytes = MemoryProbe.currentProcessFootprint()
        processFootprintBytes = bytes > 0 ? bytes : nil
    }

    func toggleKeyboardCleaning() {
        if isKeyboardLocked {
            stopKeyboardCleaning()
        } else {
            startKeyboardCleaning()
        }
    }

    func startKeyboardCleaning() {
        guard !isKeyboardLocked else { return }
        guard PermissionCenter.accessibilityGranted else {
            notice = "键盘清洁需要“\(PermissionCenter.permissionName)”权限。授权后回来再次点击开始。"
            requestAccessibility()
            return
        }
        guard PermissionCenter.inputMonitoringGranted else {
            notice = "键盘清洁还需要“输入监听”权限，让 macOS 将按键事件交给 Mote 拦截。Mote 不记录或上传按键。"
            requestInputMonitoring()
            return
        }
        guard keyboardLock.start() else { return }

        notice = nil
        isKeyboardLocked = true
        cleaningEndDate = Date().addingTimeInterval(TimeInterval(cleaningDurationSeconds))
        remainingSeconds = cleaningDurationSeconds
        onStatusItemUpdate?()
        countdownTimer?.invalidate()
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.updateCountdown() }
        }
    }

    func stopKeyboardCleaning() {
        countdownTimer?.invalidate()
        countdownTimer = nil
        cleaningEndDate = nil
        keyboardLock.stop()
        isKeyboardLocked = false
        remainingSeconds = 0
        onStatusItemUpdate?()
    }

    func toggleBlackScreen() {
        if isBlackScreenVisible {
            blackScreen.hide()
        } else {
            settingsWindow.prepareForOverlay()
            isBlackScreenVisible = true
            let didDim = blackScreen.show { [weak self] brightnessRestored in
                self?.isBlackScreenVisible = false
                if !brightnessRestored {
                    self?.notice = "未能自动恢复清洁前亮度，请用系统亮度键调整；下次启动 Mote 会重试。"
                }
                self?.settingsWindow.restoreFrontAfterOverlay()
            }
            notice = didDim ? nil : "当前内置显示器不支持自动降低亮度，已使用纯黑遮罩。"
        }
    }

    func shutdown() {
        stopKeyboardCleaning()
        scrollReverser.stop()
        blackScreen.shutdown()
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLogin = enabled
            notice = nil
        } catch {
            launchAtLogin = SMAppService.mainApp.status == .enabled
            notice = "登录项设置失败：\(error.localizedDescription)"
        }
    }

    private func updateCountdown() {
        guard let cleaningEndDate else { return }
        remainingSeconds = max(0, Int(ceil(cleaningEndDate.timeIntervalSinceNow)))
        if remainingSeconds == 0 { stopKeyboardCleaning() }
    }

    private func handleEscape() {
        if blackScreen.isVisible { blackScreen.hide() }
        stopKeyboardCleaning()
    }

    private func handleEventTapFailure(isKeyboard: Bool) {
        if isKeyboard { stopKeyboardCleaning() }
        notice = isKeyboard
            ? "键盘事件拦截未启动。请检查“\(PermissionCenter.permissionName)”，并确认“输入监听”没有禁用 Mote。"
            : "滚轮监听未启动。请在“\(PermissionCenter.permissionName)”中允许 Mote，然后重新检查。"
    }
}
