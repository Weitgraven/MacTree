import SwiftUI

struct TreemapView: View {
    @ObservedObject var model: AppModel
    @AppStorage("theme") private var theme = Theme.classic
    @AppStorage("tileStyle") private var tileStyle = TileStyle.glass
    @AppStorage("showSizes") private var showSizes = true
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                if let f = model.flight {
                    TimelineView(.animation) { time in
                        flying(f, f.progress(at: time.date), geo.size)
                    }
                } else {
                    canvas(model.tiles, model.version)
                    marks(geo.size)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let p): model.hover(at: p)
                case .ended: model.hovered = nil
                }
            }
            .gesture(
                SpatialTapGesture(count: 2).onEnded { model.doubleClick(at: $0.location) }
                    .exclusively(before: SpatialTapGesture().onEnded { model.click(at: $0.location) })
            )
            .overlay(alignment: .topLeading) {
                if model.flight == nil, let n = model.selected, let t = model.tiles.first(where: { $0.node === n }) {
                    SelectionTag(node: n, model: model, theme: theme)
                        .frame(width: SelectionTag.size.width, height: SelectionTag.size.height)
                        .offset(SelectionTag.offset(for: t.rect, in: geo.size))
                }
            }
            .overlay { if let root = model.viewRoot, root.size == 0 { empty(root) } }
            .onAppear { resize(geo.size) }
            .onChange(of: geo.size) { resize($0) }
        }
        .background {
            Button("Deselect") { model.selected = nil }.keyboardShortcut(.cancelAction).opacity(0)
                .accessibilityHidden(true)
        }
    }

    private func canvas(_ tiles: [Tile], _ version: Int) -> some View {
        TilesCanvas(tiles: tiles, version: version, theme: theme, style: tileStyle,
                    showSizes: showSizes, dark: scheme == .dark, focus: model.focus)
            .equatable()
            .clipShape(Shapes.rounded(Shapes.tray))
    }

    /// Opening a folder grows it out of its tile; going back up shrinks it into place.
    private func flying(_ f: Flight, _ p: Double, _ size: CGSize) -> some View {
        let t = f.opening ? p : 1 - p
        let r = CGRect(x: f.rect.minX * (1 - t), y: f.rect.minY * (1 - t),
                       width: f.rect.width + (size.width - f.rect.width) * t,
                       height: f.rect.height + (size.height - f.rect.height) * t)
        return ZStack(alignment: .topLeading) {
            f.opening ? canvas(f.tiles, f.version) : canvas(model.tiles, model.version)
            (f.opening ? canvas(model.tiles, model.version) : canvas(f.tiles, f.version))
                .scaleEffect(x: r.width / max(size.width, 1), y: r.height / max(size.height, 1), anchor: .topLeading)
                .offset(x: r.minX, y: r.minY)
                .opacity(min(t * 3, 1))
        }
    }

    /// The pane of glass on the selected tile, and a thin outline under the pointer.
    @ViewBuilder private func marks(_ size: CGSize) -> some View {
        if let h = model.hovered, h.node !== model.selected {
            Shapes.rounded(radius(h.rect))
                .strokeBorder(scheme == .dark ? .white : .black, lineWidth: 1.5)
                .frame(width: h.rect.width, height: h.rect.height)
                .offset(x: h.rect.minX, y: h.rect.minY)
                .allowsHitTesting(false)
        }
        if let n = model.selected, let t = model.tile(for: n) {
            // Reaches over the edge, so the neighbors bend in it.
            let r = t.rect.insetBy(dx: -Rim.reach, dy: -Rim.reach)
            Rim(radius: radius(t.rect), dark: scheme == .dark)
                .frame(width: r.width, height: r.height)
                .offset(x: r.minX, y: r.minY)
                .allowsHitTesting(false)
                .animation(reduceMotion ? nil : .smooth(duration: 0.32), value: r)
        }
    }

    private func empty(_ node: Node) -> some View {
        VStack(spacing: 8) {
            Image(systemName: node.unreadable ? "lock.fill" : "folder").font(.largeTitle).foregroundStyle(.secondary)
            Text(node.unreadable ? "macOS blocked access to “\(node.name)”" : "“\(node.name)” takes up no space")
                .font(.headline)
            if node.unreadable {
                Text("Give MacTree Full Disk Access, then scan again.").foregroundStyle(.secondary)
                Button("Open Privacy Settings") {
                    NSWorkspace.shared.open(URL(string:
                        "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!)
                }
            }
        }
    }

    private func resize(_ s: CGSize) {
        model.canvasSize = s
        model.relayout()
    }

    private func radius(_ r: CGRect) -> CGFloat { tileStyle.radius(r) }
}

/// Name, size and actions for the selected tile, on glass next to it.
private struct SelectionTag: View {
    static let size = CGSize(width: 300, height: 52)
    let node: Node
    let model: AppModel
    let theme: Theme
    @Environment(\.colorScheme) private var scheme

    /// Under the tile if there is room, else above it, else inside its bottom edge.
    static func offset(for r: CGRect, in area: CGSize) -> CGSize {
        let gap: CGFloat = 12, edge: CGFloat = 10
        var y = r.maxY + gap
        if y + size.height > area.height - edge { y = r.minY - gap - size.height }
        if y < edge { y = r.maxY - size.height - gap }
        let x = min(max(r.midX - size.width / 2, edge), max(area.width - size.width - edge, edge))
        return CGSize(width: x, height: max(y, edge))
    }

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(node.name).fontWeight(.semibold).lineLimit(1).truncationMode(.middle)
                Text("\(formatBytes(node.size)), \(sharePercent(node.size, of: model.viewRoot?.size ?? 0))")
                    .font(.callout).foregroundStyle(.secondary).monospacedDigit()
            }
            Spacer(minLength: 0)
            if node.isDir {
                Button("Open") { model.open(node) }.help("Open this folder in the treemap")
            }
            Button { model.reveal(node) } label: { Image(systemName: "finder") }
                .help("Show in Finder (⌘R)")
                .accessibilityLabel("Show in Finder")
        }
        .buttonStyle(.bordered)
        .tint(.primary)
        .padding(.leading, 18).padding(.trailing, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Capsule())
        .onTapGesture {}
        .glass(Capsule(), tint: theme.background(dark: scheme == .dark).color.opacity(0.6))
    }
}

