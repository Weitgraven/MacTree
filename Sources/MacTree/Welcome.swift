import SwiftUI

/// The app icon at window size: a tray cut into blocks. Every block scans something.
struct TrayBlock: Identifiable {
    enum Target { case home, disk, folder, downloads, applications }
    let target: Target
    let title: String
    let icon: String
    let kind: FileKind
    /// Position in the icon, in fractions of the tray.
    let unit: CGRect
    var id: String { title }

    static let all: [TrayBlock] = [
        .init(target: .home, title: "Home", icon: "house.fill", kind: .documents,
              unit: CGRect(x: 0, y: 0, width: 0.5, height: 1)),
        .init(target: .disk, title: "Entire disk", icon: "internaldrive.fill", kind: .images,
              unit: CGRect(x: 0.5, y: 0, width: 0.5, height: 0.48)),
        .init(target: .folder, title: "Choose folder…", icon: "folder.fill", kind: .code,
              unit: CGRect(x: 0.5, y: 0.48, width: 0.26, height: 0.52)),
        .init(target: .downloads, title: "Downloads", icon: "arrow.down.circle.fill", kind: .audio,
              unit: CGRect(x: 0.76, y: 0.48, width: 0.24, height: 0.28)),
        .init(target: .applications, title: "Applications", icon: "square.grid.2x2.fill", kind: .archives,
              unit: CGRect(x: 0.76, y: 0.76, width: 0.24, height: 0.24)),
    ]

    static let ambient = all.map { Ambient.Block(rect: $0.unit, kind: $0.kind) }

    /// This block inside a tray of `size`, with the icon's gaps between blocks.
    func rect(in size: CGSize) -> CGRect {
        // Gaps only between blocks: along the outside the tray's own corners cut them.
        let gap: CGFloat = 3
        let left = unit.minX > 0 ? gap : 0, top = unit.minY > 0 ? gap : 0
        let right = unit.maxX < 0.999 ? gap : 0, bottom = unit.maxY < 0.999 ? gap : 0
        // The window is briefly empty while it opens, so sizes stop at zero.
        return CGRect(x: unit.minX * size.width + left, y: unit.minY * size.height + top,
                      width: max(unit.width * size.width - left - right, 0),
                      height: max(unit.height * size.height - top - bottom, 0))
    }
}

/// The tray's blocks, placed. `block` draws one.
private struct Tray<Block: View>: View {
    @ViewBuilder let block: (TrayBlock) -> Block

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                ForEach(TrayBlock.all) { b in
                    let r = b.rect(in: geo.size)
                    block(b).frame(width: r.width, height: r.height).offset(x: r.minX, y: r.minY)
                }
            }
        }
        .clipShape(Shapes.rounded(Shapes.tray + 6))
        .padding(Shapes.inset)
    }
}

/// Shown until something is scanned.
struct WelcomeView: View {
    let theme: Theme
    let model: AppModel

    var body: some View {
        Tray { b in
            WelcomeBlock(block: b, theme: theme) { start(b.target) }
        }
    }

    private func start(_ target: TrayBlock.Target) {
        switch target {
        case .home: model.scanHome()
        case .disk: model.scanDisk()
        case .folder: model.chooseFolder()
        case .downloads: scan(.downloadsDirectory, .userDomainMask)
        case .applications: scan(.applicationDirectory, .localDomainMask)
        }
    }

    private func scan(_ folder: FileManager.SearchPathDirectory, _ domain: FileManager.SearchPathDomainMask) {
        if let url = FileManager.default.urls(for: folder, in: domain).first { model.startScan(url) }
    }
}

private struct WelcomeBlock: View {
    let block: TrayBlock
    let theme: Theme
    let action: () -> Void
    @StateObject private var hover = Hover()

    private var large: Bool { block.target == .home || block.target == .disk }

    var body: some View {
        let color = theme.color(block.kind)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                Image(systemName: block.icon)
                    .font(.system(size: large ? 34 : 22, weight: .medium))
                    .frame(height: large ? 40 : 28)
                Spacer(minLength: 0)
                Text(block.title)
                    .font(.system(size: block.target == .home ? 44 : large ? 30 : 19, weight: .bold))
                    .lineLimit(1).minimumScaleFactor(0.6)
                if let detail = detail {
                    Text(detail).font(.system(size: large ? 15 : 12)).opacity(0.8).lineLimit(1)
                }
            }
            .foregroundStyle(color.label)
            .padding(large ? 24 : 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(BlockStyle(color: color, hovering: hover.on))
        .onHover { hover.on = $0 }
        .animation(.smooth(duration: 0.2), value: hover.on)
    }

    private var detail: String? {
        switch block.target {
        case .home: return NSHomeDirectory()
        case .disk: return Self.diskUse.map { "\(formatBytes($0.used)) used of \(formatBytes($0.total))" }
        case .folder: return "⌘O, or drop one here"
        case .downloads, .applications: return nil
        }
    }

    /// Measured once per launch: asking for it on every redraw would stall hovering.
    private static let diskUse: (used: Int64, total: Int64)? = {
        let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityKey]
        guard let v = try? URL(fileURLWithPath: NSHomeDirectory()).resourceValues(forKeys: keys),
              let total = v.volumeTotalCapacity, let free = v.volumeAvailableCapacity, total > 0 else { return nil }
        return (Int64(total - free), Int64(total))
    }()
}

private struct BlockStyle: ButtonStyle {
    let color: RGB
    let hovering: Bool

    func makeBody(configuration: Configuration) -> some View {
        let shape = Shapes.rounded(8)
        configuration.label
            // Under the label, so the glass lights the block without bending its text.
            .background {
                if hovering { Color.clear.glass(shape, clear: true) }
            }
            .background {
                ZStack {
                    color.color
                    LinearGradient(colors: [.white.opacity(0.18), .clear, .black.opacity(0.10)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                }
                .clipShape(shape)
            }
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.smooth(duration: 0.15), value: configuration.isPressed)
    }
}

/// The empty tray while the scanner counts.
struct ScanningView: View {
    let theme: Theme
    @ObservedObject var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { time in
            let t = time.date.timeIntervalSinceReferenceDate
            Tray { b in
                let i = Double(TrayBlock.all.firstIndex { $0.id == b.id } ?? 0)
                let wave = reduceMotion ? 0.5 : 0.5 + 0.5 * sin(t * 2.4 - i * 1.1)
                Shapes.rounded(8).fill(theme.color(b.kind).color).opacity(0.22 + 0.5 * wave)
            }
        }
        .accessibilityHidden(true)
        .overlay {
            VStack(spacing: 4) {
                Text(model.scannedItems.formatted())
                    .font(.system(size: 46, weight: .bold)).monospacedDigit()
                Text("items found in \(model.scanningPath)")
                    .foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                Button("Stop") { model.cancelScan() }
                    .keyboardShortcut(.cancelAction)
                    .controlSize(.large)
                    .glassButton()
                    .padding(.top, 12)
            }
            .frame(width: 320)
            .padding(.vertical, 26).padding(.horizontal, 20)
            .glass(Shapes.rounded(26))
        }
    }
}
