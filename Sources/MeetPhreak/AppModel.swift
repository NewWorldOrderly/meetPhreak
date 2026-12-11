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

    @Published var phase: Phase = .idle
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
                self.error = error.localizedDescription
            }
        }
    }

    private func stop() {
        timer?.invalidate(); timer = nil
        phase = .transcribing
        Task {
            let result = await recorder.stop()
            do {
                let folder = try await Task.detached(priority: .userInitiated) { () -> URL in
                    let runner = try WhisperRunner()
                    return try Pipeline.run(tracks: result.tracks, startedAt: result.startedAt,
                                            duration: result.duration, runner: runner,
                                            workDir: result.directory.appendingPathComponent("work"),
                                            deleteOnSuccess: result.directory)
                }.value
                notice = "Saved \(folder.lastPathComponent)"
                refreshRecent()
                NSWorkspace.shared.open(folder.appendingPathComponent("transcript.md"))
            } catch {
                self.error = "\(error.localizedDescription)\nYour audio was kept at \(result.directory.path)"
            }
            phase = .idle
        }
    }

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
