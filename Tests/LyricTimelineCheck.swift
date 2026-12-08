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
        print("LyricTimelineCheck OK")
    }
}
