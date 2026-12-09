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

// MARK: 7 个时间状态（默认 09:00 上班、11:30 午饭、13:30 午饭结束、16:00 犯困结束、17:30 下班）
checkEq(schedule.state(at: wed(8, 0)), .morning, "08:00 上班前算 morning")
checkEq(schedule.state(at: wed(9, 0)), .morning, "09:00 morning")
checkEq(schedule.state(at: wed(11, 29, 59)), .morning, "11:29:59 morning")
checkEq(schedule.state(at: wed(11, 30)), .lunch, "11:30 lunch")
checkEq(schedule.state(at: wed(13, 29, 59)), .lunch, "13:29:59 lunch")
checkEq(schedule.state(at: wed(13, 30)), .sleepy, "13:30 sleepy")
checkEq(schedule.state(at: wed(15, 59, 59)), .sleepy, "15:59:59 sleepy")
checkEq(schedule.state(at: wed(16, 0)), .revive, "16:00 revive")
checkEq(schedule.state(at: wed(16, 59, 59)), .revive, "16:59:59 revive")
checkEq(schedule.state(at: wed(17, 0)), .countdown, "17:00 countdown")
checkEq(schedule.state(at: wed(17, 29, 59)), .countdown, "17:29:59 countdown")
checkEq(schedule.state(at: wed(17, 30)), .offwork, "17:30 offwork")
checkEq(schedule.state(at: wed(17, 44, 59), idleSeconds: 0), .offwork, "下班 15 分钟内在用电脑仍是 offwork")
checkEq(schedule.state(at: wed(17, 45), idleSeconds: 0), .overtime, "下班满 15 分钟还在操作 overtime")
checkEq(schedule.state(at: wed(20, 0), idleSeconds: 179), .overtime, "3 分钟内有操作 overtime")
checkEq(schedule.state(at: wed(20, 0), idleSeconds: 180), .offwork, "空闲满 3 分钟 offwork")
checkEq(schedule.state(at: wed(20, 0)), .offwork, "不给空闲时长默认 offwork")
checkEq(schedule.state(at: at(2026, 12, 12, 10, 0)), .offwork, "周六 offwork")
checkEq(schedule.state(at: at(2026, 12, 13, 21, 0), idleSeconds: 0), .offwork, "周日晚上用电脑也不算加班")
check(!schedule.isWorkday(at(2026, 12, 12, 10, 0)), "周六非工作日")
check(schedule.isWorkday(wed(10, 0)), "周三工作日")
checkEq(PetState.allCases.count, 8, "共 8 个状态")
checkEq(PetState.allCases.map(\.imageName), ["pet_morning", "pet_lunch", "pet_sleepy", "pet_revive", "pet_countdown",
                                             "pet_offwork", "pet_overtime", "pet_slacking"], "图片文件名")

// MARK: 摸鱼状态优先级
checkEq(schedule.state(at: wed(10, 0), slackAppFront: true), .slacking, "上午摸鱼 slacking")
checkEq(schedule.state(at: wed(12, 0), slackAppFront: true), .slacking, "午饭时间开微信也算 slacking")
checkEq(schedule.state(at: wed(17, 10), slackAppFront: true), .slacking, "countdown 被摸鱼覆盖")
checkEq(schedule.state(at: wed(17, 35), idleSeconds: 0, slackAppFront: true), .offwork, "摸鱼不覆盖 offwork")
checkEq(schedule.state(at: wed(19, 0), idleSeconds: 0, slackAppFront: true), .overtime, "摸鱼不覆盖 overtime")
checkEq(schedule.state(at: wed(8, 0), slackAppFront: true), .morning, "上班前刷微信不算摸鱼")
checkEq(schedule.state(at: at(2026, 12, 12, 10, 0), slackAppFront: true), .offwork, "周末刷微信不算摸鱼")

// MARK: 下班时间变化，revive/countdown 跟着变
let s18 = WorkSchedule(start: TimeOfDay(hour: 9, minute: 0), end: TimeOfDay(hour: 18, minute: 0), calendar: cal)
checkEq(s18.state(at: wed(17, 29, 59)), .revive, "18:00 下班时 17:29:59 revive")
checkEq(s18.state(at: wed(17, 30)), .countdown, "18:00 下班时 17:30 countdown")
checkEq(s18.state(at: wed(18, 0)), .offwork, "18:00 下班时 18:00 offwork")
checkEq(s18.state(at: wed(18, 15), idleSeconds: 0), .overtime, "18:00 下班时 18:15 overtime")

