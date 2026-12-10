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
        print("LyricTimelineCheck OK")
    }
}
