import AppKit
import ImageIO
import Quartz

private let imageQueue: OperationQueue = {
    let queue = OperationQueue()
    queue.maxConcurrentOperationCount = 3
    queue.qualityOfService = .utility
    return queue
}()

final class Tile: NSCollectionViewItem {
    static let id = NSUserInterfaceItemIdentifier("PathbarTile")
    let icon = NSImageView(), caption = text("", 12)
    var request: Operation?
    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 116, height: 110))
        view.wantsLayer = true
        view.layer?.cornerRadius = 9
        icon.imageScaling = .scaleProportionallyUpOrDown
        place(icon, in: view, top: 6, left: 8, right: 8, height: 70)
        caption.maximumNumberOfLines = 2
        caption.alignment = .center
        caption.lineBreakMode = .byTruncatingMiddle
        place(caption, in: view, below: icon, top: 3, left: 3, right: 3, height: 29)
    }
    override var isSelected: Bool { didSet { paint() } }
    func paint() {
        view.layer?.backgroundColor =
            isSelected ? NSColor.controlAccentColor.withAlphaComponent(0.23).cgColor : nil
        view.layer?.borderWidth = isSelected ? 1.5 : 0
        view.layer?.borderColor = NSColor.controlAccentColor.cgColor
    }
    func configure(_ entry: Entry) {
        request?.cancel()
        let url = entry.url
        caption.stringValue = entry.name
        view.toolTip = url.path
        view.setAccessibilityLabel(entry.name)
        icon.image = NSWorkspace.shared.icon(forFile: url.path)
        paint()
        guard
            ["jpg", "jpeg", "png", "tif", "tiff", "heic", "webp", "gif", "avif"].contains(
                url.pathExtension.lowercased()), !entry.folder
        else { return }
        let op = BlockOperation()
        op.addExecutionBlock { [weak self, weak op] in
            guard let op, !op.isCancelled,
                let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                let image = CGImageSourceCreateThumbnailAtIndex(
                    source, 0,
                    [
                        kCGImageSourceCreateThumbnailFromImageAlways: true,
                        kCGImageSourceCreateThumbnailWithTransform: true,
                        kCGImageSourceThumbnailMaxPixelSize: 192,
                    ] as CFDictionary)
            else { return }
            DispatchQueue.main.async {
                guard let self, self.request === op, !op.isCancelled else { return }
                self.icon.image = NSImage(cgImage: image, size: .zero)
            }
        }
        request = op
        imageQueue.addOperation(op)
    }
    override func prepareForReuse() {
        request?.cancel()
        request = nil
        super.prepareForReuse()
    }
}

final class FileGrid: NSCollectionView {
    weak var owner: Pane?
    override func becomeFirstResponder() -> Bool {
        owner?.list.focus()
        return super.becomeFirstResponder()
    }
    override func mouseDown(with event: NSEvent) {
        owner?.list.focus()
        let hit = indexPathForItem(at: convert(event.locationInWindow, from: nil))
        super.mouseDown(with: event)
        if event.clickCount == 2, hit != nil { owner?.host.openSelection() }
    }
    override func menu(for e: NSEvent) -> NSMenu? {
        window?.makeFirstResponder(self)
        if let n = indexPathForItem(at: convert(e.locationInWindow, from: nil)) {
            if !selectionIndexPaths.contains(n) { selectionIndexPaths = [n] }
        } else {
            selectionIndexPaths = []
        }
        owner?.acceptGridSelection()
        return owner?.host.contextMenu()
    }
    override func keyDown(with e: NSEvent) {
        if [36, 76, 51, 49, 120, 48, 53].contains(e.keyCode) || e.modifierFlags.contains(.option) {
            owner?.list.keyDown(with: e)
        } else {
            super.keyDown(with: e)
        }
    }
    @objc func copy(_ sender: Any?) { owner?.host.copyFiles() }
    @objc func cut(_ sender: Any?) { owner?.host.cutFiles() }
    @objc func paste(_ sender: Any?) { owner?.host.pasteFiles() }
    @objc func undo(_ sender: Any?) { owner?.host.undoFiles() }
    override func acceptsPreviewPanelControl(_ panel: QLPreviewPanel!) -> Bool { true }
    override func beginPreviewPanelControl(_ panel: QLPreviewPanel!) { panel.dataSource = owner?.list }
    override func endPreviewPanelControl(_ panel: QLPreviewPanel!) { panel.dataSource = nil }
}

