import Foundation

// Self-contained runnable check for TitleMatching, MediaService metadata parsing, and LyricsService matching/fallbacks.

@main
struct MediaLyricsCheck {
    private static func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
        precondition(condition(), "FAIL: \(message)")
    }

    static func main() {
        // 1. URL query encoding must escape '&', '+', '#'
        let encoded = TitleMatching.urlQueryEncode("Simon & Garfunkel + #1")
        expect(!encoded.contains("&") && !encoded.contains("+") && !encoded.contains("#"),
               "Special URL chars must be percent-encoded, got: \(encoded)")
        expect(encoded.contains("%26") && encoded.contains("%2B") && encoded.contains("%23"),
               "Expected %26/%2B/%23 in \(encoded)")

        // 2. TitleMatching.core strips brackets, feat, and edition suffixes
        expect(TitleMatching.core("Blinding Lights - Single Version") == "blinding lights", "Strip - Single Version")
        expect(TitleMatching.core("Yellow - Remastered 2011") == "yellow", "Strip - Remastered 2011")
        expect(TitleMatching.core("Love Story (Taylor's Version)") == "love story", "Strip (Taylor's Version)")
        expect(TitleMatching.core("Song Title - Taylor's Version") == "song title", "Strip - Taylor's Version")
        expect(TitleMatching.core("Nightcall (Slowed + Reverb) [Cover]") == "nightcall", "Strip unofficial brackets")

        // 3. MediaService.splitArtistAndTitle preserves valid artist when title has edition suffix or "by"
        let taylor = MediaService.splitArtistAndTitle(rawTitle: "Love Story - Taylor's Version", rawArtist: "Taylor Swift")
        expect(taylor.artist == "Taylor Swift" && taylor.title == "Love Story - Taylor's Version",
               "Valid artist must not be overwritten by Love Story, got artist=\(taylor.artist) title=\(taylor.title)")

        let standByMe = MediaService.splitArtistAndTitle(rawTitle: "Stand by Me", rawArtist: "Ben E. King")
        expect(standByMe.artist == "Ben E. King" && standByMe.title == "Stand by Me",
               "'Stand by Me' must not split on 'by', got artist=\(standByMe.artist) title=\(standByMe.title)")

        let ytGeneric = MediaService.splitArtistAndTitle(rawTitle: "NIKI - Lowkey (Slowed + Reverb) [Lyrics]", rawArtist: "YouTube Music")
        expect(ytGeneric.artist == "NIKI" && ytGeneric.title == "Lowkey",
               "Generic YouTube Music artist should split cleanly, got artist=\(ytGeneric.artist) title=\(ytGeneric.title)")

        let ytChannel = MediaService.splitArtistAndTitle(rawTitle: "NIKI - Lowkey (Cover)", rawArtist: "CloudLyrics")
        expect(ytChannel.artist == "NIKI" && ytChannel.title == "Lowkey",
               "Channel upload 'Artist - Title' should extract NIKI and Lowkey, got artist=\(ytChannel.artist) title=\(ytChannel.title)")

        let ytUnofficialClean = MediaService.cleanVideoTitle("Glue Song (Sped Up) [Cover] (Terjemahan Indonesia)")
        expect(ytUnofficialClean == "Glue Song", "Unofficial tags must be cleaned, got: \(ytUnofficialClean)")

        // 4. LyricsService.queryVariants cleans swapped and versioned pairs
        let variants = LyricsService.queryVariants(title: "Lowkey (Slowed + Reverb)", artist: "NIKI")
        expect(variants.contains(where: { $0.title == "Lowkey" && $0.artist == "NIKI" }),
               "Variants should include cleaned title, got: \(variants)")

        // 5. LyricsService.pickLines: synced preferred over plain, channel-tolerant duration match, and plain fallback
        let mockItems: [[String: Any]] = [
            [
                "trackName": "Glue Song",
                "artistName": "beabadoobee",
                "duration": 136.0,
                "plainLyrics": "I've never known someone like you\nTangled in love"
            ]
        ]
        let plainFallback = LyricsService.pickLines(mockItems, title: "Glue Song", artist: "", duration: 138.0, allowPlain: true)
        expect(plainFallback != nil && plainFallback?.isSynced == false && plainFallback?.lines.count == 2,
               "Plain fallback with tight duration match should succeed with isSynced == false")

        let plainRejectedWhenTooFar = LyricsService.pickLines(mockItems, title: "Glue Song", artist: "", duration: 180.0, allowPlain: true)
        expect(plainRejectedWhenTooFar == nil, "Artist-less match must reject duration diff > 3s")

        let plainRejectedAt4s = LyricsService.pickLines(mockItems, title: "Glue Song", artist: "", duration: 140.0, allowPlain: true)
        expect(plainRejectedAt4s == nil, "Artist-less match must reject 4s duration diff (> 3s)")

        let syncedPreferredItems: [[String: Any]] = [
            [
                "trackName": "Glue Song",
                "artistName": "beabadoobee",
                "duration": 136.0,
                "plainLyrics": "Plain only"
            ],
            [
                "trackName": "Glue Song",
                "artistName": "beabadoobee",
                "duration": 137.0,
                "syncedLyrics": "[00:05.00]I've never known someone like you"
            ]
        ]
        let syncedHit = LyricsService.pickLines(syncedPreferredItems, title: "Glue Song", artist: "beabadoobee", duration: 136.0, allowPlain: true)
        expect(syncedHit != nil && syncedHit?.isSynced == true && syncedHit?.lines.first(where: { !$0.isInterlude })?.text == "I've never known someone like you",
               "Synced lyrics must take precedence over plain lyrics")

        // 6. Artist matching prevents short-name false substring collisions while supporting collaborations
        expect(!TitleMatching.artistsMatch("IU", "Stadium"), "IU must not match Stadium")
        expect(!TitleMatching.artistsMatch("V", "Avril Lavigne"), "V must not match Avril Lavigne")
        expect(!TitleMatching.artistsMatch("Sia", "Fantasia"), "Sia must not match Fantasia")
        expect(!TitleMatching.artistsMatch("Ed", "Zedd"), "Ed must not match Zedd")
        expect(TitleMatching.artistsMatch("V", "V, Park Hyo Shin"), "V must match collaboration list")
        expect(TitleMatching.artistsMatch("IU (아이유)", "IU"), "IU (아이유) must match IU")
        expect(TitleMatching.artistsMatch("TaylorSwift", "Taylor Swift"), "CamelCase handle must match spaced artist")
        expect(TitleMatching.artistsMatch("ROSÉ & Bruno Mars", "Bruno Mars"), "Ampersand collaboration must match")
        expect(TitleMatching.artistsMatch("Alan Walker x Imanbek", "Alan Walker"), "x collaboration must match")

        // 7. Version tag extraction only inspects bracketed/dash tags, not real title words
        expect(TitleMatching.versionTags("Creep (Acoustic)") == ["acoustic"], "Should extract acoustic tag")
        expect(TitleMatching.versionTags("Creep [Live] - Remix") == ["live", "remix"], "Should extract live and remix tags")
        expect(TitleMatching.versionTags("Song - Slowed + Reverb") == ["slowed"], "Should extract slowed tag")
        expect(TitleMatching.versionTags("Live Forever").isEmpty, "Real title 'Live Forever' must have no version tags")
        expect(TitleMatching.versionTags("Cover Me").isEmpty, "Real title 'Cover Me' must have no version tags")

        // 8. MediaService artist sanitization and album-aware title splitting
        expect(MediaService.cleanArtistName("TaylorSwiftVEVO") == "Taylor Swift",
               "TaylorSwiftVEVO should become Taylor Swift, got: \(MediaService.cleanArtistName("TaylorSwiftVEVO"))")
        expect(MediaService.cleanArtistName("Maverick City Music") == "Maverick City Music",
               "Maverick City Music must not be stripped, got: \(MediaService.cleanArtistName("Maverick City Music"))")

        let queenMix = MediaService.splitArtistAndTitle(rawTitle: "Bohemian Rhapsody - 2011 Mix", rawArtist: "Queen", album: "A Night At The Opera")
        expect(queenMix.artist == "Queen" && queenMix.title == "Bohemian Rhapsody - 2011 Mix",
               "Structured album must preserve Queen & 2011 Mix, got artist=\(queenMix.artist) title=\(queenMix.title)")

        let creepAcoustic = MediaService.splitArtistAndTitle(rawTitle: "Creep (Acoustic)", rawArtist: "Radiohead", album: "My Iron Lung")
        expect(creepAcoustic.artist == "Radiohead" && creepAcoustic.title == "Creep (Acoustic)",
               "Structured album must preserve (Acoustic), got artist=\(creepAcoustic.artist) title=\(creepAcoustic.title)")

        // 9. LyricsService.pickLines scoring: duration completeness, version tags, karaoke rejection, and album tie-breaking
        let missingDurVsKnown: [[String: Any]] = [
            ["trackName": "Yellow", "artistName": "Coldplay", "duration": 0.0, "syncedLyrics": "[00:01.00]Wrong zero duration"],
            ["trackName": "Yellow", "artistName": "Coldplay", "duration": 267.0, "syncedLyrics": "[00:01.00]Look at the stars"]
        ]
        let pickedKnownDur = LyricsService.pickLines(missingDurVsKnown, title: "Yellow", artist: "Coldplay", duration: 268.0)
        expect(pickedKnownDur?.lines.first?.text == "Look at the stars", "Known duration must beat missing duration 0")

        let versionCandidates: [[String: Any]] = [
            ["trackName": "Creep (Karaoke)", "artistName": "Radiohead", "duration": 238.0, "syncedLyrics": "[00:01.00]Karaoke"],
            ["trackName": "Creep (Acoustic)", "artistName": "Radiohead", "duration": 238.5, "syncedLyrics": "[00:01.00]Acoustic"],
            ["trackName": "Creep", "artistName": "Radiohead", "duration": 240.0, "syncedLyrics": "[00:01.00]Studio"]
        ]
        let pickedStudio = LyricsService.pickLines(versionCandidates, title: "Creep", artist: "Radiohead", duration: 238.0)
        expect(pickedStudio?.lines.first?.text == "Studio", "Studio query must prefer Studio over closer-duration Acoustic and reject Karaoke")

        let pickedAcoustic = LyricsService.pickLines(versionCandidates, title: "Creep (Acoustic)", artist: "Radiohead", duration: 239.0)
        expect(pickedAcoustic?.lines.first?.text == "Acoustic", "Acoustic query must prefer Acoustic over Studio")

        let albumTieCandidates: [[String: Any]] = [
            ["trackName": "Track X", "artistName": "Artist Y", "albumName": "Wrong Album", "duration": 200.0, "syncedLyrics": "[00:01.00]Wrong album"],
            ["trackName": "Track X", "artistName": "Artist Y", "albumName": "Right Album", "duration": 200.0, "syncedLyrics": "[00:01.00]Right album"]
        ]
        let pickedAlbum = LyricsService.pickLines(albumTieCandidates, title: "Track X", artist: "Artist Y", album: "Right Album", duration: 200.0)
        expect(pickedAlbum?.lines.first?.text == "Right album", "Matching album must break equal-duration ties")

        print("✅ All Media & Lyrics checks passed!")
    }
}
