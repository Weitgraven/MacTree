"""Writes README.md and the pictures in docs/readme. Needs Pillow. Run from the repo root.

Colors, themes, kinds of files, start blocks and versions are read from the source, so run this
again after changing them. The screenshots in docs/ are captures of the app and are not made here.
"""
import base64, io, re
from PIL import Image
from readme_kit import Kit


def read(path):
    return open(path, encoding='utf8').read()


# --- Facts from the source ---------------------------------------------------------------

theme_src = read('Sources/MacTree/Theme.swift')
welcome_src = read('Sources/MacTree/Welcome.swift')
build_src = read('build_app.sh')

VERSION = re.search(r'CFBundleShortVersionString</key><string>([^<]+)', build_src)[1]
MIN_MACOS = re.search(r'\.macOS\(\.v(\d+)\)', read('Package.swift'))[1]
GLASS_MACOS = re.search(r'#available\(macOS (\d+)', read('Sources/MacTree/Glass.swift'))[1]

KINDS = re.search(r'enum FileKind[^{]*\{\s*case ([^\n]+)', theme_src)[1].replace(' ', '').split(',')
TITLES = dict(re.findall(r'case \.(\w+): return "([^"]+)"', theme_src))
EXTENSIONS = {k: v.split() for k, v in re.findall(r'\(\.(\w+), "([^"]+)"\)', theme_src)}
PALETTES = {name: ['#' + h for h in re.findall(r'0x([0-9A-F]{6})', colors)]
            for name, colors in re.findall(r'\.(\w+): \[(0x[^\]]+)\]', theme_src)}
TILES = [t.strip().capitalize() for t in
         re.search(r'enum TileStyle[^{]*\{\s*case ([^\n]+)', theme_src)[1].split(',')]
LOOKS = [t.strip().capitalize() for t in
         re.search(r'enum Appearance[^{]*\{\s*case ([^\n]+)', theme_src)[1].split(',')]
BLOCKS = re.findall(r'\.init\(target: \.\w+, title: "([^"]+)"', welcome_src)
LEGEND = [k for k in KINDS if k != 'folder']
assert len(PALETTES) == 6 and len(LEGEND) == 8 and len(BLOCKS) == 5, 'source changed, check the text'

COLOR = dict(zip(KINDS, PALETTES['classic']))

kit = Kit(out='docs/readme', paper='#17181A', ink='#F2F3F5', edge='#3A3D43',
          accent=COLOR['documents'], soft='#B9BDC6',
          font='-apple-system,BlinkMacSystemFont,Helvetica Neue,Arial,sans-serif',
          font_files=('SFNS.ttf', 'Helvetica.ttc', 'arial.ttf', 'DejaVuSans.ttf'))

REPO = 'https://github.com/Weitgraven/MacTree'


# --- Drawing -----------------------------------------------------------------------------