struct TilesCanvas: View, Equatable {
    let tiles: [Tile]
    let version: Int
    let theme: Theme
    let style: TileStyle
    let showSizes: Bool
    let dark: Bool
    /// When set, every other kind of file steps back.
    let focus: FileKind?

    static func == (a: TilesCanvas, b: TilesCanvas) -> Bool {
        a.version == b.version && a.theme == b.theme && a.style == b.style
            && a.showSizes == b.showSizes && a.dark == b.dark && a.focus == b.focus
    }

    var body: some View {
        Canvas { ctx, _ in
            let fills = theme.palette.map { $0.color }
            let labels = theme.palette.map { $0.label }
            for t in tiles {
                if t.isLeaf {
                    drawLeaf(t, fills[t.kind.rawValue], labels[t.kind.rawValue], ctx)
                } else {
                    drawFolder(t, ctx)
                }
            }
        }
    }

    private func shape(_ r: CGRect) -> Path {
        let radius = style.radius(r)
        return radius < 1 ? Path(r) : Path(roundedRect: r, cornerRadius: radius, style: .continuous)
    }

    private func drawLeaf(_ t: Tile, _ fill: Color, _ label: Color, _ ctx: GraphicsContext) {
        let gap: CGFloat = style.isRounded && min(t.rect.width, t.rect.height) > 6 ? 1 : 0.5
        let r = t.rect.insetBy(dx: gap, dy: gap)
        guard r.width > 0, r.height > 0 else { return }
        let path = shape(r)
        if let focus = focus, focus != t.kind {
            ctx.fill(path, with: .color(fill.opacity(0.14)))
            return
        }
        ctx.fill(path, with: .color(fill))
        if style == .glass, min(r.width, r.height) > 8 {
            // Lit from above: a soft sheen, and a bright edge that fades down the sides.
            ctx.fill(path, with: .linearGradient(
                Gradient(colors: [.white.opacity(0.20), .clear, .black.opacity(0.07)]),
                startPoint: CGPoint(x: r.midX, y: r.minY), endPoint: CGPoint(x: r.midX, y: r.maxY)))
            ctx.stroke(shape(r.insetBy(dx: 0.5, dy: 0.5)), with: .linearGradient(
                Gradient(colors: [.white.opacity(0.65), .white.opacity(0.08)]),
                startPoint: CGPoint(x: r.midX, y: r.minY), endPoint: CGPoint(x: r.midX, y: r.maxY)), lineWidth: 1)
        }
        if style == .cushion {
            ctx.fill(path, with: .linearGradient(
                Gradient(colors: [.white.opacity(0.28), .clear, .black.opacity(0.22)]),
                startPoint: r.origin, endPoint: CGPoint(x: r.maxX, y: r.maxY)))
        }
        guard r.width > 56, r.height > 20 else { return }
        var c = ctx
        c.clip(to: path)
        c.draw(Text(t.node.name).font(.system(size: 11, weight: .medium)).foregroundColor(label),
               in: CGRect(x: r.minX + 7, y: r.minY + 5, width: r.width - 11, height: 15))
        if showSizes, r.height > 36 {
            c.draw(Text(formatBytes(t.node.size)).font(.system(size: 10)).foregroundColor(label.opacity(0.75)),
                   at: CGPoint(x: r.minX + 7, y: r.minY + 19), anchor: .topLeading)
        }
    }

    private func drawFolder(_ t: Tile, _ ctx: GraphicsContext) {
        let r = t.rect
        let ink: Color = dark ? .white : .black
        // Each level sits a little closer to the viewer.
        ctx.fill(shape(r), with: .color(theme.background(dark: dark).color))
        ctx.fill(shape(r), with: .color(ink.opacity(min(0.05 + 0.03 * Double(t.depth), 0.17))))
        ctx.stroke(shape(r.insetBy(dx: 0.5, dy: 0.5)), with: .color(ink.opacity(0.22)), lineWidth: 1)
        guard Treemap.hasHeader(r) else { return }
        var c = ctx
        c.clip(to: Path(CGRect(x: r.minX, y: r.minY, width: r.width - 4, height: Treemap.headerHeight)))
        let y = r.minY + 3
        let name = c.resolve(Text(t.node.name).font(.system(size: 11, weight: .semibold)).foregroundColor(ink.opacity(0.9)))
        c.draw(name, at: CGPoint(x: r.minX + 8, y: y), anchor: .topLeading)
        guard showSizes else { return }
        let size = c.resolve(Text(formatBytes(t.node.size)).font(.system(size: 10)).foregroundColor(ink.opacity(0.6)))
        let free = r.width - 16 - name.measure(in: r.size).width
        if size.measure(in: r.size).width + 10 < free {
            c.draw(size, at: CGPoint(x: r.maxX - 8, y: y + 0.5), anchor: .topTrailing)
        }
    }
}
