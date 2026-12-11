import AVFoundation
import Foundation

/// What a recording folder needs to be transcribed later: written when recording starts and again when it
/// stops, so a crash, a quit, or a failed transcription never strands audio the app can't use.
public struct SessionInfo: Codable, Equatable {
    public struct Track: Codable, Equatable {
        public var file: String
        public var speaker: Speaker
        public var startOffset: TimeInterval
        public init(file: String, speaker: Speaker, startOffset: TimeInterval) {
            self.file = file; self.speaker = speaker; self.startOffset = startOffset
        }
    }
    public var startedAt: Date
    public var duration: TimeInterval?
    public var title: String?
    public var tracks: [Track]

    public init(startedAt: Date, duration: TimeInterval? = nil, title: String? = nil, tracks: [Track] = []) {
        self.startedAt = startedAt; self.duration = duration; self.title = title; self.tracks = tracks
    }
}

public struct PendingRecording: Identifiable {
    public let dir: URL
    public let startedAt: Date
    public let duration: TimeInterval
    public let title: String?
    public let tracks: [RecordedTrack]
    public var id: String { dir.lastPathComponent }
}

public enum Recovery {
    static let fileName = "session.json"

    public static func write(_ info: SessionInfo, to dir: URL) {
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601
        if let data = try? enc.encode(info) { try? data.write(to: dir.appendingPathComponent(fileName)) }
    }

    public static func read(from dir: URL) -> SessionInfo? {
        guard let data = try? Data(contentsOf: dir.appendingPathComponent(fileName)) else { return nil }
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        return try? dec.decode(SessionInfo.self, from: data)
    }

    public static func setTitle(_ title: String, in dir: URL) {
        guard var info = read(from: dir) else { return }
        info.title = title
        write(info, to: dir)
    }

    static func audioDuration(_ url: URL) -> TimeInterval {
        guard let f = try? AVAudioFile(forReading: url) else { return 0 }
        return Double(f.length) / f.processingFormat.sampleRate
    }

    /// Recording folders that still hold audio. Anything here when the app is idle was interrupted or failed.
    /// `excluding` is the folder being recorded into right now.
    public static func pending(in root: URL, excluding active: URL? = nil) -> [PendingRecording] {
        let fm = FileManager.default
        let dirs = (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.creationDateKey])) ?? []
        return dirs.compactMap { dir in
            if let a = active, a.standardizedFileURL == dir.standardizedFileURL { return nil }
            let info = read(from: dir)
            var tracks: [RecordedTrack] = []
            for (name, speaker) in [("you.caf", Speaker.you), ("them.caf", Speaker.them)] {
                let url = dir.appendingPathComponent(name)
                guard fm.fileExists(atPath: url.path) else { continue }
                let offset = info?.tracks.first { $0.file == name }?.startOffset ?? 0
                tracks.append(RecordedTrack(url: url, speaker: speaker, startOffset: offset))
            }
            guard !tracks.isEmpty else { return nil }
            let measured = tracks.map { audioDuration($0.url) }.max() ?? 0
            let started = info?.startedAt ?? folderDate(dir) ?? Date()
            return PendingRecording(dir: dir, startedAt: started, duration: info?.duration ?? measured,
                                    title: info?.title, tracks: tracks)
        }.sorted { $0.startedAt > $1.startedAt }
    }

    /// Folder names look like 2026-12-11_1411; used when session.json is missing.
    static func folderDate(_ dir: URL) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd_HHmm"
        return f.date(from: String(dir.lastPathComponent.prefix(15)))
    }
}
