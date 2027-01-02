// Draws the DMG window's background: the tray from the start screen, with a block under each icon.
// Run from the project folder: swift make_dmg_background.swift
import AppKit

let size = NSSize(width: 660, height: 420)
func hex(_ v: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(v >> 16 & 0xFF) / 255, green: CGFloat(v >> 8 & 0xFF) / 255,
            blue: CGFloat(v & 0xFF) / 255, alpha: 1)
}
// Positions from the top left, like Finder's. The icon centers are set in make_dmg.sh.
let blocks: [(NSRect, NSColor)] = [
    (NSRect(x: 0, y: 0, width: 330, height: 420), hex(0x4099E6)),
    (NSRect(x: 330, y: 0, width: 330, height: 300), hex(0xED7D33)),
    (NSRect(x: 330, y: 300, width: 210, height: 120), hex(0x47B873)),
    (NSRect(x: 540, y: 300, width: 120, height: 66), hex(0xAD59D1)),
    (NSRect(x: 540, y: 366, width: 120, height: 54), hex(0xE6BF33)),
]

func text(_ s: String, _ size: CGFloat, _ weight: NSFont.Weight, in r: NSRect) {
    (s as NSString).draw(in: r, withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: weight),
                                                .foregroundColor: NSColor.black.withAlphaComponent(0.85)])
}

func draw(scale: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width) * scale,
                               pixelsHigh: Int(size.height) * scale, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = size
    let cg = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
    NSGraphicsContext.saveGraphicsState()
    cg.translateBy(x: 0, y: size.height); cg.scaleBy(x: 1, y: -1)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: true)
    hex(0x17181A).setFill(); NSRect(origin: .zero, size: size).fill()
    for (b, color) in blocks {
        // Gaps only between blocks; the window cuts the outside.
        let l: CGFloat = b.minX > 0 ? 3 : -12, t: CGFloat = b.minY > 0 ? 3 : -12
        let r: CGFloat = b.maxX < size.width ? 3 : -12, d: CGFloat = b.maxY < size.height ? 3 : -12
        let path = NSBezierPath(roundedRect: NSRect(x: b.minX + l, y: b.minY + t, width: b.width - l - r,
                                                    height: b.height - t - d), xRadius: 8, yRadius: 8)
        NSGradient(colors: [color.blended(withFraction: 0.18, of: .white)!, color,
                            color.blended(withFraction: 0.10, of: .black)!])!.draw(in: path, angle: 55)
    }
    text("Drag MacTree to Applications", 17, .bold, in: NSRect(x: 24, y: 366, width: 290, height: 24))
    text("Blocked on first launch?", 12, .bold, in: NSRect(x: 348, y: 322, width: 184, height: 18))
    text("Open System Settings, Privacy & Security, and click Open Anyway.", 11, .regular,
         in: NSRect(x: 348, y: 340, width: 180, height: 60))

    // Arrow across the gap, from the app to the folder.
    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: 296, y: 170)); arrow.line(to: NSPoint(x: 364, y: 170))
    arrow.move(to: NSPoint(x: 348, y: 154)); arrow.line(to: NSPoint(x: 364, y: 170)); arrow.line(to: NSPoint(x: 348, y: 186))
    arrow.lineWidth = 7; arrow.lineCapStyle = .round; arrow.lineJoinStyle = .round
    NSColor.white.setStroke(); arrow.stroke()
    NSGraphicsContext.restoreGraphicsState()
    return rep.tiffRepresentation(using: .lzw, factor: 1)!
}

// One file for normal and Retina screens.
let dir = FileManager.default.temporaryDirectory
let files = [1, 2].map { dir.appendingPathComponent("dmg-background@\($0)x.tiff") }
for (i, f) in files.enumerated() { try draw(scale: i + 1).write(to: f) }
let tool = Process()
tool.executableURL = URL(fileURLWithPath: "/usr/bin/tiffutil")
tool.arguments = ["-cathidpicheck", files[0].path, files[1].path, "-out", "Resources/dmg-background.tiff"]
try tool.run(); tool.waitUntilExit()
exit(tool.terminationStatus)
