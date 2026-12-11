import AppKit
import SwiftUI

struct MeetingEntry: Identifiable {
    let id: String
    let folder: URL
    var transcript: URL { folder.appendingPathComponent("transcript.md") }
}

@MainActor
final class AppModel: ObservableObject {
    enum Phase { case idle, recording, transcribing }

    @Published var phase: Phase = .idle { didSet { updateDock() } }
    @Published var title = ""
    @Published var elapsed: TimeInterval = 0
    @Published var error: String?
    @Published var notice: String?
    @Published var recent: [MeetingEntry] = []

    private let recorder = Recorder()
    private var timer: Timer?
    private var hotKey: HotKey?

    init() {
        refreshRecent()
        recorder.onFailure = { [weak self] msg in Task { @MainActor in self?.error = msg } }
        hotKey = HotKey { [weak self] in Task { @MainActor in self?.toggle() } }
    }

    func toggle() {
        switch phase {
        case .idle: start()
        case .recording: stop()
        case .transcribing: break
        }
    }

    private func start() {
        error = nil; notice = nil
        let dir = Paths.recordingsDir.appendingPathComponent(Paths.folderName(for: Date()))
        Task {
            do {
                try await recorder.start(in: dir)
                phase = .recording
                elapsed = 0
                timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                    Task { @MainActor in self?.elapsed += 1 }
                }
            } catch {
                try? FileManager.default.removeItem(at: dir)   // a failed start leaves nothing behind
                self.error = error.localizedDescription
            }
        }
    }

    private func stop() {
        timer?.invalidate(); timer = nil
        phase = .transcribing
        let meetingTitle = title
        Task {
            let result = await recorder.stop()
            if Pipeline.discardIfTooShort(duration: result.duration, deleting: [result.directory]) {
                notice = "Recording was \(Pipeline.minimumDuration.formatted())s or shorter, so it was discarded."
                title = ""
                phase = .idle
                return
            }
            do {
                let folder = try await Task.detached(priority: .userInitiated) { () -> URL in
                    let runner = try WhisperRunner()
                    return try Pipeline.run(tracks: result.tracks, startedAt: result.startedAt,
                                            duration: result.duration, title: meetingTitle, runner: runner,
                                            workDir: result.directory.appendingPathComponent("work"),
                                            deleteOnSuccess: result.directory)
                }.value
                title = ""
                notice = "Saved \(folder.lastPathComponent)"
                refreshRecent()
                NSWorkspace.shared.open(folder.appendingPathComponent("transcript.md"))
            } catch {
                self.error = "\(error.localizedDescription)\nYour audio was kept at \(result.directory.path)"
            }
            phase = .idle
        }
    }

    /// The menu bar can be too crowded to show our icon (the notch hides what doesn't fit), so recording
    /// is also shown on the Dock: a red "REC" badge and a red dot on the icon.
    private func updateDock() {
        let recording = phase == .recording
        NSApplication.shared.dockTile.badgeLabel = recording ? "REC" : nil
        NSApplication.shared.applicationIconImage = recording ? Self.recordingIcon : nil
    }

    static let recordingIcon: NSImage? = {
        guard let base = NSApplication.shared.applicationIconImage else { return nil }
        return NSImage(size: NSSize(width: 512, height: 512), flipped: false) { r in
            base.draw(in: r)
            let rect = NSRect(x: r.maxX - 150, y: r.maxY - 150, width: 112, height: 112)
            NSColor.white.setFill(); NSBezierPath(ovalIn: rect.insetBy(dx: -14, dy: -14)).fill()
            Theme.nsHot.setFill(); NSBezierPath(ovalIn: rect).fill()
            return true
        }
    }()

    func refreshRecent() {
        let fm = FileManager.default
        let dirs = (try? fm.contentsOfDirectory(at: Paths.meetingsDir, includingPropertiesForKeys: nil)) ?? []
        recent = dirs
            .filter { fm.fileExists(atPath: $0.appendingPathComponent("transcript.md").path) }
            .map { MeetingEntry(id: $0.lastPathComponent, folder: $0) }
            .sorted { $0.id > $1.id }
            .prefix(20).map { $0 }
    }
}
