// Draws the app icon (a small treemap) and writes Resources/AppIcon.icns.
// Run from the project folder: swift make_icon.swift
import AppKit

func rgb(_ r: Double, _ g: Double, _ b: Double) -> NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: 1) }

// Tiles on an 824x824 face: x, y, width, height, color.
let tiles: [(CGFloat, CGFloat, CGFloat, CGFloat, NSColor)] = [
    (0, 0, 430, 824, rgb(0.25, 0.60, 0.90)),
    (430, 412, 394, 412, rgb(0.93, 0.49, 0.20)),
    (430, 0, 220, 412, rgb(0.28, 0.72, 0.45)),
    (650, 174, 174, 238, rgb(0.68, 0.35, 0.82)),
    (650, 0, 174, 174, rgb(0.90, 0.75, 0.20)),
]

func draw(pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let t = NSAffineTransform(); t.scale(by: CGFloat(pixels) / 1024); t.concat()

    // Standard macOS icon grid: 824pt rounded square centred on a 1024pt canvas.
    let face = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
    face.addClip()
    // Composite as one layer so the dark fill doesn't leave a fringe around the rim.
    NSGraphicsContext.current!.cgContext.beginTransparencyLayer(auxiliaryInfo: nil)
    rgb(0.09, 0.09, 0.10).setFill(); NSRect(x: 100, y: 100, width: 824, height: 824).fill()  // the dividers
    for (x, y, w, h, color) in tiles {
        // Dividers only between tiles: sides on the icon's edge run past it and get clipped, so there is no frame.
        let left: CGFloat = x == 0 ? -40 : 9, right: CGFloat = x + w == 824 ? -40 : 9
        let bottom: CGFloat = y == 0 ? -40 : 9, top: CGFloat = y + h == 824 ? -40 : 9
        let r = NSRect(x: 100 + x + left, y: 100 + y + bottom, width: w - left - right, height: h - bottom - top)
        let path = NSBezierPath(roundedRect: r, xRadius: 22, yRadius: 22)
        NSGradient(colors: [color.blended(withFraction: 0.30, of: .white)!, color,
                            color.blended(withFraction: 0.35, of: .black)!])!.draw(in: path, angle: -55)
    }
    NSGraphicsContext.current!.cgContext.endTransparencyLayer()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let set = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AppIcon.iconset")
try? FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    try draw(pixels: size).write(to: set.appendingPathComponent("icon_\(size)x\(size).png"))
    try draw(pixels: size * 2).write(to: set.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
let tool = Process()
tool.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
tool.arguments = ["-c", "icns", set.path, "-o", "Resources/AppIcon.icns"]
try tool.run(); tool.waitUntilExit()
exit(tool.terminationStatus)
