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
    public static let lunchStartKey = "lunchStart"
    public static let lunchEndKey = "lunchEnd"
    public static let sleepyEndKey = "sleepyEnd"
    public static let clickThroughKey = "clickThrough"
    public static let petSizeKey = "petSize"
    public static let defaultLunchStart = TimeOfDay(hour: 11, minute: 30)
    public static let defaultLunchEnd = TimeOfDay(hour: 13, minute: 30)
    public static let defaultSleepyEnd = TimeOfDay(hour: 16, minute: 0)

    /// 从键值存储（UserDefaults）拼出作息表，缺失或坏值用默认。
    public static func schedule(lookup: (String) -> String?, countdownWindow: Int = 30 * 60,
                                calendar: Calendar) -> WorkSchedule {
        WorkSchedule(start: TimeOfDay.parse(lookup(startTimeKey)) ?? defaultStartTime,
                     end: TimeOfDay.parse(lookup(offTimeKey)) ?? defaultOffTime,
                     lunchStart: TimeOfDay.parse(lookup(lunchStartKey)) ?? defaultLunchStart,
                     lunchEnd: TimeOfDay.parse(lookup(lunchEndKey)) ?? defaultLunchEnd,
                     sleepyEnd: TimeOfDay.parse(lookup(sleepyEndKey)) ?? defaultSleepyEnd,
                     countdownWindow: countdownWindow,
                     calendar: calendar)
    }

    private static func isOn(_ raw: String?) -> Bool {
        let flag = raw?.lowercased()
        return flag == "1" || flag == "true" || flag == "yes"
    }

    /// OFFWORK_DEMO_TOUR=1：每 4 秒切一个状态，录视频用。
    public static func demoTourEnabled(environment env: [String: String]) -> Bool {
        isOn(env["OFFWORK_DEMO_TOUR"])
    }

    public static func offTime(from stored: String?) -> TimeOfDay {
        TimeOfDay.parse(stored) ?? defaultOffTime
    }

    public static func startTime(from stored: String?) -> TimeOfDay {
        TimeOfDay.parse(stored) ?? defaultStartTime
    }

    /// OFFWORK_DEMO=1 开启演示；OFFWORK_FAKE_NOW=HH:MM[:SS] 指定虚拟起始时间。
    public static func demoSettings(environment env: [String: String]) -> DemoSettings {
        DemoSettings(enabled: isOn(env["OFFWORK_DEMO"]), startTime: TimeOfDay.parse(env["OFFWORK_FAKE_NOW"]) ?? defaultDemoStart)
    }
}

/// 演示时钟：虚拟时间按倍速走，周末自动回退到最近的工作日。
public struct DemoClock: Sendable {
    public let virtualStart: Date
    public let realStart: Date
    public let speed: Double

    public init(startTime: TimeOfDay, realNow: Date, speed: Double = 60, calendar: Calendar) {
        self.virtualStart = startTime.on(Self.workday(near: realNow, calendar: calendar), calendar: calendar)
        self.realStart = realNow
        self.speed = speed
    }

    /// 周末回退到最近的工作日（周五）。
    public static func workday(near date: Date, calendar: Calendar) -> Date {
        var day = date
        while calendar.isDateInWeekend(day) {
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        }
        return day
    }

    public func now(real: Date) -> Date {
        virtualStart.addingTimeInterval(real.timeIntervalSince(realStart) * speed)
    }

    /// 演示用摸鱼指数：在 38%~45% 之间随虚拟分钟缓慢变化。
    public static func demoSlackIndex(virtualNow: Date, calendar: Calendar) -> Int {
        38 + calendar.component(.minute, from: virtualNow) % 8
    }
}

extension AppConfig {
    /// 演示模式把倒计时窗口缩到 3 分钟，60 倍速下几秒内就能看到 revive → countdown → offwork。
    public static let demoCountdownWindow = 3 * 60
}

/// 演示巡游：按固定顺序每 4 秒切一个状态，虚拟时间取该状态的典型时刻并随真实时间走。
public enum DemoTour {
    public static let order: [PetState] = [.morning, .lunch, .sleepy, .revive, .slacking, .countdown, .offwork, .overtime]
    public static let stepSeconds: Double = 4

    public struct Frame: Sendable {
        public var state: PetState
        public var virtualNow: Date
    }

    /// 该状态在作息表里的典型时刻（距 0 点秒数）。
    public static func typicalSecond(for state: PetState, schedule: WorkSchedule) -> Int {
        let b = schedule.boundaries
        switch state {
        case .morning: return (b.start + b.lunchStart) / 2
        case .slacking: return b.start + (b.lunchStart - b.start) * 3 / 4
        case .lunch: return (b.lunchStart + b.lunchEnd) / 2
        case .sleepy: return (b.lunchEnd + b.sleepyEnd) / 2
        case .revive: return (b.sleepyEnd + b.countdownStart) / 2
        case .countdown: return max(b.countdownStart, b.end - 18 * 60)
        case .offwork: return b.end + 5 * 60
        case .overtime: return b.end + schedule.offworkGrace + 95 * 60
        }
    }

    public static func frame(elapsed: Double, realStart: Date, schedule: WorkSchedule) -> Frame {
        let e = max(0, elapsed)
        let step = Int((e / stepSeconds).rounded(.down))
        let state = order[step % order.count]
        let offset = e - Double(step) * stepSeconds
        let day = schedule.calendar.startOfDay(for: DemoClock.workday(near: realStart, calendar: schedule.calendar))
        let base = day.addingTimeInterval(Double(typicalSecond(for: state, schedule: schedule)))
        return Frame(state: state, virtualNow: base.addingTimeInterval(offset))
    }
}
