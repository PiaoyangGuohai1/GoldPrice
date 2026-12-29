import Cocoa
import Foundation

// MARK: - Floating Window
class FloatingWindow: NSWindow {
    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 10, height: 10),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        self.level = .floating
        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = true
        self.isMovableByWindowBackground = true
        self.collectionBehavior = [.canJoinAllSpaces, .stationary]
    }

    func positionAtTopRight() {
        if let screen = NSScreen.main {
            let screenRect = screen.visibleFrame
            let x = screenRect.maxX - self.frame.width - 20
            let y = screenRect.maxY - self.frame.height - 20
            self.setFrameOrigin(NSPoint(x: x, y: y))
        }
    }
}

class FloatingContentView: NSView {
    private var prices = GoldPrices()
    private var priceLabels: [String: NSTextField] = [:]
    private var changeLabels: [String: NSTextField] = [:]
    private var timeLabel: NSTextField!

    override init(frame: NSRect) {
        super.init(frame: frame)
        setupUI()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }

    private func setupUI() {
        wantsLayer = true
        layer?.cornerRadius = 12
        layer?.backgroundColor = NSColor(white: 0.1, alpha: 0.85).cgColor

        let container = NSStackView()
        container.orientation = .vertical
        container.alignment = .leading
        container.spacing = 4
        container.translatesAutoresizingMaskIntoConstraints = false
        container.edgeInsets = NSEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)

        // Title - 国内金价
        let domesticTitle = createLabel("国内金价 (元/克)", size: 11, bold: true, color: .white)
        container.addArrangedSubview(domesticTitle)

        // 国内价格
        addPriceRow(to: container, key: "minsheng", name: "民生银行")
        addPriceRow(to: container, key: "icbc", name: "工商银行")
        addPriceRow(to: container, key: "zheshang", name: "浙商银行")

        // Separator
        let sep = NSBox()
        sep.boxType = .separator
        sep.translatesAutoresizingMaskIntoConstraints = false
        container.addArrangedSubview(sep)
        sep.widthAnchor.constraint(equalToConstant: 200).isActive = true

        // Title - 国际金价
        let intlTitle = createLabel("国际金价 (美元/盎司)", size: 11, bold: true, color: .white)
        container.addArrangedSubview(intlTitle)

        // 国际价格
        addPriceRow(to: container, key: "london", name: "伦敦金　")
        addPriceRow(to: container, key: "newyork", name: "纽约金　")

        // Time
        timeLabel = createLabel("--:--:--", size: 10, bold: false, color: NSColor.lightGray)
        container.addArrangedSubview(timeLabel)

