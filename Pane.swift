import AppKit
import Quartz

final class FileList: NSTableView, QLPreviewPanelDataSource {
    weak var owner: Pane?
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil { owner?.fitColumns() }
    }
    var host: Browser? { owner?.host }
    func focus() {
        guard let p = owner, p !== host?.pane else { return }
        host?.activate(p, focus: false)
    }
    override func becomeFirstResponder() -> Bool {
        focus()
        return super.becomeFirstResponder()
    }
    override func mouseDown(with event: NSEvent) {
        focus()
        super.mouseDown(with: event)
    }
    override func keyDown(with e: NSEvent) {
        if e.modifierFlags.contains(.option) {
            switch e.keyCode {
            case 123:
                host?.goBack()
                return
            case 124:
                host?.goNext()
                return
            case 126:
                host?.goUp()
                return
            default: break
            }
        }
        switch e.keyCode {
        case 36, 76: host?.openSelection()
        case 51:
            if e.modifierFlags.contains(.command) { host?.trash() } else { host?.goUp() }
        case 49: host?.quickLook()
        case 120: host?.rename()
        case 48 where host?.tab.other != nil: host?.switchPane()
        case 53:
            if owner?.busy == true {
                owner?.cancelRead()
                host?.updateActions()
            } else if let host, host.cutCount == host.clipboard.changeCount {
                host.cancelCut()
            } else if let owner, !owner.query.isEmpty {
                host?.search.stringValue = ""
                owner.load(owner.current, filter: "")
            } else {
                deselectAll(nil)
            }
        default: super.keyDown(with: e)
        }
    }
    @objc func copy(_ sender: Any?) { host?.copyFiles() }
    @objc func cut(_ sender: Any?) { host?.cutFiles() }
    @objc func paste(_ sender: Any?) { host?.pasteFiles() }
    @objc func undo(_ sender: Any?) { host?.undoFiles() }
    override func menu(for e: NSEvent) -> NSMenu? {
        focus()
        window?.makeFirstResponder(self)
        let n = row(at: convert(e.locationInWindow, from: nil))
        if n < 0 {
            deselectAll(nil)
        } else if !selectedRowIndexes.contains(n) {
            selectRowIndexes([n], byExtendingSelection: false)
        }
        return host?.contextMenu()
    }
    override func acceptsPreviewPanelControl(_ panel: QLPreviewPanel!) -> Bool { true }
    override func beginPreviewPanelControl(_ panel: QLPreviewPanel!) { panel.dataSource = self }
    override func endPreviewPanelControl(_ panel: QLPreviewPanel!) { panel.dataSource = nil }
    func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int { numberOfSelectedRows }
    func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> QLPreviewItem! {
        guard let urls = owner?.selected, urls.indices.contains(index) else { return nil }
        return urls[index] as NSURL
    }
}

struct Visit {
    let url: URL, selection: [URL], offset: NSPoint
    let query: String, recursive: Bool, invisible: Bool, sorting: String, ascending: Bool, limit: Int?
}

