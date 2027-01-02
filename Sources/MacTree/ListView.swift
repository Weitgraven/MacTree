import SwiftUI
import AppKit

/// WizTree-style folder tree. NSOutlineView only builds the rows on screen,
/// so it stays fast with millions of files.
struct FileListView: NSViewRepresentable {
    let root: Node
    let selected: Node?
    let theme: Theme
    let onSelect: (Node) -> Void
    let onOpen: (Node) -> Void

    fileprivate enum Column: String, CaseIterable {
        case name, percent, size, items, modified

        var title: String {
            switch self {
            case .name: return "Name"
            case .percent: return "% of Parent"
            case .size: return "Size"
            case .items: return "Items"
            case .modified: return "Modified"
            }
        }
        var width: CGFloat {
            switch self {
            case .name: return 360
            case .percent: return 140
            case .size: return 90
            case .items: return 80
            case .modified: return 140
            }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSScrollView {
        let c = context.coordinator
        let outline = NSOutlineView()
        for column in Column.allCases {
            let col = NSTableColumn(identifier: .init(column.rawValue))
            col.title = column.title
            col.width = column.width
            col.minWidth = 44
            col.sortDescriptorPrototype = NSSortDescriptor(key: column.rawValue, ascending: column == .name)
            outline.addTableColumn(col)
            if column == .name { outline.outlineTableColumn = col } else { col.resizingMask = .userResizingMask }
        }
        outline.rowHeight = 26
        outline.style = .inset
        outline.intercellSpacing = NSSize(width: 8, height: 0)
        outline.indentationPerLevel = 12
        outline.backgroundColor = .clear
        outline.columnAutoresizingStyle = .firstColumnOnlyAutoresizingStyle
        outline.dataSource = c
        outline.delegate = c
        outline.target = c
        outline.action = #selector(Coordinator.clicked)
        outline.doubleAction = #selector(Coordinator.doubleClicked)
        c.outline = outline

        let scroll = NSScrollView()
        scroll.documentView = outline
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        c.watchWidth(of: scroll)
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        let c = context.coordinator
        c.onSelect = onSelect
        c.onOpen = onOpen
        if c.theme != theme { c.theme = theme; c.redrawRows() }
        if c.root !== root { c.show(root) }
        if c.selected !== selected { c.reveal(selected) }
    }

    final class Coordinator: NSObject, NSOutlineViewDataSource, NSOutlineViewDelegate {
        weak var outline: NSOutlineView?
        var root: Node?
        var selected: Node?
        var theme = Theme.classic
        var onSelect: (Node) -> Void = { _ in }
        var onOpen: (Node) -> Void = { _ in }

        private var order: (column: Column, ascending: Bool) = (.size, false)
        private var sorted: [ObjectIdentifier: [Node]] = [:]
        private var syncing = false

        private let dates: DateFormatter = {
            let f = DateFormatter()
            f.dateStyle = .medium
            f.timeStyle = .short
            return f
        }()

        /// In the sidebar there is room for name, share and size; wider lists show every column.
        func watchWidth(of scroll: NSScrollView) {
            scroll.postsFrameChangedNotifications = true
            NotificationCenter.default.addObserver(self, selector: #selector(widthChanged),
                                                   name: NSView.frameDidChangeNotification, object: scroll)
        }

        @objc private func widthChanged(_ note: Notification) {
            guard let width = (note.object as? NSView)?.frame.width, width > 0, let outline = outline else { return }
            let narrow = width < 620
            guard narrow != compact else { return }
            compact = narrow
            for col in outline.tableColumns {
                guard let column = Column(rawValue: col.identifier.rawValue) else { continue }
                col.isHidden = narrow && (column == .items || column == .modified)
                if column == .percent {
                    col.title = narrow ? "Share" : column.title
                    col.width = narrow ? 48 : column.width
                }
                if column == .size { col.width = narrow ? 74 : column.width }
            }
            outline.sizeToFit()
            redrawRows()
        }
        private var compact: Bool?

        func show(_ node: Node) {
            root = node
            selected = nil
            sorted = [:]
            syncing = true
            outline?.reloadData()
            outline?.expandItem(node)
            syncing = false
            // The table has no height yet on first show; scroll to the top once it is laid out.
            DispatchQueue.main.async { [weak self] in
                if self?.selected == nil { self?.outline?.scrollRowToVisible(0) }
            }
        }

        /// Opens the folders above `node`, selects its row and scrolls to it.
        func reveal(_ node: Node?) {
            selected = node
            guard let outline = outline else { return }
            syncing = true
            defer { syncing = false }
            guard let node = node else { outline.deselectAll(nil); return }
            for parent in node.ancestry.dropLast() { outline.expandItem(parent) }
            let row = outline.row(forItem: node)
            guard row >= 0 else { return }
            outline.selectRowIndexes([row], byExtendingSelection: false)
            outline.scrollRowToVisible(row)
        }

        func redrawRows() {
            guard let outline = outline, outline.numberOfRows > 0 else { return }
            outline.reloadData(forRowIndexes: IndexSet(0..<outline.numberOfRows),
                               columnIndexes: IndexSet(0..<outline.numberOfColumns))
        }

        /// Clicking the row that is already selected changes no selection, but should still
        /// bring the treemap back to it.
        @objc func clicked() {
            guard let outline = outline, outline.clickedRow >= 0,
                  let node = outline.item(atRow: outline.clickedRow) as? Node else { return }
            onSelect(node)
        }

        @objc func doubleClicked() {
            guard let outline = outline, outline.clickedRow >= 0,
                  let node = outline.item(atRow: outline.clickedRow) as? Node, node.isDir else { return }
            if outline.isItemExpanded(node) { outline.collapseItem(node) } else { outline.expandItem(node) }
            onOpen(node)
        }

        private func children(of node: Node) -> [Node] {
            // The scanner already sorts by size, largest first.
            if order.column == .size && !order.ascending || order.column == .percent && !order.ascending {
                return node.children
            }
            let key = ObjectIdentifier(node)
            if let cached = sorted[key] { return cached }
            let ascending = order.ascending
            func by<T: Comparable>(_ value: (Node) -> T) -> [Node] {
                node.children.sorted { ascending ? value($0) < value($1) : value($0) > value($1) }
            }
            let result: [Node]
            switch order.column {
            case .name:
                let direction: ComparisonResult = ascending ? .orderedAscending : .orderedDescending
                result = node.children.sorted { $0.name.localizedStandardCompare($1.name) == direction }
            case .size, .percent: result = by { $0.size }
            case .items: result = by { $0.items }
            case .modified: result = by { $0.modified }
            }
            sorted[key] = result
            return result
        }

        func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
            guard let node = item as? Node else { return root == nil ? 0 : 1 }
            return node.children.count
        }

        func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
            guard let node = item as? Node else { return root! }
            return children(of: node)[index]
        }

        func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
            !((item as? Node)?.children.isEmpty ?? true)
        }

