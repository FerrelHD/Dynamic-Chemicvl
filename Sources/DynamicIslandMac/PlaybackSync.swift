import Foundation

// MARK: - Playback position sync (pure, Foundation-only so Tests/PlaybackSyncCheck.swift compiles it alone)
public enum PlaybackSync {
    /// After a seek the player keeps reporting the old position for a while (Music/Spotify: often >1s).
    /// While a seek is pending, reports far from our estimate are treated as stale; the seek settles once
    /// a report lands near the estimate, or after `holdLimit` seconds as a fallback.
    public static let holdLimit: TimeInterval = 2.5
    public static let settleTolerance: Double = 1.0
    public static let driftTolerance: Double = 0.6

    public struct Decision: Equatable {
        public let resyncAnchor: Bool
        public let seekStillPending: Bool
    }

    public static func decide(estimated: Double, reported: Double, sinceSeek: TimeInterval,
                              seekPending: Bool, trackChanged: Bool, isPlaying: Bool) -> Decision {
        let drift = abs(estimated - reported)
        let pending = seekPending && !trackChanged && drift >= settleTolerance && sinceSeek < holdLimit
        let resync = !pending && (trackChanged || !isPlaying || drift > driftTolerance)
        return Decision(resyncAnchor: resync, seekStillPending: pending)
    }

    /// Now-playing position from a MediaRemote report. Browsers and some players only re-report on
    /// play/pause/seek, so the timestamp can be older than the whole track; a looping video then wraps.
    /// (The old `delta < duration` guard fell back to the stale raw elapsed and yanked the bar to the start.)
    public static func extrapolate(elapsed: Double, timestampAge: TimeInterval?, rate: Double, duration: Double) -> Double {
        guard rate > 0, let age = timestampAge, age > 0 else { return elapsed }
        let pos = elapsed + age * rate
        guard duration > 0, pos >= duration else { return pos }
        return pos.truncatingRemainder(dividingBy: duration)
    }

    /// Position extrapolated from the anchor, clamped to [0, duration].
    public static func position(anchor: Double, anchorTime: Date, now: Date, isPlaying: Bool, duration: Double) -> Double {
        let elapsed = isPlaying ? max(0, now.timeIntervalSince(anchorTime)) : 0
        return max(0, min(max(0.1, duration), anchor + elapsed))
    }
}
