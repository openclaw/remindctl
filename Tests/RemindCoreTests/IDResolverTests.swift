import Foundation
import Testing

@testable import RemindCore

@MainActor
struct IDResolverTests {
  private func sampleReminders() -> [ReminderItem] {
    [
      ReminderItem(
        id: "abcd1234",
        title: "First",
        notes: nil,
        isCompleted: false,
        completionDate: nil,
        priority: .none,
        dueDate: Date(timeIntervalSince1970: 1_700_000_000),
        listID: "list1",
        listName: "Work"
      ),
      ReminderItem(
        id: "abce5678",
        title: "Second",
        notes: nil,
        isCompleted: false,
        completionDate: nil,
        priority: .none,
        dueDate: Date(timeIntervalSince1970: 1_700_000_100),
        listID: "list1",
        listName: "Work"
      ),
    ]
  }

  @Test("Full IDs are normalized in input order")
  func fullIDsNormalize() {
    let first = "ABCD1234-6C5B-4C39-9F4E-1F2A3B4C5D6E"
    let second = "13132615-1111-4222-8333-444455556666"
    #expect(IDResolver.fullIDs([" \(first.lowercased())\n", second, first]) == [first, second, first])
  }

  @Test(
    "Empty or partial ID requests need the full list",
    arguments: [
      [],
      [""],
      ["1"],
      ["ABCD"],
      ["ABCD1234-6C5B-4C39-9F4E-1F2A3B4C5D6Z"],
      ["ABCD1234-6C5B-4C39-9F4E-1F2A3B4C5D6E", "ABCD"],
      ["ABCD1234-6C5B-4C39-9F4E-1F2A3B4C5D6E", "2"],
    ])
  func partialIDsNeedFullList(_ inputs: [String]) {
    #expect(IDResolver.fullIDs(inputs) == nil)
  }

  @Test("Repeated full IDs resolve to one reminder")
  func repeatedFullIDsResolveOnce() throws {
    let id = "ABCD1234-6C5B-4C39-9F4E-1F2A3B4C5D6E"
    let reminder = ReminderItem(
      id: id,
      title: "First",
      notes: nil,
      isCompleted: false,
      completionDate: nil,
      priority: .none,
      dueDate: nil,
      listID: "list1",
      listName: "Work"
    )
    let resolved = try IDResolver.resolve([id, " \(id.lowercased()) "], from: [reminder])
    #expect(resolved.map(\.id) == [id])
  }

  @Test("Resolve by index")
  func resolveIndex() throws {
    let resolved = try IDResolver.resolve(["1"], from: sampleReminders())
    #expect(resolved.first?.title == "First")
  }

  @Test(
    "Repeated identifiers resolve each reminder once",
    arguments: [
      ["1", "1"],
      ["abcd1234", "abcd1234"],
      ["1", "abcd", " ABCD1234 "],
      ["abcd", "1"],
    ])
  func duplicateIDsResolveOnce(_ inputs: [String]) throws {
    let resolved = try IDResolver.resolve(inputs, from: sampleReminders())
    #expect(resolved.map(\.id) == ["abcd1234"])
  }

  @Test("Deduplication preserves first occurrence order")
  func duplicateIDsPreserveInputOrder() throws {
    let resolved = try IDResolver.resolve(["2", "1", "abce", "abcd"], from: sampleReminders())
    #expect(resolved.map(\.id) == ["abce5678", "abcd1234"])
  }

  @Test("Deduplication uses reminder identity across filtered numeric indexes")
  func duplicateIDsFromFilteredShowOutput() throws {
    let all = sampleReminders()
    let resolved = try IDResolver.resolve(["1", "abce5678", "abcd", "1"], from: all, numericFrom: [all[1]])
    #expect(resolved.map(\.id) == ["abce5678", "abcd1234"])
  }

