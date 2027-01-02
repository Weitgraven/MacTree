import SwiftUI

/// The glass strip under the results: what the folder is made of, and where you are.
struct Dock: View {
    @ObservedObject var model: AppModel
    let theme: Theme
    /// The list shows every file, so picking a kind has nothing to act on there.
    let canFocus: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            proportions
            kinds
            path
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .glass(Shapes.rounded(Shapes.tray))
        .padding([.horizontal, .bottom], Shapes.inset)
    }

    private var total: Int64 { max(model.kindSizes.reduce(0, +), 1) }

    private var proportions: some View {
        GeometryReader { geo in
            let shown = FileKind.legend.filter { share($0) > 0.002 }
            let width = max(geo.size.width - CGFloat(max(shown.count - 1, 0)) * 2, 0)
            HStack(spacing: 2) {
                ForEach(shown, id: \.self) { k in
                    Rectangle().fill(theme.color(k).color).opacity(dimmed(k) ? 0.2 : 1)
                        .frame(width: width * share(k))
                }
            }
            .animation(.smooth(duration: 0.35), value: model.kindSizes)
        }
        .frame(height: 8)
        .background(.primary.opacity(0.08))
        .clipShape(Capsule())
        .accessibilityHidden(true)
    }

    private func size(_ k: FileKind) -> Int64 {
        model.kindSizes.isEmpty ? 0 : model.kindSizes[k.rawValue]
    }
    private func share(_ k: FileKind) -> Double { Double(size(k)) / Double(total) }
    private func dimmed(_ k: FileKind) -> Bool { canFocus && model.focus != nil && model.focus != k }

    private var kinds: some View {
        ViewThatFits(in: .horizontal) {
            kindRow(sizes: true)
            kindRow(sizes: false)
            // Narrower than all the names: scroll instead of pushing the window's edges out.
            ScrollView(.horizontal, showsIndicators: false) { kindRow(sizes: false).padding(.horizontal, 7) }
                .padding(.horizontal, -7)
        }
    }

    private func kindRow(sizes: Bool) -> some View {
        HStack(spacing: 2) {
            ForEach(FileKind.legend, id: \.self) { k in
                KindButton(kind: k, color: theme.color(k).color, size: sizes && size(k) > 0 ? size(k) : nil,
                           absent: !model.kindSizes.isEmpty && size(k) == 0,
                           on: canFocus && model.focus == k, dimmed: dimmed(k)) { model.toggleFocus(k) }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, -7)
        .allowsHitTesting(canFocus)
    }

    /// The folder being shown, then the way down to whatever is under the pointer.
    private var path: some View {
        HStack(spacing: 10) {
            if let root = model.viewRoot {
                let target = model.hovered?.node ?? model.selected
                let inside = target.map { $0.ancestry.contains { $0 === root } } ?? false
                let node = target ?? root
                let crumbs = (inside ? node : root).ancestry
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(Array(crumbs.enumerated()), id: \.offset) { i, n in
                            if i > 0 {
                                Image(systemName: "chevron.compact.right").font(.caption).foregroundStyle(.tertiary)
                            }
                            Button { model.open(n) } label: {
                                Text(n.name)
                                    .fontWeight(n === root ? .semibold : .regular)
                                    .foregroundStyle(n === root || n === node ? .primary : .secondary)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                Text(formatBytes(node.size)).fontWeight(.semibold).fixedSize()
                if inside, node !== root, root.size > 0 {
                    Text(sharePercent(node.size, of: root.size)).foregroundStyle(.secondary).fixedSize()
                }
                Button { model.reveal(model.selected ?? root) } label: {
                    Label("Show in Finder", systemImage: "finder").labelStyle(.iconOnly)
                        .foregroundStyle(.primary)
                }
                .buttonStyle(.borderless)
                .keyboardShortcut("r", modifiers: .command)
                .help("Show “\((model.selected ?? root).name)” in Finder (⌘R)")
            }
        }
        .font(.callout)
        .monospacedDigit()
        .frame(height: 20)
    }
}

private struct KindButton: View {
    let kind: FileKind
    let color: Color
    let size: Int64?
    /// Nothing of this kind in the folder.
    let absent: Bool
    let on: Bool
    let dimmed: Bool
    let action: () -> Void
    @StateObject private var hover = Hover()

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Shapes.rounded(3).fill(color).frame(width: 11, height: 11)
                Text(kind.title)
                if let size = size {
                    Text(formatBytes(size)).foregroundStyle(.secondary).monospacedDigit()
                }
            }
            .font(.caption)
            .fixedSize()
            .opacity(absent ? 0.4 : dimmed ? 0.5 : 1)
            .padding(.horizontal, 7).padding(.vertical, 4)
            .background(Capsule().fill(.primary.opacity(on ? 0.14 : hover.on ? 0.07 : 0)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(absent && !on)
        .onHover { hover.on = $0 && !absent }
        .help(on ? "Show every kind of file again" : "Highlight \(kind.title) in the treemap")
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

func sharePercent(_ part: Int64, of whole: Int64) -> String {
    whole > 0 ? String(format: "%.1f%%", Double(part) / Double(whole) * 100) : ""
}
