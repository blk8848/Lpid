import AppKit
import Foundation

/// 用 AppKit 绘制应用图标，适合网络端口监控工具
func drawAppIcon(size: CGFloat) -> NSImage {
    let s = NSSize(width: size, height: size)
    let image = NSImage(size: s)
    image.lockFocus()

    let rect = NSRect(origin: .zero, size: s)
    let margin = size * 0.06
    let inner = rect.insetBy(dx: margin, dy: margin)
    let cornerR = size * 0.22

    // ── 背景：深紫蓝色圆角矩形渐变 ──
    let bgPath = NSBezierPath(roundedRect: inner, xRadius: cornerR, yRadius: cornerR)
    let gradient = NSGradient(colors: [
        NSColor(red: 0.15, green: 0.12, blue: 0.38, alpha: 1.0),  // #261f61
        NSColor(red: 0.28, green: 0.24, blue: 0.55, alpha: 1.0),  // #473d8c
    ])!
    gradient.draw(in: bgPath, angle: 135)

    // ── 前景：三个节点 + 连线（网络拓扑）──
    let cx = size / 2
    let cy = size / 2
    let nodeR = size * 0.115
    let spread = size * 0.18

    let nodes: [(CGFloat, CGFloat)] = [
        (cx - spread, cy + size * 0.08),
        (cx + spread, cy + size * 0.08),
        (cx,         cy - size * 0.16),
    ]

    // 连线
    let linePath = NSBezierPath()
    linePath.lineWidth = size * 0.025
    NSColor(red: 0.55, green: 0.85, blue: 1.0, alpha: 0.50).setStroke()
    for i in 0..<nodes.count {
        for j in (i + 1)..<nodes.count {
            linePath.move(to: NSPoint(x: nodes[i].0, y: nodes[i].1))
            linePath.line(to: NSPoint(x: nodes[j].0, y: nodes[j].1))
        }
    }
    linePath.stroke()

    // 节点圆
    for node in nodes {
        let nodePath = NSBezierPath(ovalIn: NSRect(
            x: node.0 - nodeR, y: node.1 - nodeR,
            width: nodeR * 2, height: nodeR * 2
        ))
        // 青色节点
        NSColor(red: 0.30, green: 0.94, blue: 0.96, alpha: 1.0).setFill()
        nodePath.fill()

        // 白色高光
        let hlR = nodeR * 0.40
        let hlPath = NSBezierPath(ovalIn: NSRect(
            x: node.0 - hlR, y: node.1 - hlR,
            width: hlR * 2, height: hlR * 2
        ))
        NSColor.white.withAlphaComponent(0.45).setFill()
        hlPath.fill()
    }

    image.unlockFocus()
    return image
}

/// 将 NSImage 存为 PNG 文件
func savePNG(image: NSImage, path: String) {
    guard let tiff = image.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:])
    else {
        fputs("❌ Failed to encode PNG: \(path)\n", stderr)
        return
    }
    do {
        try png.write(to: URL(fileURLWithPath: path))
    } catch {
        fputs("❌ Failed to write PNG: \(error)\n", stderr)
    }
}

// ── Main ──
let iconsetDir = "icon.iconset"
try? FileManager.default.createDirectory(atPath: iconsetDir,
                                          withIntermediateDirectories: true)

let sizes: [(name: String, px: CGFloat)] = [
    ("icon_16x16",        16),
    ("icon_16x16@2x",     32),
    ("icon_32x32",        32),
    ("icon_32x32@2x",     64),
    ("icon_128x128",     128),
    ("icon_128x128@2x",  256),
    ("icon_256x256",     256),
    ("icon_256x256@2x",  512),
    ("icon_512x512",     512),
    ("icon_512x512@2x", 1024),
]

for entry in sizes {
    let img = drawAppIcon(size: entry.px)
    let filePath = "\(iconsetDir)/\(entry.name).png"
    savePNG(image: img, path: filePath)
    print("  ✓ \(entry.name).png")
}

print("✅ 图标已生成到 \(iconsetDir)/")
