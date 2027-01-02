import SwiftUI

struct Tile: Identifiable {
    let id: Int
    let node: Node
    let rect: CGRect
    let isLeaf: Bool
    let kind: FileKind
    /// Folders between this tile and the one being shown.
    let depth: Int
}

enum Treemap {
    static let headerHeight: CGFloat = 19
    /// Folders this large get a title bar with their name.
    static func hasHeader(_ r: CGRect) -> Bool { r.width > 70 && r.height > 40 }

    static func layout(root: Node, in size: CGSize) -> [Tile] {
        var out: [Tile] = []
        out.reserveCapacity(4096)
        place(root, CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1), 0, &out)
        return out
    }

    private static func place(_ node: Node, _ rect: CGRect, _ depth: Int, _ out: inout [Tile]) {
        for (child, r) in squarify(node.children, rect) {
            if child.isDir && !child.children.isEmpty && r.width > 24 && r.height > 24 {
                out.append(Tile(id: out.count, node: child, rect: r, isLeaf: false, kind: .folder, depth: depth))
                let header: CGFloat = hasHeader(r) ? headerHeight : 3
                let inner = CGRect(x: r.minX + 3, y: r.minY + header,
                                   width: r.width - 6, height: r.height - header - 3)
                if inner.width > 4 && inner.height > 4 { place(child, inner, depth + 1, &out) }
            } else {
                out.append(Tile(id: out.count, node: child, rect: r, isLeaf: true,
                                kind: FileKind(of: child), depth: depth))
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
