import Foundation
import OffworkCore

// 自写最小断言框架：CLT 环境没有 XCTest / Swift Testing。失败时退出码 1。
nonisolated(unsafe) var passed = 0
nonisolated(unsafe) var failed = 0

func check(_ cond: @autoclosure () -> Bool, _ name: String, file: String = #fileID, line: Int = #line) {
    if cond() { passed += 1 } else { failed += 1; print("FAIL [\(file):\(line)] \(name)") }
}
func checkEq<T: Equatable>(_ a: T, _ b: T, _ name: String, file: String = #fileID, line: Int = #line) {
    if a == b { passed += 1 } else { failed += 1; print("FAIL [\(file):\(line)] \(name): got \(a), want \(b)") }
}

let cal: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
    return c
}()

/// 2026-12-09 是周三；2026-12-12 周六；2026-12-13 周日
func at(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int, _ s: Int = 0) -> Date {
    cal.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi, second: s))!
}
func wed(_ h: Int, _ m: Int, _ s: Int = 0) -> Date { at(2026, 12, 9, h, m, s) }

let schedule = WorkSchedule(start: TimeOfDay(hour: 9, minute: 0), end: TimeOfDay(hour: 17, minute: 30), calendar: cal)

// MARK: 时间解析 / 配置
checkEq(TimeOfDay.parse("17:30"), TimeOfDay(hour: 17, minute: 30), "parse HH:MM")
checkEq(TimeOfDay.parse("17:29:50"), TimeOfDay(hour: 17, minute: 29, second: 50), "parse HH:MM:SS")
checkEq(TimeOfDay.parse(" 9:05 "), TimeOfDay(hour: 9, minute: 5), "parse 单位数小时+空白")
check(TimeOfDay.parse("25:00") == nil, "parse 小时越界")
check(TimeOfDay.parse("17:60") == nil, "parse 分钟越界")
check(TimeOfDay.parse("abc") == nil, "parse 非法")
check(TimeOfDay.parse("") == nil, "parse 空串")
check(TimeOfDay.parse(nil) == nil, "parse nil")
checkEq(TimeOfDay(hour: 9, minute: 5).hhmm, "09:05", "hhmm 格式")
checkEq(AppConfig.offTimeOptions, ["17:00", "17:30", "18:00", "18:30", "19:00"], "下班时间选项")
checkEq(AppConfig.offTime(from: nil), TimeOfDay(hour: 17, minute: 30), "下班时间默认 17:30")
checkEq(AppConfig.offTime(from: "18:30"), TimeOfDay(hour: 18, minute: 30), "下班时间读取 18:30")
checkEq(AppConfig.offTime(from: "坏值"), TimeOfDay(hour: 17, minute: 30), "下班时间坏值回退")
checkEq(AppConfig.startTime(from: nil), TimeOfDay(hour: 9, minute: 0), "上班时间默认 09:00")
let demo1 = AppConfig.demoSettings(environment: ["OFFWORK_DEMO": "1"])
check(demo1.enabled, "OFFWORK_DEMO=1 开启演示")
checkEq(demo1.startTime, TimeOfDay(hour: 17, minute: 25), "演示默认 17:25:00")
let demo2 = AppConfig.demoSettings(environment: ["OFFWORK_DEMO": "1", "OFFWORK_FAKE_NOW": "17:29:50"])
checkEq(demo2.startTime, TimeOfDay(hour: 17, minute: 29, second: 50), "OFFWORK_FAKE_NOW 生效")
check(!AppConfig.demoSettings(environment: [:]).enabled, "无环境变量不开演示")
check(!AppConfig.demoSettings(environment: ["OFFWORK_DEMO": "0"]).enabled, "OFFWORK_DEMO=0 不开演示")
checkEq(AppConfig.demoSettings(environment: ["OFFWORK_DEMO": "1", "OFFWORK_FAKE_NOW": "xx"]).startTime,
        TimeOfDay(hour: 17, minute: 25), "OFFWORK_FAKE_NOW 坏值回退")

