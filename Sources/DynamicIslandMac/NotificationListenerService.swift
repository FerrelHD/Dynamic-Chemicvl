import AppKit
import Foundation
import SQLite3

public struct ParsedNotification: Equatable {
    public let app: ChatApp
    public let sender: String
    public let message: String
    public let isCall: Bool
    public let callSubtitle: String
    public let avatarLookupName: String
    public let threadId: String?
}

public struct NotificationDeduplicator {
    private var recentSignatures: [String: Date] = [:]
    private let duplicateWindow: TimeInterval
    private let pruneAge: TimeInterval

    public init(duplicateWindow: TimeInterval = 2.5, pruneAge: TimeInterval = 5.0) {
        self.duplicateWindow = duplicateWindow
        self.pruneAge = pruneAge
    }

    private func normalizedKey(_ s: String) -> String {
        return s.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    private func signature(appId: String, sender: String, message: String) -> String {
        return "\(appId.lowercased())|\(normalizedKey(sender))|\(normalizedKey(message))"
    }

    public mutating func isDuplicate(appId: String, sender: String, message: String, now: Date = Date()) -> Bool {
        recentSignatures = recentSignatures.filter { now.timeIntervalSince($0.value) < pruneAge }
        let key = signature(appId: appId, sender: sender, message: message)
        if let previous = recentSignatures[key], now.timeIntervalSince(previous) < duplicateWindow {
            return true
        }
        return false
    }

    public mutating func recordDelivery(appId: String, sender: String, message: String, now: Date = Date()) {
        recentSignatures = recentSignatures.filter { now.timeIntervalSince($0.value) < pruneAge }
        let key = signature(appId: appId, sender: sender, message: message)
        recentSignatures[key] = now
    }
}

public class NotificationListenerService {
    public static let shared = NotificationListenerService()

    private static let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    private static let bidiScalars: Set<Unicode.Scalar> = [
        "\u{200E}", "\u{200F}", "\u{202A}", "\u{202B}", "\u{202C}",
        "\u{202D}", "\u{202E}", "\u{2068}", "\u{2069}"
    ]
    private static let exactCallPhrases: Set<String> = [
        "incoming voice call",
        "incoming video call",
        "incoming call",
        "voice call",
        "video call",
        "whatsapp audio",
        "whatsapp video",
        "panggilan suara masuk",
        "panggilan video masuk",
        "panggilan masuk",
        "panggilan suara",
        "panggilan video"
    ]
    private static let prefixCallPhrases: [String] = [
        "incoming voice call",
        "incoming video call",
        "incoming call",
        "panggilan suara masuk",
        "panggilan video masuk",
        "panggilan masuk"
    ]

    private var timerSource: DispatchSourceTimer?
    private var ncWalSource: DispatchSourceFileSystemObject?
    private var ncWalDebounceWorkItem: DispatchWorkItem?
    private var dbPath: String?
    private var lastSeenRecId: Int64 = 0
    private var isRunning = false
    private let queue = DispatchQueue(label: "com.ferrel.notchflow.notificationcenter", qos: .utility)

    // Optional read-only WhatsApp container used solely for contact avatar enrichment
    private let whatsAppSharedURL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Group Containers/group.net.whatsapp.WhatsApp.shared")

    private var deduplicator = NotificationDeduplicator()
    private var lastWakeDate: Date = Date.distantPast

    private init() {
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.handleSystemWake()
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.screensDidWakeNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.handleSystemWake()
        }
    }

    private func handleSystemWake() {
        queue.async { [weak self] in
            guard let self = self else { return }
            self.lastWakeDate = Date()
            if let path = self.dbPath {
                self.lastSeenRecId = self.fetchLatestRecId(at: path)
            }
            NSLog("[NotchFlow] ☀️ Mac woke from sleep. Fast-forwarded notification pointer to prevent replay storm.")
        }
    }

    public func startMonitoring() {
        guard !isRunning else { return }
        isRunning = true

        queue.async { [weak self] in
            guard let self = self else { return }
            self.dbPath = self.locateNotificationCenterDatabase()

            if let path = self.dbPath {
                self.lastSeenRecId = self.fetchLatestRecId(at: path)
                self.setupNotificationCenterWalWatcher(dbPath: path)
                NSLog("[NotchFlow] Notification Center monitor initialized at rec_id: %lld (db: %@)", self.lastSeenRecId, path)
            }

            let t = DispatchSource.makeTimerSource(queue: self.queue)
            t.schedule(deadline: .now() + 2.5, repeating: 2.5, leeway: .milliseconds(200))
            t.setEventHandler { [weak self] in
                guard let self = self else { return }
                if self.dbPath == nil, let path = self.locateNotificationCenterDatabase() {
                    self.dbPath = path
                    self.lastSeenRecId = self.fetchLatestRecId(at: path)
                    self.setupNotificationCenterWalWatcher(dbPath: path)
                } else if self.ncWalSource == nil, let path = self.dbPath {
                    self.setupNotificationCenterWalWatcher(dbPath: path)
                }
                self.pollNewNotifications()
            }
            t.resume()
            self.timerSource = t
        }
    }

