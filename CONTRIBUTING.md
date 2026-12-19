# Contributing to Pathbar

Start with a small, reproducible example using disposable files. Include your macOS version, language and view mode. Remove private names and paths from screenshots.

## Build

Use a Mac with a recent Swift toolchain and the macOS SDK. The project uses Swift 5 language mode and targets macOS 13. No package manager is required. Run commands from the repository root.

```sh
./build.sh
ARCHS="arm64 x86_64" ./build.sh dist/Pathbar.app
```

The first command creates a host build one level above the repository. The second builds a universal app. Both use a fresh staging directory. A successful build replaces an existing Pathbar bundle at the chosen destination.

## Test

| Command | Scope |
| --- | --- |
| `./Scripts/check.sh` | Version consistency, translation coverage, Finder service labels and file operations in temporary directories, without AppKit windows |
| `./test.sh` | AppKit controls, selection, split panes, grid, clipboard, history and file operations |
| `CHECK_LOCALES=1 TEST_LANG=ja SPEED=1 ./test.sh` | Language selection and fallback, Japanese UI, search and sort with 5,000 files |
| `./Scripts/check-volumes.sh` | Mounts a private scratch APFS volume, moves and verifies a test tree, undoes the move and detaches |
| `./Scripts/check-launch.sh` | Checks one-time folder setup, deferred folder opens and manual reopening in a separate bundle, then command-line and Finder service handling |
| `./Scripts/demo.sh` | Records native views to docs/media using a disposable Fieldwork volume and FFmpeg |

The UI tests require a graphical login. They use separate identifiers and preferences, plus a private pasteboard. The smoke and volume tests use Trash for disposable files. The demo writes a copy to the test volume then undoes the copy. A Finder service menu check, VoiceOver session and first launch after downloading should be done separately.

## Refresh the README media

Run `./Scripts/demo.sh` in a graphical Mac session with FFmpeg on the PATH. The script creates a temporary APFS volume called Fieldwork and exits if that mount point already exists. It uses an isolated clipboard, fictional folders and only the app content view. The two GIFs step through actual app states with captions and focus outlines. The script also writes four unannotated screenshots, the app icon and a 1280 × 640 social preview to `docs/media`.

Review every frame before committing. Check that the demonstration stays under `/Volumes/Fieldwork` and that no personal files, favorites, notifications, user names or account details appear. Update both README files if the gestures change.

## Source map

- `main.swift`, `Menus.swift`, `Integration.swift` manage the window, commands, preferences and folder events.
- `Pane.swift`, `Grid.swift`, `Address.swift` manage views, history, completion and input.
- `Files.swift` handles exact paths, listing and search. Keep display names separate from disk paths.
- `Actions.swift`, `Operations.swift`, `Transfer.swift` handle user confirmation, batches, undo, staged copies and moves.
- `Localization.swift` and `Resources` hold localizable text. `Scripts/Icon.swift` draws the original icon using AppKit.

## Add a language

Copy `Resources/en.lproj` to a new language directory such as `Resources/nl.lproj`. Translate the values on the right in both strings files. Keep English keys, keyboard shortcuts and all %@ placeholders. The build script includes every language directory. Run `swift Tests/CheckTranslations.swift`, then `TEST_LANG=nl ./test.sh`. Add the language and its expected column title to the locale matrix in test.sh and Tests/Smoke.swift.

## Review a change

Include a test that would have caught the original issue. For file operations, cover cancellation, collisions, paths with spaces and limits of undo. For UI changes, show both appearances and check keyboard focus, a narrow window and the longest translated label. Keep the patch focused. Contributions use the [project license](LICENSE).

## Website

The English and French [Pathbar site](https://quentin-drack.github.io/Pathbar/) is separate from the Mac app. Building the app requires neither Node nor FFmpeg.

To update the site, run `node site/build.mjs` with FFmpeg on the command line. The script rebuilds `dist/pages/` from the templates and demo media. Serve that folder with a static HTTP server supporting MP4 byte ranges. Check the language switch, keyboard gallery, both videos and the ZIP link. When releasing a new version, update the version in the generator and both README download links after publishing the matching asset.

Only the generated files go at the root of the `gh-pages` branch. Review their diff before pushing. If hosting a fork, replace the canonical origin and repository in the builder and remove the original owner's Google verification tag.
