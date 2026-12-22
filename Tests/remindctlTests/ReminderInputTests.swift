import RemindCore
import Testing

@testable import remindctl

struct ReminderInputTests {
  @Test("Explicit reminder titles must contain text", arguments: ["", "   ", "\r\n\t"])
  func blankTitle(_ value: String) {
    #expect(throws: RemindCoreError.operationFailed("Missing title.")) {
      try CommandHelpers.parseTitle(value)
    }
  }

  @Test(
    "Invalid edits fail while parsing the update, before looking up a reminder",
    arguments: [
      [], ["--title", ""], ["--title", " \t"], ["--due", "bad"], ["--alarm", "bad"],
      ["--due", "today", "--clear-due"], ["--alarm", "today", "--clear-alarm"],
      ["--url", "invalid"], ["--url", "https://example.com", "--clear-url"],
      ["--priority", "bad"], ["--repeat", "bad"], ["--repeat", "weekly", "--no-repeat"],
      ["--complete", "--incomplete"], ["--list", "Work", "--list-id", "7A12"],
    ])
  func invalidEdit(_ arguments: [String]) throws {
    let values = try CommandRouter().program.resolve(arguments: ["remindctl", "edit", "1"] + arguments).parsedValues
    #expect(throws: RemindCoreError.self) {
      try EditCommand.parseUpdate(values)
    }
  }

  @Test("Keep title spacing and allow clearing notes")
  func validEdit() throws {
    let values = try CommandRouter().program.resolve(arguments: [
      "remindctl", "edit", "1", "--title", "  Buy milk  ", "--notes", "",
    ]).parsedValues
    let update = try EditCommand.parseUpdate(values)
    #expect(update.title == "  Buy milk  ")
    #expect(update.notes?.isEmpty == true)
  }
}
