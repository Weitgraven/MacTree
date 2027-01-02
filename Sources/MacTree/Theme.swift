import SwiftUI

/// What a file is, by extension. Themes give each kind a color.
enum FileKind: Int, CaseIterable {
    case images, video, audio, archives, documents, code, apps, other, folder

    static let legend: [FileKind] = allCases.filter { $0 != .folder }

    var title: String {
        switch self {
        case .images: return "Images"
        case .video: return "Video"
        case .audio: return "Audio"
        case .archives: return "Archives"
        case .documents: return "Documents"
        case .code: return "Code & Dev"
        case .apps: return "Apps & Binaries"
        case .other: return "Other"
        case .folder: return "Folder"
        }
    }

    private static let byExtension: [String: FileKind] = {
        let lists: [(FileKind, String)] = [
            (.images, "jpg jpeg png gif heic tiff bmp webp raw psd svg icns cr2 nef"),
            (.video, "mov mp4 m4v avi mkv wmv webm mpg mpeg"),
            (.audio, "mp3 m4a wav aac flac aiff ogg caf"),
            (.archives, "zip gz tar tgz bz2 xz 7z rar dmg iso pkg xip"),
            (.documents, "pdf doc docx xls xlsx ppt pptx pages numbers key txt rtf md csv"),
            (.code, "swift m h c cpp js ts py rb go rs java json xml html css o a dylib class jar node pyc log db sqlite"),
            (.apps, "app exe framework bin so kext plist car nib"),
        ]
        var map: [String: FileKind] = [:]
        for (kind, exts) in lists { for e in exts.split(separator: " ") { map[String(e)] = kind } }
        return map
    }()

    init(of node: Node) {
        if node.isDir { self = .folder; return }
        self = Self.byExtension[(node.name as NSString).pathExtension.lowercased()] ?? .other
    }
}

extension FileKind {
    /// Bytes of each kind below `root`, in `FileKind` order. Nil when cancelled.
    static func sizes(in root: Node) -> [Int64]? {
        var sizes = [Int64](repeating: 0, count: allCases.count)
        var folders = [root]
        while let folder = folders.popLast() {
            if Task.isCancelled { return nil }
            for n in folder.children {
                if n.isDir { folders.append(n) } else { sizes[FileKind(of: n).rawValue] += n.size }
            }
        }
        return sizes
    }
}

struct RGB: Equatable {
    let r, g, b: Double
    init(_ hex: UInt32) {
        r = Double(hex >> 16 & 0xFF) / 255
        g = Double(hex >> 8 & 0xFF) / 255
        b = Double(hex & 0xFF) / 255
    }
    var color: Color { Color(.sRGB, red: r, green: g, blue: b) }
    /// Black or white, whichever has more contrast on this color (WCAG relative luminance).
    var label: Color {
        func linear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        let luminance = 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
        return luminance > 0.179 ? .black.opacity(0.85) : .white
    }
}

enum Theme: String, CaseIterable, Identifiable {
    case classic, nord, sunset, pastel, neon, colorblind

    var id: String { rawValue }

    var title: String {
        switch self {
        case .classic: return "Classic"
        case .nord: return "Nord"
        case .sunset: return "Sunset"
        case .pastel: return "Pastel"
        case .neon: return "Neon"
        case .colorblind: return "Color-blind safe"
        }
    }

