import Commander
import Foundation
import RemindCore

enum InfoCommand {
  static var spec: CommandSpec {
    CommandSpec(
      name: "info",
      abstract: "Show reminder details",
      discussion: "Use an index from the default show view or an ID prefix.",
      signature: CommandSignatures.withRuntimeFlags(
        CommandSignature(
          arguments: [
            .make(label: "id", help: "Index or ID prefix", isOptional: false)
          ]
        )
      ),
      usageExamples: [
        "remindctl info 1",
        "remindctl info 4A83",
        "remindctl info 4A83 --json",
      ]
    ) { values, runtime in
      let reminder = try await RemindersStore().resolveInput(values.argument(0))
      OutputRenderer.printReminderDetail(reminder, format: runtime.outputFormat)
    }
  }
}
