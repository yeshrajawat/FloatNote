import AppKit
import ServiceManagement

// Borderless panels refuse keyboard focus by default; the note needs it for typing.
final class KeyPanel: NSPanel {
    var onEscape: () -> Void = {}
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { onEscape() }

    /// Returns false when there is nothing to undo.
    var onUndo: () -> Bool = { false }
    // Cmd-Z restores a deleted item, unless text is being edited: then it undoes typing.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
           event.charactersIgnoringModifiers == "z", !(firstResponder is NSTextView), onUndo() { return true }
        return super.performKeyEquivalent(with: event)
    }
}

func makePanel(size: NSSize, resizable: Bool = false) -> KeyPanel {
    var style: NSWindow.StyleMask = [.borderless, .nonactivatingPanel]
    if resizable { style.insert(.resizable) }
    let p = KeyPanel(contentRect: NSRect(origin: .zero, size: size),
                     styleMask: style, backing: .buffered, defer: false)
    p.level = .floating
    p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
    p.hidesOnDeactivate = false
    p.isOpaque = false
    p.backgroundColor = .clear
    p.hasShadow = true
    p.isReleasedWhenClosed = false
    return p
}

/// See-through blurred background. Lower alphaValue means more transparent.
func makeGlass(frame: NSRect, radius: CGFloat) -> NSView {
    let v = NSVisualEffectView(frame: frame)
    v.material = .hudWindow
    v.blendingMode = .behindWindow
    v.state = .active
    v.alphaValue = 0.7
    v.autoresizingMask = [.width, .height]
    v.wantsLayer = true
    v.layer?.cornerRadius = radius
    v.layer?.masksToBounds = true
    return v
}

/// Moving gradient outline that shows the note has something in it.
final class RingView: NSView {
    let gradient = CAGradientLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        gradient.type = .conic
        gradient.frame = bounds
        gradient.startPoint = CGPoint(x: 0.5, y: 0.5)
        gradient.endPoint = CGPoint(x: 0.5, y: 0)
        // First and last colours match so the loop has no seam.
        let red = NSColor(srgbRed: 1.00, green: 0.15, blue: 0.20, alpha: 1)
        let blue = NSColor(srgbRed: 0.10, green: 0.40, blue: 1.00, alpha: 1)
        gradient.colors = [red, blue, red].map(\.cgColor)
        let ring = CAShapeLayer()
        ring.path = CGPath(ellipseIn: bounds.insetBy(dx: 1.25, dy: 1.25), transform: nil)
        ring.fillColor = nil
        ring.strokeColor = .black
        ring.lineWidth = 2.5
        gradient.mask = ring
        layer?.addSublayer(gradient)
        isHidden = true
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ on: Bool) {
        guard on == isHidden else { return }
        isHidden = !on
        gradient.removeAnimation(forKey: "spin")
        guard on, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let spin = CABasicAnimation(keyPath: "transform.rotation.z")
        spin.fromValue = 0
        spin.toValue = -2 * Double.pi
        spin.duration = 4
        spin.repeatCount = .infinity
        spin.isRemovedOnCompletion = false
        spin.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
        gradient.add(spin, forKey: "spin")
    }
}

