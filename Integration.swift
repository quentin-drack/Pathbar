import AppKit

struct SavedTab: Codable {
    let paths: [String]
    let grids: [Bool]
    let active: Int
}
extension Browser {
    var restoreEnabled: Bool { prefs.bool(forKey: "restoreTabs") }
    @objc func toggleRestore(_ item: NSMenuItem) {
        prefs.set(!restoreEnabled, forKey: "restoreTabs")
        item.state = restoreEnabled ? .on : .off
        saveSession()
    }
    func saveSession() {
        guard restoreEnabled else {
            prefs.removeObject(forKey: "workspace")
            prefs.removeObject(forKey: "activeTab")
            return
        }
        let windows = tabs.map { t in
            SavedTab(
                paths: t.panes.map { $0.current.path }, grids: t.panes.map(\.isGrid),
                active: t.active === t.panes.first ? 0 : 1)
        }
        prefs.set(try? JSONEncoder().encode(windows), forKey: "workspace")
        prefs.set(index, forKey: "activeTab")
    }
    func restoreSession() -> Bool {
        guard restoreEnabled, let data = prefs.data(forKey: "workspace"),
            let saved = try? JSONDecoder().decode([SavedTab].self, from: data)
        else { return false }
        let result: [Tab] = saved.compactMap { info in
            let panes = info.paths.prefix(2).enumerated().compactMap { i, path -> Pane? in
                guard path.hasPrefix("/") else { return nil }
                let p = Pane(self, URL(fileURLWithPath: path, isDirectory: true))
                if info.grids.indices.contains(i), info.grids[i] { p.setGrid(true) }
                p.dirty = true
                return p
            }
            guard let first = panes.first else { return nil }
            let t = Tab(first)
            t.panes = panes
            if panes.indices.contains(info.active) { t.active = panes[info.active] }
            return t
        }
        guard !result.isEmpty else { return false }
        tabs = result
        index = max(0, min(result.count - 1, prefs.integer(forKey: "activeTab")))
        present()
        return true
    }
    func applicationWillTerminate(_ note: Notification) { saveSession() }
    func application(_ application: NSApplication, open urls: [URL]) {
        receive(urls)
    }
    func receive(_ urls: [URL]) {
        let local = urls.filter { $0.isFileURL && ["", "localhost"].contains($0.host ?? "") }
        guard !local.isEmpty else { return }
        guard !tabs.isEmpty else {
            queuedURLs += local
            return
        }
        for u in local {
            let folder = Entry.isFolder(u) ? u : u.deletingLastPathComponent()
            if let i = tabs.firstIndex(where: { $0.panes.contains(where: { $0.current.path == folder.path }) }),
                let found = tabs[i].panes.first(where: { $0.current.path == folder.path })
            {
                index = i
                tabs[i].active = found
                present()
                found.load(u)
            } else {
                openTab(folder)
                if folder != u { pane.load(u) }
            }
        }
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    @objc func openInPathbar(
        _ board: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) {
        let urls = files(board)
        guard !urls.isEmpty else {
            error.pointee = tr("The clipboard contains no files.") as NSString
            return
        }
        receive(urls)
    }
}
