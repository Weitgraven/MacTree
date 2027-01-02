<!-- Made by tools/make_readme.py. Change the text there, then run it again. -->

<h1 align="center"><img src="docs/readme/hero.svg" width="100%" alt="MacTree: see what fills your disk. One treemap in three themes: Pastel, Nord and Classic."></h1>

<p align="center">
MacTree is a disk usage viewer for macOS, inspired by WizTree.<br>
Every file is a rectangle, and its area is the space it takes up.
</p>

<p align="center">
  <a href="#install"><img src="docs/readme/btn_install.svg" width="32%" alt="Install"></a>
  <a href="#how"><img src="docs/readme/btn_how.svg" width="32%" alt="How it works"></a>
  <a href="#use"><img src="docs/readme/btn_use.svg" width="32%" alt="Using MacTree"></a>
</p>

<p align="center">
  <a href="#styles"><img src="docs/readme/btn_styles.svg" width="32%" alt="Styles"></a>
  <a href="#status"><img src="docs/readme/btn_status.svg" width="32%" alt="What works now"></a>
  <a href="#build"><img src="docs/readme/btn_build.svg" width="32%" alt="Build from source"></a>
</p>

<p align="center"><img src="docs/treemap.png" width="100%" alt="MacTree showing a disk as a treemap. Files are colored by kind and grouped by folder, and a label shows the size of the folder Old under the pointer."></p>

<p align="center"><sub>Captures of MacTree 2.0, scanning a demo disk with made-up files. The banner at the top joins three of them.</sub></p>

<p align="center"><img src="docs/readme/facts.svg" width="100%" alt="Version 2.0: For macOS 13 and up, with Liquid Glass from 26. Space on disk: Counts what files occupy, and hard-linked files once. Read-only: Never changes or deletes your files. No network: Has no network code and no dependencies."></p>

<a id="how"></a>

<p align="center"><img src="docs/readme/head_how.svg" width="100%" alt="How it works"></p>

<p align="center"><img src="docs/readme/steps.svg" width="100%" alt="1. Pick: Click a block on the start screen, or drop a folder on the window. 2. Scan: Folders are read in parallel, with a macOS call that returns many files at once. 3. Look: Each file becomes a tile. The bigger the tile, the more space it takes. 4. Go there: Open the folder in the treemap, or show the file in Finder."></p>

<a id="inside"></a>

<p align="center"><img src="docs/readme/head_inside.svg" width="100%" alt="What you get"></p>

<p align="center">
  <img src="docs/readme/card_nested.svg" width="32%" alt="Folders inside folders. Tiles sit inside the folder they are in, with its name and size on top.">
  <img src="docs/readme/card_open.svg" width="32%" alt="Point and open. Hover for the size and share. Open the folder from the same label.">
  <img src="docs/readme/card_split.svg" width="32%" alt="List beside the map. Pick a folder in the list and the treemap opens it.">
</p>

<p align="center">
  <img src="docs/readme/card_kinds.svg" width="32%" alt="Space per kind. The strip under the map adds up each kind. Click one to highlight it.">
  <img src="docs/readme/card_style.svg" width="32%" alt="Six themes. Change colors, tiles and light or dark while you look.">
  <img src="docs/readme/card_start.svg" width="32%" alt="Five places to start. Your home folder, the disk, Downloads, Applications or a folder you choose.">
</p>

<details>
<summary>The same as text</summary>

| Part | What it does |
| --- | --- |
| Folders inside folders | Tiles sit inside the folder they are in, with its name and size on top. |
| Point and open | Hover for the size and share. Open the folder from the same label. |
| List beside the map | Pick a folder in the list and the treemap opens it. |
| Space per kind | The strip under the map adds up each kind. Click one to highlight it. |
| Six themes | Change colors, tiles and light or dark while you look. |
| Five places to start | Your home folder, the disk, Downloads, Applications or a folder you choose. |

</details>

<p align="center"><img src="docs/split.png" width="100%" alt="Split view, with the folder list to the left of the treemap and the video Iceland 2026.mov selected in both."></p>

<p align="center"><sub>Split view. The same file is selected in the list and in the treemap.</sub></p>

<a id="kinds"></a>

<p align="center"><img src="docs/readme/head_kinds.svg" width="100%" alt="Kinds of files"></p>

<p align="center"><img src="docs/readme/kinds.svg" width="100%" alt="Kinds of files and their colors in the Classic theme. Images: jpg, jpeg, png, gif. Video: mov, mp4, m4v, avi. Audio: mp3, m4a, wav, aac. Archives: zip, gz, tar, tgz. Documents: pdf, doc, docx, xls. Code &amp; Dev: swift, m, h, c. Apps &amp; Binaries: app, exe, framework, bin. Other: everything else."></p>

<details>
<summary>All file extensions per kind</summary>

| Kind | Extensions |
| --- | --- |
| Images | `jpg` `jpeg` `png` `gif` `heic` `tiff` `bmp` `webp` `raw` `psd` `svg` `icns` `cr2` `nef` |
| Video | `mov` `mp4` `m4v` `avi` `mkv` `wmv` `webm` `mpg` `mpeg` |
| Audio | `mp3` `m4a` `wav` `aac` `flac` `aiff` `ogg` `caf` |
| Archives | `zip` `gz` `tar` `tgz` `bz2` `xz` `7z` `rar` `dmg` `iso` `pkg` `xip` |
| Documents | `pdf` `doc` `docx` `xls` `xlsx` `ppt` `pptx` `pages` `numbers` `key` `txt` `rtf` `md` `csv` |
| Code & Dev | `swift` `m` `h` `c` `cpp` `js` `ts` `py` `rb` `go` `rs` `java` `json` `xml` `html` `css` `o` `a` `dylib` `class` `jar` `node` `pyc` `log` `db` `sqlite` |
| Apps & Binaries | `app` `exe` `framework` `bin` `so` `kext` `plist` `car` `nib` |
| Other | Everything else |