    public func stopMonitoring() {
        isRunning = false
        timerSource?.cancel()
        timerSource = nil
        ncWalDebounceWorkItem?.cancel()
        ncWalDebounceWorkItem = nil
        ncWalSource?.cancel()
        ncWalSource = nil
    }

    // MARK: - Health & Full Disk Access Inspection
    public func checkDatabaseAccessibility() -> Bool {
        guard let path = dbPath ?? locateNotificationCenterDatabase() else { return false }
        return withNotificationDB(at: path) { db in
            var stmt: OpaquePointer?
            let canRead = (sqlite3_prepare_v2(db, "SELECT rec_id FROM record LIMIT 1;", -1, &stmt, nil) == SQLITE_OK)
            if stmt != nil { sqlite3_finalize(stmt) }
            return canRead ? true : nil
        } ?? false
    }

    private func locateNotificationCenterDatabase() -> String? {
        let sequoiaCandidate = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Group Containers/group.com.apple.usernoted/db2/db").path
        let userDir = (NSTemporaryDirectory() as NSString).deletingLastPathComponent
        let legacyCandidate = (userDir as NSString).appendingPathComponent("0/com.apple.notificationcenter/db2/db")

        for candidate in [sequoiaCandidate, legacyCandidate] {
            if FileManager.default.fileExists(atPath: candidate) {
                return candidate
            }
        }
        return nil
    }

    private func withNotificationDB<T>(at path: String, _ operation: (OpaquePointer) -> T?) -> T? {
        let modes: [Int32] = [
            SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX,
            SQLITE_OPEN_READWRITE | SQLITE_OPEN_NOMUTEX
        ]
        for flags in modes {
            var db: OpaquePointer?
            guard sqlite3_open_v2(path, &db, flags, nil) == SQLITE_OK, let openedDB = db else {
                if db != nil { sqlite3_close(db) }
                continue
            }
            sqlite3_busy_timeout(openedDB, 200)
            let result = operation(openedDB)
            sqlite3_close(openedDB)
            if let value = result {
                return value
            }
        }
        return nil
    }

