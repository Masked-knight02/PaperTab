import AppKit

final class TaskRow: NSView, NSTextFieldDelegate {
    override var isFlipped: Bool { true }
    let item: PaperTask
    private let number: Int
    private let checkbox = PaperButton(kind: .check)
    private let star = PaperButton(kind: .star)
    private let delete = PaperButton(kind: .delete)
    private var editor: NSTextField?
    private var over = false
    private var tracking: NSTrackingArea?
    private var pressesGrip = false
    private var dragMoved = false
    private let taskFont = hand(28)

    var toggleDone: () -> Void = {}
    var toggleStar: () -> Void = {}
    var remove: () -> Void = {}
    var rename: (String) -> Void = { _ in }
    var finishEditing: () -> Void = {}
    var drag: (NSPoint, Bool) -> Void = { _, _ in }
    var blank: () -> Void = {}

    init(item: PaperTask, number: Int) {
        self.item = item
        self.number = number
        super.init(frame: .zero)
        checkbox.selected = item.done
        checkbox.setAccessibilityLabel(item.done ? "Mark \(item.text) incomplete" : "Complete \(item.text)")
        checkbox.onClick = { [weak self] in self?.toggleDone() }
        star.selected = item.star
        star.setAccessibilityLabel(item.star ? "Unstar \(item.text)" : "Star \(item.text)")
        star.onClick = { [weak self] in self?.toggleStar() }
        delete.setAccessibilityLabel("Delete \(item.text)")
        delete.onClick = { [weak self] in self?.remove() }
        addSubview(checkbox)
        addSubview(star)
        addSubview(delete)
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel(item.text)
        updateButtonVisibility()
    }

    required init?(coder: NSCoder) { nil }