extension Pane: NSCollectionViewDataSource, NSCollectionViewDelegate {
    var focusView: NSView { isGrid ? grid : list }
    func configureGrid() {
        let layout = NSCollectionViewFlowLayout()
        layout.itemSize = NSSize(width: 116, height: 110)
        layout.sectionInset = NSEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        layout.minimumInteritemSpacing = 6
        layout.minimumLineSpacing = 8
        grid.collectionViewLayout = layout
        grid.owner = self
        grid.dataSource = self
        grid.delegate = self
        grid.isSelectable = true
        grid.allowsMultipleSelection = true
        grid.register(Tile.self, forItemWithIdentifier: Tile.id)
        grid.registerForDraggedTypes([.fileURL])
        grid.setDraggingSourceOperationMask([.copy, .move], forLocal: true)
        grid.setDraggingSourceOperationMask(.copy, forLocal: false)
        gridScroll.hasVerticalScroller = true
        gridScroll.autohidesScrollers = true
        gridScroll.documentView = grid
        place(gridScroll, in: view, below: header, top: 2, bottom: 25)
        gridScroll.isHidden = true
    }
    func setGrid(_ show: Bool) {
        isGrid = show
        scroller.isHidden = show
        gridScroll.isHidden = !show
        if show { syncGrid() } else if list.selectedRow >= 0 { list.scrollRowToVisible(list.selectedRow) }
    }
    func syncGrid() {
        guard isGrid else { return }
        syncingGrid = true
        grid.reloadData()
        let indexes = Set(list.selectedRowIndexes.map { IndexPath(item: $0, section: 0) })
        grid.selectionIndexPaths = indexes
        if let first = indexes.min() { grid.scrollToItems(at: [first], scrollPosition: .nearestVerticalEdge) }
        syncingGrid = false
    }
    func acceptGridSelection() {
        guard isGrid, !syncingGrid else { return }
        list.selectRowIndexes(IndexSet(grid.selectionIndexPaths.map(\.item)), byExtendingSelection: false)
    }
    func collectionView(_ view: NSCollectionView, numberOfItemsInSection section: Int) -> Int { entries.count }
    func collectionView(_ view: NSCollectionView, itemForRepresentedObjectAt path: IndexPath)
        -> NSCollectionViewItem
    {
        let tile = view.makeItem(withIdentifier: Tile.id, for: path) as! Tile
        let e = entries[path.item]
        tile.configure(e)
        tile.view.alphaValue =
            host.cutIDs[e.url.path] != nil && host.cutCount == host.clipboard.changeCount ? 0.45 : 1
        return tile
    }
    func collectionView(_ view: NSCollectionView, didSelectItemsAt paths: Set<IndexPath>) { acceptGridSelection() }
    func collectionView(_ view: NSCollectionView, didDeselectItemsAt paths: Set<IndexPath>) {
        acceptGridSelection()
    }
    func collectionView(_ view: NSCollectionView, pasteboardWriterForItemAt path: IndexPath)
        -> NSPasteboardWriting?
    {
        tableView(list, pasteboardWriterForRow: path.item)
    }
    func collectionView(
        _ view: NSCollectionView, validateDrop info: NSDraggingInfo,
        proposedIndexPath path: AutoreleasingUnsafeMutablePointer<NSIndexPath>,
        dropOperation operation: UnsafeMutablePointer<NSCollectionView.DropOperation>
    ) -> NSDragOperation {
        guard host.job == nil, ready, sourceReady(info) else { return [] }
        let n = (path.pointee as IndexPath).item
        if entries.indices.contains(n), entries[n].folder {
            operation.pointee = .on
        } else {
            operation.pointee = .before
        }
        return dragAction(info)
    }
    func collectionView(
        _ view: NSCollectionView, acceptDrop info: NSDraggingInfo, indexPath: IndexPath,
        dropOperation: NSCollectionView.DropOperation
    ) -> Bool {
        tableView(list, acceptDrop: info, row: indexPath.item, dropOperation: dropOperation == .on ? .on : .above)
    }
    func sourceReady(_ info: NSDraggingInfo) -> Bool {
        let source = (info.draggingSource as? FileList)?.owner ?? (info.draggingSource as? FileGrid)?.owner
        return source?.ready ?? true
    }
}
extension Browser {
    @objc func toggleGrid() {
        pane.setGrid(!pane.isGrid)
        win.makeFirstResponder(pane.focusView)
        updateUI()
    }
}
