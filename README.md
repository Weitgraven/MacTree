<div align="center">

<img src="docs/icon.png" width="128" alt="MacTree icon">

# MacTree

**See what fills your disk.**

A fast, native disk usage viewer for macOS, inspired by WizTree.<br>
Every file is a rectangle, and its area is the space it takes up.

[![Release](https://img.shields.io/github/v/release/Weitgraven/MacTree?color=4099E6)](https://github.com/Weitgraven/MacTree/releases/latest)
![macOS 13+](https://img.shields.io/badge/macOS-13%2B-47B873)
![Swift](https://img.shields.io/badge/Swift-SwiftUI-ED7D33)
![Dependencies](https://img.shields.io/badge/dependencies-none-AD59D1)

[**Download**](https://github.com/Weitgraven/MacTree/releases/latest) · [Using MacTree](#using-mactree) · [Styles](#styles) · [Build from source](#build-from-source)

<img src="docs/treemap.png" alt="MacTree showing a disk as a treemap, with files colored by type and grouped by folder">

</div>

## Features

- **Fast scanning.** Folders are read in parallel with macOS's bulk file API.
- **Honest sizes.** MacTree counts the space files occupy on disk, and counts hard-linked files once.
- **Treemap and list, linked.** Pick a folder in the list and the treemap opens it.
- **Six color themes**, three tile styles, and light and dark appearance.
- **Read-only.** MacTree never changes or deletes your files, and has no network code.

## Treemap and list together

Split view puts a sortable folder tree above the treemap. Use the tree to find your way and the treemap to spot what is big.

<img src="docs/split.png" alt="Split view, with the folder list above the treemap">

## Styles

Click **Style** in the toolbar. Changes apply immediately and are remembered.

<img src="docs/style.png" alt="The Style panel open, with the Neon theme selected">

| Pastel, rounded, light | Nord, flat, dark |
| --- | --- |
| <img src="docs/pastel.png" alt="Pastel theme with rounded tiles in light appearance"> | <img src="docs/nord.png" alt="Nord theme with flat tiles in dark appearance"> |

| Option | Choices |
| --- | --- |
| Theme | Classic, Nord, Sunset, Pastel, Neon, Color-blind safe |
| Tiles | Cushion, Flat, Rounded |
| Appearance | System, Light, Dark |
| Sizes on tiles | On or off |

## Install

1. Download `MacTree.dmg` from the [latest release](https://github.com/Weitgraven/MacTree/releases/latest).
2. Open it and drag MacTree to Applications.
3. On first launch macOS blocks the app, because it is not notarized. Go to **System Settings → Privacy & Security** and click **Open Anyway**.

The download is for Macs with Apple silicon. On an Intel Mac, [build from source](#build-from-source).

> [!TIP]
> To include protected folders such as Mail and Photos, give MacTree **Full Disk Access** in System Settings → Privacy & Security. Folders macOS won't let it read are skipped.

## Using MacTree

<img src="docs/welcome.png" alt="The start screen, offering to scan a folder, your home folder or the whole disk">

Choose a folder, your home folder or the whole disk, or drop a folder on the window.

| To do this | Do this |
| --- | --- |
| See a file's path and size | Hover over it |
| Select a file or folder | Click it |
| Open a folder in the treemap | Double-click its title bar, or click it in the list |
| Go one folder deeper | Double-click any file inside the folder |
| Go back up | <kbd>⌘</kbd> <kbd>↑</kbd>, or click a folder in the path bar |
| Switch to Treemap, Split or List | <kbd>⌘</kbd> <kbd>1</kbd>, <kbd>2</kbd>, <kbd>3</kbd> |
| Scan a folder | <kbd>⌘</kbd> <kbd>O</kbd> |
| Show the selected item in Finder | **Reveal in Finder** |

Start with a scan from Terminal:

```sh
open -a MacTree --args -scan ~/Downloads
```

## Build from source

You need macOS 13 or later and Xcode or its Command Line Tools.

```sh
git clone https://github.com/Weitgraven/MacTree.git
cd MacTree
./build_app.sh
open MacTree.app
```

| Command | Result |
| --- | --- |
| `swift test` | Runs the tests |
| `./make_dmg.sh` | Builds `MacTree.dmg` |
| `swift make_icon.swift` | Redraws the app icon |

<sub>The files in the screenshots are made up.</sub>
