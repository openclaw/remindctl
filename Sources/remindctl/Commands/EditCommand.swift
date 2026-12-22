import Commander
import Foundation
import RemindCore

enum EditCommand {
  static var spec: CommandSpec {
    CommandSpec(
      name: "edit",
      abstract: "Edit a reminder",
      discussion: """
        Use an index or ID prefix from the show output.
        --alarm schedules a notification; it does not enable the native Urgent toggle in Reminders.app.
        EventKit does not expose Urgent. To enable it, use Reminders.app.
        """,
      signature: CommandSignatures.withRuntimeFlags(
        CommandSignature(
          arguments: [
            .make(label: "id", help: "Index or ID prefix", isOptional: false)
          ],
          options: [
            .make(label: "title", names: [.short("t"), .long("title")], help: "New title", parsing: .singleValue),
            .make(label: "list", names: [.short("l"), .long("list")], help: "Move to list", parsing: .singleValue),
            .make(
              label: "listID", names: [.long("list-id")], help: "Move to list by ID or ID prefix", parsing: .singleValue
            ),
            .make(label: "due", names: [.short("d"), .long("due")], help: "Set due date", parsing: .singleValue),
            .make(
              label: "alarm", names: [.short("a"), .long("alarm")], help: "Set notification date", parsing: .singleValue
            ),
            .make(label: "notes", names: [.short("n"), .long("notes")], help: "Set notes", parsing: .singleValue),
            .make(
              label: "url",
              names: [.long("url")],
              help: "Set URL (stored in EventKit and shown in Reminders notes)",
              parsing: .singleValue
            ),
          ] + CommandSignatures.repeatAndPriority,
          flags: [
            .make(label: "clearDue", names: [.long("clear-due")], help: "Clear due date"),
            .make(label: "clearAlarm", names: [.long("clear-alarm")], help: "Clear alarm"),
            .make(label: "clearUrl", names: [.long("clear-url")], help: "Clear URL"),
            .make(label: "noRepeat", names: [.long("no-repeat")], help: "Remove recurrence"),
            .make(label: "complete", names: [.long("complete")], help: "Mark completed"),
            .make(label: "incomplete", names: [.long("incomplete")], help: "Mark incomplete"),
          ]
        )
      ),
      usageExamples: [
        "remindctl edit 1 --title \"New title\"",
        "remindctl edit 4A83 --due tomorrow",
        "remindctl edit 4A83 --alarm \"2026-01-03 08:55\"",
        "remindctl edit 4A83 --repeat weekly",
        "remindctl edit 2 --priority high --notes \"Call before noon\"",
        "remindctl edit 3 --clear-due --clear-alarm --no-repeat",
        "remindctl edit 4A83 --url \"https://example.com/product\"",
        "remindctl edit 4A83 --clear-url",
      ]
    ) { values, runtime in
      let update = try parseUpdate(values)
      let store = RemindersStore()
      let reminder = try await store.resolveInput(values.argument(0))
      let updated = try await store.updateReminder(id: reminder.id, update: update)
      OutputRenderer.printReminder(updated, format: runtime.outputFormat)
    }
  }

  static func parseUpdate(_ values: ParsedValues) throws -> ReminderUpdate {
    let targetList = try CommandHelpers.listTarget(name: values.option("list"), id: values.option("listID"))
    let title = try values.option("title").map(CommandHelpers.parseTitle)
    let notes = values.option("notes")
    let urlUpdate = try parsedURLUpdate(urlValue: values.option("url"), clearURL: values.flag("clearUrl"))

    let dateUpdates = try parsedDateUpdates(
      dueValue: values.option("due"),
      clearDue: values.flag("clearDue"),
      alarmValue: values.option("alarm"),
      clearAlarm: values.flag("clearAlarm")
    )

    var recurrenceUpdate: RecurrenceRule??
    if let repeatValue = values.option("repeat") {
      recurrenceUpdate = try CommandHelpers.parseRecurrence(repeatValue)
    }
    if values.flag("noRepeat") {
      if recurrenceUpdate != nil {
        throw RemindCoreError.operationFailed("Use either --repeat or --no-repeat, not both")
      }
      recurrenceUpdate = .some(nil)
    }

    let priority = try values.option("priority").map(CommandHelpers.parsePriority)
    let completeFlag = values.flag("complete")
    let incompleteFlag = values.flag("incomplete")
    if completeFlag && incompleteFlag {
      throw RemindCoreError.operationFailed("Use either --complete or --incomplete, not both")
    }
    let isCompleted: Bool? = completeFlag ? true : (incompleteFlag ? false : nil)

    let hasChanges =
      title != nil || targetList != nil || notes != nil || urlUpdate != nil || dateUpdates.dueDate != nil
      || dateUpdates.alarmDate != nil || priority != nil || recurrenceUpdate != nil || isCompleted != nil
    if !hasChanges {
      throw RemindCoreError.operationFailed("No changes specified")
    }

    return ReminderUpdate(
      title: title,
      notes: notes,
      url: urlUpdate,
      dueDate: dateUpdates.dueDate,
      alarmDate: dateUpdates.alarmDate,
      recurrenceRule: recurrenceUpdate,
      priority: priority,
      listTarget: targetList,
      isCompleted: isCompleted
    )
  }

  static func parsedURLUpdate(urlValue: String?, clearURL: Bool) throws -> URL?? {
    if let urlValue {
      if clearURL {
        throw RemindCoreError.operationFailed("Use either --url or --clear-url, not both")
      }
      return try CommandHelpers.parseURL(urlValue)
    }
    return clearURL ? .some(nil) : nil
  }

  struct DateUpdates {
    let dueDate: ParsedUserDate??
    let alarmDate: ParsedUserDate??
  }

  static func parsedDateUpdates(
    dueValue: String?,
    clearDue: Bool,
    alarmValue: String?,
    clearAlarm: Bool
  ) throws -> DateUpdates {
    if dueValue != nil && clearDue {
      throw RemindCoreError.operationFailed("Use either --due or --clear-due, not both")
    }
    if alarmValue != nil && clearAlarm {
      throw RemindCoreError.operationFailed("Use either --alarm or --clear-alarm, not both")
    }

    func update(_ value: String?, clear: Bool) throws -> ParsedUserDate?? {
      if let value { return try CommandHelpers.parseDueDate(value) }
      return clear ? .some(nil) : nil
    }
    return try DateUpdates(
      dueDate: update(dueValue, clear: clearDue),
      alarmDate: update(alarmValue, clear: clearAlarm)
    )
  }
}
