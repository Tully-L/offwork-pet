// 生成 8 张占位宠物图：512x512 透明底，中间不同颜色的纯色圆角块。
// 用法：swift scripts/make_placeholders.swift   （在仓库根目录）
import AppKit

let colors: [(String, NSColor)] = [
    ("morning", .systemYellow), ("lunch", .systemOrange), ("sleepy", .systemIndigo),
    ("revive", .systemGreen), ("countdown", .systemRed), ("offwork", .systemTeal),
    ("overtime", .systemPurple), ("slacking", .systemPink),
]
for (name, color) in colors {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 512, pixelsHigh: 512, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSColor.clear.setFill()
    NSRect(x: 0, y: 0, width: 512, height: 512).fill()
    color.usingColorSpace(.deviceRGB)!.setFill()
    NSBezierPath(roundedRect: NSRect(x: 96, y: 96, width: 320, height: 320), xRadius: 48, yRadius: 48).fill()
    NSGraphicsContext.restoreGraphicsState()
    let url = URL(fileURLWithPath: "Resources/pet_\(name).png")
    try! rep.representation(using: .png, properties: [:])!.write(to: url)
    print("wrote \(url.path)")
}
