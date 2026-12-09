import Foundation

public struct PetSize: Equatable, Sendable {
    public var width: Double
    public var height: Double
    public init(width: Double, height: Double) { self.width = width; self.height = height }
}

/// 一档尺寸下窗口里各部件的大小（单位 pt）。
public struct PetLayout: Equatable, Sendable {
    public var width: Double
    public var bubbleHeight: Double
    public var petHeight: Double
    public var headlineFont: Double
    public var bodyFont: Double
    /// 精简气泡：只显示倒计时一行。
    public var compact: Bool

    public var petMaxWidth: Double { min(width, petHeight * 1.625) }
    public var windowSize: PetSize { PetSize(width: width, height: bubbleHeight + 8 + petHeight + 8) }
}

/// 菜单栏可选的桌宠尺寸，默认中号。
public enum PetSizeOption: String, CaseIterable, Sendable {
    case small, medium, large

    public var title: String {
        switch self {
        case .small: return "小"
        case .medium: return "中"
        case .large: return "大"
        }
    }

    public var layout: PetLayout {
        switch self {
        case .small: return PetLayout(width: 150, bubbleHeight: 28, petHeight: 64, headlineFont: 13, bodyFont: 11, compact: true)
        case .medium: return PetLayout(width: 200, bubbleHeight: 78, petHeight: 92, headlineFont: 14, bodyFont: 11, compact: false)
        case .large: return PetLayout(width: 280, bubbleHeight: 96, petHeight: 160, headlineFont: 17, bodyFont: 12, compact: false)
        }
    }

    public static func from(_ raw: String?) -> PetSizeOption { raw.flatMap(PetSizeOption.init(rawValue:)) ?? .medium }
}
