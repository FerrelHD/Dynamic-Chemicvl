import Foundation
import EventKit
import CoreGraphics

public struct CalendarColorRGB: Equatable {
    public let red: Double
    public let green: Double
    public let blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }
}

public struct SyncedCalendarEvent: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let startDate: Date
    public let endDate: Date
    public let isAllDay: Bool
    public let calendarTitle: String
    public let colorRGB: CalendarColorRGB
    public let meetingURL: URL?
    public let dateString: String
    public let timeString: String
    public let coveredDates: Set<String>

    public init(
        id: String,
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool,
        calendarTitle: String,
        colorRGB: CalendarColorRGB = CalendarColorRGB(red: 0.0, green: 0.48, blue: 1.0),
        meetingURL: URL? = nil,
        dateString: String,
        timeString: String,
        coveredDates: Set<String>? = nil
    ) {
        self.id = id
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.isAllDay = isAllDay
        self.calendarTitle = calendarTitle
        self.colorRGB = colorRGB
        self.meetingURL = meetingURL
        self.dateString = dateString
        self.timeString = timeString
        self.coveredDates = coveredDates ?? [dateString]
    }

    public func displayTime(for targetDateString: String) -> String {
        if isAllDay { return "All Day" }
        return dateString == targetDateString ? timeString : "Continues"
    }
}

public struct UpcomingMeetingAlert: Equatable {
    public let event: SyncedCalendarEvent
    public let badgeText: String
    public let isLive: Bool
    public let isUrgent: Bool

    public init(event: SyncedCalendarEvent, badgeText: String, isLive: Bool, isUrgent: Bool = false) {
        self.event = event
        self.badgeText = badgeText
        self.isLive = isLive
        self.isUrgent = isUrgent
    }
}

public enum CalendarSyncHelper {
    public static func extractMeetingURL(url: URL?, location: String?, notes: String?) -> URL? {
        if let direct = url, isSupportedMeetingURL(direct) {
            return direct
        }

        let candidates = [location, notes].compactMap { $0 }.filter { !$0.isEmpty }
        guard !candidates.isEmpty,
              let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return nil
        }

        for text in candidates {
            let range = NSRange(text.startIndex..<text.endIndex, in: text)
            let matches = detector.matches(in: text, options: [], range: range)
            for match in matches {
                if let matchedURL = match.url, isSupportedMeetingURL(matchedURL) {
                    return matchedURL
                }
            }
        }
        return nil
    }

    public static func isSupportedMeetingURL(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased() else { return false }
        if scheme == "zoommtg" {
            return true
        }
        guard scheme == "https", let host = url.host?.lowercased() else {
            return false
        }

        if host == "meet.google.com" ||
           host == "zoom.us" || host.hasSuffix(".zoom.us") ||
           host == "teams.microsoft.com" || host == "teams.live.com" ||
           host == "webex.com" || host.hasSuffix(".webex.com") ||
           host == "facetime.apple.com" ||
           host == "meet.jit.si" ||
           host == "whereby.com" {
            return true
        }

        if host == "app.slack.com" && url.path.lowercased().contains("/huddle/") {
            return true
        }

        return false
    }

    public static func upcomingMeeting(
        from events: [SyncedCalendarEvent],
        now: Date = Date(),
        leadMinutes: Int = 15,
        liveGraceMinutes: Int = 10
    ) -> UpcomingMeetingAlert? {
        let lowerBound = now.addingTimeInterval(-Double(liveGraceMinutes) * 60.0)
        let upperBound = now.addingTimeInterval(Double(leadMinutes) * 60.0)

        let matching = events.filter { ev in
            guard !ev.isAllDay else { return false }
            guard ev.endDate > now else { return false }
            return ev.startDate >= lowerBound && ev.startDate <= upperBound
        }
        .sorted { $0.startDate < $1.startDate }

        guard let next = matching.first else { return nil }
        if next.startDate <= now {
            return UpcomingMeetingAlert(event: next, badgeText: "Now", isLive: true, isUrgent: true)
        }
        let mins = max(1, Int(ceil(next.startDate.timeIntervalSince(now) / 60.0)))
        return UpcomingMeetingAlert(event: next, badgeText: "in \(mins)m", isLive: false, isUrgent: mins <= 5)
    }

    public static func coveredDateStrings(
        startDate: Date,
        endDate: Date,
        isAllDay: Bool,
        calendar: Calendar = .current
    ) -> [String] {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"

        let startDay = calendar.startOfDay(for: startDate)
        let effectiveEnd: Date
        if endDate > startDate && calendar.startOfDay(for: endDate) == endDate {
            effectiveEnd = endDate.addingTimeInterval(-1)
        } else {
            effectiveEnd = endDate
        }
        let endDay = max(startDay, calendar.startOfDay(for: effectiveEnd))

        var result: [String] = []
        var cursor = startDay
        for _ in 0..<60 {
            result.append(formatter.string(from: cursor))
            if cursor >= endDay { break }
            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = nextDay
        }
        return result
    }
}

public class CalendarSyncService {
    public static let shared = CalendarSyncService()

