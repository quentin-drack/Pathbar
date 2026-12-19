# Pathbar

**Paste a file path with ⌘L, see the file in its folder and move it to a second pane.**

A native dual-pane file manager for macOS by [Quentin Drack](#license). Built with Swift and AppKit. Works alongside Finder, with no account, background service or third-party runtime.

[Try the beta](#try-the-beta) · [Français](docs/README.fr.md) · [Build and test](CONTRIBUTING.md) · [Release notes](CHANGELOG.md) · [MIT](LICENSE)

![Pathbar opens a file path, selects Location notes.md, copies it to Delivery in the second pane and undoes the copy.](docs/media/pathbar.gif)

## Try the beta

Pathbar 0.4.2 targets macOS 13 or later. The local beta is ad hoc signed. A signed and notarized public download is pending. To try the app now, download the source archive, extract it, and open Terminal in the source folder. Install the Xcode Command Line Tools with `xcode-select --install` if needed.

```sh
./build.sh
open -R ../Pathbar.app
```

Finder selects the new build. Drag Pathbar.app into Applications before opening it so you authorize the copy you intend to use. Finder remains your default. To uninstall, quit and remove the app. No login item is installed.

### First launch and folder access

Each Mac user sees the setup dialog once. The setup button opens Settings and leaves the decision to you. Choose **Continue** to keep per-folder permissions. macOS may ask when you first open a protected location.

To reduce repeated requests, you can optionally grant **Full Disk Access**. This includes sensitive data such as email and messages. Only grant it to a build you trust.

1. Choose **Set Up Full Disk Access…**. Finder selects the running app and Pathbar opens System Settings.
2. Under **Privacy & Security → Full Disk Access**, enable Pathbar. If missing, drag the selected app into the list or use **+**. Confirm in macOS and reopen Pathbar if prompted.
3. Use **Pathbar → Folder Access…** to revisit setup. Revoke access in the same system settings. A rebuilt app may need fresh approval.

Pathbar remembers that it showed the dialog. Only macOS can grant access. [Apple’s guide to disk permissions](https://support.apple.com/en-us/149699)

## A one-minute tour

1. **Paste a path** with ⌘L. Try `~/Downloads`, a local `file://` URL or the path to a file. Return selects the file in its folder. Tab completes a suggestion. Escape restores the current location.
2. **Look around.** Click a breadcrumb to move up. Use ⌘F to search names. Toggle subfolders to change scope. Choose *Show all results* to go beyond the first 500 matches.
3. **Open a second folder.** Right-click a folder or sidebar shortcut and choose *Open Side by Side*. The outlined pane with a checkmark is the source. Transfer buttons point toward the destination. Tab switches panes.
4. **Try a copy** with a disposable file. ⌘Z in the file list offers to undo it. Review the paths in the confirmation before proceeding.

![Two folders with the source outlined and the destination in the transfer buttons](docs/media/split.png)

## Everyday controls

| Gesture | Action |
| --- | --- |
| ⌘L · ⌘F | Edit the path · Find by name |
| ⌘↑ · ⌥← · ⌥→ | Parent · Back · Forward |
| ⌘T · ⌘W · ⌘⇧T | New tab · Close · Reopen |
| ⌘⇧S · ⌘1 | Toggle split view · Toggle grid and list |
| Space · Return · F2 | Quick Look · Open · Rename |
| ⌘C · ⌘X · ⌘V | Copy · Cut · Paste |
| ⌘⌥C · ⌘D · ⌘⇧D | Copy paths · Toggle favorite · Duplicate |
| ⌘N · ⌘⇧N · ⌘⌫ | New file · New folder · Move to Trash |
| ⌘R · ⌘⇧. | Refresh · Toggle hidden files |

Use the context menu on an item, a selection, an empty area, a shortcut or a tab. Use **Pathbar → Restore tabs on launch** to remember folders, split panes and view modes. It starts off. Turning it off clears the saved workspace.

![Grid view in light appearance](docs/media/grid.png)

## Finder and Terminal

Once the app is installed, select a folder and look for **Open in Pathbar** under Finder’s Services menu. macOS controls service visibility. You can also drag a folder onto the app or run `open -a Pathbar .`. The app requests an alternate folder handler role.

Run `./bin/pathbar .` from the source directory. For an optional shell command, copy `bin/pathbar` to a directory on your PATH after installing the app. It accepts multiple folder paths. Set `PATHBAR_APP` to choose a specific app bundle.

## File handling and limits

- **Transfers.** Drag within Pathbar to move, or hold Option to copy. Drops from Finder copy. Cut prepares a move inside Pathbar. Escape in the file list cancels the pending cut. Existing names get numbered copies during transfers. A rename to an occupied name fails. If search results include a selected folder and its children, transfers and Trash handle that folder once.
- **Across volumes.** Pathbar stages a copy on the target volume. For moves it compares file bytes and link targets before sending the source to Trash. If the source cannot be trashed, check both locations and the error report. A second copy can remain. Try a small test before using removable drives, network storage or cloud providers.
- **Progress.** The byte counter covers the current copy. Scanning folders and verifying bytes can take more time. Cancel requests a stop during copying or between operations. Completed items remain. Review the last batch of failures under *Go → Last errors*.
- **Undo.** Up to 30 batches are kept in memory. Restoring a trashed item needs the original to remain in Trash and its original path to be free. After creating and renaming a file, use ⌘Z twice to undo both steps. Undoing copies checks metadata throughout the tree. Review contents before confirming. You can skip a blocked undo to reach earlier ones. This drops that undo record, leaving the files where they are.
- **Search.** Filename search runs locally. Recursive search skips package contents and does not descend into symbolic links. A live watcher tracks changes at the open folder level. Refresh to rerun deeper searches. The first page shows up to 500 matches. A further match enables *Show all results*, which uses more time and memory.

## Languages and privacy

English, French, German, Spanish, Italian, Portuguese, Japanese and Simplified Chinese are bundled. The app follows macOS language preferences. English is the fallback. Region settings control dates, times and file sizes. System folder labels can be translated while copied paths stay literal.

No analytics or network client is included. macOS may request access to folders. Opening files, invoking system previews, using Share or browsing cloud locations may involve other apps or system services. Favorites and optional session paths use local preferences. Error details can contain personal paths. Redact them before sharing.

## License

Copyright © 2026 Quentin Drack. The [MIT license](LICENSE) covers the project code, documentation and original Pathbar artwork. The app icon is drawn by [Scripts/Icon.swift](Scripts/Icon.swift). Screenshots show synthetic folders in the native macOS interface. Apple system artwork and trademarks remain their owners’ property.
