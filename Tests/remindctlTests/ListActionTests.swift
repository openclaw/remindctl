import RemindCore
import Testing

@testable import remindctl

struct ListActionTests {
  @Test(
    "Empty list selectors must not silently select the default list or all lists",
    arguments: ["--list", "--list-id"])
  func emptyListSelector(_ flag: String) throws {
    let values = try CommandRouter().program.resolve(arguments: ["remindctl", "add", "Synthetic", flag, ""])
      .parsedValues
    #expect(throws: RemindCoreError.self) {
      try CommandHelpers.listTarget(name: values.option("list"), id: values.option("listID"))
    }
  }

  @Test("An empty positional list name is not a create target")
  func emptyListName() {
    #expect(throws: RemindCoreError.self) { try action(["", "--create"]) }
  }

  private func action(_ arguments: [String]) throws -> ListCommand.Action {
    let values = try CommandRouter().program.resolve(arguments: ["remindctl", "list"] + arguments).parsedValues
    return try ListCommand.action(
      names: values.positional,
      listID: values.option("listID"),
      create: values.flag("create"),
      delete: values.flag("delete"),
      renameTo: values.option("rename"))
  }

  @Test(
    "Conflicting list mutations are rejected",
    arguments: [
      ["--create", "--delete"], ["--create", "--rename", "New"],
      ["--delete", "--rename", "New"], ["--create", "--delete", "--rename", "New"],
    ])
  func conflictingMutations(_ flags: [String]) {
    #expect(throws: RemindCoreError.operationFailed("Use only one of --create, --delete, or --rename")) {
      try action(["Synthetic"] + flags)
    }
  }

  @Test("Mutations require a target", arguments: [["--create"], ["--delete"], ["--rename", "New"]])
  func missingTarget(_ flags: [String]) {
    #expect(throws: ParsedValuesError.self) {
      try action(flags)
    }
  }

  @Test(
    "Validate all list targets before requesting access",
    arguments: [
      ["--list-id", ""], ["A", ""], ["A", "--rename", ""], ["A", "--list-id", "ABCD"],
    ])
  func invalidListTargets(_ arguments: [String]) {
    #expect(throws: RemindCoreError.self) { try action(arguments) }
  }

  @Test("Valid list reads and mutations retain their action")
  func validActions() throws {
    #expect(try action([]) == .lists)
    #expect(try action(["--list-id", "abcd"]) == .show(.id("abcd")))
    #expect(try action(["One"]) == .show(.name("One")))
    #expect(try action(["First", "Second"]) == .multiple(["First", "Second"]))
    #expect(try action(["Synthetic", "--create"]) == .create("Synthetic"))
    #expect(try action(["Synthetic", "--rename", "New"]) == .rename(.name("Synthetic"), "New"))
    #expect(try action(["--list-id", "abcd", "--delete"]) == .delete(.id("abcd")))
    #expect(throws: RemindCoreError.self) {
      try action(["First", "Second", "--delete"])
    }
    #expect(throws: RemindCoreError.self) {
      try action(["--list-id", "abcd", "--create"])
    }
  }
}
