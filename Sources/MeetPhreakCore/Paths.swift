import Foundation

public enum Paths {
    static var env: [String: String] { ProcessInfo.processInfo.environment }
    static var home: URL { FileManager.default.homeDirectoryForCurrentUser }

    /// Finished transcripts. Override with MEETPHREAK_MEETINGS_DIR.
    public static var meetingsDir: URL {
        if let p = env["MEETPHREAK_MEETINGS_DIR"] { return URL(fileURLWithPath: p) }
        return home.appendingPathComponent("Documents/Meetings")
    }

    public static var supportDir: URL {
        if let p = env["MEETPHREAK_SUPPORT_DIR"] { return URL(fileURLWithPath: p) }
        return home.appendingPathComponent("Library/Application Support/meetPhreak")
    }

    /// Temporary audio lives here until its transcript is safely written.
    public static var recordingsDir: URL { supportDir.appendingPathComponent("recordings") }

    public static var modelPath: URL {
        if let p = env["MEETPHREAK_MODEL"] { return URL(fileURLWithPath: p) }
        return supportDir.appendingPathComponent("models/ggml-large-v3-turbo.bin")
    }

    public static var language: String { env["MEETPHREAK_LANG"] ?? "en" }

    public static func whisperCLI() -> URL? {
        let candidates = ["/opt/homebrew/bin/whisper-cli", "/usr/local/bin/whisper-cli"]
        return candidates.map { URL(fileURLWithPath: $0) }
            .first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    /// "2026-12-11_1402", or "2026-12-11_1402 Weekly sync" when a title is given.
    public static func folderName(for date: Date, title: String? = nil) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd_HHmm"
        let base = f.string(from: date)
        let t = safeTitle(title ?? "")
        return t.isEmpty ? base : "\(base) \(t)"
    }

    /// Makes a user-typed title safe to use in a folder name.
    public static func safeTitle(_ raw: String) -> String {
        let bad = CharacterSet(charactersIn: "/\\:*?\"<>|").union(.controlCharacters).union(.newlines)
        let cleaned = raw.unicodeScalars.map { bad.contains($0) ? " " : String($0) }.joined()
        let collapsed = cleaned.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
        var out = String(collapsed.prefix(80)).trimmingCharacters(in: .whitespaces)
        while out.hasPrefix(".") || out.hasPrefix(" ") { out.removeFirst() }
        return out
    }

    /// Creates a new folder under `parent`, adding -2, -3... if the name is taken.
    public static func uniqueFolder(in parent: URL, name: String) throws -> URL {
        let fm = FileManager.default
        try fm.createDirectory(at: parent, withIntermediateDirectories: true)
        var url = parent.appendingPathComponent(name)
        var n = 2
        while fm.fileExists(atPath: url.path) {
            url = parent.appendingPathComponent("\(name)-\(n)"); n += 1
        }
        try fm.createDirectory(at: url, withIntermediateDirectories: false)
        return url
    }
}
