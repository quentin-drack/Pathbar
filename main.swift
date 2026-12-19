import AppKit

let fm = FileManager.default
let home = fm.homeDirectoryForCurrentUser
func text(_ title: String, _ size: CGFloat = 12, _ weight: NSFont.Weight = .regular) -> NSTextField {
    let v = NSTextField(labelWithString: title)
    v.font = .systemFont(ofSize: size, weight: weight)
    v.lineBreakMode = .byTruncatingMiddle
    v.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    return v
}
func symbol(_ name: String) -> NSImage? { NSImage(systemSymbolName: name, accessibilityDescription: nil) }
func row(_ parts: [NSView], spacing: CGFloat = 7) -> NSStackView {
    let v = NSStackView(views: parts)
    v.orientation = .horizontal
    v.alignment = .centerY
    v.spacing = spacing
    v.detachesHiddenViews = false
    v.wantsLayer = true
    return v
}
func place(
    _ v: NSView, in parent: NSView, below: NSView? = nil, top: CGFloat = 0, left: CGFloat = 0, right: CGFloat = 0,
    height: CGFloat? = nil, bottom: CGFloat? = nil
) {
    v.translatesAutoresizingMaskIntoConstraints = false
    parent.addSubview(v)
    v.topAnchor.constraint(equalTo: below?.bottomAnchor ?? parent.topAnchor, constant: top).isActive = true
    v.leadingAnchor.constraint(equalTo: parent.leadingAnchor, constant: left).isActive = true
    v.trailingAnchor.constraint(equalTo: parent.trailingAnchor, constant: -right).isActive = true
    if let h = height { v.heightAnchor.constraint(equalToConstant: h).isActive = true }
    if let b = bottom { v.bottomAnchor.constraint(equalTo: parent.bottomAnchor, constant: -b).isActive = true }
}

final class Surface: NSView {
    override func draw(_ dirtyRect: NSRect) {
        NSColor.windowBackgroundColor.setFill()
        bounds.intersection(dirtyRect).fill()
    }
}

final class SideSurface: NSView {
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.controlBackgroundColor.blended(withFraction: 0.64, of: .windowBackgroundColor)?.setFill()
        bounds.intersection(dirtyRect).fill()
    }
}

final class SidebarButton: NSButton {
    let glyph = NSImageView()
    let caption = text("", 13, .regular)

    init(_ label: String, icon: String) {
        super.init(frame: .zero)
        title = ""
        isBordered = false
        setAccessibilityLabel(label)
        glyph.image = symbol(icon)
        glyph.symbolConfiguration = .init(pointSize: 13, weight: .regular)
        glyph.imageScaling = .scaleProportionallyDown
        caption.stringValue = label
        caption.lineBreakMode = .byTruncatingTail
        caption.usesSingleLineMode = true
        for v in [glyph, caption] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
            v.centerYAnchor.constraint(equalTo: centerYAnchor).isActive = true
        }
        NSLayoutConstraint.activate([
            glyph.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 5),
            glyph.widthAnchor.constraint(equalToConstant: 20),
            glyph.heightAnchor.constraint(equalToConstant: 20),
            caption.leadingAnchor.constraint(equalTo: glyph.trailingAnchor, constant: 7),
            caption.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            heightAnchor.constraint(equalToConstant: 30),
        ])
    }

    required init?(coder: NSCoder) { fatalError("Programmatic view") }

    override func hitTest(_ point: NSPoint) -> NSView? {
        super.hitTest(point) == nil ? nil : self
    }

    var active = false {
        didSet {
            glyph.contentTintColor = active ? .controlAccentColor : .secondaryLabelColor
            caption.textColor = active ? .controlAccentColor : .labelColor
            needsDisplay = true
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        if active || isHighlighted {
            NSColor.controlAccentColor.withAlphaComponent(isHighlighted ? 0.22 : 0.12).setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 6, yRadius: 6).fill()
        }
    }
}

final class Tab {
    var panes: [Pane]
    var active: Pane
    init(_ first: Pane) {
        panes = [first]
        active = first
    }
    var other: Pane? { panes.first { $0 !== active } }
}