// MARK: 状态判定（含边界）
checkEq(schedule.state(at: wed(10, 0)), .working, "10:00 上班中")
checkEq(schedule.state(at: wed(8, 0)), .working, "08:00 上班前也算 working")
checkEq(schedule.state(at: wed(16, 59, 59)), .working, "16:59:59 working")
checkEq(schedule.state(at: wed(17, 0, 0)), .soon, "17:00:00 进入 soon")
checkEq(schedule.state(at: wed(17, 29, 59)), .soon, "17:29:59 soon")
checkEq(schedule.state(at: wed(17, 30, 0)), .off, "17:30:00 off")
checkEq(schedule.state(at: wed(23, 0)), .off, "23:00 off")
checkEq(schedule.state(at: at(2026, 12, 12, 10, 0)), .off, "周六 off")
checkEq(schedule.state(at: at(2026, 12, 13, 17, 0)), .off, "周日 off")
check(!schedule.isWorkday(at(2026, 12, 12, 10, 0)), "周六非工作日")
check(schedule.isWorkday(wed(10, 0)), "周三工作日")
let s18 = WorkSchedule(start: TimeOfDay(hour: 9, minute: 0), end: TimeOfDay(hour: 18, minute: 0), calendar: cal)
checkEq(s18.state(at: wed(17, 29, 59)), .working, "18:00 下班时 17:29:59 working")
checkEq(s18.state(at: wed(17, 30, 0)), .soon, "18:00 下班时 17:30 soon")

// MARK: 上班时段
check(schedule.isWithinWorkHours(wed(9, 0)), "09:00 在上班时段")
check(!schedule.isWithinWorkHours(wed(8, 59, 59)), "08:59:59 不在上班时段")
check(schedule.isWithinWorkHours(wed(17, 29, 59)), "17:29:59 在上班时段")
check(!schedule.isWithinWorkHours(wed(17, 30)), "17:30 不在上班时段")
check(!schedule.isWithinWorkHours(at(2026, 12, 12, 10, 0)), "周六不在上班时段")

// MARK: 倒计时格式
checkEq(formatHMS(0), "00:00:00", "formatHMS 0")
checkEq(formatHMS(59), "00:00:59", "formatHMS 59")
checkEq(formatHMS(3661), "01:01:01", "formatHMS 3661")
checkEq(formatHMS(-5), "00:00:00", "formatHMS 负数归零")
checkEq(formatHMS(100 * 3600), "100:00:00", "formatHMS 超 99 小时")
checkEq(schedule.secondsUntilOff(wed(17, 29, 50)), 10, "17:29:50 剩 10 秒")
checkEq(schedule.headline(at: wed(17, 29, 50)), "距离下班还有 00:00:10", "倒计时文案")
checkEq(schedule.headline(at: wed(9, 0)), "距离下班还有 08:30:00", "09:00 倒计时")
checkEq(schedule.headline(at: wed(17, 30)), "下班了！快跑！", "off 大字")
checkEq(schedule.headline(at: at(2026, 12, 12, 10, 0)), "今天不上班", "周末大字")
checkEq(schedule.detailLine(at: wed(18, 35, 20)), "已下班 01:05", "已下班时长 HH:MM")
checkEq(schedule.detailLine(at: at(2026, 12, 12, 10, 0)), "今天不上班", "周末小字")
check(schedule.detailLine(at: wed(10, 0)) == nil, "上班中无额外小字")