// MARK: 区间重叠 / 倒挂按时间顺序截断，不崩溃
let s16 = WorkSchedule(start: TimeOfDay(hour: 9, minute: 0), end: TimeOfDay(hour: 16, minute: 0), calendar: cal)
checkEq(s16.state(at: wed(15, 29, 59)), .sleepy, "16:00 下班：15:29:59 sleepy")
checkEq(s16.state(at: wed(15, 30)), .countdown, "16:00 下班：15:30 countdown（revive 被挤掉）")
checkEq(s16.state(at: wed(16, 0)), .offwork, "16:00 下班：16:00 offwork")
let b16 = s16.boundaries
check(b16.start <= b16.lunchStart && b16.lunchStart <= b16.lunchEnd && b16.lunchEnd <= b16.sleepyEnd
      && b16.sleepyEnd <= b16.countdownStart && b16.countdownStart <= b16.end, "16:00 下班边界单调")
let s12 = WorkSchedule(start: TimeOfDay(hour: 9, minute: 0), end: TimeOfDay(hour: 12, minute: 0), calendar: cal)
checkEq(s12.state(at: wed(11, 29)), .morning, "12:00 下班：11:29 morning")
checkEq(s12.state(at: wed(11, 30)), .countdown, "12:00 下班：11:30 直接 countdown")
let sInv = WorkSchedule(start: TimeOfDay(hour: 9, minute: 0), end: TimeOfDay(hour: 17, minute: 30),
                        lunchStart: TimeOfDay(hour: 14, minute: 0), lunchEnd: TimeOfDay(hour: 12, minute: 0),
                        sleepyEnd: TimeOfDay(hour: 10, minute: 0), calendar: cal)
checkEq(sInv.state(at: wed(13, 0)), .morning, "午饭倒挂：13:00 仍 morning")
checkEq(sInv.state(at: wed(14, 0)), .revive, "午饭倒挂：14:00 lunch/sleepy 为空，直接 revive")
let sEarly = WorkSchedule(start: TimeOfDay(hour: 9, minute: 0), end: TimeOfDay(hour: 8, minute: 0), calendar: cal)
checkEq(sEarly.state(at: wed(8, 30)), .morning, "下班早于上班：上班前 morning")
checkEq(sEarly.state(at: wed(9, 5)), .offwork, "下班早于上班：上班后即 offwork")
let sCustom = WorkSchedule(start: TimeOfDay(hour: 9, minute: 0), end: TimeOfDay(hour: 18, minute: 30),
                           lunchStart: TimeOfDay(hour: 12, minute: 0), lunchEnd: TimeOfDay(hour: 13, minute: 0),
                           sleepyEnd: TimeOfDay(hour: 15, minute: 0), calendar: cal)
checkEq(sCustom.state(at: wed(11, 45)), .morning, "自定义午饭 12:00：11:45 morning")
checkEq(sCustom.state(at: wed(12, 30)), .lunch, "自定义午饭：12:30 lunch")
checkEq(sCustom.state(at: wed(13, 0)), .sleepy, "自定义午饭结束 13:00 sleepy")
checkEq(sCustom.state(at: wed(15, 0)), .revive, "自定义犯困结束 15:00 revive")
checkEq(sCustom.state(at: wed(18, 0)), .countdown, "18:30 下班 18:00 countdown")

// MARK: 配置读取（UserDefaults 键）
let cfg: [String: String] = ["lunchStart": "12:00", "lunchEnd": "13:00", "sleepyEnd": "坏值", "offTime": "18:30"]
let fromCfg = AppConfig.schedule(lookup: { cfg[$0] }, calendar: cal)
checkEq(fromCfg.lunchStart, TimeOfDay(hour: 12, minute: 0), "配置午饭开始")
checkEq(fromCfg.lunchEnd, TimeOfDay(hour: 13, minute: 0), "配置午饭结束")
checkEq(fromCfg.sleepyEnd, TimeOfDay(hour: 16, minute: 0), "犯困结束坏值回退 16:00")
checkEq(fromCfg.end, TimeOfDay(hour: 18, minute: 30), "配置下班")
checkEq(fromCfg.start, TimeOfDay(hour: 9, minute: 0), "上班默认")
checkEq(fromCfg.countdownWindow, 30 * 60, "默认倒计时窗口 30 分钟")
let defCfg = AppConfig.schedule(lookup: { _ in nil }, calendar: cal)
checkEq([defCfg.lunchStart, defCfg.lunchEnd, defCfg.sleepyEnd],
        [TimeOfDay(hour: 11, minute: 30), TimeOfDay(hour: 13, minute: 30), TimeOfDay(hour: 16, minute: 0)], "默认 11:30/13:30/16:00")