        addSubview(container)
        NSLayoutConstraint.activate([
            container.topAnchor.constraint(equalTo: topAnchor),
            container.bottomAnchor.constraint(equalTo: bottomAnchor),
            container.leadingAnchor.constraint(equalTo: leadingAnchor),
            container.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])
    }

    private func createLabel(_ text: String, size: CGFloat, bold: Bool, color: NSColor) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = bold ? NSFont.boldSystemFont(ofSize: size) : NSFont.systemFont(ofSize: size)
        label.textColor = color
        label.backgroundColor = .clear
        label.isBezeled = false
        label.isEditable = false
        return label
    }

    private func addPriceRow(to stack: NSStackView, key: String, name: String) {
        let row = NSStackView()
        row.orientation = .horizontal
        row.distribution = .fill
        row.spacing = 8

        let nameLabel = createLabel(name, size: 11, bold: false, color: NSColor.lightGray)
        nameLabel.setContentHuggingPriority(.required, for: .horizontal)

        let priceLabel = createLabel("----", size: 12, bold: true, color: NSColor.systemYellow)
        priceLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        priceLabel.alignment = .right
        priceLabels[key] = priceLabel

        let changeLabel = createLabel("", size: 10, bold: false, color: NSColor.systemRed)
        changeLabel.setContentHuggingPriority(.required, for: .horizontal)
        changeLabels[key] = changeLabel

        row.addArrangedSubview(nameLabel)
        row.addArrangedSubview(priceLabel)
        row.addArrangedSubview(changeLabel)

        row.translatesAutoresizingMaskIntoConstraints = false
        row.widthAnchor.constraint(equalToConstant: 200).isActive = true

        stack.addArrangedSubview(row)
    }

    func updatePrices(_ prices: GoldPrices) {
        self.prices = prices

        updatePriceDisplay(key: "minsheng", info: prices.minsheng)
        updatePriceDisplay(key: "icbc", info: prices.icbc)
        updatePriceDisplay(key: "zheshang", info: prices.zheshang)
        updatePriceDisplay(key: "london", info: prices.london)
        updatePriceDisplay(key: "newyork", info: prices.newyork)

        if let lastUpdate = prices.lastUpdate {
            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm:ss"
            timeLabel.stringValue = "更新: " + formatter.string(from: lastUpdate)
        }
    }

    private func updatePriceDisplay(key: String, info: PriceInfo) {
        priceLabels[key]?.stringValue = info.price

        if !info.changeRate.isEmpty {
            let arrow = info.isUp ? "📈" : "📉"
            changeLabels[key]?.stringValue = "\(arrow)\(info.changeRate)"
            changeLabels[key]?.textColor = info.isUp ? NSColor.systemRed : NSColor.systemGreen  // 涨红跌绿
        } else {
            changeLabels[key]?.stringValue = ""
        }
    }
}

