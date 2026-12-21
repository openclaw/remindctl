import Foundation

public enum ListResolver {
  public static func normalizedName(_ value: String) -> String {
    value
      .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
      .unicodeScalars
      .filter { scalar in
        switch scalar.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter, .decimalNumber:
          return true
        default:
          return false
        }
      }
      .map(String.init)
      .joined()
      .lowercased()
  }

  public static func resolve(_ name: String, in lists: [ReminderList]) throws -> ReminderList {
    if let exact = try unique(lists.filter { $0.title == name }, for: name) { return exact }
    let caseMatches = lists.filter { $0.title.compare(name, options: [.caseInsensitive]) == .orderedSame }
    if let match = try unique(caseMatches, for: name) { return match }
    let normalized = normalizedName(name)
    guard !normalized.isEmpty,
      let match = try unique(lists.filter { normalizedName($0.title) == normalized }, for: name)
    else { throw RemindCoreError.listNotFound(name) }
    return match
  }

  public static func resolveForRead(_ name: String, in lists: [ReminderList]) throws -> [ReminderList] {
    let exactMatches = lists.filter { $0.title == name }
    if !exactMatches.isEmpty {
      return exactMatches
    }

    return [try resolve(name, in: lists)]
  }

  public static func resolveID(_ id: String, in lists: [ReminderList]) throws -> ReminderList {
    let prefix = id.lowercased()
    guard !prefix.isEmpty,
      let match = try unique(lists.filter { $0.id.lowercased().hasPrefix(prefix) }, for: id)
    else { throw RemindCoreError.listNotFound(id) }
    return match
  }

  private static func unique(_ matches: [ReminderList], for input: String) throws -> ReminderList? {
    guard matches.count <= 1 else {
      throw RemindCoreError.ambiguousList(input, matches: matches.map(summary))
    }
    return matches.first
  }

  private static func summary(_ list: ReminderList) -> String {
    "\(list.title) (\(list.id))"
  }
}
