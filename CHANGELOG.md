# Release notes

## 0.4.2 · Beta

- Transfer a folder and its selected descendants once in a recursive search. The same rule applies to duplicates, cuts and Trash.
- Undo a rename and then the original creation or copy. A modification before or during the rename still blocks destructive undo.
- Show the full-results button only when another match exists beyond the first 500.
- Test the localized Finder service and the first-launch setup in addition to the file browser.

## 0.4.1 · Beta

- Each user gets one optional folder access setup before saved tabs and incoming folders open. Revisit it from the Pathbar menu.
- The setup button reveals the running copy in Finder and opens Full Disk Access in System Settings. Users approve or revoke access in macOS.
- The setup dialog is available in all eight languages. The launch test verifies automatic and manual presentation without granting permissions.

## 0.4.0 · Beta · 2026-12-19

- Pathbar keeps literal folder paths through navigation and restores search scope, selection, sorting and scroll position with Back and Forward.
- Open folders from Finder or the command line, choose grid or list per pane and opt into restoring your tabs.
- The active pane has a checkmark and border. Compact transfer buttons remain available in narrow windows. Show all matches on demand after the first 500.
- Copies stage on the destination volume. Cross-volume moves compare file contents before sending the source to Trash. Cancel transfers and review the most recent errors.
- Undo checks fresh metadata throughout copied trees. A blocked batch can be skipped. The browser tracks folder renames and handles unavailable locations.
- Eight localizations, an isolated UI test profile, disk regression tests, an original icon generator and a reproducible demo are included.

The public Developer ID build is pending. This beta has not been validated on every supported macOS version, external filesystem or cloud provider.

## 0.3.0 · Prototype

Added eight languages and region-aware file sizes and dates to the native two-pane browser.
