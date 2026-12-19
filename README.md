<p align="center"><img src="docs/media/icon.png" width="82" height="82" alt=""></p>
<h1 align="center">Pathbar</h1>
<p align="center"><strong>A native dual-pane file manager for macOS</strong><br>
Paste a file path in the address bar, see the file selected and copy it to a second folder.</p>

<p align="center">
  <a href="https://quentin-drack.github.io/Pathbar/"><strong>Website</strong></a> ·
  <a href="https://quentin-drack.github.io/Pathbar/paste-file-path-mac/">10-second demo</a> ·
  <a href="#install-on-macos"><strong>Build the beta</strong></a> ·
  <a href="#screenshots">Screenshots</a> ·
  <a href="#keyboard-shortcuts">Shortcuts</a> ·
  <a href="docs/README.fr.md">Français</a>
</p>

![Paste a file path in Pathbar, reveal Location notes.md in Studio, copy it to Delivery in the second pane and undo the copy.](docs/media/pathbar.gif)

<p align="center">By <strong>Quentin Drack</strong> · Swift and AppKit · macOS 13+ · <a href="LICENSE">MIT license</a></p>

## Open a file path on Mac

Someone sends you a path to a file buried in a project folder. Press <kbd>⌘</kbd> <kbd>L</kbd>, paste the path and press **Return**. Pathbar opens the containing folder with the file selected. You can see what sits next to it before you open it.

- Try `~/Downloads` to jump to a folder. Local `file://` URLs and relative paths work too.
- Press **Tab** to complete a suggestion or **Escape** to restore the current path.
- Click a folder in the breadcrumb trail to go up. Press **⌘⌥C** to copy the selected path.

## Install on macOS

**Pathbar 0.4.2 is a source beta.** It runs alongside Finder on macOS 13 or later. A notarized app download is pending.

