// Renders the PaperTab app icon and packs it into Resources/AppIcon.icns.
// Usage: swift scripts/make-icon.swift
import AppKit
import CoreText

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
for name in ["ReenieBeanie", "FontQu-Smile"] {
    let url = root.appendingPathComponent("Resources/\(name).ttf")
    CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
}

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: r, green: g, blue: b, alpha: a)
}
let ink = rgb(0.082, 0.078, 0.072)
let blueInk = rgb(0.115, 0.155, 0.34)
let muted = rgb(0.45, 0.426, 0.378)
let redInk = rgb(0.83, 0.245, 0.155)
let paper = rgb(0.966, 0.949, 0.906)
let sky = rgb(0.55, 0.79, 0.89)
let highlight = rgb(0.93, 0.84, 0.62)

func font(_ name: String, _ size: CGFloat) -> NSFont { NSFont(name: name, size: size) ?? .systemFont(ofSize: size) }

func draw(_ value: String, at point: NSPoint, font: NSFont, color: NSColor, kern: CGFloat = 0) -> CGFloat {
    let string = NSAttributedString(string: value, attributes: [.font: font, .foregroundColor: color, .kern: kern])
    string.draw(at: point)
    return string.size().width
}

func dotted(_ path: NSBezierPath, color: NSColor, width: CGFloat, dash: [CGFloat]) {
    path.lineWidth = width
    path.lineCapStyle = .round
    path.setLineDash(dash, count: dash.count, phase: 0)
    color.setStroke()
    path.stroke()
}

func line(_ a: NSPoint, _ b: NSPoint) -> NSBezierPath {
    let path = NSBezierPath()
    path.move(to: a)
    path.line(to: b)
    return path
}

func withShadow(blur: CGFloat, offset: NSSize, alpha: CGFloat, _ body: () -> Void) {
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowBlurRadius = blur
    shadow.shadowOffset = offset
    shadow.shadowColor = NSColor.black.withAlphaComponent(alpha)
    shadow.set()
    body()
    NSGraphicsContext.restoreGraphicsState()
}

func paperSheet(_ rect: NSRect, radius: CGFloat, inset: CGFloat) {
    let edge = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    NSGradient(colors: [rgb(0.99, 0.98, 0.955), paper, rgb(0.94, 0.92, 0.87)])?.draw(in: edge, angle: -80)
    dotted(NSBezierPath(roundedRect: rect.insetBy(dx: inset, dy: inset), xRadius: 3, yRadius: 3),
           color: muted.withAlphaComponent(0.55), width: 4.2, dash: [0.1, 11])
}

func star(center: NSPoint, radius: CGFloat) -> NSBezierPath {
    let path = NSBezierPath()
    for i in 0..<10 {
        let r = i % 2 == 0 ? radius : radius * 0.45
        let angle = CGFloat.pi / 2 + CGFloat(i) * .pi / 5
        let p = NSPoint(x: center.x + cos(angle) * r, y: center.y + sin(angle) * r)
        i == 0 ? path.move(to: p) : path.line(to: p)
    }
    path.close()
    return path
}

