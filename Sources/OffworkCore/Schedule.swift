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
    case working  // 上班中
    case soon     // 下班前 30 分钟内
    case off      // 已下班 / 不上班
}

/// 秒数格式化为 HH:MM:SS，负数按 0 处理。
public func formatHMS(_ seconds: Int) -> String {
    let s = max(0, seconds)
    return String(format: "%02d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
}

public struct WorkSchedule: Sendable {
    public var start: TimeOfDay
    public var end: TimeOfDay
    public var soonWindow: Int
    public var calendar: Calendar

    public init(start: TimeOfDay, end: TimeOfDay, soonWindow: Int = 30 * 60, calendar: Calendar = .current) {
        self.start = start
        self.end = end
        self.soonWindow = soonWindow
        self.calendar = calendar
    }

    public func isWorkday(_ now: Date) -> Bool { !calendar.isDateInWeekend(now) }

    /// 距离今天下班的秒数，已过下班时间为负。
    public func secondsUntilOff(_ now: Date) -> Int {
        Int(end.on(now, calendar: calendar).timeIntervalSince(now).rounded(.down))
    }

    public func state(at now: Date) -> PetState {
        guard isWorkday(now) else { return .off }
        let left = secondsUntilOff(now)
        if left <= 0 { return .off }
        if left <= soonWindow { return .soon }
        return .working
    }

    /// 是否在上班时段内（摸鱼指数只在这段时间采样）。
    public func isWithinWorkHours(_ now: Date) -> Bool {
        guard isWorkday(now) else { return false }
        return now >= start.on(now, calendar: calendar) && now < end.on(now, calendar: calendar)
    }

    /// 气泡大字。
    public func headline(at now: Date) -> String {
        guard isWorkday(now) else { return "今天不上班" }
        if state(at: now) == .off { return "下班了！快跑！" }
        return "距离下班还有 " + formatHMS(secondsUntilOff(now))
    }

    /// 气泡补充行：周末 / 下班后才有。
    public func detailLine(at now: Date) -> String? {
        guard isWorkday(now) else { return "今天不上班" }
        let left = secondsUntilOff(now)
        guard left <= 0 else { return nil }
        let elapsed = -left
        return String(format: "已下班 %02d:%02d", elapsed / 3600, (elapsed % 3600) / 60)
    }
}

public enum StateTransition {
    /// 只有运行中从 working/soon 切到 off 才发通知（启动时已是 off 不发）。
    public static func shouldNotify(from old: PetState?, to new: PetState) -> Bool {
        guard let old else { return false }
        return old != .off && new == .off
    }
}
