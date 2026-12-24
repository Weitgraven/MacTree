import SwiftUI

enum ViewMode: String, CaseIterable {
    case treemap = "Treemap", split = "Split", list = "List"
}

struct ContentView: View {
    @StateObject private var model = AppModel()
    @AppStorage("viewMode") private var mode = ViewMode.treemap

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            breadcrumb
            ZStack {
                if model.isScanning || model.viewRoot == nil { Color(white: 0.09) }
                if model.isScanning {
                    VStack(spacing: 10) {
                        ProgressView()
                        Text("Scanning \(model.scanningPath)")
                        Text("\(model.scannedItems.formatted()) items")
                            .foregroundStyle(.secondary).monospacedDigit()
                        Button("Cancel") { model.cancelScan() }
                    }
                    .foregroundStyle(.white)
                } else if model.viewRoot == nil {
                    Text("Choose a folder or disk to scan")
                        .font(.title3).foregroundStyle(.secondary)
                } else {
                    results
                }
            }
            Divider()
            statusBar
        }
    }

    @ViewBuilder private var results: some View {
        switch mode {
        case .treemap: treemap
        case .list: list
        case .split:
            VSplitView {
                list.frame(minHeight: 120, idealHeight: 300, maxHeight: .infinity)
                treemap.frame(minHeight: 160, maxHeight: .infinity)
            }
        }
    }

    private var treemap: some View {
        TreemapView(model: model).background(Color(white: 0.09))
    }

    @ViewBuilder private var list: some View {
        if let root = model.scanRoot {
            FileListView(root: root, selected: model.selected,
                         onSelect: { model.select($0) },
                         onOpen: { if mode == .split { model.zoom(to: $0) } })
        }
    }

    private var toolbar: some View {
        HStack(spacing: 8) {
            Button("Scan Folder…") { model.chooseFolder() }
            Button("Scan Home") { model.startScan(FileManager.default.homeDirectoryForCurrentUser) }
            Button("Scan Disk") { model.startScan(URL(fileURLWithPath: "/")) }
            Picker("View", selection: $mode) {
                ForEach(ViewMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            Spacer()
            ForEach(FileColors.categories, id: \.name) { c in
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 2).fill(c.color).frame(width: 10, height: 10)
                    Text(c.name).font(.caption)
                }
            }
            HStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 2).fill(FileColors.other).frame(width: 10, height: 10)
                Text("Other").font(.caption)
            }
        }
        .padding(8)
    }

    private var breadcrumb: some View {
        HStack(spacing: 2) {
            Button { model.zoomUp() } label: { Image(systemName: "arrow.up") }
                .disabled(model.viewRoot?.parent == nil)
            if let root = model.viewRoot {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 2) {
                        ForEach(Array(root.ancestry.enumerated()), id: \.offset) { _, n in
                            Button(n.name) { model.zoom(to: n) }.buttonStyle(.link)
                            if n !== root { Text("›").foregroundStyle(.secondary) }
                        }
                    }
                }
                Text(formatBytes(root.size)).monospacedDigit().foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8).padding(.vertical, 4)
        .frame(height: 28)
    }

    private var statusBar: some View {
        HStack {
            if let node = model.hovered?.node ?? model.selected {
                Text(node.path).lineLimit(1).truncationMode(.middle)
                Text(formatBytes(node.size)).bold().monospacedDigit()
                if let total = model.viewRoot?.size, total > 0 {
                    Text(String(format: "%.1f%%", Double(node.size) / Double(total) * 100))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Reveal in Finder") { model.reveal(node) }
            } else {
                Text("Hover for details · click to select · double-click to zoom into a folder")
                    .foregroundStyle(.secondary)
                Spacer()
            }
        }
        .font(.callout)
        .padding(.horizontal, 8).padding(.vertical, 6)
        .frame(height: 30)
    }
}

struct TreemapView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                TilesCanvas(tiles: model.tiles, version: model.version).equatable()
                if let n = model.selected, let s = model.tile(for: n) { outline(s.rect, .yellow, 2) }
                if let h = model.hovered, h.node !== model.selected { outline(h.rect, .white, 1.5) }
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
            .onAppear { resize(geo.size) }
            .onChange(of: geo.size) { resize($0) }
        }
    }

    private func resize(_ s: CGSize) {
        model.canvasSize = s
        model.relayout()
    }

    private func outline(_ r: CGRect, _ c: Color, _ w: CGFloat) -> some View {
        Rectangle().strokeBorder(c, lineWidth: w)
            .frame(width: r.width, height: r.height)
            .offset(x: r.minX, y: r.minY)
            .allowsHitTesting(false)
    }
}

struct TilesCanvas: View, Equatable {
    let tiles: [Tile]
    let version: Int

    static func == (a: TilesCanvas, b: TilesCanvas) -> Bool { a.version == b.version }

    var body: some View {
        Canvas { ctx, _ in
            for t in tiles {
                let r = t.rect
                if t.isLeaf {
                    let inner = r.insetBy(dx: 0.5, dy: 0.5)
                    guard inner.width > 0, inner.height > 0 else { continue }
                    let path = Path(inner)
                    ctx.fill(path, with: .color(t.color))
                    // Cushion-style shading
                    ctx.fill(path, with: .linearGradient(
                        Gradient(colors: [.white.opacity(0.30), .clear, .black.opacity(0.30)]),
                        startPoint: inner.origin,
                        endPoint: CGPoint(x: inner.maxX, y: inner.maxY)))
                    if inner.width > 56 && inner.height > 16 {
                        var c = ctx
                        c.clip(to: path)
                        c.draw(Text(t.node.name).font(.system(size: 10)).foregroundColor(.white),
                               at: CGPoint(x: inner.minX + 3, y: inner.minY + 2), anchor: .topLeading)
                    }
                } else {
                    ctx.fill(Path(r), with: .color(Color(white: 0.14)))
                    ctx.stroke(Path(r.insetBy(dx: 0.5, dy: 0.5)), with: .color(.white.opacity(0.35)), lineWidth: 1)
                    if r.width > 70 && r.height > 40 {
                        var c = ctx
                        c.clip(to: Path(CGRect(x: r.minX, y: r.minY, width: r.width, height: 14)))
                        c.draw(Text(t.node.name).font(.system(size: 10, weight: .semibold)).foregroundColor(.white),
                               at: CGPoint(x: r.minX + 4, y: r.minY + 1), anchor: .topLeading)
                    }
                }
            }
        }
    }
}
