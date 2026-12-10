import Foundation

public struct LyricsResult {
    public let lines: [LyricLine]
    public let isSynced: Bool
    public var hasWordSync: Bool { isSynced && lines.contains(where: \.hasWordTiming) }

    public init(lines: [LyricLine], isSynced: Bool) {
        self.lines = lines
        self.isSynced = isSynced
    }
}

public class LyricsService {
    public static let shared = LyricsService()
    
    private var lyricsCache: [String: LyricsResult] = [:]
    private var missUntil: [String: Date] = [:]      // lagu yang pasti tidak ada di LRCLIB (disimpan sementara)
    private var inFlightCallbacks: [String: [(Result<LyricsResult, Error>) -> Void]] = [:] // antrean callback per request
    private var latestKey = ""                       // permintaan terbaru; hasil permintaan lama tidak dikirim ke UI
    private var offsets: [String: Double] = UserDefaults.standard.dictionary(forKey: "LyricsUserOffsets") as? [String: Double] ?? [:]
    private let cacheLock = NSLock()
    
    // Pre-compiled regular expressions for high-performance audio metadata parsing
    private static let bracketRegex = try? NSRegularExpression(
        pattern: #"\s*[\(\[][^\)\]]*\b(?:official|video|audio|visualizer|lyrics?|lirik|mv|m\/v|hd|4k|feat|ft|dance practice|performance video|special clip|slowed|sped\s*up|speed\s*up|reverb|nightcore|cover|unreleased|demo|acoustic|live|tiktok|terjemahan|sub\s*(?:indo|eng)|(?:indo|eng)\s*sub|color\s*coded|instrumental|karaoke|8d|prod\.?\s*(?:by)?)\b[^\)\]]*[\)\]]"#,
        options: .caseInsensitive
    )
    private static let trailingVideoRegex = try? NSRegularExpression(
        pattern: #"(?i)\s*(?:performance\s*video|music\s*video|special\s*clip|dance\s*practice|official\s*(?:music\s*video|mv|video|audio)|m\/v|mv|audio|lyrics|slowed\s*(?:[+&]\s*reverb)?|sped\s*up|speed\s*up|nightcore)\s*$"#,
        options: []
    )
    private static let koreanRegex = try? NSRegularExpression(
        pattern: #"\s*\([^)]*[\uac00-\ud7a3]+[^)]*\)"#,
        options: []
    )
    
    private static let lrcTimeTag = try? NSRegularExpression(
        pattern: #"\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]"#
    )
    private static let lrcOffsetTag = try? NSRegularExpression(
        pattern: #"^\[offset:\s*([+-]?\d+)\s*\]"#,
        options: .caseInsensitive
    )
    
    private func cachedResult(_ key: String) -> LyricsResult? {
        self.cacheLock.lock()
        defer { self.cacheLock.unlock() }
        return self.lyricsCache[key]
    }

    private func storeResult(_ key: String, _ result: LyricsResult) {
        self.cacheLock.lock()
        if self.lyricsCache.count >= 100 { self.lyricsCache.removeAll() }   // batas kecil agar memori tetap ringan
        self.lyricsCache[key] = result
        self.cacheLock.unlock()
    }
    
    private func makeURL(_ base: String, _ params: [(String, String)]) -> URL? {
        let query = params.map { key, value -> String in
            "\(key)=\(TitleMatching.urlQueryEncode(value))"
        }.joined(separator: "&")
        return URL(string: "\(base)?\(query)")
    }

