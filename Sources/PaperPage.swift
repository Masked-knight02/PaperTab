import AppKit

final class PaperPage: NSView, NSTextFieldDelegate {
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    private let page: Page
    private let store: TaskStore
    private var update: () -> Void = {}
    var dismiss: () -> Void = {}
    var pageDrag: (NSPoint, NSPoint, Bool) -> Void = { _, _, _ in }
    var taskDrag: (NSPoint, String, Bool) -> Void = { _, _, _ in }
    private var movingPage = false
    private var mouseOrigin: NSPoint?

    private let scroll = NSScrollView()
    private let contents = FlippedView()
    private let input = NSTextField()
    private let clearButton = ClearButton(help: "Clear unfinished tasks and the draft on this page")
    private let avatar = AvatarView()
    private var pendingScroll: NSPoint?
    private var taskRows: [TaskRow] = []
    private let dateFormatter = DateFormatter()
    private let timeFormatter = DateFormatter()
    private var now = Date()

    init(page: Page, store: TaskStore) {
        self.page = page
        self.store = store
        super.init(frame: .zero)
        appearance = NSAppearance(named: .aqua)
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel(page == .today ? "Today" : "Tomorrow")
        configureClockFormat()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.scrollerStyle = .overlay
        scroll.autohidesScrollers = true
        scroll.automaticallyAdjustsContentInsets = false
        scroll.verticalScrollElasticity = .none
        scroll.documentView = contents
        contents.pressBlank = { [weak self] in self?.mouseDown(with: $0) }
        contents.dragBlank = { [weak self] in self?.mouseDragged(with: $0) }
        contents.releaseBlank = { [weak self] in self?.mouseUp(with: $0) }
        contents.add = { [weak self] in _ = self?.focusInput() }
        addSubview(scroll)

        input.isBordered = false
        input.isBezeled = false
        input.drawsBackground = false
        input.focusRingType = .none
        input.font = hand(25)
        input.textColor = blueInk
        input.placeholderString = page == .today ? "write a new to do…" : "plan something…"
        input.setAccessibilityLabel(page == .today ? "New Today task" : "New Tomorrow task")
        input.delegate = self
        input.target = self
        input.action = #selector(addTask)
        (input.cell as? NSTextFieldCell)?.sendsActionOnEndEditing = false
        clearButton.target = self
        clearButton.action = #selector(clearPending)
        if page == .today, let url = Bundle.main.url(forResource: "avatar", withExtension: "jpg") {
            avatar.image = NSImage(contentsOf: url)
            avatar.imageScaling = .scaleAxesIndependently
            avatar.wantsLayer = true
            avatar.layer?.cornerRadius = 20
            avatar.layer?.masksToBounds = true
            avatar.layer?.borderWidth = 1.5
            avatar.layer?.borderColor = NSColor.white.withAlphaComponent(0.88).cgColor
            avatar.frameCenterRotation = -8
            addSubview(avatar)
        }
    }

    required init?(coder: NSCoder) { nil }

    func configure(update: @escaping () -> Void) { self.update = update }

    @discardableResult
    func focusInput() -> Bool {
        scroll.contentView.scrollToVisible(input.frame)
        window?.makeKey()
        return window?.makeFirstResponder(input) ?? false
    }

    private func configureClockFormat() {
        dateFormatter.locale = .autoupdatingCurrent
        timeFormatter.locale = .autoupdatingCurrent
        dateFormatter.setLocalizedDateFormatFromTemplate("MMM d EEE")
        timeFormatter.setLocalizedDateFormatFromTemplate("j:mm")
    }

    func refreshClock() {
        now = Date()
        needsDisplay = true
    }

    func rebuild() {
        pendingScroll = scroll.contentView.bounds.origin
        contents.subviews.forEach { $0.removeFromSuperview() }
        taskRows.removeAll()
        let active = store.rows(on: page)
        let done = store.rows(on: page, completed: true)
        for (index, item) in active.enumerated() { addRow(for: item, number: index + 1) }
        contents.addSubview(input)
        if !done.isEmpty {
            let bar = DoneBar()
            bar.clear = { [weak self] in
                guard let self, self.store.clearTasks(on: self.page, completed: true) else { return }
                self.update()
            }
            contents.addSubview(bar)
            for (index, item) in done.enumerated() { addRow(for: item, number: active.count + index + 1) }
        }
        contents.addSubview(clearButton, positioned: .above, relativeTo: input)
        needsLayout = true
        layoutSubtreeIfNeeded()
        needsDisplay = true
    }