/// The round button: a click toggles the note, a drag moves it.
final class BubbleView: NSView {
    var onClick: () -> Void = {}
    var onMove: () -> Void = {}
    var onDrop: () -> Void = {}
    let ring = RingView(frame: NSRect(x: 0, y: 0, width: 36, height: 36))
    private let icon = NSImageView(frame: NSRect(x: 0, y: 0, width: 36, height: 36))
    private let countLabel = NSTextField(labelWithString: "0")
    /// Number of items: shown in place of the pencil, with the moving outline.
    var count = 0 {
        didSet {
            countLabel.stringValue = "\(count)"
            countLabel.isHidden = count == 0
            icon.isHidden = count > 0
            ring.show(count > 0)
        }
    }
    private var startMouse = NSPoint.zero
    private var startOrigin = NSPoint.zero
    private var dragged = false

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        addSubview(makeGlass(frame: bounds, radius: bounds.width / 2))
        icon.image = NSImage(systemSymbolName: "pencil", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 14, weight: .regular))
        icon.contentTintColor = .labelColor
        addSubview(icon)
        countLabel.font = .monospacedDigitSystemFont(ofSize: 14, weight: .medium)
        countLabel.alignment = .center
        countLabel.sizeToFit()
        countLabel.frame = NSRect(x: 0, y: (bounds.height - countLabel.frame.height) / 2,
                                  width: bounds.width, height: countLabel.frame.height)
        countLabel.isHidden = true
        addSubview(countLabel)
        addSubview(ring)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    // Take every click here instead of letting the glass or icon receive it.
    override func hitTest(_ point: NSPoint) -> NSView? { frame.contains(point) ? self : nil }

    override func mouseDown(with event: NSEvent) {
        startMouse = NSEvent.mouseLocation
        startOrigin = window?.frame.origin ?? .zero
        dragged = false
    }

    override func mouseDragged(with event: NSEvent) {
        let now = NSEvent.mouseLocation
        let dx = now.x - startMouse.x, dy = now.y - startMouse.y
        if !dragged && hypot(dx, dy) < 4 { return }
        dragged = true
        window?.setFrameOrigin(NSPoint(x: startOrigin.x + dx, y: startOrigin.y + dy))
        onMove()
    }

    override func mouseUp(with event: NSEvent) {
        if dragged { onDrop() } else { onClick() }
    }

    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .button }
    override func accessibilityLabel() -> String? { "Notes, \(count) items" }
    override func accessibilityPerformPress() -> Bool { onClick(); return true }
}

/// Works on the first click even when the note does not have keyboard focus.
final class IconButton: NSButton {
    private var onPress: () -> Void = {}

