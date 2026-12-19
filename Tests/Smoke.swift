import AppKit
import Quartz

func smoke(_ b: Browser) {
    let dir = URL(fileURLWithPath: fm.currentDirectoryPath).appendingPathComponent("fixture/Projets")
        .resolvingSymlinksInPath()
    var stage = 0
    var count = 0
    func check(_ pass: Bool, _ why: String) {
        if !pass {
            print("FAIL:", why, stage, b.current.path, b.pane.summary, b.pane.status.stringValue)
            exit(1)
        }
        print("PASS", why)
        fflush(stdout)
    }
    func snapshot(_ file: String) {
        let view = b.win.contentView!
        view.layoutSubtreeIfNeeded()
        if let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
            view.cacheDisplay(in: view.bounds, to: rep)
            if let ctx = NSGraphicsContext(bitmapImageRep: rep)?.cgContext {
                ctx.scaleBy(
                    x: CGFloat(rep.pixelsWide) / view.bounds.width, y: CGFloat(rep.pixelsHigh) / view.bounds.height
                )
                ctx.saveGState()
                ctx.translateBy(x: 0, y: view.bounds.height)
                ctx.scaleBy(x: 1, y: -1)
                view.subviews.first?.layer?.render(in: ctx)
                ctx.restoreGState()
                ctx.clip(to: NSRect(x: 180, y: 0, width: view.bounds.width - 180, height: view.bounds.height))
                ctx.translateBy(x: 180, y: 0)
                view.subviews.last?.layer?.render(in: ctx)
            }
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: file))
        }
    }
    if let expected = ProcessInfo.processInfo.environment["CHECK_LANGUAGE"] {
        let language = Bundle.main.preferredLocalizations.first ?? "?"
        let service = Bundle.main.localizedString(forKey: "Open in Pathbar", value: "", table: "ServicesMenu")
        check(!service.isEmpty && (service == "Open in Pathbar") == (expected == "en"), "Finder service " + expected)
        let header = b.pane.list.tableColumns[0].title
        let names = [
            "fr": "Nom", "en": "Name", "de": "Name", "es": "Nombre", "it": "Nome", "pt": "Nome", "ja": "名前",
            "zh-Hans": "名称",
        ]
        print(
            "Language", language, header, tr("New Folder"),
            b.pane.dates.string(from: Date(timeIntervalSince1970: 0)), fileSize(1_536_000))
        check(language == expected && header == names[expected], "language selection for " + expected)
        let normal = dir.appendingPathComponent("Documents")
        check(
            displayName(normal) == "Documents"
                && displayName(home.appendingPathComponent("Documents")) == tr("Documents"), "user names intact")
        check(tr("Move “%@” to Trash?", "Où %@.txt").contains("Où %@.txt"), "filename substitution")
        check(b.contextMenu().item(withTitle: tr("New Folder") + "…") == nil, "no write menu before first load")
        b.win.appearance = NSAppearance(named: .darkAqua)
        b.pane.load(dir.path)
        Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { timer in
            count += 1
            if count > 40 { exit(1) }
            if b.pane.busy { return }
            b.win.contentView?.layoutSubtreeIfNeeded()
            guard let sidebar = b.bar.arrangedSubviews.compactMap({ $0 as? SidebarButton }).first else { exit(1) }
            check(
                sidebar.caption.stringValue == tr("Home") && b.pane.entries.count == 14,
                "localized sidebar and contents")
            check(
                b.pane.summary == listingSummary(Listing(rows: b.pane.entries), searching: false),
                "localized result count")
            check(b.contextMenu().item(withTitle: tr("New Folder") + "…") != nil, "localized menu")
            snapshot("language-" + expected + ".png")
            b.win.setContentSize(NSSize(width: 930, height: 490))
            b.win.contentView?.layoutSubtreeIfNeeded()
            check(b.address.frame.width > 198, "address fits narrow window")
            exit(0)
        }
        return
    }
    let folder = dir.deletingLastPathComponent().appendingPathComponent("Échanges", isDirectory: true)
    let budget = dir.appendingPathComponent("Budget.xlsx")
    func refused(_ block: () throws -> Void) -> Bool {
        do {
            try block()
            return false
        } catch { return true }
    }
    do {
        _ = try Disk.create(folder, folder: true)
        let note = try Disk.child("Brief.txt", of: folder)
        _ = try Disk.create(note, folder: false)
        try Data("Hello".utf8).write(to: note)
        check(
            refused { _ = try Disk.create(note, folder: false) }
                && (try? String(contentsOf: note, encoding: .utf8)) == "Hello", "exclusive creation")
        check(refused { _ = try Disk.child("../evil", of: folder) }, "invalid file name")
        check(refused { _ = try Disk.transfer(folder, into: folder, move: false) }, "prevent recursive copy")
        let nested = try Disk.child("Images", of: folder)
        _ = try Disk.create(nested, folder: true)
        check(refused { _ = try Disk.transfer(folder, into: nested, move: true) }, "prevent nested move")
        let sub = try Disk.transfer(nested, into: folder, move: false)
        check(sub.to.lastPathComponent == "Images 2", "duplicate folder")
        let copied = try Disk.transfer(note, into: folder, move: false)
        check(
            copied.to.lastPathComponent == "Brief 2.txt"
                && (try? String(contentsOf: copied.to, encoding: .utf8)) == "Hello", "keep both files")
        check(refused { _ = try Disk.move(note, copied.to) }, "rename collision")
        let renamed = try Disk.move(note, folder.appendingPathComponent("Résumé.txt"))
        check(!fm.fileExists(atPath: note.path) && FileID(renamed.to) != nil, "rename")
        _ = try renamed.reverse()
        check(FileID(note) != nil, "undo rename")
        let moved = try Disk.transfer(note, into: nested, move: true)
        _ = try moved.reverse()
        check((try? String(contentsOf: note, encoding: .utf8)) == "Hello", "move and reverse")
        let temp = try Disk.create(
            folder.appendingPathComponent("Pathbar-" + UUID().uuidString + ".txt"), folder: false)
        let trashed = try Disk.trash(temp.to)
        _ = try trashed.reverse()
        check(FileID(temp.to) == temp.id, "trash and restore test file")
        try fm.removeItem(at: temp.to)
        let other = try Disk.create(folder.appendingPathComponent("Planning.txt"), folder: false)
        try Data([2]).write(to: other.to, options: .atomic)
        check(refused { _ = try other.reverse() }, "undo refuses replaced file")
        check(
            Completion.paths("Doss", base: dir, hidden: false).first?.lastPathComponent == "Dossier partagé",
            "suggestion with spaces")
        check(
            Completion.paths("Documents/test e", base: dir, hidden: false).first?.lastPathComponent
                == "Test été.txt", "subpath completion")

        check(try Location("~/", relativeTo: dir).directory.path == home.path, "home")
        check(try Location("../Projets", relativeTo: dir).directory.path == dir.path, "relative")
        check(
            try Location("Dossier\\ partagé", relativeTo: dir).directory.lastPathComponent == "Dossier partagé",
            "escaped space")
        check(
            try Location(dir.appendingPathComponent("Dossier partagé").absoluteString, relativeTo: dir).directory
                .lastPathComponent == "Dossier partagé", "file URL")
        check(try Location("Budget.xlsx", relativeTo: dir).file?.lastPathComponent == "Budget.xlsx", "file")
    } catch {
        print(error)
        exit(1)
    }
    b.win.appearance = NSAppearance(named: .darkAqua)
    b.win.contentView?.layoutSubtreeIfNeeded()
    b.win.displayIfNeeded()
    b.pane.load(dir.path)
    Timer.scheduledTimer(withTimeInterval: 0.14, repeats: true) { timer in
        count += 1
        if count > 160 {
            print("timeout", stage, b.pane.status.stringValue)
            exit(1)
        }
        if b.job != nil || b.tab.panes.contains(where: { $0.busy }) { return }
        switch stage {
        case 0:
            check(abs(b.bar.frame.minY) < 1, "sidebar aligned")
            check(b.pane.entries.count == 14, "directory and hidden filter")
            check(b.pane.entries[0].folder && !b.pane.entries[13].folder, "folders first")
            check(b.address.frame.width > 270, "address width")
            snapshot("preview.png")
            let shortcuts = b.bar.arrangedSubviews.compactMap { $0 as? SidebarButton }
            let labels = shortcuts.map { $0.caption.convert($0.caption.bounds, to: b.bar).minX }
            let centers = shortcuts.map { $0.glyph.convert($0.glyph.bounds, to: b.bar).midX }
            check(shortcuts.count >= 10 && Set(labels).count == 1 && Set(centers).count == 1, "sidebar columns")
            check(
                shortcuts.allSatisfy {
                    $0.hitTest(NSPoint(x: $0.frame.midX, y: $0.frame.midY)) === $0 && $0.menu != nil
                }, "sidebar button and context menu")
            b.focusAddress()
            b.address.stringValue = "Documents"
            check(b.address.currentEditor() != nil, "focus address")
            b.address.currentEditor()?.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        case 1:
            check(b.current.lastPathComponent == "Documents" && b.pane.entries.count == 1, "address bar")
            b.goBack()
        case 2:
            check(b.current.path == dir.path, "back")
            b.goNext()
        case 3:
            check(b.current.lastPathComponent == "Documents", "forward")
            b.goUp()
        case 4:
            check(b.current.path == dir.path, "up")
            b.pane.load("Budget.xlsx")
        case 5:
            check(b.selected?.lastPathComponent == "Budget.xlsx", "select file")
            b.search.stringValue = "TEST ETE"
            b.searchChanged()
        case 6:
            check(
                b.pane.entries.count == 1 && b.pane.entries[0].url.lastPathComponent == "Test été.txt",
                "subfolder search")
            b.deep.state = .off
            b.toggleDeep()
        case 7:
            check(b.pane.entries.isEmpty, "current folder search")
            b.search.stringValue = ""
            b.toggleHidden()
        case 8:
            check(b.pane.entries.count == 15, "hidden files")
            b.pane.load("Nonexistent")
        case 9:
            check(b.current.path == dir.path && b.pane.status.stringValue.contains("⚠"), "bad path keeps location")
            check(b.address.stringValue == "Nonexistent", "retain invalid address")
            b.pane.load("Documents")
            b.pane.load("Photos")
        case 10:
            check(b.current.lastPathComponent == "Photos", "latest request wins")
            b.openTab(dir)
        case 11:
            check(b.tabs.count == 2 && b.current.path == dir.path, "new tab")
            b.openOther(folder, focus: false)
        case 12:
            b.win.contentView?.layoutSubtreeIfNeeded()
            check(
                b.tab.panes.count == 2 && b.tab.other?.current.path == folder.path && b.current.path == dir.path,
                "two folders")
            check(
                b.tab.panes.allSatisfy { $0.view.frame.width > 350 && $0.view.frame.width < 510 }, "balanced split"
            )
            b.pane.list.selectRowIndexes([7, 8], byExtendingSelection: false)
            check(b.selection.count == 2, "multiple selection")
            check(b.contextMenu().item(withTitle: tr("Copy to Other Pane")) != nil, "multi context menu")
            let point = b.pane.list.convert(NSPoint(x: 35, y: b.pane.list.rect(ofRow: 7).midY), to: nil)
            let click = NSEvent.mouseEvent(
                with: .rightMouseDown, location: point, modifierFlags: [], timestamp: 0,
                windowNumber: b.win.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!
            check(b.pane.list.menu(for: click) != nil && b.selection.count == 2, "right click preserves selection")
            check(
                b.pane.destination(2, .on).lastPathComponent == "Documents"
                    && b.pane.destination(-1, .on) == b.current, "drop destinations")
            check(b.pane.tableView(b.pane.list, pasteboardWriterForRow: 7) != nil, "drag source")
            b.pane.list.tryToPerform(NSSelectorFromString("copy:"), with: nil)
            check(b.files(b.clipboard).count == 2, "file pasteboard")
            b.switchPane()
            b.pane.list.tryToPerform(NSSelectorFromString("paste:"), with: nil)
        case 13:
            check(
                b.current.path == folder.path && FileID(folder.appendingPathComponent("Budget.xlsx")) != nil
                    && FileID(budget) != nil, "batch paste in other pane")
            check(b.selection.count == 2, "retain selection after copy")
            b.pane.load("Budget.xlsx")
        case 14:
            check(b.contextMenu().item(withTitle: tr("Rename") + "…") != nil, "single-file context menu")
            check(b.pane.list.numberOfPreviewItems(in: nil) == 1, "Quick Look data source")
            let panel = QLPreviewPanel.shared()!
            b.pane.list.beginPreviewPanelControl(panel)
            check(
                (b.pane.list.previewPanel(panel, previewItemAt: 0) as? NSURL)?.lastPathComponent == "Budget.xlsx",
                "Quick Look receives selected item")
            b.pane.list.endPreviewPanelControl(panel)
            b.cutFiles()
            b.cancelCut()
            check(
                b.files(b.clipboard).isEmpty && FileID(folder.appendingPathComponent("Budget.xlsx")) != nil,
                "cancel cut keeps original")
            b.cutFiles()
            b.paste(into: dir.appendingPathComponent("Documents"))
        case 15:
            check(
                FileID(folder.appendingPathComponent("Budget.xlsx")) == nil
                    && FileID(dir.appendingPathComponent("Documents/Budget.xlsx")) != nil, "cut and paste")
            check(b.files(b.clipboard).isEmpty, "successful cut consumed")
            b.undoFiles()
        case 16:
            check(
                FileID(folder.appendingPathComponent("Budget.xlsx")) != nil
                    && FileID(dir.appendingPathComponent("Documents/Budget.xlsx")) == nil, "undo cut")
            b.switchPane()
            b.pane.list.selectRowIndexes([7, 8], byExtendingSelection: false)
            check(
                b.tab.panes.allSatisfy { $0.list.rect(ofColumn: 3).maxX <= $0.scroller.contentSize.width + 1 },
                "columns fit split view")
            snapshot("split.png")
            b.closeTab()
        case 17:
            check(b.current.lastPathComponent == "Photos" && b.tabs.count == 1, "close tab")
            b.reopenTab()
        case 18:
            check(b.tab.panes.count == 2 && b.tab.other?.current.path == folder.path, "reopen split tab")
            b.toggleSplit()
            b.display(Completion.paths("Do", base: dir, hidden: false))
            b.win.contentView?.layoutSubtreeIfNeeded()
            check(
                b.tab.panes.count == 1 && !b.suggestions.isHidden && b.suggestions.frame.height > 55,
                "suggestions panel")
            b.complete()
            check(b.address.stringValue.hasSuffix("Documents/"), "tab completion")
            b.dismissMatches()
            b.pane.load(folder.path)
        case 19:
            check(b.contextMenu().item(withTitle: tr("New Folder") + "…") != nil, "empty context menu")
            _ = try! Disk.create(folder.appendingPathComponent("watch.txt"), folder: false)
        case 20:
            if !b.pane.entries.contains(where: { $0.url.lastPathComponent == "watch.txt" }) { return }
            check(true, "live folder refresh")
            b.search.stringValue = "images"
            b.searchChanged()
            b.stop()
            check(!b.pane.busy && b.search.stringValue.isEmpty, "cancel search")
            b.toggleSplit()
        case 21:
            check(b.tab.panes.count == 2, "toggle split on")
            b.toggleSplit()
            b.newFile()
        case 22:
            guard let sheet = b.win.attachedSheet else {
                check(false, "new file sheet")
                return
            }
            b.win.endSheet(sheet, returnCode: .alertFirstButtonReturn)
        case 23:
            guard b.win.attachedSheet == nil, b.changes.last?.first?.to.lastPathComponent == tr("Untitled.txt") else { return }
            check(FileID(folder.appendingPathComponent(tr("Untitled.txt"))) != nil, "create from sheet")
            b.newFolder()
        case 24:
            guard let sheet = b.win.attachedSheet else {
                check(false, "new folder sheet")
                return
            }
            b.win.endSheet(sheet, returnCode: .alertFirstButtonReturn)
        case 25:
            guard b.win.attachedSheet == nil, b.changes.last?.first?.to.lastPathComponent == tr("New Folder") else { return }
            check(FileID(folder.appendingPathComponent(tr("New Folder"))) != nil, "create folder from sheet")
            b.pane.load(tr("Untitled.txt"))
        case 26:
            b.rename()
        case 27:
            guard let sheet = b.win.attachedSheet, let field = sheet.initialFirstResponder as? NSTextField else {
                check(false, "rename sheet")
                return
            }
            field.stringValue = "Rendez-vous.txt"
            b.win.endSheet(sheet, returnCode: .alertFirstButtonReturn)
        case 28:
            guard b.win.attachedSheet == nil, b.changes.last?.first?.to.lastPathComponent == "Rendez-vous.txt" else { return }
            check(FileID(folder.appendingPathComponent("Rendez-vous.txt")) != nil, "rename from sheet")
            b.pane.load("Rendez-vous.txt")
        case 29:
            b.trash()
        case 30:
            guard let sheet = b.win.attachedSheet else {
                check(false, "trash sheet")
                return
            }
            b.win.endSheet(sheet, returnCode: .alertSecondButtonReturn)
        case 31:
            if b.win.attachedSheet != nil { return }
            check(FileID(folder.appendingPathComponent("Rendez-vous.txt")) != nil, "cancel trash")

            b.win.setContentSize(NSSize(width: 930, height: 490))
            b.win.contentView?.layoutSubtreeIfNeeded()
            check(b.address.frame.width > 205 && b.pane.view.frame.width > 360, "small window")
            b.pane.recursive = true
            b.pane.load(dir)
        case 32:
            b.search.stringValue = "Test été"
            b.searchChanged()
        case 33:
            b.pane.list.selectRowIndexes([0], byExtendingSelection: false)
            b.showParent()
        case 34:
            check(b.selected?.lastPathComponent == "Test été.txt", "reveal search result")
            b.goBack()
        case 35:
            check(
                b.pane.query == "Test été" && b.pane.recursive && b.pane.entries.count == 1
                    && b.selected?.lastPathComponent == "Test été.txt", "history restores query and selection")
            b.goNext()
        case 36:
            check(b.current.lastPathComponent == "Documents" && b.pane.query.isEmpty, "forward restores folder")
            b.toggleGrid()
            b.win.contentView?.layoutSubtreeIfNeeded()
            check(
                b.pane.isGrid && b.pane.grid.selectionIndexPaths.count == 1 && !b.pane.gridScroll.isHidden,
                "grid keeps selection")
            b.openOther(folder, focus: false)
            check(!b.across.isEnabled && !b.relocate.isEnabled, "prevent transfer to loading pane")
            b.moveAcross()
            check(b.job == nil, "reject premature move")
        case 37:
            check(!b.transferGroup.isHidden && b.across.isEnabled, "compact transfer controls")
            check(
                b.gridButton.accessibilityLabel() == tr("List view")
                    && b.across.accessibilityLabel()?.contains(folder.lastPathComponent) == true,
                "accessibility labels")
            b.win.appearance = NSAppearance(named: .aqua)
            snapshot("grid.png")
            let item = NSMenuItem()
            b.toggleRestore(item)
            check(b.restoreEnabled && b.restoreSession(), "opt-in session restore")
        case 38:
            check(
                b.pane.isGrid && b.tab.panes.count == 2 && b.tab.other?.current.path == folder.path,
                "restore split and grid")
            b.toggleRestore(NSMenuItem())
            check(!b.restoreEnabled && b.prefs.data(forKey: "workspace") == nil, "disable session restore")
            b.toggleGrid()
            let renamed = folder.deletingLastPathComponent().appendingPathComponent("Moved")
            try! fm.moveItem(at: folder, to: renamed)
        case 39:
            guard let p = b.tab.other, p.current.lastPathComponent == "Moved" else { return }
            check(p.available && p.entries.count > 0, "follow renamed folder")
            let tmp = dir.appendingPathComponent("Temporary")
            try! fm.createDirectory(at: tmp, withIntermediateDirectories: false)
            p.load(tmp)
        case 40:
            try! fm.removeItem(at: dir.appendingPathComponent("Temporary"))
        case 41:
            guard let p = b.tab.other, !p.available else { return }
            check(!p.retry.isHidden && p.entries.isEmpty && !b.relocate.isEnabled, "missing pane disables writes")
            b.toggleSplit()
            let space = dir.appendingPathComponent("Photos ", isDirectory: true)
            try! fm.createDirectory(at: space, withIntermediateDirectories: false)
            try! Data().write(to: space.appendingPathComponent("Correct.txt"))
            b.pane.load(dir)
        case 42:
            guard let n = b.pane.entries.firstIndex(where: { $0.name == "Photos " }) else {
                check(false, "literal name")
                return
            }
            b.pane.list.selectRowIndexes([n], byExtendingSelection: false)
            b.openSelection()
        case 43:
            check(b.pane.entries.first?.name == "Correct.txt", "open precise folder from list")
            let dir = b.current
            b.pane.load(dir.path)
        case 44:
            check(b.pane.entries.first?.name == "Correct.txt", "open precise pasted path")
            let f = b.current.appendingPathComponent("Correct.txt")
            let moved = b.current.appendingPathComponent("New.txt")
            let pending = try! Disk.move(f, moved)
            try! Data([23]).write(to: f)
            b.changes.append([pending])
            b.undoFiles()
        case 45:
            guard let sheet = b.win.attachedSheet else { return }
            check(
                !b.lastFailures.isEmpty && b.changes.last?.first?.to.lastPathComponent == "New.txt",
                "retain failed undo")
            b.win.endSheet(sheet, returnCode: .alertSecondButtonReturn)
        case 46:
            if b.win.attachedSheet != nil { return }
            check(
                b.changes.last?.first?.to.lastPathComponent != "New.txt"
                    && FileID(b.current.appendingPathComponent("New.txt")) != nil,
                "skip blocked undo without losing file")
            b.pane.load(dir)
        case 47:
            let dir = b.current
            b.perform("Partial", urls: [dir, dir]) { idx, parent in
                if idx == 0 { return try Disk.create(parent.appendingPathComponent("Kept.txt"), folder: false) }
                throw CocoaError(.fileWriteUnknown)
            }
        case 48:
            guard let sheet = b.win.attachedSheet else { return }
            check(
                b.lastFailures.count == 1 && b.changes.last?.count == 1
                    && FileID(dir.appendingPathComponent("Kept.txt")) != nil,
                "partial failure records only successes")
            b.win.endSheet(sheet, returnCode: .alertFirstButtonReturn)
        case 49:
            if b.win.attachedSheet != nil { return }
            b.pane.load("Kept.txt")
        case 50:
            b.rename()
        case 51:
            guard let sheet = b.win.attachedSheet, let field = sheet.initialFirstResponder as? NSTextField else {
                check(false, "guarded rename sheet")
                return
            }
            field.stringValue = "Do not replace.txt"
            try! Data([1]).write(to: dir.appendingPathComponent("Kept.txt"), options: .atomic)
            b.win.endSheet(sheet, returnCode: .alertFirstButtonReturn)
        case 52:
            guard let sheet = b.win.attachedSheet, !b.pane.busy else { return }
            check(
                FileID(dir.appendingPathComponent("Do not replace.txt")) == nil
                    && FileID(dir.appendingPathComponent("Kept.txt")) != nil,
                "preserve replacement during confirmation")
            b.win.endSheet(sheet, returnCode: .alertFirstButtonReturn)
        case 53:
            if b.win.attachedSheet != nil { return }
            let child = dir.appendingPathComponent("Documents/Test été.txt")
            let parent = child.deletingLastPathComponent()
            b.write([child, parent], cut: true)
            check(b.files(b.clipboard).map(\.path) == [parent.path], "nested cut keeps one clipboard root")
            b.cancelCut()
            b.transfer([parent, child], to: dir.appendingPathComponent("Photos "), move: false)
        case 54:
            let target = dir.appendingPathComponent("Photos ")
            check(b.changes.last?.count == 1 && FileID(target.appendingPathComponent("Documents/Test été.txt")) != nil
                && FileID(target.appendingPathComponent("Test été.txt")) == nil, "one copy for overlapping selection")
            b.transfer([dir.appendingPathComponent("Documents/Test été.txt"), dir.appendingPathComponent("Documents")],
                to: target, move: true)
        case 55:
            check(b.win.attachedSheet == nil && b.changes.last?.count == 1
                && FileID(dir.appendingPathComponent("Photos /Documents 2/Test été.txt")) != nil,
                "move overlapping selection without partial failure")
            b.undoFiles()
        case 56:
            check(FileID(dir.appendingPathComponent("Documents/Test été.txt")) != nil, "undo grouped move")
            b.newFile()
        case 57:
            guard let sheet = b.win.attachedSheet, let field = sheet.initialFirstResponder as? NSTextField else { return }
            field.stringValue = "Undo creation.txt"
            b.win.endSheet(sheet, returnCode: .alertFirstButtonReturn)
        case 58:
            guard b.win.attachedSheet == nil, b.changes.last?.first?.to.lastPathComponent == "Undo creation.txt" else { return }
            check(b.selected?.lastPathComponent == "Undo creation.txt", "created item selected for rename")
            b.rename()
        case 59:
            guard let sheet = b.win.attachedSheet, let field = sheet.initialFirstResponder as? NSTextField else { return }
            field.stringValue = "Undo rename.txt"
            b.win.endSheet(sheet, returnCode: .alertFirstButtonReturn)
        case 60:
            guard b.win.attachedSheet == nil, b.changes.last?.first?.to.lastPathComponent == "Undo rename.txt" else { return }
            check(b.selected?.lastPathComponent == "Undo rename.txt", "renamed item selected")
            b.undoFiles()
        case 61:
            guard let creation = b.changes.last?.first else { return }
            check(creation.to.lastPathComponent == "Undo creation.txt" && (try? creation.checkUnmodified()) != nil,
                "history allows undo after reverting rename")
            b.undoFiles()
        case 62:
            guard let sheet = b.win.attachedSheet else { return }
            b.win.endSheet(sheet, returnCode: .alertFirstButtonReturn)
        default:
            guard b.win.attachedSheet == nil, b.changes.last?.first?.to.lastPathComponent != "Undo creation.txt" else { return }
            check(FileID(dir.appendingPathComponent("Undo creation.txt")) == nil
                && FileID(dir.appendingPathComponent("Undo rename.txt")) == nil, "two successive undos in the UI")
            b.clipboard.releaseGlobally()
            exit(0)
        }
        stage += 1
    }
}