    private func addRow(for item: PaperTask, number: Int) {
        let row = TaskRow(item: item, number: number)
        row.toggleDone = { [weak self] in
            guard let self else { return }
            self.store.toggleDone(item.id)
            self.update()
            if self.page == .today, !item.done { self.bounceAvatar() }
        }
        row.toggleStar = { [weak self] in
            self?.store.toggleStar(item.id)
            self?.update()
        }
        row.remove = { [weak self] in
            self?.store.remove(item.id)
            self?.update()
        }
        row.rename = { [weak self] in self?.store.rename(item.id, to: $0) }
        row.finishEditing = { [weak self] in self?.update() }
        if !item.done { row.drag = { [weak self] in self?.taskDrag($0, item.id, $1) } }
        row.blank = { [weak self] in self?.dismiss() }
        taskRows.append(row)
        contents.addSubview(row)
    }

    private var listTop: CGFloat { page == .today ? 231 : 158 }

    override func layout() {
        super.layout()
        let width = bounds.width
        if page == .today { avatar.frame = NSRect(x: width - 92, y: 37, width: 62, height: 62) }
        scroll.frame = NSRect(x: 19, y: listTop, width: width - 38, height: max(1, bounds.height - listTop - 66))
        let listWidth = scroll.contentSize.width
        var y: CGFloat = 0
        for child in contents.subviews where child !== clearButton {
            if child === input {
                clearButton.frame = NSRect(x: listWidth - 50, y: y + 5, width: 50, height: 30)
                input.frame = NSRect(x: 55, y: y + 5, width: max(1, clearButton.frame.minX - 59), height: 30)
                y += 41
            } else if let row = child as? TaskRow {
                let height = row.height(for: listWidth)
                child.frame = NSRect(x: 0, y: y, width: listWidth, height: height)
                y += height
            } else {
                child.frame = NSRect(x: 0, y: y, width: listWidth, height: 47)
                y += 47
            }
        }
        if clearButton.frame.isEmpty {
            clearButton.frame = NSRect(x: listWidth - 50, y: y + 5, width: 50, height: 30)
        }
        contents.frame.size = NSSize(width: listWidth, height: max(y, scroll.contentSize.height))
        contents.addLine = input.frame.minY + 35
        if let origin = pendingScroll {
            pendingScroll = nil
            scroll.contentView.scroll(to: NSPoint(x: 0, y: min(origin.y, max(0, y - scroll.contentSize.height))))
            scroll.reflectScrolledClipView(scroll.contentView)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        drawPanelPaper(in: bounds)
        let w = bounds.width
        let h = bounds.height
        let isToday = page == .today
        let metaFont = NSFont.systemFont(ofSize: 9.5, weight: .semibold)
        let date = isToday ? now : Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now
        text(isToday ? "TO DO LIST" : "PLAN AHEAD", at: NSPoint(x: 19, y: 12), font: metaFont, kern: 1.7)
        text(dateFormatter.string(from: date), at: NSPoint(x: w - 19, y: 11), font: metaFont, kern: 0.8, align: .right)
        if isToday {
            text(timeFormatter.string(from: now), at: NSPoint(x: w / 2, y: 10), font: serif(13), align: .center)
        }
        if isToday, let holiday = HolidayName.forDate(now) {
            drawHoliday(holiday, width: w)
        }
        let title = isToday ? "Today" : "Tomorrow"
        let titleFont = serif(isToday ? 67 : 51)
        text(title, at: NSPoint(x: 17, y: 31), font: titleFont, kern: -2.8)
        let textWidth = NSAttributedString(string: title, attributes: [.font: titleFont, .kern: -2.8]).size().width
        text(".", at: NSPoint(x: 17 + textWidth, y: 31), font: titleFont, color: redInk)
        if isToday { drawProgress(width: w) }
        drawFlourish(in: NSRect(x: 15, y: isToday ? 193 : 118, width: w - 30, height: 36))
        if isToday {
            let instructions = [("1. Write", "anything at all"), ("2. Tick", "it off when it's done"), ("3. Repeat", "tomorrow")]
            for (index, pair) in instructions.enumerated() {
                let y = h - 55 + CGFloat(index) * 14
                let bold = NSFont.systemFont(ofSize: 9.5, weight: .semibold)
                text(pair.0, at: NSPoint(x: 21, y: y), font: bold)
                let after = 25 + (pair.0 as NSString).size(withAttributes: [.font: bold]).width
                text(pair.1, at: NSPoint(x: after, y: y), font: .systemFont(ofSize: 9.5))
            }
            let script = NSFont(name: "SnellRoundhand-Bold", size: 21) ?? serif(21, italic: true)
            text("Masterpiece", at: NSPoint(x: w - 21, y: h - 35), font: script, align: .right)
        } else {
            text("moves onto today at midnight", at: NSPoint(x: 19, y: h - 38), font: serif(14, italic: true), color: muted)
        }
    }

    private func drawProgress(width: CGFloat) {
        let counts = store.progress()
        let total = counts.remaining + counts.done
        let fraction = total == 0 ? 0 : Double(counts.done) / Double(total)
        text("PROGRESS", at: NSPoint(x: 19, y: 130), font: .systemFont(ofSize: 10, weight: .semibold), kern: 1.7)
        let percentFont = serif(14)
        let percentWidth = ("%" as NSString).size(withAttributes: [.font: percentFont]).width
        text("%", at: NSPoint(x: width - 19, y: 129), font: percentFont, align: .right)
        text("\(Int((fraction * 100).rounded()))", at: NSPoint(x: width - 19 - percentWidth, y: 117), font: serif(28), align: .right)
        for dot in 0..<24 {
            let x = 19 + CGFloat(dot) * (width - 47) / 23
            (dot < Int((fraction * 24).rounded()) ? ink : muted.withAlphaComponent(0.23)).setFill()
            NSBezierPath(ovalIn: NSRect(x: x, y: 153, width: 9, height: 9)).fill()
        }
        text("\(counts.done) of \(total) done today", at: NSPoint(x: 19, y: 169), font: serif(13, italic: true), color: muted)
    }

    private func drawHoliday(_ holiday: String, width: CGFloat) {
        let label = NSAttributedString(string: holiday, attributes: [
            .font: serif(14, italic: true),
            .foregroundColor: redInk,
        ])
        let size = label.size()
        let origin = NSPoint(x: width - 20 - size.width, y: 75)
        label.draw(at: origin)
        rule(from: NSPoint(x: origin.x, y: 94), to: NSPoint(x: width - 20, y: 94),
             color: redInk.withAlphaComponent(0.35))
    }

    @objc private func addTask() {
        guard store.add(input.stringValue, to: page) else { return }
        input.stringValue = ""
        update()
        _ = focusInput()
    }

    @objc private func clearPending() {
        guard store.clearTasks(on: page, completed: false) else { return }
        if input.currentEditor() != nil { window?.makeFirstResponder(nil) }
        input.stringValue = ""
        update()
    }

    private func bounceAvatar() {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion, let layer = avatar.layer else { return }
        let hop = CAKeyframeAnimation(keyPath: "transform.translation.y")
        hop.values = [0, -13, 0, -4, 0]
        hop.duration = 0.43
        hop.isAdditive = true
        layer.add(hop, forKey: "hop")
    }

    func setAvatarFloating(_ visible: Bool) {
        guard let layer = avatar.layer else { return }
        guard visible && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            layer.removeAnimation(forKey: "float")
            layer.removeAnimation(forKey: "hop")
            return
        }
        guard layer.animation(forKey: "float") == nil else { return }
        let float = CABasicAnimation(keyPath: "transform.translation.y")
        float.fromValue = 0
        float.toValue = -3
        float.duration = 2.4
        float.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        float.autoreverses = true
        float.repeatCount = .infinity
        float.isAdditive = true
        layer.add(float, forKey: "float")
    }

