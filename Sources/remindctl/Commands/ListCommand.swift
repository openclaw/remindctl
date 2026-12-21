import Commander
import Foundation
import RemindCore

enum ListCommand {
  enum Action: Equatable {
    case lists
    case show(ReminderListTarget)
    case multiple([String])
    case create(String)
    case delete(ReminderListTarget)
    case rename(ReminderListTarget, String)
  }

  static var spec: CommandSpec {
    CommandSpec(
      name: "list",
      abstract: "List reminder lists or show list contents",
      discussion: "Without a name, shows all lists. With one or more names, shows reminders in those lists.",
      signature: CommandSignatures.withRuntimeFlags(
        CommandSignature(
          arguments: [
            .make(label: "name", help: "List name(s)", isOptional: true, parsing: .remaining)
          ],
          options: [
            .make(
              label: "listID",
              names: [.long("list-id")],
              help: "Target a list by ID or ID prefix",
              parsing: .singleValue
            ),
            .make(
              label: "rename",
              names: [.short("r"), .long("rename")],
              help: "Rename the list",
              parsing: .singleValue
            ),
          ],
          flags: [
            .make(label: "delete", names: [.short("d"), .long("delete")], help: "Delete the list"),
            .make(label: "create", names: [.long("create")], help: "Create list if missing"),
            .make(label: "force", names: [.short("f"), .long("force")], help: "Skip confirmation prompts"),
          ]
        )
      ),
      usageExamples: [
        "remindctl list",
        "remindctl list Work",
        "remindctl list Work Errands",
        "remindctl list Work --rename Office",
        "remindctl list Work --delete",
        "remindctl list Projects --create",
      ]
    ) { values, runtime in
      let names = values.positional
      let listID = values.option("listID")
      let action = try action(
        names: names,
        listID: listID,
        create: values.flag("create"),
        delete: values.flag("delete"),
        renameTo: values.option("rename"))

      let store = RemindersStore()
      try await store.requestAccess()
      let format = runtime.outputFormat
      switch action {
      case .lists:
        let lists = await store.lists()
        let reminders = try await store.reminders()
        OutputRenderer.printLists(summaries(for: lists, reminders: reminders), format: format)
      case .multiple(let names):
        let items = try await reminders(in: names, store: store)
        OutputRenderer.printReminders(items, format: format)
      case .show(let target):
        OutputRenderer.printReminders(try await store.reminders(matching: target), format: format)
      case .delete(let target):
        let title = try await store.resolveList(target).title
        if !values.flag("force") && !runtime.noInput && Console.isTTY && !Console.confirm("Delete list \"\(title)\"?") {
          return
        }
        try await store.deleteList(target: target)
        if format == .standard { Swift.print("Deleted list \"\(title)\"") }
      case .rename(let target, let newName):
        let title = try await store.resolveList(target).title
        try await store.renameList(target: target, newName: newName)
        if format == .standard { Swift.print("Renamed list \"\(title)\" -> \"\(newName)\"") }
      case .create(let name):
        let existing = try existingListForCreate(name: name, lists: await store.lists())
        let list: ReminderList
        if let existing {
          list = existing
          if format == .standard { Swift.print("List \"\(list.title)\" already exists") }
        } else {
          list = try await store.createList(name: name)
          if format == .standard { Swift.print("Created list \"\(list.title)\"") }
        }
        if format == .json {
          let items = existing == nil ? [] : try await store.reminders(matching: .id(list.id))
          OutputRenderer.printLists(summaries(for: [list], reminders: items), format: format)
        }
      }
    }
  }

  static func action(
    names: [String], listID: String?, create: Bool, delete: Bool, renameTo: String?
  ) throws -> Action {
    let mutations = [create, delete, renameTo != nil].filter { $0 }.count
    guard mutations <= 1 else {
      throw RemindCoreError.operationFailed("Use only one of --create, --delete, or --rename")
    }
    guard !names.contains("") else { throw RemindCoreError.operationFailed("List name cannot be empty") }
    if names.count > 1 {
      guard mutations == 0 else {
        throw RemindCoreError.operationFailed("Only one list name can be used with create, delete, or rename")
      }
      guard listID == nil else {
        throw RemindCoreError.operationFailed("Use either --list or --list-id, not both")
      }
      return .multiple(names)
    }
    if create {
      guard listID == nil else {
        throw RemindCoreError.operationFailed("Use a list name, not --list-id, with --create")
      }
      guard let name = names.first else { throw ParsedValuesError.missingArgument("name") }
      return .create(name)
    }
    guard let target = try CommandHelpers.listTarget(name: names.first, id: listID) else {
      if mutations == 0 { return .lists }
      throw ParsedValuesError.missingArgument("name")
    }
    if delete { return .delete(target) }
    if let renameTo {
      guard !renameTo.isEmpty else { throw RemindCoreError.operationFailed("List name cannot be empty") }
      return .rename(target, renameTo)
    }
    return .show(target)
  }

  static func summaries(
    for lists: [ReminderList],
    reminders: [ReminderItem],
    now: Date = Date(),
    calendar: Calendar = .current
  ) -> [ListSummary] {
    let startOfToday = calendar.startOfDay(for: now)
    var counts: [String: (total: Int, overdue: Int)] = [:]
    for reminder in reminders where !reminder.isCompleted {
      let entry = counts[reminder.listID] ?? (0, 0)
      let overdue = (reminder.dueDate.map { $0 < startOfToday } ?? false) ? 1 : 0
      counts[reminder.listID] = (entry.total + 1, entry.overdue + overdue)
    }

    return lists.map { list in
      let entry = counts[list.id] ?? (0, 0)
      return ListSummary(
        id: list.id,
        title: list.title,
        reminderCount: entry.total,
        overdueCount: entry.overdue
      )
    }
  }

  static func existingListForCreate(name: String, lists: [ReminderList]) throws -> ReminderList? {
    do {
      return try ListResolver.resolve(name, in: lists)
    } catch RemindCoreError.listNotFound {
      return nil
    }
  }

  private static func reminders(in names: [String], store: RemindersStore) async throws -> [ReminderItem] {
    var reminders: [ReminderItem] = []
    var seenNames = Set<String>()
    var seenReminderIDs = Set<String>()
    for name in names where seenNames.insert(name).inserted {
      for reminder in try await store.reminders(in: name) where seenReminderIDs.insert(reminder.id).inserted {
        reminders.append(reminder)
      }
    }
    return reminders
  }
}
