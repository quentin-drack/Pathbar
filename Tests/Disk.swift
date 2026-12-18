import Foundation

let fm = FileManager.default
@main struct DiskTests {
    static func main() throws {
        let root = fm.temporaryDirectory.appendingPathComponent(
            "PathbarTest-" + UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: root) }
        func check(_ condition: Bool, _ message: String) {
            guard condition else { fatalError(message) }
            print("PASS", message)
            fflush(stdout)
        }
        let plain = root.appendingPathComponent("Project")
        let spaced = root.appendingPathComponent("Project ")
        for url in [plain, spaced] { _ = try Disk.create(url, folder: true) }
        let file = spaced.appendingPathComponent("notes.txt")
        try Data("Hello".utf8).write(to: file)
        check(try FileID(Location(spaced.path, relativeTo: root).directory) == FileID(spaced), "literal path")
        let folderLink = root.appendingPathComponent("Alias")
        try fm.createSymbolicLink(at: folderLink, withDestinationURL: spaced)
        check(Entry.isFolder(folderLink) && Entry(folderLink).folder, "folder symlink")
        let linkCopy = try Disk.transfer(folderLink, into: plain, move: false)
        check(try Stamp(linkCopy.to).type == S_IFLNK, "copy link as link")
        let app = root.appendingPathComponent("Widget.app", isDirectory: true)
        try fm.createDirectory(at: app, withIntermediateDirectories: false)
        let dup = try Disk.transfer(app, into: root, move: false)
        check(dup.to.lastPathComponent == "Widget 2.app", "retain package extension")
        let changed = try Disk.transfer(file, into: root, move: false)
        let handle = try FileHandle(forWritingTo: changed.to)
        try handle.write(contentsOf: Data("Other".utf8))
        try handle.close()
        check((try? changed.checkUnmodified()) == nil, "undo refuses in-place change")
        let nested = try Disk.transfer(spaced, into: plain, move: false)
        try nested.checkUnmodified()
        let child = nested.to.appendingPathComponent("notes.txt")
        try Data("Edited".utf8).write(to: child)
        check((try? nested.checkUnmodified()) == nil, "undo refuses changed descendant")
        let large = root.appendingPathComponent("bytes.bin")
        try Data(repeating: 42, count: 4 * 1024 * 1024).write(to: large)
        var samples = [Int64]()
        let copied = try Disk.transfer(large, into: plain, move: false, progress: { n, _ in samples.append(n) })
        check(
            try Data(contentsOf: large) == Data(contentsOf: copied.to) && samples.first == 0
                && samples.last == 4_194_304, "byte progress and contents")
        check(samples.contains(where: { $0 > 0 && $0 < 4_194_304 }), "progress before completion")
        var stop = false
        do {
            _ = try Disk.transfer(
                large, into: spaced, move: false, progress: { n, _ in if n > 0 { stop = true } },
                cancelled: { stop })
            fatalError("cancel ignored")
        } catch is CancellationError {}
        check(try fm.contentsOfDirectory(atPath: spaced.path) == ["notes.txt"], "cancel cleans staging")
        let empty = root.appendingPathComponent("empty")
        try Data().write(to: empty)
        let emptyChange = try Disk.transfer(empty, into: plain, move: false)
        check(FileID(emptyChange.to) != nil, "empty file")
        let nestedLink = spaced.appendingPathComponent("relative")
        try fm.createSymbolicLink(atPath: nestedLink.path, withDestinationPath: "notes.txt")
        let treeCopy = try Disk.transfer(spaced, into: root, move: false)
        check(
            try fm.destinationOfSymbolicLink(atPath: treeCopy.to.appendingPathComponent("relative").path)
                == "notes.txt", "relative symlink in folder")
        if let arg = ProcessInfo.processInfo.environment["PATHBAR_TEST_VOLUME"] {
            let mount = URL(fileURLWithPath: arg, isDirectory: true)
            guard try Stamp(mount).identity.device != Stamp(root).identity.device,
                mount.lastPathComponent.hasPrefix("PathbarScratch-")
            else { fatalError("Requires a temporary volume") }
            let cross = try Disk.transfer(spaced, into: mount, move: true)
            check(
                try FileID(spaced) == nil
                    && Data(contentsOf: cross.to.appendingPathComponent("notes.txt")) == Data("Hello".utf8),
                "cross-volume verified move")
            _ = try cross.reverse()
            check(FileID(file) != nil && FileID(cross.to) == nil, "cross-volume undo")
        }
    }
}
