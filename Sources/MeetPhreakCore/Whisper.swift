import Foundation

public enum MeetPhreakError: LocalizedError {
    case whisperMissing
    case modelMissing(URL)
    case conversionFailed(String)
    case whisperFailed(String)
    case noSpeech

    public var errorDescription: String? {
        switch self {
        case .whisperMissing: return "whisper-cli not found. Run: brew install whisper-cpp"
        case .modelMissing(let u): return "Whisper model not found at \(u.path). Run install.sh to download it."
        case .conversionFailed(let m): return "Audio conversion failed: \(m)"
        case .whisperFailed(let m): return "Transcription failed: \(m)"
        case .noSpeech: return "No speech was found in the recording."
        }
    }
}

public struct WhisperRunner {
    public let cli: URL
    public let model: URL
    public let language: String

    public init() throws {
        guard let cli = Paths.whisperCLI() else { throw MeetPhreakError.whisperMissing }
        guard FileManager.default.fileExists(atPath: Paths.modelPath.path) else {
            throw MeetPhreakError.modelMissing(Paths.modelPath)
        }
        self.cli = cli; self.model = Paths.modelPath; self.language = Paths.language
    }

    /// Converts any audio file to 16 kHz mono 16-bit WAV, which is what whisper.cpp reads.
    public static func toWhisperWav(_ input: URL, output: URL) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/afconvert")
        p.arguments = ["-f", "WAVE", "-d", "LEI16@16000", "-c", "1", input.path, output.path]
        let err = Pipe()
        p.standardError = err
        try p.run(); p.waitUntilExit()
        guard p.terminationStatus == 0 else {
            let msg = String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            throw MeetPhreakError.conversionFailed(msg)
        }
    }

    public func transcribe(wav: URL, speaker: Speaker, offset: TimeInterval, workDir: URL) throws -> [Segment] {
        let prefix = workDir.appendingPathComponent("whisper-\(speaker.rawValue.lowercased())")
        let logURL = workDir.appendingPathComponent("whisper-\(speaker.rawValue.lowercased()).log")
        FileManager.default.createFile(atPath: logURL.path, contents: nil)
        let log = try FileHandle(forWritingTo: logURL)
        defer { try? log.close() }

        let p = Process()
        p.executableURL = cli
        p.arguments = ["-m", model.path, "-f", wav.path, "-l", language, "-oj", "-of", prefix.path, "-t", "8", "-np"]
        p.standardOutput = log
        p.standardError = log
        try p.run(); p.waitUntilExit()

        let jsonURL = prefix.appendingPathExtension("json")
        guard p.terminationStatus == 0, let data = try? Data(contentsOf: jsonURL) else {
            let tail = (try? String(contentsOf: logURL, encoding: .utf8))?.suffix(500) ?? ""
            throw MeetPhreakError.whisperFailed(String(tail))
        }
        return try Self.parse(json: data, speaker: speaker, offset: offset)
    }

    /// Parses whisper.cpp's -oj output. Offsets are milliseconds.
    public static func parse(json: Data, speaker: Speaker, offset: TimeInterval) throws -> [Segment] {
        guard let root = try JSONSerialization.jsonObject(with: json) as? [String: Any],
              let items = root["transcription"] as? [[String: Any]] else {
            throw MeetPhreakError.whisperFailed("unexpected JSON from whisper-cli")
        }
        return items.compactMap { item in
            guard let off = item["offsets"] as? [String: Any],
                  let from = (off["from"] as? NSNumber)?.doubleValue,
                  let to = (off["to"] as? NSNumber)?.doubleValue,
                  let text = item["text"] as? String else { return nil }
            return Segment(start: from / 1000 + offset, end: to / 1000 + offset, speaker: speaker, text: text)
        }
    }
}
