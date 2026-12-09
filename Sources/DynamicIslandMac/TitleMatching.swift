import Foundation

public enum TitleMatching {
    // CharacterSet unreserved RFC 3986 (menjamin '&', '+', '#' ter-encode aman dan tidak memotong query URL)
    private static let unreserved = CharacterSet(charactersIn:
        "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")

    public static func urlQueryEncode(_ s: String) -> String {
        s.addingPercentEncoding(withAllowedCharacters: unreserved) ?? ""
    }

    /// Lowercase, buang diakritik, pertahankan huruf/angka dari SEMUA aksara
    /// (Latin, Hangul, Kana, dll). Jangan pakai [^a-z0-9]: judul non-Latin akan
    /// menjadi string kosong dan semuanya cocok satu sama lain.
    public static func normalize(_ s: String) -> String {
        s.lowercased()
            .folding(options: [.diacriticInsensitive, .widthInsensitive], locale: .current)
            .replacingOccurrences(of: #"[^\p{L}\p{N}\s]"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Inti judul: buang isi tanda kurung/siku, "feat ...", separator noise (| // • ~),
    /// dan suffix edisi/versi bertanda hubung, lalu normalisasi.
    public static func core(_ s: String) -> String {
        var t = s.replacingOccurrences(of: #"[\(\[][^\)\]]*[\)\]]"#, with: " ", options: .regularExpression)
        t = t.replacingOccurrences(of: #"(?i)\s+(feat|ft|featuring)\.?\s.*$"#, with: "", options: .regularExpression)
        t = t.replacingOccurrences(of: #"(?i)\s*(?:[|•~]|\/{1,2})\s*.*$"#, with: "", options: .regularExpression)
        t = t.replacingOccurrences(
            of: #"(?i)\s*[-–—]\s*(?:(?:\d{4}\s+)?remaster(?:ed)?(?:\s+\d{4})?|single\s+version|radio\s+edit|album\s+version|taylor'?s\s+version|explicit|clean|mono|stereo|acoustic(?:\s+version)?|live(?:\s+.*)?|demo|slowed.*|sped\s*up.*|speed\s*up.*|remix.*|instrumental|karaoke|from\s+.*)$"#,
            with: "", options: .regularExpression
        )
        let c = normalize(t)
        return c.isEmpty ? normalize(s) : c
    }

    private static let artistSplitRegex = try? NSRegularExpression(
        pattern: #"(?i)\s*(?:,|;|&|\/|×|\+|\b(?:and|x|feat|ft|featuring|with|vs)(?:\b|\.(?!\w)))\s*"#
    )
    private static let bracketSegmentRegex = try? NSRegularExpression(pattern: #"[\(\[]([^\)\]]+)[\)\]]"#)
    private static let dashSuffixRegex = try? NSRegularExpression(pattern: #"\s+[-–—]\s*(.+)$"#)
    private static let versionTagMatchers: [(tag: String, regex: NSRegularExpression)] = {
        let specs: [(String, String)] = [
            ("acoustic", #"\bacoustic\b"#),
            ("live", #"\blive\b"#),
            ("remix", #"\bremix(?:ed)?\b"#),
            ("slowed", #"\bslowed\b"#),
            ("sped_up", #"\b(?:sped|speed)\s*up\b"#),
            ("nightcore", #"\bnightcore\b"#),
            ("cover", #"\bcover\b"#),
            ("demo", #"\bdemo\b"#),
            ("radio_edit", #"\bradio\s+edit\b"#),
            ("extended", #"\bextended\b"#),
            ("tv_size", #"\btv\s+size\b"#),
            ("instrumental", #"\binstrumental\b"#),
            ("karaoke", #"\bkaraoke\b"#),
            ("unplugged", #"\bunplugged\b"#),
            ("orchestral", #"\borchestral\b"#),
            ("piano", #"\bpiano\b"#),
            ("stripped", #"\bstripped\b"#)
        ]
        return specs.compactMap { tag, pattern in
            (try? NSRegularExpression(pattern: pattern, options: .caseInsensitive)).map { (tag, $0) }
        }
    }()

    /// Pecah string artis kolaborasi menjadi daftar artis individual.
    public static func rawArtistParts(_ s: String) -> [String] {
        let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        guard let regex = artistSplitRegex else { return [trimmed] }
        let ns = trimmed as NSString
        let matches = regex.matches(in: trimmed, range: NSRange(location: 0, length: ns.length))
        var parts: [String] = []
        var cursor = 0
        for m in matches {
            if m.range.location > cursor {
                let piece = ns.substring(with: NSRange(location: cursor, length: m.range.location - cursor))
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !piece.isEmpty { parts.append(piece) }
            }
            cursor = m.range.location + m.range.length
        }
        if cursor < ns.length {
            let tail = ns.substring(from: cursor).trimmingCharacters(in: .whitespacesAndNewlines)
            if !tail.isEmpty { parts.append(tail) }
        }
        return parts.isEmpty ? [trimmed] : parts
    }

    /// Ekstrak tag versi/aransemen dari segmen kurung atau suffix tanda hubung agar kata di judul asli tetap aman.
    public static func versionTags(_ s: String) -> Set<String> {
        let ns = s as NSString
        let full = NSRange(location: 0, length: ns.length)
        var segments: [String] = []
        if let br = bracketSegmentRegex {
            for m in br.matches(in: s, range: full) where m.numberOfRanges > 1 {
                segments.append(ns.substring(with: m.range(at: 1)))
            }
        }
        if let dr = dashSuffixRegex {
            for m in dr.matches(in: s, range: full) where m.numberOfRanges > 1 {
                segments.append(ns.substring(with: m.range(at: 1)))
            }
        }
        guard !segments.isEmpty else { return [] }
        var tags = Set<String>()
        for seg in segments {
            let segRange = NSRange(location: 0, length: (seg as NSString).length)
            for (tag, regex) in versionTagMatchers {
                if regex.firstMatch(in: seg, range: segRange) != nil {
                    tags.insert(tag)
                }
            }
        }
        return tags
    }

    /// Artis cocok pada batas kata atau bentuk kolaborasi, menghindari false positive substring pendek ("IU" di "Stadium").
    public static func artistsMatch(_ a: String, _ b: String) -> Bool {
        func forms(for raw: String) -> [String] {
            var out: [String] = []
            func add(_ s: String) {
                let n = normalize(s)
                guard !n.isEmpty else { return }
                if !out.contains(n) { out.append(n) }
                if n.hasPrefix("the ") {
                    let stripped = String(n.dropFirst(4))
                    if !stripped.isEmpty && !out.contains(stripped) { out.append(stripped) }
                }
            }
            add(raw)
            let c = core(raw)
            if !c.isEmpty { add(c) }
            for part in rawArtistParts(raw) {
                add(part)
                let cp = core(part)
                if !cp.isEmpty { add(cp) }
            }
            return out
        }

        let fa = forms(for: a)
        let fb = forms(for: b)
        guard !fa.isEmpty, !fb.isEmpty else { return false }

        for p in fa {
            let pTight = p.replacingOccurrences(of: " ", with: "")
            for q in fb {
                if p == q { return true }
                let qTight = q.replacingOccurrences(of: " ", with: "")
                if pTight.count >= 5 && pTight == qTight { return true }
                let shorter = p.count <= q.count ? p : q
                if shorter.count >= 4 || shorter.contains(" ") {
                    if " \(p) ".contains(" \(q) ") || " \(q) ".contains(" \(p) ") {
                        return true
                    }
                }
            }
        }
        return false
    }
}