    /// In `FileKind` order.
    private static let palettes: [Theme: [RGB]] = [
        .classic: [0xED7D33, 0xCC404D, 0xAD59D1, 0xE6BF33, 0x4099E6, 0x47B873, 0x33B8BF, 0x8C949E, 0x5C6B85],
        .nord: [0xD08770, 0xBF616A, 0xB48EAD, 0xEBCB8B, 0x81A1C1, 0xA3BE8C, 0x8FBCBB, 0x7B88A1, 0x5E81AC],
        .sunset: [0xFF9F5A, 0xE5446D, 0x9B4F96, 0xFFD166, 0x5B6CB8, 0xC9777E, 0xF2789F, 0x8A7A8F, 0x6D5A7E],
        .pastel: [0xFFC09F, 0xF7A6B0, 0xD5B8F0, 0xFFE8A3, 0xA9D2F5, 0xB4E3B8, 0xA6E3DF, 0xCBD0D8, 0x9FB0C8],
        .neon: [0xFF8A00, 0xFF2E63, 0xC252FF, 0xF9F002, 0x2D8CFF, 0x08F7A0, 0x00E5FF, 0x7A7F9A, 0x5A5F8C],
        // Okabe-Ito, distinguishable with the common color vision deficiencies.
        .colorblind: [0xE69F00, 0xD55E00, 0xCC79A7, 0xF0E442, 0x0072B2, 0x009E73, 0x56B4E9, 0x999999, 0x6B7785],
    ].mapValues { $0.map { RGB($0) } }

    var palette: [RGB] { Self.palettes[self]! }
    func color(_ kind: FileKind) -> RGB { palette[kind.rawValue] }

    func background(dark: Bool) -> RGB {
        switch self {
        case .classic, .colorblind: return dark ? RGB(0x17181A) : RGB(0xE9EAEC)
        case .nord: return dark ? RGB(0x2E3440) : RGB(0xE5E9F0)
        case .sunset: return dark ? RGB(0x241826) : RGB(0xF6EAE6)
        case .pastel: return dark ? RGB(0x25262E) : RGB(0xF3F1F7)
        case .neon: return dark ? RGB(0x0A0A14) : RGB(0xE6E7F2)
        }
    }
}

enum TileStyle: String, CaseIterable {
    case glass, cushion, flat, rounded
    var title: String { rawValue.capitalized }
    var isRounded: Bool { self == .glass || self == .rounded }

    /// Corner for a tile of this size, small enough to keep slivers rectangular.
    func radius(_ r: CGRect) -> CGFloat {
        isRounded ? min(7, r.width / 4, r.height / 4) : 0
    }
}

enum Appearance: String, CaseIterable {
    case system, light, dark
    var title: String { rawValue.capitalized }

    @MainActor func apply() {
        switch self {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }
}

/// The toolbar's Style popover. Every choice is saved and applies at once.
struct StylePanel: View {
    @AppStorage("theme") private var theme = Theme.classic
    @AppStorage("tileStyle") private var tileStyle = TileStyle.glass
    @AppStorage("appearance") private var appearance = Appearance.system
    @AppStorage("showSizes") private var showSizes = true

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 104), spacing: 8), count: 3), spacing: 8) {
                ForEach(Theme.allCases) { t in
                    Button { theme = t } label: { swatch(t) }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(t == theme ? .isSelected : [])
                }
            }
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                GridRow {
                    Text("Tiles")
                    Picker("Tiles", selection: $tileStyle) {
                        ForEach(TileStyle.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                }
                GridRow {
                    Text("Appearance")
                    Picker("Appearance", selection: $appearance) {
                        ForEach(Appearance.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            Toggle("Show sizes on tiles", isOn: $showSizes)
        }
        .padding(16)
    }

    private func swatch(_ t: Theme) -> some View {
        VStack(spacing: 5) {
            HStack(spacing: 2) {
                block(t, .documents).frame(width: 36)
                VStack(spacing: 2) {
                    block(t, .images)
                    HStack(spacing: 2) { block(t, .code); block(t, .audio) }
                }
                VStack(spacing: 2) { block(t, .archives); block(t, .video) }.frame(width: 18)
            }
            .frame(height: 44)
            .clipShape(RoundedRectangle(cornerRadius: 5))
            Text(t.title).font(.caption).lineLimit(1)
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 9)
            .fill(t == theme ? Color.accentColor.opacity(0.18) : .clear))
        .overlay(RoundedRectangle(cornerRadius: 9)
            .strokeBorder(t == theme ? Color.accentColor : .primary.opacity(0.12), lineWidth: t == theme ? 2 : 1))
        .contentShape(Rectangle())
    }

    private func block(_ t: Theme, _ kind: FileKind) -> some View { Rectangle().fill(t.color(kind).color) }
}
