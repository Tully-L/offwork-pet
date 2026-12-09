import AppKit
import OffworkCore
import QuartzCore

/// 透明、无边框、置顶、不抢焦点的悬浮窗。
final class PetPanel: NSPanel {
    init(size: NSSize) {
        super.init(contentRect: NSRect(origin: .zero, size: size),
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// 放到主屏右下角（留出边距）。
    func moveToBottomRight(margin: CGFloat = 24) {
        guard let screen = NSScreen.main else { return }
        let vf = screen.visibleFrame
        setFrameOrigin(NSPoint(x: vf.maxX - frame.width - margin, y: vf.minY + margin))
    }
}

/// 覆盖在最上层，接管鼠标拖动整个窗口。
final class DragView: NSView {
    override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
    override var mouseDownCanMoveWindow: Bool { true }
}

/// 圆角半透明白底气泡。
final class BubbleView: NSView {
    let headline = BubbleView.label(size: 17, weight: .bold)
    let detail = BubbleView.label(size: 12, weight: .medium)
    let slack = BubbleView.label(size: 12, weight: .regular)
    let quote = BubbleView.label(size: 12, weight: .regular)

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.white.withAlphaComponent(0.88).cgColor
        layer?.cornerRadius = 14
        layer?.borderColor = NSColor.black.withAlphaComponent(0.08).cgColor
        layer?.borderWidth = 1
        let stack = NSStackView(views: [headline, detail, slack, quote])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        headline.font = .monospacedDigitSystemFont(ofSize: 17, weight: .bold)
        slack.textColor = NSColor.black.withAlphaComponent(0.65)
        quote.textColor = NSColor.black.withAlphaComponent(0.75)
        detail.textColor = NSColor.systemRed
    }

    required init?(coder: NSCoder) { fatalError() }

    private static func label(size: CGFloat, weight: NSFont.Weight) -> NSTextField {
        let l = NSTextField(labelWithString: "")
        l.font = .systemFont(ofSize: size, weight: weight)
        l.textColor = .black
        l.lineBreakMode = .byTruncatingTail
        l.maximumNumberOfLines = 1
        return l
    }
}

/// 窗口内容：气泡 + 宠物图（带呼吸浮动）。
final class PetContentView: NSView {
    static let petSize: CGFloat = 160
    static let petMaxWidth: CGFloat = 260
    static let bubbleHeight: CGFloat = 96
    static let width: CGFloat = 280

    let bubble: BubbleView
    let imageView: NSImageView

    override init(frame: NSRect) {
        bubble = BubbleView(frame: NSRect(x: 0, y: frame.height - Self.bubbleHeight, width: Self.width, height: Self.bubbleHeight))
        imageView = NSImageView(frame: NSRect(x: (Self.width - Self.petSize) / 2, y: 4, width: Self.petSize, height: Self.petSize))
        super.init(frame: frame)
        wantsLayer = true
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.wantsLayer = true
        addSubview(imageView)
        addSubview(bubble)
        let drag = DragView(frame: bounds)
        drag.autoresizingMask = [.width, .height]
        addSubview(drag)
    }

    required init?(coder: NSCoder) { fatalError() }

    static var totalSize: NSSize { NSSize(width: width, height: bubbleHeight + 8 + petSize + 8) }

    /// 按图片实际宽高比放进 petMaxWidth x petSize 的框，水平居中、底部对齐。
    func setPetImage(_ image: NSImage?) {
        imageView.image = image
        let fit = image.map { fitSize(width: $0.size.width, height: $0.size.height,
                                      maxWidth: Self.petMaxWidth, maxHeight: Self.petSize) }
            ?? FitSize(width: Self.petSize, height: Self.petSize)
        imageView.frame = NSRect(x: (Self.width - fit.width) / 2, y: 4, width: fit.width, height: fit.height)
    }

    func startBreathing() {
        guard let layer = imageView.layer else { return }
        let anim = CABasicAnimation(keyPath: "transform.translation.y")
        anim.fromValue = 0
        anim.toValue = 6
        anim.duration = 1.6
        anim.autoreverses = true
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(anim, forKey: "breathing")
    }
}
