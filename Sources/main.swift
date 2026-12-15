import AppKit
import UniformTypeIdentifiers

final class PaperPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    var escape: () -> Void = {}
    var pendingOrderOut: Timer?

    override func cancelOperation(_ sender: Any?) { escape() }
}

final class TabView: NSView {
    override var isFlipped: Bool { true }
    let title: String
    let compact: Bool
    var count = 0 { didSet { if oldValue != count { needsDisplay = true } } }
    var toggle: () -> Void = {}
    var moveSide: (Side) -> Void = { _ in }
    var slide: (CGFloat, Bool) -> Void = { _, _ in }
    var canSlide: () -> Bool = { false }
    var hoverChanged: () -> Void = {}
    private(set) var hovered = false
    private var origin: NSPoint?
    private var slideStart: CGFloat?
    private var sliding = false
    private var tracking: NSTrackingArea?

    init(title: String, compact: Bool = false) {
        self.title = title
        self.compact = compact
        super.init(frame: .zero)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(title)
    }

    required init?(coder: NSCoder) { nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func accessibilityPerformPress() -> Bool { toggle(); return true }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        needsDisplay = true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .inVisibleRect, .activeAlways], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) { setHovered(true) }
    override func mouseExited(with event: NSEvent) { setHovered(false) }

    func setHovered(_ value: Bool) {
        guard hovered != value else { return }
        hovered = value
        hoverChanged()
    }

    override func draw(_ dirtyRect: NSRect) {
        drawPanelPaper(in: bounds, radius: 5, inset: 4)
        text("\(count)", at: NSPoint(x: bounds.midX, y: 11), font: serif(compact ? 18 : 21), align: .center)
        NSGraphicsContext.saveGraphicsState()
        let center = NSAffineTransform()
        center.translateX(by: bounds.midX + 5, yBy: bounds.midY + 1)
        center.rotate(byDegrees: 90)
        center.concat()
        text(title.uppercased(), at: .zero, font: .systemFont(ofSize: compact ? 8.5 : 9, weight: .semibold), kern: 1.8, align: .center)
        NSGraphicsContext.restoreGraphicsState()
        redInk.setFill()
        NSBezierPath(ovalIn: NSRect(x: bounds.midX - 2, y: bounds.height - 18, width: 4, height: 4)).fill()
    }

    override func mouseDown(with event: NSEvent) {
        origin = window?.convertPoint(toScreen: event.locationInWindow)
        slideStart = nil
        sliding = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let origin, let window else { return }
        let point = window.convertPoint(toScreen: event.locationInWindow)
        let dx = point.x - origin.x
        let dy = point.y - origin.y
        if !sliding, canSlide(), abs(dy) > 4, abs(dy) >= abs(dx) {
            sliding = true
            slideStart = origin.y
        }
        if sliding, let slideStart {
            slide(point.y - slideStart, false)
        }
    }

    override func mouseUp(with event: NSEvent) {
        let start = origin
        let wasSliding = sliding
        let slideOrigin = slideStart
        origin = nil
        slideStart = nil
        sliding = false
        if wasSliding, let slideOrigin, let window {
            let end = window.convertPoint(toScreen: event.locationInWindow)
            slide(end.y - slideOrigin, true)
            return
        }
        if let start, let window, let screen = window.screen {
            let end = window.convertPoint(toScreen: event.locationInWindow)
            if abs(start.x - end.x) > 20 {
                moveSide(end.x < screen.visibleFrame.midX ? .left : .right)
                return
            }
        }
        toggle()
    }
}

