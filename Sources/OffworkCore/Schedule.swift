import Foundation

/// 一天中的某个时刻（不含日期）。
public struct TimeOfDay: Equatable, Codable, Sendable, CustomStringConvertible {
    public var hour: Int
    public var minute: Int
    public var second: Int

    public init(hour: Int, minute: Int, second: Int = 0) {
        self.hour = hour
        self.minute = minute
        self.second = second
    }

    /// 解析 "HH:MM" 或 "HH:MM:SS"，非法返回 nil。
    public static func parse(_ raw: String?) -> TimeOfDay? {
        guard let raw = raw?.trimmingCharacters(in: .whitespaces), !raw.isEmpty else { return nil }
        let parts = raw.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2 || parts.count == 3 else { return nil }
        let nums = parts.map { Int($0) }
        guard nums.allSatisfy({ $0 != nil }) else { return nil }
        let h = nums[0]!, m = nums[1]!, s = parts.count == 3 ? nums[2]! : 0
        guard (0..<24).contains(h), (0..<60).contains(m), (0..<60).contains(s) else { return nil }
        return TimeOfDay(hour: h, minute: m, second: s)
    }

    public var secondsFromMidnight: Int { hour * 3600 + minute * 60 + second }
    public var hhmm: String { String(format: "%02d:%02d", hour, minute) }
    public var description: String { String(format: "%02d:%02d:%02d", hour, minute, second) }

    /// 把该时刻落到 `date` 所在那一天。
    public func on(_ date: Date, calendar: Calendar) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: second, of: date) ?? date
    }
}

public enum PetState: String, Sendable, CaseIterable {
    case morning    // 上班 ~ 午饭
    case lunch      // 午饭
    case sleepy     // 午饭后犯困
    case revive     // 回光返照，到下班前 countdownWindow
    case countdown  // 下班前倒计时
    case offwork    // 下班后 15 分钟内 / 下班后电脑空闲 / 周末
    case overtime   // 下班超过 15 分钟还在用电脑
    case slacking   // 上班时段前台是摸鱼 App（彩蛋）

    /// 资源文件名（不含 .png）。
    public var imageName: String { "pet_\(rawValue)" }
}

