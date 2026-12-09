import Foundation

public enum Quotes {
    public static let morning = [
        "人在工位，魂在被窝",
        "咖啡续命中，请勿打扰",
        "早上好，又是想辞职的一天",
        "打开电脑，先看看离发工资还有几天",
        "工位是租的，命是自己的",
        "上午的我，只负责开机",
    ]
    public static let lunch = [
        "干饭不积极，思想有问题",
        "今天吃什么，是全天最难的需求",
        "午休是打工人最后的尊严",
        "外卖到了，天大的事等我吃完",
        "吃饱了才有力气摸鱼",
    ]
    public static let sleepy = [
        "我没睡，我在思考",
        "眼皮在打架，键盘在放假",
        "下午两点，人类最脆弱的时刻",
        "再来一杯咖啡也救不了我",
        "闭眼三秒，就三秒",
        "这个会的唯一作用是催眠",
    ]
    public static let revive = [
        "再撑一下，胜利在望",
        "下班的光，已经照进来了",
        "回光返照，效率拉满",
        "这个点的我，战斗力最强",
        "晚饭吃啥，可以开始认真思考了",
    ]
    /// {m} 会替换成剩余分钟数。
    public static let countdown = [
        "最后 {m} 分钟，谁也别叫我",
        "还剩 {m} 分钟，包已经在心里收好了",
        "{m} 分钟后，我就是自由人",
        "这个需求？{m} 分钟后的我管不着",
        "倒数 {m} 分钟，进入省电模式",
    ]
    public static let offwork = [
        "下班！别找我！",
        "消息已读不回，明天再说",
        "工作群已屏蔽，人生重启中",
        "下班的我，才是真正的我",
        "老板别喊，我已经在电梯里了",
    ]
    public static let overtime = [
        "我是谁，我在哪",
        "加班不是福报，是熬夜",
        "公司的灯，是我点亮的",
        "再不走，地铁都要下班了",
        "我的下班时间，原来是个传说",
    ]
    public static let slacking = [
        "摸鱼中，勿扰",
        "带薪摸鱼，是对资本最后的倔强",
        "我不是在摸鱼，我是在等灵感",
        "老板来了记得叫我",
        "摸鱼一时爽，一直摸鱼一直爽",
    ]

    public static func lines(for state: PetState) -> [String] {
        switch state {
        case .morning: return morning
        case .lunch: return lunch
        case .sleepy: return sleepy
        case .revive: return revive
        case .countdown: return countdown
        case .offwork: return offwork
        case .overtime: return overtime
        case .slacking: return slacking
        }
    }

    /// 每分钟轮换一句；{m} 替换成剩余分钟数。
    public static func pick(for state: PetState, at now: Date, minutesLeft: Int = 0) -> String {
        let list = lines(for: state)
        let minute = Int((now.timeIntervalSince1970 / 60).rounded(.down))
        let idx = ((minute % list.count) + list.count) % list.count
        return list[idx].replacingOccurrences(of: "{m}", with: String(minutesLeft))
    }
}
