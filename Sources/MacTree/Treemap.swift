import SwiftUI

struct Tile: Identifiable {
    let id: Int
    let node: Node
    let rect: CGRect
    let isLeaf: Bool
    let color: Color
}

enum FileColors {
    static let categories: [(name: String, color: Color, exts: Set<String>)] = [
        ("Images", Color(red: 0.93, green: 0.49, blue: 0.20),
         ["jpg", "jpeg", "png", "gif", "heic", "tiff", "bmp", "webp", "raw", "psd", "svg", "icns", "cr2", "nef"]),
        ("Video", Color(red: 0.80, green: 0.25, blue: 0.30),
         ["mov", "mp4", "m4v", "avi", "mkv", "wmv", "webm", "mpg", "mpeg"]),
        ("Audio", Color(red: 0.68, green: 0.35, blue: 0.82),
         ["mp3", "m4a", "wav", "aac", "flac", "aiff", "ogg", "caf"]),
        ("Archives & Disk Images", Color(red: 0.90, green: 0.75, blue: 0.20),
         ["zip", "gz", "tar", "tgz", "bz2", "xz", "7z", "rar", "dmg", "iso", "pkg", "xip"]),
        ("Documents", Color(red: 0.25, green: 0.60, blue: 0.90),
         ["pdf", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "pages", "numbers", "key", "txt", "rtf", "md", "csv"]),
        ("Code & Dev", Color(red: 0.28, green: 0.72, blue: 0.45),
         ["swift", "m", "h", "c", "cpp", "js", "ts", "py", "rb", "go", "rs", "java", "json", "xml", "html", "css",
          "o", "a", "dylib", "class", "jar", "node", "pyc", "log", "db", "sqlite"]),
        ("Apps & Binaries", Color(red: 0.20, green: 0.72, blue: 0.75),
         ["app", "exe", "framework", "bin", "so", "kext", "plist", "car", "nib"]),
    ]
    static let other = Color(red: 0.55, green: 0.58, blue: 0.62)
    static let folder = Color(red: 0.36, green: 0.42, blue: 0.52)

    static func color(for node: Node) -> Color {
        if node.isDir { return folder }
        let ext = (node.name as NSString).pathExtension.lowercased()
        for c in categories where c.exts.contains(ext) { return c.color }
        return other
    }
}

enum Treemap {
    static func layout(root: Node, in size: CGSize) -> [Tile] {
        var out: [Tile] = []
        out.reserveCapacity(4096)
        place(root, CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1), &out)
        return out
    }

    private static func place(_ node: Node, _ rect: CGRect, _ out: inout [Tile]) {
        for (child, r) in squarify(node.children, rect) {
            if child.isDir && !child.children.isEmpty && r.width > 24 && r.height > 24 {
                out.append(Tile(id: out.count, node: child, rect: r, isLeaf: false, color: .clear))
                let header: CGFloat = (r.width > 70 && r.height > 40) ? 14 : 2
                let inner = CGRect(x: r.minX + 2, y: r.minY + header,
                                   width: r.width - 4, height: r.height - header - 2)
                if inner.width > 4 && inner.height > 4 { place(child, inner, &out) }
            } else {
                out.append(Tile(id: out.count, node: child, rect: r, isLeaf: true,
                                color: FileColors.color(for: child)))
            }
        }
    }

    /// Squarified treemap (Bruls, Huizing, van Wijk). `nodes` must be sorted by size, descending.
    static func squarify(_ nodes: [Node], _ rect: CGRect) -> [(Node, CGRect)] {
        let items = nodes.filter { $0.size > 0 }
        let total = items.reduce(0.0) { $0 + Double($1.size) }
        guard total > 0, rect.width > 0, rect.height > 0 else { return [] }
        let scale = Double(rect.width * rect.height) / total

        var result: [(Node, CGRect)] = []
        var r = rect
        var i = 0
        while i < items.count {
            let w = Double(min(r.width, r.height))
            if w < 1 { break }
            let maxA = Double(items[i].size) * scale
            if maxA < 1.0 { break }          // everything left is sub-pixel

            var j = i
            var sum = 0.0
            var best = Double.infinity
            while j < items.count {
                let a = Double(items[j].size) * scale
                let s = sum + a
                let worst = max(w * w * maxA / (s * s), s * s / (w * w * a))
                if j > i && worst > best { break }
                best = worst; sum = s; j += 1
            }

            if r.width >= r.height {
                let colW = CGFloat(sum) / r.height
                var y = r.minY
                for k in i..<j {
                    let h = CGFloat(Double(items[k].size) * scale) / colW
                    result.append((items[k], CGRect(x: r.minX, y: y, width: colW, height: h)))
                    y += h
                }
                r = CGRect(x: r.minX + colW, y: r.minY, width: r.width - colW, height: r.height)
            } else {
                let rowH = CGFloat(sum) / r.width
                var x = r.minX
                for k in i..<j {
                    let wd = CGFloat(Double(items[k].size) * scale) / rowH
                    result.append((items[k], CGRect(x: x, y: r.minY, width: wd, height: rowH)))
                    x += wd
                }
                r = CGRect(x: r.minX, y: r.minY + rowH, width: r.width, height: r.height - rowH)
            }
            i = j
        }
        return result
    }
}
