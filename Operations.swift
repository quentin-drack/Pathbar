import Darwin
import Foundation

struct Problem: LocalizedError {
    let description: String
    init(_ message: String) { description = message }
    var errorDescription: String? { description }
}

// Keep the identity of the item, including symlinks, across clipboard and undo actions.
struct FileID: Hashable {
    let device: dev_t
    let inode: ino_t
    let created: Int
    let birth: Int
    init?(_ u: URL) {
        var st = stat()
        guard u.withUnsafeFileSystemRepresentation({ lstat($0, &st) }) == 0 else { return nil }
        device = st.st_dev
        inode = st.st_ino
        created = st.st_birthtimespec.tv_nsec
        birth = st.st_birthtimespec.tv_sec
    }
}

// Do not use cached URLResourceValues for a destructive decision. A directory's
// modification time alone also misses edits to the contents of existing children.
struct Stamp: Equatable {
    let identity: FileID
    let size: Int64
    let seconds, nanos, changeSeconds, changeNanos: Int
    let type: mode_t
    init(_ url: URL) throws {
        var st = stat()
        guard let id = FileID(url), url.withUnsafeFileSystemRepresentation({ lstat($0, &st) }) == 0,
            st.st_ino == id.inode, st.st_dev == id.device
        else { throw CocoaError(.fileReadUnknown) }
        identity = id
        type = st.st_mode & S_IFMT
        size = st.st_size
        seconds = st.st_mtimespec.tv_sec
        nanos = st.st_mtimespec.tv_nsec
        changeSeconds = st.st_ctimespec.tv_sec
        changeNanos = st.st_ctimespec.tv_nsec
    }

    // A rename updates ctime. All other tracked fields must remain unchanged.
    func sameItemAfterRename(as old: Stamp) -> Bool {
        identity == old.identity && type == old.type && size == old.size
            && seconds == old.seconds && nanos == old.nanos
    }

    static func tree(_ root: URL) throws -> [String: Stamp] {
        let first = try Stamp(root)
        var manifest = ["": first]
        var pending = [(root, "")]
        while let (folder, key) = pending.popLast() {
            if manifest[key]?.type != S_IFDIR { continue }
            for child in try fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) {
                let info = try Stamp(child)
                guard info.identity.device == first.identity.device else { throw CocoaError(.fileReadUnknown) }
                let name = key.isEmpty ? child.lastPathComponent : key + "/" + child.lastPathComponent
                manifest[name] = info
                if info.type == S_IFDIR { pending.append((child, name)) }
            }
        }
        return manifest
    }
}

struct Change {
    let from: URL?
    let to: URL
    let id: FileID?
    private(set) var snapshot: [String: Stamp]?
    private let beforeMove: Stamp?
    private var afterMove: Stamp?
    let originalTrash: URL?
    let originalID: FileID?
    init(_ from: URL?, _ to: URL, originalTrash: URL? = nil, beforeMove: Stamp? = nil) {
        self.beforeMove = beforeMove
        self.afterMove = beforeMove == nil ? nil : try? Stamp(to)
        self.from = from
        self.to = to
        self.id = FileID(to)
        self.originalTrash = originalTrash
        self.originalID = originalTrash.flatMap(FileID.init)
        snapshot = from == nil || originalTrash != nil ? try? Stamp.tree(to) : nil
    }
    // Advance only a fully verified A → B → A transition. Never refresh a whole tree:
    // modified descendants and edits between either move still block destructive undo.
    mutating func recordRestoredMove(_ forward: Change, _ back: Change) {
        // The list and the address field may spell the same parent differently
        // (e.g. /private/tmp and /tmp). Match the file identity and leaf instead.
        guard let id, back.id == id, to.lastPathComponent == back.to.lastPathComponent,
            forward.from?.path == back.to.path, back.from?.path == forward.to.path,
            let original = forward.beforeMove, let moved = forward.afterMove,
            let restored = back.afterMove, back.beforeMove == moved,
            moved.sameItemAfterRename(as: original), restored.sameItemAfterRename(as: moved)
        else { return }
        if snapshot?[""] == original { snapshot?[""] = restored }
        if afterMove == original { afterMove = restored }
    }
    func checkUnmodified() throws {
        guard let saved = snapshot, let now = try? Stamp.tree(to), saved == now else {
            throw Problem(tr("This item was modified and has been kept."))
        }
    }
    func reverse() throws -> Change {
        guard id != nil, id == FileID(to) else {
            throw Problem(tr("This item was replaced or moved."))
        }
        if let original = from {
            if let stored = originalTrash {
                try checkUnmodified()
                guard originalID != nil, FileID(stored) == originalID else {
                    throw Problem(tr("This item was replaced or moved."))
                }
                let restored = try Disk.move(stored, original)
                try checkUnmodified()
                _ = try Disk.trash(to)
                return restored
            }
            return try Disk.move(to, original)
        }
        try checkUnmodified()
        return try Disk.trash(to)
    }
}