</details>

<a id="styles"></a>

<p align="center"><img src="docs/readme/head_styles.svg" width="100%" alt="Styles"></p>

Click **Style** in the toolbar. Changes apply immediately and are remembered.

<p align="center"><img src="docs/readme/themes.svg" width="100%" alt="The color themes: Classic, Nord, Sunset, Pastel, Neon, Color-blind safe."></p>

| Pastel, rounded tiles, light | Nord, flat tiles, dark |
| --- | --- |
| <img src="docs/pastel.png" alt="The treemap in the Pastel theme with rounded tiles in light appearance"> | <img src="docs/nord.png" alt="The treemap in the Nord theme with flat tiles in dark appearance"> |

<details>
<summary>All style options</summary>

| Option | Choices |
| --- | --- |
| Theme | Classic, Nord, Sunset, Pastel, Neon, Color-blind safe |
| Tiles | Glass, Cushion, Flat, Rounded |
| Appearance | System, Light, Dark |
| Sizes on tiles | On or off |

</details>

<a id="status"></a>

<p align="center"><img src="docs/readme/head_status.svg" width="100%" alt="What works now"></p>

| Part | Status |
| --- | --- |
| Scanning, treemap, list and split view | Works |
| Themes, tile styles, light and dark | Works |
| Liquid Glass | Works on macOS 26 and later. Older versions get a plain material |
| Download | For Macs with Apple silicon |
| Intel Macs | No download. You can [build from source](#build) |
| Notarized by Apple | No, so macOS blocks the first launch. See [Install](#install) |
| Searching, or moving files to the Trash | Not in MacTree |

<a id="install"></a>

<p align="center"><img src="docs/readme/head_install.svg" width="100%" alt="Install"></p>

<p align="center"><a href="https://github.com/Weitgraven/MacTree/releases/latest"><img src="docs/readme/btn_download.svg" width="40%" alt="Download MacTree"></a></p>

1. Download `MacTree.dmg` from the [latest release](https://github.com/Weitgraven/MacTree/releases/latest).
2. Open it and drag MacTree to Applications.
3. Open MacTree. macOS blocks it the first time, because it is not notarized. Go to **System Settings → Privacy & Security** and click **Open Anyway**.

> [!TIP]
> To include protected folders such as Mail and Photos, give MacTree **Full Disk Access** in System Settings → Privacy & Security. Folders macOS won't let it read are skipped.

<a id="use"></a>

<p align="center"><img src="docs/readme/head_use.svg" width="100%" alt="Using MacTree"></p>

| To do this | Do this |
| --- | --- |
| See a file's path and size | Hover over it |
| Select a file or folder | Click it |
| Open a folder in the treemap | Double-click its title bar, or click it in the list |
| Go back up | <kbd>⌘</kbd> <kbd>↑</kbd>, or click a folder in the path bar |
| Show the selected item in Finder | <kbd>⌘</kbd> <kbd>R</kbd>, or click the Finder button |

<details>
<summary>All controls</summary>

| To do this | Do this |
| --- | --- |
| Go one folder deeper | Double-click any file inside the folder |
| Switch to Treemap, Split or List | <kbd>⌘</kbd> <kbd>1</kbd>, <kbd>2</kbd>, <kbd>3</kbd> |
| Scan a folder | <kbd>⌘</kbd> <kbd>O</kbd>, or drop it on the window |
| Highlight one kind of file | Click it in the strip under the treemap. Click again to show everything |
| Deselect, or stop a scan | <kbd>Esc</kbd> |

Start with a scan from Terminal:

```sh
open -a MacTree --args -scan ~/Downloads
```

</details>

<a id="build"></a>

<p align="center"><img src="docs/readme/head_build.svg" width="100%" alt="Build from source"></p>

You need macOS 13 or later and Xcode or its Command Line Tools.

```sh
git clone https://github.com/Weitgraven/MacTree.git
cd MacTree
./build_app.sh
open MacTree.app
```

<details>
<summary>Commands</summary>

| Command | Result |
| --- | --- |
| `swift test` | Runs the tests |
| `./make_dmg.sh` | Builds `MacTree.dmg` |
| `swift make_icon.swift` | Redraws the app icon |
| `swift make_dmg_background.swift` | Redraws the background of the DMG window |
| `python3 tools/make_readme.py` | Writes this page and its pictures. Needs Pillow |
| `python3 tools/check_readme.py` | Checks the links and alt texts on this page |

</details>

<details>
<summary>What do you want to change?</summary>

| To change | Look in |
| --- | --- |
| Themes, tile styles and which extension belongs to which kind | `Sources/MacTree/Theme.swift` |
| How folders are read and sizes counted | `Sources/MacTree/Scanner.swift` |
| How tiles are placed | `Sources/MacTree/Treemap.swift` |
| How the treemap is drawn and clicked | `Sources/MacTree/TreemapView.swift` |
| The list | `Sources/MacTree/ListView.swift` |
| The start screen | `Sources/MacTree/Welcome.swift` |
| The strip and path bar under the treemap | `Sources/MacTree/Dock.swift` |

</details>

<p align="center"><img src="docs/readme/footer.svg" width="100%" alt="MacTree 2.0. It looks, and leaves your files alone."></p>
