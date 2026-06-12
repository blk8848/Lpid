import AppKit
import ObjectiveC

private var portInfoKey: UInt8 = 0

// MARK: - 面板 ViewController（供 NSPopover 使用）

final class PanelController: NSViewController {

    weak var appDelegate: AppDelegate?

    private let mainStack = NSStackView()

    private let portHeader     = NSTextField(labelWithString: "")
    private let portListStack  = NSStackView()

    private let sysHeader = makeSectionLabel("⚡ 系统资源")
    private let sysRow    = SysResourceRow()

    private let netHeader = makeSectionLabel("🌐 网速")
    private let netRow    = NetSpeedRow()

    private let settingsHeader = makeSectionLabel("⚙ 状态栏显示")
    private let chkNet  = NSButton()
    private let chkCPU  = NSButton()
    private let chkDisk = NSButton()

    private let refreshBtn = SmallIconButton()
    private let quitBtn    = SmallIconButton()

    static let panelWidth: CGFloat = 380

    // MARK: - Lifecycle

    override func loadView() {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: Self.panelWidth, height: 500))
        view = v
        buildUI()
    }

    // MARK: - UI 构建

    private func buildUI() {
        // 主 Stack：垂直排列所有内容
        mainStack.orientation = .vertical
        mainStack.alignment = .leading
        mainStack.spacing = 6
        mainStack.edgeInsets = NSEdgeInsets(top: 14, left: 18, bottom: 14, right: 18)
        mainStack.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(mainStack)
        NSLayoutConstraint.activate([
            mainStack.topAnchor.constraint(equalTo: view.topAnchor),
            mainStack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            mainStack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            mainStack.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        // —— 构建内容 ——

        mainStack.addArrangedSubview(makeDivider())
        mainStack.addArrangedSubview(portHeader)
        portListStack.orientation = .vertical
        portListStack.alignment = .leading
        portListStack.spacing = 4
        portListStack.edgeInsets = NSEdgeInsets(top: 2, left: 0, bottom: 2, right: 0)
        mainStack.addArrangedSubview(portListStack)

        mainStack.addArrangedSubview(makeDivider())
        mainStack.addArrangedSubview(sysHeader)
        mainStack.addArrangedSubview(sysRow)

        mainStack.addArrangedSubview(makeDivider())
        mainStack.addArrangedSubview(netHeader)
        mainStack.addArrangedSubview(netRow)

        mainStack.addArrangedSubview(makeDivider())
        mainStack.addArrangedSubview(settingsHeader)
        let settingsRow = NSStackView()
        settingsRow.orientation = .horizontal; settingsRow.spacing = 8; settingsRow.alignment = .centerY
        for (btn, title, sel) in [
            (chkNet,  "网速",  #selector(toggleNet(_:))),
            (chkCPU,  "CPU",   #selector(toggleCPU(_:))),
            (chkDisk, "磁盘",  #selector(toggleDisk(_:))),
        ] {
            btn.setButtonType(.switch)
            btn.title = title
            btn.font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
            btn.target = self
            btn.action = sel
            settingsRow.addArrangedSubview(btn)
        }
        mainStack.addArrangedSubview(settingsRow)

        // 底部工具栏
        mainStack.addArrangedSubview(makeDivider())
        let bar = NSStackView()
        bar.orientation = .horizontal
        bar.spacing = 18
        bar.alignment = .centerY
        bar.edgeInsets = NSEdgeInsets(top: 4, left: 0, bottom: 0, right: 0)
        let spacer = NSView()
        bar.addArrangedSubview(spacer)

        refreshBtn.configure(symbol: "arrow.clockwise", tooltip: "刷新", action: #selector(doRefresh))
        refreshBtn.target = self
        bar.addArrangedSubview(refreshBtn)

        quitBtn.configure(symbol: "xmark.circle.fill", tooltip: "退出", action: #selector(doQuit))
        quitBtn.target = self
        bar.addArrangedSubview(quitBtn)

        mainStack.addArrangedSubview(bar)
    }

    // MARK: - 数据刷新

    func refreshContent() {
        guard let ad = appDelegate, isViewLoaded else {
            NSLog("[Lpid] refreshContent skipped: ad=\(appDelegate != nil), isViewLoaded=\(isViewLoaded)")
            return
        }
        let s = ad.systemMonitor
        let ports = ad.portMonitor.ports

        portHeader.stringValue = "📡 监听端口  ·  \(ports.count) 个"

        portListStack.arrangedSubviews.forEach { portListStack.removeView($0) }
        if ports.isEmpty {
            let e = NSTextField(labelWithString: "  暂无监听端口")
            e.font = NSFont.systemFont(ofSize: NSFont.systemFontSize)
            e.textColor = NSColor.disabledControlTextColor
            portListStack.addArrangedSubview(e)
        } else {
            for p in ports {
                let card = portCard(p)
                portListStack.addArrangedSubview(card)
                // 约束必须在 card 加入视图层级后才激活
                card.widthAnchor.constraint(equalTo: portListStack.widthAnchor).isActive = true
            }
        }

        let mp = calcMemoryPercent()
        sysRow.update(cpu: "\(s.cpuUsage)%", cpuBar: Double(s.cpuUsage) / 100,
                      mem: "\(s.memoryUsed) / \(s.memoryTotal)", memBar: mp / 100)

        netRow.update(down: s.netDownRaw, up: s.netUpRaw)

        chkNet.state  = AppSettings.showNetSpeed ? .on : .off
        chkCPU.state  = AppSettings.showCPU      ? .on : .off
        chkDisk.state = AppSettings.showDisk      ? .on : .off
    }

    // MARK: - 端口卡片

    private func portCard(_ p: PortInfo) -> NSView {
        let card = NSView()
        card.wantsLayer = true
        card.layer?.cornerRadius = 4
        card.layer?.backgroundColor = NSColor.quaternaryLabelColor.cgColor
        card.translatesAutoresizingMaskIntoConstraints = false
        // 宽度约束在添加到 portListStack 之后才激活（见 refreshContent）

        let row = NSStackView()
        row.orientation = .horizontal; row.spacing = 6; row.alignment = .centerY
        row.edgeInsets = NSEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
        row.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: card.topAnchor),
            row.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            row.bottomAnchor.constraint(equalTo: card.bottomAnchor),
        ])

        let badge = NSTextField(labelWithString: ":\(p.port)")
        badge.font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold)
        badge.textColor = NSColor.systemBlue

        let name = NSTextField(labelWithString: p.processName)
        name.font = NSFont.systemFont(ofSize: 11, weight: .medium)
        name.lineBreakMode = .byTruncatingMiddle
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let flex = NSView()
        flex.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let kl = iconBtn("trash", tip: "终止", act: #selector(killPort(_:)), port: p)
        kl.contentTintColor = NSColor.systemRed

        row.addArrangedSubview(badge)
        row.addArrangedSubview(name)
        row.addArrangedSubview(flex)
        row.addArrangedSubview(kl)

        return card
    }

    private func iconBtn(_ sym: String, tip: String, act: Selector, port: PortInfo) -> NSButton {
        let b = SmallIconButton()
        b.configure(symbol: sym, tooltip: tip, action: act)
        b.target = self
        objc_setAssociatedObject(b, &portInfoKey, port, .OBJC_ASSOCIATION_RETAIN)
        return b
    }

    // MARK: - 辅助

    private func calcMemoryPercent() -> Double {
        let total = ProcessInfo.processInfo.physicalMemory
        guard total > 0 else { return 0 }
        var st = vm_statistics64()
        var cnt = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        if withUnsafeMutablePointer(to: &st, {
            $0.withMemoryRebound(to: integer_t.self, capacity: 1) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &cnt)
            }
        }) != KERN_SUCCESS { return 0 }
        return Double(UInt64(st.active_count + st.wire_count) * UInt64(vm_page_size)) / Double(total) * 100
    }

    private static func makeSectionLabel(_ t: String) -> NSTextField {
        let l = NSTextField(labelWithString: t)
        l.font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize, weight: .semibold)
        l.textColor = NSColor.secondaryLabelColor
        return l
    }

    private func makeDivider() -> NSBox {
        let b = NSBox()
        b.boxType = .separator
        b.translatesAutoresizingMaskIntoConstraints = false
        return b
    }

    // MARK: - Actions

    @objc private func toggleNet(_ s: NSButton)  {
        AppSettings.showNetSpeed = (s.state == .on); appDelegate?.updateStatusBarTitle()
    }
    @objc private func toggleCPU(_ s: NSButton)  {
        AppSettings.showCPU = (s.state == .on); appDelegate?.updateStatusBarTitle()
    }
    @objc private func toggleDisk(_ s: NSButton) {
        AppSettings.showDisk = (s.state == .on); appDelegate?.updateStatusBarTitle()
    }
    @objc private func doRefresh(_: NSButton)   { appDelegate?.fullRefresh(); refreshContent() }
    @objc private func doQuit(_: NSButton)      { NSApplication.shared.terminate(nil) }

    @objc private func copyPort(_ sender: NSButton) {
        guard let p = objc_getAssociatedObject(sender, &portInfoKey) as? PortInfo else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(
            "端口: \(p.port)\nPID: \(p.pid)\n进程: \(p.processName)\n路径: \(p.processPath)",
            forType: .string)
    }

    @objc private func killPort(_ sender: NSButton) {
        guard let p = objc_getAssociatedObject(sender, &portInfoKey) as? PortInfo else { return }
        let a = NSAlert()
        a.messageText = "终止进程"
        a.informativeText = "确定要强制终止以下进程吗？\n\n端口: \(p.port)\nPID: \(p.pid)\n进程: \(p.processName)\n路径: \(p.processPath)"
        a.alertStyle = .warning
        a.addButton(withTitle: "终止")
        a.addButton(withTitle: "取消")
        guard a.runModal() == .alertFirstButtonReturn else { return }
        let t = Process()
        t.executableURL = URL(fileURLWithPath: "/bin/kill")
        t.arguments = ["-9", "\(p.pid)"]
        do { try t.run(); t.waitUntilExit(); appDelegate?.fullRefresh(); refreshContent() }
        catch {
            let e = NSAlert()
            e.messageText = "终止失败"; e.informativeText = error.localizedDescription
            e.alertStyle = .critical; e.addButton(withTitle: "确定"); e.runModal()
        }
    }
}