func renderIcon(size: Int) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = context
    context.imageInterpolation = .high
    let scale = CGFloat(size) / 1024
    context.cgContext.scaleBy(x: scale, y: scale)

    // Squircle background on the macOS icon grid (824 pt body inside a 1024 canvas).
    let body = NSRect(x: 100, y: 100, width: 824, height: 824)
    let squircle = NSBezierPath(roundedRect: body, xRadius: 186, yRadius: 186)
    withShadow(blur: 28, offset: NSSize(width: 0, height: -12), alpha: 0.3) {
        rgb(0.13, 0.17, 0.34).setFill()
        squircle.fill()
    }
    NSGradient(colors: [rgb(0.23, 0.30, 0.52), rgb(0.12, 0.16, 0.33), rgb(0.07, 0.09, 0.2)])?.draw(in: squircle, angle: -90)
    NSGraphicsContext.saveGraphicsState()
    squircle.addClip()
    // Soft sky glow and a hand-drawn flourish behind the page.
    NSGradient(colors: [sky.withAlphaComponent(0.35), sky.withAlphaComponent(0)])?
        .draw(fromCenter: NSPoint(x: 330, y: 820), radius: 0, toCenter: NSPoint(x: 330, y: 820), radius: 520, options: [])
    NSGraphicsContext.restoreGraphicsState()

    // Tilted page with a tab sticking out of its right edge.
    let W: CGFloat = 520, H: CGFloat = 650
    let transform = NSAffineTransform()
    transform.translateX(by: 488, yBy: 520)
    transform.rotate(byDegrees: -5)
    transform.translateX(by: -W / 2, yBy: -H / 2)
    NSGraphicsContext.saveGraphicsState()
    transform.concat()

    let tab = NSRect(x: W - 30, y: H - 300, width: 104, height: 150)
    withShadow(blur: 18, offset: NSSize(width: 0, height: -8), alpha: 0.35) { paperSheet(tab, radius: 16, inset: 13) }
    _ = draw("3", at: NSPoint(x: W + 22, y: H - 262), font: font("Baskerville", 64), color: ink)
    let tabRule = line(NSPoint(x: W + 18, y: H - 270), NSPoint(x: W + 56, y: H - 270))
    tabRule.lineWidth = 3
    redInk.setStroke()
    tabRule.stroke()

    let sheet = NSRect(x: 0, y: 0, width: W, height: H)
    withShadow(blur: 44, offset: NSSize(width: 0, height: -22), alpha: 0.45) {
        paper.setFill()
        NSBezierPath(roundedRect: sheet, xRadius: 22, yRadius: 22).fill()
    }
    paperSheet(sheet, radius: 22, inset: 20)

    // Title: "PaperTab." in Baskerville with the red full stop, sized to fit the page.
    let title = "PaperTab"
    var titleSize: CGFloat = 150
    func titleWidth(_ size: CGFloat) -> CGFloat {
        NSAttributedString(string: title, attributes: [.font: font("Baskerville", size), .kern: -size * 0.035]).size().width
    }
    while titleWidth(titleSize) > 390 { titleSize -= 1 }
    let titleFont = font("Baskerville", titleSize)
    let baseline = H - 178
    let drawnWidth = draw(title, at: NSPoint(x: 44, y: baseline + titleFont.descender), font: titleFont,
                          color: ink, kern: -titleSize * 0.035)
    redInk.setFill()
    let dot = titleSize * 0.17
    NSBezierPath(ovalIn: NSRect(x: 44 + drawnWidth + 3, y: baseline, width: dot, height: dot)).fill()

    // Progress dots.
    for i in 0..<9 {
        (i < 4 ? ink : rgb(0.85, 0.84, 0.81)).setFill()
        NSBezierPath(ovalIn: NSRect(x: 52 + CGFloat(i) * 48, y: H - 262, width: 28, height: 28)).fill()
    }

    // Handwritten task rows.
    let hand = font("ReenieBeanie", 80)
    let chinese = font("xihuanti", 66)
    let rows: [(String, Bool)] = [("出去旅游吧", false), ("water plants", false), ("reply emails", true)]
    for (index, row) in rows.enumerated() {
        let mid = H - 352 - CGFloat(index) * 100
        let circle = NSBezierPath(ovalIn: NSRect(x: 52, y: mid - 23, width: 46, height: 46))
        circle.lineWidth = 5.5
        ink.setStroke()
        circle.stroke()
        let isChinese = row.0.unicodeScalars.contains { $0.value > 0x2E80 }
        let rowFont = isChinese ? chinese : hand
        if index == 0 {
            let textWidth = NSAttributedString(string: row.0, attributes: [.font: rowFont, .kern: isChinese ? 2 : 0]).size().width
            highlight.withAlphaComponent(0.8).setFill()
            NSBezierPath(rect: NSRect(x: 118, y: mid - 24, width: textWidth + 14, height: 36)).fill()
            redInk.setFill()
            star(center: NSPoint(x: W - 62, y: mid + 2), radius: 26).fill()
        }
        let color = row.1 ? blueInk.withAlphaComponent(0.45) : blueInk
        let width: CGFloat
        if isChinese {
            let string = NSAttributedString(string: row.0, attributes: [.font: rowFont, .foregroundColor: color,
                                                                       .strokeColor: color, .strokeWidth: -4, .kern: 2])
            string.draw(at: NSPoint(x: 126, y: mid - 36))
            width = string.size().width
        } else {
            width = draw(row.0, at: NSPoint(x: 126, y: mid - 46), font: rowFont, color: color)
        }
        if row.1 {
            let tick = NSBezierPath()
            tick.move(to: NSPoint(x: 58, y: mid + 2))
            tick.line(to: NSPoint(x: 74, y: mid - 16))
            tick.curve(to: NSPoint(x: 112, y: mid + 34), controlPoint1: NSPoint(x: 86, y: mid + 4), controlPoint2: NSPoint(x: 98, y: mid + 22))
            tick.lineWidth = 8
            tick.lineCapStyle = .round
            tick.lineJoinStyle = .round
            blueInk.setStroke()
            tick.stroke()
            let strike = line(NSPoint(x: 120, y: mid - 4), NSPoint(x: 128 + width, y: mid + 2))
            strike.lineWidth = 5
            strike.lineCapStyle = .round
            blueInk.withAlphaComponent(0.6).setStroke()
            strike.stroke()
        }
        dotted(line(NSPoint(x: 46, y: mid - 50), NSPoint(x: W - 46, y: mid - 50)),
               color: muted.withAlphaComponent(0.6), width: 4, dash: [0.1, 10])
    }
    NSGraphicsContext.restoreGraphicsState()
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let fileManager = FileManager.default
let iconset = root.appendingPathComponent("build/AppIcon.iconset")
try? fileManager.removeItem(at: iconset)
try fileManager.createDirectory(at: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    for factor in [1, 2] {
        let name = factor == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        let data = renderIcon(size: base * factor).representation(using: .png, properties: [:])!
        try data.write(to: iconset.appendingPathComponent(name))
    }
}
try renderIcon(size: 1024).representation(using: .png, properties: [:])!
    .write(to: root.appendingPathComponent("build/AppIcon-1024.png"))

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", root.appendingPathComponent("Resources/AppIcon.icns").path]
try iconutil.run()
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else { fatalError("iconutil failed") }
print(root.appendingPathComponent("Resources/AppIcon.icns").path)