final class PaperApp: NSObject, NSApplicationDelegate {
    private let store: TaskStore
    private let today: PaperPage
    private let tomorrow: PaperPage
    private let todayTab = TabView(title: "Today")
    private let tomorrowTab = TabView(title: "Tomorrow", compact: true)
    private let todayPanel = PaperPanel()
    private let tomorrowPanel = PaperPanel()
    private let todayTabPanel = PaperPanel()
    private let tomorrowTabPanel = PaperPanel()
    private var screen: NSScreen?
    private var side: Side
    private var expanded: Bool
    private var expandedTomorrow: Bool
    private var outsideMouse: Any?
    private var localMouse: Any?
    private var menuItem: NSStatusItem?
    private var timer: Timer?
    private var dragging = false
    private var tabOffset: CGFloat
    private var tabDragBase: CGFloat?
    private var pageDrag: [(panel: PaperPanel, origin: NSPoint)] = []
    private var modal = false

    init(store: TaskStore) {
        self.store = store
        side = store.notebook.side
        expanded = store.notebook.open
        expandedTomorrow = store.notebook.open && (store.notebook.openT ?? false)
        tabOffset = CGFloat(store.notebook.tabOffset ?? 0)
        today = PaperPage(page: .today, store: store)
        tomorrow = PaperPage(page: .tomorrow, store: store)
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Only redraw the clocks on time changes and while a page is visible.
        NotificationCenter.default.addObserver(self, selector: #selector(screenChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(clockTick),
                                                           name: NSWorkspace.didWakeNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(updateAvatarMotion),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        for name in [Notification.Name.NSSystemClockDidChange, .NSSystemTimeZoneDidChange, NSLocale.currentLocaleDidChangeNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(clockTick), name: name, object: nil)
        }
        configure(todayPanel, view: today)
        configure(tomorrowPanel, view: tomorrow)
        configure(todayTabPanel, view: todayTab)
        configure(tomorrowTabPanel, view: tomorrowTab)
        today.configure { [weak self] in self?.refresh() }
        tomorrow.configure { [weak self] in self?.refresh() }
        for page in [today, tomorrow] {
            page.dismiss = { [weak self] in self?.setDrawer(false) }
            page.pageDrag = { [weak self] start, position, finished in
                self?.dragPages(from: start, to: position, finished: finished)
            }
            page.taskDrag = { [weak self] position, id, finished in self?.dragTask(at: position, id: id, finished: finished) }
        }
        todayTab.toggle = { [weak self] in self?.toggleToday() }
        tomorrowTab.toggle = { [weak self] in self?.toggleTomorrow() }
        todayTab.moveSide = { [weak self] in self?.move(to: $0) }
        tomorrowTab.moveSide = { [weak self] in self?.move(to: $0) }
        for tab in [todayTab, tomorrowTab] {
            tab.slide = { [weak self] delta, finished in self?.slideTabs(by: delta, finished: finished) }
            tab.canSlide = { [weak self] in self?.expanded == false }
        }
        todayTab.hoverChanged = { [weak self] in self?.layoutTabs(animated: true) }
        tomorrowTab.hoverChanged = { [weak self] in self?.layoutTabs(animated: true) }
        createMenu()
        store.reportError = { [weak self] error in
            DispatchQueue.main.async { self?.showError("Couldn’t save the notebook", error: error) }
        }
        refresh()
        screenChanged()
        clockTick()
        if let error = store.launchError { showError("Couldn’t read the notebook", error: error) }
    }

    private func configure(_ panel: PaperPanel, view: NSView) {
        panel.styleMask = [.borderless, .nonactivatingPanel]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.becomesKeyOnlyIfNeeded = true
        panel.contentView = view
        panel.escape = { [weak self] in self?.setDrawer(false) }
        view.autoresizingMask = [.width, .height]
        panel.title = view.accessibilityLabel() ?? "PaperTab"
    }