checkEq([AppConfig.lunchStartKey, AppConfig.lunchEndKey, AppConfig.sleepyEndKey, AppConfig.clickThroughKey],
        ["lunchStart", "lunchEnd", "sleepyEnd", "clickThrough"], "UserDefaults 键名")

// MARK: 上班时段
check(schedule.isWithinWorkHours(wed(9, 0)), "09:00 在上班时段")
check(!schedule.isWithinWorkHours(wed(8, 59, 59)), "08:59:59 不在上班时段")
check(schedule.isWithinWorkHours(wed(17, 29, 59)), "17:29:59 在上班时段")
check(!schedule.isWithinWorkHours(wed(17, 30)), "17:30 不在上班时段")
check(!schedule.isWithinWorkHours(at(2026, 12, 12, 10, 0)), "周六不在上班时段")
check(!schedule.isWithinWorkHours(wed(12, 0)), "午饭 12:00 不采样摸鱼")
check(!schedule.isWithinWorkHours(wed(11, 30)), "午饭开始 11:30 不采样摸鱼")
check(schedule.isWithinWorkHours(wed(11, 29, 59)), "11:29:59 仍在上班时段")
check(schedule.isWithinWorkHours(wed(13, 30)), "午饭结束 13:30 回到上班时段")
checkEq(formatHMS(59), "00:00:59", "formatHMS 59")
checkEq(formatHMS(100 * 3600), "100:00:00", "formatHMS 超 99 小时")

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
for state in PetState.allCases {
    check(Quotes.lines(for: state).count >= 5, "\(state) 至少 5 句台词")
}
checkEq(Quotes.lines(for: .morning).first, "人在工位，魂在被窝", "morning 首句")
checkEq(Quotes.lines(for: .lunch).first, "干饭不积极，思想有问题", "lunch 首句")
checkEq(Quotes.lines(for: .sleepy).first, "我没睡，我在思考", "sleepy 首句")
checkEq(Quotes.lines(for: .revive).first, "再撑一下，胜利在望", "revive 首句")
checkEq(Quotes.lines(for: .countdown).first, "最后 {m} 分钟，谁也别叫我", "countdown 首句模板")
checkEq(Quotes.lines(for: .offwork).first, "下班！别找我！", "offwork 首句")
checkEq(Quotes.lines(for: .overtime).first, "我是谁，我在哪", "overtime 首句")
checkEq(Quotes.lines(for: .slacking).first, "摸鱼中，勿扰", "slacking 首句")
check(Quotes.lines(for: .countdown).allSatisfy { $0.contains("{m}") }, "countdown 每句都带剩余分钟")
// 找到 countdown 首句所在的分钟
let firstMinute = Date(timeIntervalSince1970: 0)
checkEq(Quotes.pick(for: .countdown, at: firstMinute, minutesLeft: 12), "最后 12 分钟，谁也别叫我", "{m} 替换成剩余分钟")
check(!Quotes.pick(for: .countdown, at: wed(17, 10), minutesLeft: 20).contains("{m}"), "替换后不残留 {m}")
checkEq(Quotes.pick(for: .morning, at: wed(10, 0, 0)), Quotes.pick(for: .morning, at: wed(10, 0, 59)), "同一分钟同一句")
check(Quotes.pick(for: .morning, at: wed(10, 0, 0)) != Quotes.pick(for: .morning, at: wed(10, 1, 0)), "下一分钟换一句")
let emojiFree = PetState.allCases.flatMap { Quotes.lines(for: $0) }.allSatisfy { line in
    !line.unicodeScalars.contains { $0.properties.isEmojiPresentation }
}
check(emojiFree, "台词不带 emoji")