final class Browser: NSObject, NSApplicationDelegate, NSSearchFieldDelegate, NSWindowDelegate {
    let win = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 1160, height: 730),
        styleMask: [.titled, .resizable, .closable, .miniaturizable], backing: .buffered, defer: false)
    let address = NSTextField(), search = NSSearchField(), crumbs = NSPathControl(), bar = NSStackView()
    let deep = NSButton(checkboxWithTitle: tr("Subfolders"), target: nil, action: nil)
    let back = NSButton(), next = NSButton(), up = NSButton(), hidden = NSButton(), pin = NSButton(),
        split = NSButton()
    let body = Surface(), panesView = NSStackView(), tabsView = NSStackView()
    let tabScroll = NSScrollView(), suggestions = NSStackView()
    let cancel = NSButton(), undoButton = NSButton(), message = text(""), spinner = NSProgressIndicator()
    let across = NSButton(), relocate = NSButton(), transferGroup = NSStackView()
    let pasteButton = NSButton(), previewButton = NSButton()
    var queuedURLs = [URL]()
    var settingUpAccess = false
    var tabs = [Tab](), index = 0, closed = [[URL]]()
    var tab: Tab { tabs[index] }
    var pane: Pane { tab.active }
    var current: URL { pane.current }
    var selected: URL? { pane.selected.first }
    var selection: [URL] { pane.selected }
    var sidePaths = [URL]()
    #if SMOKE
        let prefs = UserDefaults(suiteName: "Pathbar.Tests." + UUID().uuidString)!
    #else
        let prefs = UserDefaults.standard
    #endif
    var pinned: [String] = []
    var pending: DispatchWorkItem?, matches = [URL](), match = -1
    var changes = [[Change]](), job: BlockOperation?, cutIDs = [String: FileID](), cutCount = -1
    var activity = "", lastAction = "", recent = [URL]()
    let meter = NSProgressIndicator(), gridButton = NSButton(), newButton = NSButton()
    var lastFailures = [String]()
    var share: NSSharingServicePicker?
    #if SMOKE
        let clipboard = NSPasteboard.withUniqueName()
    #else
        let clipboard = NSPasteboard.general
    #endif
    func applicationDidFinishLaunching(_ note: Notification) {
        pinned = prefs.stringArray(forKey: "favorites") ?? []
        win.delegate = self
        win.minSize = NSSize(width: 930, height: 480)
        win.title = "Pathbar"
        win.isReleasedWhenClosed = false
        tabs = [Tab(Pane(self, home))]
        createMenu()
        build()
        present()
        win.center()
        #if SMOKE
            smoke(self)
        #else
            win.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            NSApp.servicesProvider = self
            // Let the user decide before restored tabs or Finder open protected locations.
            offerFolderAccessOnce()
            if !restoreSession() { pane.load(home) }
            if !queuedURLs.isEmpty {
                receive(queuedURLs)
                queuedURLs.removeAll()
            }
        #endif
    }
    func windowDidBecomeKey(_ notification: Notification) {
        if !tabs.isEmpty {
            if cutCount >= 0 && cutCount != clipboard.changeCount {
                cutIDs.removeAll()
                cutCount = -1
            }
            for p in tab.panes { p.redraw() }
            updateActions()
        }
    }
    func windowDidResize(_ notification: Notification) {
        if !tabs.isEmpty && !suggestions.isHidden { dismissMatches() }
        if !tabs.isEmpty {
            updateTransferLabels()
            for p in tab.panes { p.fitColumns() }
        }
    }
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard job != nil else { return true }
        notify(tr("Wait for the transfer or stop the queue."))
        NSSound.beep()
        return false
    }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        windowShouldClose(win) ? .terminateNow : .terminateCancel
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func tool(_ b: NSButton, _ icon: String, _ tip: String, _ action: Selector) -> NSButton {
        b.image = symbol(icon)
        b.imagePosition = .imageOnly
        b.bezelStyle = .rounded
        b.target = self
        b.action = action
        b.toolTip = tip
        b.setAccessibilityLabel(tip)
        b.widthAnchor.constraint(equalToConstant: 32).isActive = true
        return b
    }
    func build() {
        let root = win.contentView!
        let sidebar = SideSurface()
        sidebar.wantsLayer = true
        sidebar.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(sidebar)
        body.wantsLayer = true
        body.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(body)
        NSLayoutConstraint.activate([
            sidebar.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            sidebar.widthAnchor.constraint(equalToConstant: 180),
            sidebar.topAnchor.constraint(equalTo: root.topAnchor),
            sidebar.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            body.leadingAnchor.constraint(equalTo: sidebar.trailingAnchor),
            body.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            body.topAnchor.constraint(equalTo: root.topAnchor),
            body.bottomAnchor.constraint(equalTo: root.bottomAnchor),
        ])
        let sideScroll = NSScrollView()
        sideScroll.drawsBackground = false
        sideScroll.hasVerticalScroller = true
        sideScroll.autohidesScrollers = true
        place(sideScroll, in: sidebar, bottom: 0)
        bar.orientation = .vertical
        bar.alignment = .leading
        bar.spacing = 2
        bar.edgeInsets = NSEdgeInsets(top: 8, left: 8, bottom: 15, right: 8)
        bar.translatesAutoresizingMaskIntoConstraints = false
        let content = SideSurface()
        content.translatesAutoresizingMaskIntoConstraints = false
        sideScroll.documentView = content
        content.addSubview(bar)
        content.widthAnchor.constraint(equalTo: sideScroll.contentView.widthAnchor).isActive = true
        content.topAnchor.constraint(equalTo: sideScroll.contentView.topAnchor).isActive = true
        content.leadingAnchor.constraint(equalTo: sideScroll.contentView.leadingAnchor).isActive = true
        content.heightAnchor.constraint(equalTo: bar.heightAnchor).isActive = true
        bar.widthAnchor.constraint(equalTo: sideScroll.contentView.widthAnchor).isActive = true
        bar.topAnchor.constraint(equalTo: content.topAnchor).isActive = true
        bar.leadingAnchor.constraint(equalTo: content.leadingAnchor).isActive = true
        address.isEditable = true
        address.isSelectable = true
        address.isBezeled = true
        address.bezelStyle = .roundedBezel
        address.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        address.usesSingleLineMode = true
        address.cell?.isScrollable = true
        address.lineBreakMode = .byTruncatingHead
        address.placeholderString = tr("Folder or file path")
        address.delegate = self
        address.target = self
        address.action = #selector(submitPath)
        (address.cell as? NSTextFieldCell)?.sendsActionOnEndEditing = false
        address.setContentCompressionResistancePriority(.init(210), for: .horizontal)
        address.setContentHuggingPriority(.init(50), for: .horizontal)
        address.setAccessibilityLabel(tr("Path"))
        search.placeholderString = tr("Search by name")
        search.delegate = self
        search.sendsSearchStringImmediately = true
        tabsView.orientation = .horizontal
        tabsView.spacing = 4
        tabsView.translatesAutoresizingMaskIntoConstraints = false
        tabScroll.drawsBackground = false
        tabScroll.documentView = tabsView
        tabsView.heightAnchor.constraint(equalTo: tabScroll.contentView.heightAnchor).isActive = true
        tabsView.leadingAnchor.constraint(equalTo: tabScroll.contentView.leadingAnchor).isActive = true
        tabsView.topAnchor.constraint(equalTo: tabScroll.contentView.topAnchor).isActive = true
        let tabsRow = row(
            [
                tabScroll, transferGroup,
                tool(NSButton(), "clock.arrow.circlepath", tr("Recent Folders"), #selector(recentMenu(_:))),
                tool(NSButton(), "plus", tr("New Tab") + "  ⌘T", #selector(newTab)),
                tool(gridButton, "square.grid.2x2", tr("Grid view"), #selector(toggleGrid)),
                tool(split, "rectangle.split.2x1", tr("Split View") + "  ⌘⇧S", #selector(toggleSplit)),
                tool(NSButton(), "ellipsis.circle", tr("More Actions"), #selector(more(_:))),
            ], spacing: 4)
        tabsRow.detachesHiddenViews = true
        place(tabsRow, in: body, top: 7, left: 12, right: 14, height: 32)
        search.widthAnchor.constraint(equalToConstant: 204).isActive = true
        search.target = self
        search.action = #selector(searchChanged)
        let tools = row(
            [
                tool(back, "chevron.left", tr("Back"), #selector(goBack)),
                tool(next, "chevron.right", tr("Forward"), #selector(goNext)),
                tool(up, "arrow.up", tr("Parent Folder") + "  ⌘↑", #selector(goUp)),
                tool(NSButton(), "arrow.clockwise", tr("Refresh") + "  ⌘R", #selector(refresh)), address,
                tool(NSButton(), "arrow.right.circle.fill", tr("Go to path"), #selector(submitPath)),
                tool(pin, "star", tr("Toggle Favorite") + "  ⌘D", #selector(togglePin)), search,
            ], spacing: 4)
        place(tools, in: body, below: tabsRow, top: 3, left: 12, right: 14, height: 32)
        crumbs.pathStyle = .standard
        crumbs.isEditable = false
        crumbs.target = self
        crumbs.action = #selector(crumb)
        crumbs.setContentCompressionResistancePriority(.init(205), for: .horizontal)
        crumbs.setContentHuggingPriority(.init(40), for: .horizontal)
        deep.target = self
        deep.action = #selector(toggleDeep)
        deep.font = .systemFont(ofSize: 12)
        deep.toolTip = tr("Include subfolders in search")
        transferGroup.orientation = .horizontal
        transferGroup.spacing = 4
        for (button, action) in [(across, #selector(copyAcross)), (relocate, #selector(moveAcross))] {
            button.target = self
            button.action = action
            button.bezelStyle = .rounded
            transferGroup.addArrangedSubview(button)
        }
        for b in [across, relocate] {
            b.lineBreakMode = .byTruncatingMiddle
            b.widthAnchor.constraint(lessThanOrEqualToConstant: 198).isActive = true
        }
        let actions = row(
            [
                crumbs, deep,
                tool(hidden, "folder.badge.gearshape", tr("Toggle Hidden Files"), #selector(toggleHidden)),
                tool(newButton, "folder.badge.plus", tr("New Folder") + "  ⌘⇧N", #selector(newFolder)),
                tool(pasteButton, "doc.on.clipboard", tr("Paste") + "  ⌘V", #selector(pasteFiles)),
                tool(undoButton, "arrow.uturn.backward", tr("Undo Last Operation") + "  ⌘Z", #selector(undoFiles)),
                tool(previewButton, "eye", tr("Quick Look") + "  " + tr("Space"), #selector(quickLook)),
                NSButton(title: tr("Copy Path"), target: self, action: #selector(copyPath)),
            ], spacing: 5)
        actions.detachesHiddenViews = true
        place(actions, in: body, below: tools, top: 4, left: 13, right: 14, height: 32)
        panesView.orientation = .horizontal
        panesView.alignment = .height
        panesView.distribution = .fillEqually
        panesView.spacing = 5
        place(panesView, in: body, below: actions, top: 6, bottom: 35)
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isDisplayedWhenStopped = false
        spinner.widthAnchor.constraint(equalToConstant: 16).isActive = true
        message.textColor = .secondaryLabelColor
        message.setContentHuggingPriority(.init(40), for: .horizontal)
        meter.isIndeterminate = false
        meter.minValue = 0
        meter.maxValue = 1
        meter.widthAnchor.constraint(equalToConstant: 94).isActive = true
        meter.controlSize = .small
        meter.isHidden = true
        let footer = row([
            spinner, meter, message,
            tool(
                cancel, "xmark.circle", tr("Cancel search or transfer"), #selector(stop)
            ),
            NSButton(title: tr("Show in Finder"), target: self, action: #selector(reveal)),
        ])
        footer.detachesHiddenViews = true
        place(footer, in: body, below: panesView, top: 2, left: 12, right: 12, bottom: 3)
        suggestions.orientation = .vertical
        suggestions.alignment = .leading
        suggestions.spacing = 2
        suggestions.edgeInsets = NSEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
        suggestions.wantsLayer = true
        suggestions.layer?.cornerRadius = 9
        suggestions.layer?.borderWidth = 1
        body.addSubview(suggestions)
        suggestions.isHidden = true
        updateSidebar()
    }
    func updateSidebar() {
        for v in bar.arrangedSubviews {
            bar.removeArrangedSubview(v)
            v.removeFromSuperview()
        }
        sidePaths = []
        func section(_ title: String) {
            let heading = NSView()
            let t = text(title, 11, .semibold)
            t.textColor = .secondaryLabelColor
            place(t, in: heading, top: bar.arrangedSubviews.isEmpty ? 5 : 13, left: 7, height: 15, bottom: 4)
            bar.addArrangedSubview(heading)
            heading.widthAnchor.constraint(equalTo: bar.widthAnchor, constant: -16).isActive = true
        }
        func add(_ url: URL, _ label: String, _ icon: String) {
            let b = SidebarButton(label, icon: icon)
            b.target = self
            b.action = #selector(side(_:))
            b.toolTip = url.path
            b.tag = sidePaths.count
            sidePaths.append(url)
            b.active = current.path == url.path
            b.menu = sideMenu(url)
            bar.addArrangedSubview(b)
            b.widthAnchor.constraint(equalTo: bar.widthAnchor, constant: -16).isActive = true
        }
        section(tr("Shortcuts"))
        add(home, tr("Home"), "house")
        for (folder, title, icon) in [
            ("Desktop", tr("Desktop"), "desktopcomputer"), ("Documents", tr("Documents"), "doc.on.doc"),
            ("Downloads", tr("Downloads"), "arrow.down.circle"), ("Pictures", tr("Pictures"), "photo"),
            ("Movies", tr("Movies"), "film"), ("Music", tr("Music"), "music.note"),
        ] {
            add(home.appendingPathComponent(folder), title, icon)
        }
        if !pinned.isEmpty {
            section(tr("Favorites"))
            for path in pinned {
                let u = URL(fileURLWithPath: path)
                add(u, displayName(u), "star.fill")
            }
        }
        section(tr("Locations"))
        add(URL(fileURLWithPath: "/"), "Mac", "internaldrive")
        add(URL(fileURLWithPath: "/Applications"), tr("Applications"), "square.grid.2x2")
        add(URL(fileURLWithPath: "/Volumes"), tr("Drives"), "externaldrive")
    }
    @objc func side(_ sender: NSButton) { pane.load(sidePaths[sender.tag]) }
    @objc func togglePin() {
        if let n = pinned.firstIndex(of: current.path) {
            pinned.remove(at: n)
        } else {
            pinned.append(current.path)
        }
        prefs.set(pinned, forKey: "favorites")
        updateUI()
        updateSidebar()
    }
    func present() {
        dismissMatches()
        for v in panesView.arrangedSubviews {
            panesView.removeArrangedSubview(v)
            v.removeFromSuperview()
        }
        for p in tab.panes { panesView.addArrangedSubview(p.view) }
        activate(pane)
        body.layoutSubtreeIfNeeded()
        for p in tab.panes { p.fitColumns() }
        for p in tab.panes where p.dirty { p.reload() }
    }
    func activate(_ selected: Pane, focus: Bool = true) {
        guard tab.panes.contains(where: { $0 === selected }) else { return }
        dismissMatches()
        tab.active = selected
        if tab.other != nil { announce(tr("Active pane") + "  " + current.path) }
        if focus { win.makeFirstResponder(selected.focusView) }
        address.stringValue = current.path
        search.stringValue = selected.query
        lastAction = ""
        updateUI()
    }
    func updateTabs() {
        clear(tabsView)
        var chosen: NSView?
        for (i, t) in tabs.enumerated() {
            let name = t.active.title
            let b = NSButton(title: " " + name, target: self, action: #selector(chooseTab(_:)))
            b.image = symbol(t.other == nil ? "folder.fill" : "rectangle.split.2x1.fill")
            b.imagePosition = .imageLeading
            b.isBordered = false
            b.lineBreakMode = .byTruncatingMiddle
            b.setAccessibilityLabel(t.active.current.path)
            b.setAccessibilityValue(i == index ? tr("Active tab") : name)
            b.tag = i
            b.toolTip = t.active.current.path
            b.font = .systemFont(ofSize: 12, weight: i == index ? .semibold : .regular)
            b.contentTintColor = i == index ? .controlAccentColor : .secondaryLabelColor
            b.widthAnchor.constraint(lessThanOrEqualToConstant: 162).isActive = true
            let x = NSButton(image: symbol("xmark")!, target: self, action: #selector(closeAt(_:)))
            x.tag = i
            x.isBordered = false
            x.controlSize = .small
            x.toolTip = tr("Close Tab") + " — " + name
            x.setAccessibilityLabel(x.toolTip)
            let group = row([b, x], spacing: 9)
            group.edgeInsets = NSEdgeInsets(top: 4, left: 10, bottom: 4, right: 8)
            group.wantsLayer = true
            group.layer?.cornerRadius = 7
            if i == index {
                group.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.16).cgColor
                chosen = group
            }
            let m = NSMenu()
            item(m, tr("Duplicate Tab"), #selector(duplicateTab(_:))).tag = i
            item(m, tr("Close Other Tabs"), #selector(closeOthers(_:))).tag = i
            item(m, tr("Close Tab"), #selector(closeAt(_:))).tag = i
            b.menu = m
            tabsView.addArrangedSubview(group)
        }
        tabsView.layoutSubtreeIfNeeded()
        if let v = chosen { tabsView.scrollToVisible(v.frame) }
    }
    func openTab(_ url: URL, second: URL? = nil) {
        let t = Tab(Pane(self, url))
        if let u = second { t.panes.append(Pane(self, u)) }
        tabs.append(t)
        index = tabs.count - 1
        present()
        for p in t.panes { p.load(p.current) }
    }
    @objc func newTab() { openTab(current) }
    @objc func chooseTab(_ sender: NSButton) {
        index = sender.tag
        present()
    }
    @objc func cycleTab() {
        index = (index + 1) % tabs.count
        present()
    }
    @objc func previousTab() {
        index = (index + tabs.count - 1) % tabs.count
        present()
    }
    @objc func duplicateTab(_ sender: NSMenuItem) {
        let t = tabs[sender.tag]
        openTab(t.active.current, second: t.other?.current)
    }
    @objc func closeOthers(_ sender: NSMenuItem) {
        let keep = tabs[sender.tag]
        for t in tabs where t !== keep { remember(t) }
        tabs = [keep]
        index = 0
        present()
    }
    func remember(_ t: Tab) {
        closed.append(t.panes.map(\.current))
        if closed.count > 16 { closed.removeFirst() }
        for p in t.panes { p.cancelRead() }
    }
    @objc func reopenTab() {
        if let paths = closed.popLast() { openTab(paths[0], second: paths.dropFirst().first) }
    }
    @objc func closeAt(_ sender: NSObject) {
        close((sender as? NSButton)?.tag ?? (sender as? NSMenuItem)?.tag ?? index)
    }
    @objc func closeTab() { close(index) }
    func close(_ i: Int) {
        guard tabs.count > 1 else {
            win.performClose(nil)
            return
        }
        remember(tabs[i])
        tabs.remove(at: i)
        index = min(index - (i < index ? 1 : 0), tabs.count - 1)
        present()
    }
    @objc func toggleSplit() {
        if let p = tab.other {
            p.cancelRead()
            tab.panes = [pane]
            present()
        } else {
            openOther(current, focus: false)
        }
    }
    func openOther(_ u: URL, focus: Bool = true) {
        let p = tab.other ?? Pane(self, u)
        if tab.other == nil {
            tab.panes.append(p)
            present()
        }
        if focus { activate(p) }
        p.load(u)
    }
    @objc func switchPane() { if let p = tab.other { activate(p) } }
    func updateTransferLabels() {
        transferGroup.isHidden = tab.other == nil
        guard let other = tab.other else { return }
        let arrow = tab.panes.first === pane ? "arrow.right" : "arrow.left"
        for button in [across, relocate] {
            button.image = symbol(arrow)
            button.imagePosition = arrow == "arrow.left" ? .imageLeading : .imageTrailing
        }
        let compact = win.frame.width < 1120
        across.title = (compact ? tr("Copy") : tr("Copy to %@", other.title))
        relocate.title = (compact ? tr("Move") : tr("Move to %@", other.title))
        across.toolTip = tr("Copy to %@", other.current.path)
        relocate.toolTip = tr("Move to %@", other.current.path)
        across.setAccessibilityLabel(across.toolTip)
        relocate.setAccessibilityLabel(relocate.toolTip)
    }
    func updateUI() {
        if address.currentEditor() == nil { address.stringValue = current.path }
        address.toolTip = current.path
        crumbs.url = current
        win.title = "Pathbar — " + pane.title
        back.isEnabled = !pane.past.isEmpty
        next.isEnabled = !pane.future.isEmpty
        up.isEnabled = current.path != "/"
        hidden.image = symbol(pane.invisible ? "doc.fill" : "doc.badge.ellipsis")
        hidden.contentTintColor = pane.invisible ? .controlAccentColor : nil
        hidden.toolTip = pane.invisible ? tr("Hide Hidden Files") : tr("Show Hidden Files")
        hidden.setAccessibilityLabel(hidden.toolTip)
        deep.state = pane.recursive ? .on : .off
        pin.image = symbol(pinned.contains(current.path) ? "star.fill" : "star")
        gridButton.image = symbol(pane.isGrid ? "list.bullet" : "square.grid.2x2")
        gridButton.toolTip = pane.isGrid ? tr("List view") : tr("Grid view")
        gridButton.setAccessibilityLabel(gridButton.toolTip)
        split.contentTintColor = tab.other == nil ? nil : .controlAccentColor
        updateTransferLabels()
        for p in tab.panes { p.decorate() }
        for case let b as SidebarButton in bar.arrangedSubviews {
            b.active = b.toolTip == current.path
        }
        updateTabs()
        updateActions()
    }
    func announce(_ info: String) {
        guard win.isVisible else { return }
        NSAccessibility.post(
            element: win, notification: .announcementRequested,
            userInfo: [.announcement: info, .priority: NSAccessibilityPriorityLevel.medium.rawValue])
    }
    func notify(_ info: String) {
        announce(info)
        lastAction = info
        updateActions()
    }
    func updateActions() {
        let count = pane.list.numberOfSelectedRows
        let idle = canWrite
        newButton.isEnabled = idle
        across.isEnabled = count > 0 && idle && tab.other?.ready == true
        relocate.isEnabled = across.isEnabled && tab.other?.current.path != current.path
        pasteButton.isEnabled = idle && clipboard.availableType(from: [.fileURL]) != nil
        previewButton.isEnabled = count > 0
        undoButton.isEnabled = !changes.isEmpty && job == nil && !pane.busy
        let busy = job != nil || pane.busy
        cancel.isHidden = !busy
        if busy { spinner.startAnimation(nil) } else { spinner.stopAnimation(nil) }
        let cutting = cutCount >= 0 && cutCount == clipboard.changeCount
        let info =
            job != nil
            ? activity
            : pane.busy
                ? pane.status.stringValue
                : !lastAction.isEmpty
                    ? lastAction
                    : cutting
                        ? tr("Move: %@   ·   ⌘V to paste     Esc to cancel", cutIDs.count.formatted())
                        : pane.detail
        message.stringValue = info
        message.toolTip = info
    }
    func cancelCut() {
        guard cutCount == clipboard.changeCount else { return }
        clipboard.clearContents()
        cutCount = -1
        cutIDs.removeAll()
        for p in tab.panes { p.redraw() }
        notify(tr("Move canceled"))
    }
    @objc func stop() {
        if let op = job {
            op.cancel()
            activity = tr("Stopping…")
            updateActions()
        } else {
            pane.cancelRead()
            search.stringValue = pane.query
            notify(tr("Search or opening canceled"))
        }
    }
    @objc func focusAddress() {
        win.makeFirstResponder(address)
        address.selectText(nil)
    }
    @objc func focusSearch() {
        win.makeFirstResponder(search)
        search.selectText(nil)
    }
    @objc func submitPath() {
        dismissMatches()
        pane.load(address.stringValue)
    }
    @objc func crumb() { if let u = crumbs.clickedPathItem?.url { pane.load(u) } }
    @objc func goBack() { if let dir = pane.past.last { pane.load(dir.url, step: -1) } }
    @objc func goNext() { if let dir = pane.future.last { pane.load(dir.url, step: 1) } }
    @objc func goUp() { pane.load(current.deletingLastPathComponent()) }
    @objc func refresh() { pane.load(current, filter: search.stringValue, selection: selection) }
    @objc func toggleHidden() {
        pane.invisible.toggle()
        updateUI()
        refresh()
    }
    @objc func toggleDeep() {
        pane.recursive = deep.state == .on
        refresh()
    }
}
func clear(_ stack: NSStackView) {
    for v in stack.arrangedSubviews {
        stack.removeArrangedSubview(v)
        v.removeFromSuperview()
    }
}
let app = NSApplication.shared
let browser = Browser()
#if SMOKE
    app.setActivationPolicy(.accessory)
#else
    app.setActivationPolicy(.regular)
#endif
app.delegate = browser
app.run()