    private func createMenu() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "checklist", accessibilityDescription: "PaperTab")
        item.button?.image?.isTemplate = true
        item.button?.toolTip = "PaperTab"
        let menu = NSMenu()
        let entries: [(String, Selector, String)] = [
            ("Show / Hide Today", #selector(toggleToday), ""),
            ("Show / Hide Tomorrow", #selector(toggleTomorrow), ""),
            ("New Task", #selector(newTask), "n"),
            ("Move to Other Side", #selector(switchSide), ""),
            ("Import Notebook…", #selector(importNotebook), ""),
            ("Quit PaperTab", #selector(quit), "q"),
        ]
        for (index, entry) in entries.enumerated() {
            if index == 3 || index == 5 { menu.addItem(.separator()) }
            let option = NSMenuItem(title: entry.0, action: entry.1, keyEquivalent: entry.2)
            option.target = self
            menu.addItem(option)
        }
        item.menu = menu
        todayTab.menu = menu.copy() as? NSMenu
        tomorrowTab.menu = menu.copy() as? NSMenu
        menuItem = item
    }

    @objc private func toggleToday() { setDrawer(!expanded) }
    @objc private func toggleTomorrow() { setDrawer(true, tomorrow: !expandedTomorrow) }
    @objc private func switchSide() { move(to: side == .left ? .right : .left) }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func newTask() {
        setDrawer(true, tomorrow: expandedTomorrow)
        todayPanel.makeKey()
        _ = today.focusInput()
    }

    private func move(to newSide: Side) {
        side = newSide
        if let current = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) { screen = current }
        setDrawer(true, tomorrow: expandedTomorrow)
    }

    private func setDrawer(_ open: Bool, tomorrow: Bool = false) {
        guard !modal else { return }
        if !open { todayPanel.makeFirstResponder(nil) }
        if !open || !tomorrow { tomorrowPanel.makeFirstResponder(nil) }
        expanded = open
        expandedTomorrow = open && tomorrow
        store.setDrawer(side: side, open: expanded, tomorrow: expandedTomorrow)
        if open { clockTick() }
        layoutWindows(animated: true)
        updateOutsideMonitor()
        updateAvatarMotion()
    }

    @objc private func screenChanged() {
        let screenNumber = NSDeviceDescriptionKey("NSScreenNumber")
        if let identifier = screen?.deviceDescription[screenNumber] as? NSNumber,
           let refreshed = NSScreen.screens.first(where: { ($0.deviceDescription[screenNumber] as? NSNumber) == identifier }) {
            self.screen = refreshed
        } else {
            screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main
        }
        layoutWindows(animated: false)
        updateOutsideMonitor()
        updateAvatarMotion()
    }

    @objc private func updateAvatarMotion() { today.setAvatarFloating(expanded) }

    private func updateOutsideMonitor() {
        if expanded {
            guard outsideMouse == nil else { return }
            let mask: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
            outsideMouse = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] _ in
                self?.dismissOutsideClick(at: NSEvent.mouseLocation)
            }
            localMouse = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
                if let self, event.window?.contentView !== self.today, event.window?.contentView !== self.tomorrow,
                   event.window?.contentView !== self.todayTab, event.window?.contentView !== self.tomorrowTab,
                   let window = event.window, window.level < .statusBar, window !== self.menuItem?.button?.window {
                    self.dismissOutsideClick(at: window.convertPoint(toScreen: event.locationInWindow))
                }
                return event
            }
        } else {
            if let outsideMouse { NSEvent.removeMonitor(outsideMouse) }
            if let localMouse { NSEvent.removeMonitor(localMouse) }
            outsideMouse = nil
            localMouse = nil
        }
    }

    private func dismissOutsideClick(at point: NSPoint) {
        guard expanded, !dragging, pageDrag.isEmpty, !modal else { return }
        guard ![todayPanel, tomorrowPanel, todayTabPanel, tomorrowTabPanel].contains(where: {
            $0.isVisible && $0.frame.contains(point)
        }) else { return }
        // The originating app still receives the click through the normal window system.
        setDrawer(false)
    }

    private var dockFrame: NSRect? {
        guard let frame = screen?.visibleFrame else { return nil }
        let width = min(322, (frame.width - 104) / 2)
        let height = min(716, frame.height - 28)
        let margin: CGFloat = 13
        let y = (frame.midY - height / 2).rounded()
        let x = side == .left ? frame.minX + margin : frame.maxX - width - margin
        return NSRect(x: x, y: y, width: width, height: height)
    }

    private func tomorrowFrame(beside frame: NSRect) -> NSRect {
        frame.offsetBy(dx: (side == .left ? 1 : -1) * (frame.width + 8), dy: 0)
    }

    private let tabSpacing: CGFloat = 22

    private func tabMetrics() -> (top: CGFloat, todayHeight: CGFloat, tomorrowHeight: CGFloat)? {
        guard let dock = dockFrame else { return nil }
        return (dock.maxY - min(100, dock.height * 0.15),
                min(137, dock.height * 0.28),
                min(119, dock.height * 0.25))
    }

    private func clampTabOffset(_ offset: CGFloat) -> CGFloat {
        guard let metrics = tabMetrics(), let screenFrame = screen?.visibleFrame else { return offset }
        let margin: CGFloat = 8
        let upper = screenFrame.maxY - margin - metrics.top
        let lower = screenFrame.minY + margin - metrics.top + metrics.todayHeight + tabSpacing + metrics.tomorrowHeight
        guard lower <= upper else { return 0 }
        return min(max(offset, lower), upper)
    }

    private func slideTabs(by delta: CGFloat, finished: Bool) {
        if tabDragBase == nil { tabDragBase = tabOffset }
        if finished {
            let end = clampTabOffset((tabDragBase ?? tabOffset) + delta)
            tabDragBase = nil
            tabOffset = end
            layoutTabs(animated: false)
            store.setTabOffset(Double(end))
        } else {
            tabOffset = clampTabOffset((tabDragBase ?? tabOffset) + delta)
            layoutTabs(animated: false)
        }
    }

    private func layoutTabs(animated: Bool) {
        guard pageDrag.isEmpty, let dock = dockFrame, let screenFrame = screen?.visibleFrame, let metrics = tabMetrics() else { return }
        let outerPage = expandedTomorrow ? tomorrowFrame(beside: dock) : dock
        let edge: CGFloat
        if expanded {
            edge = side == .left ? outerPage.maxX - 2 : outerPage.minX + 2
        } else {
            edge = side == .left ? screenFrame.minX : screenFrame.maxX
        }
        tabOffset = clampTabOffset(tabOffset)
        let top = metrics.top + tabOffset
        let tomorrowTop = top - metrics.todayHeight - tabSpacing
        let animate = animated && tabDragBase == nil
        for (tab, panel, top, height) in [(todayTab, todayTabPanel, top, metrics.todayHeight),
                                         (tomorrowTab, tomorrowTabPanel, tomorrowTop, metrics.tomorrowHeight)] {
            let width: CGFloat = (tab.compact ? 31 : 36) + (tab.hovered ? 5 : 0)
            let x = side == .left ? edge : edge - width
            let frame = NSRect(x: x, y: top - height, width: width, height: height)
            if panel.frame != frame || !panel.isVisible {
                setFrame(panel, to: frame, visible: true, animated: animate)
            }
        }
    }

    private func layoutWindows(animated: Bool) {
        guard let dock = dockFrame, let screenFrame = screen?.visibleFrame else { return }
        layoutTabs(animated: animated)
        var closed = dock
        closed.origin.x = side == .left ? screenFrame.minX - dock.width - 10 : screenFrame.maxX + 10
        setFrame(todayPanel, to: expanded ? dock : closed, visible: expanded, animated: animated)
        let target = expandedTomorrow ? tomorrowFrame(beside: dock) : expanded ? dock : closed
        setFrame(tomorrowPanel, to: target, visible: expandedTomorrow, animated: animated)
    }

    private func dragPages(from start: NSPoint, to position: NSPoint, finished: Bool) {
        if pageDrag.isEmpty {
            let panels = expandedTomorrow ? [todayPanel, tomorrowPanel] : [todayPanel]
            pageDrag = (panels + [todayTabPanel, tomorrowTabPanel]).map { ($0, $0.frame.origin) }
        }
        for (panel, origin) in pageDrag {
            panel.setFrameOrigin(NSPoint(x: origin.x + position.x - start.x, y: origin.y))
        }
        if finished {
            pageDrag.removeAll()
            if let destination = NSScreen.screens.first(where: { $0.frame.contains(position) }) { screen = destination }
            if let midpoint = screen?.visibleFrame.midX { side = position.x < midpoint ? .left : .right }
            setDrawer(true, tomorrow: expandedTomorrow)
        }
    }

    private func setFrame(_ panel: PaperPanel, to frame: NSRect, visible: Bool, animated: Bool) {
        panel.pendingOrderOut?.invalidate()
        panel.pendingOrderOut = nil
        let animate = animated && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let wasVisible = panel.isVisible
        if !wasVisible && !visible { panel.setFrame(frame, display: false); return }
        if !wasVisible && visible {
            if !animate || !panel.frame.size.equalTo(frame.size) { panel.setFrame(frame, display: true) }
            panel.orderFrontRegardless()
        }
        if animate {
            let duration = 0.24
            NSAnimationContext.runAnimationGroup { context in
                context.duration = duration
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().setFrame(frame, display: true)
            }
            if !visible {
                let orderOut = Timer(timeInterval: duration, repeats: false) { [weak panel] _ in
                    panel?.orderOut(nil)
                    panel?.pendingOrderOut = nil
                }
                panel.pendingOrderOut = orderOut
                RunLoop.main.add(orderOut, forMode: .common)
            }
        } else {
            panel.setFrame(frame, display: visible)
            if !visible { panel.orderOut(nil) }
        }
    }

    private func refresh() {
        today.rebuild()
        tomorrow.rebuild()
        todayTab.count = store.rows(on: .today).count
        tomorrowTab.count = store.rows(on: .tomorrow).count
    }

    @objc private func clockTick() {
        if store.synchronizeDay() { refresh() }
        if expanded { today.refreshClock() }
        if expandedTomorrow { tomorrow.refreshClock() }
        timer?.invalidate()
        let seconds = Date().timeIntervalSinceReferenceDate
        let interval = 60 - seconds.truncatingRemainder(dividingBy: 60) + 0.03
        let tick = Timer(timeInterval: interval, target: self, selector: #selector(clockTick), userInfo: nil, repeats: false)
        tick.tolerance = 0.4
        RunLoop.main.add(tick, forMode: .common)
        timer = tick
    }

    private func dragTask(at position: NSPoint, id: String, finished: Bool) {
        dragging = !finished
        guard finished else { return }
        if expandedTomorrow {
            let target = tomorrow.dropTarget(at: position)
            if target.accepts { store.move(id, to: .tomorrow, before: target.before); refresh(); return }
        }
        let target = today.dropTarget(at: position)
        if target.accepts { store.move(id, to: .today, before: target.before); refresh() }
    }

    @objc private func importNotebook() {
        modal = true
        defer { modal = false }
        NSApp.activate(ignoringOtherApps: true)
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.json]
        picker.message = "Importing replaces the current notebook."
        guard picker.runModal() == .OK, let url = picker.url else { return }
        do {
            let imported = try TaskStore.read(url)
            try store.replace(with: imported)
            side = imported.side
            expanded = imported.open
            expandedTomorrow = imported.open && (imported.openT ?? false)
            tabOffset = CGFloat(imported.tabOffset ?? 0)
            refresh()
            screenChanged()
        } catch { showError("Couldn’t import the notebook", error: error) }
    }

    private func showError(_ title: String, error: Error) {
        let wasModal = modal
        modal = true
        defer { modal = wasModal }
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = error.localizedDescription
        alert.runModal()
    }
}

registerHandwriting()
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let dataURL = ProcessInfo.processInfo.environment["PAPERTAB_NOTEBOOK_PATH"].map { URL(fileURLWithPath: $0) }
let controller = PaperApp(store: TaskStore(file: dataURL ?? TaskStore.defaultURL))
app.delegate = controller
app.run()
