import SwiftUI
import AppKit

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

    var canvasSize: CGSize = .zero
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
        version += 1
        hovered = nil
    }

    func zoom(to node: Node) {
        guard node.isDir else { return }
        viewRoot = node
        relayout()
    }

    func zoomUp() {
        if let p = viewRoot?.parent { zoom(to: p) }
    }

    func tile(at p: CGPoint) -> Tile? {
        guard let i = tiles.lastIndex(where: { $0.rect.contains(p) }) else { return nil }
        return tiles[i]
    }

    func hover(at p: CGPoint) { hovered = tile(at: p) }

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
