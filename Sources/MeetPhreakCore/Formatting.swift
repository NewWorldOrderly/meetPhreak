import Foundation

public enum Formatting {
    /// How each speaker is named in the transcript.
    public struct Labels {
        public var you: String
        public var others: String
        public init(you: String = "Me", others: String = "Others") { self.you = you; self.others = others }
        func name(_ s: Speaker) -> String { s == .you ? you : others }
    }

    public static func hms(_ t: TimeInterval) -> String {
        let total = Int(max(0, t))
        return String(format: "%02d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
    }

    /// The transcript, written to be pasted into ChatGPT or Claude: a short header that says what the file
    /// is and who is who, then one plain line per turn. No markup, so no tokens are wasted on it.
    public static func transcript(_ segments: [Segment], title: String, duration: TimeInterval,
                                  date: String, labels: Labels = Labels()) -> String {
        var out = "# \(title)\n\n"
        out += "Date: \(date)\n"
        out += "Duration: \(hms(duration))\n"
        out += "Participants: \(labels.you) (microphone); \(labels.others) (everyone else on the call, from system audio)\n"
        out += "Note: Automatic speech-to-text transcript, so it may contain errors. Speaker labels come from the audio source, "
        out += "not voice identification, so \"\(labels.others)\" may be more than one person.\n\n"
        for s in Merge.coalesce(segments) {
            out += "[\(hms(s.start))] \(labels.name(s.speaker)): \(s.text)\n"
        }
        return out
    }
}
