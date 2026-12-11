import SwiftUI

@main
struct MeetPhreakApp: App {
    @StateObject private var model = AppModel()
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        Window("meetPhreak", id: "main") {
            ContentView().environmentObject(model)
        }
        .windowResizability(.contentSize)

        MenuBarExtra {
            Button(model.phase == .recording ? "Stop recording" : "Start recording") { model.toggle() }
                .disabled(model.phase == .transcribing)
            Button("Open window") {
                openWindow(id: "main"); NSApp.activate(ignoringOtherApps: true)
            }
            Button("Open Meetings folder") { NSWorkspace.shared.open(Paths.meetingsDir) }
            Divider()
            Button("Quit meetPhreak") { NSApplication.shared.terminate(nil) }
        } label: {
            Image(nsImage: MenuIcon.image(recording: model.phase == .recording))
        }
    }
}

/// A red dot while recording so it is obvious at a glance; a plain waveform otherwise.
enum MenuIcon {
    static func image(recording: Bool) -> NSImage {
        if recording {
            let img = NSImage(size: NSSize(width: 16, height: 16), flipped: false) { rect in
                NSColor.systemRed.setFill()
                NSBezierPath(ovalIn: rect.insetBy(dx: 3, dy: 3)).fill()
                return true
            }
            img.isTemplate = false
            return img
        }
        let img = NSImage(systemSymbolName: "waveform", accessibilityDescription: "meetPhreak") ?? NSImage()
        img.isTemplate = true
        return img
    }
}
