import Foundation

// Self-contained runnable check for PlaybackSync.
// swiftc Sources/DynamicIslandMac/PlaybackSync.swift Tests/PlaybackSyncCheck.swift -o /tmp/pbs && /tmp/pbs

@main
struct PlaybackSyncCheck {
    private static func expect(_ c: @autoclosure () -> Bool, _ m: String) { precondition(c(), "FAIL: \(m)") }

    static func main() {
        typealias D = PlaybackSync.Decision
        // Stale report right after seeking to 90s while the player still says 30s: hold, don't snap back.
        expect(PlaybackSync.decide(estimated: 91, reported: 30, sinceSeek: 1.2, seekPending: true, trackChanged: false, isPlaying: true)
               == D(resyncAnchor: false, seekStillPending: true), "stale report during seek is ignored (old 0.8s guard would snap back)")
        // Player catches up near our estimate: seek settles, small drift doesn't force resync.
        expect(PlaybackSync.decide(estimated: 91.5, reported: 91.2, sinceSeek: 1.4, seekPending: true, trackChanged: false, isPlaying: true)
               == D(resyncAnchor: false, seekStillPending: false), "matching report settles the seek")
        // Player never confirms: give up after holdLimit and trust it.
        expect(PlaybackSync.decide(estimated: 93, reported: 30, sinceSeek: 2.6, seekPending: true, trackChanged: false, isPlaying: true)
               == D(resyncAnchor: true, seekStillPending: false), "hold expires and resyncs")
        // Track change always wins.
        expect(PlaybackSync.decide(estimated: 91, reported: 0, sinceSeek: 0.3, seekPending: true, trackChanged: true, isPlaying: true)
               == D(resyncAnchor: true, seekStillPending: false), "track change resyncs immediately")
        // Normal playback: tiny drift ignored, real drift resyncs.
        expect(!PlaybackSync.decide(estimated: 50, reported: 50.3, sinceSeek: 99, seekPending: false, trackChanged: false, isPlaying: true).resyncAnchor, "small drift ignored")
        expect(PlaybackSync.decide(estimated: 50, reported: 52, sinceSeek: 99, seekPending: false, trackChanged: false, isPlaying: true).resyncAnchor, "big drift resyncs")

        let t0 = Date()
        expect(PlaybackSync.position(anchor: 10, anchorTime: t0, now: t0.addingTimeInterval(2.5), isPlaying: true, duration: 100) == 12.5, "extrapolates while playing")
        expect(PlaybackSync.position(anchor: 10, anchorTime: t0, now: t0.addingTimeInterval(2.5), isPlaying: false, duration: 100) == 10, "frozen when paused")
        expect(PlaybackSync.position(anchor: 99, anchorTime: t0, now: t0.addingTimeInterval(5), isPlaying: true, duration: 100) == 100, "clamped to duration")
        // Values from a real probe: browser video, raw 3.11s, timestamp 45s old, duration 94.51s.
        expect(abs(PlaybackSync.extrapolate(elapsed: 3.11, timestampAge: 45.12, rate: 1, duration: 94.51) - 48.23) < 0.01, "extrapolates from an old timestamp")
        // Timestamp older than the track (looping video): wrap instead of falling back to stale 3.11.
        expect(abs(PlaybackSync.extrapolate(elapsed: 3.11, timestampAge: 100, rate: 1, duration: 94.51) - 8.60) < 0.01, "wraps looping media")
        expect(PlaybackSync.extrapolate(elapsed: 3.11, timestampAge: 100, rate: 0, duration: 94.51) == 3.11, "paused keeps raw elapsed")
        expect(PlaybackSync.extrapolate(elapsed: 3.11, timestampAge: nil, rate: 1, duration: 94.51) == 3.11, "no timestamp keeps raw elapsed")
        expect(PlaybackSync.position(anchor: 42, anchorTime: t0, now: t0.addingTimeInterval(-5), isPlaying: true, duration: 100) == 42,
               "stale clock before anchorTime must not pull position backward")
        print("PlaybackSyncCheck OK")
    }
}
