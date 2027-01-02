import SwiftUI

enum ViewMode: String, CaseIterable {
    case treemap = "Treemap", split = "Split", list = "List"

    var icon: String {
        switch self {
        case .treemap: return "square.grid.3x3.square"
        case .split: return "sidebar.left"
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

    @Environment(\.colorScheme) private var scheme

    private var hasResults: Bool { model.viewRoot != nil && !model.isScanning }

    /// Split view is the sidebar being open, so dragging it shut switches to the treemap.
    private var sidebar: Binding<NavigationSplitViewVisibility> {
        Binding(get: { hasResults && mode == .split ? .all : .detailOnly },
                set: { shown in
                    guard hasResults, mode != .list else { return }
                    mode = shown == .detailOnly ? .treemap : .split
                })
    }

    var body: some View {
        NavigationSplitView(columnVisibility: sidebar) {
            Group {
                if hasResults && mode == .split { list } else { Color.clear.frame(minWidth: 320) }
            }
            .withoutSidebarToggle()
            .navigationSplitViewColumnWidth(min: 320, ideal: 340, max: 900)
        } detail: {
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(ambient)
                .navigationTitle(title)
                .navigationSubtitle(subtitle)
                .toolbar { toolbar }
                .clearToolbar()
        }
        .background(shortcuts)
        .overlay { if model.dropping { dropHint } }
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first(where: { $0.hasDirectoryPath }) else { return false }
            model.startScan(url)
            return true
        } isTargeted: { model.dropping = $0 }
        .onAppear {
            appearance.apply()
            // `open MacTree.app --args -scan <folder>` starts with a scan.
            if model.scanRoot == nil, !model.isScanning, let path = UserDefaults.standard.string(forKey: "scan") {
                model.startScan(URL(fileURLWithPath: (path as NSString).expandingTildeInPath))
            }
        }
        .onChange(of: appearance) { $0.apply() }
    }

    @ViewBuilder private var detail: some View {
        if model.isScanning {
            ScanningView(theme: theme, model: model)
        } else if model.viewRoot == nil {
            WelcomeView(theme: theme, model: model)
        } else {
            VStack(spacing: 0) {
                if mode == .list {
                    list
                        .background(.background.opacity(0.55))
                        .clipShape(Shapes.rounded(Shapes.tray))
                        .padding(Shapes.inset)
                } else {
                    TreemapView(model: model).padding(Shapes.inset)
                }
                Dock(model: model, theme: theme, canFocus: mode != .list)
            }
        }
    }

    private var ambient: some View {
        Ambient(blocks: hasResults ? model.ambient : TrayBlock.ambient,
                version: hasResults ? model.version : -1, theme: theme, dark: scheme == .dark).equatable()
    }

    private var title: String { hasResults ? model.viewRoot?.name ?? "MacTree" : "MacTree" }

    private var subtitle: String {
        if model.isScanning { return "Scanning" }
        guard let root = model.viewRoot else { return "Pick what to scan" }
        return "\(formatBytes(root.size)), \(root.items.formatted()) items"
    }

    private var dropHint: some View {
        Label("Drop to scan this folder", systemImage: "folder.fill")
            .font(.title2.weight(.semibold))
            .padding(.horizontal, 28).padding(.vertical, 18)
            .glass(Capsule())
            .allowsHitTesting(false)
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            Button { model.zoomUp() } label: { Label("Enclosing Folder", systemImage: "chevron.up") }
                .keyboardShortcut(.upArrow, modifiers: .command)
                .disabled(model.viewRoot?.parent == nil)
                .help("Go to the enclosing folder (⌘↑)")
        }
        ToolbarItem(placement: .principal) {
            Picker("View", selection: $mode) {
                ForEach(ViewMode.allCases, id: \.self) { m in
                    Label(m.rawValue, systemImage: m.icon).tag(m)
                }
            }
            .pickerStyle(.segmented)
            .labelStyle(.titleAndIcon)
            .disabled(!hasResults)
        }
        ToolbarItem(placement: .primaryAction) {
            Menu {
                Button("Folder…") { model.chooseFolder() }
                Button("Home Folder") { model.scanHome() }
                Button("Entire Disk") { model.scanDisk() }
            } label: { Label("Scan", systemImage: "internaldrive").labelStyle(.titleAndIcon) }
                .help("Scan a folder or disk")
        }
        if #available(macOS 26, *) { ToolbarSpacer(.fixed, placement: .primaryAction) }
        ToolbarItem(placement: .primaryAction) {
            Button { model.showStyle.toggle() } label: { Label("Style", systemImage: "paintpalette") }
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

    @ViewBuilder private var list: some View {
        if let root = model.scanRoot {
            FileListView(root: root, selected: model.selected, theme: theme,
                         onSelect: { model.select($0) },
                         onOpen: { model.zoom(to: $0) })
        }
    }
}
