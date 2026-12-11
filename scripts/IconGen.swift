import AppKit

// Draws the meetPhreak app icon: purple tile, yellow audio bars with a magenta "glitch" ghost.
// Run via scripts/make-icon.sh, which turns the PNG into Resources/AppIcon.icns.
let S: CGFloat = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(S), pixelsHigh: Int(S), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

let inset: CGFloat = 60
let tile = NSRect(x: inset, y: inset, width: S - 2 * inset, height: S - 2 * inset)
let tilePath = NSBezierPath(roundedRect: tile, xRadius: 190, yRadius: 190)
NSGradient(colors: [NSColor(red: 0.42, green: 0.12, blue: 0.75, alpha: 1), NSColor(red: 0.09, green: 0.02, blue: 0.21, alpha: 1)])!
    .draw(in: tilePath, angle: -60)

NSGraphicsContext.current?.cgContext.saveGState()
tilePath.addClip()
// faint scanlines
NSColor(white: 1, alpha: 0.04).setFill()
var y = tile.minY
while y < tile.maxY { NSRect(x: tile.minX, y: y, width: tile.width, height: 3).fill(); y += 14 }
NSGraphicsContext.current?.cgContext.restoreGState()

let heights: [CGFloat] = [0.30, 0.55, 0.95, 0.50, 0.75, 0.40, 0.22]
let barW: CGFloat = 70, gap: CGFloat = 36
let total = CGFloat(heights.count) * barW + CGFloat(heights.count - 1) * gap
func bars(dx: CGFloat, dy: CGFloat, color: NSColor) {
    color.setFill()
    var x = (S - total) / 2 + dx
    for h in heights {
        let bh = 560 * h
        NSBezierPath(roundedRect: NSRect(x: x, y: (S - bh) / 2 + dy, width: barW, height: bh), xRadius: barW / 2, yRadius: barW / 2).fill()
        x += barW + gap
    }
}
bars(dx: -22, dy: -14, color: NSColor(red: 0.85, green: 0.25, blue: 1.0, alpha: 0.85))   // magenta ghost
bars(dx: 0, dy: 0, color: NSColor(red: 1.0, green: 0.89, blue: 0.10, alpha: 1))          // yellow

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