// MARK: 摸鱼统计
var st = SlackStats(day: SlackStats.dayKey(wed(10, 0), calendar: cal))
checkEq(st.indexPercent, 0, "0 采样不除零")
st.record(isSlacking: true, at: wed(10, 0), calendar: cal)
st.record(isSlacking: false, at: wed(10, 0, 1), calendar: cal)
st.record(isSlacking: false, at: wed(10, 0, 2), calendar: cal)
checkEq(st.sampledSeconds, 3, "采样 3 秒")
checkEq(st.slackSeconds, 1, "摸鱼 1 秒")
checkEq(st.indexPercent, 33, "1/3 = 33%")
st.record(isSlacking: true, at: wed(10, 0, 3), calendar: cal)
st.record(isSlacking: true, at: wed(10, 0, 4), calendar: cal)
checkEq(st.indexPercent, 60, "3/5 = 60%")
var half = SlackStats(day: "2026-12-09", sampledSeconds: 200, slackSeconds: 1)
checkEq(half.indexPercent, 1, "0.5% 四舍五入为 1")
half = SlackStats(day: "2026-12-09", sampledSeconds: 1000, slackSeconds: 4)
checkEq(half.indexPercent, 0, "0.4% 四舍五入为 0")
checkEq(SlackStats.dayKey(wed(23, 59, 59), calendar: cal), "2026-12-09", "dayKey 格式")
// 跨天重置
st.record(isSlacking: false, at: at(2026, 12, 10, 9, 0), calendar: cal)
checkEq(st.day, "2026-12-10", "跨天换日期")
checkEq(st.sampledSeconds, 1, "跨天重置采样")
checkEq(st.slackSeconds, 0, "跨天重置摸鱼")
var st2 = SlackStats(day: "2026-12-09", sampledSeconds: 10, slackSeconds: 5)
st2.rollover(to: at(2026, 12, 10, 0, 0, 1), calendar: cal)
checkEq(st2, SlackStats(day: "2026-12-10"), "rollover 清零")
st2 = SlackStats(day: "2026-12-10", sampledSeconds: 10, slackSeconds: 5)
st2.rollover(to: at(2026, 12, 10, 12, 0), calendar: cal)
checkEq(st2.sampledSeconds, 10, "同一天 rollover 不清零")
// 编解码（落盘续算）
let data = try! JSONEncoder().encode(SlackStats(day: "2026-12-09", sampledSeconds: 7, slackSeconds: 3))
checkEq(try! JSONDecoder().decode(SlackStats.self, from: data), SlackStats(day: "2026-12-09", sampledSeconds: 7, slackSeconds: 3), "JSON 往返")
checkEq(SlackStats.fileName(for: "2026-12-09"), "stats-2026-12-09.json", "统计文件名")

// MARK: 摸鱼判定
let det = SlackDetector()
check(det.isSlackApp(bundleId: "com.tencent.xinWeChat", name: nil), "微信 bundleId")
check(det.isSlackApp(bundleId: nil, name: "微信"), "微信名字")
check(det.isSlackApp(bundleId: "x.y", name: "WeChat"), "WeChat 名字")
check(det.isSlackApp(bundleId: "com.valvesoftware.steam", name: nil), "Steam bundleId")
check(det.isSlackApp(bundleId: nil, name: "哔哩哔哩"), "哔哩哔哩")
check(det.isSlackApp(bundleId: nil, name: "小红书"), "小红书")
check(det.isSlackApp(bundleId: nil, name: "网易云音乐"), "网易云音乐")
check(det.isSlackApp(bundleId: nil, name: "抖音"), "抖音")
check(!det.isSlackApp(bundleId: "com.apple.dt.Xcode", name: "Xcode"), "Xcode 不算摸鱼")
check(!det.isSlackApp(bundleId: nil, name: nil), "无前台 App 不算")
check(!det.isSlacking(bundleId: "com.apple.Terminal", name: "Terminal", idleSeconds: 180), "空闲 180 秒不算")
check(det.isSlacking(bundleId: "com.apple.Terminal", name: "Terminal", idleSeconds: 180.5), "空闲超 180 秒算离开工位")
check(det.isSlacking(bundleId: "com.tencent.qq", name: "QQ", idleSeconds: 0), "QQ 前台算摸鱼")

