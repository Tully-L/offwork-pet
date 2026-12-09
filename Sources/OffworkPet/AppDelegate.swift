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
        log("启动，演示模式=\(demoSettings.enabled) 起始=\(demoSettings.startTime)")
        stats = store.load(day: SlackStats.dayKey(Date(), calendar: calendar))
        loadImages()
        buildPanel()
        buildStatusItem()
        requestNotificationPermission()
        if demoSettings.enabled { setDemo(true) }
        tick()
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func applicationWillTerminate(_ notification: Notification) { saveStats() }

    // MARK: 构建界面

    private func buildPanel() {
        let size = PetContentView.totalSize
        panel = PetPanel(size: size)
        content = PetContentView(frame: NSRect(origin: .zero, size: size))
        panel.contentView = content
        panel.moveToBottomRight()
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

    @objc private func toggleDemo() { setDemo(demoClock == nil); tick() }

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
        let now = demoClock?.now(real: realNow) ?? realNow
        let schedule = WorkSchedule(start: startTime, end: offTime,
                                    soonWindow: demoClock == nil ? 30 * 60 : AppConfig.demoSoonWindow,
                                    calendar: calendar)
        let state = schedule.state(at: now)

        if StateTransition.shouldNotify(from: lastState, to: state) { notifyOffwork() }
        if state != lastState { log("状态 \(lastState?.rawValue ?? "-") -> \(state.rawValue) @ \(now)") }
        lastState = state

        let slackIndex: Int
        if demoClock != nil {
            slackIndex = DemoClock.demoSlackIndex(virtualNow: now, calendar: calendar)
        } else {
            sample(now: now, schedule: schedule)
            slackIndex = stats.indexPercent
        }
        render(state: state, now: now, schedule: schedule, slackIndex: slackIndex)
    }

    private func sample(now: Date, schedule: WorkSchedule) {
        let oldDay = stats.day
        if SlackStats.dayKey(now, calendar: calendar) != oldDay {
            saveStats()
            stats = store.load(day: SlackStats.dayKey(now, calendar: calendar))
        }
        guard schedule.isWithinWorkHours(now) else { return }
        let front = NSWorkspace.shared.frontmostApplication
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
        let slacking = detector.isSlacking(bundleId: front?.bundleIdentifier, name: front?.localizedName, idleSeconds: idle)
        stats.record(isSlacking: slacking, at: now, calendar: calendar)
        unsavedSamples += 1
        if unsavedSamples >= 10 { saveStats() }
    }

    private func render(state: PetState, now: Date, schedule: WorkSchedule, slackIndex: Int) {
        let bubble = content.bubble
        let headline = schedule.headline(at: now)
        bubble.headline.stringValue = headline
        let detail = schedule.detailLine(at: now)
        bubble.detail.stringValue = detail ?? ""
        bubble.detail.isHidden = detail == nil || detail == headline
        bubble.slack.stringValue = "今日摸鱼指数 \(slackIndex)%"
        bubble.quote.stringValue = Quotes.pick(for: state, at: now)
        if content.imageView.image !== images[state] { content.imageView.image = images[state] }
        statusItem.button?.title = state == .off ? "" : " " + formatHMS(schedule.secondsUntilOff(now))
    }

    // MARK: 资源、统计、通知

    private func loadImages() {
        for state in PetState.allCases {
            let name = "pet_\(state.rawValue)"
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
        log("已加载图片 \(images.count)/3")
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
        c.body = Quotes.pick(for: .off, at: Date())
        c.sound = .default
        let req = UNNotificationRequest(identifier: "offwork-\(UUID().uuidString)", content: c, trigger: nil)
        UNUserNotificationCenter.current().add(req) { _ in }
    }

    private func log(_ msg: String) {
        FileHandle.standardError.write(Data("[OffworkPet] \(msg)\n".utf8))
    }
}
