import Foundation

public enum Quotes {
    public static let working = [
        "工位是租的，命是自己的。",
        "带薪拉屎，是对资本最后的倔强。",
        "老板画的饼，我一口没吃上。",
        "上班如上坟，每天都在等下班。",
        "我不是在摸鱼，我是在等灵感。",
        "打工不为生活，只为离职那天的快乐。",
        "今天的工作，留给明天更优秀的我。",
    ]
    public static let soon = [
        "最后半小时，别让老板看见你收拾包。",
        "电脑别关，但心已经在地铁上了。",
        "这个需求？明天的我会处理的。",
        "倒计时开始，进入省电模式。",
        "坚持住，晚饭在向你招手。",
        "鼠标轻点，假装还在认真工作。",
    ]
    public static let off = [
        "下班了！快跑！别回头！",
        "消息已读不回，明天再说。",
        "工作群已屏蔽，人生重启中。",
        "今天的班就上到这里了，谢谢大家。",
        "下班的我，才是真正的我。",
        "老板别喊，我已经在电梯里了。",
    ]

    public static func lines(for state: PetState) -> [String] {
        switch state {
        case .working: return working
        case .soon: return soon
        case .off: return off
        }
    }

    /// 每分钟轮换一句。
    public static func pick(for state: PetState, at now: Date) -> String {
        let list = lines(for: state)
        let minute = Int((now.timeIntervalSince1970 / 60).rounded(.down))
        let idx = ((minute % list.count) + list.count) % list.count
        return list[idx]
    }
}
