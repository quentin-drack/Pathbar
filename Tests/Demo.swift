import AppKit

// Record AppKit views with an isolated clipboard, synthetic folders and a disposable volume.
func smoke(_ b: Browser) {
    let root = URL(fileURLWithPath: ProcessInfo.processInfo.environment["DEMO_MOUNT"]!, isDirectory: true)
    let folder = root.appendingPathComponent("Studio")
    let target = root.appendingPathComponent("Delivery")
    let file = folder.appendingPathComponent("Location notes.md")
    b.win.appearance = NSAppearance(named: .darkAqua)
    b.pinned = [folder.path, target.path]
    b.updateSidebar()
    b.win.contentView?.layoutSubtreeIfNeeded()
    b.win.displayIfNeeded()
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
    var stage = 0
    var tick = 0
    b.pane.load(root)
    Timer.scheduledTimer(withTimeInterval: 0.22, repeats: true) { timer in
        tick += 1
        if tick > 95 { exit(1) }
        if b.job != nil || b.tab.panes.contains(where: { $0.busy }) { return }
        let frame = { snapshot("frame-\(stage).png") }
        switch stage {
        case 0:
            b.focusAddress()
            b.address.stringValue = file.path
        case 1:
            frame()
            b.submitPath()
        case 2:
            guard b.selected?.lastPathComponent == file.lastPathComponent else { exit(2) }
            frame()
            snapshot("path.png")
            b.openOther(target, focus: false)
        case 3:
            frame()
            b.copyAcross()
        case 4:
            guard FileID(target.appendingPathComponent(file.lastPathComponent)) != nil else { exit(3) }
            frame()
            snapshot("split.png")
            b.undoFiles()
        case 5:
            guard let sheet = b.win.attachedSheet else { return }
            b.win.endSheet(sheet, returnCode: .alertFirstButtonReturn)
        case 6:
            if b.win.attachedSheet != nil { return }
            guard FileID(target.appendingPathComponent(file.lastPathComponent)) == nil && FileID(file) != nil
            else { exit(4) }
            frame()
            b.toggleSplit()
            b.win.appearance = NSAppearance(named: .aqua)
            b.toggleGrid()
        default:
            b.win.contentView?.layoutSubtreeIfNeeded()
            guard !b.pane.grid.visibleItems().isEmpty else { return }
            snapshot("grid.png")
            b.clipboard.releaseGlobally()
            print("PASS address, select, split, copy, undo and grid")
            exit(0)
        }
        stage += 1
    }
}
