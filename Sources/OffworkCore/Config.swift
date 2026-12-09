import Foundation

public struct DemoSettings: Equatable, Sendable {
    public var enabled: Bool
    public var startTime: TimeOfDay
}

public enum AppConfig {
    public static let offTimeKey = "offTime"
    public static let startTimeKey = "startTime"
    public static let offTimeOptions = ["17:00", "17:30", "18:00", "18:30", "19:00"]
    public static let defaultOffTime = TimeOfDay(hour: 17, minute: 30)
    public static let defaultStartTime = TimeOfDay(hour: 9, minute: 0)
    public static let defaultDemoStart = TimeOfDay(hour: 17, minute: 25)

    public static func offTime(from stored: String?) -> TimeOfDay {
        TimeOfDay.parse(stored) ?? defaultOffTime
    }

    public static func startTime(from stored: String?) -> TimeOfDay {
        TimeOfDay.parse(stored) ?? defaultStartTime
    }

    /// OFFWORK_DEMO=1 开启演示；OFFWORK_FAKE_NOW=HH:MM[:SS] 指定虚拟起始时间。
    public static func demoSettings(environment env: [String: String]) -> DemoSettings {
        let flag = env["OFFWORK_DEMO"]?.lowercased()
        let enabled = flag == "1" || flag == "true" || flag == "yes"
        return DemoSettings(enabled: enabled, startTime: TimeOfDay.parse(env["OFFWORK_FAKE_NOW"]) ?? defaultDemoStart)
    }
}

/// 演示时钟：虚拟时间按倍速走，周末自动回退到最近的工作日。
public struct DemoClock: Sendable {
    public let virtualStart: Date
    public let realStart: Date
    public let speed: Double

    public init(startTime: TimeOfDay, realNow: Date, speed: Double = 60, calendar: Calendar) {
        var day = realNow
        while calendar.isDateInWeekend(day) {
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        }
        self.virtualStart = startTime.on(day, calendar: calendar)
        self.realStart = realNow
        self.speed = speed
    }

    public func now(real: Date) -> Date {
        virtualStart.addingTimeInterval(real.timeIntervalSince(realStart) * speed)
    }

    /// 演示用摸鱼指数：在 38%~45% 之间随虚拟分钟缓慢变化。
    public static func demoSlackIndex(virtualNow: Date, calendar: Calendar) -> Int {
        38 + calendar.component(.minute, from: virtualNow) % 8
    }
}
