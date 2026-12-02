import Foundation

// Self-contained runnable check for CalendarSyncHelper URL extraction and upcoming meeting detection.

@main
struct CalendarSyncCheck {
    private static func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
        precondition(condition(), "FAIL: \(message)")
    }

    static func main() {
        // 1. Meeting URL extraction & host/scheme filtering
        let meet = CalendarSyncHelper.extractMeetingURL(
            url: nil,
            location: nil,
            notes: "Join Google Meet: https://meet.google.com/abc-defg-hij at 10:00"
        )
        expect(meet?.absoluteString == "https://meet.google.com/abc-defg-hij",
               "Should extract Google Meet URL from notes")

        let zoom = CalendarSyncHelper.extractMeetingURL(
            url: nil,
            location: "Zoom: https://us02web.zoom.us/j/123456789",
            notes: nil
        )
        expect(zoom?.host == "us02web.zoom.us",
               "Should extract Zoom URL from location")

        let teams = CalendarSyncHelper.extractMeetingURL(
            url: URL(string: "https://teams.microsoft.com/l/meetup-join/19%3ameeting"),
            location: nil,
            notes: nil
        )
        expect(teams?.host == "teams.microsoft.com",
               "Should accept Teams URL from direct EKEvent url")

        let webex = CalendarSyncHelper.extractMeetingURL(
            url: nil,
            location: "https://acme.webex.com/meet/alex",
            notes: nil
        )
        expect(webex?.host == "acme.webex.com",
               "Should extract Webex URL")

        let generic = CalendarSyncHelper.extractMeetingURL(
            url: URL(string: "https://example.com/agenda"),
            location: "https://docs.google.com/document/d/123",
            notes: nil
        )
        expect(generic == nil, "Non-meeting URLs should return nil")

        let unsafeJS = CalendarSyncHelper.extractMeetingURL(
            url: URL(string: "javascript:alert(1)"),
            location: "file:///etc/passwd",
            notes: nil
        )
        expect(unsafeJS == nil, "Unsafe schemes must be rejected")

        // 2. Upcoming meeting selection
        let now = Date(timeIntervalSince1970: 1_700_000_000)

        let in5m = SyncedCalendarEvent(
            id: "1",
            title: "Design Sync",
            startDate: now.addingTimeInterval(5 * 60),
            endDate: now.addingTimeInterval(35 * 60),
            isAllDay: false,
            calendarTitle: "Work",
            meetingURL: meet,
            dateString: "2026-12-02",
            timeString: "10:05"
        )
        let farFuture = SyncedCalendarEvent(
            id: "2",
            title: "Afternoon Review",
            startDate: now.addingTimeInterval(30 * 60),
            endDate: now.addingTimeInterval(60 * 60),
            isAllDay: false,
            calendarTitle: "Work",
            dateString: "2026-12-02",
            timeString: "10:30"
        )
        let allDay = SyncedCalendarEvent(
            id: "3",
            title: "Company Holiday",
            startDate: now.addingTimeInterval(-60),
            endDate: now.addingTimeInterval(3600 * 12),
            isAllDay: true,
            calendarTitle: "Work",
            dateString: "2026-12-02",
            timeString: "All Day"
        )
        let ended = SyncedCalendarEvent(
            id: "4",
            title: "Morning Standup",
            startDate: now.addingTimeInterval(-1200),
            endDate: now.addingTimeInterval(-60),
            isAllDay: false,
            calendarTitle: "Work",
            dateString: "2026-12-02",
            timeString: "09:40"
        )

        if let alert = CalendarSyncHelper.upcomingMeeting(from: [farFuture, allDay, ended, in5m], now: now) {
            expect(alert.event.id == "1" && alert.badgeText == "in 5m" && !alert.isLive,
                   "Expected Design Sync 'in 5m', got \(alert.event.title) \(alert.badgeText)")
        } else {
            expect(false, "Should find meeting starting in 5m")
        }

        let liveNow = SyncedCalendarEvent(
            id: "5",
            title: "Product Kickoff",
            startDate: now.addingTimeInterval(-180),
            endDate: now.addingTimeInterval(1620),
            isAllDay: false,
            calendarTitle: "Work",
            dateString: "2026-12-02",
            timeString: "09:57"
        )
        if let liveAlert = CalendarSyncHelper.upcomingMeeting(from: [in5m, liveNow], now: now) {
            expect(liveAlert.event.id == "5" && liveAlert.badgeText == "Now" && liveAlert.isLive,
                   "Expected live meeting 'Now', got \(liveAlert.event.title) \(liveAlert.badgeText)")
        } else {
            expect(false, "Should detect ongoing meeting within live grace window")
        }

        expect(CalendarSyncHelper.upcomingMeeting(from: [farFuture, allDay, ended], now: now) == nil,
               "Events outside 15m lead window, all-day, and ended events should return nil")

        print("CalendarSyncCheck: all assertions passed!")
    }
}