    func dropTarget(at point: NSPoint) -> (accepts: Bool, before: String?) {
        guard let window else { return (false, nil) }
        let location = scroll.convert(window.convertPoint(fromScreen: point), from: nil)
        guard scroll.bounds.contains(location) else { return (false, nil) }
        let documentPoint = contents.convert(location, from: scroll)
        let target = taskRows.first { !$0.item.done && $0.frame.midY > documentPoint.y }
        return (true, target?.item.id)
    }

    override func mouseDown(with event: NSEvent) {
        mouseOrigin = window?.convertPoint(toScreen: event.locationInWindow)
        movingPage = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let origin = mouseOrigin, let window else { return }
        let position = window.convertPoint(toScreen: event.locationInWindow)
        guard movingPage || abs(position.x - origin.x) >= 5 else { return }
        movingPage = true
        pageDrag(origin, position, false)
    }

    override func mouseUp(with event: NSEvent) {
        guard let origin = mouseOrigin else { return }
        defer { mouseOrigin = nil; movingPage = false }
        if movingPage, let window {
            pageDrag(origin, window.convertPoint(toScreen: event.locationInWindow), true)
        } else {
            dismiss()
        }
    }
}

private enum HolidayName {
    private static let solar: [String: String] = [
        "01-01": "元旦",
        "02-14": "情人节",
        "03-08": "妇女节",
        "04-01": "愚人节",
        "05-01": "劳动节",
        "06-01": "儿童节",
        "10-01": "国庆节",
        "12-24": "平安夜",
        "12-25": "圣诞节",
        "12-31": "跨年夜",
    ]

