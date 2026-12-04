import EventKit
import Foundation
import Testing

@testable import RemindCore

@MainActor
struct EventKitDateComponentsTests {
  @Test(
    "Due dates use Gregorian fields and preserve the selected time zone",
    arguments: [Calendar.Identifier.gregorian, .iso8601, .buddhist, .hebrew], [14 * 3600, -10 * 3600]
  )
  func dueDates(identifier: Calendar.Identifier, offset: Int) throws {
    var calendar = Calendar(identifier: identifier)
    calendar.timeZone = try #require(TimeZone(secondsFromGMT: offset))
    var gregorian = Calendar(identifier: .gregorian)
    gregorian.timeZone = calendar.timeZone
    let now = try #require(ISO8601DateFormatter().date(from: "2026-11-21T12:34:56Z"))

    for input in ["2026-11-21", "2026-11-21 12:34", "2026-11-21T12:34:56Z", "today"] {
      let parsed = try #require(DateParsing.parseUserDateWithMetadata(input, now: now, calendar: calendar))
      let components = RemindersStore.calendarComponents(from: parsed, calendar: calendar)
      // Check before calling EventKit: invalid calendars raise an Objective-C exception.
      try #require(components.calendar?.identifier == .gregorian)
      #expect(components.timeZone == calendar.timeZone)
      let fields: Set<Calendar.Component> =
        parsed.isDateOnly ? [.year, .month, .day] : [.year, .month, .day, .hour, .minute, .second]
      let expected = gregorian.dateComponents(fields, from: parsed.date)
      #expect(components.year == expected.year)
      #expect(components.month == expected.month)
      #expect(components.day == expected.day)
      #expect(components.hour == expected.hour)
      #expect(components.minute == expected.minute)
      #expect(components.second == expected.second)

      let reminder = EKReminder(eventStore: EKEventStore())
      reminder.dueDateComponents = components
      let saved = try #require(reminder.dueDateComponents)
      #expect(saved.date == components.date)
      #expect((saved.hour == nil) == parsed.isDateOnly)

      reminder.dueDateComponents = nil
      reminder.dueDateComponents = components
      #expect(reminder.dueDateComponents?.date == components.date)
    }
  }
}
