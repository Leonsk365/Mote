import AppKit
import MoteCore

func moteLabel(
    _ text: String,
    size: CGFloat = NSFont.systemFontSize,
    weight: NSFont.Weight = .regular,
    color: NSColor = .labelColor
) -> NSTextField {
    let label = NSTextField(wrappingLabelWithString: text)
    label.font = .systemFont(ofSize: size, weight: weight)
    label.textColor = color
    label.translatesAutoresizingMaskIntoConstraints = false
    label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    return label
}

func moteStack(spacing: CGFloat = 8) -> NSStackView {
    let stack = NSStackView()
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.distribution = .fill
    stack.spacing = spacing
    stack.translatesAutoresizingMaskIntoConstraints = false
    return stack
}

func moteAddFullWidth(_ view: NSView, to stack: NSStackView) {
    stack.addArrangedSubview(view)
    view.leadingAnchor.constraint(equalTo: stack.leadingAnchor).isActive = true
    view.trailingAnchor.constraint(equalTo: stack.trailingAnchor).isActive = true
}

func moteFill(_ child: NSView, in parent: NSView, inset: CGFloat = 0) {
    child.translatesAutoresizingMaskIntoConstraints = false
    parent.addSubview(child)
    NSLayoutConstraint.activate([
        child.leadingAnchor.constraint(equalTo: parent.leadingAnchor, constant: inset),
        child.trailingAnchor.constraint(equalTo: parent.trailingAnchor, constant: -inset),
        child.topAnchor.constraint(equalTo: parent.topAnchor, constant: inset),
        child.bottomAnchor.constraint(equalTo: parent.bottomAnchor, constant: -inset)
    ])
}

func moteSeparator() -> NSBox {
    let separator = NSBox()
    separator.boxType = .separator
    return separator
}

@MainActor
private final class MetricCardView: NSView {
    let valueLabel = moteLabel("—", size: 17, weight: .semibold)
    private let detailLabel = moteLabel("", size: 10, color: .secondaryLabelColor)

    init(title: String, systemImage: String) {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.055).cgColor
        layer?.cornerRadius = 12

        let titleLabel = moteLabel(title, size: 11, color: .secondaryLabelColor)
        let image = NSImageView(
            image: NSImage(systemSymbolName: systemImage, accessibilityDescription: title) ?? NSImage()
        )
        image.contentTintColor = .secondaryLabelColor
        image.setContentHuggingPriority(.required, for: .horizontal)
        let heading = NSStackView(views: [image, titleLabel])
        heading.orientation = .horizontal
        heading.spacing = 5
        heading.alignment = .centerY

        valueLabel.font = .monospacedDigitSystemFont(ofSize: 17, weight: .semibold)
        detailLabel.lineBreakMode = .byTruncatingTail
        detailLabel.maximumNumberOfLines = 1
        let stack = moteStack(spacing: 6)
        for item in [heading, valueLabel, detailLabel] {
            moteAddFullWidth(item, to: stack)
        }
        moteFill(stack, in: self, inset: 11)
        heightAnchor.constraint(equalToConstant: 94).isActive = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func update(value: String, detail: String) {
        valueLabel.stringValue = value
        detailLabel.stringValue = detail
    }
}

@MainActor
final class MenuContentViewController: NSViewController {
    private let model: AppModel
    private let rootStack = moteStack(spacing: 12)
    private let statusDot = NSView()
    private let noticeContainer = NSView()
    private let noticeLabel = moteLabel("", size: 11)
    private let memoryCard = MetricCardView(title: "内存已用", systemImage: "memorychip")
    private let temperatureCard = MetricCardView(title: "最高温度", systemImage: "thermometer.medium")
    private let footprintLabel = moteLabel("", size: 10, color: .secondaryLabelColor)
    private let scrollToggle = NSButton(
        checkboxWithTitle: "外接鼠标自然滚动", target: nil, action: nil
    )
    private let scrollStatus = moteLabel("", size: 11, color: .secondaryLabelColor)
    private let cleaningButtons = NSStackView()
    private let lockedView = NSView()
    private let lockedTitle = moteLabel("键盘已锁定", size: 13, weight: .semibold)
    private let lockedDetail = moteLabel("", size: 11, color: .secondaryLabelColor)
    private let extraBlackButton = NSButton(title: "同时开启黑屏", target: nil, action: nil)

