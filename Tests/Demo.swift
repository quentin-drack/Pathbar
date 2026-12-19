import AppKit

// Record AppKit views with an isolated clipboard, synthetic folders and a disposable volume.
func smoke(_ b: Browser) {
    let root = URL(fileURLWithPath: ProcessInfo.processInfo.environment["DEMO_MOUNT"]!, isDirectory: true)
    let folder = root.appendingPathComponent("Studio")
    let target = root.appendingPathComponent("Delivery")
    let file = folder.appendingPathComponent("Location notes.md")
    guard root.path == "/Volumes/Fieldwork" else { exit(6) }
    b.win.setContentSize(NSSize(width: 1160, height: 640))
    b.win.appearance = NSAppearance(named: .darkAqua)
    b.pinned = [folder.path, target.path]
    b.updateSidebar()
    b.win.contentView?.layoutSubtreeIfNeeded()
    b.win.displayIfNeeded()
    func snapshot(_ file: String, step: Int, title: String, light: Bool = false) {
        guard b.tab.panes.allSatisfy({ $0.current.path == root.path || $0.current.path.hasPrefix(root.path + "/") })
        else { exit(7) }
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
            let image = NSImage(size: rep.size)
            image.addRepresentation(rep)
            if !file.isEmpty {
                try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: file))
            }
            let list = b.pane.list
            var focus: NSRect?
            switch stage {
            case 1: focus = b.address.convert(b.address.bounds, to: view)
            case 2, 9, 10:
                if list.selectedRow >= 0 { focus = list.convert(list.rect(ofRow: list.selectedRow), to: view) }
            case 3: focus = b.across.convert(b.across.bounds, to: view)
            case 4:
                if let other = b.tab.other, other.list.selectedRow >= 0 {
                    focus = other.list.convert(other.list.rect(ofRow: other.list.selectedRow), to: view)
                }
            case 6: if let header = b.tab.other?.header { focus = header.convert(header.bounds, to: view) }
            case 8: focus = b.search.convert(b.search.bounds, to: view)
            case 11: focus = b.gridButton.convert(b.gridButton.bounds, to: view)
            default: break
            }
            DemoFrames.step(image, "frame-\(stage).png", step, light ? 4 : 5, title, light: light, focus: focus)
            if file == "split.png" { DemoFrames.social(image) }
        }
    }
    var stage = 0
    var tick = 0
    b.pane.load(root)
    Timer.scheduledTimer(withTimeInterval: 0.22, repeats: true) { timer in
        tick += 1
        if tick > 95 { exit(1) }
        if b.job != nil || b.tab.panes.contains(where: { $0.busy }) { return }
        switch stage {
        case 0:
            b.focusAddress()
            b.address.stringValue = file.path
        case 1:
            snapshot("", step: 1, title: "Press ⌘L and paste a file path")
            b.submitPath()
        case 2:
            guard b.selected?.lastPathComponent == file.lastPathComponent else { exit(2) }
            snapshot("path.png", step: 2, title: "Press Return to select the file")
            b.openOther(target, focus: false)
        case 3:
            snapshot("", step: 3, title: "Open Delivery beside Studio")
            b.copyAcross()
        case 4:
            guard FileID(target.appendingPathComponent(file.lastPathComponent)) != nil else { exit(3) }
            snapshot("split.png", step: 4, title: "Copy the file to Delivery")
            b.undoFiles()
        case 5:
            guard let sheet = b.win.attachedSheet else { return }
            b.win.endSheet(sheet, returnCode: .alertFirstButtonReturn)
        case 6:
            if b.win.attachedSheet != nil { return }
            guard FileID(target.appendingPathComponent(file.lastPathComponent)) == nil && FileID(file) != nil
            else { exit(4) }
            snapshot("", step: 5, title: "Undo the copy with ⌘Z")
            b.toggleSplit()
            b.win.appearance = NSAppearance(named: .aqua)
            b.pane.recursive = true
            b.search.stringValue = "Cove"
            b.searchChanged()
        case 7:
            guard let i = b.pane.entries.firstIndex(where: { $0.name == "Cove map.pdf" }),
                b.pane.entries.count == 4 else { exit(8) }
            b.pane.list.selectRowIndexes([i], byExtendingSelection: false)
        case 8:
            snapshot("search.png", step: 1, title: "Search across subfolders", light: true)
            b.showParent()
        case 9:
            guard b.current.lastPathComponent == "Boards", b.selected?.lastPathComponent == "Cove map.pdf"
            else { exit(9) }
            snapshot("", step: 2, title: "Open the file’s parent folder", light: true)
            b.goBack()
        case 10:
            guard b.pane.query == "Cove", b.selected?.lastPathComponent == "Cove map.pdf" else { exit(10) }
            snapshot("", step: 3, title: "Go back to the same selection", light: true)
            b.toggleGrid()
        case 11:
            guard !b.pane.grid.visibleItems().isEmpty else { return }
            snapshot("", step: 4, title: "Switch to grid view with ⌘1", light: true)
            b.pane.load(folder)
        default:
            guard !b.pane.grid.visibleItems().isEmpty else { return }
            snapshot("grid.png", step: 4, title: "Grid view", light: true)
            b.clipboard.releaseGlobally()
            print("PASS address, select, split, copy, undo, search, restore and grid")
            exit(0)
        }
        stage += 1
    }
}
