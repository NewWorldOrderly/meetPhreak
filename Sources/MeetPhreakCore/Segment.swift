import Foundation

public enum Speaker: String, Codable {
    case you = "You"
    case them = "Them"
}

public struct Segment: Codable, Equatable {
    public var start: TimeInterval
    public var end: TimeInterval
    public var speaker: Speaker
    public var text: String

    public init(start: TimeInterval, end: TimeInterval, speaker: Speaker, text: String) {
        self.start = start; self.end = end; self.speaker = speaker; self.text = text
    }
}

public enum Merge {
    /// Placeholder text whisper emits for silence or noise; never useful in a transcript.
    static let noise: Set<String> = ["[BLANK_AUDIO]", "[SILENCE]", "[MUSIC]", "[NOISE]", "(silence)"]

    public static func clean(_ segments: [Segment]) -> [Segment] {
        segments.compactMap { s in
            var s = s
            s.text = s.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if s.text.isEmpty || noise.contains(s.text) { return nil }
            return s
        }
    }

    public static func merge(_ a: [Segment], _ b: [Segment]) -> [Segment] {
        (clean(a) + clean(b)).sorted {
            $0.start != $1.start ? $0.start < $1.start : $0.speaker.rawValue < $1.speaker.rawValue
        }
    }

    /// Joins consecutive segments from the same speaker when the pause between them is short.
    public static func coalesce(_ segments: [Segment], maxGap: TimeInterval = 3) -> [Segment] {
        var out: [Segment] = []
        for s in segments {
            if var last = out.last, last.speaker == s.speaker, s.start - last.end <= maxGap {
                last.end = max(last.end, s.end)
                last.text += " " + s.text
                out[out.count - 1] = last
            } else {
                out.append(s)
            }
        }
        return out
    }
}
