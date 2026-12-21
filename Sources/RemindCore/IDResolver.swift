import Foundation

public enum IDResolver {
  public static let minimumPrefixLength = 4

  public static func resolve(
    _ inputs: [String],
    from reminders: [ReminderItem],
    numericFrom numericReminders: [ReminderItem]? = nil
  ) throws -> [ReminderItem] {
    let sorted = ReminderFiltering.sort(reminders)
    let numericSorted = numericReminders.map(ReminderFiltering.sort) ?? sorted
    var resolved: [ReminderItem] = []
    var seen: Set<String> = []
    func appendUnique(_ item: ReminderItem) {
      if seen.insert(item.id).inserted {
        resolved.append(item)
      }
    }
    for input in inputs {
      let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
      let numericIndex = Int(trimmed)
      if let index = numericIndex, index > 0, index <= numericSorted.count {
        appendUnique(numericSorted[index - 1])
        continue
      }

      if trimmed.count < minimumPrefixLength {
        throw RemindCoreError.invalidIdentifier(trimmed)
      }

      let prefix = trimmed.lowercased()
      let matches = sorted.filter { $0.id.lowercased().hasPrefix(prefix) }
      guard let match = matches.first else {
        if numericIndex != nil {
          throw RemindCoreError.invalidIdentifier(trimmed)
        }
        throw RemindCoreError.reminderNotFound(trimmed)
      }
      if matches.count > 1 {
        throw RemindCoreError.ambiguousIdentifier(trimmed, matches: matches.map { $0.id })
      }
      appendUnique(match)
    }
    return resolved
  }
}
