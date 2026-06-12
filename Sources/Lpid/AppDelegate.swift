import AppKit

// MARK: - 用户设置

struct AppSettings {
    private static let d = UserDefaults.standard

    static var showNetSpeed: Bool {
        get { d.object(forKey: "showNetSpeed") as? Bool ?? true }
        set { d.set(newValue, forKey: "showNetSpeed") }
    }
    static var showCPU: Bool {
        get { d.object(forKey: "showCPU") as? Bool ?? true }
        set { d.set(newValue, forKey: "showCPU") }
    }
    static var showDisk: Bool {
        get { d.object(forKey: "showDisk") as? Bool ?? false }
        set { d.set(newValue, forKey: "showDisk") }
    }
}

// MARK: - AppDelegate

final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {

    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var popoverController: PanelController!
    private var refreshTimer: Timer?

    let portMonitor = PortMonitor()
    let systemMonitor = SystemMonitor()

    // MARK: - Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSLog("[Lpid] launch")

        // 构建 Popover
        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = false
        popover.delegate = self

        popoverController = PanelController()
        popoverController.appDelegate = self
        popover.contentViewController = popoverController

        // 设置 contentSize
        _ = popoverController.view  // force loadView
        popoverController.refreshContent()
        popoverController.view.layoutSubtreeIfNeeded()
        let fit = popoverController.view.fittingSize
        let w = max(fit.width, 380)
        let h = max(fit.height, 360)
        popover.contentSize = NSSize(width: w, height: h)
        NSLog("[Lpid] popover ready, contentSize=\(w)x\(h)")

        // 构建状态栏
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = makeStatusBarIcon()
            button.imagePosition = .imageLeading
            button.font = NSFont.monospacedDigitSystemFont(
                ofSize: NSFont.smallSystemFontSize, weight: .medium)
            button.toolTip = "Lpid — 端口与系统监控"

            // 直接设置 target/action，不设 sendAction(on:)
            button.target = self
            button.action = #selector(statusBarClicked(_:))

            NSLog("[Lpid] statusItem ready, frame=\(NSStringFromRect(button.frame))")
        }

        refreshData()
        updateStatusBarTitle()

        refreshTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.refreshData()
            self.updateStatusBarTitle()
            self.popoverController.refreshContent()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        refreshTimer?.invalidate()
        popover.close()
    }

    // MARK: - 状态栏点击

    @objc private func statusBarClicked(_ sender: Any?) {
        NSLog("[Lpid] statusBarClicked CALLED, isShown=\(popover.isShown)")

        if popover.isShown {
            popover.close()
        } else {
            guard let button = statusItem.button else {
                NSLog("[Lpid] ERROR: no button")
                return
            }
            // 刷新数据
            refreshData()
            popoverController.refreshContent()
            popoverController.view.layoutSubtreeIfNeeded()
            let fit = popoverController.view.fittingSize
            popover.contentSize = NSSize(width: max(fit.width, 380), height: max(fit.height, 360))

            // 关键：先 activate app
            NSApp.activate(ignoringOtherApps: true)
            NSLog("[Lpid] activate done")

            // 显示 popover
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSLog("[Lpid] popover.show called, isShown=\(popover.isShown)")
        }
    }

    // MARK: - NSPopoverDelegate

    func popoverDidClose(_ notification: Notification) {
        NSLog("[Lpid] popoverDidClose")
    }

    func popoverDidShow(_ notification: Notification) {
        NSLog("[Lpid] popoverDidShow")
    }

    // MARK: - Data

    private func refreshData() {
        portMonitor.refresh()
        systemMonitor.refresh()
    }

    func fullRefresh() {
        refreshData()
        updateStatusBarTitle()
    }

    // MARK: - 状态栏文字

    func updateStatusBarTitle() {
        guard let button = statusItem.button else { return }
        let s = systemMonitor
        var parts: [String] = []

        if AppSettings.showNetSpeed {
            parts.append("↑\(compactSpeed(s.netUp)) ↓\(compactSpeed(s.netDown))")
        }
        if AppSettings.showCPU {
            parts.append("CPU \(s.cpuUsage)%")
        }
        if AppSettings.showDisk {
            parts.append("💾 \(s.diskFree.replacingOccurrences(of: " ", with: ""))")
        }

        button.title = parts.joined(separator: "  ·  ")
    }

    private func compactSpeed(_ raw: String) -> String {
        raw.replacingOccurrences(of: "B/s", with: "")
    }

    // MARK: - 状态栏图标

    private func makeStatusBarIcon() -> NSImage {
        let w: CGFloat = 22, h: CGFloat = 18
        let image = NSImage(size: NSSize(width: w, height: h))
        image.lockFocus()

        let cx = w / 2, cy = h / 2, r: CGFloat = 2.2, dy: CGFloat = 4.5
        let nodes: [(CGFloat, CGFloat)] = [
            (cx - 5.5, cy + dy),
            (cx + 5.5, cy + dy),
            (cx,       cy - dy),
        ]

        let line = NSBezierPath()
        line.lineWidth = 1.0
        line.move(to: NSPoint(x: nodes[0].0, y: nodes[0].1))
        line.line(to: NSPoint(x: nodes[1].0, y: nodes[1].1))
        line.line(to: NSPoint(x: nodes[2].0, y: nodes[2].1))
        line.close()
        NSColor.black.withAlphaComponent(0.85).setStroke()
        line.stroke()

        for node in nodes {
            let dot = NSBezierPath(ovalIn: NSRect(
                x: node.0 - r, y: node.1 - r, width: r * 2, height: r * 2))
            NSColor.black.setFill()
            dot.fill()
        }

        image.unlockFocus()
        image.isTemplate = true
        return image
    }
}