    private static let lunarNames: [String: String] = [
        "1-1": "春节",
        "1-2": "大年初二",
        "1-15": "元宵节",
        "5-5": "端午节",
        "7-7": "七夕",
        "8-15": "中秋节",
        "9-9": "重阳节",
        "12-8": "腊八节",
        "12-23": "小年",
        "12-24": "小年",
        "12-30": "除夕",
    ]

    static func forDate(_ date: Date) -> String? {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = .current
        let parts = gregorian.dateComponents([.month, .day], from: date)
        if let month = parts.month, let day = parts.day,
           let name = solar[String(format: "%02d-%02d", month, day)] {
            return name
        }

        var lunar = Calendar(identifier: .chinese)
        lunar.locale = Locale(identifier: "zh_CN")
        lunar.timeZone = .current
        let lunarParts = lunar.dateComponents([.month, .day], from: date)
        guard let month = lunarParts.month, let day = lunarParts.day else { return nil }
        if #available(macOS 14, *), lunar.dateComponents([.isLeapMonth], from: date).isLeapMonth == true {
            return nil
        }

        let key = "\(month)-\(day)"
        if let name = lunarNames[key] { return name }

        if month == 12, day == 29 {
            let tomorrow = gregorian.date(byAdding: .day, value: 1, to: date) ?? date
            let nextLunarMonth = lunar.component(.month, from: tomorrow)
            if nextLunarMonth == 1 { return "除夕" }
        }
        return nil
    }
}

private final class AvatarView: NSImageView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

final class FlippedView: NSView {
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    var pressBlank: (NSEvent) -> Void = { _ in }
    var dragBlank: (NSEvent) -> Void = { _ in }
    var releaseBlank: (NSEvent) -> Void = { _ in }
    var add: () -> Void = {}
    var addLine: CGFloat = 0 { didSet { needsDisplay = true } }
    private var pressingBlank = false

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        pressingBlank = !NSRect(x: 18, y: addLine - 39, width: 36, height: 39).contains(point)
        if pressingBlank { pressBlank(event) }
        else { add() }
    }

    override func mouseDragged(with event: NSEvent) {
        if pressingBlank { dragBlank(event) }
    }

    override func mouseUp(with event: NSEvent) {
        if pressingBlank { releaseBlank(event) }
        pressingBlank = false
    }

    override func draw(_ dirtyRect: NSRect) {
        text("+", at: NSPoint(x: 27, y: addLine - 29), font: .systemFont(ofSize: 16), color: muted)
        rule(from: NSPoint(x: 0, y: addLine), to: NSPoint(x: bounds.width, y: addLine),
             color: muted.withAlphaComponent(0.58), dotted: true)
    }
}

private final class ClearButton: NSButton {
    init(help: String) {
        super.init(frame: .zero)
        isBordered = false
        wantsLayer = true
        layer?.backgroundColor = redInk.withAlphaComponent(0.09).cgColor
        layer?.cornerRadius = 5
        attributedTitle = NSAttributedString(string: "CLEAR", attributes: [
            .font: NSFont.systemFont(ofSize: 10.5, weight: .semibold), .foregroundColor: redInk, .kern: 0.8,
        ])
        toolTip = help
        setAccessibilityLabel(help)
    }

    required init?(coder: NSCoder) { nil }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

private final class DoneBar: NSView {
    override var isFlipped: Bool { true }
    var clear: () -> Void = {}
    override func mouseDown(with event: NSEvent) { superview?.mouseDown(with: event) }
    override func mouseDragged(with event: NSEvent) { superview?.mouseDragged(with: event) }
    override func mouseUp(with event: NSEvent) { superview?.mouseUp(with: event) }
    private let button = ClearButton(help: "Clear completed tasks on this page")

    override init(frame: NSRect) {
        super.init(frame: frame)
        button.target = self
        button.action = #selector(clearPressed)
        addSubview(button)
    }

    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        button.frame = NSRect(x: bounds.width - 50, y: 24, width: 50, height: 21)
    }

    override func draw(_ dirtyRect: NSRect) {
        text("Done —", at: NSPoint(x: 0, y: 20), font: serif(20, italic: true))
        rule(from: NSPoint(x: 0, y: 46), to: NSPoint(x: bounds.width, y: 46), color: ink)
    }

    @objc private func clearPressed() { clear() }
}
