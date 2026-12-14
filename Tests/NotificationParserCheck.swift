import Foundation

// Self-contained runnable check for NotificationListenerService parsing, call detection, Base64 guard, and deduplication.

@main
struct NotificationParserCheck {
    private static func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
        precondition(condition(), "FAIL: \(message)")
    }

    static func main() {
        let waAppId = "net.whatsapp.WhatsApp"

        // 1. WhatsApp DM parsing with bidi control marks stripped
        if let dm = NotificationListenerService.parseNotification(
            appId: waAppId,
            req: [
                "titl": "\u{200E}Budi\u{200F}",
                "body": "\u{202A}Halo\u{202C}"
            ]
        ) {
            expect(dm.app == .whatsapp, "DM app should be .whatsapp")
            expect(dm.sender == "Budi", "DM sender should be 'Budi', got '\(dm.sender)'")
            expect(dm.message == "Halo", "DM message should be 'Halo', got '\(dm.message)'")
            expect(!dm.isCall, "DM should not be detected as call")
            expect(dm.avatarLookupName == "Budi", "DM avatarLookupName should be 'Budi'")
        } else {
            expect(false, "WhatsApp DM notification should parse")
        }

        // 2. WhatsApp Group parsing with sender prefix stripping
        if let grp = NotificationListenerService.parseNotification(
            appId: waAppId,
            req: [
                "titl": "Tim Kantor",
                "subt": "Budi",
                "body": "Budi: Meeting jam 2",
                "thre": "120363001@g.us"
            ]
        ) {
            expect(grp.app == .whatsapp, "Group app should be .whatsapp")
            expect(grp.sender == "Budi (Tim Kantor)", "Group sender should be 'Budi (Tim Kantor)', got '\(grp.sender)'")
            expect(grp.message == "Meeting jam 2", "Group message should strip 'Budi:', got '\(grp.message)'")
            expect(grp.avatarLookupName == "Tim Kantor", "Group avatarLookupName should be 'Tim Kantor', got '\(grp.avatarLookupName)'")
            expect(grp.threadId == "120363001@g.us", "Group threadId should be preserved")
            expect(!grp.isCall, "Group chat message should not be detected as call")
        } else {
            expect(false, "WhatsApp group notification should parse")
        }

        // 3. WhatsApp generic title fallback ("WhatsApp" + "Andi: Siap")
        if let generic = NotificationListenerService.parseNotification(
            appId: waAppId,
            req: [
                "titl": "WhatsApp",
                "body": "Andi: Siap"
            ]
        ) {
            expect(generic.sender == "Andi", "Generic WA sender should be 'Andi', got '\(generic.sender)'")
            expect(generic.message == "Siap", "Generic WA message should be 'Siap', got '\(generic.message)'")
            expect(generic.avatarLookupName == "Andi", "Generic WA avatarLookupName should be 'Andi'")
        } else {
            expect(false, "Generic WhatsApp notification should parse")
        }

        // 4. Base64 token guard
        expect(!NotificationListenerService.isBase64Token("ChristopherSmith"),
               "Long single-word name 'ChristopherSmith' must not be flagged as Base64")
        expect(NotificationListenerService.isBase64Token("YWJjZGVmZ2hpamtsbW5vcHFyc3R1dnd4eXo="),
               "Valid Base64 token must be flagged as Base64")

        // 5. WhatsApp call detection (no false positives on chat text or missed calls)
        let nonCall1 = NotificationListenerService.parseNotification(
            appId: waAppId,
            req: ["titl": "Budi", "body": "nanti aku call ya"]
        )
        expect(nonCall1?.isCall == false, "'nanti aku call ya' must not be a call")

        let nonCall2 = NotificationListenerService.parseNotification(
            appId: waAppId,
            req: ["titl": "HR", "body": "ada panggilan kerja"]
        )
        expect(nonCall2?.isCall == false, "'ada panggilan kerja' must not be a call")

        let missedEn = NotificationListenerService.parseNotification(
            appId: waAppId,
            req: ["titl": "Budi", "body": "Missed voice call"]
        )
        expect(missedEn?.isCall == false, "'Missed voice call' must not trigger incoming call")

        let missedId = NotificationListenerService.parseNotification(
            appId: waAppId,
            req: ["titl": "Budi", "body": "Panggilan suara tak terjawab"]
        )
        expect(missedId?.isCall == false, "'Panggilan suara tak terjawab' must not trigger incoming call")

        let voiceCall = NotificationListenerService.parseNotification(
            appId: waAppId,
            req: ["titl": "Budi", "body": "📞 Incoming voice call"]
        )
        expect(voiceCall?.isCall == true, "'📞 Incoming voice call' must be detected as call")
        expect(voiceCall?.callSubtitle == "WhatsApp Audio...", "Voice call subtitle should be 'WhatsApp Audio...'")

        let videoCall = NotificationListenerService.parseNotification(
            appId: waAppId,
            req: ["titl": "Budi", "body": "📹 Incoming video call"]
        )
        expect(videoCall?.isCall == true, "'📹 Incoming video call' must be detected as call")
        expect(videoCall?.callSubtitle == "WhatsApp Video...", "Video call subtitle should be 'WhatsApp Video...'")

        let idCall = NotificationListenerService.parseNotification(
            appId: waAppId,
            req: ["titl": "Budi", "body": "Panggilan suara masuk"]
        )
        expect(idCall?.isCall == true, "'Panggilan suara masuk' must be detected as call")

        let catCall = NotificationListenerService.parseNotification(
            appId: waAppId,
            req: ["titl": "Budi", "body": "Budi", "cate": "INCOMING_CALL"]
        )
        expect(catCall?.isCall == true, "Category 'INCOMING_CALL' must be detected as call")

        // 6. Deduplicator behavior
        var dedup = NotificationDeduplicator(duplicateWindow: 2.5, pruneAge: 5.0)
        let t0 = Date(timeIntervalSince1970: 1_000_000)

        expect(!dedup.isDuplicate(appId: waAppId, sender: "Budi", message: "ok", now: t0),
               "First delivery should not be duplicate")
        dedup.recordDelivery(appId: waAppId, sender: "Budi", message: "ok", now: t0)

        expect(dedup.isDuplicate(appId: waAppId, sender: "Budi", message: "ok", now: t0.addingTimeInterval(1.0)),
               "Same (app, sender, message) within 2.5s should be duplicate")
        expect(!dedup.isDuplicate(appId: waAppId, sender: "Andi", message: "ok", now: t0.addingTimeInterval(1.0)),
               "Different sender with same 'ok' within 1s must NOT be duplicate")

        dedup.recordDelivery(appId: waAppId, sender: "Siti", message: "iya", now: t0)
        expect(!dedup.isDuplicate(appId: waAppId, sender: "Siti", message: "iya dong", now: t0.addingTimeInterval(1.0)),
               "Substring message 'iya dong' after 'iya' must NOT be duplicate")

        expect(!dedup.isDuplicate(appId: waAppId, sender: "Budi", message: "ok", now: t0.addingTimeInterval(3.0)),
               "Same (app, sender, message) after 3s should NOT be duplicate")

        print("NotificationParserCheck: all assertions passed!")
    }
}
