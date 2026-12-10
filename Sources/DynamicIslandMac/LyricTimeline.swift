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

/// A contiguous slice of a lyric line with its sweep fill level (0 = unsung, 1 = sung).
public struct LyricFillRun: Equatable {
    public let text: String
    public let fill: Double

    public init(text: String, fill: Double) {
        self.text = text
        self.fill = fill
    }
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

    /// Splits `text` into coalesced character-sweep runs so wrapped lines fill sequentially.
    public static func sweepRuns(for text: String, progress: Double, edgeChars: Double = 4.0) -> [LyricFillRun] {
        guard !text.isEmpty else { return [] }
        let p = max(0, min(1, progress))
        if p <= 0 { return [LyricFillRun(text: text, fill: 0)] }
        if p >= 1 { return [LyricFillRun(text: text, fill: 1)] }

        let chars = Array(text)
        let edge = min(max(1.0, edgeChars), Double(chars.count))
        let head = p * (Double(chars.count) - 1.0 + edge)

        var runs: [LyricFillRun] = []
        var buffer = ""
        var currentFill: Double?
        for (i, ch) in chars.enumerated() {
            let f = max(0, min(1, (head - Double(i)) / edge))
            if currentFill == f {
                buffer.append(ch)
            } else {
                if let prevFill = currentFill { runs.append(LyricFillRun(text: buffer, fill: prevFill)) }
                buffer = String(ch)
                currentFill = f
            }
        }
        if let lastFill = currentFill, !buffer.isEmpty {
            runs.append(LyricFillRun(text: buffer, fill: lastFill))
        }
        return runs
    }

    /// Generates sweep runs for line `idx`, using word-level timings when they match `line.text`.
    public static func fillRuns(of idx: Int, in lines: [LyricLine], at position: Double, fallbackLength: Double = 4) -> [LyricFillRun] {
        guard lines.indices.contains(idx), !lines[idx].text.isEmpty else { return [] }
        let line = lines[idx]

        if line.hasWordTiming {
            let isOuterSpace: (Character) -> Bool = {
                $0.unicodeScalars.allSatisfy(CharacterSet.whitespacesAndNewlines.contains)
            }
            var pieces: [(text: String, word: LyricWord)] = []
            var trimmedLeading = false
            for w in line.words {
                var s = w.text
                if !trimmedLeading {
                    s = String(s.drop(while: isOuterSpace))
                    if s.isEmpty { continue }
                    trimmedLeading = true
                }
                pieces.append((s, w))
            }
            while let last = pieces.last {
                let trimmed = String(last.text.reversed().drop(while: isOuterSpace).reversed())
                if trimmed.isEmpty {
                    pieces.removeLast()
                } else {
                    pieces[pieces.count - 1].text = trimmed
                    break
                }
            }

            if !pieces.isEmpty && pieces.map(\.text).joined() == line.text {
                var out: [LyricFillRun] = []
                for (pieceText, word) in pieces {
                    let wp = wordProgress(word, at: position)
                    for run in sweepRuns(for: pieceText, progress: wp, edgeChars: 3.0) {
                        if let last = out.last, last.fill == run.fill {
                            out[out.count - 1] = LyricFillRun(text: last.text + run.text, fill: last.fill)
                        } else {
                            out.append(run)
                        }
                    }
                }
                return out
            }
        }

        return sweepRuns(for: line.text, progress: progress(of: idx, in: lines, at: position, fallbackLength: fallbackLength))
    }
}