    private func fetchLatestRecId(at path: String) -> Int64 {
        return withNotificationDB(at: path) { db in
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, "SELECT MAX(rec_id) FROM record;", -1, &stmt, nil) == SQLITE_OK else {
                return nil
            }
            defer { sqlite3_finalize(stmt) }
            if sqlite3_step(stmt) == SQLITE_ROW {
                return sqlite3_column_int64(stmt, 0)
            }
            return Int64(0)
        } ?? 0
    }

    // MARK: - Realtime Notification Center WAL Watcher
    private func setupNotificationCenterWalWatcher(dbPath: String) {
        ncWalSource?.cancel()
        ncWalSource = nil

        let walPath = "\(dbPath)-wal"
        let watchPath = FileManager.default.fileExists(atPath: walPath) ? walPath : dbPath
        let fd = open(watchPath, O_EVTONLY)
        guard fd >= 0 else { return }

        let src = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .extend, .delete, .rename, .revoke],
            queue: queue
        )
        src.setEventHandler { [weak self] in
            guard let self = self else { return }
            let flags = src.data
            let needsReattach = flags.contains(.delete) || flags.contains(.rename) || flags.contains(.revoke)
            if needsReattach {
                self.ncWalSource?.cancel()
                self.ncWalSource = nil
            }

            self.ncWalDebounceWorkItem?.cancel()
            let work = DispatchWorkItem { [weak self] in
                guard let self = self else { return }
                if needsReattach {
                    self.setupNotificationCenterWalWatcher(dbPath: dbPath)
                }
                self.pollNewNotifications()
            }
            self.ncWalDebounceWorkItem = work
            self.queue.asyncAfter(deadline: .now() + 0.15, execute: work)
        }
        src.setCancelHandler {
            close(fd)
        }
        src.resume()
        self.ncWalSource = src
    }

    // MARK: - Pure Parsing & Classification Helpers
    private static func cleanBidiAndTrim(_ s: String) -> String {
        let filteredScalars = s.unicodeScalars.filter { !bidiScalars.contains($0) }
        return String(String.UnicodeScalarView(filteredScalars)).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func normalizeCallPhrase(_ s: String) -> String {
        let lower = cleanBidiAndTrim(s).lowercased()
        let isAlnum: (Character) -> Bool = { $0.isLetter || $0.isNumber }
        var scalars = lower
        while let first = scalars.first, !isAlnum(first) {
            scalars.removeFirst()
        }
        while let last = scalars.last, !isAlnum(last) {
            scalars.removeLast()
        }
        return scalars.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func isBase64Token(_ s: String) -> Bool {
        let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 24 && !trimmed.contains(" ") else { return false }
        let validBase64 = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789+/=")
        guard trimmed.unicodeScalars.allSatisfy({ validBase64.contains($0) }) else { return false }

        let hasSymbolOrPadding = trimmed.contains("+") || trimmed.contains("/") || trimmed.contains("=")
        if hasSymbolOrPadding { return true }

        let hasDigit = trimmed.contains { $0.isNumber }
        let hasUpper = trimmed.contains { $0.isUppercase }
        let hasLower = trimmed.contains { $0.isLowercase }
        return hasDigit && hasUpper && hasLower
    }

    public static func isWhatsAppCall(category: String, title: String, subtitle: String, body: String) -> Bool {
        let combinedLower = "\(category) \(title) \(subtitle) \(body)".lowercased()
        if combinedLower.contains("missed") ||
            combinedLower.contains("tak terjawab") ||
            combinedLower.contains("tidak terjawab") {
            return false
        }

        let cleanCat = cleanBidiAndTrim(category).lowercased()
        if !cleanCat.isEmpty && cleanCat.contains("call") {
            return true
        }

        for candidate in [body, subtitle] {
            let normalized = normalizeCallPhrase(candidate)
            guard !normalized.isEmpty else { continue }
            if exactCallPhrases.contains(normalized) {
                return true
            }
            if prefixCallPhrases.contains(where: { normalized.hasPrefix($0) }) {
                return true
            }
        }
        return false
    }

    public static func parseNotification(appId: String, req: [String: Any]) -> ParsedNotification? {
        let lowerApp = appId.lowercased()
        if lowerApp.hasPrefix("_system_center_") || lowerApp.contains("controlcenter.notifications") {
            return nil
        }

        let rawTitle = cleanBidiAndTrim(req["titl"] as? String ?? "")
        let subtitle = cleanBidiAndTrim(req["subt"] as? String ?? "")
        var body = cleanBidiAndTrim(req["body"] as? String ?? "")
        let category = cleanBidiAndTrim(req["cate"] as? String ?? "")
        let rawThread = cleanBidiAndTrim((req["thre"] as? String) ?? (req["thid"] as? String) ?? "")
        let threadId = rawThread.isEmpty ? nil : rawThread

        if rawTitle.isEmpty && subtitle.isEmpty && body.isEmpty {
            return nil
        }

        let chatApp: ChatApp = {
            if lowerApp.contains("whatsapp") || rawTitle.lowercased().contains("whatsapp") { return .whatsapp }
            if lowerApp.contains("telegram") { return .telegram }
            if lowerApp.contains("mobilesms") || lowerApp.contains("ichat") { return .imessage }
            if lowerApp.contains("discord") { return .discord }
            if lowerApp.contains("slack") { return .slack }
            if lowerApp.contains("mail") { return .mail }
            return .other
        }()

        let isCall = (chatApp == .whatsapp) && isWhatsAppCall(
            category: category,
            title: rawTitle,
            subtitle: subtitle,
            body: body
        )

        let callTextLower = "\(category) \(subtitle) \(body)".lowercased()
        let callSubtitle = callTextLower.contains("video") ? "WhatsApp Video..." : "WhatsApp Audio..."

        var displaySender = rawTitle
        var avatarLookupName = ""

        if chatApp == .whatsapp {
            let hasRealTitle = !rawTitle.isEmpty && rawTitle.lowercased() != "whatsapp"
            let hasRealSubtitle = !subtitle.isEmpty && subtitle.lowercased() != "whatsapp"

            if hasRealTitle && hasRealSubtitle && !isCall {
                displaySender = "\(subtitle) (\(rawTitle))"
                avatarLookupName = rawTitle
                if body.lowercased().hasPrefix(subtitle.lowercased() + ":") {
                    let afterColon = body.dropFirst(subtitle.count + 1).trimmingCharacters(in: .whitespaces)
                    if !afterColon.isEmpty {
                        body = afterColon
                    }
                }
            } else if !hasRealTitle {
                if hasRealSubtitle {
                    displaySender = subtitle
                    avatarLookupName = subtitle
                } else if !isCall, let colonIdx = body.firstIndex(of: ":") {
                    let prefix = String(body[..<colonIdx]).trimmingCharacters(in: .whitespaces)
                    let remaining = String(body[body.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
                    let isUrlPrefix = prefix.lowercased().hasPrefix("http")
                    let isDigitsOnly = !prefix.isEmpty && prefix.allSatisfy { $0.isNumber }
                    if prefix.count >= 1 && prefix.count < 35 && !isUrlPrefix && !isDigitsOnly && !remaining.isEmpty {
                        displaySender = prefix
                        body = remaining
                        avatarLookupName = prefix
                    } else {
                        displaySender = "WhatsApp"
                    }
                } else {
                    displaySender = "WhatsApp"
                }
            } else {
                displaySender = rawTitle
                avatarLookupName = rawTitle
            }
        } else {
            if displaySender.isEmpty {
                displaySender = !subtitle.isEmpty ? subtitle : (chatApp == .other ? appId : chatApp.rawValue)
            }
        }

        if isBase64Token(displaySender) {
            let appFallback = (chatApp == .other ? appId : chatApp.rawValue)
            displaySender = (!subtitle.isEmpty && !isBase64Token(subtitle)) ? subtitle : appFallback
        }
        if isBase64Token(avatarLookupName) {
            avatarLookupName = ""
        }

        if body.isEmpty && !subtitle.isEmpty && displaySender != subtitle {
            body = subtitle
        }

        return ParsedNotification(
            app: chatApp,
            sender: displaySender,
            message: body,
            isCall: isCall,
            callSubtitle: callSubtitle,
            avatarLookupName: avatarLookupName,
            threadId: threadId
        )
    }

    // MARK: - Optional Read-Only WhatsApp Avatar Enrichment
    private func resolveWhatsAppAvatar(threadId: String?, partnerName: String) -> NSImage? {
        let chatDBPath = whatsAppSharedURL.appendingPathComponent("ChatStorage.sqlite").path
        guard FileManager.default.fileExists(atPath: chatDBPath) else { return nil }

        var db: OpaquePointer?
        let uri = "file:\(chatDBPath)?mode=ro"
        guard sqlite3_open_v2(uri, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI | SQLITE_OPEN_NOMUTEX, nil) == SQLITE_OK,
              let openedDB = db else {
            if db != nil { sqlite3_close(db) }
            return nil
        }
        defer { sqlite3_close(openedDB) }
        sqlite3_busy_timeout(openedDB, 100)

        var relPath: String?

        if let rawThread = threadId?.trimmingCharacters(in: .whitespacesAndNewlines), rawThread.contains("@") {
            let query = "SELECT ZPATH FROM ZWAPROFILEPICTUREITEM WHERE ZJID = ? AND ZPATH IS NOT NULL ORDER BY Z_PK DESC LIMIT 1;"
            var stmt: OpaquePointer?
            if sqlite3_prepare_v2(openedDB, query, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_text(stmt, 1, rawThread, -1, NotificationListenerService.SQLITE_TRANSIENT)
                if sqlite3_step(stmt) == SQLITE_ROW, let text = sqlite3_column_text(stmt, 0) {
                    relPath = String(cString: text)
                }
                sqlite3_finalize(stmt)
            }
        }

        let trimmedPartner = partnerName.trimmingCharacters(in: .whitespacesAndNewlines)
        if relPath == nil && !trimmedPartner.isEmpty {
            let query = """
            SELECT p.ZPATH
            FROM ZWACHATSESSION s
            JOIN ZWAPROFILEPICTUREITEM p ON p.ZJID = s.ZCONTACTJID
            WHERE s.ZPARTNERNAME = ? COLLATE NOCASE AND p.ZPATH IS NOT NULL
            ORDER BY p.Z_PK DESC LIMIT 1;
            """
            var stmt: OpaquePointer?
            if sqlite3_prepare_v2(openedDB, query, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_text(stmt, 1, trimmedPartner, -1, NotificationListenerService.SQLITE_TRANSIENT)
                if sqlite3_step(stmt) == SQLITE_ROW, let text = sqlite3_column_text(stmt, 0) {
                    relPath = String(cString: text)
                }
                sqlite3_finalize(stmt)
            }
        }

        guard let pathSuffix = relPath, !pathSuffix.isEmpty else { return nil }
        let fullJpg = whatsAppSharedURL.appendingPathComponent("\(pathSuffix).jpg").path
        if FileManager.default.fileExists(atPath: fullJpg), let img = NSImage(contentsOfFile: fullJpg) {
            return img
        }
        let fullThumb = whatsAppSharedURL.appendingPathComponent("\(pathSuffix).thumb").path
        if FileManager.default.fileExists(atPath: fullThumb), let img = NSImage(contentsOfFile: fullThumb) {
            return img
        }
        return nil
    }

    // MARK: - Notification Center Polling
    private func pollNewNotifications() {
        guard isRunning, let path = dbPath else { return }

        // If Mac woke up within the last 6 seconds, fast-forward baseline to skip offline backlog storm
        if Date().timeIntervalSince(lastWakeDate) < 6.0 {
            self.lastSeenRecId = self.fetchLatestRecId(at: path)
            return
        }

        let sql = "SELECT r.rec_id, a.identifier, r.data, COALESCE(r.delivered_date, 0) FROM record r JOIN app a ON r.app_id = a.app_id WHERE r.rec_id > ? ORDER BY r.rec_id ASC LIMIT 20;"

        let _: Bool? = withNotificationDB(at: path) { db in
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                return nil
            }
            defer { sqlite3_finalize(stmt) }

            sqlite3_bind_int64(stmt, 1, self.lastSeenRecId)

            while sqlite3_step(stmt) == SQLITE_ROW {
                let recId = sqlite3_column_int64(stmt, 0)
                let appId = sqlite3_column_text(stmt, 1).map { String(cString: $0) } ?? ""
                let blobBytes = sqlite3_column_bytes(stmt, 2)
                let deliveredDate = sqlite3_column_double(stmt, 3)

                self.lastSeenRecId = max(self.lastSeenRecId, recId)

                // Skip historical notifications (> 25s old) from while the Mac was sleeping
                if deliveredDate > 0 {
                    let notifDate = Date(timeIntervalSinceReferenceDate: deliveredDate)
                    if abs(Date().timeIntervalSince(notifDate)) > 25.0 {
                        continue
                    }
                }

                guard blobBytes > 0, let blob = sqlite3_column_blob(stmt, 2) else { continue }
                let data = Data(bytes: blob, count: Int(blobBytes))

                guard let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
                      let req = plist["req"] as? [String: Any] else {
                    continue
                }

                guard let parsed = NotificationListenerService.parseNotification(appId: appId, req: req) else {
                    continue
                }

                if !parsed.isCall {
                    if self.deduplicator.isDuplicate(appId: appId, sender: parsed.sender, message: parsed.message) {
                        continue
                    }
                    self.deduplicator.recordDelivery(appId: appId, sender: parsed.sender, message: parsed.message)
                }

                var appIcon: NSImage?
                if let appUrl = NSWorkspace.shared.urlForApplication(withBundleIdentifier: appId) {
                    appIcon = NSWorkspace.shared.icon(forFile: appUrl.path)
                } else {
                    appIcon = parsed.app.appIcon
                }
                appIcon?.size = NSSize(width: 76, height: 76)

                var finalAvatar = appIcon
                var hasCustomAvatar = false
                if parsed.app == .whatsapp,
                   let customAvatar = self.resolveWhatsAppAvatar(threadId: parsed.threadId, partnerName: parsed.avatarLookupName) {
                    finalAvatar = customAvatar
                    hasCustomAvatar = true
                }

                NSLog("[NotchFlow] 🔔 NOTIFICATION DETECTED: rec_id=%lld, app=%@, title=%@, body=%@", recId, appId, parsed.sender, parsed.message)

                DispatchQueue.main.async {
                    if parsed.isCall {
                        IslandState.shared.triggerCallNotification(
                            callerName: parsed.sender,
                            subtitle: parsed.callSubtitle,
                            avatar: finalAvatar
                        )
                    } else {
                        IslandState.shared.triggerChatNotification(
                            sender: parsed.sender,
                            message: parsed.message,
                            app: parsed.app,
                            avatar: finalAvatar,
                            isCustomAvatar: hasCustomAvatar,
                            customBundleIdentifier: appId
                        )
                    }
                }
            }
            return true
        }
    }
}