enum Disk {
    // Recursive search can select a folder and its children in either order.
    // Preserve the original order of roots and compare whole path components.
    static func selectionRoots(_ urls: [URL]) -> [URL] {
        guard urls.count > 1 else { return urls }
        let paths = Set(urls.map(\.path))
        var seen = Set<String>()
        var folders = [String: Bool]()
        return urls.filter { url in
            guard seen.insert(url.path).inserted else { return false }
            var parent = (url.path as NSString).deletingLastPathComponent
            while !parent.isEmpty {
                if paths.contains(parent) {
                    if folders[parent] == nil {
                        let candidate = URL(fileURLWithPath: parent, isDirectory: false)
                        folders[parent] = (try? Stamp(candidate).type) == S_IFDIR
                    }
                    if folders[parent] == true { return false }
                }
                if parent == "/" { break }
                parent = (parent as NSString).deletingLastPathComponent
            }
            return true
        }
    }

    static func child(_ name: String, of parent: URL) throws -> URL {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            ![".", ".."].contains(name), !name.contains("/"), !name.contains("\0")
        else {
            throw Problem(tr("Choose a valid name without a slash."))
        }
        return parent.appendingPathComponent(name, isDirectory: false)
    }

    static func unique(_ target: URL, folder: Bool) -> URL {
        var trial = target
        var n = 2
        let ext = folder ? "" : target.pathExtension
        let stem = ext.isEmpty ? target.lastPathComponent : target.deletingPathExtension().lastPathComponent
        while FileID(trial) != nil {
            trial = target.deletingLastPathComponent().appendingPathComponent(
                stem + " \(n)" + (ext.isEmpty ? "" : "." + ext), isDirectory: folder)
            n += 1
        }
        return trial
    }

    static func create(_ target: URL, folder: Bool) throws -> Change {
        if folder {
            try fm.createDirectory(at: target, withIntermediateDirectories: false)
        } else {
            try Data().write(to: target, options: .withoutOverwriting)
        }
        return Change(nil, target)
    }

    // Exclusive rename prevents accidental replacement, even when another process writes concurrently.
    static func move(_ source: URL, _ target: URL) throws -> Change {
        let before = try? Stamp(source)
        let result = source.withUnsafeFileSystemRepresentation { src in
            target.withUnsafeFileSystemRepresentation { dest in
                renamex_np(src, dest, UInt32(RENAME_EXCL))
            }
        }
        if result != 0 {
            let code = errno
            if code == EXDEV { throw Problem(tr("To transfer between drives, use Copy and Paste.")) }
            if code == EEXIST { throw Problem(tr("This name is taken. Both items were kept.")) }
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(code))
        }
        return Change(source, target, beforeMove: before)
    }

    static func transfer(
        _ source: URL, into parent: URL, move: Bool,
        progress: @escaping (Int64, Int64) -> Void = { _, _ in }, cancelled: @escaping () -> Bool = { false }
    ) throws -> Change {
        let info = try Stamp(source)
        let dest = parent.resolvingSymlinksInPath().standardizedFileURL
        let destinationID = try Stamp(dest)
        guard destinationID.type == S_IFDIR else { throw CocoaError(.fileNoSuchFile) }
        let directory = info.type == S_IFDIR
        if directory {
            var relation = FileManager.URLRelationship.other
            try fm.getRelationship(&relation, ofDirectoryAt: source.resolvingSymlinksInPath(), toItemAt: dest)
            guard relation == .other else { throw Problem(tr("A folder cannot contain itself.")) }
        }
        let target = try child(source.lastPathComponent, of: parent)
        if move && info.identity == FileID(target) { throw Problem(tr("This item is already in this folder.")) }
        let free = unique(target, folder: directory && Entry.isFolder(source))
        if move && info.identity.device == destinationID.identity.device {
            return try self.move(source, free)
        }
        return try Transfer.copy(source, to: free, moving: move, progress: progress, cancelled: cancelled)
    }

    static func trash(_ source: URL) throws -> Change {
        var url: NSURL?
        try fm.trashItem(at: source, resultingItemURL: &url)
        guard let destination = url as URL? else {
            throw Problem(tr("Item moved to Trash. Restore it in Finder."))
        }
        return Change(source, destination)
    }
}

enum Completion {
    static func paths(_ input: String, base: URL, hidden: Bool) -> [URL] {
        guard !input.isEmpty, !input.contains("://") else { return [] }
        let cut = input.lastIndex(of: "/").map { input.index(after: $0) } ?? input.startIndex
        let prefix = String(input[cut...])
        var parent = String(input[..<cut])
        if parent.hasPrefix("~/") { parent = (parent as NSString).expandingTildeInPath }
        let root =
            parent.hasPrefix("/")
            ? URL(fileURLWithPath: parent, isDirectory: true)
            : (parent.isEmpty ? base : base.appendingPathComponent(parent, isDirectory: true))
        let items =
            (try? fm.contentsOfDirectory(
                at: root, includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey],
                options: hidden || prefix.hasPrefix(".") ? [] : .skipsHiddenFiles)) ?? []
        let matches = items.filter {
            prefix.isEmpty
                || systemFolderName($0)?.range(
                    of: prefix, options: [.anchored, .caseInsensitive, .diacriticInsensitive]) != nil
                || $0.lastPathComponent.range(
                    of: prefix, options: [.anchored, .caseInsensitive, .diacriticInsensitive]) != nil
        }
        return Array(
            matches.sorted {
                let a = $0.hasDirectoryPath
                let b = $1.hasDirectoryPath
                if a != b { return a }
                return $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending
            }.prefix(7))
    }
}
