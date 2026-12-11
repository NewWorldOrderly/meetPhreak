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

/// The meetPhreak mark: a little phantom. A template (auto black/white) in the menu bar when idle,
/// hot pink while recording so it is obvious at a glance.
enum MenuIcon {
    static func image(recording: Bool, template: Bool = true, tint: NSColor? = nil, size: CGFloat = 18) -> NSImage {
        let img = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            (recording ? Theme.nsHot : (tint ?? .black)).setFill()
            let w = rect.width * 0.72, h = rect.height * 0.92
            let cx = rect.midX, cy = rect.midY
            let path = Ghost.path(centerX: cx, centerY: cy, width: w, height: h)
            // eyes are holes, so the menu bar shows through them
            let ew = w * 0.17, eh = h * 0.24
            for dx in [-w * 0.2, w * 0.2] {
                path.appendOval(in: NSRect(x: cx + dx - ew / 2, y: cy + h * 0.1, width: ew, height: eh))
            }
            path.windingRule = .evenOdd
            path.fill()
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
        if let dock = AppModel.recordingIcon, let t = dock.tiffRepresentation,
           let p = NSBitmapImageRep(data: t)?.representation(using: .png, properties: [:]) {
            try? p.write(to: dir.appendingPathComponent("dock-recording.png"))
        }
        for (n, rec) in [("idle", false), ("rec", true)] {
            let img = MenuIcon.image(recording: rec, template: false, tint: .white, size: 64)
            if let t = img.tiffRepresentation, let p = NSBitmapImageRep(data: t)?.representation(using: .png, properties: [:]) {
                try? p.write(to: dir.appendingPathComponent("menubar-\(n).png"))
            }
        }
    }
}
