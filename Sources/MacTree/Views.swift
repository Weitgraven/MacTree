import SwiftUI

enum ViewMode: String, CaseIterable {
    case treemap = "Treemap", split = "Split", list = "List"

    var icon: String {
        switch self {
        case .treemap: return "square.grid.3x3.square"
        case .split: return "rectangle.split.1x2"
        case .list: return "list.bullet.indent"
        }
    }
    var shortcut: KeyEquivalent {
        switch self {
        case .treemap: return "1"
        case .split: return "2"
        case .list: return "3"
        }
    }
}

struct ContentView: View {
    @StateObject private var model = AppModel()
    @AppStorage("viewMode") private var mode = ViewMode.treemap
    @AppStorage("theme") private var theme = Theme.classic
    @AppStorage("appearance") private var appearance = Appearance.system

    var body: some View {
        VStack(spacing: 0) {
            if model.isScanning {
                progress
            } else if model.viewRoot == nil {
                WelcomeView(theme: theme, model: model)
            } else {
                breadcrumb
                Divider()
                results
                Divider()
                legend
                statusBar
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(shortcuts)
        .toolbar { toolbar }
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first(where: { $0.hasDirectoryPath }) else { return false }
            model.startScan(url)
            return true
        }
        .onAppear {
            appearance.apply()
            // `open MacTree.app --args -scan <folder>` starts with a scan.
            if model.scanRoot == nil, !model.isScanning, let path = UserDefaults.standard.string(forKey: "scan") {
                model.startScan(URL(fileURLWithPath: (path as NSString).expandingTildeInPath))
            }
        }
        .onChange(of: appearance) { $0.apply() }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            Button { model.zoomUp() } label: { Label("Enclosing Folder", systemImage: "arrow.up") }
                .keyboardShortcut(.upArrow, modifiers: .command)
                .disabled(model.viewRoot?.parent == nil)
                .help("Go to the enclosing folder (⌘↑)")
        }
        ToolbarItem(placement: .principal) {
            Picker("View", selection: $mode) {
                ForEach(ViewMode.allCases, id: \.self) { Label($0.rawValue, systemImage: $0.icon).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelStyle(.titleAndIcon)
        }
        ToolbarItemGroup(placement: .primaryAction) {
            Menu {
                Button("Folder…") { model.chooseFolder() }
                Button("Home Folder") { model.scanHome() }
                Button("Entire Disk") { model.scanDisk() }
            } label: { Label("Scan", systemImage: "internaldrive").labelStyle(.titleAndIcon) }
                .help("Scan a folder or disk")
            Button { model.showStyle.toggle() } label: { Label("Style", systemImage: "paintpalette").labelStyle(.titleAndIcon) }
                .help("Colors, tiles and appearance")
                .popover(isPresented: $model.showStyle, arrowEdge: .bottom) { StylePanel() }
        }
    }

    /// Keyboard shortcuts for controls that can't carry their own.
    private var shortcuts: some View {
        ZStack {
            ForEach(ViewMode.allCases, id: \.self) { m in
                Button(m.rawValue) { mode = m }.keyboardShortcut(m.shortcut, modifiers: .command)
            }
            Button("Scan Folder") { model.chooseFolder() }.keyboardShortcut("o", modifiers: .command)
        }
        .opacity(0)
        .accessibilityHidden(true)
    }

    private var progress: some View {
        VStack(spacing: 10) {
            ProgressView()
            Text("Scanning \(model.scanningPath)").lineLimit(1).truncationMode(.middle)
            Text("\(model.scannedItems.formatted()) items").foregroundStyle(.secondary).monospacedDigit()
            Button("Cancel") { model.cancelScan() }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder private var results: some View {
        switch mode {
        case .treemap: TreemapView(model: model)
        case .list: list
        case .split:
            VSplitView {
                list.frame(minHeight: 120, idealHeight: 300, maxHeight: .infinity)
                TreemapView(model: model).frame(minHeight: 160, maxHeight: .infinity)
            }
        }
    }

    @ViewBuilder private var list: some View {
        if let root = model.scanRoot {
            FileListView(root: root, selected: model.selected, theme: theme,
                         onSelect: { model.select($0) },
                         onOpen: { model.zoom(to: $0) })
        }
    }

    private var breadcrumb: some View {
        HStack(spacing: 8) {
            if let root = model.viewRoot {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(Array(root.ancestry.enumerated()), id: \.offset) { _, n in
                            Button { model.zoom(to: n) } label: {
                                Text(n.name)
                                    .fontWeight(n === root ? .semibold : .regular)
                                    .foregroundStyle(n === root ? .primary : .secondary)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if n !== root {
                                Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.tertiary)
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
                Text("\(root.items.formatted()) items").foregroundStyle(.secondary)
                Text(formatBytes(root.size)).fontWeight(.semibold)
            }
        }
        .monospacedDigit()
        .padding(.horizontal, 12)
        .frame(height: 32)
    }

    private var legend: some View {
        HStack(spacing: 14) {
            ForEach(FileKind.legend, id: \.self) { k in
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 3).fill(theme.color(k).color).frame(width: 11, height: 11)
                    Text(k.title).font(.caption).fixedSize()
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
    }

    private var statusBar: some View {
        HStack {
            if let node = model.hovered?.node ?? model.selected {
                Text(node.path).lineLimit(1).truncationMode(.middle)
                Text(formatBytes(node.size)).bold().monospacedDigit()
                if let total = model.viewRoot?.size, total > 0, node.size <= total {
                    Text(String(format: "%.1f%%", Double(node.size) / Double(total) * 100))
                        .foregroundStyle(.secondary).monospacedDigit()
                }
                Spacer()
                Button("Reveal in Finder") { model.reveal(node) }.controlSize(.small)
            } else {
                Text("Hover for details, click to select, double-click to open a folder")
                    .foregroundStyle(.secondary)
                Spacer()
            }
        }
        .font(.callout)
        .padding(.horizontal, 12)
        .frame(height: 32)
    }
}

/// Shown until something is scanned.
struct WelcomeView: View {
    let theme: Theme
    let model: AppModel

    var body: some View {
        VStack(spacing: 28) {
            VStack(spacing: 8) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 112, height: 112)
                Text("See what fills your disk").font(.largeTitle.bold())
                Text("Choose what to scan, or drop a folder here.").foregroundStyle(.secondary)
            }
            HStack(spacing: 14) {
                card("Folder", "Pick any folder", "folder.fill", .documents) { model.chooseFolder() }
                card("Home", "Everything in your account", "house.fill", .images) { model.scanHome() }
                card("Disk", "The whole startup disk", "internaldrive.fill", .code) { model.scanDisk() }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func card(_ title: String, _ detail: String, _ icon: String, _ kind: FileKind,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                Image(systemName: icon).font(.title2).foregroundStyle(theme.color(kind).color)
                    .frame(height: 28)
                Text(title).font(.headline)
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
            .frame(width: 180, alignment: .leading)
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 12).fill(.quaternary.opacity(0.5)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct TreemapView: View {
    @ObservedObject var model: AppModel
    @AppStorage("theme") private var theme = Theme.classic
    @AppStorage("tileStyle") private var tileStyle = TileStyle.cushion
    @AppStorage("showSizes") private var showSizes = true
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                TilesCanvas(tiles: model.tiles, version: model.version, theme: theme, style: tileStyle,
                            showSizes: showSizes, dark: scheme == .dark).equatable()
                if let n = model.selected, let s = model.tile(for: n) {
                    outline(s.rect, .black.opacity(0.6), 4)
                    outline(s.rect, .yellow, 2.5)
                }
                if let h = model.hovered, h.node !== model.selected {
                    outline(h.rect, scheme == .dark ? .white : .black, 1.5)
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
            .overlay { if let root = model.viewRoot, root.size == 0 { empty(root) } }
            .onAppear { resize(geo.size) }
            .onChange(of: geo.size) { resize($0) }
        }
        .background(theme.background(dark: scheme == .dark).color)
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

    private func outline(_ r: CGRect, _ c: Color, _ w: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: tileStyle == .rounded ? min(5, r.width / 4, r.height / 4) : 0)
            .strokeBorder(c, lineWidth: w)
            .frame(width: r.width, height: r.height)
            .offset(x: r.minX, y: r.minY)
            .allowsHitTesting(false)
    }
}

struct TilesCanvas: View, Equatable {
    let tiles: [Tile]
    let version: Int
    let theme: Theme
    let style: TileStyle
    let showSizes: Bool
    let dark: Bool

    static func == (a: TilesCanvas, b: TilesCanvas) -> Bool {
        a.version == b.version && a.theme == b.theme && a.style == b.style
            && a.showSizes == b.showSizes && a.dark == b.dark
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
        guard style == .rounded else { return Path(r) }
        return Path(roundedRect: r, cornerRadius: min(5, r.width / 4, r.height / 4))
    }

    private func drawLeaf(_ t: Tile, _ fill: Color, _ label: Color, _ ctx: GraphicsContext) {
        let gap: CGFloat = style == .rounded && min(t.rect.width, t.rect.height) > 6 ? 1 : 0.5
        let r = t.rect.insetBy(dx: gap, dy: gap)
        guard r.width > 0, r.height > 0 else { return }
        let path = shape(r)
        ctx.fill(path, with: .color(fill))
        if style == .cushion {
            ctx.fill(path, with: .linearGradient(
                Gradient(colors: [.white.opacity(0.28), .clear, .black.opacity(0.22)]),
                startPoint: r.origin, endPoint: CGPoint(x: r.maxX, y: r.maxY)))
        }
        guard r.width > 56, r.height > 16 else { return }
        var c = ctx
        c.clip(to: path)
        c.draw(Text(t.node.name).font(.system(size: 11, weight: .medium)).foregroundColor(label),
               at: CGPoint(x: r.minX + 5, y: r.minY + 3), anchor: .topLeading)
        if showSizes, r.height > 34 {
            c.draw(Text(formatBytes(t.node.size)).font(.system(size: 10)).foregroundColor(label.opacity(0.75)),
                   at: CGPoint(x: r.minX + 5, y: r.minY + 17), anchor: .topLeading)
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
        let y = r.minY + 2
        let name = c.resolve(Text(t.node.name).font(.system(size: 11, weight: .semibold)).foregroundColor(ink.opacity(0.9)))
        c.draw(name, at: CGPoint(x: r.minX + 6, y: y), anchor: .topLeading)
        guard showSizes else { return }
        let size = c.resolve(Text(formatBytes(t.node.size)).font(.system(size: 10)).foregroundColor(ink.opacity(0.6)))
        let free = r.width - 12 - name.measure(in: r.size).width
        if size.measure(in: r.size).width + 10 < free {
            c.draw(size, at: CGPoint(x: r.maxX - 6, y: y + 0.5), anchor: .topTrailing)
        }
    }
}
