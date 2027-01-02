import SwiftUI
import AppKit

/// One zoom in progress: the tiles being left, and the folder's place among its neighbors.
struct Flight {
    static let duration = 0.38
    let tiles: [Tile]
    let version: Int
    let rect: CGRect
    let opening: Bool
    let start = Date()

    /// 0 to 1, fast at first and settling gently.
    func progress(at now: Date) -> Double {
        let t = min(max(now.timeIntervalSince(start) / Self.duration, 0), 1)
        return 1 - pow(1 - t, 3)
    }
}

@MainActor
final class AppModel: ObservableObject {
    @Published var scanRoot: Node?
    @Published var viewRoot: Node?
    @Published var tiles: [Tile] = []
    @Published var version = 0
    @Published var hovered: Tile?
    @Published var selected: Node?
    @Published var isScanning = false
    @Published var scannedItems = 0
    @Published var scanningPath = ""
    /// Here rather than in `@State`, which needs full Xcode to compile with recent SDKs.
    @Published var showStyle = false
    @Published var dropping = false
    @Published var flight: Flight?
    /// The kind of file picked out in the treemap.
    @Published var focus: FileKind?
    /// Bytes per `FileKind` inside `viewRoot`. Empty until counted.
    @Published var kindSizes: [Int64] = []
    private var counting: Task<Void, Never>?

    /// A likely size until the treemap reports its own; the list can be open first.
    var canvasSize = CGSize(width: 1260, height: 660)
    /// The file tiles as fractions of the canvas, for the light behind the window.
    private(set) var ambient: [Ambient.Block] = []
    private var scanner: DiskScanner?

    func chooseFolder() {
        let p = NSOpenPanel()
        p.canChooseDirectories = true
        p.canChooseFiles = false
        p.prompt = "Scan"
        if p.runModal() == .OK, let u = p.url { startScan(u) }
    }

    func scanHome() { startScan(FileManager.default.homeDirectoryForCurrentUser) }
    func scanDisk() { startScan(URL(fileURLWithPath: "/")) }

    func startScan(_ url: URL) {
        scanner?.cancel()
        let s = DiskScanner()
        scanner = s
        isScanning = true
        scannedItems = 0
        scanRoot = nil; viewRoot = nil; tiles = []; hovered = nil; selected = nil
        flight = nil; focus = nil; kindSizes = []; counting?.cancel()
        scanningPath = url.path

        Task.detached(priority: .userInitiated) { [weak self] in
            let root = s.scan(url)
            await MainActor.run {
                guard let self = self, self.scanner === s else { return }
                self.scanRoot = root
                self.viewRoot = root
                self.isScanning = false
                self.scannedItems = s.itemCount
                self.relayout()
                self.countKinds()
            }
        }
        Task { [weak self] in
            while true {
                guard let self = self, self.isScanning, self.scanner === s else { return }
                self.scannedItems = s.itemCount
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
        }
    }

    func cancelScan() { scanner?.cancel() }

    func relayout() {
        guard let root = viewRoot, canvasSize.width > 1, canvasSize.height > 1 else { return }
        tiles = Treemap.layout(root: root, in: canvasSize)
        let w = canvasSize.width, h = canvasSize.height
        ambient = tiles.filter { $0.isLeaf && $0.rect.width * $0.rect.height > 100 }.map {
            .init(rect: CGRect(x: $0.rect.minX / w, y: $0.rect.minY / h,
                               width: $0.rect.width / w, height: $0.rect.height / h), kind: $0.kind)
        }
        version += 1
        hovered = nil
    }

    func zoom(to node: Node) {
        guard node.isDir else { return }
        let left = viewRoot, before = tiles, beforeVersion = version
        viewRoot = node
        relayout()
        countKinds()

        flight = nil
        guard left !== node, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        if let t = before.first(where: { $0.node === node }) {
            fly(Flight(tiles: before, version: beforeVersion, rect: t.rect, opening: true))
        } else if let left = left, left.ancestry.contains(where: { $0 === node }), let t = tile(for: left) {
            fly(Flight(tiles: before, version: beforeVersion, rect: t.rect, opening: false))
        }
    }

    private func fly(_ f: Flight) {
        flight = f
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(Flight.duration * 1_000_000_000))
            if self?.flight?.start == f.start { self?.flight = nil }
        }
    }

    /// Opens a folder, or the folder a file is in with the file selected.
    func open(_ node: Node) {
        if node.isDir {
            if node !== viewRoot { selected = nil; zoom(to: node) }
        } else {
            select(node)
        }
    }

    func toggleFocus(_ kind: FileKind) { focus = focus == kind ? nil : kind }

    /// Walks every file below `viewRoot`, so it runs off the main thread.
    private func countKinds() {
        counting?.cancel()
        guard let root = viewRoot else { return }
        counting = Task { [weak self] in
            let work = Task.detached(priority: .userInitiated) { FileKind.sizes(in: root) }
            let sizes = await withTaskCancellationHandler { await work.value } onCancel: { work.cancel() }
            if let sizes = sizes, !Task.isCancelled { self?.kindSizes = sizes }
        }
    }

    func zoomUp() {
        if let p = viewRoot?.parent { zoom(to: p) }
    }

    func tile(at p: CGPoint) -> Tile? {
        guard let i = tiles.lastIndex(where: { $0.rect.contains(p) }) else { return nil }
        return tiles[i]
    }

    func hover(at p: CGPoint) {
        let t = tile(at: p)
        if t?.node !== hovered?.node { hovered = t }
    }

    func click(at p: CGPoint) { selected = tile(at: p)?.node }

    /// The tile showing `node`, or the closest enclosing folder that is large enough to draw.
    func tile(for node: Node) -> Tile? {
        var n: Node? = node
        while let c = n {
            if let t = tiles.first(where: { $0.node === c }) { return t }
            n = c.parent
        }
        return nil
    }

    /// Selects `node` from the list and brings the treemap to it: a folder opens,
    /// a file outside the current view opens the folder it is in.
    func select(_ node: Node) {
        selected = node
        if node.isDir {
            if node !== viewRoot { zoom(to: node) }
        } else if let v = viewRoot, !node.ancestry.contains(where: { $0 === v }), let folder = node.parent {
            zoom(to: folder)
        }
    }

    /// On a folder (its title bar, border, or solid block) opens that folder. On a file, goes one
    /// level down: files fill their folders, so opening the file's own folder would skip the
    /// folder the user sees around it.
    func doubleClick(at p: CGPoint) {
        guard let node = tile(at: p)?.node, let v = viewRoot else { return }
        var target = node
        if !node.isDir {
            while let parent = target.parent, parent !== v { target = parent }
        }
        guard target.isDir else { return }
        selected = target
        zoom(to: target)
    }

    func reveal(_ node: Node) {
        NSWorkspace.shared.activateFileViewerSelecting([node.url])
    }
}

func formatBytes(_ b: Int64) -> String {
    ByteCountFormatter.string(fromByteCount: b, countStyle: .file)
}
