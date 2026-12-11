import SwiftUI

@main
struct MeetPhreakApp: App {
    @StateObject private var model = AppModel()

    init() {
        // Dev aid: `meetPhreak --snapshot DIR` renders the window and popover to PNGs and exits.
        if let i = CommandLine.arguments.firstIndex(of: "--snapshot"), i + 1 < CommandLine.arguments.count {
            let dir = URL(fileURLWithPath: CommandLine.arguments[i + 1])
            DispatchQueue.main.async { Snapshot.write(to: dir); exit(0) }
        }
    }

    var body: some Scene {
        Window("meetPhreak", id: "main") {
            ContentView().environmentObject(model)
        }
        .windowResizability(.contentSize)

        MenuBarExtra {
            MenuPopover().environmentObject(model)
        } label: {
            Image(nsImage: MenuIcon.image(recording: model.phase == .recording))
        }
        .menuBarExtraStyle(.window)
    }
}

extension Theme {
    static let nsYellow = NSColor(red: 1.0, green: 0.89, blue: 0.10, alpha: 1)
    static let nsHot = NSColor(red: 1.0, green: 0.18, blue: 0.43, alpha: 1)
}

/// The meetPhreak mark: five audio bars. A template (auto black/white) in the menu bar when idle,
/// hot pink while recording so it is obvious at a glance.
enum MenuIcon {
    static let heights: [CGFloat] = [0.35, 0.65, 1.0, 0.55, 0.3]

    static func image(recording: Bool, template: Bool = true, tint: NSColor? = nil, size: CGFloat = 18) -> NSImage {
        let img = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            let color = recording ? Theme.nsHot : (tint ?? .black)
            color.setFill()
            let barW = rect.width * 0.12, gap = rect.width * 0.075
            let total = CGFloat(heights.count) * barW + CGFloat(heights.count - 1) * gap
            var x = (rect.width - total) / 2
            for h in heights {
                let bh = rect.height * 0.8 * h
                NSBezierPath(roundedRect: NSRect(x: x, y: (rect.height - bh) / 2, width: barW, height: bh),
                             xRadius: barW / 2, yRadius: barW / 2).fill()
                x += barW + gap
            }
            return true
        }
        img.isTemplate = template && !recording
        return img
    }
}

@MainActor
enum Snapshot {
    static func write(to dir: URL) {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let model = AppModel()
        func render<V: View>(_ v: V, _ name: String) {
            let r = ImageRenderer(content: v.environmentObject(model))
            r.scale = 2
            guard let img = r.nsImage, let tiff = img.tiffRepresentation,
                  let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { return }
            try? png.write(to: dir.appendingPathComponent(name))
        }
        render(ContentView(), "window-idle.png")
        model.phase = .recording; model.elapsed = 754
        render(ContentView(), "window-recording.png")
        render(MenuPopover(), "popover-recording.png")
        for (n, rec) in [("idle", false), ("rec", true)] {
            let img = MenuIcon.image(recording: rec, template: false, tint: .white, size: 64)
            if let t = img.tiffRepresentation, let p = NSBitmapImageRep(data: t)?.representation(using: .png, properties: [:]) {
                try? p.write(to: dir.appendingPathComponent("menubar-\(n).png"))
            }
        }
    }
}