    init(model: AppModel) {
        self.model = model
        super.init(nibName: nil, bundle: nil)
        preferredContentSize = NSSize(width: 350, height: 365)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 350, height: 365))
        moteFill(rootStack, in: view, inset: 16)
        buildHeader()
        buildNotice()
        buildMetrics()
        buildScrolling()
        buildCleaning()
        buildFooter()
        reload()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        NotificationCenter.default.addObserver(
            self, selector: #selector(reload), name: .moteStateDidChange, object: model
        )
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        model.refreshProcessFootprint()
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    func updatePreferredContentSize() {
        view.layoutSubtreeIfNeeded()
        preferredContentSize = NSSize(
            width: 350,
            height: max(300, rootStack.fittingSize.height + 32)
        )
    }

    private func buildHeader() {
        let icon = NSImageView(
            image: NSImage(systemSymbolName: "memorychip.fill", accessibilityDescription: "Mote") ?? NSImage()
        )
        icon.contentTintColor = .controlAccentColor
        icon.widthAnchor.constraint(equalToConstant: 25).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 25).isActive = true

        let titles = moteStack(spacing: 1)
        moteAddFullWidth(moteLabel("Mote", size: 13, weight: .bold), to: titles)
        moteAddFullWidth(
            moteLabel("本地运行 · 无网络 · 无遥测", size: 10, color: .secondaryLabelColor),
            to: titles
        )
        statusDot.wantsLayer = true
        statusDot.layer?.cornerRadius = 3.5
        NSLayoutConstraint.activate([
            statusDot.widthAnchor.constraint(equalToConstant: 7),
            statusDot.heightAnchor.constraint(equalToConstant: 7)
        ])
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let row = NSStackView(views: [icon, titles, spacer, statusDot])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 10
        moteAddFullWidth(row, to: rootStack)
    }

    private func buildNotice() {
        noticeContainer.wantsLayer = true
        noticeContainer.layer?.backgroundColor = NSColor.systemOrange.withAlphaComponent(0.12).cgColor
        noticeContainer.layer?.cornerRadius = 10
        let stack = moteStack(spacing: 8)
        moteAddFullWidth(noticeLabel, to: stack)

        let open = NSButton(title: "打开权限设置", target: self, action: #selector(openPermissions))
        let retry = NSButton(title: "重新检查", target: self, action: #selector(refreshPermissions))
        open.controlSize = .small
        retry.controlSize = .small
        let buttons = NSStackView(views: [open, retry])
        buttons.orientation = .horizontal
        buttons.spacing = 8
        stack.addArrangedSubview(buttons)
        moteFill(stack, in: noticeContainer, inset: 10)
        moteAddFullWidth(noticeContainer, to: rootStack)
    }

    private func buildMetrics() {
        let cards = NSStackView(views: [memoryCard, temperatureCard])
        cards.orientation = .horizontal
        cards.distribution = .fillEqually
        cards.spacing = 10
        moteAddFullWidth(cards, to: rootStack)
        footprintLabel.alignment = .right
        moteAddFullWidth(footprintLabel, to: rootStack)
        moteAddFullWidth(moteSeparator(), to: rootStack)
    }

    private func buildScrolling() {
        scrollToggle.target = self
        scrollToggle.action = #selector(toggleScrolling)
        scrollToggle.font = .systemFont(ofSize: 13, weight: .medium)
        let stack = moteStack(spacing: 5)
        moteAddFullWidth(scrollToggle, to: stack)
        moteAddFullWidth(scrollStatus, to: stack)
        moteAddFullWidth(stack, to: rootStack)
        moteAddFullWidth(moteSeparator(), to: rootStack)
    }

    private func buildCleaning() {
        let keyboard = NSButton(
            title: "键盘清洁", target: self, action: #selector(toggleKeyboardCleaning)
        )
        let black = NSButton(
            title: "黑屏清洁", target: self, action: #selector(toggleBlackScreen)
        )
        keyboard.bezelStyle = .rounded
        black.bezelStyle = .rounded
        cleaningButtons.orientation = .horizontal
        cleaningButtons.distribution = .fillEqually
        cleaningButtons.spacing = 10
        cleaningButtons.addArrangedSubview(keyboard)
        cleaningButtons.addArrangedSubview(black)
        moteAddFullWidth(cleaningButtons, to: rootStack)

        let labels = moteStack(spacing: 2)
        moteAddFullWidth(lockedTitle, to: labels)
        moteAddFullWidth(lockedDetail, to: labels)
        let unlock = NSButton(title: "解锁", target: self, action: #selector(unlockKeyboard))
        unlock.bezelStyle = .rounded
        let spacer = NSView()
        let row = NSStackView(views: [labels, spacer, unlock])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 10
        moteFill(row, in: lockedView)
        moteAddFullWidth(lockedView, to: rootStack)

        extraBlackButton.target = self
        extraBlackButton.action = #selector(toggleBlackScreen)
        moteAddFullWidth(extraBlackButton, to: rootStack)
        moteAddFullWidth(moteSeparator(), to: rootStack)
    }

    private func buildFooter() {
        let settings = NSButton(title: "设置", target: self, action: #selector(showSettings))
        settings.bezelStyle = .rounded
        settings.controlSize = .small
        let quit = NSButton(title: "退出", target: self, action: #selector(quit))
        quit.bezelStyle = .rounded
        quit.controlSize = .small
        quit.contentTintColor = .secondaryLabelColor
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let row = NSStackView(views: [settings, spacer, quit])
        row.orientation = .horizontal
        row.alignment = .centerY
        moteAddFullWidth(row, to: rootStack)
    }

    @objc private func reload() {
        statusDot.layer?.backgroundColor = (model.isKeyboardLocked
            ? NSColor.systemOrange : NSColor.systemGreen).cgColor
        noticeContainer.isHidden = model.notice == nil
        noticeLabel.stringValue = model.notice ?? ""

        memoryCard.update(
            value: model.memory.map { ByteFormatting.string($0.usedBytes) } ?? "—",
            detail: model.memory.map {
                "\(Int($0.usedPercentage.rounded()))% · 共 \(ByteFormatting.string($0.totalBytes))"
            } ?? "正在读取"
        )
        temperatureCard.update(
            value: model.temperature.hottest.map { String(format: "%.1f°C", $0.celsius) } ?? "—",
            detail: model.temperature.hottest?.name ?? model.temperature.message ?? "暂不可用"
        )
        footprintLabel.isHidden = model.processFootprintBytes == nil
        if let bytes = model.processFootprintBytes {
            footprintLabel.stringValue = "Mote 自身物理内存 \(ByteFormatting.string(bytes))"
        }

        scrollToggle.state = model.scrollEnabled ? .on : .off
        scrollStatus.stringValue = model.scrollEnabled
            ? (model.scrollReverser.isRunning ? "仅反转传统滚轮，触控板保持不变" : "等待辅助功能授权")
            : "已停用"
        cleaningButtons.isHidden = model.isKeyboardLocked
        lockedView.isHidden = !model.isKeyboardLocked
        extraBlackButton.isHidden = !model.isKeyboardLocked
        lockedDetail.stringValue = "\(model.remainingSeconds) 秒后自动解锁 · Esc 立即结束"
        extraBlackButton.title = model.isBlackScreenVisible ? "退出黑屏" : "同时开启黑屏"
    }

    @objc private func toggleScrolling() { model.scrollEnabled = scrollToggle.state == .on }
    @objc private func openPermissions() { model.openAccessibilitySettings() }
    @objc private func refreshPermissions() { model.refreshPermissions() }
    @objc private func toggleKeyboardCleaning() { model.toggleKeyboardCleaning() }
    @objc private func unlockKeyboard() { model.stopKeyboardCleaning() }
    @objc private func toggleBlackScreen() { model.toggleBlackScreen() }
    @objc private func showSettings() { model.showSettings() }
    @objc private func quit() { NSApp.terminate(nil) }
}

@MainActor
final class BlackScreenView: NSView {
    private let onExit: () -> Void
    private let controls = moteStack(spacing: 12)
    private var controlsVisible = true
    private var hideWorkItem: DispatchWorkItem?

    init(onExit: @escaping () -> Void) {
        self.onExit = onExit
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor

        let title = moteLabel("屏幕清洁中", size: 15, weight: .semibold, color: .white)
        title.alignment = .center
        let button = NSButton(title: "结束黑屏", target: self, action: #selector(endCleaning))
        button.bezelStyle = .rounded
        let detail = moteLabel(
            "纯黑遮罩 + 临时最低亮度 · Esc 退出 · 点击黑色区域隐藏提示",
            size: 11,
            color: NSColor.white.withAlphaComponent(0.6)
        )
        detail.alignment = .center
        for item in [title, button, detail] {
            controls.addArrangedSubview(item)
        }
        controls.alignment = .centerX
        addSubview(controls)
        controls.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            controls.centerXAnchor.constraint(equalTo: centerXAnchor),
            controls.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -50)
        ])
        scheduleHide()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func mouseDown(with event: NSEvent) {
        controlsVisible.toggle()
        hideWorkItem?.cancel()
        controls.animator().alphaValue = controlsVisible ? 1 : 0
        if controlsVisible { scheduleHide() }
    }

    private func scheduleHide() {
        hideWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.controlsVisible else { return }
            self.controlsVisible = false
            self.controls.animator().alphaValue = 0
        }
        hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 4, execute: work)
    }

    @objc private func endCleaning() { onExit() }

    deinit { hideWorkItem?.cancel() }
}