    private let store = EKEventStore()
    private let eventStoreQueue = DispatchQueue(label: "com.ferrel.notchflow.calendar.eventkit", qos: .userInitiated)
    private var storeObserver: NSObjectProtocol?

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    private init() {}

    public var authorizationStatus: EKAuthorizationStatus {
        EKEventStore.authorizationStatus(for: .event)
    }

    public var isAuthorized: Bool {
        authorizationStatus == .authorized
    }

    public func requestAccess(completion: @escaping (Bool) -> Void) {
        store.requestAccess(to: .event) { granted, _ in
            DispatchQueue.main.async {
                completion(granted)
            }
        }
    }

    public func fetchEvents(around monthDate: Date, includeSubscribedAndBirthdays: Bool = false) -> [SyncedCalendarEvent] {
        eventStoreQueue.sync {
            fetchEventsLocked(around: monthDate, includeSubscribedAndBirthdays: includeSubscribedAndBirthdays)
        }
    }

    public func fetchEventsAsync(
        around monthDate: Date,
        includeSubscribedAndBirthdays: Bool = false,
        completion: @escaping ([SyncedCalendarEvent]) -> Void
    ) {
        eventStoreQueue.async { [weak self] in
            let events = self?.fetchEventsLocked(
                around: monthDate,
                includeSubscribedAndBirthdays: includeSubscribedAndBirthdays
            ) ?? []
            DispatchQueue.main.async {
                completion(events)
            }
        }
    }

    private func fetchEventsLocked(around monthDate: Date, includeSubscribedAndBirthdays: Bool) -> [SyncedCalendarEvent] {
        guard isAuthorized else { return [] }

        let targetCalendars: [EKCalendar]?
        if includeSubscribedAndBirthdays {
            targetCalendars = nil
        } else {
            let filtered = store.calendars(for: .event).filter {
                $0.type != .subscription && $0.type != .birthday
            }
            if filtered.isEmpty {
                return []
            }
            targetCalendars = filtered
        }

        let cal = Calendar.current
        let now = Date()
        let monthStart = cal.dateInterval(of: .month, for: monthDate)?.start ?? monthDate
        let monthEnd = cal.dateInterval(of: .month, for: monthDate)?.end ?? monthDate

        let windowStart = min(
            cal.date(byAdding: .day, value: -7, to: monthStart) ?? monthStart,
            now.addingTimeInterval(-3600)
        )
        let windowEnd = max(
            cal.date(byAdding: .day, value: 7, to: monthEnd) ?? monthEnd,
            now.addingTimeInterval(24 * 3600)
        )

        let predicate = store.predicateForEvents(withStart: windowStart, end: windowEnd, calendars: targetCalendars)
        let ekEvents = store.events(matching: predicate)

        return ekEvents.compactMap { ev in
            if let selfAttendee = ev.attendees?.first(where: { $0.isCurrentUser }),
               selfAttendee.participantStatus == .declined {
                return nil
            }

            let start = ev.startDate ?? now
            let end = ev.endDate ?? start
            let title = (ev.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let displayTitle = title.isEmpty ? "Untitled Event" : title
            let dateStr = Self.dateFormatter.string(from: start)
            let timeStr = ev.isAllDay ? "All Day" : Self.timeFormatter.string(from: start)
            let meetingURL = CalendarSyncHelper.extractMeetingURL(url: ev.url, location: ev.location, notes: ev.notes)
            let color = extractRGB(from: ev.calendar?.cgColor)
            let covered = Set(CalendarSyncHelper.coveredDateStrings(
                startDate: start,
                endDate: end,
                isAllDay: ev.isAllDay,
                calendar: cal
            ))
            let stableID = "\(ev.eventIdentifier ?? UUID().uuidString)_\(Int(start.timeIntervalSince1970))"

            return SyncedCalendarEvent(
                id: stableID,
                title: displayTitle,
                startDate: start,
                endDate: end,
                isAllDay: ev.isAllDay,
                calendarTitle: ev.calendar?.title ?? "Calendar",
                colorRGB: color,
                meetingURL: meetingURL,
                dateString: dateStr,
                timeString: timeStr,
                coveredDates: covered
            )
        }
    }

    public func startObservingChanges(onChange: @escaping () -> Void) {
        guard storeObserver == nil else { return }
        storeObserver = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged,
            object: store,
            queue: .main
        ) { _ in
            onChange()
        }
    }

    private func extractRGB(from cgColor: CGColor?) -> CalendarColorRGB {
        let fallback = CalendarColorRGB(red: 0.0, green: 0.48, blue: 1.0)
        guard let cg = cgColor,
              let srgb = CGColorSpace(name: CGColorSpace.sRGB),
              let converted = cg.converted(to: srgb, intent: .defaultIntent, options: nil),
              let comps = converted.components,
              comps.count >= 3 else {
            return fallback
        }
        return CalendarColorRGB(
            red: Double(max(0, min(1, comps[0]))),
            green: Double(max(0, min(1, comps[1]))),
            blue: Double(max(0, min(1, comps[2])))
        )
    }
}
