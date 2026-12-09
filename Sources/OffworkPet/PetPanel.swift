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

    /// 换尺寸时保持右下角不动。
    func resize(to size: NSSize) {
        let f = frame
        setFrame(NSRect(x: f.maxX - size.width, y: f.minY, width: size.width, height: size.height), display: true)
    }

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
    let headline: NSTextField
    let detail: NSTextField
    let slack: NSTextField
    let quote: NSTextField
    let compact: Bool

    init(frame: NSRect, layout: PetLayout) {
        let body = CGFloat(layout.bodyFont)
        headline = BubbleView.label(size: CGFloat(layout.headlineFont), weight: .bold)
        detail = BubbleView.label(size: body, weight: .medium)
        slack = BubbleView.label(size: body, weight: .regular)
        quote = BubbleView.label(size: body, weight: .regular)
        compact = layout.compact
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.white.withAlphaComponent(0.88).cgColor
        layer?.cornerRadius = compact ? 10 : 14
        layer?.borderColor = NSColor.black.withAlphaComponent(0.08).cgColor
        layer?.borderWidth = 1
        let stack = NSStackView(views: compact ? [headline] : [headline, detail, slack, quote])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: compact ? 8 : 12),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: compact ? -8 : -12),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        headline.font = .monospacedDigitSystemFont(ofSize: CGFloat(layout.headlineFont), weight: .bold)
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
    let layout: PetLayout
    let bubble: BubbleView
    let imageView: NSImageView

    private var width: CGFloat { CGFloat(layout.width) }
    private var petHeight: CGFloat { CGFloat(layout.petHeight) }

    init(layout: PetLayout) {
        self.layout = layout
        let size = NSSize(width: layout.windowSize.width, height: layout.windowSize.height)
        let w = CGFloat(layout.width), bh = CGFloat(layout.bubbleHeight), ph = CGFloat(layout.petHeight)
        bubble = BubbleView(frame: NSRect(x: 0, y: size.height - bh, width: w, height: bh), layout: layout)
        imageView = NSImageView(frame: NSRect(x: (w - ph) / 2, y: 4, width: ph, height: ph))
        super.init(frame: NSRect(origin: .zero, size: size))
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

    /// 按图片实际宽高比放进 petMaxWidth x petHeight 的框，水平居中、底部对齐。
    func setPetImage(_ image: NSImage?) {
        imageView.image = image
        let fit = image.map { fitSize(width: $0.size.width, height: $0.size.height,
                                      maxWidth: layout.petMaxWidth, maxHeight: layout.petHeight) }
            ?? FitSize(width: layout.petHeight, height: layout.petHeight)
        imageView.frame = NSRect(x: (width - fit.width) / 2, y: 4, width: fit.width, height: fit.height)
    }

    func startBreathing() {
        guard let layer = imageView.layer else { return }
        let anim = CABasicAnimation(keyPath: "transform.translation.y")
        anim.fromValue = 0
        anim.toValue = petHeight * 0.04
        anim.duration = 1.6
        anim.autoreverses = true
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(anim, forKey: "breathing")
    }
}
