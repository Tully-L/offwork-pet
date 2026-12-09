import Foundation

/// 摸鱼统计的落盘：<directory>/stats-YYYY-MM-DD.json。
public struct StatsStore: Sendable {
    public let directory: URL

    public init(directory: URL) { self.directory = directory }

    /// 默认目录 ~/Library/Application Support/OffworkPet
    public static func defaultDirectory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("OffworkPet", isDirectory: true)
    }

    public func url(for day: String) -> URL {
        directory.appendingPathComponent(SlackStats.fileName(for: day))
    }

    /// 读不到或解析失败都返回当天的空统计。
    public func load(day: String) -> SlackStats {
        guard let data = try? Data(contentsOf: url(for: day)),
              let stats = try? JSONDecoder().decode(SlackStats.self, from: data),
              stats.day == day else { return SlackStats(day: day) }
        return stats
    }

    public func save(_ stats: SlackStats) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try enc.encode(stats).write(to: url(for: stats.day), options: .atomic)
    }
}
