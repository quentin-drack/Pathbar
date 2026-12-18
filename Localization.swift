import Foundation

// English keys double as fallback text when a translation is missing.
func tr(_ key: String, _ arguments: String...) -> String {
    let value = Bundle.main.localizedString(forKey: key, value: key, table: nil)
    guard !arguments.isEmpty else { return value }
    return String(format: value, locale: Locale.autoupdatingCurrent, arguments: arguments)
}

func listingSummary(_ listing: Listing, searching: Bool) -> String {
    let count = listing.rows.count
    let amount = count.formatted() + (listing.limited ? "+" : "")
    let singular = count == 1
    var description: String
    if searching {
        description = singular ? tr("%@ result", amount) : tr("%@ results", amount)
    } else {
        description = singular ? tr("%@ item", amount) : tr("%@ items", amount)
    }
    if listing.skipped > 0 {
        description += "   ·   " + tr("Inaccessible folders: %@", listing.skipped.formatted())
    }
    return description
}

func fileSize(_ bytes: Int64) -> String {
    bytes.formatted(.byteCount(style: .file, spellsOutZero: false).locale(.autoupdatingCurrent))
}

// Match only known system paths. Never use a translated label for a disk operation.
private let systemNames: [String: String] = {
    let home = FileManager.default.homeDirectoryForCurrentUser.path
    return [
        home: tr("Home"),
        home + "/Desktop": tr("Desktop"),
        home + "/Documents": tr("Documents"),
        home + "/Downloads": tr("Downloads"),
        home + "/Pictures": tr("Pictures"),
        home + "/Movies": tr("Movies"),
        home + "/Music": tr("Music"),
        "/Applications": tr("Applications"),
        "/Volumes": tr("Drives"),
    ]
}()

func systemFolderName(_ url: URL) -> String? {
    systemNames[url.path]
}

func displayName(_ url: URL) -> String {
    systemFolderName(url) ?? url.lastPathComponent
}