1. [Download the 0.4.2 source ZIP](https://github.com/quentin-drack/Pathbar/releases/download/v0.4.2/Pathbar-0.4.2.zip) and extract it. See the [release notes and SHA-256](https://github.com/quentin-drack/Pathbar/releases/tag/v0.4.2).
2. Open Terminal in the extracted folder. If you need the Xcode Command Line Tools, run `xcode-select --install` first.
3. Build the app and reveal it in Finder.

```sh
./build.sh
open -R ../Pathbar.app
```

Drag the selected **Pathbar.app** into Applications and open that copy. Choose **Continue** to keep the usual per-folder prompts. Full Disk Access is optional. [Review folder access](#folder-access) before granting it.

Finder stays your default. There is no account, login item or third-party runtime. To uninstall, quit Pathbar and remove the app.

## Work with two folders side by side

Right-click a folder or a sidebar shortcut and choose **Open Side by Side**. The checkmark and outline identify the active pane. Press **Tab** to switch sides. The copy and move buttons name the destination.

![The active Studio folder on the left and Delivery on the right, with a copy of Location notes.md selected in both panes.](docs/media/split.png)

**Try it safely.** Copy a disposable file to the other pane. With the file list focused, press **⌘Z** and review the paths before confirming. The copy goes to Trash and the original stays in place.

## Search subfolders and return to your results

Press **⌘F** and search by filename. In this example, `Cove` finds four files in four folders. Right-click a result and choose **Open Parent Folder**. Go back with **⌥←** to recover the query and selection. Press **⌘1** to see those same results in a grid.

![A search for Cove, a visit to the Boards folder, then a return to the selected map and a switch to grid view.](docs/media/search.gif)

## Screenshots

Open any still at full size. The demo uses a temporary volume called `Fieldwork` with fictional project files. All frames come from the app’s content view. The captions and highlights are part of the walkthrough.

| Address bar and file selection | Two folders in dark mode |
| --- | --- |
| [![A selected file and its full path](docs/media/path.png)](docs/media/path.png) | [![Copy from Studio to Delivery](docs/media/split.png)](docs/media/split.png) |
| **Search by filename** | **Grid in light mode** |
| [![Four matches with their folder locations](docs/media/search.png)](docs/media/search.png) | [![Folders, documents and an image thumbnail in grid view](docs/media/grid.png)](docs/media/grid.png) |

## Keyboard shortcuts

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

## Finder and Terminal

Once the app is installed, select a folder and look for **Open in Pathbar** under Finder’s Services menu. macOS controls service visibility. You can also drag a folder onto the app or run `open -a Pathbar .`. The app requests an alternate folder handler role.

Run `./bin/pathbar .` from the source directory. For an optional shell command, copy `bin/pathbar` to a directory on your PATH after installing the app. It accepts multiple folder paths. Set `PATHBAR_APP` to choose a specific app bundle.

## Folder access

Each Mac user sees the setup dialog once. The setup button opens Settings and leaves the decision to you. Choose **Continue** to keep per-folder permissions. macOS may ask when you first open a protected location.

To reduce repeated requests, you can optionally grant **Full Disk Access**. This includes sensitive data such as email and messages. Only grant it to a build you trust.

1. Choose **Set Up Full Disk Access…**. Finder selects the running app and Pathbar opens System Settings.
2. Under **Privacy & Security → Full Disk Access**, enable Pathbar. If missing, drag the selected app into the list or use **+**. Confirm in macOS and reopen Pathbar if prompted.
3. Use **Pathbar → Folder Access…** to revisit setup. Revoke access in the same system settings. A rebuilt app may need fresh approval.

Pathbar remembers that it showed the dialog. Only macOS can grant access. [Apple’s guide to disk permissions](https://support.apple.com/en-us/149699)

## File handling and limits

- **Transfers.** Drag within Pathbar to move, or hold Option to copy. Drops from Finder copy. Cut prepares a move inside Pathbar. Escape in the file list cancels the pending cut. Existing names get numbered copies during transfers. A rename to an occupied name fails. If search results include a selected folder and its children, transfers and Trash handle that folder once.
- **Across volumes.** Pathbar stages a copy on the target volume. For moves it compares file bytes and link targets before sending the source to Trash. If the source cannot be trashed, check both locations and the error report. A second copy can remain. Try a small test before using removable drives, network storage or cloud providers.
- **Progress.** The byte counter covers the current copy. Scanning folders and verifying bytes can take more time. Cancel requests a stop during copying or between operations. Completed items remain. Review the last batch of failures under *Go → Last errors*.
- **Undo.** Up to 30 batches are kept in memory. Restoring a trashed item needs the original to remain in Trash and its original path to be free. After creating and renaming a file, use ⌘Z twice to undo both steps. Undoing copies checks metadata throughout the tree. Review contents before confirming. You can skip a blocked undo to reach earlier ones. This drops that undo record, leaving the files where they are.
- **Search.** Filename search runs locally. Recursive search skips package contents and does not descend into symbolic links. A live watcher tracks changes at the open folder level. Refresh to rerun deeper searches. The first page shows up to 500 matches. A further match enables *Show all results*, which uses more time and memory.

## Languages and privacy

English, French, German, Spanish, Italian, Portuguese, Japanese and Simplified Chinese are bundled. The app follows macOS language preferences. English is the fallback. Region settings control dates, times and file sizes. System folder labels can be translated while copied paths stay literal.

No analytics or network client is included. macOS may request access to folders. Opening files, invoking system previews, using Share or browsing cloud locations may involve other apps or system services. Favorites and optional session paths use local preferences. Error details can contain personal paths. Redact them before sharing.

## Contribute

Start with the [build and test guide](CONTRIBUTING.md) or browse the [release notes](CHANGELOG.md). To report a problem, include your macOS version and a small example with disposable files. Remove personal paths, names and screenshots of private folders before sharing.

## License

Copyright © 2026 Quentin Drack. The [MIT license](LICENSE) covers the project code, documentation and original Pathbar artwork. The app icon is drawn by [Scripts/Icon.swift](Scripts/Icon.swift). Screenshots show synthetic folders in the native macOS interface. Apple system artwork and trademarks remain their owners’ property.
