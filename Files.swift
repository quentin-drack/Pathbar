import Foundation

struct Entry {
    let url: URL
    let name: String
    let folder: Bool
    let modified: Date?
    let size: Int64?
    let kind: String
    static let keys: [URLResourceKey] = [
        .isDirectoryKey, .isPackageKey, .contentModificationDateKey, .fileSizeKey, .isSymbolicLinkKey,
    ]
    init(_ url: URL) {
        self.url = url
        self.name = displayName(url)
        let v = try? url.resourceValues(forKeys: Set(Self.keys))
        folder =
            v?.isSymbolicLink == true
            ? Self.isFolder(url.resolvingSymlinksInPath()) : v?.isDirectory == true && v?.isPackage != true
        modified = v?.contentModificationDate
        size = folder ? nil : v?.fileSize.map { Int64($0) }
        let ext = url.pathExtension
        kind =
            folder
            ? tr("Folder")
            : ext.isEmpty ? tr("File") : ext.lowercased() == "app" ? tr("Application") : ext.uppercased()
    }
    static func isFolder(_ url: URL) -> Bool {
        let v = try? url.resolvingSymlinksInPath().resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
        return v?.isDirectory == true && v?.isPackage != true
    }
    static func sorted(_ rows: [Entry], key: String, ascending: Bool) -> [Entry] {
        rows.sorted { a, b in
            if a.folder != b.folder { return a.folder }
            let left = ascending ? a : b
            let right = ascending ? b : a
            switch key {
            case "size" where left.size != right.size: return (left.size ?? -1) < (right.size ?? -1)
            case "date" where left.modified != right.modified:
                return (left.modified ?? .distantPast) < (right.modified ?? .distantPast)
            case "kind" where left.kind != right.kind: return left.kind < right.kind
            case "path"
            where left.url.deletingLastPathComponent().path != right.url.deletingLastPathComponent().path:
                return left.url.deletingLastPathComponent().path.localizedStandardCompare(
                    right.url.deletingLastPathComponent().path) == .orderedAscending
            default: return left.name.localizedStandardCompare(right.name) == .orderedAscending
            }
        }
    }
}

struct Location {
    let directory: URL
    let file: URL?
    init(_ raw: String, relativeTo base: URL) throws {
        // Preserve literal names before applying paste conveniences such as trimming quotes.
        if !raw.isEmpty && !raw.lowercased().hasPrefix("file:") {
            let literal = raw.hasPrefix("~/") || raw == "~" ? (raw as NSString).expandingTildeInPath : raw
            let exact =
                literal.hasPrefix("/") ? URL(fileURLWithPath: literal) : base.appendingPathComponent(literal)
            if FileManager.default.fileExists(atPath: exact.path) {
                try self.init(url: exact)
                return
            }
        }
        var path = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if path.count > 1, let f = path.first, f == "\"" || f == "'", path.last == f {
            path = String(path.dropFirst().dropLast())
        }
        let url: URL
        if path.lowercased().hasPrefix("file:") {
            guard let u = URL(string: path), u.isFileURL, ["", "localhost"].contains(u.host ?? "") else {
                throw Issue.invalid
            }
            url = u
        } else {
            guard !path.isEmpty, !path.contains("://") else { throw Issue.invalid }
            if path == "~" || path.hasPrefix("~/") { path = (path as NSString).expandingTildeInPath }
            func make(_ s: String) -> URL {
                s.hasPrefix("/") ? URL(fileURLWithPath: s) : base.appendingPathComponent(s)
            }
            url =
                FileManager.default.fileExists(atPath: make(path).path)
                ? make(path) : make(path.replacingOccurrences(of: "\\ ", with: " "))
        }
        try self.init(url: url)
    }
    init(url: URL) throws {
        guard url.isFileURL, ["", "localhost"].contains(url.host ?? "") else { throw Issue.invalid }
        let target = url.standardizedFileURL
        guard FileManager.default.fileExists(atPath: target.path) else { throw Issue.missing }
        if Entry.isFolder(target.resolvingSymlinksInPath()) {
            directory = target
            file = nil
        } else {
            directory = target.deletingLastPathComponent()
            file = target
        }
    }
    enum Issue: LocalizedError {
        case missing, invalid
        var errorDescription: String? {
            self == .missing
                ? tr("Path not found or access denied.") : tr("Enter a local path or a file:// URL.")
        }
    }
}

struct Listing {
    var rows = [Entry]()
    var skipped = 0
    var limited = false

    static func read(
        _ dir: URL, query: String, deep: Bool, hidden: Bool, focused: URL?, limit: Int? = 500,
        cancelled: () -> Bool
    )
        throws -> Listing
    {
        let fm = FileManager.default
        var options: FileManager.DirectoryEnumerationOptions = [
            .skipsPackageDescendants, .skipsSubdirectoryDescendants,
        ]
        if !hidden { options.insert(.skipsHiddenFiles) }
        var result = Listing()
        // Breadth-first traversal keeps nearby matches first and never follows symlinks.
        var queue = [dir]
        var index = 0
        while index < queue.count && !cancelled() {
            let at = queue[index]
            index += 1
            let files: [URL]
            do {
                files = try fm.contentsOfDirectory(
                    at: at, includingPropertiesForKeys: Entry.keys, options: options)
            } catch {
                if index == 1 { throw error }
                result.skipped += 1
                continue
            }
            for url in files {
                if cancelled() { return result }
                if query.isEmpty || url.lastPathComponent.localizedStandardContains(query)
                    || systemFolderName(url)?.localizedStandardContains(query) == true
                {
                    // Only an additional match proves the current page is incomplete.
                    if !query.isEmpty && result.rows.count == limit {
                        result.limited = true
                        return result
                    }
                    result.rows.append(Entry(url))
                }
                if !query.isEmpty && deep {
                    let info = try? url.resourceValues(forKeys: [
                        .isSymbolicLinkKey, .isDirectoryKey, .isPackageKey,
                    ])
                    if info?.isDirectory == true && info?.isSymbolicLink != true && info?.isPackage != true {
                        queue.append(url)
                    }
                }
            }
        }
        if let file = focused, query.isEmpty, !hidden,
            !result.rows.contains(where: { $0.url.lastPathComponent == file.lastPathComponent })
        {
            result.rows.append(Entry(file))
        }
        return result
    }
}