    convenience init(symbol: String, label: String, size: CGFloat, onPress: @escaping () -> Void) {
        self.init(frame: .zero)
        self.onPress = onPress
        image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)?
            .withSymbolConfiguration(.init(pointSize: size, weight: .regular))
        isBordered = false
        toolTip = label
        target = self
        action = #selector(press)
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: 24).isActive = true
        heightAnchor.constraint(equalToConstant: 24).isActive = true
    }

    convenience init(title: String, label: String, onPress: @escaping () -> Void) {
        self.init(frame: .zero)
        self.onPress = onPress
        self.title = title
        font = .systemFont(ofSize: 12, weight: .medium)
        isBordered = false
        contentTintColor = .controlAccentColor
        toolTip = label
        target = self
        action = #selector(press)
    }

    @objc private func press() { onPress() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Editable text that wraps and grows taller as you type.
final class ItemField: NSTextField {
    private var lastWidth: CGFloat = 0

    override var intrinsicContentSize: NSSize {
        guard bounds.width > 0, let sizing = cell?.copy() as? NSTextFieldCell else { return super.intrinsicContentSize }
        sizing.stringValue = stringValue.isEmpty ? " " : stringValue
        let size = sizing.cellSize(forBounds: NSRect(x: 0, y: 0, width: bounds.width, height: 100_000))
        return NSSize(width: NSView.noIntrinsicMetric, height: ceil(size.height))
    }

    override func layout() {
        super.layout()
        if bounds.width != lastWidth {
            lastWidth = bounds.width
            invalidateIntrinsicContentSize()
        }
    }

    override func textDidChange(_ notification: Notification) {
        super.textDidChange(notification)
        invalidateIntrinsicContentSize()
    }
}

/// One item: number, text, delete button.
final class ItemRow: NSView {
    let number = NSTextField(labelWithString: "1.")
    let field = ItemField(string: "")
    var deleteButton: IconButton!
    var text: String { field.stringValue }
    var isBlank: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    init(text: String, onDelete: @escaping (ItemRow) -> Void) {
        super.init(frame: .zero)
        deleteButton = IconButton(symbol: "trash", label: "Delete item", size: 12) { [weak self] in
            if let self { onDelete(self) }
        }
        deleteButton.contentTintColor = .secondaryLabelColor
        number.font = .monospacedDigitSystemFont(ofSize: 14, weight: .regular)
        number.textColor = .secondaryLabelColor
        number.alignment = .right
        field.stringValue = text
        field.font = .systemFont(ofSize: 14)
        field.textColor = .labelColor
        field.placeholderString = "New item"
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.usesSingleLineMode = false
        field.lineBreakMode = .byWordWrapping
        field.cell?.wraps = true
        field.cell?.isScrollable = false
        for v in [number, field, deleteButton!] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        field.setContentHuggingPriority(.required, for: .vertical)
        field.setContentCompressionResistancePriority(.required, for: .vertical)
        NSLayoutConstraint.activate([
            number.leadingAnchor.constraint(equalTo: leadingAnchor),
            number.widthAnchor.constraint(equalToConstant: 26),
            number.firstBaselineAnchor.constraint(equalTo: field.firstBaselineAnchor),
            field.leadingAnchor.constraint(equalTo: number.trailingAnchor, constant: 4),
            field.trailingAnchor.constraint(equalTo: deleteButton.leadingAnchor, constant: -4),
            field.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            field.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
            deleteButton.trailingAnchor.constraint(equalTo: trailingAnchor),
            deleteButton.centerYAnchor.constraint(equalTo: number.centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("not used") }
}

/// Lays items out from the top of the scroll area.
final class ItemStack: NSStackView {
    override var isFlipped: Bool { true }
}

final class App: NSObject, NSApplicationDelegate, NSTextFieldDelegate, NSMenuDelegate {
    let bubble = makePanel(size: NSSize(width: 36, height: 36))
    let note = makePanel(size: NSSize(width: 320, height: 360), resizable: true)
    let bubbleView = BubbleView(frame: NSRect(x: 0, y: 0, width: 36, height: 36))
    let stack = ItemStack()
    let header = NSTextField(labelWithString: "")
    var addButton: IconButton!
    var undoButton: IconButton!
    /// Items deleted since the note was opened, most recent last.
    var deleted: [(text: String, index: Int)] = [] {
        didSet { undoButton.isHidden = deleted.isEmpty }
    }
    var rows: [ItemRow] { stack.arrangedSubviews.compactMap { $0 as? ItemRow } }
    let defaults = UserDefaults.standard
    let reminderInterval: TimeInterval = 60 * 60
    lazy var nextReminder = Date().addingTimeInterval(reminderInterval)
    var reminderTimer: Timer?
    let pauseItem = NSMenuItem(title: "Pause Reminders", action: #selector(togglePause), keyEquivalent: "")
    let loginItem = NSMenuItem(title: "Open at Login", action: #selector(toggleLogin), keyEquivalent: "")

    var folder: URL {
        ProcessInfo.processInfo.environment["FLOATNOTE_DIR"].map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("FloatNote")
    }
    var itemsFile: URL { folder.appendingPathComponent("items.json") }
    /// The single text note from earlier versions. Read once, never changed.
    var oldNoteFile: URL { folder.appendingPathComponent("note.txt") }

    func applicationDidFinishLaunching(_ n: Notification) {
        buildMainMenu()
        buildNote()
        buildBubble()
        loadItems()
        enableLoginOnFirstLaunch()
        // Checks the clock rather than running one long timer, which would pause during sleep.
        nextReminder = Date().addingTimeInterval(reminderInterval)
        reminderTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            self?.checkReminder()
        }
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    // MARK: Setup

    func buildBubble() {
        bubbleView.onClick = { [weak self] in self?.toggle() }
        bubbleView.onMove = { [weak self] in self?.placeNote() }
        bubbleView.onDrop = { [weak self] in self?.screensChanged() }
        bubbleView.toolTip = "Click to open or close, drag to move, right-click for options"
        let menu = NSMenu()
        menu.delegate = self
        pauseItem.target = self
        menu.addItem(pauseItem)
        loginItem.target = self
        menu.addItem(loginItem)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit FloatNote", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        bubbleView.menu = menu
        bubble.contentView = bubbleView

        if let saved = defaults.string(forKey: "bubbleOrigin") {
            bubble.setFrameOrigin(NSPointFromString(saved))
        } else if let s = NSScreen.main?.visibleFrame {
            bubble.setFrameOrigin(NSPoint(x: s.maxX - 76, y: s.midY))
        }
        screensChanged()
        bubble.orderFrontRegardless()
    }

    func buildNote() {
        let box = NSView(frame: NSRect(x: 0, y: 0, width: 320, height: 360))
        box.addSubview(makeGlass(frame: box.bounds, radius: 12))

        header.font = .systemFont(ofSize: 12, weight: .medium)
        header.textColor = .secondaryLabelColor
        addButton = IconButton(symbol: "plus", label: "Add item", size: 15) { [weak self] in self?.addItem() }
        undoButton = IconButton(title: "Undo", label: "Restore the last deleted item") { [weak self] in self?.undoDelete() }
        undoButton.isHidden = true

        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.documentView = stack
        for v in [header, undoButton!, addButton!, scroll] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            box.addSubview(v)
        }
        NSLayoutConstraint.activate([
            header.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 14),
            header.centerYAnchor.constraint(equalTo: addButton.centerYAnchor),
            undoButton.trailingAnchor.constraint(equalTo: addButton.leadingAnchor, constant: -8),
            undoButton.centerYAnchor.constraint(equalTo: addButton.centerYAnchor),
            addButton.topAnchor.constraint(equalTo: box.topAnchor, constant: 10),
            addButton.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12),
            scroll.topAnchor.constraint(equalTo: addButton.bottomAnchor, constant: 6),
            scroll.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 4),
            scroll.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12),
            scroll.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -10),
            stack.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            stack.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor),
        ])
        note.onUndo = { [weak self] in
            guard let self, !self.deleted.isEmpty else { return false }
            self.undoDelete()
            return true
        }
        note.onEscape = { [weak self] in self?.closeNote() }
        note.contentView = box
        note.minSize = NSSize(width: 200, height: 140)
        if let saved = defaults.string(forKey: "noteSize") {
            note.setContentSize(NSSizeFromString(saved))
        }
    }

    // There is no visible menu bar, but Cmd-C/V/X/A/Z are dispatched through this menu.
    func buildMainMenu() {
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let item = NSMenuItem()
        item.submenu = edit
        let main = NSMenu()
        main.addItem(item)
        NSApp.mainMenu = main
    }

    // MARK: Open and close

    func toggle() {
        if note.isVisible { closeNote(); return }
        placeNote()
        note.makeKeyAndOrderFront(nil)
        note.orderFrontRegardless()
        if rows.isEmpty { addItem() } else { focus(rows.last!) }
    }

    // MARK: Items

    var filledRows: [ItemRow] { rows.filter { !$0.isBlank } }

    @discardableResult
    func insertRow(_ text: String, at index: Int) -> ItemRow {
        let row = ItemRow(text: text) { [weak self] in self?.delete($0) }
        row.field.delegate = self
        row.translatesAutoresizingMaskIntoConstraints = false
        stack.insertArrangedSubview(row, at: index)
        row.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        refresh()
        return row
    }

    /// Adds an empty item, after the given one or at the end. Reuses one that is still empty.
    func addItem(after row: ItemRow? = nil) {
        if let blank = rows.first(where: \.isBlank) { focus(blank); return }
        let index = row.flatMap { rows.firstIndex(of: $0) }.map { $0 + 1 } ?? rows.count
        focus(insertRow("", at: index))
    }

    func focus(_ row: ItemRow) {
        note.makeKey()
        note.contentView?.layoutSubtreeIfNeeded()
        note.makeFirstResponder(row.field)
        row.field.currentEditor()?.selectedRange = NSRange(location: (row.text as NSString).length, length: 0)
        row.scrollToVisible(row.bounds)
    }

    func delete(_ row: ItemRow) {
        note.makeFirstResponder(nil)
        if !row.isBlank, let index = rows.firstIndex(of: row) { deleted.append((row.text, index)) }
        row.removeFromSuperview()
        refresh()
        save()
    }

    /// Puts the last deleted item back where it was. Repeat to restore earlier ones.
    func undoDelete() {
        guard let last = deleted.popLast() else { return }
        let row = insertRow(last.text, at: min(last.index, rows.count))
        save()
        note.contentView?.layoutSubtreeIfNeeded()
        row.scrollToVisible(row.bounds)
    }

    /// Updates the numbers, the header and the button to match the list.
    func refresh() {
        for (i, row) in rows.enumerated() { row.number.stringValue = "\(i + 1)." }
        let count = filledRows.count
        header.stringValue = count == 1 ? "1 item" : "\(count) items"
        bubbleView.count = count
    }

    func controlTextDidChange(_ n: Notification) {
        refresh()
        save()
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.insertNewline(_:)):
            addItem(after: control.superview as? ItemRow)
            return true
        case #selector(NSResponder.cancelOperation(_:)):
            closeNote()
            return true
        default:
            return false
        }
    }

    /// Opens a non-empty note an hour after it was last closed, without taking keyboard focus.
    func checkReminder() {
        guard !defaults.bool(forKey: "remindersPaused"), Date() >= nextReminder, !note.isVisible, !filledRows.isEmpty else { return }
        placeNote()
        note.orderFrontRegardless()
    }

    func closeNote() {
        nextReminder = Date().addingTimeInterval(reminderInterval)
        defaults.set(NSStringFromSize(note.frame.size), forKey: "noteSize")
        note.makeFirstResponder(nil)
        note.orderOut(nil)
        deleted = []
        rows.filter(\.isBlank).forEach { $0.removeFromSuperview() }
        refresh()
    }

    /// Puts the note beside the bubble, on whichever side has room.
    func placeNote() {
        let b = bubble.frame
        guard let s = (bubble.screen ?? NSScreen.main)?.visibleFrame else { return }
        let size = NSSize(width: min(note.frame.width, s.width - 80),
                          height: min(note.frame.height, s.height - 16))
        var x = b.minX - size.width - 10
        if x < s.minX { x = b.maxX + 10 }
        let y = max(s.minY + 8, min(b.maxY - size.height, s.maxY - size.height - 8))
        note.setFrame(NSRect(origin: NSPoint(x: x, y: y), size: size), display: true)
    }

    /// Keeps the bubble reachable after a drag or a display change.
    @objc func screensChanged() {
        guard let s = (bubble.screen ?? NSScreen.main)?.visibleFrame else { return }
        let f = bubble.frame
        let p = NSPoint(x: max(s.minX, min(f.minX, s.maxX - f.width)),
                        y: max(s.minY, min(f.minY, s.maxY - f.height)))
        bubble.setFrameOrigin(p)
        defaults.set(NSStringFromPoint(p), forKey: "bubbleOrigin")
        if note.isVisible { placeNote() }
    }

    // MARK: Storage

    func loadItems() {
        let files = FileManager.default
        do {
            var items: [String] = []
            if files.fileExists(atPath: itemsFile.path) {
                items = try JSONDecoder().decode([String].self, from: Data(contentsOf: itemsFile))
            } else if files.fileExists(atPath: oldNoteFile.path) {
                // Each line of the old note becomes an item, without its typed number.
                items = try String(contentsOf: oldNoteFile, encoding: .utf8)
                    .components(separatedBy: .newlines)
                    .map { $0.replacingOccurrences(of: "^\\s*[0-9]{1,6}\\.(?![0-9])\\s*", with: "", options: .regularExpression)
                        .trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }
            }
            for item in items { insertRow(item, at: rows.count) }
            refresh()
        } catch {
            // Quit rather than start empty and overwrite the existing items.
            showError("Your notes could not be opened", error)
            NSApp.terminate(nil)
        }
    }

    func save() {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try JSONEncoder().encode(filledRows.map(\.text)).write(to: itemsFile, options: .atomic)
        } catch { showError("Your notes could not be saved", error) }
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        pauseItem.state = defaults.bool(forKey: "remindersPaused") ? .on : .off
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    @objc func togglePause() {
        defaults.set(!defaults.bool(forKey: "remindersPaused"), forKey: "remindersPaused")
        // Resuming waits a full hour instead of opening the note straight away.
        nextReminder = Date().addingTimeInterval(reminderInterval)
    }

    /// Turns on Open at Login once. After that the menu choice is left alone.
    func enableLoginOnFirstLaunch() {
        guard Bundle.main.bundleIdentifier != nil, !defaults.bool(forKey: "loginDefaultApplied") else { return }
        do {
            if SMAppService.mainApp.status != .enabled { try SMAppService.mainApp.register() }
            defaults.set(true, forKey: "loginDefaultApplied")
        } catch { NSLog("Open at Login could not be turned on: \(error)") }
    }

    @objc func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch { showError("Open at Login could not be changed", error) }
    }

    func showError(_ title: String, _ error: Error) {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = error.localizedDescription
        NSApp.activate(ignoringOtherApps: true)
        a.runModal()
    }
}

let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.setActivationPolicy(.accessory)
#if SELFTEST
scheduleSelfTest(delegate)
#endif
app.run()
