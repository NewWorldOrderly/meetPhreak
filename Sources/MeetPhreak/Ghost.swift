import AppKit

/// The phantom: a dome head, straight sides and a scalloped hem. Shared by the app icon generator
/// (scripts/IconGen.swift) and the menu bar mark so they always match.
enum Ghost {
    static func path(centerX cx: CGFloat, centerY cy: CGFloat, width w: CGFloat, height h: CGFloat) -> NSBezierPath {
        let left = cx - w / 2, right = cx + w / 2
        let r = w / 2, domeY = cy + h / 2 - r
        let bumps = 3, bw = w / CGFloat(bumps), br = bw / 2
        let hemY = cy - h / 2 + br
        let p = NSBezierPath()
        p.move(to: NSPoint(x: left, y: hemY))
        p.line(to: NSPoint(x: left, y: domeY))
        p.appendArc(withCenter: NSPoint(x: cx, y: domeY), radius: r, startAngle: 180, endAngle: 0, clockwise: true)
        p.line(to: NSPoint(x: right, y: hemY))
        for i in 0..<bumps {
            p.appendArc(withCenter: NSPoint(x: right - br - CGFloat(i) * bw, y: hemY), radius: br,
                        startAngle: 0, endAngle: 180, clockwise: true)
        }
        p.close()
        return p
    }
}
