import AppKit

func smoke(_ b: Browser) {
    let dir = Bundle.main.bundleURL.deletingLastPathComponent()
    let expected = dir.appendingPathComponent("Folder With Spaces")
    let report = dir.appendingPathComponent("result")
    var count = 0
    let matches = { b.pane.ready && FileID(b.current) == FileID(expected) }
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
            try! "PASS command line, Launch Services folder event and Finder service handler\n".write(
                to: report, atomically: true, encoding: .utf8)
            exit(0)
        }
        if count > 110 {
            try! "FAIL folder event\n".write(to: report, atomically: true, encoding: .utf8)
            exit(1)
        }
    }
}