final class Pane: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    unowned let host: Browser
    let list = FileList(), view = Surface(), status = text(""), hint = text("", 15, .medium)
    let grid = FileGrid(), gridScroll = NSScrollView()
    var isGrid = false, syncingGrid = false
    let header = NSButton(), scroller = NSScrollView()
    var headerHeight: NSLayoutConstraint!
    let queue = OperationQueue()
    var current: URL, past = [Visit](), future = [Visit](), entries = [Entry](), summary = ""
    var serial = 0, query = "", sorting = "name"
    var invisible = false, recursive = true, ascending = true, busy = false, dirty = false
    var deferred: DispatchWorkItem?, watcher: DispatchSourceFileSystemObject?
    var directoryID: FileID?
    var available = false
    var limit: Int? = 500
    var changingOrder = false
    var ready: Bool { available && !busy }
    let moreResults = NSButton(), retry = NSButton()
    var visit: Visit {
        Visit(
            url: current, selection: selected, offset: (isGrid ? gridScroll : scroller).contentView.bounds.origin,
            query: query, recursive: recursive, invisible: invisible, sorting: sorting, ascending: ascending,
            limit: limit)
    }
    @objc func loadAll() {
        limit = nil
        reload()
    }
    @objc func retryOpening() { load(current) }
    func unavailable() {
        available = false
        busy = false
        dirty = false
        watcher?.cancel()
        watcher = nil
        directoryID = nil
        entries = []
        summary = tr("Folder unavailable")
        restore([])
        hint.stringValue = summary
        hint.isHidden = false
        moreResults.isHidden = true
        retry.isHidden = false
        host.updateActions()
    }
    func resolveWatchedPath(fd: Int32) {
        guard let id = directoryID else { return }
        var path = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        if fcntl(fd, F_GETPATH, &path) == 0 {
            let new = URL(fileURLWithPath: String(cString: path), isDirectory: true)
            if FileID(new) == id && !new.path.contains("/.Trash/") && !new.path.contains("/.Trashes/") {
                current = new
                if active {
                    host.address.stringValue = new.path
                    host.updateUI()
                }
                reload()
                return
            }
        }
        cancelRead()
        unavailable()
    }
    var selected: [URL] {
        list.selectedRowIndexes.compactMap { entries.indices.contains($0) ? entries[$0].url : nil }
    }
    var title: String { current.path == "/" ? "Mac" : displayName(current) }
    var active: Bool { self === host.pane }
    var detail: String {
        let n = list.numberOfSelectedRows
        if n == 1 { return selected.first?.path ?? summary }
        if n == 0 {
            return host.tab.other == nil
                ? tr("⌘L  Path     ⌘F  Search     ⌘T  Tab     Space  Preview")
                : tr("Tab  Switch pane     Drag  Move     ⌥ Drag  Copy")
        }
        let bytes = list.selectedRowIndexes.reduce(Int64(0)) {
            $0 + (entries.indices.contains($1) ? entries[$1].size ?? 0 : 0)
        }
        return tr("%@ selected", n.formatted())
            + (bytes > 0
                ? "   ·   " + tr("%@ excluding folders", fileSize(bytes))
                : "")
    }
    let dates: DateFormatter = {
        let d = DateFormatter()
        d.locale = .autoupdatingCurrent
        d.dateStyle = .medium
        d.timeStyle = .short
        return d
    }()
    init(_ host: Browser, _ directory: URL) {
        self.host = host
        current = directory
        super.init()
        queue.maxConcurrentOperationCount = 2
        queue.qualityOfService = .userInitiated
        header.target = self
        header.action = #selector(focus)
        header.image = symbol("folder.fill")
        header.imagePosition = .imageLeading
        header.alignment = .left
        header.isBordered = false
        header.lineBreakMode = .byTruncatingHead
        header.font = .systemFont(ofSize: 12, weight: .medium)
        header.wantsLayer = true
        header.layer?.cornerRadius = 6
        place(header, in: view, left: 5, right: 5)
        headerHeight = header.heightAnchor.constraint(equalToConstant: 0)
        headerHeight.isActive = true
        list.owner = self
        list.allowsMultipleSelection = true
        scroller.hasVerticalScroller = true
        scroller.autohidesScrollers = true
        scroller.hasHorizontalScroller = true
        scroller.borderType = .noBorder
        list.style = .fullWidth
        list.rowHeight = 29
        list.intercellSpacing = NSSize(width: 8, height: 2)
        list.usesAlternatingRowBackgroundColors = true
        list.allowsColumnReordering = false
        list.columnAutoresizingStyle = .firstColumnOnlyAutoresizingStyle
        for (key, name, w) in [
            ("name", tr("Name"), 356), ("kind", tr("Kind"), 132), ("date", tr("Modified"), 159),
            ("size", tr("Size"), 86),
        ] {
            let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(key))
            col.title = name
            col.width = CGFloat(w)
            col.minWidth = key == "name" ? 140 : 65
            col.resizingMask = key == "name" ? [.autoresizingMask, .userResizingMask] : [.userResizingMask]
            col.sortDescriptorPrototype = NSSortDescriptor(key: key, ascending: true)
            list.addTableColumn(col)
        }
        list.delegate = self
        list.dataSource = self
        list.target = self
        list.doubleAction = #selector(doubleClick)
        list.registerForDraggedTypes([.fileURL])
        list.setDraggingSourceOperationMask([.copy, .move], forLocal: true)
        list.setDraggingSourceOperationMask(.copy, forLocal: false)
        scroller.documentView = list
        place(scroller, in: view, below: header, top: 2, bottom: 25)
        configureGrid()
        hint.textColor = .secondaryLabelColor
        hint.alignment = .center
        hint.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(hint)
        hint.centerXAnchor.constraint(equalTo: scroller.centerXAnchor).isActive = true
        hint.centerYAnchor.constraint(equalTo: scroller.centerYAnchor).isActive = true
        status.textColor = .secondaryLabelColor
        status.font = .systemFont(ofSize: 11)
        moreResults.title = tr("Show all results")
        moreResults.target = self
        moreResults.action = #selector(loadAll)
        retry.title = tr("Try Again")
        retry.target = self
        retry.action = #selector(retryOpening)
        for button in [moreResults, retry] {
            button.controlSize = .small
            button.isHidden = true
        }
        let info = row([status, NSView(), moreResults, retry])
        info.detachesHiddenViews = true
        place(info, in: view, below: scroller, left: 12, right: 8, bottom: 0)
        list.sortDescriptors = [NSSortDescriptor(key: "name", ascending: true)]
    }
    @objc func focus() { host.activate(self) }
    @objc func doubleClick() { if list.clickedRow >= 0 { host.openSelection() } }
    func decorate() {
        let split = host.tab.other != nil
        headerHeight.constant = split ? 31 : 0
        header.isHidden = !split
        header.title = "  " + current.path + (query.isEmpty ? "" : "   ·   " + query)
        header.toolTip = current.path
        header.setAccessibilityLabel(current.path)
        header.setAccessibilityValue(active ? tr("Active pane") : tr("Switch Pane"))
        view.wantsLayer = true
        view.layer?.borderWidth = split && active ? 2 : 0
        view.layer?.borderColor = NSColor.controlAccentColor.cgColor
        view.layer?.cornerRadius = split ? 7 : 0
        header.image = symbol(active ? "checkmark.circle.fill" : "folder")
        let label = (active ? tr("Active pane") + "  " : "") + current.path
        list.setAccessibilityLabel(label)
        grid.setAccessibilityLabel(label)
        header.contentTintColor = active ? .controlAccentColor : .secondaryLabelColor
        header.layer?.backgroundColor =
            (active ? NSColor.controlAccentColor.withAlphaComponent(0.13) : NSColor.quaternaryLabelColor).cgColor
        list.tableColumns[1].isHidden = split && query.isEmpty
        list.tableColumns[2].isHidden = split
        fitColumns()
    }
    func fitColumns() {
        guard list.tableColumns.count == 4, scroller.contentSize.width > 100 else { return }
        let visible = list.tableColumns.filter { !$0.isHidden }
        let rest = visible.dropFirst().reduce(CGFloat.zero) { $0 + $1.width }
        let size = max(
            140, scroller.contentSize.width - rest - CGFloat(visible.count) * list.intercellSpacing.width - 4)
        if abs(list.tableColumns[0].width - size) > 0.9 { list.tableColumns[0].width = floor(size) }
    }
    deinit {
        watcher?.cancel()
        queue.cancelAllOperations()
        deferred?.cancel()
    }
    func watch() {
        watcher?.cancel()
        watcher = nil
        let fd = open(current.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd, eventMask: [.write, .rename, .delete, .revoke], queue: .main)
        source.setCancelHandler { Darwin.close(fd) }
        source.setEventHandler { [weak self] in
            guard let self else { return }
            guard self.watcher?.handle == fd else { return }
            if self.watcher?.data.intersection([.rename, .delete, .revoke]).isEmpty == false {
                self.resolveWatchedPath(fd: fd)
                return
            }
            if self.host.job != nil || self.busy || !self.host.tab.panes.contains(where: { $0 === self }) {
                self.dirty = true
                return
            }
            self.deferred?.cancel()
            let refresh = DispatchWorkItem { [weak self] in self?.reload() }
            self.deferred = refresh
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22, execute: refresh)
        }
        watcher = source
        source.resume()
    }
    func cancelRead() {
        deferred?.cancel()
        queue.cancelAllOperations()
        serial += 1
        busy = false
        moreResults.isEnabled = true
        status.stringValue = summary
        if active { host.search.stringValue = query }
    }
    func reload(select: [URL] = []) {
        load(current, filter: query, selection: select.isEmpty ? selected : select)
    }
    func scheduleSearch(_ term: String) {
        deferred?.cancel()
        queue.cancelAllOperations()
        serial += 1
        busy = true
        status.stringValue = tr("Searching…")
        host.updateActions()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.load(self.current, filter: term)
        }
        deferred = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.17, execute: work)
    }
    func load(_ url: URL, step: Int = 0, filter: String? = nil, selection: [URL] = []) {
        load(url.path, step: step, filter: filter, selection: selection, exact: url)
    }
    func load(_ input: String, step: Int = 0, filter: String? = nil, selection: [URL] = [], exact: URL? = nil) {
        deferred?.cancel()
        queue.cancelAllOperations()
        serial += 1
        busy = true
        dirty = false
        let id = serial
        let base = current
        let previous = visit
        let history = step == -1 ? past.last : step == 1 ? future.last : nil
        let term = history?.query ?? filter ?? ""
        let recurse = history?.recursive ?? recursive
        let show = history?.invisible ?? invisible
        let key = history?.sorting ?? sorting
        let asc = history?.ascending ?? ascending
        let cap: Int?
        if let history { cap = history.limit } else { cap = filter != nil && query == term ? limit : 500 }
        let identity = directoryID
        moreResults.isEnabled = false
        let oldOffset = (isGrid ? gridScroll : scroller).contentView.bounds.origin
        status.stringValue = term.isEmpty ? tr("Opening…") : tr("Searching…")
        if active {
            host.lastAction = ""
            host.updateActions()
        }
        host.updateActions()
        let op = BlockOperation()
        op.addExecutionBlock { [weak self, weak op] in
            do {
                let loc = try exact.map { try Location(url: $0) } ?? Location(input, relativeTo: base)
                let resolvedID = FileID(loc.directory.resolvingSymlinksInPath())
                if filter != nil && identity != nil && identity != resolvedID { throw Location.Issue.missing }
                var result = try Listing.read(
                    loc.directory, query: term, deep: recurse, hidden: show, focused: loc.file, limit: cap,
                    cancelled: { op?.isCancelled != false })
                guard op?.isCancelled == false else { return }
                let actual = ["kind", "path"].contains(key) ? (term.isEmpty ? "kind" : "path") : key
                result.rows = Entry.sorted(result.rows, key: actual, ascending: asc)
                let output = result
                DispatchQueue.main.async {
                    guard let self, self.serial == id else { return }
                    self.busy = false
                    let notice = self.host.lastAction
                    if step == -1 {
                        _ = self.past.popLast()
                        self.future.append(previous)
                    } else if step == 1 {
                        _ = self.future.popLast()
                        self.past.append(previous)
                    } else if filter == nil && (base.path != loc.directory.path || !previous.query.isEmpty) {
                        self.past.append(previous)
                        self.future.removeAll()
                    }
                    let preserve = filter != nil && self.query == term
                    self.available = true
                    self.directoryID = resolvedID
                    self.retry.isHidden = true
                    self.moreResults.isEnabled = true
                    self.moreResults.isHidden = !output.limited
                    self.limit = cap
                    if history != nil {
                        self.recursive = recurse
                        self.invisible = show
                        self.sorting = actual
                        self.ascending = asc
                        self.changingOrder = true
                        self.list.sortDescriptors = [NSSortDescriptor(key: actual, ascending: asc)]
                        self.changingOrder = false
                    }
                    self.current = loc.directory
                    self.query = term
                    if self.watcher == nil || base.path != loc.directory.path { self.watch() }
                    let column = self.list.tableColumns[1]
                    column.title = term.isEmpty ? tr("Kind") : tr("Location")
                    column.sortDescriptorPrototype = NSSortDescriptor(
                        key: term.isEmpty ? "kind" : "path", ascending: true)
                    if ["kind", "path"].contains(self.sorting) { self.sorting = term.isEmpty ? "kind" : "path" }
                    self.entries =
                        (self.sorting == actual && self.ascending == asc)
                        ? output.rows : Entry.sorted(output.rows, key: self.sorting, ascending: self.ascending)
                    self.summary = listingSummary(output, searching: !term.isEmpty)
                    self.hint.stringValue = term.isEmpty ? tr("Empty folder") : tr("No results")
                    self.hint.isHidden = !output.rows.isEmpty
                    self.restore(
                        history?.selection ?? loc.file.map { [$0] } ?? selection,
                        offset: preserve ? oldOffset : nil)
                    if let pos = history?.offset ?? (self.isGrid && preserve ? oldOffset : nil) {
                        let scroll = self.isGrid ? self.gridScroll : self.scroller
                        scroll.contentView.scroll(to: pos)
                        scroll.reflectScrolledClipView(scroll.contentView)
                    }
                    if filter == nil {
                        self.host.recent.removeAll { $0.path == self.current.path }
                        self.host.recent.insert(self.current, at: 0)
                        self.host.recent = Array(self.host.recent.prefix(12))
                    }
                    if self.active {
                        if preserve { self.host.lastAction = notice }
                        if filter == nil {
                            self.host.win.makeFirstResponder(self.focusView)
                            self.host.address.stringValue = self.current.path
                        }
                        self.host.search.stringValue = term
                        self.host.updateUI()
                    } else if self.host.tab.panes.contains(where: { $0 === self }) {
                        self.decorate()
                        self.host.updateTransferLabels()
                        self.host.updateActions()
                    }
                    if self.dirty { self.reload() }
                }
            } catch {
                DispatchQueue.main.async {
                    guard let self, self.serial == id else { return }
                    self.busy = false
                    self.moreResults.isEnabled = true
                    if !self.available
                        || (filter != nil
                            && (identity != FileID(base.resolvingSymlinksInPath())
                                || !fm.isReadableFile(atPath: base.path)))
                    {
                        self.unavailable()
                    }
                    self.status.stringValue = "⚠ " + error.localizedDescription + "   ·   " + self.current.path
                    self.host.updateActions()
                    if self.active {
                        self.host.notify(self.status.stringValue)
                        self.host.search.stringValue = self.query
                        if filter == nil && exact == nil {
                            self.host.address.stringValue = input
                            self.host.win.makeFirstResponder(self.host.address)
                            self.host.address.currentEditor()?.selectedRange = NSRange(
                                location: (input as NSString).length, length: 0)
                        }
                    }
                }
            }
        }
        queue.addOperation(op)
    }
    func restore(_ urls: [URL], offset: NSPoint? = nil) {
        defer { syncGrid() }
        list.deselectAll(nil)
        list.reloadData()
        status.stringValue = summary
        let paths = Set(urls.map { query.isEmpty ? $0.lastPathComponent : $0.path })
        if let position = offset {
            scroller.contentView.scroll(to: position)
            scroller.reflectScrolledClipView(scroller.contentView)
        }
        if !paths.isEmpty {
            let indexes = IndexSet(
                entries.indices.filter {
                    paths.contains(query.isEmpty ? entries[$0].url.lastPathComponent : entries[$0].url.path)
                })
            list.selectRowIndexes(indexes, byExtendingSelection: false)
            if let first = indexes.first { list.scrollRowToVisible(first) }
        } else if offset == nil && !entries.isEmpty {
            list.scrollRowToVisible(0)
        }
    }
    func tableView(_ tableView: NSTableView, sortDescriptorsDidChange old: [NSSortDescriptor]) {
        guard !changingOrder, let d = list.sortDescriptors.first else { return }
        sorting = d.key ?? "name"
        ascending = d.ascending
        let urls = selected
        entries = Entry.sorted(entries, key: sorting, ascending: ascending)
        restore(urls)
    }
    func numberOfRows(in tableView: NSTableView) -> Int { entries.count }
    func tableViewSelectionDidChange(_ notification: Notification) {
        guard !host.tabs.isEmpty, active else { return }
        if !busy {
            status.stringValue =
                summary
                + (list.numberOfSelectedRows > 0
                    ? "   ·   " + tr("%@ selected", list.numberOfSelectedRows.formatted()) : "")
        }
        host.lastAction = ""
        if list.numberOfSelectedRows > 0 && !busy { host.announce(detail) }
        host.updateActions()
        if QLPreviewPanel.sharedPreviewPanelExists(), let panel = QLPreviewPanel.shared(), panel.isVisible,
            panel.dataSource === list
        {
            panel.reloadData()
        }
    }
    func tableView(_ tableView: NSTableView, typeSelectStringFor tableColumn: NSTableColumn?, row: Int) -> String?
    {
        entries.indices.contains(row) ? entries[row].name : nil
    }
    func tableView(_ tableView: NSTableView, viewFor col: NSTableColumn?, row index: Int) -> NSView? {
        guard let column = col, entries.indices.contains(index) else { return nil }
        let e = entries[index]
        let key = column.identifier.rawValue
        let cell: NSTableCellView
        if let c = list.makeView(withIdentifier: column.identifier, owner: nil) as? NSTableCellView {
            cell = c
        } else {
            cell = NSTableCellView()
            cell.identifier = column.identifier
            let label = text("", key == "name" ? 13 : 12)
            if key != "name" { label.textColor = .secondaryLabelColor }
            var parts = [NSView]()
            if key == "name" {
                let image = NSImageView()
                image.imageScaling = .scaleProportionallyUpOrDown
                image.widthAnchor.constraint(equalToConstant: 21).isActive = true
                image.heightAnchor.constraint(equalToConstant: 21).isActive = true
                parts.append(image)
                cell.imageView = image
            }
            parts.append(label)
            place(row(parts), in: cell, left: 4, right: 4, bottom: 0)
            cell.textField = label
        }
        let value: String
        switch key {
        case "name":
            value = e.name
            cell.imageView?.image = NSWorkspace.shared.icon(forFile: e.url.path)
        case "date": value = e.modified.map { dates.string(from: $0) } ?? "—"
        case "size": value = e.size.map { fileSize($0) } ?? "—"
        default: value = query.isEmpty ? e.kind : e.url.deletingLastPathComponent().path
        }
        cell.textField?.stringValue = value
        cell.alphaValue = host.cutIDs[e.url.path] != nil && host.cutCount == host.clipboard.changeCount ? 0.45 : 1
        cell.toolTip = e.url.path
        return cell
    }
}
extension Pane {
    func tableView(_ tableView: NSTableView, pasteboardWriterForRow row: Int) -> NSPasteboardWriting? {
        ready && entries.indices.contains(row) ? entries[row].url as NSURL : nil
    }
    func destination(_ row: Int, _ operation: NSTableView.DropOperation) -> URL {
        if operation == .on, entries.indices.contains(row), entries[row].folder { return entries[row].url }
        return current
    }
    func dragAction(_ info: NSDraggingInfo) -> NSDragOperation {
        if (info.draggingSource is FileList || info.draggingSource is FileGrid)
            && !NSEvent.modifierFlags.contains(.option)
            && info.draggingSourceOperationMask.contains(.move)
        {
            return .move
        }
        return info.draggingSourceOperationMask.contains(.copy) ? .copy : []
    }
    func tableView(
        _ tableView: NSTableView, validateDrop info: NSDraggingInfo, proposedRow row: Int,
        proposedDropOperation operation: NSTableView.DropOperation
    ) -> NSDragOperation {
        guard host.job == nil, ready, sourceReady(info) else { return [] }
        let dest = destination(row, operation)
        if dest == current { list.setDropRow(-1, dropOperation: .on) }
        if let src = info.draggingSource as? FileList, src === list, dest == current, dragAction(info) == .move,
            query.isEmpty
        {
            return []
        }
        return dragAction(info)
    }
    func tableView(
        _ tableView: NSTableView, acceptDrop info: NSDraggingInfo, row: Int,
        dropOperation operation: NSTableView.DropOperation
    ) -> Bool {
        let urls = host.files(info.draggingPasteboard)
        guard !urls.isEmpty, host.job == nil, ready, sourceReady(info) else { return false }
        let target = destination(row, operation)
        host.activate(self)
        host.transfer(urls, to: target, move: dragAction(info) == .move)
        return true
    }
}