// MARK: 倒计时 / 大字
checkEq(formatHMS(0), "00:00:00", "formatHMS 0")
checkEq(formatHMS(3661), "01:01:01", "formatHMS 3661")
checkEq(formatHMS(-5), "00:00:00", "formatHMS 负数归零")
checkEq(schedule.secondsUntilOff(wed(17, 29, 50)), 10, "17:29:50 剩 10 秒")
checkEq(schedule.minutesUntilOff(wed(17, 29, 50)), 1, "剩 10 秒向上取整为 1 分钟")
checkEq(schedule.minutesUntilOff(wed(17, 12)), 18, "17:12 剩 18 分钟")
checkEq(schedule.minutesUntilOff(wed(18, 0)), 0, "下班后剩 0 分钟")
checkEq(schedule.headline(for: .countdown, at: wed(17, 29, 50)), "距离下班还有 00:00:10", "倒计时文案")
checkEq(schedule.headline(for: .morning, at: wed(9, 0)), "距离下班还有 08:30:00", "09:00 倒计时")
checkEq(schedule.headline(for: .slacking, at: wed(10, 0)), "距离下班还有 07:30:00", "摸鱼时也显示倒计时")
checkEq(schedule.headline(for: .offwork, at: wed(17, 30)), "下班了！快跑！", "offwork 大字")
checkEq(schedule.headline(for: .overtime, at: wed(19, 5, 30)), "已加班 01:35:30", "overtime 大字")
checkEq(schedule.headline(for: .offwork, at: at(2026, 12, 12, 10, 0)), "今天不上班", "周末大字")
checkEq(schedule.detailLine(for: .offwork, at: wed(17, 35, 20)), "已下班 00:05", "已下班时长 HH:MM")
check(schedule.detailLine(for: .offwork, at: at(2026, 12, 12, 10, 0)) == nil, "周末无小字")
check(schedule.detailLine(for: .morning, at: wed(10, 0)) == nil, "上班中无额外小字")

// MARK: 通知：只在进入 offwork 那一刻发
check(StateTransition.shouldNotify(from: .countdown, to: .offwork), "countdown→offwork 发通知")
check(StateTransition.shouldNotify(from: .slacking, to: .offwork), "slacking→offwork 发通知")
check(!StateTransition.shouldNotify(from: nil, to: .offwork), "启动即 offwork 不发")
check(!StateTransition.shouldNotify(from: .offwork, to: .offwork), "offwork→offwork 不发")
check(!StateTransition.shouldNotify(from: .overtime, to: .offwork), "加班后离开 overtime→offwork 不再发")
check(!StateTransition.shouldNotify(from: .offwork, to: .overtime), "offwork→overtime 不发")
check(!StateTransition.shouldNotify(from: .revive, to: .countdown), "revive→countdown 不发")

// MARK: 演示时钟（原 OFFWORK_DEMO，倒计时窗口缩为 3 分钟）
let realStart = wed(22, 0)
let clock = DemoClock(startTime: TimeOfDay(hour: 17, minute: 25), realNow: realStart, calendar: cal)
checkEq(clock.now(real: realStart), wed(17, 25), "演示起点 17:25:00")
checkEq(clock.now(real: realStart.addingTimeInterval(5)), wed(17, 30), "60 倍速：真实 5 秒 = 虚拟 5 分钟")
let satClock = DemoClock(startTime: TimeOfDay(hour: 17, minute: 25), realNow: at(2026, 12, 12, 22, 0), calendar: cal)
checkEq(satClock.now(real: at(2026, 12, 12, 22, 0)), at(2026, 12, 11, 17, 25), "周末演示回退到周五")
let di = DemoClock.demoSlackIndex(virtualNow: wed(17, 25), calendar: cal)
check(di >= 0 && di <= 100, "演示摸鱼指数在 0-100")
let demoSchedule = WorkSchedule(start: TimeOfDay(hour: 9, minute: 0), end: TimeOfDay(hour: 17, minute: 30),
                                countdownWindow: AppConfig.demoCountdownWindow, calendar: cal)
checkEq(demoSchedule.state(at: wed(17, 25)), .revive, "演示 17:25 revive")
checkEq(demoSchedule.state(at: wed(17, 27)), .countdown, "演示 17:27 countdown")
checkEq(demoSchedule.state(at: wed(17, 30)), .offwork, "演示 17:30 offwork")