/// 秒数格式化为 HH:MM:SS，负数按 0 处理。
public func formatHMS(_ seconds: Int) -> String {
    let s = max(0, seconds)
    return String(format: "%02d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
}

/// 一天内各状态的分界点（距当天 0 点的秒数），保证单调不减。
public struct DayBoundaries: Equatable, Sendable {
    public var start: Int
    public var lunchStart: Int
    public var lunchEnd: Int
    public var sleepyEnd: Int
    public var countdownStart: Int
    public var end: Int
}

public struct WorkSchedule: Sendable {
    public var start: TimeOfDay
    public var end: TimeOfDay
    public var lunchStart: TimeOfDay
    public var lunchEnd: TimeOfDay
    public var sleepyEnd: TimeOfDay
    public var countdownWindow: Int
    /// 下班后这段时间内一律 offwork（不判加班）。
    public var offworkGrace: Int
    /// 键鼠空闲少于这个秒数算「还在用电脑」。
    public var activeThreshold: Double
    public var calendar: Calendar

    public init(start: TimeOfDay, end: TimeOfDay,
                lunchStart: TimeOfDay = AppConfig.defaultLunchStart,
                lunchEnd: TimeOfDay = AppConfig.defaultLunchEnd,
                sleepyEnd: TimeOfDay = AppConfig.defaultSleepyEnd,
                countdownWindow: Int = 30 * 60,
                offworkGrace: Int = 15 * 60,
                activeThreshold: Double = 180,
                calendar: Calendar = .current) {
        self.start = start
        self.end = end
        self.lunchStart = lunchStart
        self.lunchEnd = lunchEnd
        self.sleepyEnd = sleepyEnd
        self.countdownWindow = countdownWindow
        self.offworkGrace = offworkGrace
        self.activeThreshold = activeThreshold
        self.calendar = calendar
    }

    public func isWorkday(_ now: Date) -> Bool { !calendar.isDateInWeekend(now) }

    /// 配置重叠或倒挂时按时间顺序截断：下班不早于上班，倒计时窗口优先，
    /// 午饭/犯困分界夹在 [上班, 倒计时开始] 内且依次不早于前一个。
    public var boundaries: DayBoundaries {
        func clamp(_ v: Int, _ lo: Int, _ hi: Int) -> Int { min(max(v, lo), hi) }
        let s = start.secondsFromMidnight
        let e = max(end.secondsFromMidnight, s)
        let cs = max(s, e - countdownWindow)
        let ls = clamp(lunchStart.secondsFromMidnight, s, cs)
        let le = clamp(lunchEnd.secondsFromMidnight, ls, cs)
        let se = clamp(sleepyEnd.secondsFromMidnight, le, cs)
        return DayBoundaries(start: s, lunchStart: ls, lunchEnd: le, sleepyEnd: se, countdownStart: cs, end: e)
    }

    private func secondsOfDay(_ now: Date) -> Int {
        Int(now.timeIntervalSince(calendar.startOfDay(for: now)).rounded(.down))
    }

    /// 距离今天下班的秒数，已过下班时间为负。
    public func secondsUntilOff(_ now: Date) -> Int {
        Int(end.on(now, calendar: calendar).timeIntervalSince(now).rounded(.down))
    }

    /// 剩余分钟（向上取整），已下班为 0。
    public func minutesUntilOff(_ now: Date) -> Int {
        let s = secondsUntilOff(now)
        return s <= 0 ? 0 : (s + 59) / 60
    }

    /// - Parameters:
    ///   - idleSeconds: 键鼠空闲秒数，不传按「没人在用」。
    ///   - slackAppFront: 前台是否摸鱼 App。
    public func state(at now: Date, idleSeconds: Double = .infinity, slackAppFront: Bool = false) -> PetState {
        guard isWorkday(now) else { return .offwork }
        let b = boundaries
        let t = secondsOfDay(now)
        let base: PetState
        if t < b.lunchStart { base = .morning }
        else if t < b.lunchEnd { base = .lunch }
        else if t < b.sleepyEnd { base = .sleepy }
        else if t < b.countdownStart { base = .revive }
        else if t < b.end { base = .countdown }
        else if t - b.end < offworkGrace { base = .offwork }
        else { base = idleSeconds < activeThreshold ? .overtime : .offwork }
        if slackAppFront, t >= b.start, t < b.end { return .slacking }
        return base
    }

    /// 是否在上班时段内（摸鱼指数只在这段时间采样；午饭时间离开电脑不算摸鱼）。
    public func isWithinWorkHours(_ now: Date) -> Bool {
        guard isWorkday(now) else { return false }
        let b = boundaries
        let t = secondsOfDay(now)
        return t >= b.start && t < b.end && !(t >= b.lunchStart && t < b.lunchEnd)
    }

    /// 气泡大字。
    public func headline(for state: PetState, at now: Date) -> String {
        guard isWorkday(now) else { return "今天不上班" }
        switch state {
        case .offwork: return "下班了！快跑！"
        case .overtime: return "已加班 " + formatHMS(-secondsUntilOff(now))
        default: return "距离下班还有 " + formatHMS(secondsUntilOff(now))
        }
    }

    /// 气泡补充行：只有工作日 offwork 时显示已下班时长。
    public func detailLine(for state: PetState, at now: Date) -> String? {
        guard isWorkday(now), state == .offwork else { return nil }
        let elapsed = max(0, -secondsUntilOff(now))
        return String(format: "已下班 %02d:%02d", elapsed / 3600, (elapsed % 3600) / 60)
    }
}

public enum StateTransition {
    /// 只在运行中从上班类状态进入 offwork 时发通知（启动即 offwork、加班后离开都不发）。
    public static func shouldNotify(from old: PetState?, to new: PetState) -> Bool {
        guard let old, new == .offwork else { return false }
        return old != .offwork && old != .overtime
    }
}

/// 图片按实际宽高比缩放进最大框。
public struct FitSize: Equatable, Sendable {
    public var width: Double
    public var height: Double
    public init(width: Double, height: Double) { self.width = width; self.height = height }
}

public func fitSize(width: Double, height: Double, maxWidth: Double, maxHeight: Double) -> FitSize {
    guard width > 0, height > 0 else { return FitSize(width: 0, height: 0) }
    let scale = min(maxWidth / width, maxHeight / height)
    return FitSize(width: width * scale, height: height * scale)
}