        func outlineView(_ outlineView: NSOutlineView, sortDescriptorsDidChange old: [NSSortDescriptor]) {
            guard let d = outlineView.sortDescriptors.first, let key = d.key,
                  let column = Column(rawValue: key) else { return }
            order = (column, d.ascending)
            sorted = [:]
            syncing = true
            outlineView.reloadData()
            syncing = false
            reveal(selected)
        }

        func outlineViewSelectionDidChange(_ notification: Notification) {
            guard !syncing, let outline = outline, outline.selectedRow >= 0,
                  let node = outline.item(atRow: outline.selectedRow) as? Node else { return }
            selected = node
            onSelect(node)
        }

        func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
            guard let node = item as? Node, let id = tableColumn?.identifier,
                  let column = Column(rawValue: id.rawValue) else { return nil }
            let cell = outlineView.makeView(withIdentifier: id, owner: self) as? Cell
                ?? Cell(column: column)
            switch column {
            case .name:
                cell.text.stringValue = node === root && compact != true ? node.path : node.name
                cell.toolTip = node === root ? node.path : node.name
                cell.icon.image = NSImage(systemSymbolName: node.isDir ? "folder.fill" : "doc.fill",
                                          accessibilityDescription: node.isDir ? "Folder" : "File")
                cell.icon.contentTintColor = NSColor(theme.color(FileKind(of: node)).color)
            case .percent:
                let total = node === root ? node.size : node.parent?.size ?? 0
                let share = total > 0 ? Double(node.size) / Double(total) : 0
                cell.bar.share = share
                cell.bar.color = NSColor(theme.color(.documents).color)
                cell.text.stringValue = compact == true ? "" : String(format: "%.1f%%", share * 100)
                cell.toolTip = String(format: "%.1f%% of the folder it is in", share * 100)
                cell.setBarBeside(compact != true)
            case .size:
                cell.text.stringValue = formatBytes(node.size)
            case .items:
                cell.text.stringValue = node.isDir ? node.items.formatted() : ""
            case .modified:
                cell.text.stringValue = node.modified == 0 ? ""
                    : dates.string(from: Date(timeIntervalSince1970: TimeInterval(node.modified)))
            }
            return cell
        }
    }
}

/// Capsule that fills up with the file's share of its folder.
private final class BarView: NSView {
    var share: Double = 0 { didSet { needsDisplay = true } }
    var color = NSColor.controlAccentColor { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        let track = NSRect(x: bounds.minX, y: bounds.midY - 3, width: bounds.width, height: 6)
        let capsule = NSBezierPath(roundedRect: track, xRadius: 3, yRadius: 3)
        NSColor.quaternaryLabelColor.setFill()
        capsule.fill()
        capsule.addClip()
        color.setFill()
        NSRect(x: track.minX, y: track.minY, width: track.width * CGFloat(min(max(share, 0), 1)),
               height: track.height).fill()
    }
}

private final class Cell: NSTableCellView {
    let text = NSTextField(labelWithString: "")
    let icon = NSImageView()
    let bar = BarView()
    private var barEnd: NSLayoutConstraint?

    /// Leaves room for the figure next to the bar.
    func setBarBeside(_ figure: Bool) { barEnd?.constant = figure ? -54 : -6 }

    init(column: FileListView.Column) {
        super.init(frame: .zero)
        identifier = .init(column.rawValue)
        text.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        text.lineBreakMode = .byTruncatingMiddle
        text.alignment = column == .name || column == .modified ? .left : .right
        textField = text

        var views: [NSView] = [text]
        if column == .percent { views.insert(bar, at: 0) }
        if column == .name { views.append(icon) }
        for v in views {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
            v.centerYAnchor.constraint(equalTo: centerYAnchor).isActive = true
        }

        if column == .name {
            NSLayoutConstraint.activate([
                icon.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
                icon.widthAnchor.constraint(equalToConstant: 16),
                text.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 4),
            ])
        } else {
            text.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2).isActive = true
        }
        text.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4).isActive = true
        if column == .percent {
            let end = bar.trailingAnchor.constraint(equalTo: trailingAnchor)
            barEnd = end
            NSLayoutConstraint.activate([
                bar.leadingAnchor.constraint(equalTo: leadingAnchor),
                end,
                bar.heightAnchor.constraint(equalTo: heightAnchor),
            ])
        }
    }

    required init?(coder: NSCoder) { fatalError("not used") }
}
