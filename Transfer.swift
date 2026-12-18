import Darwin
import Foundation

// Stage on the destination volume. Only publish a complete copy via exclusive rename.
final class Transfer {
    let total: Int64
    let progress: (Int64, Int64) -> Void
    let cancelled: () -> Bool
    private var done: Int64 = 0
    private var last: TimeInterval = 0
    init(total: Int64, progress: @escaping (Int64, Int64) -> Void, cancelled: @escaping () -> Bool) {
        self.total = total
        self.progress = progress
        self.cancelled = cancelled
    }
    private func tick(_ bytes: Int64) {
        let now = ProcessInfo.processInfo.systemUptime
        if now - last > 0.075 {
            progress(min(total, done + bytes), total)
            last = now
        }
    }

    private func copyTree(_ source: URL, _ target: URL, directory: Bool) throws {
        guard let state = copyfile_state_alloc() else { throw CocoaError(.fileWriteUnknown) }
        defer { copyfile_state_free(state) }
        let callback: copyfile_callback_t = { what, stage, state, _, _, opaque in
            guard let opaque else { return COPYFILE_QUIT }
            let transfer = Unmanaged<Transfer>.fromOpaque(opaque).takeUnretainedValue()
            if transfer.cancelled() || stage == COPYFILE_ERR || what == COPYFILE_RECURSE_ERROR {
                return COPYFILE_QUIT
            }
            if what == COPYFILE_COPY_DATA {
                var copied: off_t = 0
                if copyfile_state_get(state, UInt32(COPYFILE_STATE_COPIED), &copied) == 0 {
                    if stage == COPYFILE_PROGRESS { transfer.tick(copied) }
                    if stage == COPYFILE_FINISH { transfer.done += copied }
                }
            }
            return COPYFILE_CONTINUE
        }
        let context = Unmanaged.passUnretained(self).toOpaque()
        guard copyfile_state_set(state, UInt32(COPYFILE_STATE_STATUS_CTX), context) == 0,
            copyfile_state_set(
                state, UInt32(COPYFILE_STATE_STATUS_CB), unsafeBitCast(callback, to: UnsafeRawPointer.self)) == 0
        else { throw CocoaError(.fileWriteUnknown) }
        let flags = UInt32(COPYFILE_ALL | COPYFILE_NOFOLLOW | (directory ? COPYFILE_RECURSIVE : 0))
        let result = source.withUnsafeFileSystemRepresentation { src in
            target.withUnsafeFileSystemRepresentation { dst in copyfile(src, dst, state, flags) }
        }
        let code = errno
        if cancelled() { throw CancellationError() }
        guard result == 0 else { throw NSError(domain: NSPOSIXErrorDomain, code: Int(code)) }
        progress(total, total)
    }

    static func copy(
        _ source: URL, to target: URL, moving: Bool, progress: @escaping (Int64, Int64) -> Void,
        cancelled: @escaping () -> Bool
    ) throws -> Change {
        let before = try Stamp.tree(source)
        let total = before.values.reduce(Int64.zero) { $0 + ($1.type == S_IFREG ? $1.size : 0) }
        let transfer = Transfer(total: total, progress: progress, cancelled: cancelled)
        let parent = target.deletingLastPathComponent()
        let stage = parent.appendingPathComponent(".pathbar-" + UUID().uuidString, isDirectory: true)
        try fm.createDirectory(
            at: stage, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        let stageID = FileID(stage)
        defer { if stageID != nil && FileID(stage) == stageID { try? fm.removeItem(at: stage) } }
        let staged = stage.appendingPathComponent(source.lastPathComponent, isDirectory: false)
        progress(0, total)
        if cancelled() { throw CancellationError() }
        try transfer.copyTree(source, staged, directory: before[""]?.type == S_IFDIR)
        let after = try Stamp.tree(staged)
        guard before.keys.count == after.keys.count else { throw CocoaError(.fileWriteUnknown) }
        for (key, stamp) in before {
            if cancelled() { throw CancellationError() }
            guard after[key]?.type == stamp.type else { throw CocoaError(.fileWriteUnknown) }
            let a = key.isEmpty ? source : source.appendingPathComponent(key)
            let b = key.isEmpty ? staged : staged.appendingPathComponent(key)
            if stamp.type == S_IFREG {
                guard after[key]?.size == stamp.size else { throw CocoaError(.fileWriteUnknown) }
                if moving {
                    let left = try FileHandle(forReadingFrom: a)
                    let right = try FileHandle(forReadingFrom: b)
                    defer {
                        try? left.close()
                        try? right.close()
                    }
                    while true {
                        if cancelled() { throw CancellationError() }
                        let bytes = try left.read(upToCount: 1_048_576)
                        guard bytes == (try right.read(upToCount: 1_048_576)) else {
                            throw CocoaError(.fileWriteUnknown)
                        }
                        if bytes?.isEmpty != false { break }
                    }
                }
            } else if stamp.type == S_IFLNK {
                guard
                    try fm.destinationOfSymbolicLink(atPath: a.path)
                        == fm.destinationOfSymbolicLink(atPath: b.path)
                else { throw CocoaError(.fileWriteUnknown) }
            } else if stamp.type != S_IFDIR {
                throw CocoaError(.fileReadUnsupportedScheme)
            }
        }
        guard try Stamp.tree(source) == before else {
            throw Problem(tr("This item was modified and has been kept."))
        }
        if cancelled() { throw CancellationError() }
        _ = try Disk.move(staged, target)
        if !moving { return Change(nil, target) }
        do {
            guard try Stamp.tree(source) == before else {
                throw Problem(tr("This item was modified and has been kept."))
            }
            let stored = try Disk.trash(source)
            return Change(source, target, originalTrash: stored.to)
        } catch {
            throw Problem(
                tr("Copy kept at %@. Check the original and Trash.", target.path) + " "
                    + error.localizedDescription)
        }
    }
}
