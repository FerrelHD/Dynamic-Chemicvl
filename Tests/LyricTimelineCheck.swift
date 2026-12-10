import Foundation

// Self-contained runnable check for LyricTimeline.
// swiftc Sources/DynamicIslandMac/LyricTimeline.swift Tests/LyricTimelineCheck.swift -o /tmp/ltc && /tmp/ltc

@main
struct LyricTimelineCheck {
    private static func expect(_ c: @autoclosure () -> Bool, _ m: String) { precondition(c(), "FAIL: \(m)") }
    static func L(_ t: Double, _ s: String) -> LyricLine { LyricLine(timestamp: t, text: s) }
    static func shape(_ ls: [LyricLine]) -> [String] { ls.map { $0.isInterlude ? "•@\(Int($0.timestamp))" : "\($0.text)@\(Int($0.timestamp))" } }

    static func main() {
        // Late start gets an intro break; long gap kept; short gap, doubled break and trailing break dropped.
        let raw = [L(12, "a"), L(15, ""), L(16, "b"), L(20, ""), L(21, ""), L(30, "c"), L(40, "")]
        expect(shape(LyricTimeline.normalize(raw)) == ["•@0", "a@12", "b@16", "•@20", "c@30"],
               "normalize: \(shape(LyricTimeline.normalize(raw)))")
        // Early start: no intro break.
        expect(shape(LyricTimeline.normalize([L(1, "a"), L(3, "b")])) == ["a@1", "b@3"], "no intro when singing starts early")

        let ls = [L(10, "a"), L(14, "b")]
        expect(LyricTimeline.progress(of: 0, in: ls, at: 12) == 0.5, "halfway through line")
        expect(LyricTimeline.progress(of: 0, in: ls, at: 9) == 0, "clamped before start")
        expect(LyricTimeline.progress(of: 1, in: ls, at: 16) == 0.5, "last line uses fallback length")
        expect(LyricTimeline.progress(of: 5, in: ls, at: 16) == 0, "out of range is 0")

        // Word-level timing & normalization preservation
        let plainLine = L(10, "plain")
        expect(!plainLine.hasWordTiming, "plain line hasWordTiming should be false")

        let word1 = LyricWord(start: 10.0, end: 11.0, text: "Look ")
        let word2 = LyricWord(start: 11.0, end: 11.0, text: "now")
        let wordLine = LyricLine(timestamp: 10.0, text: "Look now", words: [word1, word2])
        expect(wordLine.hasWordTiming, "word-timed line hasWordTiming should be true")
        expect(LyricTimeline.wordProgress(word1, at: 9.5) == 0, "wordProgress before start is 0")
        expect(LyricTimeline.wordProgress(word1, at: 10.5) == 0.5, "wordProgress at midpoint is 0.5")
        expect(LyricTimeline.wordProgress(word1, at: 11.5) == 1, "wordProgress after end is 1")
        expect(LyricTimeline.wordProgress(word2, at: 10.9) == 0, "zero-duration word before start is 0")
        expect(LyricTimeline.wordProgress(word2, at: 11.0) == 1, "zero-duration word at start is 1")

        let normalizedWords = LyricTimeline.normalize([wordLine])
        expect(normalizedWords.count == 2 && normalizedWords[0].isInterlude && normalizedWords[1].words == [word1, word2],
               "normalize preserves words on non-interlude lines")

        // Sweep runs (2-line wrapped text finishes line 1 before lighting line 2)
        expect(LyricTimeline.sweepRuns(for: "", progress: 0.5).isEmpty, "empty text gives no runs")
        expect(LyricTimeline.sweepRuns(for: "Hello", progress: -0.2) == [LyricFillRun(text: "Hello", fill: 0)],
               "progress <= 0 gives single unlit run")
        expect(LyricTimeline.sweepRuns(for: "Hello", progress: 1.5) == [LyricFillRun(text: "Hello", fill: 1)],
               "progress >= 1 gives single lit run")

        let longText = "When you try your best but you don't quite succeed" // 49 chars (wraps to 2 lines in UI)
        let midRuns = LyricTimeline.sweepRuns(for: longText, progress: 0.25)
        expect(midRuns.map(\.text).joined() == longText, "sweepRuns must preserve full text")
        expect(midRuns.count <= 8, "coalesced sweepRuns should stay compact, got \(midRuns.count)")
        for k in 1..<midRuns.count {
            expect(midRuns[k - 1].fill >= midRuns[k].fill, "fill must be non-increasing left-to-right")
        }
        var offset = 0
        for run in midRuns {
            let endOffset = offset + run.text.count
            if endOffset > longText.count / 2 && offset >= longText.count / 2 {
                expect(run.fill == 0, "trailing half (line 2) must stay unlit at 25% progress")
            }
            offset = endOffset
        }

        // fillRuns with word-level timing
        let w1 = LyricWord(start: 10.0, end: 11.0, text: "Look ")
        let w2 = LyricWord(start: 12.0, end: 13.0, text: "now ")
        let syncedWordLine = LyricLine(timestamp: 10.0, text: "Look now", words: [w1, w2])
        let wordLines = [syncedWordLine]

        let beforeRuns = LyricTimeline.fillRuns(of: 0, in: wordLines, at: 9.5)
        expect(beforeRuns == [LyricFillRun(text: "Look now", fill: 0)],
               "before first word must be single unlit run without trailing space: \(beforeRuns)")

        let midWordRuns = LyricTimeline.fillRuns(of: 0, in: wordLines, at: 10.5)
        expect(midWordRuns.map(\.text).joined() == "Look now",
               "mid-word runs must preserve trimmed text, got '\(midWordRuns.map(\.text).joined())'")
        expect((midWordRuns.first?.fill ?? 0) > 0, "first word must be partially lit at 10.5")
        expect(midWordRuns.last?.fill == 0 && (midWordRuns.last?.text.contains("now") ?? false),
               "second word must stay unlit at 10.5")

        let gapLines = [LyricLine(timestamp: 10.0, text: "First second", words: [
            LyricWord(start: 10.0, end: 10.5, text: "First "),
            LyricWord(start: 11.0, end: 11.5, text: "second ")
        ])]
        let gapRuns = LyricTimeline.fillRuns(of: 0, in: gapLines, at: 10.75)
        expect(gapRuns == [LyricFillRun(text: "First ", fill: 1), LyricFillRun(text: "second", fill: 0)],
               "gap between words keeps word1 lit and word2 unlit, got \(gapRuns)")

        // Mismatched words fall back cleanly to line.text without dropping spaces
        let mismatchedLine = LyricLine(timestamp: 10.0, text: "Hello world again", words: [
            LyricWord(start: 10.0, end: 11.0, text: "Helloworld")
        ])
        let fallbackRuns = LyricTimeline.fillRuns(of: 0, in: [mismatchedLine], at: 12.0)
        expect(fallbackRuns.map(\.text).joined() == "Hello world again",
               "mismatched words must fall back to line.text")
        print("LyricTimelineCheck OK")
    }
}
