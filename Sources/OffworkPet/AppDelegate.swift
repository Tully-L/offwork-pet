import AppKit
import CoreGraphics
import OffworkCore
import UserNotifications

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let defaults = UserDefaults.standard
    private let calendar = Calendar.current
    private let detector = SlackDetector()
    private let store = StatsStore(directory: StatsStore.defaultDirectory())
    private let demoSettings = AppConfig.demoSettings(environment: ProcessInfo.processInfo.environment)
    private let tourEnabled = AppConfig.demoTourEnabled(environment: ProcessInfo.processInfo.environment)
    private var tourStart: Date?
    private var tourNotified = false

    private var panel: PetPanel!
    private var content: PetContentView!
    private var statusItem: NSStatusItem!
    private var timer: Timer?

    private var demoClock: DemoClock?
    private var stats: SlackStats!
    private var lastState: PetState?
    private var unsavedSamples = 0
    private var images: [PetState: NSImage] = [:]

    // MARK: 生命周期

    func applicationDidFinishLaunching(_ notification: Notification) {
        log("启动，演示模式=\(demoSettings.enabled) 起始=\(demoSettings.startTime) 巡游=\(tourEnabled)")
        stats = store.load(day: SlackStats.dayKey(Date(), calendar: calendar))
        loadImages()
        buildPanel()
        buildStatusItem()
        requestNotificationPermission()
        if tourEnabled { tourStart = Date() } else if demoSettings.enabled { setDemo(true) }
        tick()
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func applicationWillTerminate(_ notification: Notification) { saveStats() }

    // MARK: 构建界面

    private var petSize: PetSizeOption { PetSizeOption.from(defaults.string(forKey: AppConfig.petSizeKey)) }

    private func buildPanel() {
        content = PetContentView(layout: petSize.layout)
        panel = PetPanel(size: content.frame.size)
        panel.contentView = content
        panel.moveToBottomRight()
        applyClickThrough()
        panel.orderFrontRegardless()
        content.startBreathing()
        log("窗口已显示 frame=\(panel.frame)")
    }

    private func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "clock", accessibilityDescription: "下班倒计时")
            button.imagePosition = .imageLeading
        }
        rebuildMenu()
    }

    private func rebuildMenu() {
        let menu = NSMenu()
        let toggle = NSMenuItem(title: panel.isVisible ? "隐藏桌宠" : "显示桌宠", action: #selector(togglePet), keyEquivalent: "")
        toggle.target = self
        menu.addItem(toggle)
        menu.addItem(.separator())

        menu.addItem(timeSubmenu(title: "上班时间", options: ["08:30", "09:00", "09:30", "10:00"],
                                 current: startTime.hhmm, action: #selector(pickStart(_:))))
        menu.addItem(timeSubmenu(title: "下班时间", options: AppConfig.offTimeOptions,
                                 current: offTime.hhmm, action: #selector(pickOff(_:))))
        menu.addItem(.separator())

        let sizeItem = NSMenuItem(title: "大小：\(petSize.title)", action: nil, keyEquivalent: "")
        let sizeMenu = NSMenu()
        for opt in PetSizeOption.allCases {
            let o = NSMenuItem(title: opt.title, action: #selector(pickSize(_:)), keyEquivalent: "")
            o.target = self
            o.representedObject = opt.rawValue
            o.state = opt == petSize ? .on : .off
            sizeMenu.addItem(o)
        }
        sizeItem.submenu = sizeMenu
        menu.addItem(sizeItem)

        let lock = NSMenuItem(title: "锁定位置（鼠标点穿）", action: #selector(toggleClickThrough), keyEquivalent: "")
        lock.target = self
        lock.state = clickThrough ? .on : .off
        menu.addItem(lock)
        menu.addItem(.separator())

        let demo = NSMenuItem(title: "演示模式（60 倍速）", action: #selector(toggleDemo), keyEquivalent: "")
        demo.target = self
        demo.state = demoClock == nil ? .off : .on
        menu.addItem(demo)
        menu.addItem(.separator())

        let quit = NSMenuItem(title: "退出", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
        statusItem.menu = menu
    }

    private func timeSubmenu(title: String, options: [String], current: String, action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: "\(title)：\(current)", action: nil, keyEquivalent: "")
        let sub = NSMenu()
        for opt in options {
            let o = NSMenuItem(title: opt, action: action, keyEquivalent: "")
            o.target = self
            o.representedObject = opt
            o.state = opt == current ? .on : .off
            sub.addItem(o)
        }
        item.submenu = sub
        return item
    }

    // MARK: 菜单动作

    @objc private func togglePet() {
        if panel.isVisible { panel.orderOut(nil) } else { panel.orderFrontRegardless() }
        rebuildMenu()
    }

    @objc private func pickStart(_ sender: NSMenuItem) {
        defaults.set(sender.representedObject as? String, forKey: AppConfig.startTimeKey)
        rebuildMenu(); tick()
    }

    @objc private func pickOff(_ sender: NSMenuItem) {
        defaults.set(sender.representedObject as? String, forKey: AppConfig.offTimeKey)
        lastState = nil
        rebuildMenu(); tick()
    }

    @objc private func pickSize(_ sender: NSMenuItem) {
        defaults.set(sender.representedObject as? String, forKey: AppConfig.petSizeKey)
        content = PetContentView(layout: petSize.layout)
        panel.contentView = content
        panel.resize(to: content.frame.size)
        content.startBreathing()
        log("尺寸切换为 \(petSize.title) frame=\(panel.frame)")
        rebuildMenu(); tick()
    }

    @objc private func toggleDemo() { tourStart = nil; setDemo(demoClock == nil); tick() }

    @objc private func toggleClickThrough() {
        defaults.set(!clickThrough, forKey: AppConfig.clickThroughKey)
        applyClickThrough()
        rebuildMenu()
    }

    private var clickThrough: Bool { defaults.bool(forKey: AppConfig.clickThroughKey) }

    /// 锁定时整窗忽略鼠标（点穿到下面的窗口），解锁后可拖动。
    private func applyClickThrough() {
        panel.ignoresMouseEvents = clickThrough
        log("鼠标点穿 \(clickThrough ? "开启" : "关闭")")
    }

    @objc private func quit() { NSApp.terminate(nil) }

    private func setDemo(_ on: Bool) {
        demoClock = on ? DemoClock(startTime: demoSettings.startTime, realNow: Date(), calendar: calendar) : nil
        lastState = nil
        log("演示模式 \(on ? "开启" : "关闭")")
        rebuildMenu()
    }

    // MARK: 每秒刷新

    private var offTime: TimeOfDay { AppConfig.offTime(from: defaults.string(forKey: AppConfig.offTimeKey)) }
    private var startTime: TimeOfDay { AppConfig.startTime(from: defaults.string(forKey: AppConfig.startTimeKey)) }

    private func tick() {
        let realNow = Date()
        let schedule = AppConfig.schedule(lookup: { self.defaults.string(forKey: $0) },
                                          countdownWindow: demoClock == nil ? 30 * 60 : AppConfig.demoCountdownWindow,
                                          calendar: calendar)
        let now: Date
        let state: PetState
        let slackIndex: Int
        if let tourStart {
            let frame = DemoTour.frame(elapsed: realNow.timeIntervalSince(tourStart), realStart: tourStart, schedule: schedule)
            now = frame.virtualNow
            state = frame.state
            slackIndex = DemoClock.demoSlackIndex(virtualNow: now, calendar: calendar)
        } else {
            now = demoClock?.now(real: realNow) ?? realNow
            let front = NSWorkspace.shared.frontmostApplication
            let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
            let slackFront = detector.isSlackApp(bundleId: front?.bundleIdentifier, name: front?.localizedName)
            // 演示模式下按「人在用电脑」处理，方便看到 overtime
            state = schedule.state(at: now, idleSeconds: demoClock == nil ? idle : 0, slackAppFront: slackFront)
            if demoClock != nil {
                slackIndex = DemoClock.demoSlackIndex(virtualNow: now, calendar: calendar)
            } else {
                sample(now: now, schedule: schedule, frontBundleId: front?.bundleIdentifier,
                       frontName: front?.localizedName, idle: idle)
                slackIndex = stats.indexPercent
            }
        }

        if StateTransition.shouldNotify(from: lastState, to: state) {
            // 巡游每 32 秒进一次 offwork，只通知一次
            if tourStart == nil || !tourNotified { notifyOffwork() }
            if tourStart != nil { tourNotified = true }
        }
        if state != lastState { log("状态 \(lastState?.rawValue ?? "-") -> \(state.rawValue) @ \(now)") }
        lastState = state
        render(state: state, now: now, schedule: schedule, slackIndex: slackIndex)
    }

    private func sample(now: Date, schedule: WorkSchedule, frontBundleId: String?, frontName: String?, idle: Double) {
        let oldDay = stats.day
        if SlackStats.dayKey(now, calendar: calendar) != oldDay {
            saveStats()
            stats = store.load(day: SlackStats.dayKey(now, calendar: calendar))
        }
        guard schedule.isWithinWorkHours(now) else { return }
        let slacking = detector.isSlacking(bundleId: frontBundleId, name: frontName, idleSeconds: idle)
        stats.record(isSlacking: slacking, at: now, calendar: calendar)
        unsavedSamples += 1
        if unsavedSamples >= 10 { saveStats() }
    }

    private func render(state: PetState, now: Date, schedule: WorkSchedule, slackIndex: Int) {
        let bubble = content.bubble
        let headline = schedule.headline(for: state, at: now)
        bubble.headline.stringValue = headline
        let detail = schedule.detailLine(for: state, at: now)
        bubble.detail.stringValue = detail ?? ""
        bubble.detail.isHidden = detail == nil || detail == headline
        bubble.slack.stringValue = "今日摸鱼指数 \(slackIndex)%"
        bubble.quote.stringValue = Quotes.pick(for: state, at: now, minutesLeft: schedule.minutesUntilOff(now))
        if content.imageView.image !== images[state] { content.setPetImage(images[state]) }
        let showCountdown = schedule.isWorkday(now) && state != .offwork && state != .overtime
        statusItem.button?.title = showCountdown ? " " + formatHMS(schedule.secondsUntilOff(now)) : ""
    }

    // MARK: 资源、统计、通知

    private func loadImages() {
        for state in PetState.allCases {
            let name = state.imageName
            if let url = Bundle.main.url(forResource: name, withExtension: "png"), let img = NSImage(contentsOf: url) {
                images[state] = img
                continue
            }
            let fallback = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .appendingPathComponent("Resources/\(name).png")
            if let img = NSImage(contentsOf: fallback) {
                images[state] = img
            } else {
                log("缺少图片 \(name).png")
            }
        }
        log("已加载图片 \(images.count)/\(PetState.allCases.count)")
    }

    private func saveStats() {
        guard let stats else { return }
        do { try store.save(stats); unsavedSamples = 0 } catch { log("保存统计失败：\(error)") }
    }

    private var notificationsAvailable: Bool { Bundle.main.bundleIdentifier != nil }

    private func requestNotificationPermission() {
        guard notificationsAvailable else { log("非 .app 运行，跳过通知"); return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func notifyOffwork() {
        log("到点下班，发送通知")
        guard notificationsAvailable else { return }
        let c = UNMutableNotificationContent()
        c.title = "下班了！快跑！"
        c.body = Quotes.pick(for: .offwork, at: Date())
        c.sound = .default
        let req = UNNotificationRequest(identifier: "offwork-\(UUID().uuidString)", content: c, trigger: nil)
        UNUserNotificationCenter.current().add(req) { _ in }
    }

    private func log(_ msg: String) {
        FileHandle.standardError.write(Data("[OffworkPet] \(msg)\n".utf8))
    }
}
