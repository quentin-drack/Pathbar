import AppKit
import Quartz

extension Browser {
    func files(_ board: NSPasteboard) -> [URL] {
        (board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? [])
            .filter { $0.isFileURL && ($0.host ?? "").isEmpty }
    }
    func write(_ input: [URL], cut: Bool) {
        let urls = Disk.selectionRoots(input)
        guard !urls.isEmpty else { return }
        clipboard.clearContents()
        guard clipboard.writeObjects(urls.map { $0 as NSURL }) else {
            notify(tr("Could not copy"))
            return
        }
        cutCount = cut ? clipboard.changeCount : -1
        cutIDs = [:]
        if cut { for u in urls { cutIDs[u.path] = FileID(u) } }
        for p in tab.panes {
            p.list.setNeedsDisplay(p.list.visibleRect)
            p.redraw()
        }
        notify(
            cut
                ? tr("Move: %@   ·   ⌘V to paste     Esc to cancel", urls.count.formatted())
                : tr("Copy: %@   ·   ⌘V to paste", urls.count.formatted()))
    }
    @objc func cutFiles() {
        guard canWrite else { return }
        write(selection, cut: true)
    }
    @objc func copyFiles() { write(selection, cut: false) }
    @objc func copyPath() {
        let paths = (selection.isEmpty ? [current] : selection).map(\.path).joined(separator: "\n")
        clipboard.clearContents()
        clipboard.setString(paths, forType: .string)
        for p in tab.panes { p.redraw() }
        notify(tr("Copied") + "   ·   " + paths)
    }
    @objc func pasteFiles() { paste(into: current) }
    @objc func pasteInside() { if let u = selected { paste(into: u) } }
    func paste(into folder: URL) {
        let urls = files(clipboard)
        guard !urls.isEmpty else {
            notify(tr("The clipboard contains no files."))
            return
        }
        let cut = clipboard.changeCount == cutCount
        if cut && !urls.allSatisfy({ cutIDs[$0.path] != nil && cutIDs[$0.path] == FileID($0) }) {
            notify(tr("The selection changed. Cut the items again."))
            return
        }
        transfer(urls, to: folder, move: cut, fromClipboard: cut)
    }
    var canWrite: Bool { job == nil && pane.ready }
    @objc func duplicate() {
        runTransfer(selection, target: nil, move: false)
    }
    @objc func copyAcross() {
        if let other = tab.other, other.ready { transfer(selection, to: other.current, move: false) }
    }
    @objc func moveAcross() {
        if let other = tab.other, other.ready { transfer(selection, to: other.current, move: true) }
    }
    func transfer(_ urls: [URL], to target: URL, move: Bool, fromClipboard: Bool = false) {
        runTransfer(urls, target: target, move: move, cutMark: fromClipboard ? cutCount : -1)
    }
    private func runTransfer(_ input: [URL], target: URL?, move: Bool, cutMark: Int = -1) {
        guard canWrite else { return }
        let urls = Disk.selectionRoots(input)
        let title = target == nil ? tr("Duplicating") : (move ? tr("Moving") : tr("Copying"))
        let op = BlockOperation()
        let expected = target.flatMap { FileID($0.resolvingSymlinksInPath()) }
        perform(title, urls: urls, cutMark: cutMark, operation: op) { [weak self] i, u in
            let parent = target ?? u.deletingLastPathComponent()
            if target != nil && (expected == nil || FileID(parent.resolvingSymlinksInPath()) != expected) {
                throw Location.Issue.missing
            }
            return try Disk.transfer(
                u, into: parent, move: move,
                progress: { bytes, total in
                    DispatchQueue.main.async {
                        guard let self, self.job === op, !op.isCancelled else { return }
                        self.meter.isHidden = false
                        self.meter.doubleValue = total == 0 ? 0 : Double(bytes) / Double(total)
                        self.activity =
                            "\(i+1)/\(urls.count)   \(fileSize(bytes)) / \(fileSize(total))   ·   \(u.path) → \(parent.path)"
                        self.updateActions()
                    }
                }, cancelled: { op.isCancelled })
        }
    }
    @objc func trash() {
        let urls = Disk.selectionRoots(selection)
        guard canWrite, !urls.isEmpty else { return }
        let identities = urls.map { FileID($0) }
        let question =
            urls.count == 1
            ? tr("Move “%@” to Trash?", displayName(urls[0]))
            : tr("Move these %@ items to Trash?", urls.count.formatted())
        confirm(
            question, tr("You can restore items from the Trash."),
            tr("Move to Trash"), paths: urls
        ) { [weak self] in
            self?.perform(tr("Trash"), urls: urls) { i, u in
                guard identities[i] != nil, identities[i] == FileID(u) else {
                    throw Problem(tr("This item was replaced or moved."))
                }
                return try Disk.trash(u)
            }
        }
    }
    private func readableDetails(_ lines: [String]) -> NSScrollView {
        let scroll = NSScrollView(
            frame: NSRect(x: 0, y: 0, width: 440, height: min(200, max(64, CGFloat(lines.count) * 33))))
        let report = NSTextView(frame: scroll.bounds)
        report.string = lines.joined(separator: "\n\n")
        report.isEditable = false
        report.isSelectable = true
        report.isVerticallyResizable = true
        report.textContainer?.widthTracksTextView = true
        scroll.hasVerticalScroller = true
        scroll.documentView = report
        return scroll
    }
    func confirm(
        _ title: String, _ description: String, _ action: String, paths: [URL], _ run: @escaping () -> Void
    ) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = description
        alert.accessoryView = readableDetails(paths.map(\.path))
        alert.addButton(withTitle: action)
        alert.addButton(withTitle: tr("Cancel")).keyEquivalent = "\u{1b}"
        alert.beginSheetModal(for: win) { if $0 == .alertFirstButtonReturn { run() } }
    }
    @objc func undoFiles() {
        guard job == nil, !pane.busy, let batch = changes.last else { return }
        let reverse = { [weak self] in
            guard let self, self.job == nil else { return }
            self.perform(tr("Undoing"), urls: batch.map(\.to), undoing: true) { i, _ in try batch[i].reverse() }
        }
        if batch.contains(where: { $0.from == nil || $0.originalTrash != nil }) {
            confirm(
                batch.contains(where: { $0.originalTrash != nil })
                    ? tr("Restore originals and trash transferred copies?") : tr("Undo creation or copy?"),
                tr("Created items and their contents will move to Trash. Total: %@.", batch.count.formatted()),
                tr("Undo Operation"), paths: batch.map(\.to), reverse)
        } else {
            reverse()
        }
    }

    func perform(
        _ title: String, urls: [URL], cutMark: Int = -1, undoing: Bool = false,
        operation: BlockOperation = BlockOperation(),
        work: @escaping (Int, URL) throws -> Change
    ) {
        guard undoing ? job == nil : canWrite, !urls.isEmpty else {
            NSSound.beep()
            return
        }
        let op = operation
        job = op
        activity = title + "…"
        updateActions()
        // The operation runs to a completion callback even if cancelled before its first item.
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var done = [Change]()
            var failures = [String]()
            var completed = Set<Int>()
            for (i, u) in urls.enumerated() {
                if op.isCancelled { break }
                DispatchQueue.main.async {
                    guard let self, !op.isCancelled else { return }
                    self.activity = "\(title)   \(i+1)/\(urls.count)   ·   \(u.lastPathComponent)"
                    self.updateActions()
                }
                do {
                    done.append(try work(i, u))
                    completed.insert(i)
                } catch is CancellationError { break } catch {
                    failures.append(u.lastPathComponent + " — " + error.localizedDescription)
                }
            }
            let successes = done
            let errors = failures
            let indexes = completed
            DispatchQueue.main.async {
                guard let self else { return }
                self.job = nil
                self.meter.isHidden = true
                if undoing, let old = self.changes.popLast() {
                    var restored = [FileID: (Change, Change)]()
                    for (i, back) in zip(indexes.sorted(), successes) where old[i].from != nil {
                        if let id = back.id { restored[id] = (old[i], back) }
                    }
                    if !restored.isEmpty {
                        for i in self.changes.indices {
                            for j in self.changes[i].indices {
                                if let id = self.changes[i][j].id, let pair = restored[id] {
                                    self.changes[i][j].recordRestoredMove(pair.0, pair.1)
                                }
                            }
                        }
                    }
                    let rest = old.indices.filter { !indexes.contains($0) }.map { old[$0] }
                    if !rest.isEmpty { self.changes.append(rest) }
                } else if !successes.isEmpty {
                    self.changes.append(successes)
                    if self.changes.count > 30 { self.changes.removeFirst() }
                }
                if cutMark >= 0 && cutMark == self.clipboard.changeCount {
                    let rest = urls.indices.filter { !indexes.contains($0) }.map { urls[$0] }
                    if rest.isEmpty {
                        self.clipboard.clearContents()
                        self.cutIDs.removeAll()
                        self.cutCount = -1
                    } else {
                        self.write(rest, cut: true)
                    }
                }
                let targets = successes.map(\.to)
                for t in self.tabs {
                    for p in t.panes {
                        let visible = t === self.tab
                        let here = targets.filter {
                            $0.deletingLastPathComponent().standardizedFileURL.path
                                == p.current.standardizedFileURL.path
                        }
                        if visible && !p.busy {
                            if !here.isEmpty && p.query.isEmpty {
                                p.load(p.current, filter: "", selection: here)
                            } else {
                                p.reload()
                            }
                        } else {
                            p.dirty = true
                        }
                    }
                }
                let outcome = op.isCancelled ? tr("Stopped") : errors.isEmpty ? tr("Completed") : tr("Last errors")
                self.notify(outcome + "   ·   \(successes.count)/\(urls.count)")
                if !errors.isEmpty {
                    let alert = NSAlert()
                    alert.messageText =
                        title + "   ·   "
                        + tr("Failed: %@ of %@", errors.count.formatted(), urls.count.formatted())
                    self.lastFailures = errors
                    alert.accessoryView = self.readableDetails(errors)
                    alert.addButton(withTitle: tr("Close"))
                    if undoing { alert.addButton(withTitle: tr("Skip this undo")) }
                    alert.beginSheetModal(for: self.win) { response in
                        if undoing && response == .alertSecondButtonReturn { self.skipUndo() }
                    }
                }
            }
        }
    }

    func skipUndo() {
        guard job == nil else { return }
        _ = changes.popLast()
        updateActions()
    }
    @objc func failureReport() {
        guard !lastFailures.isEmpty else { return }
        let panel = NSAlert()
        panel.messageText = tr("Last errors")
        panel.accessoryView = readableDetails(lastFailures)
        panel.beginSheetModal(for: win)
    }
    @objc func newFolder() { nameSheet(folder: true) }
    @objc func newFile() { nameSheet(folder: false) }
    @objc func rename() {
        guard selection.count == 1, let url = selected else { return }
        nameSheet(folder: Entry.isFolder(url), source: url)
    }
    func nameSheet(folder: Bool, source: URL? = nil) {
        guard canWrite else {
            NSSound.beep()
            return
        }
        let parent = source?.deletingLastPathComponent() ?? current
        let originalID = source.flatMap(FileID.init)
        let parentID = FileID(parent.resolvingSymlinksInPath())
        let title = source != nil ? tr("Rename") : (folder ? tr("New Folder") : tr("New File"))
        let proposed =
            source
            ?? Disk.unique(
                parent.appendingPathComponent(folder ? tr("New Folder") : tr("Untitled.txt")), folder: folder)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = parent.path
        let field = NSTextField(string: proposed.lastPathComponent)
        field.frame = NSRect(x: 0, y: 0, width: 350, height: 26)
        field.cell?.isScrollable = true
        alert.accessoryView = field
        alert.addButton(withTitle: source == nil ? tr("Create") : tr("Rename"))
        alert.addButton(withTitle: tr("Cancel")).keyEquivalent = "\u{1b}"
        alert.window.initialFirstResponder = field
        alert.beginSheetModal(for: win) { [weak self] code in
            guard let self, code == .alertFirstButtonReturn else { return }
            let name = field.stringValue
            if name == source?.lastPathComponent { return }
            self.perform(title, urls: [source ?? parent]) { _, _ in
                guard parentID != nil, parentID == FileID(parent.resolvingSymlinksInPath()) else {
                    throw Location.Issue.missing
                }
                if let original = source, originalID == nil || originalID != FileID(original) {
                    throw Problem(tr("This item was replaced or moved."))
                }
                let target = try Disk.child(name, of: parent)
                if let original = source { return try Disk.move(original, target) }
                return try Disk.create(target, folder: folder)
            }
        }
        field.selectText(nil)
        if !folder {
            field.currentEditor()?.selectedRange = NSRange(
                location: 0, length: (proposed.deletingPathExtension().lastPathComponent as NSString).length)
        }
    }
    @objc func reveal() {
        if selection.isEmpty {
            NSWorkspace.shared.open(current)
        } else {
            NSWorkspace.shared.activateFileViewerSelecting(selection)
        }
    }
    @objc func openSelection() {
        guard pane.ready, let first = selected else { return }
        if Entry.isFolder(first) {
            pane.load(first)
        } else if !NSWorkspace.shared.open(first) {
            notify(tr("Could not open this file."))
        }
    }
    @objc func showParent() {
        if let u = selected { pane.load(u.deletingLastPathComponent(), selection: [u]) }
    }
    @objc func openWith(_ item: NSMenuItem) {
        guard let app = item.representedObject as? URL else { return }
        NSWorkspace.shared.open(selection, withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
        { [weak self] _, err in
            if let error = err { DispatchQueue.main.async { self?.notify(error.localizedDescription) } }
        }
    }
    @objc func quickLook() {
        guard !selection.isEmpty, let panel = QLPreviewPanel.shared() else { return }
        if panel.isVisible {
            panel.orderOut(nil)
            return
        }
        win.makeFirstResponder(pane.focusView)
        panel.makeKeyAndOrderFront(nil)
        panel.updateController()
        panel.reloadData()
    }
    @objc func shareSelection() {
        let picker = NSSharingServicePicker(items: selection)
        share = picker
        picker.show(relativeTo: previewButton.bounds, of: previewButton, preferredEdge: .minY)
    }
    @objc func info() {
        let url = selected ?? current
        let values = try? url.resourceValues(forKeys: [
            .creationDateKey, .contentModificationDateKey, .fileSizeKey, .localizedTypeDescriptionKey,
            .isWritableKey,
        ])
        var lines = [url.path, values?.localizedTypeDescription ?? ""]
        if let n = values?.fileSize, !Entry.isFolder(url) {
            lines.append(fileSize(Int64(n)))
        }
        if let d = values?.creationDate { lines.append(tr("Created %@", pane.dates.string(from: d))) }
        if let d = values?.contentModificationDate { lines.append(tr("Modified %@", pane.dates.string(from: d))) }
        lines.append(values?.isWritable == true ? tr("Read and write") : tr("Read only"))
        let a = NSAlert()
        a.messageText = displayName(url)
        a.informativeText = lines.joined(separator: "\n")
        a.icon = NSWorkspace.shared.icon(forFile: url.path)
        a.beginSheetModal(for: win)
    }
}
extension Pane {
    func redraw() {
        if isGrid { syncGrid() }
        let range = list.rows(in: list.visibleRect)
        if range.length > 0 {
            list.reloadData(
                forRowIndexes: IndexSet(integersIn: range.location..<NSMaxRange(range)),
                columnIndexes: IndexSet(integersIn: 0..<list.numberOfColumns))
        }
    }
}
