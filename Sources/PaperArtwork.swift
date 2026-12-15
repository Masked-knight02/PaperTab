import AppKit
import CoreText

let ink = NSColor(srgbRed: 0.082, green: 0.078, blue: 0.072, alpha: 1)
let blueInk = NSColor(srgbRed: 0.115, green: 0.155, blue: 0.34, alpha: 1)
let muted = NSColor(srgbRed: 0.45, green: 0.426, blue: 0.378, alpha: 1)
let redInk = NSColor(srgbRed: 0.83, green: 0.245, blue: 0.155, alpha: 1)
let paper = NSColor(srgbRed: 0.966, green: 0.949, blue: 0.906, alpha: 1)
let sky = NSColor(srgbRed: 0.55, green: 0.79, blue: 0.89, alpha: 1)

func serif(_ size: CGFloat, italic: Bool = false) -> NSFont {
    NSFont(name: italic ? "Baskerville-Italic" : "Baskerville", size: size) ?? .systemFont(ofSize: size)
}

func hand(_ size: CGFloat) -> NSFont {
    let latin = NSFont(name: "ReenieBeanie", size: size) ?? NSFont(name: "Noteworthy-Bold", size: size) ?? .systemFont(ofSize: size)
    guard let chinese = NSFont(name: "xihuanti", size: size) else { return latin }
    let descriptor = latin.fontDescriptor.addingAttributes([.cascadeList: [chinese.fontDescriptor]])
    return NSFont(descriptor: descriptor, size: size) ?? latin
}

func registerHandwriting() {
    for name in ["ReenieBeanie", "FontQu-Smile"] {
        if let fontURL = Bundle.main.url(forResource: name, withExtension: "ttf") {
            CTFontManagerRegisterFontsForURL(fontURL as CFURL, .process, nil)
        }
    }
}

func text(_ value: String, at point: NSPoint, font: NSFont, color: NSColor = ink,
          kern: CGFloat = 0, align: NSTextAlignment = .left) {
    let string = NSAttributedString(string: value, attributes: [.font: font, .foregroundColor: color, .kern: kern])
    let width = string.size().width
    let origin = point.x - (align == .right ? width : align == .center ? width / 2 : 0)
    string.draw(at: NSPoint(x: origin, y: point.y))
}

func rule(from: NSPoint, to: NSPoint, color: NSColor, dotted: Bool = false) {
    let path = NSBezierPath()
    path.move(to: from)
    path.line(to: to)
    path.lineWidth = dotted ? 1.2 : 0.9
    if dotted { path.setLineDash([1.2, 1.9], count: 2, phase: 0) }
    color.setStroke()
    path.stroke()
}

func drawPanelPaper(in rect: NSRect, radius: CGFloat = 3, inset: CGFloat = 5) {
    let edge = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    paper.setFill()
    edge.fill()
    NSGradient(colors: [paper.blended(withFraction: 0.4, of: .white) ?? paper, paper])?.draw(in: edge, angle: 70)
    let border = NSBezierPath(roundedRect: rect.insetBy(dx: inset, dy: inset), xRadius: 1, yRadius: 1)
    border.setLineDash([1.2, 1.9], count: 2, phase: 0)
    border.lineWidth = 1.25
    muted.withAlphaComponent(0.59).setStroke()
    border.stroke()
}

func drawFlourish(in rect: NSRect) {
    func point(_ x: CGFloat, _ y: CGFloat, _ mirrored: Bool = false) -> NSPoint {
        NSPoint(x: rect.minX + (mirrored ? 240 - x : x) / 240 * rect.width,
                y: rect.minY + y / 28 * rect.height)
    }
    let curl = NSBezierPath()
    for mirrored in [false, true] {
        func p(_ x: CGFloat, _ y: CGFloat) -> NSPoint { point(x, y, mirrored) }
        curl.move(to: p(120, 20))
        curl.curve(to: p(104, 12), controlPoint1: p(117, 13), controlPoint2: p(110, 9))
        curl.curve(to: p(106, 21), controlPoint1: p(99, 15), controlPoint2: p(101, 22))
        curl.curve(to: p(106, 15), controlPoint1: p(110, 20), controlPoint2: p(109, 15))
        curl.move(to: p(104, 15))
        curl.curve(to: p(58, 13), controlPoint1: p(90, 23), controlPoint2: p(74, 9))
        curl.curve(to: p(26, 16), controlPoint1: p(46, 16), controlPoint2: p(38, 20))
        curl.curve(to: p(21, 7), controlPoint1: p(20, 14), controlPoint2: p(17, 9))
        curl.curve(to: p(24, 11), controlPoint1: p(24, 6), controlPoint2: p(26, 9))
        curl.move(to: p(84, 10))
        curl.curve(to: p(89, 4), controlPoint1: p(80, 4), controlPoint2: p(86, 1))
    }
    curl.move(to: point(120, 24))
    curl.curve(to: point(120, 20), controlPoint1: point(112, 17), controlPoint2: point(118, 15))
    curl.curve(to: point(120, 24), controlPoint1: point(122, 15), controlPoint2: point(128, 17))
    curl.lineWidth = 1.55
    curl.lineCapStyle = .round
    sky.setStroke()
    curl.stroke()
}
