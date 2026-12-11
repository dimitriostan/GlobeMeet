import Foundation
import Observation

/// How comfortable a meeting time is for the people at a given place.
enum MeetingComfort {
    case workHours
    case stretch
    case offHours

    init(hour: Int) {
        switch hour {
        case 8..<18: self = .workHours
        case 7..<8, 18..<21: self = .stretch
        default: self = .offHours
        }
    }

    var label: String {
        switch self {
        case .workHours: "Work hours"
        case .stretch: "Early / Evening"
        case .offHours: "Off hours"
        }
    }

    var symbol: String {
        switch self {
        case .workHours: "briefcase.fill"
        case .stretch: "sunrise.fill"
        case .offHours: "moon.zzz.fill"
        }
    }
}

/// Holds the two places, the meeting time and its details, and does all of the time-zone math.
@Observable
final class MeetingPlanner {
    private(set) var origin: Place
    private(set) var destination: Place

    /// The absolute moment the meeting starts. Shown in the entry place's time zone when editing.
    /// Setting it (picking a time) stops following the live clock.
    var meetingDate: Date {
        get { scheduledDate }
        set {
            scheduledDate = newValue
            isLive = false
        }
    }
    private var scheduledDate: Date

    /// When true, the meeting time follows the current time and updates every minute.
    private(set) var isLive = true

    var durationMinutes = 60
    var title = ""
    var notes = ""
    var videoLink = ""
    var location = ""
    /// Minutes before the start that the calendar event alerts; `nil` means no alert.
    var alertMinutes: Int? = 15

    /// Which side's clock the person is typing the meeting time in (e.g. Cupertino time or China time).
    private(set) var entryRole: PlaceRole

    init(origin: Place = Place.storedOrigin ?? .currentRegion,
         destination: Place = Place.storedDestination ?? .shanghai,
         meetingDate: Date = MeetingPlanner.currentMinute(),
         entryRole: PlaceRole = PlaceRole.storedEntry) {
        self.origin = origin
        self.destination = destination
        self.scheduledDate = meetingDate
        self.entryRole = entryRole
    }

    // MARK: - Live time

    /// Goes back to showing the current time, updating every minute.
    func goLive() {
        scheduledDate = Self.currentMinute()
        isLive = true
    }

    /// Keeps the meeting time on the current minute while live. Run from a view's `.task`
    /// so it stops when the planner goes away.
    func followCurrentTime() async {
        while !Task.isCancelled {
            if isLive { scheduledDate = Self.currentMinute() }
            let seconds = 60 - Calendar.current.component(.second, from: .now)
            try? await Task.sleep(for: .seconds(seconds))
        }
    }

    /// The place whose time zone the time picker uses.
    var entryPlace: Place { entryRole == .origin ? origin : destination }

    /// The other place, whose converted time is shown as the answer.
    var otherPlace: Place { entryRole == .origin ? destination : origin }

    /// Switches which time zone the meeting time is entered in.
    /// The wall-clock time is kept, so "9:00" now means 9:00 in the newly chosen place.
    func setEntryRole(_ role: PlaceRole) {
        guard role != entryRole else { return }
        let newPlace = role == .origin ? origin : destination
        // While live the time is "now" everywhere, so there's no wall-clock time to carry over.
        if !isLive {
            meetingDate = Self.convertWallClock(meetingDate, from: entryPlace.timeZone, to: newPlace.timeZone)
        }
        entryRole = role
        PlaceRole.storedEntry = role
    }

    // MARK: - Changing places

    /// Changes the origin. If the time is entered in the origin's zone, the wall-clock time is kept
    /// (9:00 stays 9:00 in the new place); otherwise the meeting stays at the same moment.
    func setOrigin(_ place: Place) {
        if entryRole == .origin && !isLive {
            meetingDate = Self.convertWallClock(meetingDate, from: origin.timeZone, to: place.timeZone)
        }
        origin = place
        Place.storedOrigin = place
    }

    func setDestination(_ place: Place) {
        if entryRole == .destination && !isLive {
            meetingDate = Self.convertWallClock(meetingDate, from: destination.timeZone, to: place.timeZone)
        }
        destination = place
        Place.storedDestination = place
    }

    /// Swaps both places. The meeting stays at the same moment and the time is still entered in the same city.
    func swapPlaces() {
        let oldOrigin = origin
        origin = destination
        destination = oldOrigin
        entryRole = entryRole == .origin ? .destination : .origin
        Place.storedOrigin = origin
        Place.storedDestination = destination
        PlaceRole.storedEntry = entryRole
    }

    // MARK: - Calculations

    var endDate: Date {
        meetingDate.addingTimeInterval(TimeInterval(durationMinutes * 60))
    }

    /// Hours the destination is ahead (+) or behind (−) the origin at the meeting moment.
    var hourDifference: Double {
        let delta = destination.timeZone.secondsFromGMT(for: meetingDate) - origin.timeZone.secondsFromGMT(for: meetingDate)
        return Double(delta) / 3600
    }

    var differenceDescription: String {
        let difference = hourDifference
        guard difference != 0 else { return "\(destination.name) is in the same time zone" }
        let amount = abs(difference)
        let hours = amount == amount.rounded() ? String(Int(amount)) : String(format: "%.1f", amount)
        let unit = amount == 1 ? "hour" : "hours"
        let direction = difference > 0 ? "ahead of" : "behind"
        return "\(destination.name) is \(hours) \(unit) \(direction) \(origin.name)"
    }

