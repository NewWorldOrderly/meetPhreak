import AppKit

// Draws the meetPhreak app icon. Compiled together with Sources/MeetPhreak/Ghost.swift by scripts/make-icon.sh.
// usage: icongen OUT.png [variant: a|b]
let variant = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "a"
let S: CGFloat = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(S), pixelsHigh: Int(S), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

let yellow = NSColor(red: 1.0, green: 0.89, blue: 0.10, alpha: 1)
let magenta = NSColor(red: 0.85, green: 0.25, blue: 1.0, alpha: 0.85)
let deep = NSColor(red: 0.12, green: 0.03, blue: 0.27, alpha: 1)

let inset: CGFloat = 60
let tile = NSRect(x: inset, y: inset, width: S - 2 * inset, height: S - 2 * inset)
let tilePath = NSBezierPath(roundedRect: tile, xRadius: 190, yRadius: 190)
NSGradient(colors: [NSColor(red: 0.42, green: 0.12, blue: 0.75, alpha: 1), NSColor(red: 0.09, green: 0.02, blue: 0.21, alpha: 1)])!
    .draw(in: tilePath, angle: -60)
ctx.saveGState(); tilePath.addClip()
NSColor(white: 1, alpha: 0.04).setFill()
var y = tile.minY
while y < tile.maxY { NSRect(x: tile.minX, y: y, width: tile.width, height: 3).fill(); y += 14 }

let gw: CGFloat = 480, gh: CGFloat = 600, cx = S / 2, cy = S / 2 + 10

// magenta glitch ghost behind
magenta.setFill()
Ghost.path(centerX: cx - 34, centerY: cy - 22, width: gw, height: gh).fill()

let ghost = Ghost.path(centerX: cx, centerY: cy, width: gw, height: gh)
func eyes() {
    deep.setFill()
    for dx in [-100.0, 100.0] {
        NSBezierPath(ovalIn: NSRect(x: cx + dx - 42, y: cy + 90, width: 84, height: 120)).fill()
    }
}

if variant == "a" {
    // solid yellow ghost, waveform "voice" as the mouth
    yellow.setFill(); ghost.fill()
    eyes()
    deep.setFill()
    let hs: [CGFloat] = [0.4, 0.8, 1.0, 0.7, 0.35]
    var x = cx - (5 * 40 + 4 * 22) / 2
    for h in hs {
        let bh = 130 * h
        NSBezierPath(roundedRect: NSRect(x: x, y: cy - 60 - bh / 2, width: 40, height: bh), xRadius: 20, yRadius: 20).fill()
        x += 62
    }
} else {
    // ghost made of audio-bar stripes
    ctx.saveGState(); ghost.addClip()
    yellow.setFill()
    let bw: CGFloat = 52, gap: CGFloat = 22
    var x = cx - gw / 2 + 6
    while x < cx + gw / 2 { NSRect(x: x, y: 0, width: bw, height: S).fill(); x += bw + gap }
    ctx.restoreGState()
    eyes()
}
ctx.restoreGState()
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
