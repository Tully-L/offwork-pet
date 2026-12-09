import Foundation

/// 每天的摸鱼统计，落盘为 stats-YYYY-MM-DD.json。
public struct SlackStats: Codable, Equatable, Sendable {
    public var day: String
    public var sampledSeconds: Int
    public var slackSeconds: Int

    public init(day: String, sampledSeconds: Int = 0, slackSeconds: Int = 0) {
        self.day = day
        self.sampledSeconds = sampledSeconds
        self.slackSeconds = slackSeconds
    }

    public static func dayKey(_ date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    public static func fileName(for day: String) -> String { "stats-\(day).json" }

    /// 摸鱼指数（整数百分比，四舍五入），0 采样返回 0。
    public var indexPercent: Int {
        guard sampledSeconds > 0 else { return 0 }
        return Int((Double(slackSeconds) * 100 / Double(sampledSeconds)).rounded())
    }

    /// 日期变了就清零。
    public mutating func rollover(to now: Date, calendar: Calendar) {
        let key = Self.dayKey(now, calendar: calendar)
        if key != day { self = SlackStats(day: key) }
    }

    /// 记录一秒采样。
    public mutating func record(isSlacking: Bool, at now: Date, calendar: Calendar) {
        rollover(to: now, calendar: calendar)
        sampledSeconds += 1
        if isSlacking { slackSeconds += 1 }
    }
}

/// 判断当前这一秒是否在摸鱼：前台是摸鱼 App，或键鼠空闲超过阈值。
public struct SlackDetector: Sendable {
    public static let defaultBundleIds: Set<String> = [
        "com.tencent.xinWeChat", "com.tencent.qq", "com.tencent.QQMusicMac",
        "com.netease.163music", "com.xingin.discover", "com.xingin.xhs",
        "tv.danmaku.bilianime", "com.bilibili.bilibili", "tv.danmaku.bili",
        "com.bytedance.douyin.desktop", "com.ss.iphone.ugc.Aweme",
        "com.valvesoftware.steam",
    ]
    public static let defaultNames: Set<String> = [
        "微信", "wechat", "qq", "小红书", "rednote", "哔哩哔哩", "bilibili",
        "网易云音乐", "neteasemusic", "qq音乐", "qqmusic", "抖音", "douyin", "steam",
    ]

    public var bundleIds: Set<String>
    public var names: Set<String>
    public var idleThreshold: Double

    public init(bundleIds: Set<String> = SlackDetector.defaultBundleIds,
                names: Set<String> = SlackDetector.defaultNames,
                idleThreshold: Double = 180) {
        self.bundleIds = Set(bundleIds.map { $0.lowercased() })
        self.names = Set(names.map { $0.lowercased() })
        self.idleThreshold = idleThreshold
    }

    public func isSlackApp(bundleId: String?, name: String?) -> Bool {
        if let b = bundleId?.lowercased(), bundleIds.contains(b) { return true }
        if let n = name?.trimmingCharacters(in: .whitespaces).lowercased(), names.contains(n) { return true }
        return false
    }

    public func isSlacking(bundleId: String?, name: String?, idleSeconds: Double) -> Bool {
        idleSeconds > idleThreshold || isSlackApp(bundleId: bundleId, name: name)
    }
}
