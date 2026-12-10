import Foundation

/// A single word or syllable within a synced lyric line.
public struct LyricWord: Equatable {
    public let start: Double
    public let end: Double
    public let text: String

    public init(start: Double, end: Double, text: String) {
        self.start = start
        self.end = end
        self.text = text
    }
}

public struct LyricLine: Identifiable, Equatable {
    public let id = UUID()
    public let timestamp: Double
    public let text: String
    public let words: [LyricWord]

    public init(timestamp: Double, text: String, words: [LyricWord] = []) {
        self.timestamp = timestamp
        self.text = text
        self.words = words
    }

    /// Empty text = instrumental break, drawn as Apple-Music-style "• • •".
    public var isInterlude: Bool { text.isEmpty }
    public var hasWordTiming: Bool { !words.isEmpty }
}

// MARK: - Lyric timing helpers (pure, Foundation-only so Tests/LyricTimelineCheck.swift compiles it alone)
public enum LyricTimeline {
    /// Breaks shorter than this aren't worth a dots row.
    public static let minInterlude: Double = 3.0

    /// Keeps only meaningful breaks: adds an intro break when singing starts late, drops short or
    /// repeated breaks and a trailing one.
    public static func normalize(_ sorted: [LyricLine]) -> [LyricLine] {
        var out: [LyricLine] = []
        if let first = sorted.first(where: { !$0.isInterlude }), first.timestamp >= minInterlude {
            out.append(LyricLine(timestamp: 0, text: ""))
        }
        for (i, line) in sorted.enumerated() {
            if line.isInterlude {
                guard let next = sorted[(i + 1)...].first(where: { !$0.isInterlude }),
                      next.timestamp - line.timestamp >= minInterlude,
                      out.last.map({ !$0.isInterlude }) ?? false else { continue }
            }
            out.append(line)
        }
        return out
    }

    /// 0...1 progress through line `idx` (until the next line starts). Last line uses `fallbackLength`.
    public static func progress(of idx: Int, in lines: [LyricLine], at position: Double, fallbackLength: Double = 4) -> Double {
        guard lines.indices.contains(idx) else { return 0 }
        let start = lines[idx].timestamp
        let end = idx + 1 < lines.count ? lines[idx + 1].timestamp : start + fallbackLength
        guard end > start else { return 1 }
        return max(0, min(1, (position - start) / (end - start)))
    }

    /// 0...1 progress through a word or syllable at `position`.
    public static func wordProgress(_ word: LyricWord, at position: Double) -> Double {
        guard word.end > word.start else { return position >= word.start ? 1 : 0 }
        return max(0, min(1, (position - word.start) / (word.end - word.start)))
    }
}