    /// Calendar-day difference of the meeting between the two places (−1, 0 or +1).
    var dayShift: Int {
        func dayNumber(in zone: TimeZone) -> Int {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = zone
            let parts = calendar.dateComponents([.year, .month, .day], from: meetingDate)
            let utc = Calendar(identifier: .gregorian).date(from: parts) ?? meetingDate
            return Int(utc.timeIntervalSinceReferenceDate / 86_400)
        }
        return dayNumber(in: destination.timeZone) - dayNumber(in: origin.timeZone)
    }

    /// Day difference of the converted place compared with the place the time was entered in.
    var otherDayShift: Int {
        entryRole == .origin ? dayShift : -dayShift
    }

    var dayShiftLabel: String {
        switch otherDayShift {
        case 1...: "Next day in \(otherPlace.name)"
        case ..<0: "Previous day in \(otherPlace.name)"
        default: "Same day"
        }
    }

    func comfort(at place: Place, for date: Date? = nil) -> MeetingComfort {
        MeetingComfort(hour: hour(of: date ?? meetingDate, in: place.timeZone))
    }

    /// Start times on the meeting's day (origin time) that fall in work hours for both places.
    var suggestedTimes: [Date] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = origin.timeZone
        let startOfDay = calendar.startOfDay(for: meetingDate)
        return (0..<48).compactMap { halfHour in
            let candidate = startOfDay.addingTimeInterval(TimeInterval(halfHour * 1800))
            let ok = comfort(at: origin, for: candidate) == .workHours
                && comfort(at: destination, for: candidate) == .workHours
            return ok ? candidate : nil
        }
    }

    /// A ready-to-paste summary of the meeting in both time zones.
    var shareSummary: String {
        let name = title.isEmpty ? "Meeting" : title
        var lines = [
            name,
            "\(origin.name): \(fullString(meetingDate, in: origin))",
            "\(destination.name): \(fullString(meetingDate, in: destination))",
            "Duration: \(durationMinutes) min",
        ]
        if !location.isEmpty { lines.append("Location: \(location)") }
        if !videoLink.isEmpty { lines.append("Join: \(videoLink)") }
        if !notes.isEmpty { lines.append(notes) }
        return lines.joined(separator: "\n")
    }

    /// Notes stored with the calendar event, including the time for the other side.
    var calendarNotes: String {
        var lines = [
            "\(origin.name): \(fullString(meetingDate, in: origin))",
            "\(destination.name): \(fullString(meetingDate, in: destination))",
        ]
        if !notes.isEmpty { lines.append(""); lines.append(notes) }
        return lines.joined(separator: "\n")
    }

    // MARK: - Formatting

    func timeString(_ date: Date, in place: Place) -> String {
        var style = Date.FormatStyle(date: .omitted, time: .shortened)
        style.timeZone = place.timeZone
        return date.formatted(style)
    }

    func dateString(_ date: Date, in place: Place) -> String {
        var style = Date.FormatStyle.dateTime.weekday(.wide).month(.wide).day().year()
        style.timeZone = place.timeZone
        return date.formatted(style)
    }

    func shortDateString(_ date: Date, in place: Place) -> String {
        var style = Date.FormatStyle.dateTime.weekday(.abbreviated).month(.abbreviated).day()
        style.timeZone = place.timeZone
        return date.formatted(style)
    }

    func fullString(_ date: Date, in place: Place) -> String {
        "\(dateString(date, in: place)), \(timeString(date, in: place)) \(place.zoneAbbreviation(at: date))"
    }

    func hour(of date: Date, in zone: TimeZone) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.component(.hour, from: date)
    }

    // MARK: - Helpers

    /// The current time with seconds dropped, used as the starting meeting time.
    static func currentMinute(from date: Date = .now) -> Date {
        Calendar.current.dateInterval(of: .minute, for: date)?.start ?? date
    }

    /// Re-interprets the wall-clock components of `date` from one zone into another.
    static func convertWallClock(_ date: Date, from source: TimeZone, to target: TimeZone) -> Date {
        var sourceCalendar = Calendar(identifier: .gregorian)
        sourceCalendar.timeZone = source
        var targetCalendar = Calendar(identifier: .gregorian)
        targetCalendar.timeZone = target
        let parts = sourceCalendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        return targetCalendar.date(from: parts) ?? date
    }
}

// MARK: - Persistence and the device's own region

extension PlaceRole {
    private static let entryKey = "globeMeet.entryRole"

    /// The last time zone choice, so the app remembers whether you schedule in your time or theirs.
    static var storedEntry: PlaceRole {
        get { UserDefaults.standard.string(forKey: entryKey) == "destination" ? .destination : .origin }
        set { UserDefaults.standard.set(newValue == .destination ? "destination" : "origin", forKey: entryKey) }
    }
}

extension Place {
    private static let originKey = "globeMeet.origin"
    private static let destinationKey = "globeMeet.destination"

    static var storedOrigin: Place? {
        get { load(originKey) }
        set { save(newValue, key: originKey) }
    }

    static var storedDestination: Place? {
        get { load(destinationKey) }
        set { save(newValue, key: destinationKey) }
    }

    /// A place for the device's current time zone, matched to a known city when possible.
    static var currentRegion: Place {
        let zone = TimeZone.current
        if let match = popular.first(where: { $0.timeZoneIdentifier == zone.identifier }) {
            return match
        }
        let city = zone.identifier.split(separator: "/").last.map { $0.replacingOccurrences(of: "_", with: " ") } ?? "My Location"
        // Approximate the longitude from the UTC offset so the globe pin lands in the right region.
        let longitude = Double(zone.secondsFromGMT()) / 3600 * 15
        return Place(name: city, detail: "My time zone", timeZoneIdentifier: zone.identifier, latitude: 30, longitude: longitude)
    }

    private static func load(_ key: String) -> Place? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(Place.self, from: data)
    }

    private static func save(_ place: Place?, key: String) {
        guard let place, let data = try? JSONEncoder().encode(place) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
}
