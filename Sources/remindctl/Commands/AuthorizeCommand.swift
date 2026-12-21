import Commander
import Foundation
import RemindCore

enum AuthorizeCommand {
  static var spec: CommandSpec {
    CommandSpec(
      name: "authorize",
      abstract: "Request Reminders access",
      discussion: "Triggers the Reminders permission prompt when available.",
      signature: CommandSignatures.withRuntimeFlags(CommandSignature()),
      usageExamples: [
        "remindctl authorize",
        "remindctl authorize --json",
        "remindctl authorize --quiet",
      ]
    ) { _, runtime in
      let status = try await RemindersStore().requestAuthorization()
      OutputRenderer.printAuthorizationStatus(status, format: runtime.outputFormat)

      switch status {
      case .fullAccess:
        return
      case .writeOnly:
        throw RemindCoreError.writeOnlyAccess
      case .notDetermined, .denied, .restricted:
        throw RemindCoreError.accessDenied
      }
    }
  }
}
