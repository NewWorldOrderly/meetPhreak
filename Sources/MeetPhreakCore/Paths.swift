import Foundation

public enum Paths {
    static var env: [String: String] { ProcessInfo.processInfo.environment }
    static var home: URL { FileManager.default.homeDirectoryForCurrentUser }

    public static var defaultMeetingsDir: URL { home.appendingPathComponent("Documents/Meetings") }

    /// Settings shared by the app and the CLI. MEETPHREAK_SUITE lets tests use a throwaway store.
    static let store: UserDefaults = {
        let suite = env["MEETPHREAK_SUITE"] ?? "app.meetphreak"
        // Inside the app, its own settings domain is simply the standard one; the CLI opens it by name.
        if Bundle.main.bundleIdentifier == suite { return .standard }
        return UserDefaults(suiteName: suite) ?? .standard
    }()

    /// Where finished transcripts go. Order: MEETPHREAK_MEETINGS_DIR, then the folder chosen in the app,
    /// then ~/Documents/Meetings.
    public static var meetingsDir: URL {
        if let p = env["MEETPHREAK_MEETINGS_DIR"] { return URL(fileURLWithPath: p) }
        if let p = store.string(forKey: "meetingsDir"), !p.isEmpty { return URL(fileURLWithPath: p) }
        return defaultMeetingsDir
    }

    public static var meetingsDirIsDefault: Bool { meetingsDir.standardizedFileURL == defaultMeetingsDir.standardizedFileURL }

    /// Folders used before, newest first, for the quick-switch menu.
    public static var recentMeetingsDirs: [URL] {
        (store.stringArray(forKey: "recentMeetingsDirs") ?? []).map { URL(fileURLWithPath: $0) }
    }

    /// Pass nil to go back to the default.
    public static func setMeetingsDir(_ url: URL?) {
        guard let url, url.standardizedFileURL != defaultMeetingsDir.standardizedFileURL else {
            store.removeObject(forKey: "meetingsDir"); return
        }
        store.set(url.path, forKey: "meetingsDir")
        var recent = (store.stringArray(forKey: "recentMeetingsDirs") ?? []).filter { $0 != url.path }
        recent.insert(url.path, at: 0)
        store.set(Array(recent.prefix(5)), forKey: "recentMeetingsDirs")
    }

    /// A chosen folder must already exist and be writable.
    public static func isUsableFolder(_ url: URL) -> Bool {
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue
            && FileManager.default.isWritableFile(atPath: url.path)
    }

    public static func ensureMeetingsDir() -> URL {
        let d = meetingsDir
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    public static func abbreviated(_ url: URL) -> String { (url.path as NSString).abbreviatingWithTildeInPath }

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

    /// How the microphone speaker is labeled in transcripts. Asked for on first launch.
    public static var userName: String {
        if let n = env["MEETPHREAK_NAME"], !safeName(n).isEmpty { return safeName(n) }
        let n = safeName(store.string(forKey: "userName") ?? "")
        return n.isEmpty ? "Me" : n
    }
    public static var hasUserName: Bool { !safeName(store.string(forKey: "userName") ?? "").isEmpty }
    public static func setUserName(_ name: String) { store.set(safeName(name), forKey: "userName") }

    /// One line, no colons (they would read as a second label), at most 40 characters.
    public static func safeName(_ raw: String) -> String {
        let cleaned = raw.unicodeScalars.map { CharacterSet.controlCharacters.union(.newlines).contains($0) || $0 == ":" ? " " : String($0) }.joined()
        return String(cleaned.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ").prefix(40))
    }

    public static var language: String { env["MEETPHREAK_LANG"] ?? "en" }

    /// The engine bundled inside the app, else (when developing) a Homebrew install.
    /// MEETPHREAK_ENGINE can point at a directory containing bin/whisper-cli.
    public static func whisperCLI() -> URL? {
        var candidates: [URL] = []
        if let e = env["MEETPHREAK_ENGINE"] { candidates.append(URL(fileURLWithPath: e).appendingPathComponent("bin/whisper-cli")) }
        if let r = Bundle.main.resourceURL { candidates.append(r.appendingPathComponent("engine/bin/whisper-cli")) }
        candidates += ["/opt/homebrew/bin/whisper-cli", "/usr/local/bin/whisper-cli"].map { URL(fileURLWithPath: $0) }
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0.path) }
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
