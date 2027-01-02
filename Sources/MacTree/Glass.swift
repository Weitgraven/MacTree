import SwiftUI

/// Liquid Glass on macOS 26 and later, a plain material before that.
extension View {
    @ViewBuilder func glass<S: Shape>(_ shape: S, clear: Bool = false, tint: Color? = nil) -> some View {
        if #available(macOS 26, *) {
            glassEffect((clear ? Glass.clear : .regular).tint(tint), in: shape)
        } else if clear {
            overlay(shape.stroke(.white.opacity(0.7), lineWidth: 2))
        } else {
            background(.regularMaterial, in: shape)
                .overlay(shape.stroke(.primary.opacity(0.12), lineWidth: 0.5))
        }
    }

    @ViewBuilder func glassButton(prominent: Bool = false) -> some View {
        if #available(macOS 26, *) {
            if prominent { buttonStyle(.glassProminent) } else { buttonStyle(.glass) }
        } else {
            if prominent { buttonStyle(.borderedProminent) } else { buttonStyle(.bordered) }
        }
    }

    /// The modes are already in the toolbar, so the system's own sidebar button would be a second one.
    @ViewBuilder func withoutSidebarToggle() -> some View {
        if #available(macOS 14, *) { toolbar(removing: .sidebarToggle) } else { self }
    }

    /// Lets the color behind the window run up under the toolbar.
    @ViewBuilder func clearToolbar() -> some View {
        if #available(macOS 15, *) {
            toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        } else {
            toolbarBackground(.hidden, for: .windowToolbar)
        }
    }
}

/// Glass shapes inside blend into each other when they come close.
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 10
    @ViewBuilder let content: Content

    var body: some View {
        if #available(macOS 26, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}

enum Shapes {
    /// Corner of the tray that holds the tiles. The tray sits `inset` from the window edge.
    static let tray: CGFloat = 18
    static let inset: CGFloat = 8
    static func rounded(_ r: CGFloat) -> RoundedRectangle { RoundedRectangle(cornerRadius: r, style: .continuous) }
}

/// The biggest blocks of the treemap, blurred behind the whole window, so the glass
/// around the map takes on the color of whatever fills the disk.
struct Ambient: View, Equatable {
    struct Block { let rect: CGRect; let kind: FileKind }
    /// In fractions of the window.
    let blocks: [Block]
    let version: Int
    let theme: Theme
    let dark: Bool

    static func == (a: Ambient, b: Ambient) -> Bool {
        a.version == b.version && a.theme == b.theme && a.dark == b.dark
    }

    var body: some View {
        ZStack {
            theme.background(dark: dark).color
            if let light = light {
                Image(decorative: light, scale: 1).resizable().interpolation(.high)
                    // The stretched edge pixels fade out, so they go outside the window.
                    .padding(-80)
                    .opacity(dark ? 0.36 : 0.40)
            }
        }
        .clipped()
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    /// The blocks on a handful of pixels. Stretched over the window they melt into each other,
    /// which looks like a wide blur and costs nothing while the window is resized.
    private var light: CGImage? {
        let w = 9, h = 6
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        func fill(_ c: RGB, _ r: CGRect) {
            ctx.setFillColor(red: c.r, green: c.g, blue: c.b, alpha: 1)
            ctx.fill(r)
        }
        fill(theme.background(dark: dark), CGRect(x: 0, y: 0, width: w, height: h))
        for b in blocks {
            fill(theme.color(b.kind), CGRect(x: b.rect.minX * Double(w), y: (1 - b.rect.maxY) * Double(h),
                                             width: b.rect.width * Double(w), height: b.rect.height * Double(h)))
        }
        return ctx.makeImage()
    }
}

/// A band of glass around a tile; what is inside the tile stays sharp.
struct Rim: View {
    let radius: CGFloat
    let dark: Bool
    static let reach: CGFloat = 6
    private static let overlap: CGFloat = 4

    private struct Band: Shape {
        let radius: CGFloat
        func path(in r: CGRect) -> Path {
            let width = Rim.reach + Rim.overlap
            let outer = Path(roundedRect: r, cornerRadius: radius + Rim.reach, style: .continuous)
            guard #available(macOS 14, *), min(r.width, r.height) > width * 2 + 4 else { return outer }
            return outer.subtracting(Path(roundedRect: r.insetBy(dx: width, dy: width),
                                          cornerRadius: max(radius - Rim.overlap, 2), style: .continuous))
        }
    }

    var body: some View {
        let edge = Shapes.rounded(radius + Self.reach)
        Group {
            if #available(macOS 26, *) {
                Color.clear.glassEffect(.clear, in: Band(radius: radius))
            } else {
                Color.clear
            }
        }
        .overlay(edge.strokeBorder(dark ? .black.opacity(0.35) : .white.opacity(0.8), lineWidth: 3.5))
        .overlay(edge.strokeBorder(dark ? .white : .black.opacity(0.85), lineWidth: 2))
    }
}

/// Hover state for one control. `@State` needs full Xcode to compile with recent SDKs.
final class Hover: ObservableObject {
    @Published var on = false
}
