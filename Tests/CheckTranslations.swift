import Foundation

// Run from the source directory with "swift Tests/CheckTranslations.swift".
let fm = FileManager.default
let source = URL(fileURLWithPath: fm.currentDirectoryPath)
let resources = source.appendingPathComponent("Resources")
let tables = try fm.contentsOfDirectory(at: resources, includingPropertiesForKeys: nil)
    .filter { $0.pathExtension == "lproj" }
let calls = try NSRegularExpression(pattern: #"\btr\(\s*"([^"]+)""#)
var keys = Set<String>()
for url in try fm.contentsOfDirectory(at: source, includingPropertiesForKeys: nil)
where url.pathExtension == "swift" {
    let code = try String(contentsOf: url, encoding: .utf8) as NSString
    for hit in calls.matches(in: code as String, range: NSRange(location: 0, length: code.length)) {
        keys.insert(code.substring(with: hit.range(at: 1)))
    }
}
precondition(!keys.isEmpty && tables.contains { $0.lastPathComponent == "en.lproj" })
for table in tables {
    let data = try Data(contentsOf: table.appendingPathComponent("Localizable.strings"))
    let translations = try PropertyListDecoder().decode([String: String].self, from: data)
    let diff = keys.symmetricDifference(translations.keys)
    precondition(diff.isEmpty, "\(table.lastPathComponent) unmatched keys: \(diff.sorted())")
    for (key, value) in translations {
        let expected = key.components(separatedBy: "%@").count
        let actual = value.components(separatedBy: "%@").count
        precondition(
            !value.isEmpty && expected == actual && !value.replacingOccurrences(of: "%@", with: "").contains("%"),
            "\(table.lastPathComponent) invalid format: \(key)")
    }
}
print("PASS \(keys.count) messages in \(tables.count) languages")
