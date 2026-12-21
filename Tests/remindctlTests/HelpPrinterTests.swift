import Testing

@testable import remindctl

@MainActor
struct HelpPrinterTests {
  @Test("Root help includes commands")
  func rootHelp() {
    let specs = CommandRouter.commandSpecs
    let lines = HelpPrinter.renderRoot(version: "0.0.0", rootName: "remindctl", commands: specs)
    for spec in specs {
      #expect(lines.contains("  \(spec.name)\t\(spec.abstract)"))
    }
  }

  @Test("Add and edit help include alarm, location, repeat, and URL options")
  func alarmLocationRepeatAndURLHelp() {
    let addHelp = HelpPrinter.renderCommand(rootName: "remindctl", spec: AddCommand.spec).joined(separator: "\n")
    let editHelp = HelpPrinter.renderCommand(rootName: "remindctl", spec: EditCommand.spec).joined(separator: "\n")

    #expect(addHelp.contains("--alarm"))
    #expect(addHelp.contains("--location"))
    #expect(addHelp.contains("--leaving"))
    #expect(addHelp.contains("--url"))
    #expect(addHelp.contains("--repeat"))
    #expect(editHelp.contains("--alarm"))
    #expect(editHelp.contains("--clear-alarm"))
    #expect(editHelp.contains("--url"))
    #expect(editHelp.contains("--clear-url"))
    #expect(editHelp.contains("--repeat"))
    #expect(editHelp.contains("--no-repeat"))
  }

  @Test("Common help includes exact list targeting and table output")
  func listIDAndFormatHelp() {
    let showHelp = HelpPrinter.renderCommand(rootName: "remindctl", spec: ShowCommand.spec).joined(separator: "\n")
    let addHelp = HelpPrinter.renderCommand(rootName: "remindctl", spec: AddCommand.spec).joined(separator: "\n")

    #expect(showHelp.contains("--list-id"))
    #expect(showHelp.contains("--format"))
    #expect(addHelp.contains("--list-id"))
  }
}
