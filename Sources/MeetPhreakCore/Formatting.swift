import Foundation

public enum Formatting {
    public static func hms(_ t: TimeInterval) -> String {
        let total = Int(max(0, t))
        return String(format: "%02d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
    }

    public static func srtTime(_ t: TimeInterval) -> String {
        let ms = Int((max(0, t) * 1000).rounded())
        return String(format: "%02d:%02d:%02d,%03d", ms / 3_600_000, (ms % 3_600_000) / 60_000, (ms % 60_000) / 1000, ms % 1000)
    }

    public static func markdown(_ segments: [Segment], title: String, duration: TimeInterval, date: String? = nil) -> String {
        var out = "# \(title)\n\n"
        if let date { out += "Date: \(date)\n" }
        out += "Duration: \(hms(duration))\n\n"
        for s in Merge.coalesce(segments) {
            out += "**[\(hms(s.start))] \(s.speaker.rawValue):** \(s.text)\n\n"
        }
        return out
    }

    public static func plainText(_ segments: [Segment]) -> String {
        Merge.coalesce(segments).map { "[\(hms($0.start))] \($0.speaker.rawValue): \($0.text)" }.joined(separator: "\n") + "\n"
    }

    public static func srt(_ segments: [Segment]) -> String {
        segments.enumerated().map { i, s in
            "\(i + 1)\n\(srtTime(s.start)) --> \(srtTime(max(s.end, s.start + 0.5)))\n\(s.speaker.rawValue): \(s.text)\n"
        }.joined(separator: "\n")
    }
}