def label_on(color):
    """Same rule as RGB.label in Theme.swift."""
    def linear(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (linear(int(color[i:i + 2], 16) / 255) for i in (1, 3, 5))
    return '#101113' if 0.2126 * r + 0.7152 * g + 0.0722 * b > 0.179 else '#FFFFFF'


SHINE = ('<linearGradient id="s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" '
         'stop-opacity=".16"/><stop offset="1" stop-color="#000" stop-opacity=".08"/></linearGradient>')


def tile(x, y, w, h, color, r=7):
    return kit.rect(x, y, w, h, color, r) + kit.rect(x, y, w, h, 'url(#s)', r)


def crop(path, x, y, w, h):
    buf = io.BytesIO()
    Image.open(path).convert('RGB').crop((x, y, x + w, y + h)).save(buf, 'PNG')
    buf.seek(0)
    return buf


def hero():
    """One treemap in three themes. The captures share a layout, so the seams fall between folders."""
    k = 1200 / 1264
    top, h = 62, 520
    body = SHINE
    for path, x0, x1 in (('docs/pastel.png', 8, 368), ('docs/nord.png', 368, 853),
                         ('docs/treemap.png', 853, 1272)):
        x, w = (x0 - 8) * k, (x1 - x0) * k
        body += kit.photo(crop(path, x0, top, x1 - x0, round(h / k)), round(x, 2), 0, round(w + .5, 2), h)
    body += kit.rect(40, 300, 600, 180, kit.paper, 22)
    body += f'<g transform="translate(66 326)">{icon(128)}</g>'
    body += kit.text(218, 388, 'MacTree', 62, bold=True)
    body += kit.text(220, 432, 'See what fills your disk.', 27, kit.soft)
    kit.save('hero', 1200, h, body,
             'MacTree: see what fills your disk. One treemap in three themes: Pastel, Nord and Classic.')


def icon(size):
    data = base64.b64encode(open('docs/icon.png', 'rb').read()).decode()
    return f'<image width="{size}" height="{size}" href="data:image/png;base64,{data}"/>'


def head(name, label, kind):
    """A heading as a row of tiles, with the other kinds getting smaller to the right."""
    rest = [k for k in LEGEND if k not in (kind, 'other')]
    w = 760
    body = SHINE + tile(8, 8, w, 76, COLOR[kind])
    body += kit.text(36, 60, label, 40, label_on(COLOR[kind]), True)
    x = 8 + w + 6
    body += tile(x, 8, 170, 76, COLOR[rest[0]])
    body += tile(x + 176, 8, 110, 76, COLOR[rest[1]])
    x += 292
    w2 = 1192 - x
    body += tile(x, 8, w2, 40, COLOR[rest[2]])
    body += tile(x, 54, w2 * .55 - 3, 30, COLOR[rest[3]], 5)
    body += tile(x + w2 * .55 + 3, 54, w2 * .45 - 3, 30, COLOR[rest[4]], 5)
    kit.save(name, 1200, 92, body, label, 12)


def button(name, label, kind):
    body = SHINE + tile(6, 6, 388, 64, COLOR[kind], 9)
    body += kit.text(200, 47, label, 26, label_on(COLOR[kind]), True, True, max_w=350)
    kit.save(name, 400, 76, body, label, 12)


def steps(name, items):
    """Numbered steps, each under a tile."""
    w = 1168 / len(items)
    tall = max(len(kit.wrap(d, 20, w - 36)) for _, d, _ in items)
    body = SHINE
    for i, (title, text, kind) in enumerate(items):
        x = 16 + i * w
        body += tile(x + 4, 20, w - 8, 84, COLOR[kind], 9)
        body += kit.text(x + 22, 75, str(i + 1), 40, label_on(COLOR[kind]), True)
        body += kit.text(x + 62, 73, title, 27, label_on(COLOR[kind]), True, max_w=w - 80)
        body += kit.para(x + 18, 142, text, w - 36, 20)
    kit.save(name, 1200, int(142 + tall * 27 + 8), body,
             ' '.join(f'{i + 1}. {t}: {d}' for i, (t, d, _) in enumerate(items)))


def kinds(name):
    w = 1184 / 4
    body = SHINE
    for i, k in enumerate(LEGEND):
        x, y = 8 + (i % 4) * w, 8 + (i // 4) * 130
        ink = label_on(COLOR[k])
        ext = EXTENSIONS.get(k)
        sample = ', '.join(ext[:4]) if ext else 'everything else'
        body += tile(x + 3, y + 3, w - 6, 124, COLOR[k], 9)
        body += kit.text(x + 22, y + 46, TITLES[k], 27, ink, True)
        body += kit.text(x + 22, y + 80, sample, 20, ink)
    kit.save(name, 1200, 276, body, 'Kinds of files and their colors in the Classic theme. ' + ' '.join(
        f'{TITLES[k]}: {", ".join(EXTENSIONS[k][:4]) if k in EXTENSIONS else "everything else"}.' for k in LEGEND))


def themes(name):
    """The swatches of the Style panel (StylePanel.swatch), larger."""
    w = 1184 / 3
    body = SHINE
    for i, (theme, colors) in enumerate(PALETTES.items()):
        c = dict(zip(KINDS, colors))
        x, y = 8 + (i % 3) * w + 14, 22 + (i // 3) * 206
        W, H = w - 28, 140
        a, b, d = W * .33, W * .47, W * .2
        body += tile(x, y, a - 4, H, c['documents'])
        body += tile(x + a, y, b - 4, H * .5 - 2, c['images'])
        body += tile(x + a, y + H * .5 + 2, b / 2 - 4, H * .5 - 2, c['code'])
        body += tile(x + a + b / 2, y + H * .5 + 2, b / 2 - 4, H * .5 - 2, c['audio'])
        body += tile(x + a + b, y, d, H * .5 - 2, c['archives'])
        body += tile(x + a + b, y + H * .5 + 2, d, H * .5 - 2, c['video'])
        body += kit.text(x + W / 2, y + H + 34, TITLES_THEME[theme], 23, bold=True, mid=True)
    kit.save(name, 1200, 428, body, 'The color themes: ' + ', '.join(TITLES_THEME[t] for t in PALETTES) + '.')


def footer(name):
    sizes = [230, 190, 170, 150, 130, 115, 105, 94]
    k = (1184 - 6 * 7) / sum(sizes)
    x, body = 8, SHINE
    for kind, s in zip(LEGEND, sizes):
        body += tile(round(x, 1), 8, round(s * k, 1), 40, COLOR[kind])
        x += s * k + 6
    body += kit.text(600, 88, f'MacTree {VERSION}. It looks, and leaves your files alone.', 23, kit.soft, mid=True)
    kit.save(name, 1200, 112, body, f'MacTree {VERSION}. It looks, and leaves your files alone.')


TITLES_THEME = {t: TITLES[t] for t in PALETTES}

hero()

BUTTONS = [('btn_install', 'Install', 'documents', '#install'), ('btn_how', 'How it works', 'images', '#how'),
           ('btn_use', 'Using MacTree', 'code', '#use'), ('btn_styles', 'Styles', 'audio', '#styles'),
           ('btn_status', 'What works now', 'archives', '#status'), ('btn_build', 'Build from source', 'apps', '#build')]
for n, text, kind, _ in BUTTONS:
    button(n, text, kind)
button('btn_download', 'Download MacTree', 'documents')

for n, text, kind in (('head_how', 'How it works', 'images'), ('head_inside', 'What you get', 'video'),
                      ('head_kinds', 'Kinds of files', 'apps'), ('head_styles', 'Styles', 'audio'),
                      ('head_status', 'What works now', 'archives'), ('head_install', 'Install', 'documents'),
                      ('head_use', 'Using MacTree', 'code'), ('head_build', 'Build from source', 'apps')):
    head(n, text, kind)

kit.columns('facts', [
    (f'Version {VERSION}', f'For macOS {MIN_MACOS} and up, with Liquid Glass from {GLASS_MACOS}.'),
    ('Space on disk', 'Counts what files occupy, and hard-linked files once.'),
    ('Read-only', 'Never changes or deletes your files.'),
    ('No network', 'Has no network code and no dependencies.'),
])

steps('steps', [
    ('Pick', 'Click a block on the start screen, or drop a folder on the window.', 'documents'),
    ('Scan', 'Folders are read in parallel, with a macOS call that returns many files at once.', 'images'),
    ('Look', 'Each file becomes a tile. The bigger the tile, the more space it takes.', 'code'),
    ('Go there', 'Open the folder in the treemap, or show the file in Finder.', 'audio'),
])

CARDS = [
    ('card_nested', ('docs/treemap.png', 853, 62, 419, 239), 'Folders inside folders',
     'Tiles sit inside the folder they are in, with its name and size on top.'),
    ('card_open', ('docs/treemap.png', 330, 282, 440, 251), 'Point and open',
     'Hover for the size and share. Open the folder from the same label.'),
    ('card_split', ('docs/split.png', 0, 60, 640, 365), 'List beside the map',
     'Pick a folder in the list and the treemap opens it.'),
    ('card_kinds', ('docs/treemap.png', 8, 565, 440, 251), 'Space per kind',
     'The strip under the map adds up each kind. Click one to highlight it.'),
    ('card_style', ('docs/style.png', 838, 64, 430, 245), 'Six themes',
     'Change colors, tiles and light or dark while you look.'),
    ('card_start', ('docs/welcome.png', 0, 84, 1280, 730), 'Five places to start',
     'Your home folder, the disk, Downloads, Applications or a folder you choose.'),
]
tallest = max(300 + len(kit.wrap(c[3], 21, 352)) * 29 for c in CARDS)
for n, (path, *box), title, text in CARDS:
    kit.card(n, crop(path, *box), title, text, tallest)

kinds('kinds')
themes('themes')
footer('footer')


# --- Page --------------------------------------------------------------------------------

def section(anchor, picture):
    return f'<a id="{anchor}"></a>\n\n<p align="center">{kit.img(picture)}</p>'


links = {n: a for n, _, _, a in BUTTONS}
kind_rows = '\n'.join(
    f'| {TITLES[k]} | {" ".join(f"`{e}`" for e in EXTENSIONS[k]) if k in EXTENSIONS else "Everything else"} |'
    for k in LEGEND)
card_rows = '\n'.join(f'| {t} | {d} |' for _, _, t, d in CARDS)

page = f'''<!-- Made by tools/make_readme.py. Change the text there, then run it again. -->

<h1 align="center">{kit.img('hero')}</h1>

<p align="center">
MacTree is a disk usage viewer for macOS, inspired by WizTree.<br>
Every file is a rectangle, and its area is the space it takes up.
</p>

{kit.grid([b[0] for b in BUTTONS], links=links)}

<p align="center"><img src="docs/treemap.png" width="100%" alt="MacTree showing a disk as a treemap. Files are colored by kind and grouped by folder, and a label shows the size of the folder Old under the pointer."></p>

<p align="center"><sub>Captures of MacTree {VERSION}, scanning a demo disk with made-up files. The banner at the top joins three of them.</sub></p>

<p align="center">{kit.img('facts')}</p>

{section('how', 'head_how')}

<p align="center">{kit.img('steps')}</p>

{section('inside', 'head_inside')}

{kit.grid([c[0] for c in CARDS])}

<details>
<summary>The same as text</summary>

| Part | What it does |
| --- | --- |
{card_rows}

</details>

<p align="center"><img src="docs/split.png" width="100%" alt="Split view, with the folder list to the left of the treemap and the video Iceland 2026.mov selected in both."></p>

<p align="center"><sub>Split view. The same file is selected in the list and in the treemap.</sub></p>

{section('kinds', 'head_kinds')}

<p align="center">{kit.img('kinds')}</p>

<details>
<summary>All file extensions per kind</summary>

| Kind | Extensions |
| --- | --- |
{kind_rows}

</details>

{section('styles', 'head_styles')}

Click **Style** in the toolbar. Changes apply immediately and are remembered.

<p align="center">{kit.img('themes')}</p>

| Pastel, rounded tiles, light | Nord, flat tiles, dark |
| --- | --- |
| <img src="docs/pastel.png" alt="The treemap in the Pastel theme with rounded tiles in light appearance"> | <img src="docs/nord.png" alt="The treemap in the Nord theme with flat tiles in dark appearance"> |

<details>
<summary>All style options</summary>

| Option | Choices |
| --- | --- |
| Theme | {', '.join(TITLES_THEME[t] for t in PALETTES)} |
| Tiles | {', '.join(TILES)} |
| Appearance | {', '.join(LOOKS)} |
| Sizes on tiles | On or off |

</details>

{section('status', 'head_status')}

| Part | Status |
| --- | --- |
| Scanning, treemap, list and split view | Works |
| Themes, tile styles, light and dark | Works |
| Liquid Glass | Works on macOS {GLASS_MACOS} and later. Older versions get a plain material |
| Download | For Macs with Apple silicon |
| Intel Macs | No download. You can [build from source](#build) |
| Notarized by Apple | No, so macOS blocks the first launch. See [Install](#install) |
| Searching, or moving files to the Trash | Not in MacTree |

{section('install', 'head_install')}

<p align="center"><a href="{REPO}/releases/latest">{kit.img('btn_download', '40%')}</a></p>

1. Download `MacTree.dmg` from the [latest release]({REPO}/releases/latest).
2. Open it and drag MacTree to Applications.
3. Open MacTree. macOS blocks it the first time, because it is not notarized. Go to **System Settings → Privacy & Security** and click **Open Anyway**.

> [!TIP]
> To include protected folders such as Mail and Photos, give MacTree **Full Disk Access** in System Settings → Privacy & Security. Folders macOS won't let it read are skipped.

{section('use', 'head_use')}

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

{section('build', 'head_build')}

You need macOS {MIN_MACOS} or later and Xcode or its Command Line Tools.

```sh
git clone {REPO}.git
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

<p align="center">{kit.img('footer')}</p>
'''

with open('README.md', 'w', encoding='utf8', newline='\n') as f:
    f.write(page)
print('README.md written')
