import Foundation

public struct RecordedTrack {
    public let url: URL
    public let speaker: Speaker
    /// Seconds between the start of the meeting and the first audio in this track.
    public let startOffset: TimeInterval

    public init(url: URL, speaker: Speaker, startOffset: TimeInterval = 0) {
        self.url = url; self.speaker = speaker; self.startOffset = startOffset
    }
}

public enum Pipeline {
    /// Recordings this long or shorter are thrown away: no transcript, no folder, no audio.
    public static let minimumDuration: TimeInterval = 15

    public static func isTooShort(_ duration: TimeInterval) -> Bool { duration <= minimumDuration }

    /// If the recording is too short, deletes every directory given and returns true.
    @discardableResult
    public static func discardIfTooShort(duration: TimeInterval, deleting dirs: [URL]) -> Bool {
        guard isTooShort(duration) else { return false }
        for d in dirs { try? FileManager.default.removeItem(at: d) }
        return true
    }

    /// Transcribes each track, merges them, and writes the meeting folder.
    /// `deleteOnSuccess` (the temporary recording folder) is removed only after every output file is written.
    @discardableResult
    public static func run(
        tracks: [RecordedTrack],
        startedAt: Date,
        duration: TimeInterval?,
        title: String? = nil,
        runner: WhisperRunner,
        workDir: URL,
        deleteOnSuccess: URL? = nil
    ) throws -> URL {
        let fm = FileManager.default
        try fm.createDirectory(at: workDir, withIntermediateDirectories: true)

        var all: [[Segment]] = []
        for t in tracks {
            let wav = workDir.appendingPathComponent("\(t.speaker.rawValue.lowercased()).wav")
            try WhisperRunner.toWhisperWav(t.url, output: wav)
            all.append(try runner.transcribe(wav: wav, speaker: t.speaker, offset: t.startOffset, workDir: workDir))
        }
        let segments = Merge.merge(all.first ?? [], all.dropFirst().first ?? [])
        guard !segments.isEmpty else { throw MeetPhreakError.noSpeech }

        let total = duration ?? (segments.map(\.end).max() ?? 0)
        let cleanTitle = Paths.safeTitle(title ?? "")
        let folder = try Paths.uniqueFolder(in: Paths.meetingsDir, name: Paths.folderName(for: startedAt, title: cleanTitle))
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy-MM-dd HH:mm"
        let when = df.string(from: startedAt)
        let heading = cleanTitle.isEmpty ? "Meeting \(when)" : cleanTitle

        try Formatting.markdown(segments, title: heading, duration: total, date: when)
            .write(to: folder.appendingPathComponent("transcript.md"), atomically: true, encoding: .utf8)
        try Formatting.plainText(segments)
            .write(to: folder.appendingPathComponent("transcript.txt"), atomically: true, encoding: .utf8)
        try Formatting.srt(segments)
            .write(to: folder.appendingPathComponent("transcript.srt"), atomically: true, encoding: .utf8)

        let meta: [String: Any] = [
            "started_at": ISO8601DateFormatter().string(from: startedAt),
            "duration_seconds": Int(total),
            "title": cleanTitle,
            "model": runner.model.lastPathComponent,
            "language": runner.language,
            "tracks": tracks.map { $0.speaker.rawValue },
            "segments": segments.count,
        ]
        try JSONSerialization.data(withJSONObject: meta, options: [.prettyPrinted, .sortedKeys])
            .write(to: folder.appendingPathComponent("meta.json"))

        try? fm.removeItem(at: workDir)
        if let d = deleteOnSuccess { try? fm.removeItem(at: d) }
        return folder
    }
}
