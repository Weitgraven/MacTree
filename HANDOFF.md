# MacTree handoff (Windows -> Mac)

## What this is
A WizTree-style disk usage viewer for macOS. SwiftUI, Swift Package, no dependencies. Every file is a rectangle sized by disk usage (squarified treemap), colored by file type, folders nested.

## Status
- All source written on Windows. **Never compiled or run.** Expect possible small compile errors on first build.
- Needs: macOS 13+, Xcode or Command Line Tools (`xcode-select --install`).

## Steps on the Mac
1. Unzip `MacTree.zip` somewhere (e.g. ~/Developer/MacTree).
2. In Terminal:
   ```sh
   cd ~/Developer/MacTree
   bash build_app.sh
   open MacTree.app
   ```
   (Or `swift run -c release` for a quick run without the .app bundle.)
3. If macOS blocks it ("unidentified developer"): right-click MacTree.app -> Open.
4. For protected folders: System Settings -> Privacy & Security -> Full Disk Access -> add MacTree.app.

## If the build fails
Open a Claude Code session in the project folder on the Mac and say:
> "This Swift package was written without being compiled. Run `swift build`, fix any errors, then run the app and check the treemap draws and hover/click/double-click work."

## File map
- `Package.swift` - SwiftPM manifest (macOS 13, executable target)
- `Sources/MacTree/Scanner.swift` - `Node` tree + parallel `DiskScanner` (allocated sizes, skips symlinks/volumes)
- `Sources/MacTree/Treemap.swift` - `Treemap.squarify`, nested layout, file-type colors
- `Sources/MacTree/AppModel.swift` - state: scan, zoom, hover/select, reveal in Finder
- `Sources/MacTree/Views.swift` - toolbar, breadcrumb, Canvas treemap, status bar
- `Sources/MacTree/MacTreeApp.swift` - app entry
- `build_app.sh` - builds release binary and wraps it in MacTree.app (ad-hoc signed)

## Ideas not done yet
Move to Trash, search/filter by extension, top-N file list pane, rescan of a subfolder, app icon.