// MARK: 台词
for state in [PetState.working, .soon, .off] {
    check(Quotes.lines(for: state).count >= 5, "\(state) 至少 5 句台词")
}
checkEq(Quotes.pick(for: .working, at: wed(10, 0, 0)), Quotes.pick(for: .working, at: wed(10, 0, 59)), "同一分钟同一句")
check(Quotes.pick(for: .working, at: wed(10, 0, 0)) != Quotes.pick(for: .working, at: wed(10, 1, 0)), "下一分钟换一句")
check(Quotes.lines(for: .soon).contains(Quotes.pick(for: .soon, at: wed(17, 10))), "soon 台词来自 soon 列表")

// MARK: 演示时钟
let realStart = wed(22, 0)
let clock = DemoClock(startTime: TimeOfDay(hour: 17, minute: 25), realNow: realStart, calendar: cal)
checkEq(clock.now(real: realStart), wed(17, 25), "演示起点 17:25:00")
checkEq(clock.now(real: realStart.addingTimeInterval(5)), wed(17, 30), "60 倍速：真实 5 秒 = 虚拟 5 分钟")
checkEq(schedule.state(at: clock.now(real: realStart)), .soon, "演示起点 soon")
checkEq(schedule.state(at: clock.now(real: realStart.addingTimeInterval(5))), .off, "演示 5 秒后 off")
let satClock = DemoClock(startTime: TimeOfDay(hour: 17, minute: 25), realNow: at(2026, 12, 12, 22, 0), calendar: cal)
checkEq(satClock.now(real: at(2026, 12, 12, 22, 0)), at(2026, 12, 11, 17, 25), "周末演示回退到周五")
let workClock = DemoClock(startTime: TimeOfDay(hour: 16, minute: 0), realNow: realStart, calendar: cal)
checkEq(schedule.state(at: workClock.now(real: realStart)), .working, "演示 16:00 起点 working")
let di = DemoClock.demoSlackIndex(virtualNow: wed(17, 25), calendar: cal)
check(di >= 0 && di <= 100, "演示摸鱼指数在 0-100")

// MARK: 状态切换通知判定
check(StateTransition.shouldNotify(from: .soon, to: .off), "soon→off 发通知")
check(StateTransition.shouldNotify(from: .working, to: .off), "working→off 发通知")
check(!StateTransition.shouldNotify(from: nil, to: .off), "启动即 off 不发")
check(!StateTransition.shouldNotify(from: .off, to: .off), "off→off 不发")
check(!StateTransition.shouldNotify(from: .working, to: .soon), "working→soon 不发")


// MARK: 演示模式的 soon 窗口（缩短为 3 分钟，才能从 17:25 看到 working→soon→off）
let demoSchedule = WorkSchedule(start: TimeOfDay(hour: 9, minute: 0), end: TimeOfDay(hour: 17, minute: 30),
                                soonWindow: AppConfig.demoSoonWindow, calendar: cal)
checkEq(demoSchedule.state(at: wed(17, 25)), .working, "演示 17:25 working")
checkEq(demoSchedule.state(at: wed(17, 27)), .soon, "演示 17:27 soon")
checkEq(demoSchedule.state(at: wed(17, 30)), .off, "演示 17:30 off")

// MARK: 统计落盘
let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("offwork-test-\(UUID().uuidString)")
let store = StatsStore(directory: tmpDir)
checkEq(store.load(day: "2026-12-09"), SlackStats(day: "2026-12-09"), "无文件时返回空统计")
let saved = SlackStats(day: "2026-12-09", sampledSeconds: 42, slackSeconds: 7)
check((try? store.save(saved)) != nil, "保存成功（自动建目录）")
checkEq(store.load(day: "2026-12-09"), saved, "重启后读回续算")
check(FileManager.default.fileExists(atPath: tmpDir.appendingPathComponent("stats-2026-12-09.json").path), "文件名正确")
try? "坏数据".write(to: tmpDir.appendingPathComponent("stats-2026-12-08.json"), atomically: true, encoding: .utf8)
checkEq(store.load(day: "2026-12-08"), SlackStats(day: "2026-12-08"), "坏文件回退为空统计")
try? FileManager.default.removeItem(at: tmpDir)

print("OffworkCoreTests: \(passed) passed, \(failed) failed")
exit(failed == 0 ? 0 : 1)
