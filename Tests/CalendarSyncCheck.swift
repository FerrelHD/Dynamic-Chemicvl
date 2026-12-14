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
            expect(alert.event.id == "1" && alert.badgeText == "in 5m" && !alert.isLive && alert.isUrgent,
                   "Expected Design Sync 'in 5m' urgent, got \(alert.event.title) \(alert.badgeText) isUrgent=\(alert.isUrgent)")
        } else {
            expect(false, "Should find meeting starting in 5m")
        }

        let in10m = SyncedCalendarEvent(
            id: "1b",
            title: "Standup Prep",
            startDate: now.addingTimeInterval(10 * 60),
            endDate: now.addingTimeInterval(40 * 60),
            isAllDay: false,
            calendarTitle: "Work",
            dateString: "2026-12-02",
            timeString: "10:10"
        )
        if let alert10 = CalendarSyncHelper.upcomingMeeting(from: [farFuture, in10m], now: now) {
            expect(alert10.event.id == "1b" && alert10.badgeText == "in 10m" && !alert10.isLive && !alert10.isUrgent,
                   "Expected 10m meeting to be non-urgent, got isUrgent=\(alert10.isUrgent)")
        } else {
            expect(false, "Should find meeting starting in 10m")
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
            expect(liveAlert.event.id == "5" && liveAlert.badgeText == "Now" && liveAlert.isLive && liveAlert.isUrgent,
                   "Expected live meeting 'Now' urgent, got \(liveAlert.event.title) \(liveAlert.badgeText)")
        } else {
            expect(false, "Should detect ongoing meeting within live grace window")
        }

        expect(CalendarSyncHelper.upcomingMeeting(from: [farFuture, allDay, ended], now: now) == nil,
               "Events outside 15m lead window, all-day, and ended events should return nil")

        // 3. Multi-day coverage & displayTime
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!

        func makeDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int, _ second: Int = 0) -> Date {
            cal.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second))!
        }

        let singleDay = CalendarSyncHelper.coveredDateStrings(
            startDate: makeDate(2026, 12, 10, 9, 0),
            endDate: makeDate(2026, 12, 10, 10, 30),
            isAllDay: false,
            calendar: cal
        )
        expect(singleDay == ["2026-12-10"], "Single-day timed event should cover only 2026-12-10, got \(singleDay)")

        let threeDayTimed = CalendarSyncHelper.coveredDateStrings(
            startDate: makeDate(2026, 12, 10, 14, 0),
            endDate: makeDate(2026, 12, 12, 11, 0),
            isAllDay: false,
            calendar: cal
        )
        expect(threeDayTimed == ["2026-12-10", "2026-12-11", "2026-12-12"],
               "3-day timed event should cover all 3 days, got \(threeDayTimed)")

        let midnightTimed = CalendarSyncHelper.coveredDateStrings(
            startDate: makeDate(2026, 12, 10, 22, 0),
            endDate: makeDate(2026, 12, 11, 0, 0),
            isAllDay: false,
            calendar: cal
        )
        expect(midnightTimed == ["2026-12-10"],
               "Timed event ending exactly at 00:00 next day must not cover next day, got \(midnightTimed)")

        let multiAllDayInclusive = CalendarSyncHelper.coveredDateStrings(
            startDate: makeDate(2026, 12, 10, 0, 0),
            endDate: makeDate(2026, 12, 12, 23, 59, 59),
            isAllDay: true,
            calendar: cal
        )
        expect(multiAllDayInclusive == ["2026-12-10", "2026-12-11", "2026-12-12"],
               "Multi-day all-day event (23:59:59 end) should cover 3 days, got \(multiAllDayInclusive)")

        let multiAllDayExclusive = CalendarSyncHelper.coveredDateStrings(
            startDate: makeDate(2026, 12, 10, 0, 0),
            endDate: makeDate(2026, 12, 13, 0, 0),
            isAllDay: true,
            calendar: cal
        )
        expect(multiAllDayExclusive == ["2026-12-10", "2026-12-11", "2026-12-12"],
               "Multi-day all-day event (00:00 next-day exclusive end) should cover 3 days, got \(multiAllDayExclusive)")

        let multiTimedEvent = SyncedCalendarEvent(
            id: "6",
            title: "Offsite",
            startDate: makeDate(2026, 12, 10, 14, 0),
            endDate: makeDate(2026, 12, 12, 11, 0),
            isAllDay: false,
            calendarTitle: "Work",
            dateString: "2026-12-10",
            timeString: "14:00",
            coveredDates: Set(threeDayTimed)
        )
        expect(multiTimedEvent.displayTime(for: "2026-12-10") == "14:00", "Start day should display timeString")
        expect(multiTimedEvent.displayTime(for: "2026-12-11") == "Continues", "Subsequent day should display Continues")
        expect(allDay.displayTime(for: "2026-12-02") == "All Day", "All-day event should display All Day")

        print("CalendarSyncCheck: all assertions passed!")
    }
}
