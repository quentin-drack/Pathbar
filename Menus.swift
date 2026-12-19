import AppKit

extension Browser {
    @discardableResult
    func item(
        _ menu: NSMenu, _ title: String, _ action: Selector, _ key: String = "",
        _ mods: NSEvent.ModifierFlags = .command, responder: Bool = false, icon: String? = nil
    ) -> NSMenuItem {
        let a = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
        a.keyEquivalentModifierMask = mods
        if !responder { a.target = self }
        if let name = icon { a.image = symbol(name) }
        return a
    }
    func createMenu() {
        let main = NSMenu()
        func menu(_ name: String) -> NSMenu {
            let m = NSMenu(title: name)
            let i = main.addItem(withTitle: name, action: nil, keyEquivalent: "")
            i.submenu = m
            return m
        }
        let app = menu("Pathbar")
        item(app, tr("Folder Access…"), #selector(showFolderAccess))
        item(app, tr("Restore tabs on launch"), #selector(toggleRestore(_:))).state = restoreEnabled ? .on : .off
        app.addItem(.separator())
        item(app, tr("Hide Pathbar"), #selector(NSApplication.hide(_:)), "h", responder: true)
        item(app, tr("Quit Pathbar"), #selector(NSApplication.terminate(_:)), "q", responder: true)
        let file = menu(tr("File"))
        item(file, tr("Open"), #selector(openSelection), "o")
        item(file, tr("Reveal in Finder"), #selector(reveal), "r", [.command, .shift])
        item(file, tr("Copy Path"), #selector(copyPath), "c", [.command, .option])
        item(file, tr("Toggle Favorite"), #selector(togglePin), "d")
        item(file, tr("New Folder"), #selector(newFolder), "n", [.command, .shift])
        item(file, tr("New File"), #selector(newFile), "n")
        item(file, tr("New Tab"), #selector(newTab), "t")
        item(file, tr("Reopen Closed Tab"), #selector(reopenTab), "t", [.command, .shift])
        item(file, tr("Close Tab"), #selector(closeTab), "w")
        file.addItem(.separator())
        item(file, tr("Quick Look"), #selector(quickLook), "y")
        item(file, tr("Get Info"), #selector(info), "i")
        item(file, tr("Rename"), #selector(rename), String(UnicodeScalar(NSF2FunctionKey)!), [])
        item(file, tr("Duplicate"), #selector(duplicate), "d", [.command, .shift])
        item(file, tr("Move to Trash"), #selector(trash), "\u{8}")
        let edit = menu(tr("Edit"))
        for (name, action, key) in [
            (tr("Undo"), "undo:", "z"), (tr("Cut"), "cut:", "x"), (tr("Copy"), "copy:", "c"),
            (tr("Paste"), "paste:", "v"), (tr("Select All"), "selectAll:", "a"),
        ] {
            item(edit, name, NSSelectorFromString(action), key, responder: true)
        }
        let nav = menu(tr("Go"))
        item(nav, tr("Edit Path"), #selector(focusAddress), "l")
        item(nav, tr("Search"), #selector(focusSearch), "f")
        item(nav, tr("Back"), #selector(goBack), "[")
        item(nav, tr("Forward"), #selector(goNext), "]")
        item(nav, tr("Parent Folder"), #selector(goUp), String(UnicodeScalar(NSUpArrowFunctionKey)!))
        item(nav, tr("Refresh"), #selector(refresh), "r")
        item(nav, tr("Toggle Hidden Files"), #selector(toggleHidden), ".", [.command, .shift])
        nav.addItem(.separator())
        item(nav, tr("Split View"), #selector(toggleSplit), "s", [.command, .shift])
        item(nav, tr("Switch Pane"), #selector(switchPane), "2", [.control])
        item(nav, tr("Next Tab"), #selector(cycleTab), "\t", [.control])
        item(nav, tr("Previous Tab"), #selector(previousTab), "\t", [.control, .shift])
        item(nav, tr("Switch between grid and list"), #selector(toggleGrid), "1")
        item(nav, tr("Last errors"), #selector(failureReport))
        NSApp.mainMenu = main
    }
    @objc func recentMenu(_ sender: NSButton) {
        let m = NSMenu()
        for u in recent { item(m, u.path, #selector(visit(_:)), icon: "folder").representedObject = u }
        m.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.maxY), in: sender)
    }
    @objc func more(_ sender: NSButton) {
        contextMenu().popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.maxY), in: sender)
    }
    func folderItems(_ m: NSMenu, _ url: URL) {
        item(m, tr("Open in New Tab"), #selector(sideTab(_:)), icon: "plus.square").representedObject =
            url
        item(m, tr("Open Side by Side"), #selector(sideSplit(_:)), icon: "rectangle.split.2x1").representedObject =
            url
        item(
            m, pinned.contains(url.path) ? tr("Remove from Favorites") : tr("Add to Favorites"),
            #selector(sidePin(_:)),
            icon: "star"
        ).representedObject = url
    }
    func sideMenu(_ url: URL) -> NSMenu {
        let m = NSMenu()
        folderItems(m, url)
        item(m, tr("Copy Path"), #selector(sideCopy(_:)), icon: "link").representedObject = url
        return m
    }
    @objc func sideTab(_ sender: NSMenuItem) { if let u = sender.representedObject as? URL { openTab(u) } }
    @objc func sideSplit(_ sender: NSMenuItem) { if let u = sender.representedObject as? URL { openOther(u) } }
    @objc func sideCopy(_ sender: NSMenuItem) {
        if let u = sender.representedObject as? URL {
            clipboard.clearContents()
            clipboard.setString(u.path, forType: .string)
            notify(tr("Copied") + "   ·   " + u.path)
        }
    }
    @objc func sidePin(_ sender: NSMenuItem) {
        guard let u = sender.representedObject as? URL else { return }
        if pinned.contains(u.path) { pinned.removeAll { $0 == u.path } } else { pinned.append(u.path) }
        prefs.set(pinned, forKey: "favorites")
        updateSidebar()
        updateUI()
    }
    @objc func visit(_ sender: NSMenuItem) { if let u = sender.representedObject as? URL { pane.load(u) } }
    func contextMenu() -> NSMenu {
        let m = NSMenu()
        let count = pane.list.numberOfSelectedRows
        let idle = canWrite
        if !lastFailures.isEmpty {
            item(m, tr("Last errors"), #selector(failureReport), icon: "exclamationmark.triangle")
        }
        let canPaste = idle && clipboard.availableType(from: [.fileURL]) != nil
        if let url = selected {
            if count == 1 {
                item(m, tr("Open"), #selector(openSelection), "o", icon: "arrow.up.forward.square")
                if Entry.isFolder(url) {
                    folderItems(m, url)
                    if canPaste {
                        item(m, tr("Paste into This Folder"), #selector(pasteInside), icon: "doc.on.clipboard")
                    }
                } else {
                    let apps = NSWorkspace.shared.urlsForApplications(toOpen: url)
                    if !apps.isEmpty {
                        let sub = NSMenu()
                        for app in apps {
                            let a = item(
                                sub, app.deletingPathExtension().lastPathComponent, #selector(openWith(_:)))
                            a.representedObject = app
                            let image = NSWorkspace.shared.icon(forFile: app.path)
                            image.size = NSSize(width: 16, height: 16)
                            a.image = image
                        }
                        m.addItem(withTitle: tr("Open With"), action: nil, keyEquivalent: "").submenu = sub
                    }
                }
                if !pane.query.isEmpty {
                    item(m, tr("Open Parent Folder"), #selector(showParent), icon: "folder")
                }
                item(m, tr("Get Info"), #selector(info), "i", icon: "info.circle")
            }
            item(m, tr("Quick Look"), #selector(quickLook), "y", icon: "eye")
            item(m, tr("Share…"), #selector(shareSelection), icon: "square.and.arrow.up")
            m.addItem(.separator())
            if idle { item(m, tr("Cut"), #selector(cutFiles), "x", icon: "scissors") }
            item(m, tr("Copy"), #selector(copyFiles), "c", icon: "doc.on.doc")
            if idle {
                item(
                    m, tr("Duplicate"), #selector(duplicate), "d", [.command, .shift],
                    icon: "plus.square.on.square")
                if count == 1 { item(m, tr("Rename") + "…", #selector(rename), icon: "pencil") }
                if tab.other?.ready == true {
                    item(m, tr("Copy to Other Pane"), #selector(copyAcross), icon: "rectangle.split.2x1")
                    item(m, tr("Move to Other Pane"), #selector(moveAcross), icon: "arrow.left.arrow.right")
                }
                item(m, tr("Move to Trash") + "…", #selector(trash), icon: "trash")
            }
            m.addItem(.separator())
        }
        if idle {
            if canPaste { item(m, tr("Paste Here"), #selector(pasteFiles), "v", icon: "doc.on.clipboard") }
            item(
                m, tr("New Folder") + "…", #selector(newFolder), "n", [.command, .shift], icon: "folder.badge.plus"
            )
            item(m, tr("New File") + "…", #selector(newFile), "n", icon: "doc.badge.plus")
            if !changes.isEmpty {
                item(m, tr("Undo Last Operation"), #selector(undoFiles), "z", icon: "arrow.uturn.backward")
            }
        }
        item(
            m, count > 1 ? tr("Copy Paths") : tr("Copy Path"), #selector(copyPath), "c",
            [.command, .option], icon: "link")
        item(m, tr("Show in Finder"), #selector(reveal), icon: "folder")
        if count == 0 {
            m.addItem(.separator())
            item(m, tr("Refresh"), #selector(refresh), "r", icon: "arrow.clockwise")
            item(
                m, pane.invisible ? tr("Hide Hidden Files") : tr("Show Hidden Files"),
                #selector(toggleHidden), icon: "eye")
            if !recent.isEmpty {
                let sub = NSMenu()
                for u in recent { item(sub, u.path, #selector(visit(_:))).representedObject = u }
                m.addItem(withTitle: tr("Recent Folders"), action: nil, keyEquivalent: "").submenu = sub
            }
        }
        return m
    }
}
