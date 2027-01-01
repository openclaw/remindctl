import Foundation
import RemindCore

enum CommandHelpers {
  static func parseTitle(_ value: String?) throws -> String {
    guard let value, !value.allSatisfy(\.isWhitespace) else {
      throw RemindCoreError.operationFailed("Missing title.")
    }
    return value
  }

  static func parsePriority(_ value: String) throws -> ReminderPriority {
    switch value.lowercased() {
    case "none":
      return .none
    case "low":
      return .low
    case "medium", "med":
      return .medium
    case "high":
      return .high
    default:
      throw RemindCoreError.operationFailed("Invalid priority: \"\(value)\" (use none|low|medium|high)")
    }
  }

  static func parseDueDate(_ value: String) throws -> ParsedUserDate {
    guard let parsed = DateParsing.parseUserDateWithMetadata(value) else {
      throw RemindCoreError.invalidDate(value)
    }
    return parsed
  }

  static func parseURL(_ value: String) throws -> URL {
    let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
    guard
      !trimmed.isEmpty,
      let url = URL(string: trimmed),
      let scheme = url.scheme,
      !scheme.isEmpty
    else {
      throw RemindCoreError.operationFailed("Invalid URL: \"\(value)\" (include a scheme like https://)")
    }
    return url
  }

  static func parseRecurrence(_ value: String) throws -> RecurrenceRule {
    let normalized = value.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
    switch normalized {
    case "daily":
      return RecurrenceRule(frequency: .daily)
    case "weekly":
      return RecurrenceRule(frequency: .weekly)
    case "biweekly":
      return RecurrenceRule(frequency: .weekly, interval: 2)
    case "monthly":
      return RecurrenceRule(frequency: .monthly)
    case "yearly", "annually":
      return RecurrenceRule(frequency: .yearly)
    default:
      return try parseCustomRecurrence(normalized, original: value)
    }
  }

  static func listTarget(name: String?, id: String?) throws -> ReminderListTarget? {
    if name != nil && id != nil {
      throw RemindCoreError.operationFailed("Use either --list or --list-id, not both")
    }
    if let id {
      guard !id.isEmpty else { throw RemindCoreError.operationFailed("List ID cannot be empty") }
      return .id(id)
    }
    if let name {
      guard !name.isEmpty else { throw RemindCoreError.operationFailed("List name cannot be empty") }
      return .name(name)
    }
    return nil
  }

  static func reminder(_ reminder: ReminderItem, matchesSearch query: String) -> Bool {
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return false }
    let haystack = [
      reminder.title,
      reminder.notes ?? "",
      reminder.url?.absoluteString ?? "",
    ].joined(separator: "\n")
    return haystack.range(of: trimmed, options: [.caseInsensitive, .diacriticInsensitive]) != nil
  }

  private static func parseCustomRecurrence(_ normalized: String, original: String) throws -> RecurrenceRule {
    let parts = normalized.split(separator: " ")
    guard parts.count == 3, parts[0] == "every", let interval = Int(parts[1]), interval > 0 else {
      throw invalidRecurrence(original)
    }

    let frequency: RecurrenceFrequency
    switch parts[2] {
    case "day", "days":
      frequency = .daily
    case "week", "weeks":
      frequency = .weekly
    case "month", "months":
      frequency = .monthly
    case "year", "years":
      frequency = .yearly
    default:
      throw invalidRecurrence(original)
    }
    return RecurrenceRule(frequency: frequency, interval: interval)
  }

  private static func invalidRecurrence(_ value: String) -> RemindCoreError {
    RemindCoreError.operationFailed(
      """
      Invalid repeat value: "\(value)" \
      (use daily|weekly|biweekly|monthly|yearly or "every N days/weeks/months/years")
      """
    )
  }
}

extension RemindersStore {
  func resolveInputs(_ inputs: [String]) async throws -> [ReminderItem] {
    guard !inputs.isEmpty else { throw ParsedValuesError.missingArgument("ids") }
    try await requestAccess()
    if let direct = try reminders(withFullIDs: inputs) {
      return try IDResolver.resolve(inputs, from: direct)
    }
    let all = try await reminders()
    return try IDResolver.resolve(inputs, from: all, numericFrom: ReminderFiltering.apply(all, filter: .today))
  }

  func resolveInput(_ input: String?) async throws -> ReminderItem {
    guard let input else { throw ParsedValuesError.missingArgument("id") }
    guard let reminder = try await resolveInputs([input]).first else {
      throw RemindCoreError.reminderNotFound(input)
    }
    return reminder
  }
}