// MARK: - App Delegate
class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var prices = GoldPrices()
    private var refreshTimer: Timer?
    private var refreshInterval: TimeInterval = 5.0

    // 状态栏显示选项
    private var statusBarPriceKey: String = "minsheng"
    private let priceOptions: [(key: String, name: String)] = [
        ("minsheng", "民生银行"),
        ("icbc", "工商银行"),
        ("zheshang", "浙商银行"),
        ("london", "伦敦金"),
        ("newyork", "纽约金")
    ]

    // Floating window
    private var floatingWindow: FloatingWindow?
    private var floatingContentView: FloatingContentView?
    private var showFloatingWindowItem: NSMenuItem!

    // Menu items
    private var minshengItem: NSMenuItem!
    private var icbcItem: NSMenuItem!
    private var zheshangItem: NSMenuItem!
    private var londonItem: NSMenuItem!
    private var newyorkItem: NSMenuItem!
    private var lastUpdateItem: NSMenuItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        // 读取保存的状态栏显示选项
        if let saved = UserDefaults.standard.string(forKey: "statusBarPriceKey") {
            statusBarPriceKey = saved
        }

        setupStatusItem()
        setupMenu()
        setupFloatingWindow()
        startRefreshing()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.title = "金: --"
            button.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        }
    }

    private func setupMenu() {
        let menu = NSMenu()

        let titleItem = NSMenuItem(title: "金价监控", action: nil, keyEquivalent: "")
        titleItem.isEnabled = false
        menu.addItem(titleItem)
        menu.addItem(NSMenuItem.separator())

        // Floating window toggle
        showFloatingWindowItem = NSMenuItem(title: "显示悬浮窗", action: #selector(toggleFloatingWindow), keyEquivalent: "f")
        showFloatingWindowItem.target = self
        menu.addItem(showFloatingWindowItem)
        menu.addItem(NSMenuItem.separator())

        // 国内金价
        let domesticHeader = NSMenuItem(title: "── 国内金价 ──", action: nil, keyEquivalent: "")
        domesticHeader.isEnabled = false
        menu.addItem(domesticHeader)

        minshengItem = NSMenuItem(title: "民生银行: --", action: nil, keyEquivalent: "")
        minshengItem.isEnabled = false
        menu.addItem(minshengItem)

        icbcItem = NSMenuItem(title: "工商银行: --", action: nil, keyEquivalent: "")
        icbcItem.isEnabled = false
        menu.addItem(icbcItem)

        zheshangItem = NSMenuItem(title: "浙商银行: --", action: nil, keyEquivalent: "")
        zheshangItem.isEnabled = false
        menu.addItem(zheshangItem)

        menu.addItem(NSMenuItem.separator())

        // 国际金价
        let intlHeader = NSMenuItem(title: "── 国际金价 ──", action: nil, keyEquivalent: "")
        intlHeader.isEnabled = false
        menu.addItem(intlHeader)

        londonItem = NSMenuItem(title: "伦敦金: --", action: nil, keyEquivalent: "")
        londonItem.isEnabled = false
        menu.addItem(londonItem)

        newyorkItem = NSMenuItem(title: "纽约金: --", action: nil, keyEquivalent: "")
        newyorkItem.isEnabled = false
        menu.addItem(newyorkItem)

        menu.addItem(NSMenuItem.separator())

        lastUpdateItem = NSMenuItem(title: "更新时间: --", action: nil, keyEquivalent: "")
        lastUpdateItem.isEnabled = false
        menu.addItem(lastUpdateItem)

        menu.addItem(NSMenuItem.separator())

        // 状态栏显示选项
        let statusBarItem = NSMenuItem(title: "状态栏显示", action: nil, keyEquivalent: "")
        let statusBarSubmenu = NSMenu()
        for option in priceOptions {
            let item = NSMenuItem(title: option.name, action: #selector(changeStatusBarPrice(_:)), keyEquivalent: "")
            item.representedObject = option.key
            item.target = self
            if option.key == statusBarPriceKey { item.state = .on }
            statusBarSubmenu.addItem(item)
        }
        statusBarItem.submenu = statusBarSubmenu
        menu.addItem(statusBarItem)

        // Refresh interval
        let intervalItem = NSMenuItem(title: "刷新间隔", action: nil, keyEquivalent: "")
        let intervalSubmenu = NSMenu()
        for seconds in [3, 5, 10, 30, 60] {
            let item = NSMenuItem(title: "\(seconds)秒", action: #selector(changeInterval(_:)), keyEquivalent: "")
            item.tag = seconds
            item.target = self
            if TimeInterval(seconds) == refreshInterval { item.state = .on }
            intervalSubmenu.addItem(item)
        }
        intervalItem.submenu = intervalSubmenu
        menu.addItem(intervalItem)

        let refreshItem = NSMenuItem(title: "立即刷新", action: #selector(manualRefresh), keyEquivalent: "r")
        refreshItem.target = self
        menu.addItem(refreshItem)

        let updateItem = NSMenuItem(title: "检查更新", action: #selector(checkForUpdate), keyEquivalent: "u")
        updateItem.target = self
        menu.addItem(updateItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: "退出", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    private func setupFloatingWindow() {
        floatingWindow = FloatingWindow()
        floatingContentView = FloatingContentView(frame: NSRect(x: 0, y: 0, width: 224, height: 195))
        floatingWindow?.contentView = floatingContentView
        floatingWindow?.setContentSize(NSSize(width: 224, height: 195))
        floatingWindow?.positionAtTopRight()
    }

    private func startRefreshing() {
        Task { await refreshPrices() }
        refreshTimer?.invalidate()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: refreshInterval, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { await self.refreshPrices() }
        }
    }

    @MainActor
    private func refreshPrices() async {
        prices = await GoldPriceService.shared.fetchAllPrices()
        updateUI()
    }

    @MainActor
    private func updateUI() {
        // Status bar - 只显示价格，不显示涨跌
        if let button = statusItem.button {
            let info = prices.priceInfo(for: statusBarPriceKey)
            button.title = "金: \(info.price)"
        }

        // Menu items - 国内
        minshengItem.title = formatMenuItem(name: "民生银行", info: prices.minsheng, unit: "元/克")
        icbcItem.title = formatMenuItem(name: "工商银行", info: prices.icbc, unit: "元/克")
        zheshangItem.title = formatMenuItem(name: "浙商银行", info: prices.zheshang, unit: "元/克")

        // Menu items - 国际
        londonItem.title = formatMenuItem(name: "伦敦金", info: prices.london, unit: "$/oz")
        newyorkItem.title = formatMenuItem(name: "纽约金", info: prices.newyork, unit: "$/oz")

        if let lastUpdate = prices.lastUpdate {
            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm:ss"
            lastUpdateItem.title = "更新时间: \(formatter.string(from: lastUpdate))"
        }

        // Floating window
        floatingContentView?.updatePrices(prices)
    }

    private func formatMenuItem(name: String, info: PriceInfo, unit: String) -> String {
        var text = "\(name): \(info.price) \(unit)"
        if !info.changeRate.isEmpty {
            let arrow = info.isUp ? "📈" : "📉"
            text += " \(arrow)\(info.changeRate)"
        }
        return text
    }

    @objc private func toggleFloatingWindow() {
        if floatingWindow?.isVisible == true {
            floatingWindow?.orderOut(nil)
            showFloatingWindowItem.title = "显示悬浮窗"
        } else {
            floatingWindow?.orderFront(nil)
            showFloatingWindowItem.title = "隐藏悬浮窗"
        }
    }

    @MainActor @objc private func changeStatusBarPrice(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String else { return }

        // 更新选中状态
        if let submenu = sender.menu {
            for item in submenu.items { item.state = .off }
        }
        sender.state = .on

        // 保存选项
        statusBarPriceKey = key
        UserDefaults.standard.set(key, forKey: "statusBarPriceKey")

        // 更新显示
        updateUI()
    }

    @objc private func changeInterval(_ sender: NSMenuItem) {
        if let submenu = sender.menu {
            for item in submenu.items { item.state = .off }
        }
        sender.state = .on
        refreshInterval = TimeInterval(sender.tag)
        startRefreshing()
    }

    @objc private func manualRefresh() {
        Task { await refreshPrices() }
    }

    @objc private func checkForUpdate() {
        Task { await performUpdateCheck() }
    }

    @MainActor
    private func performUpdateCheck() async {
        let currentVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.6.0"
        let repoURL = "https://api.github.com/repos/PiaoyangGuohai1/GoldPrice/releases/latest"

        guard let url = URL(string: repoURL) else { return }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
               let tagName = json["tag_name"] as? String {
                let latestVersion = tagName.replacingOccurrences(of: "v", with: "")

                // 从 assets 中提取 .zip 下载地址
                var zipDownloadURL: String?
                if let assets = json["assets"] as? [[String: Any]] {
                    for asset in assets {
                        if let name = asset["name"] as? String,
                           name.hasSuffix(".zip"),
                           let browserURL = asset["browser_download_url"] as? String {
                            zipDownloadURL = browserURL
                            break
                        }
                    }
                }

                if latestVersion.compare(currentVersion, options: .numeric) == .orderedDescending {
                    let alert = NSAlert()
                    alert.messageText = "发现新版本"
                    alert.informativeText = "当前版本: v\(currentVersion)\n最新版本: v\(latestVersion)"
                    alert.alertStyle = .informational
                    alert.addButton(withTitle: "立即更新")
                    alert.addButton(withTitle: "稍后再说")

                    if alert.runModal() == .alertFirstButtonReturn {
                        if let urlString = zipDownloadURL, let downloadURL = URL(string: urlString) {
                            await performAutoUpdate(downloadURL: downloadURL, latestVersion: latestVersion)
                        } else {
                            // 没有找到 ZIP 资源，回退到打开浏览器
                            if let fallbackURL = URL(string: "https://github.com/PiaoyangGuohai1/GoldPrice/releases/latest") {
                                NSWorkspace.shared.open(fallbackURL)
                            }
                        }
                    }
                } else {
                    let alert = NSAlert()
                    alert.messageText = "已是最新版本"
                    alert.informativeText = "当前版本 v\(currentVersion) 已是最新。"
                    alert.alertStyle = .informational
                    alert.addButton(withTitle: "好")
                    alert.runModal()
                }
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "检查更新失败"
            alert.informativeText = "无法连接到服务器，请稍后再试。"
            alert.alertStyle = .warning
            alert.addButton(withTitle: "好")
            alert.runModal()
        }
    }

    @MainActor
    private func performAutoUpdate(downloadURL: URL, latestVersion: String) async {
        // 1. 显示下载进度窗口
        let progressAlert = NSAlert()
        progressAlert.messageText = "正在更新..."
        progressAlert.informativeText = "正在下载 v\(latestVersion)，请稍候..."
        progressAlert.alertStyle = .informational
        progressAlert.addButton(withTitle: "取消")

        let progressIndicator = NSProgressIndicator(frame: NSRect(x: 0, y: 0, width: 250, height: 20))
        progressIndicator.style = .bar
        progressIndicator.isIndeterminate = false
        progressIndicator.minValue = 0
        progressIndicator.maxValue = 100
        progressIndicator.doubleValue = 0
        progressAlert.accessoryView = progressIndicator

        // 在后台窗口显示进度
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 350, height: 120),
                              styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.title = "正在更新 JDGold"
        window.center()

        let containerView = NSView(frame: NSRect(x: 0, y: 0, width: 350, height: 120))

        let statusLabel = NSTextField(labelWithString: "正在下载 v\(latestVersion)...")
        statusLabel.frame = NSRect(x: 20, y: 70, width: 310, height: 20)
        statusLabel.font = NSFont.systemFont(ofSize: 13)
        containerView.addSubview(statusLabel)

        let progressBar = NSProgressIndicator(frame: NSRect(x: 20, y: 45, width: 310, height: 20))
        progressBar.style = .bar
        progressBar.isIndeterminate = false
        progressBar.minValue = 0
        progressBar.maxValue = 100
        progressBar.doubleValue = 0
        containerView.addSubview(progressBar)

        let detailLabel = NSTextField(labelWithString: "")
        detailLabel.frame = NSRect(x: 20, y: 20, width: 310, height: 16)
        detailLabel.font = NSFont.systemFont(ofSize: 11)
        detailLabel.textColor = .secondaryLabelColor
        containerView.addSubview(detailLabel)

        window.contentView = containerView
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("JDGold_update_\(UUID().uuidString)")

        do {
            // 创建临时目录
            try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

            // 2. 下载 ZIP
            let zipPath = tempDir.appendingPathComponent("JDGold.zip")

            let delegate = DownloadDelegate()
            let downloadSession = URLSession(configuration: .default, delegate: delegate, delegateQueue: nil)

            // 用 observation 更新进度
            delegate.onProgress = { progress in
                DispatchQueue.main.async {
                    progressBar.doubleValue = progress * 100
                    detailLabel.stringValue = String(format: "已下载 %.0f%%", progress * 100)
                }
            }

            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                let task = downloadSession.downloadTask(with: downloadURL) { localURL, response, error in
                    if let error = error {
                        continuation.resume(throwing: error)
                        return
                    }
                    guard let localURL = localURL else {
                        continuation.resume(throwing: NSError(domain: "JDGold", code: -1, userInfo: [NSLocalizedDescriptionKey: "下载文件为空"]))
                        return
                    }
                    do {
                        try FileManager.default.moveItem(at: localURL, to: zipPath)
                        continuation.resume()
                    } catch {
                        continuation.resume(throwing: error)
                    }
                }
                task.resume()
            }

            // 3. 解压 ZIP
            DispatchQueue.main.async {
                statusLabel.stringValue = "正在解压..."
                progressBar.isIndeterminate = true
                progressBar.startAnimation(nil)
                detailLabel.stringValue = ""
            }

            let unzipDir = tempDir.appendingPathComponent("extracted")
            try FileManager.default.createDirectory(at: unzipDir, withIntermediateDirectories: true)

            let unzipProcess = Process()
            unzipProcess.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
            unzipProcess.arguments = ["-o", zipPath.path, "-d", unzipDir.path]
            unzipProcess.standardOutput = FileHandle.nullDevice
            unzipProcess.standardError = FileHandle.nullDevice
            try unzipProcess.run()
            unzipProcess.waitUntilExit()

            guard unzipProcess.terminationStatus == 0 else {
                throw NSError(domain: "JDGold", code: -2, userInfo: [NSLocalizedDescriptionKey: "解压失败 (exit code: \(unzipProcess.terminationStatus))"])
            }

            // 4. 定位 .app
            DispatchQueue.main.async {
                statusLabel.stringValue = "正在安装更新..."
            }

            let appName = "JDGold.app"
            guard let appPath = findApp(named: appName, in: unzipDir) else {
                throw NSError(domain: "JDGold", code: -3, userInfo: [NSLocalizedDescriptionKey: "在下载包中未找到 \(appName)"])
            }

            // 5. 替换当前应用
            let currentAppPath = Bundle.main.bundlePath
            let currentAppURL = URL(fileURLWithPath: currentAppPath)
            let backupURL = tempDir.appendingPathComponent("JDGold_backup.app")

            // 备份旧版本
            try FileManager.default.moveItem(at: currentAppURL, to: backupURL)

            do {
                // 移动新版本到原位置
                try FileManager.default.moveItem(at: appPath, to: currentAppURL)
            } catch {
                // 替换失败，恢复备份
                try? FileManager.default.moveItem(at: backupURL, to: currentAppURL)
                throw NSError(domain: "JDGold", code: -4, userInfo: [NSLocalizedDescriptionKey: "替换应用失败: \(error.localizedDescription)\n已恢复旧版本。"])
            }

            // 6. 重启应用
            DispatchQueue.main.async {
                statusLabel.stringValue = "更新完成，正在重启..."
            }

            // 短暂延迟让用户看到状态
            try await Task.sleep(nanoseconds: 500_000_000)

            let script = """
            sleep 1
            open "\(currentAppPath)"
            """
            let restartProcess = Process()
            restartProcess.executableURL = URL(fileURLWithPath: "/bin/sh")
            restartProcess.arguments = ["-c", script]
            try restartProcess.run()

            // 清理临时文件（留一小段时间）
            DispatchQueue.global().asyncAfter(deadline: .now() + 2) {
                try? FileManager.default.removeItem(at: tempDir)
            }

            NSApplication.shared.terminate(nil)

        } catch {
            // 错误处理
            window.orderOut(nil)

            // 清理临时目录
            try? FileManager.default.removeItem(at: tempDir)

            let errorAlert = NSAlert()
            errorAlert.messageText = "更新失败"
            errorAlert.informativeText = "\(error.localizedDescription)\n\n是否前往手动下载？"
            errorAlert.alertStyle = .critical
            errorAlert.addButton(withTitle: "前往下载")
            errorAlert.addButton(withTitle: "取消")

            if errorAlert.runModal() == .alertFirstButtonReturn {
                if let fallbackURL = URL(string: "https://github.com/PiaoyangGuohai1/GoldPrice/releases/latest") {
                    NSWorkspace.shared.open(fallbackURL)
                }
            }
        }
    }

    /// 递归查找 .app bundle
    private func findApp(named name: String, in directory: URL) -> URL? {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(at: directory, includingPropertiesForKeys: nil) else { return nil }
        for case let fileURL as URL in enumerator {
            if fileURL.lastPathComponent == name {
                return fileURL
            }
        }
        return nil
    }

    @objc private func quit() {
        NSApplication.shared.terminate(nil)
    }
}

// MARK: - Download Delegate
class DownloadDelegate: NSObject, URLSessionDownloadDelegate {
    var onProgress: ((Double) -> Void)?

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        // Handled by completion handler in downloadTask
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        if totalBytesExpectedToWrite > 0 {
            let progress = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
            onProgress?(progress)
        }
    }
}

// MARK: - Main
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
