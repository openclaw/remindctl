import Commander
import Foundation
import RemindCore

struct LinkResult: Codable, Sendable, Equatable {
  let kind: String
  let id: String
  let title: String
  let url: String
}

enum LinkCommand {
  static var spec: CommandSpec {
    CommandSpec(
      name: "link",
      abstract: "Print a Reminders deep link",
      discussion: "Prints a best-effort Reminders URL for a reminder or list.",
      signature: CommandSignatures.withRuntimeFlags(
        CommandSignature(
          arguments: [
            .make(label: "id", help: "Reminder index or ID prefix", isOptional: true)
          ],
          options: [
            .make(label: "list", names: [.short("l"), .long("list")], help: "List name", parsing: .singleValue),
            .make(label: "listID", names: [.long("list-id")], help: "List ID or ID prefix", parsing: .singleValue),
          ]
        )
      ),
      usageExamples: [
        "remindctl link 1",
        "remindctl link 4A83 --json",
        "remindctl link --list Work",
        "remindctl link --list-id 7A12",
      ]
    ) { values, runtime in
      let target = try CommandHelpers.listTarget(name: values.option("list"), id: values.option("listID"))
      let result = try await resolve(id: values.argument(0), target: target)
      if runtime.outputFormat == .json {
        OutputRenderer.printJSON(result)
      } else {
        Swift.print(result.url)
      }
    }
  }

  static func resolve(id: String?, target: ReminderListTarget?) async throws -> LinkResult {
    let store = RemindersStore()
    if let target {
      guard id == nil else {
        throw RemindCoreError.operationFailed("Use a reminder id or list target, not both")
      }
      try await store.requestAccess()
      let list = try await store.resolveList(target)
      return LinkResult(
        kind: "list", id: list.id, title: list.title, url: ReminderLinks.listURL(id: list.id).absoluteString)
    }

    let reminder = try await store.resolveInput(id)
    return LinkResult(
      kind: "reminder",
      id: reminder.id,
      title: reminder.title,
      url: ReminderLinks.reminderURL(id: reminder.id).absoluteString
    )
  }
}