    private func getJSON(_ url: URL?, timeout: TimeInterval = 4, _ done: @escaping (Any?, Int) -> Void) {
        guard let url = url else { done(nil, 0); return }
        var req = URLRequest(url: url)
        req.setValue("DynamicIslandMac/1.0 (Macintosh; Intel Mac OS X 12_7_6)", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = timeout
        URLSession.shared.dataTask(with: req) { data, response, _ in
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard let data = data,
                  code == 200,
                  let obj = try? JSONSerialization.jsonObject(with: data) else { done(nil, code); return }
            done(obj, code)
        }.resume()
    }
    
    public static func cleanTrackTitle(_ raw: String) -> String {
        var title = raw
        
        // 1. Strip brackets and parentheses containing video/audio keywords
        if let regex = bracketRegex {
            title = regex.stringByReplacingMatches(in: title, options: [], range: NSRange(location: 0, length: title.utf16.count), withTemplate: "")
        }
        // 2. Strip trailing video keywords
        if let regex = trailingVideoRegex {
            title = regex.stringByReplacingMatches(in: title, options: [], range: NSRange(location: 0, length: title.utf16.count), withTemplate: "")
        }
        // 3. Strip non-Latin/Korean transliteration in parentheses, e.g. "(뉴진스)"
        if let regex = koreanRegex {
            title = regex.stringByReplacingMatches(in: title, options: [], range: NSRange(location: 0, length: title.utf16.count), withTemplate: "")
        }
        // Apostrof sengaja dipertahankan agar tidak merusak kata seperti "Don't"
        return title.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    // MARK: - Offset manual per lagu
    
    /// Kunci yang sama dengan yang dipakai cache lirik, agar offset menempel ke lagu + versi (durasi) yang diputar.
    public static func trackKey(title: String, artist: String, album: String = "", duration: Double) -> String {
        let clean = cleanTrackTitle(title)
        let dur = (duration.isFinite && duration > 0) ? duration : 0
        let normAlbum = TitleMatching.core(album)
        if normAlbum.isEmpty {
            return "\(clean.lowercased())|\(artist.lowercased())|\(Int(dur))"
        }
        return "\(clean.lowercased())|\(artist.lowercased())|\(normAlbum)|\(Int(dur))"
    }
    
    public func userOffset(forKey key: String) -> Double {
        self.cacheLock.lock()
        defer { self.cacheLock.unlock() }
        return self.offsets[key] ?? 0
    }
    
    public func setUserOffset(_ value: Double, forKey key: String) {
        self.cacheLock.lock()
        if value == 0 { self.offsets[key] = nil } else { self.offsets[key] = value }
        UserDefaults.standard.set(self.offsets, forKey: "LyricsUserOffsets")
        self.cacheLock.unlock()
    }
    
    // MARK: - Pencocokan dengan skor
    
    struct ScoredMatch {
        let result: LyricsResult
        let score: Double
        let durationDiff: Double
        let tagsMatch: Bool
    }

    /// Judul + artis harus cocok. Kandidat diberi skor gabungan dari selisih durasi, tag versi/aransemen, dan kecocokan album/judul/artis.
    static func pickLines(_ items: [[String: Any]], title: String, artist: String, album: String = "", duration: Double, allowPlain: Bool = false) -> LyricsResult? {
        pickScored(items, title: title, artist: artist, album: album, duration: duration, allowPlain: allowPlain)?.result
    }

    static func pickScored(_ items: [[String: Any]], title: String, artist: String, album: String = "", duration: Double, allowPlain: Bool = false) -> ScoredMatch? {
        let wantTitle = TitleMatching.core(title)
        guard !wantTitle.isEmpty else { return nil }
        let needArtist = !artist.isEmpty
        // Tanpa artis DAN tanpa durasi tidak ada cukup bukti: lebih baik tidak cocok sama sekali.
        if !needArtist && duration <= 0 { return nil }
        let wantAlbum = TitleMatching.core(album)
        let hasAlbum = !wantAlbum.isEmpty
        let maxGap: Double = needArtist ? (hasAlbum ? 20 : 45) : 3
        let wantTags = TitleMatching.versionTags(title)
        let wantNormTitle = TitleMatching.normalize(title)
        let wantNormArtist = TitleMatching.normalize(artist)

        var bestSynced: ScoredMatch?
        var bestPlain: ScoredMatch?

        for entry in items {
            if (entry["instrumental"] as? Bool) == true { continue }
            let entryTrack = entry["trackName"] as? String ?? ""
            guard TitleMatching.core(entryTrack) == wantTitle else { continue }
            let entryArtist = entry["artistName"] as? String ?? ""
            if needArtist {
                guard TitleMatching.artistsMatch(entryArtist, artist) else { continue }
            }
            let d = (entry["duration"] as? NSNumber)?.doubleValue ?? 0
            let diff: Double
            if duration > 0 {
                if d > 0 {
                    diff = abs(d - duration)
                    guard diff <= maxGap else { continue }
                } else {
                    if !needArtist { continue }
                    // Penalti untuk kandidat tanpa durasi agar tidak mengalahkan kandidat dengan durasi cocok
                    diff = maxGap + 10
                }
            } else {
                if !needArtist && d <= 0 { continue }
                diff = 0
            }

            let entryTags = TitleMatching.versionTags(entryTrack)
            if (entryTags.contains("karaoke") || entryTags.contains("instrumental"))
                && !wantTags.contains("karaoke") && !wantTags.contains("instrumental") {
                continue
            }
            let tagMismatchCount = entryTags.symmetricDifference(wantTags).count
            var score = diff + 25.0 * Double(tagMismatchCount)

            let entryAlbum = entry["albumName"] as? String ?? ""
            if hasAlbum && TitleMatching.core(entryAlbum) == wantAlbum { score -= 4.0 }
            if !wantNormTitle.isEmpty && TitleMatching.normalize(entryTrack) == wantNormTitle { score -= 2.0 }
            if needArtist && !wantNormArtist.isEmpty && TitleMatching.normalize(entryArtist) == wantNormArtist { score -= 1.5 }
            let tagsMatch = (tagMismatchCount == 0)

            if let synced = entry["syncedLyrics"] as? String, !synced.isEmpty {
                let parsed = parseLRC(synced)
                if !parsed.isEmpty && (bestSynced == nil || score < bestSynced!.score) {
                    bestSynced = ScoredMatch(result: LyricsResult(lines: parsed, isSynced: true),
                                             score: score, durationDiff: diff, tagsMatch: tagsMatch)
                }
            } else if allowPlain, let plain = entry["plainLyrics"] as? String, !plain.isEmpty {
                let parsed = parsePlain(plain)
                if !parsed.isEmpty && (bestPlain == nil || score < bestPlain!.score) {
                    bestPlain = ScoredMatch(result: LyricsResult(lines: parsed, isSynced: false),
                                            score: score, durationDiff: diff, tagsMatch: tagsMatch)
                }
            }
        }

        if let chosen = bestSynced { return chosen }
        if allowPlain, let chosen = bestPlain { return chosen }
        return nil
    }

    static func parsePlain(_ plain: String) -> [LyricLine] {
        plain.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { LyricLine(timestamp: 0, text: $0) }
    }
    
    // MARK: - Varian query (dicoba berurutan, berhenti di yang pertama berhasil)

    private static func stripVersionTags(_ raw: String) -> String {
        var simple = cleanTrackTitle(raw)
        simple = simple.replacingOccurrences(
            of: #"(?i)\s*[\(\[]?\s*(?:feat|ft|featuring)\.?\s[^\)\]]*[\)\]]?"#,
            with: "", options: .regularExpression)
        simple = simple.replacingOccurrences(
            of: #"(?i)\s*[\(\[]\s*with\s+[^\)\]]*[\)\]]"#,
            with: "", options: .regularExpression)
        simple = simple.replacingOccurrences(
            of: #"(?i)\s*[-–—]\s*(?:(?:\d{4}\s+)?(?:digital\s+)?remaster(?:ed)?(?:\s+\d{4})?|(?:\d{4}\s+)?mix\b.*|single\s+version|radio\s+edit|album\s+version|taylor'?s\s+version|mono|stereo|acoustic(?:\s+version)?|live(?:\s+.*)?|demo|slowed.*|sped\s*up.*|speed\s*up.*|remix.*|extended.*|unplugged.*|stripped.*|tv\s+size.*|edit\b.*|from\s+.*)$"#,
            with: "", options: .regularExpression)
        let noBrackets = simple.replacingOccurrences(of: #"\s*[\(\[][^\)\]]*[\)\]]"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !noBrackets.isEmpty { simple = noBrackets }
        return simple.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    static func queryVariants(title: String, artist: String) -> [(title: String, artist: String)] {
        var out: [(title: String, artist: String)] = []
        func add(_ t: String, _ a: String) {
            let t = t.trimmingCharacters(in: .whitespacesAndNewlines)
            let a = a.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty else { return }
            if out.contains(where: { $0.title.lowercased() == t.lowercased() && $0.artist.lowercased() == a.lowercased() }) { return }
            out.append((title: t, artist: a))
        }
        
        add(title, artist)
        let simple = stripVersionTags(title)
        add(simple, artist)
        
        // Artis pertama saja untuk kolaborasi ("A, B", "A & B", "A x B", "A feat. B")
        if let first = TitleMatching.rawArtistParts(artist).first {
            add(title, first)
            add(simple, first)
        }
        
        // Judul dan artis tertukar (upload berformat "Judul - Artis")
        if !artist.isEmpty {
            add(artist, title)
            add(stripVersionTags(artist), simple)
        }
        
        return out
    }
    
    // MARK: - Fetch
    public func fetchLyrics(title: String, artist: String, album: String = "", duration: Double = 0,
                            completion: @escaping (Result<LyricsResult, Error>) -> Void) {
        let rawTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let clean = LyricsService.cleanTrackTitle(rawTitle)
        let notFound = NSError(domain: "LyricsService", code: 404,
                               userInfo: [NSLocalizedDescriptionKey: "No lyrics found for this track"])
        guard !clean.isEmpty, clean != "No Media Playing" else { completion(.failure(notFound)); return }

        let dur = (duration.isFinite && duration > 0) ? duration : 0
        let key = LyricsService.trackKey(title: rawTitle, artist: artist, album: album, duration: dur)

        self.cacheLock.lock()
        self.latestKey = key
        if let hit = self.lyricsCache[key] {
            self.cacheLock.unlock()
            completion(.success(hit))
            return
        }
        if let until = self.missUntil[key], until > Date() {
            self.cacheLock.unlock()
            completion(.failure(notFound))
            return
        }
        if self.inFlightCallbacks[key] != nil {
            self.inFlightCallbacks[key]?.append(completion)
            self.cacheLock.unlock()
            return
        }
        self.inFlightCallbacks[key] = [completion]
        self.cacheLock.unlock()

        self.lookup(rawTitle: rawTitle, cleanTitle: clean, artist: artist, album: album, duration: dur) { [weak self] result, definitive in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.cacheLock.lock()
                let callbacks = self.inFlightCallbacks.removeValue(forKey: key) ?? []
                if let res = result, !res.lines.isEmpty {
                    if self.lyricsCache.count >= 100 { self.lyricsCache.removeAll() }
                    self.lyricsCache[key] = res
                } else if definitive {
                    if self.missUntil.count > 200 { self.missUntil.removeAll() }
                    self.missUntil[key] = Date().addingTimeInterval(600)
                }
                let isLatest = (self.latestKey == key)
                self.cacheLock.unlock()
                
                guard isLatest else { return }
                let outcome: Result<LyricsResult, Error> = (result != nil && !result!.lines.isEmpty) ? .success(result!) : .failure(notFound)
                for cb in callbacks {
                    cb(outcome)
                }
            }
        }
    }

    private struct Attempt {
        let params: [(String, String)]
        let matchTitle: String
        let artist: String
    }

    /// `definitive` = true kalau LRCLIB benar-benar menjawab (bukan gagal jaringan), jadi "tidak ada" boleh diingat.
    private func lookup(rawTitle: String, cleanTitle: String, artist: String, album: String, duration: Double,
                        done: @escaping (LyricsResult?, Bool) -> Void) {
        let hasArtist = !artist.isEmpty && !MediaService.isGenericArtistName(artist)
        let trimmedAlbum = album.trimmingCharacters(in: .whitespacesAndNewlines)
        let isValidAlbum = !trimmedAlbum.isEmpty && trimmedAlbum.lowercased() != "system audio"
        let albumParam = isValidAlbum ? trimmedAlbum : ""
        let artistForSearch = hasArtist ? artist : ""
        let simpleTitle = LyricsService.stripVersionTags(rawTitle)

        var exactAttempts: [[(String, String)]] = []
        func addExact(_ track: String, _ albumName: String) {
            let t = track.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty else { return }
            var p: [(String, String)] = [("track_name", t), ("artist_name", artist)]
            if !albumName.isEmpty { p.append(("album_name", albumName)) }
            if duration >= 1 && duration <= 3600 {
                p.append(("duration", String(Int(duration.rounded()))))
            }
            if !exactAttempts.contains(where: { $0.elementsEqual(p, by: { $0.0 == $1.0 && $0.1.lowercased() == $1.1.lowercased() }) }) {
                exactAttempts.append(p)
            }
        }
        if hasArtist && (duration > 0 || isValidAlbum) {
            if isValidAlbum { addExact(rawTitle, albumParam) }
            addExact(rawTitle, "")
            if cleanTitle != rawTitle { addExact(cleanTitle, "") }
        }

        var searchAttempts: [Attempt] = []
        func addSearch(_ params: [(String, String)], matchTitle: String, artist: String) {
            searchAttempts.append(Attempt(params: params, matchTitle: matchTitle, artist: artist))
        }
        for v in LyricsService.queryVariants(title: rawTitle, artist: artistForSearch) {
            var p: [(String, String)] = [("track_name", v.title)]
            if !v.artist.isEmpty { p.append(("artist_name", v.artist)) }
            let isSwapped = hasArtist && v.title.caseInsensitiveCompare(artist) == .orderedSame
            addSearch(p, matchTitle: isSwapped ? v.title : rawTitle, artist: v.artist)
        }
        if cleanTitle != rawTitle && !cleanTitle.isEmpty {
            var p: [(String, String)] = [("track_name", cleanTitle)]
            if !artistForSearch.isEmpty { p.append(("artist_name", artistForSearch)) }
            addSearch(p, matchTitle: rawTitle, artist: artistForSearch)
        }
        if hasArtist && !simpleTitle.isEmpty {
            addSearch([("q", "\(artist) \(simpleTitle)")], matchTitle: rawTitle, artist: artist)
        }

        var sawResponse = false
        var bestSynced: ScoredMatch?
        var bestVerifiedPlain: ScoredMatch?

        func finish() {
            if let synced = bestSynced {
                done(synced.result, true)
                return
            }
            if let verifiedPlain = bestVerifiedPlain {
                done(verifiedPlain.result, true)
                return
            }
            // Fallback tanpa artis hanya jika tidak ada hasil terverifikasi, tanpa album terstruktur, dan durasi tersedia (toleransi ketat <= 3s).
            if hasArtist && !isValidAlbum && duration > 0 && !simpleTitle.isEmpty {
                self.getJSON(self.makeURL("https://lrclib.net/api/search", [("track_name", simpleTitle)])) { json, code in
                    if code == 200 || code == 404 { sawResponse = true }
                    if let items = json as? [[String: Any]],
                       let hit = LyricsService.pickScored(items, title: rawTitle, artist: "", album: "", duration: duration, allowPlain: true) {
                        done(hit.result, true)
                        return
                    }
                    done(nil, sawResponse)
                }
                return
            }
            done(nil, sawResponse)
        }

        func nextSearch(_ i: Int) {
            guard i < searchAttempts.count else {
                finish()
                return
            }
            let a = searchAttempts[i]
            self.getJSON(self.makeURL("https://lrclib.net/api/search", a.params)) { json, code in
                if code == 200 || code == 404 { sawResponse = true }
                if let items = json as? [[String: Any]] {
                    if let hit = LyricsService.pickScored(items, title: a.matchTitle, artist: a.artist, album: albumParam, duration: duration, allowPlain: false) {
                        if bestSynced == nil || hit.score < bestSynced!.score {
                            bestSynced = hit
                        }
                        if hit.durationDiff <= 3.0 && hit.tagsMatch {
                            done(hit.result, true)
                            return
                        }
                    } else if let plainHit = LyricsService.pickScored(items, title: a.matchTitle, artist: a.artist, album: albumParam, duration: duration, allowPlain: true),
                              !plainHit.result.isSynced {
                        if bestVerifiedPlain == nil || plainHit.score < bestVerifiedPlain!.score {
                            bestVerifiedPlain = plainHit
                        }
                    }
                    NSLog("[Lyrics] miss synced title=%@ artist=%@ dur=%.0f items=%d", a.matchTitle, a.artist, duration, items.count)
                }
                nextSearch(i + 1)
            }
        }

        func nextExact(_ i: Int) {
            guard i < exactAttempts.count else {
                nextSearch(0)
                return
            }
            self.getJSON(self.makeURL("https://lrclib.net/api/get", exactAttempts[i])) { json, code in
                if code == 404 { sawResponse = true }
                if code == 200, let entry = json as? [String: Any] {
                    sawResponse = true
                    if (entry["instrumental"] as? Bool) != true {
                        if let synced = entry["syncedLyrics"] as? String, !synced.isEmpty {
                            let parsed = LyricsService.parseLRC(synced)
                            if !parsed.isEmpty {
                                done(LyricsResult(lines: parsed, isSynced: true), true)
                                return
                            }
                        }
                        if bestVerifiedPlain == nil, let plain = entry["plainLyrics"] as? String, !plain.isEmpty {
                            let parsed = LyricsService.parsePlain(plain)
                            if !parsed.isEmpty {
                                bestVerifiedPlain = ScoredMatch(result: LyricsResult(lines: parsed, isSynced: false),
                                                                score: 0, durationDiff: 0, tagsMatch: true)
                            }
                        }
                    }
                }
                nextExact(i + 1)
            }
        }

        if LyricsService.shouldTryWordSync(title: rawTitle, artist: artist) {
            self.fetchLyricsPlus(title: cleanTitle, artist: artist, album: albumParam, duration: duration) { res in
                if let res = res {
                    done(res, true)
                    return
                }
                nextExact(0)
            }
        } else {
            nextExact(0)
        }
    }

    private static let lyricsPlusMirrors: [String] = [
        "https://lyricsplus.binimum.org",
        "https://lyricsplus.prjktla.my.id"
    ]

    private func fetchLyricsPlus(title: String, artist: String, album: String, duration: Double,
                                 done: @escaping (LyricsResult?) -> Void) {
        var params: [(String, String)] = [
            ("title", title),
            ("artist", artist)
        ]
        if !album.isEmpty { params.append(("album", album)) }
        if duration >= 1 && duration <= 3600 {
            params.append(("duration", String(Int(duration.rounded()))))
        }
        params.append(("source", "apple,lyricsplus,musixmatch"))

        func tryMirror(_ i: Int) {
            guard i < LyricsService.lyricsPlusMirrors.count else {
                done(nil)
                return
            }
            let url = self.makeURL("\(LyricsService.lyricsPlusMirrors[i])/v2/lyrics/get", params)
            self.getJSON(url, timeout: 2.5) { json, code in
                if code == 200 {
                    if let obj = json as? [String: Any],
                       let parsed = LyricsService.parseLyricsPlus(obj, expectedTitle: title, expectedArtist: artist, expectedDuration: duration) {
                        done(parsed)
                    } else {
                        done(nil)
                    }
                    return
                }
                if code == 0 || code >= 500 || code == 429 {
                    tryMirror(i + 1)
                    return
                }
                done(nil)
            }
        }

        tryMirror(0)
    }
    
    public static func parseLRC(_ lrc: String) -> [LyricLine] {
        guard let timeTag = lrcTimeTag else { return [] }
        var offset = 0.0                       // detik; menurut spesifikasi LRC, waktu efektif = t - offset
        var lines: [LyricLine] = []

        for raw in lrc.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            let ns = line as NSString
            let full = NSRange(location: 0, length: ns.length)

            if let o = lrcOffsetTag?.firstMatch(in: line, range: full) {
                offset = (Double(ns.substring(with: o.range(at: 1))) ?? 0) / 1000.0
                continue
            }

            // Kumpulkan semua tag waktu yang berurutan di awal baris: [00:12.00][00:45.00]teks
            var cursor = 0
            var times: [Double] = []
            for m in timeTag.matches(in: line, range: full) {
                guard m.range.location == cursor else { break }
                let mm = Double(ns.substring(with: m.range(at: 1))) ?? 0
                let ss = Double(ns.substring(with: m.range(at: 2))) ?? 0
                var frac = 0.0
                if m.range(at: 3).location != NSNotFound {
                    let f = ns.substring(with: m.range(at: 3))
                    frac = (Double(f) ?? 0) / pow(10, Double(f.count))
                }
                times.append(mm * 60 + ss + frac)
                cursor = m.range.location + m.range.length
            }
            guard !times.isEmpty else { continue }

            // Empty timed lines mark instrumental breaks; LyricTimeline.normalize keeps the long ones.
            let text = ns.substring(from: cursor).trimmingCharacters(in: .whitespaces)
            for t in times {
                lines.append(LyricLine(timestamp: max(0, t - offset), text: text))
            }
        }
        return LyricTimeline.normalize(lines.sorted { $0.timestamp < $1.timestamp })
    }

    // MARK: - LyricsPlus Word-Synced Parser & Guards

    private static let nonStudioVersionTags: Set<String> = [
        "slowed", "sped_up", "nightcore", "acoustic", "live", "remix", "cover",
        "karaoke", "instrumental", "unplugged", "orchestral", "piano", "stripped",
        "demo", "radio_edit", "extended", "tv_size"
    ]

    /// Skip word-sync lookup for tracks without a reliable artist or with tempo/arrangement edits.
    static func shouldTryWordSync(title: String, artist: String) -> Bool {
        let trimmedArtist = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedArtist.isEmpty, !MediaService.isGenericArtistName(trimmedArtist) else { return false }
        return TitleMatching.versionTags(title).isDisjoint(with: nonStudioVersionTags)
    }

    private static func parseDurationSeconds(_ meta: [String: Any]) -> Double {
        if let d = (meta["duration"] as? NSNumber)?.doubleValue, d > 0 {
            return d > 3600 ? d / 1000.0 : d
        }
        if let raw = meta["totalDuration"] as? String {
            let parts = raw.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ":")
            if parts.count == 2, let m = Double(parts[0]), let s = Double(parts[1]) {
                return m * 60 + s
            }
            if parts.count == 3, let h = Double(parts[0]), let m = Double(parts[1]), let s = Double(parts[2]) {
                return h * 3600 + m * 60 + s
            }
        }
        return 0
    }

    static func parseLyricsPlus(_ json: [String: Any], expectedTitle: String, expectedArtist: String, expectedDuration: Double) -> LyricsResult? {
        if let type = (json["type"] as? String)?.lowercased(), type == "line" { return nil }
        guard let rawLines = json["lyrics"] as? [[String: Any]], !rawLines.isEmpty else { return nil }

        if let meta = json["metadata"] as? [String: Any] {
            let metaTitle = (meta["title"] as? String) ?? (meta["trackName"] as? String) ?? ""
            if !metaTitle.isEmpty {
                let wantCore = TitleMatching.core(expectedTitle)
                if !wantCore.isEmpty && TitleMatching.core(metaTitle) != wantCore { return nil }
                let wantTags = TitleMatching.versionTags(expectedTitle)
                let metaTags = TitleMatching.versionTags(metaTitle)
                if (metaTags.contains("karaoke") || metaTags.contains("instrumental"))
                    && !wantTags.contains("karaoke") && !wantTags.contains("instrumental") {
                    return nil
                }
            }
            let metaArtist = (meta["artist"] as? String) ?? (meta["artistName"] as? String) ?? ""
            if !metaArtist.isEmpty && !expectedArtist.isEmpty {
                guard TitleMatching.artistsMatch(metaArtist, expectedArtist) else { return nil }
            }
            let metaDuration = parseDurationSeconds(meta)
            if metaDuration > 0 && expectedDuration > 0 {
                guard abs(metaDuration - expectedDuration) <= 15.0 else { return nil }
            }
        }

        var timedEntries: [(line: LyricLine, end: Double)] = []
        for entry in rawLines {
            let element = entry["element"] as? [String: Any]
            if (element?["isBackground"] as? Bool) == true || (entry["isBackground"] as? Bool) == true {
                continue
            }

            let rawTime = (entry["time"] as? NSNumber)?.doubleValue
            let lineStart = max(0, (rawTime ?? 0) / 1000.0)
            let rawLineDur = (entry["duration"] as? NSNumber)?.doubleValue ?? 0
            let lineDur = rawLineDur > 0 ? rawLineDur / 1000.0 : 0

            let syllabus = entry["syllabus"] as? [[String: Any]] ?? []
            var hadBackgroundTokens = false
            var rawTokens: [(text: String, start: Double, dur: Double)] = []
            for token in syllabus {
                if (token["isBackground"] as? Bool) == true {
                    hadBackgroundTokens = true
                    continue
                }
                guard let tokenText = token["text"] as? String, !tokenText.isEmpty else { continue }
                let tokenTime = (token["time"] as? NSNumber)?.doubleValue
                let start = max(0, (tokenTime ?? rawTime ?? 0) / 1000.0)
                let rawDur = (token["duration"] as? NSNumber)?.doubleValue ?? 0
                rawTokens.append((text: tokenText, start: start, dur: rawDur > 0 ? rawDur / 1000.0 : 0))
            }

            var words: [LyricWord] = []
            words.reserveCapacity(rawTokens.count)
            for (idx, tok) in rawTokens.enumerated() {
                let end: Double
                if tok.dur > 0 {
                    end = tok.start + tok.dur
                } else if idx + 1 < rawTokens.count {
                    end = max(tok.start, rawTokens[idx + 1].start)
                } else if lineDur > 0 {
                    end = max(tok.start, lineStart + lineDur)
                } else {
                    end = tok.start + 0.35
                }
                words.append(LyricWord(start: tok.start, end: max(tok.start, end), text: tok.text))
            }

            let effectiveStart: Double
            if rawTime != nil {
                effectiveStart = lineStart
            } else if let firstWord = words.first {
                effectiveStart = firstWord.start
            } else {
                continue
            }

            let joinedWords = words.map(\.text).joined().trimmingCharacters(in: .whitespacesAndNewlines)
            let rawText = (entry["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let lineText = (hadBackgroundTokens && !joinedWords.isEmpty) ? joinedWords : (!rawText.isEmpty ? rawText : joinedWords)
            guard !lineText.isEmpty else { continue }

            let lineEnd = lineDur > 0 ? (effectiveStart + lineDur) : (words.last?.end ?? effectiveStart)
            timedEntries.append((line: LyricLine(timestamp: effectiveStart, text: lineText, words: words),
                                 end: max(effectiveStart, lineEnd)))
        }

        guard !timedEntries.isEmpty else { return nil }
        timedEntries.sort { $0.line.timestamp < $1.line.timestamp }

        var withInterludes: [LyricLine] = []
        var prevEnd: Double?
        for item in timedEntries {
            if let pe = prevEnd, item.line.timestamp - pe >= LyricTimeline.minInterlude {
                withInterludes.append(LyricLine(timestamp: pe, text: ""))
            }
            withInterludes.append(item.line)
            prevEnd = max(prevEnd ?? 0, item.end)
        }

        let normalized = LyricTimeline.normalize(withInterludes)
        let result = LyricsResult(lines: normalized, isSynced: true)
        return result.hasWordSync ? result : nil
    }
}