// MARK: - 资源行

final class ResourceRow: NSView {
    private let icon = NSTextField(labelWithString: "")
    private let name = NSTextField(labelWithString: "")
    private let bar  = NSTextField(labelWithString: "")
    private let val  = NSTextField(labelWithString: "")

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        let row = NSStackView()
        row.orientation = .horizontal; row.spacing = 4; row.alignment = .centerY
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
            heightAnchor.constraint(equalToConstant: 22),
        ])
        icon.font = NSFont.systemFont(ofSize: 10)
        name.font = NSFont.monospacedSystemFont(ofSize: NSFont.systemFontSize - 1, weight: .regular)
        bar.font  = NSFont.monospacedSystemFont(ofSize: 10, weight: .light)
        bar.textColor = NSColor.tertiaryLabelColor
        val.font  = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize - 1, weight: .regular)
        val.alignment = .right
        val.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        [icon, name, bar, val].forEach { row.addArrangedSubview($0) }
    }
    required init?(coder: NSCoder) { fatalError() }

    func update(icon i: String, label l: String, value v: String, progress p: Double?) {
        icon.stringValue = i; name.stringValue = l; val.stringValue = v
        bar.stringValue = p.map { progressBar($0) } ?? "          "
    }
    private func progressBar(_ p: Double) -> String {
        let n = 10, f = max(0, min(n, Int(round(p * Double(n)))))
        return String(repeating: "█", count: f) + String(repeating: "░", count: n - f)
    }
}

