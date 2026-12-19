import AppKit

// Exercise the real dialog in the isolated test app. Never request a system permission.
private func checkAccessIntro(_ b: Browser) {
    func descendants(_ view: NSView) -> [NSView] {
        [view] + view.subviews.flatMap(descendants)
    }
    var shown = 0
    let timer = Timer(timeInterval: 0.1, repeats: true) { _ in
        guard let content = NSApp.modalWindow?.contentView else { return }
        let controls = descendants(content)
        let buttons = controls.compactMap { $0 as? NSButton }
        guard let next = buttons.first(where: { $0.title == tr("Continue") }),
            let settings = buttons.first(where: { $0.action == #selector(Browser.openDiskSettings) }),
            let path = controls.compactMap({ $0 as? NSPathControl }).first
        else { fatalError("Missing folder access controls") }
        precondition(path.url?.path == Bundle.main.bundlePath && !settings.visibleRect.isEmpty)
        if shown == 0 {
            let count = b.queuedURLs.count
            let folder = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("Folder With Spaces")
            b.receive([folder])
            precondition(b.settingUpAccess && b.queuedURLs.count == count + 1 && b.queuedURLs.last == folder)
            b.queuedURLs.removeLast()
        }
        shown += 1
        next.performClick(nil)
    }
    RunLoop.main.add(timer, forMode: .modalPanel)
    defer { timer.invalidate() }
    b.offerFolderAccessOnce()
    b.offerFolderAccessOnce()
    precondition(shown == 1 && !b.settingUpAccess)
    guard let menu = NSApp.mainMenu?.items.first?.submenu,
        let index = menu.items.firstIndex(where: { $0.action == #selector(Browser.showFolderAccess) })
    else { fatalError("Missing Folder Access menu") }
    menu.performActionForItem(at: index)
    precondition(shown == 2)
}

func smoke(_ b: Browser) {
    let dir = Bundle.main.bundleURL.deletingLastPathComponent()
    let expected = dir.appendingPathComponent("Folder With Spaces")
    let report = dir.appendingPathComponent("result")
    var count = 0
    let matches = { b.pane.ready && FileID(b.current) == FileID(expected) }
    checkAccessIntro(b)
    if !b.queuedURLs.isEmpty { b.receive(b.queuedURLs) }
    Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { timer in
        count += 1
        if matches() {
            if b.current.lastPathComponent == "Folder With Spaces" {
                b.clipboard.clearContents()
                b.clipboard.writeObjects([dir as NSURL])
                var failure: NSString?
                b.openInPathbar(b.clipboard, userData: nil, error: &failure)
                b.clipboard.releaseGlobally()
                return
            }
        }
        if b.pane.ready && FileID(b.current) == FileID(dir) {
            try! "PASS first-run folder access, manual reopen, command line, Launch Services and Finder service handler\n".write(
                to: report, atomically: true, encoding: .utf8)
            exit(0)
        }
        if count > 110 {
            try! "FAIL folder event\n".write(to: report, atomically: true, encoding: .utf8)
            exit(1)
        }
    }
}