    private var attributes: [NSAttributedString.Key: Any] {
        var result: [NSAttributedString.Key: Any] = [
            .font: taskFont, .foregroundColor: item.done ? blueInk.withAlphaComponent(0.50) : blueInk,
        ]
        if item.done { result[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
        return result
    }

    private func lines(width: CGFloat) -> [NSAttributedString] {
        let string = NSAttributedString(string: item.text, attributes: attributes)
        let setter = CTTypesetterCreateWithAttributedString(string)
        var result: [NSAttributedString] = []
        var start = 0
        while start < string.length {
            let length = CTTypesetterSuggestLineBreak(setter, start, Double(max(1, width)))
            let range = length > 0 ? NSRange(location: start, length: length)
                : (string.string as NSString).rangeOfComposedCharacterSequence(at: start)
            result.append(string.attributedSubstring(from: range))
            start += range.length
        }
        return result
    }

    func height(for width: CGFloat) -> CGFloat {
        max(41, CGFloat(lines(width: width - 105).count) * 30 + 10)
    }

    override func layout() {
        super.layout()
        checkbox.frame = NSRect(x: 24, y: 7, width: 25, height: 25)
        star.frame = NSRect(x: bounds.width - 43, y: 7, width: 21, height: 25)
        delete.frame = NSRect(x: bounds.width - 21, y: 7, width: 21, height: 25)
        editor?.frame = NSRect(x: 55, y: 5, width: max(1, bounds.width - 106), height: 31)
    }

    override func draw(_ dirtyRect: NSRect) {
        if over && !item.done {
            for x in [3, 7] {
                for y in [15, 20, 25] {
                    muted.setFill()
                    NSBezierPath(ovalIn: NSRect(x: x, y: y, width: 2, height: 2)).fill()
                }
            }
        } else {
            let string = String(format: "%02d", number)
            text(string, at: NSPoint(x: 0, y: 12), font: serif(12), color: item.star && !item.done ? redInk : muted)
        }
        if editor == nil {
            for (index, line) in lines(width: bounds.width - 105).enumerated() {
                let y = 3 + CGFloat(index) * 30
                if item.star && !item.done {
                    NSColor(srgbRed: 0.90, green: 0.72, blue: 0.35, alpha: 0.42).setFill()
                    NSRect(x: 56, y: y + 14, width: min(bounds.width - 103, line.size().width + 3), height: 13).fill()
                }
                line.draw(at: NSPoint(x: 55, y: y))
            }
        }
        rule(from: NSPoint(x: 0, y: bounds.height - 1), to: NSPoint(x: bounds.width, y: bounds.height - 1),
             color: muted.withAlphaComponent(0.57), dotted: true)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .inVisibleRect, .activeAlways], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) { over = true; updateButtonVisibility() }
    override func mouseExited(with event: NSEvent) { over = false; updateButtonVisibility() }

    private func updateButtonVisibility() {
        star.isHidden = item.done || (!item.star && !over)
        delete.isHidden = !over
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        let location = convert(event.locationInWindow, from: nil)
        pressesGrip = location.x < 23 && !item.done
        dragMoved = false
        if pressesGrip { return }
        if (54..<(bounds.width - 43)).contains(location.x) {
            startEditing()
        } else {
            blank()
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard pressesGrip, let window else { return }
        dragMoved = true
        drag(window.convertPoint(toScreen: event.locationInWindow), false)
    }

    override func mouseUp(with event: NSEvent) {
        if pressesGrip, dragMoved, let window { drag(window.convertPoint(toScreen: event.locationInWindow), true) }
        pressesGrip = false
        dragMoved = false
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = NSMenu()
        let entries: [(String, Selector)] = [
            ("Edit", #selector(startEditing)),
            (item.done ? "Mark Incomplete" : "Complete", #selector(completePressed)),
            (item.star ? "Remove Star" : "Star", #selector(starPressed)),
            ("Delete", #selector(deletePressed)),
        ]
        for (title, action) in entries {
            let option = NSMenuItem(title: title, action: action, keyEquivalent: "")
            option.target = self
            menu.addItem(option)
        }
        return menu
    }

    @objc private func completePressed() { toggleDone() }
    @objc private func starPressed() { toggleStar() }
    @objc private func deletePressed() { remove() }

    @objc private func startEditing() {
        guard editor == nil else { return }
        let field = NSTextField(string: item.text)
        field.isEditable = true
        field.isSelectable = true
        field.isBordered = false
        field.isBezeled = false
        field.drawsBackground = true
        field.backgroundColor = paper
        field.focusRingType = .none
        field.font = taskFont
        field.textColor = blueInk
        field.delegate = self
        field.setAccessibilityLabel("Edit task")
        editor = field
        addSubview(field)
        needsLayout = true
        layoutSubtreeIfNeeded()
        needsDisplay = true
        window?.makeFirstResponder(field)
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
        if command == #selector(NSResponder.cancelOperation(_:)) {
            editor?.stringValue = item.text
            window?.makeFirstResponder(nil)
            return true
        }
        if command == #selector(NSResponder.insertNewline(_:)) {
            window?.makeFirstResponder(nil)
            return true
        }
        return false
    }

    func controlTextDidEndEditing(_ notification: Notification) {
        guard let editor else { return }
        rename(editor.stringValue)
        self.editor = nil
        editor.removeFromSuperview()
        needsDisplay = true
        // Defer changing row views until AppKit finishes closing the field editor.
        if editor.stringValue.trimmingCharacters(in: .whitespacesAndNewlines) != item.text {
            DispatchQueue.main.async { [finishEditing] in finishEditing() }
        }
    }
}

private final class PaperButton: NSButton {
    enum Kind { case check, star, delete }
    let kind: Kind
    var selected = false
    var onClick: () -> Void = {}
    override var isFlipped: Bool { true }

    init(kind: Kind) {
        self.kind = kind
        super.init(frame: .zero)
        isBordered = false
        focusRingType = .none
        target = self
        action = #selector(pressed)
    }

    required init?(coder: NSCoder) { nil }
    @objc private func pressed() { onClick() }

    override func draw(_ dirtyRect: NSRect) {
        switch kind {
        case .check:
            let circle = NSBezierPath(ovalIn: NSRect(x: 3.5, y: 4, width: 17, height: 17))
            circle.lineWidth = 1.2
            ink.setStroke()
            circle.stroke()
            if selected {
                let tick = NSBezierPath()
                tick.move(to: NSPoint(x: 6, y: 13))
                tick.line(to: NSPoint(x: 10, y: 17))
                tick.curve(to: NSPoint(x: 22, y: 4), controlPoint1: NSPoint(x: 14, y: 11), controlPoint2: NSPoint(x: 18, y: 6))
                tick.lineWidth = 2
                tick.lineCapStyle = .round
                blueInk.setStroke()
                tick.stroke()
            }
        case .star:
            let path = NSBezierPath()
            for index in 0..<10 {
                let angle = CGFloat(index) * .pi / 5 - .pi / 2
                let radius: CGFloat = index.isMultiple(of: 2) ? 7 : 3.2
                let point = NSPoint(x: 10.5 + cos(angle) * radius, y: 12 + sin(angle) * radius)
                if index == 0 { path.move(to: point) } else { path.line(to: point) }
            }
            path.close()
            (selected ? redInk : muted).setFill()
            path.fill()
        case .delete:
            text("×", at: NSPoint(x: 10.5, y: 3), font: .systemFont(ofSize: 14), color: muted, align: .center)
        }
    }
}