// MARK: 演示巡游 OFFWORK_DEMO_TOUR
check(AppConfig.demoTourEnabled(environment: ["OFFWORK_DEMO_TOUR": "1"]), "OFFWORK_DEMO_TOUR=1 开启巡游")
check(!AppConfig.demoTourEnabled(environment: [:]), "无变量不开巡游")
check(!AppConfig.demoTourEnabled(environment: ["OFFWORK_DEMO": "1"]), "OFFWORK_DEMO 不等于巡游")
checkEq(DemoTour.order, [.morning, .lunch, .sleepy, .revive, .slacking, .countdown, .offwork, .overtime], "巡游顺序")
checkEq(DemoTour.stepSeconds, 4, "每 4 秒切换")
let tourStart = wed(22, 0)
var seen: [PetState] = []
for i in 0..<8 {
    let f = DemoTour.frame(elapsed: Double(i) * 4 + 1, realStart: tourStart, schedule: schedule)
    seen.append(f.state)
    let natural = schedule.state(at: f.virtualNow, idleSeconds: 0, slackAppFront: f.state == .slacking)
    checkEq(natural, f.state, "巡游 \(f.state) 的虚拟时间与状态一致")
    checkEq(SlackStats.dayKey(f.virtualNow, calendar: cal), "2026-12-09", "巡游虚拟时间落在当天")
}
checkEq(seen, DemoTour.order, "8 步覆盖 8 个状态")
checkEq(DemoTour.frame(elapsed: 32.5, realStart: tourStart, schedule: schedule).state, .morning, "32 秒后循环回 morning")
checkEq(DemoTour.frame(elapsed: 3.99, realStart: tourStart, schedule: schedule).state, .morning, "3.99 秒仍是 morning")
let cdFrame = DemoTour.frame(elapsed: 20, realStart: tourStart, schedule: schedule)
checkEq(cdFrame.state, .countdown, "第 6 步 countdown")
checkEq(schedule.minutesUntilOff(cdFrame.virtualNow), 18, "巡游 countdown 剩 18 分钟")
let cdLater = DemoTour.frame(elapsed: 23, realStart: tourStart, schedule: schedule)
checkEq(cdLater.virtualNow.timeIntervalSince(cdFrame.virtualNow), 3, "巡游步内虚拟时间随真实时间走")
let satTour = DemoTour.frame(elapsed: 0, realStart: at(2026, 12, 12, 22, 0), schedule: schedule)
checkEq(SlackStats.dayKey(satTour.virtualNow, calendar: cal), "2026-12-11", "周末巡游回退到周五")
checkEq(DemoTour.frame(elapsed: 0, realStart: tourStart, schedule: s16).state, .morning, "16:00 下班也能巡游")

// MARK: 图片按实际宽高比缩放
checkEq(fitSize(width: 512, height: 512, maxWidth: 240, maxHeight: 160), FitSize(width: 160, height: 160), "方图")
checkEq(fitSize(width: 1024, height: 512, maxWidth: 240, maxHeight: 160), FitSize(width: 240, height: 120), "横图按宽缩")
checkEq(fitSize(width: 300, height: 600, maxWidth: 240, maxHeight: 160), FitSize(width: 80, height: 160), "竖图按高缩")
checkEq(fitSize(width: 0, height: 0, maxWidth: 240, maxHeight: 160), FitSize(width: 0, height: 0), "空图不除零")

// MARK: 桌宠尺寸
checkEq(PetSizeOption.allCases.map(\.title), ["小", "中", "大"], "尺寸选项顺序")
checkEq(PetSizeOption.from(nil), .medium, "尺寸默认中号")
checkEq(PetSizeOption.from("small"), .small, "尺寸读取 small")
checkEq(PetSizeOption.from("坏值"), .medium, "尺寸坏值回退中号")
checkEq(AppConfig.petSizeKey, "petSize", "尺寸存储 key")
let lS = PetSizeOption.small.layout, lM = PetSizeOption.medium.layout, lL = PetSizeOption.large.layout
check(lS.petHeight < lM.petHeight && lM.petHeight < lL.petHeight, "宠物高度 小<中<大")
check(lS.windowSize.width < lM.windowSize.width && lM.windowSize.width < lL.windowSize.width, "窗口宽度 小<中<大")
check(lS.windowSize.height < lM.windowSize.height && lM.windowSize.height < lL.windowSize.height, "窗口高度 小<中<大")
checkEq(lL.windowSize, PetSize(width: 280, height: 272), "大号 = 原尺寸 280x272")
check(lM.windowSize.width * lM.windowSize.height <= 280 * 272 * 0.5, "默认中号面积不超过原来的一半")
check(lS.compact && !lM.compact && !lL.compact, "只有小号是精简气泡")
for o in PetSizeOption.allCases {
    let l = o.layout
    check(l.petMaxWidth <= l.windowSize.width, "\(o.title)号宠物最大宽不超窗口")
    checkEq(l.windowSize.height, l.bubbleHeight + 8 + l.petHeight + 8, "\(o.title)号窗口高 = 气泡+宠物+留白")
    check(l.headlineFont >= 12 && l.bodyFont >= 10, "\(o.title)号字号可读")
    // 非精简气泡最多 4 行（标题 + 已下班 + 摸鱼指数 + 语录），行高按字号 1.2 倍、行距 4、上下各留 4
    if !l.compact {
        let need = l.headlineFont * 1.2 + 3 * l.bodyFont * 1.2 + 3 * 4 + 8
        check(l.bubbleHeight >= need, "\(o.title)号气泡放得下 4 行（需要 \(need)）")
    }
}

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
