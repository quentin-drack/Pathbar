import Foundation

@main struct Speed {
    static func main() throws {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("Pathbar-" + UUID().uuidString)
        try fm.createDirectory(at: dir, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: dir) }
        for i in 1...5000 {
            try Data().write(to: dir.appendingPathComponent("Document-\(i).txt"))
            if (499...501).contains(i) {
                let page = try Listing.read(dir, query: "doc", deep: true, hidden: false, focused: nil, cancelled: { false })
                precondition(page.rows.count == min(i, 500) && page.limited == (i > 500))
                print("PASS search boundary with \(i) matches")
            }
        }
        let start = DispatchTime.now().uptimeNanoseconds
        let rows = try Listing.read(dir, query: "", deep: false, hidden: false, focused: nil, cancelled: { false })
            .rows
        let sorted = Entry.sorted(rows, key: "name", ascending: true)
        let end = DispatchTime.now().uptimeNanoseconds
        let single = try Listing.read(
            dir, query: "document-4099", deep: true, hidden: false, focused: nil, cancelled: { false })
        let finish = DispatchTime.now().uptimeNanoseconds
        let many = try Listing.read(
            dir, query: "doc", deep: true, hidden: false, focused: nil, cancelled: { false })
        let all = try Listing.read(
            dir, query: "doc", deep: true, hidden: false, focused: nil, limit: nil, cancelled: { false })
        precondition(all.rows.count == 5000 && !all.limited)
        print("PASS all 5000 matches on demand")
        precondition(
            sorted.count == 5000 && sorted[1].name == "Document-2.txt" && single.rows.count == 1 && many.limited
                && many.rows.count == 500)
        print(
            "PASS 5000 files, list + sort \((end-start)/1_000_000) ms, search \((finish-end)/1_000_000) ms, limit 500"
        )
    }
}