// MARK: - 系统资源行（CPU + 内存并排）

final class SysResourceRow: NSView {
    private let cpuLabel = NSTextField(labelWithString: "")
    private let memLabel = NSTextField(labelWithString: "")

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        let row = NSStackView()
        row.orientation = .horizontal; row.spacing = 12; row.alignment = .centerY
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
            heightAnchor.constraint(equalToConstant: 22),
        ])
        let f = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize - 1, weight: .regular)
        cpuLabel.font = f; memLabel.font = f
        row.addArrangedSubview(cpuLabel)
        row.addArrangedSubview(memLabel)
    }
    required init?(coder: NSCoder) { fatalError() }

    func update(cpu: String, cpuBar: Double, mem: String, memBar: Double) {
        cpuLabel.stringValue = "⌘ CPU \(bar(cpuBar)) \(cpu)"
        memLabel.stringValue = "◉ 内存 \(bar(memBar)) \(mem)"
    }

    private func bar(_ p: Double) -> String {
        let n = 6, f = max(0, min(n, Int(round(p * Double(n)))))
        return String(repeating: "█", count: f) + String(repeating: "░", count: n - f)
    }
}

// MARK: - 信息行

final class InfoRow: NSView {
    private let icon = NSTextField(labelWithString: "")
    private let name = NSTextField(labelWithString: "")
    private let val  = NSTextField(labelWithString: "")

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        let row = NSStackView()
        row.orientation = .horizontal; row.spacing = 4; row.alignment = .centerY
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 1),
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -1),
            heightAnchor.constraint(equalToConstant: 18),
        ])
        icon.font = NSFont.systemFont(ofSize: 10)
        name.font = NSFont.monospacedSystemFont(ofSize: NSFont.systemFontSize - 1, weight: .regular)
        val.font  = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize - 1, weight: .regular)
        val.alignment = .right
        val.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        [icon, name, val].forEach { row.addArrangedSubview($0) }
    }
    required init?(coder: NSCoder) { fatalError() }

    func update(icon i: String, label l: String, value v: String) {
        icon.stringValue = i; name.stringValue = l; val.stringValue = v
    }
}

// MARK: - 网速行（上传下载并排）

final class NetSpeedRow: NSView {
    private let downLabel = NSTextField(labelWithString: "")
    private let upLabel   = NSTextField(labelWithString: "")

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        let row = NSStackView()
        row.orientation = .horizontal; row.spacing = 12; row.alignment = .centerY
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 1),
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -1),
            heightAnchor.constraint(equalToConstant: 18),
        ])
        let f = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize - 1, weight: .regular)
        downLabel.font = f; upLabel.font = f
        row.addArrangedSubview(upLabel)
        row.addArrangedSubview(downLabel)
    }
    required init?(coder: NSCoder) { fatalError() }

    func update(down: String, up: String) {
        upLabel.stringValue   = "⬆ \(up)"
        downLabel.stringValue = "⬇ \(down)"
    }
}

// MARK: - 图标按钮

final class SmallIconButton: NSButton {
    func configure(symbol: String, tooltip: String, action: Selector) {
        self.action = action
        toolTip = tooltip
        isBordered = false
        bezelStyle = .regularSquare
        image = NSImage(systemSymbolName: symbol, accessibilityDescription: tooltip)
        imagePosition = .imageOnly
        imageScaling = .scaleProportionallyDown
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: 22).isActive = true
        heightAnchor.constraint(equalToConstant: 22).isActive = true
    }
}