  @Test("Duplicate targets do not hide invalid subsequent identifiers")
  func duplicateIDsStillValidateEveryInput() {
    #expect(throws: RemindCoreError.reminderNotFound("missing")) {
      _ = try IDResolver.resolve(["1", "1", "missing"], from: sampleReminders())
    }
  }

  @Test("Resolve numeric indexes from filtered show output")
  func resolveIndexFromFilteredShowOutput() throws {
    let all = sampleReminders()
    let resolved = try IDResolver.resolve(["1"], from: all, numericFrom: [all[1]])
    #expect(resolved.first?.title == "Second")
  }

  @Test("Numeric indexes survive reordered fetches with tied sort keys", arguments: [true, false])
  func stableIndexesWithTiedSortKeys(hasDueDate: Bool) throws {
    let items = ["aaaa-1111", "bbbb-2222", "cccc-3333"].map { id in
      ReminderItem(
        id: id,
        title: "Pay invoice",
        notes: nil,
        isCompleted: false,
        completionDate: nil,
        priority: .none,
        dueDate: hasDueDate ? Date(timeIntervalSince1970: 1_700_000_000) : nil,
        listID: "synthetic",
        listName: "Synthetic"
      )
    }
    let displayed = ReminderFiltering.sort(items)
    let fetched = Array(items.reversed())
    #expect(ReminderFiltering.sort(fetched).map(\.id) == displayed.map(\.id))
    for (index, reminder) in displayed.enumerated() {
      let resolved = try IDResolver.resolve([String(index + 1)], from: fetched, numericFrom: fetched)
      #expect(resolved.first?.id == reminder.id)
    }
  }

  @Test("Reject out-of-range indexes without overflow", arguments: [Int.min, -1, 0, 3, Int.max])
  func rejectInvalidIndex(_ index: Int) {
    let input = String(index)
    #expect(throws: RemindCoreError.invalidIdentifier(input)) {
      _ = try IDResolver.resolve([input], from: sampleReminders())
    }
  }

  @Test("Resolve by prefix")
  func resolvePrefix() throws {
    let resolved = try IDResolver.resolve(["abcd"], from: sampleReminders())
    #expect(resolved.first?.title == "First")
  }

  @Test("Ambiguous prefixes show every match in display order")
  func ambiguousPrefixOrder() {
    let due = Date(timeIntervalSince1970: 1_700_000_000)
    func item(_ id: String, _ title: String, dueDate: Date? = nil) -> ReminderItem {
      ReminderItem(
        id: id,
        title: title,
        notes: nil,
        isCompleted: false,
        completionDate: nil,
        priority: .none,
        dueDate: dueDate,
        listID: "synthetic",
        listName: "Synthetic"
      )
    }
    let reminders = [
      item("ABCD-0", "First"),
      item("abcd-1", "Second", dueDate: due),
      item("other", "Other", dueDate: due),
      item("abcd-3", "First", dueDate: due),
      item("abcd-2", "First", dueDate: due),
    ]
    let matches = ["abcd-2", "abcd-3", "abcd-1", "ABCD-0"]
    #expect(throws: RemindCoreError.ambiguousIdentifier("AbCd", matches: matches)) {
      _ = try IDResolver.resolve(["1", " AbCd "], from: reminders, numericFrom: [reminders[2]])
    }
  }

  @Test("Resolve an out-of-range numeric token as an ID prefix")
  func resolveNumericPrefix() throws {
    let reminder = ReminderItem(
      id: "45534C82-FE4E-4C30-ABE1-2243ED31ACC8",
      title: "Numeric prefix",
      notes: nil,
      isCompleted: false,
      completionDate: nil,
      priority: .none,
      dueDate: nil,
      listID: "list1",
      listName: "Work"
    )

    let resolved = try IDResolver.resolve(["4553"], from: [reminder])
    #expect(resolved.map(\.id) == [reminder.id])
  }

  @Test("Prefer a numeric index over an ID prefix only when in range of the filtered list")
  func validIndexPrecedesNumericPrefix() throws {
    let reminders = [
      ReminderItem(
        id: "0001-prefix",
        title: "Prefix match",
        notes: nil,
        isCompleted: false,
        completionDate: nil,
        priority: .none,
        dueDate: nil,
        listID: "list1",
        listName: "Work"
      ),
      ReminderItem(
        id: "other",
        title: "Numeric index",
        notes: nil,
        isCompleted: false,
        completionDate: nil,
        priority: .none,
        dueDate: nil,
        listID: "list1",
        listName: "Work"
      ),
    ]

    let resolved = try IDResolver.resolve(["0001"], from: reminders, numericFrom: [reminders[1]])
    #expect(resolved.map(\.id) == [reminders[1].id])

    let byPrefix = try IDResolver.resolve(["0001"], from: reminders, numericFrom: [])
    #expect(byPrefix.map(\.id) == [reminders[0].id])
  }

  @Test("Reject short prefix")
  func rejectShortPrefix() {
    #expect(throws: RemindCoreError.invalidIdentifier("ab")) {
      _ = try IDResolver.resolve(["ab"], from: sampleReminders())
    }
  }
}
