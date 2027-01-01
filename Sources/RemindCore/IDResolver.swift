import Foundation

public enum IDResolver {
  public static let minimumPrefixLength = 4

  /// Returns canonical UUIDs in input order, or nil if the request needs the full list.
  public static func fullIDs(_ inputs: [String]) -> [String]? {
    guard !inputs.isEmpty else { return nil }
    var ids: [String] = []
    for input in inputs {
      let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
      guard let uuid = UUID(uuidString: trimmed) else { return nil }
      ids.append(uuid.uuidString)
    }
    return ids
  }

  public static func resolve(
    _ inputs: [String],
    from reminders: [ReminderItem],
    numericFrom numericReminders: [ReminderItem]? = nil
  ) throws -> [ReminderItem] {
    // Unique ID prefixes need no display order. Only sort the list an index refers to.
    let numericItems = numericReminders ?? reminders
    lazy var numericSorted = ReminderFiltering.sort(numericItems)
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
      if let index = numericIndex, index > 0, index <= numericItems.count {
        appendUnique(numericSorted[index - 1])
        continue
      }

      if trimmed.count < minimumPrefixLength {
        throw RemindCoreError.invalidIdentifier(trimmed)
      }

      let prefix = trimmed.lowercased()
      func matchesPrefix(_ item: ReminderItem) -> Bool {
        item.id.lowercased().hasPrefix(prefix)
      }
      var matches = reminders.lazy.filter(matchesPrefix).makeIterator()
      guard let match = matches.next() else {
        if numericIndex != nil {
          throw RemindCoreError.invalidIdentifier(trimmed)
        }
        throw RemindCoreError.reminderNotFound(trimmed)
      }
      if matches.next() != nil {
        let sorted = numericReminders == nil ? numericSorted : ReminderFiltering.sort(reminders)
        let ids = sorted.compactMap { matchesPrefix($0) ? $0.id : nil }
        throw RemindCoreError.ambiguousIdentifier(trimmed, matches: ids)
      }
      appendUnique(match)
    }
    return resolved
  }
}
