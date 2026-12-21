import Commander

enum CommandSignatures {
  static let listFilters: [OptionDefinition] = [
    .make(
      label: "list",
      names: [.short("l"), .long("list")],
      help: "Limit to a specific list",
      parsing: .singleValue
    ),
    .make(
      label: "listID",
      names: [.long("list-id")],
      help: "Limit to a list by ID or ID prefix",
      parsing: .singleValue
    ),
  ]

  static let repeatAndPriority: [OptionDefinition] = [
    .make(
      label: "repeat",
      names: [.short("r"), .long("repeat")],
      help: "daily|weekly|biweekly|monthly|yearly|every N days/weeks/months/years",
      parsing: .singleValue
    ),
    .make(
      label: "priority",
      names: [.short("p"), .long("priority")],
      help: "none|low|medium|high",
      parsing: .singleValue
    ),
  ]

  private static func runtimeOptions() -> [OptionDefinition] {
    [
      .make(
        label: "format",
        names: [.long("format")],
        help: "Output format: standard|table|plain|json|quiet",
        parsing: .singleValue
      )
    ]
  }

  private static func runtimeFlags() -> [FlagDefinition] {
    [
      .make(
        label: "jsonOutput",
        names: [.short("j"), .long("json"), .aliasLong("json-output"), .aliasLong("jsonOutput")],
        help: "Emit machine-readable JSON output"
      ),
      .make(
        label: "plainOutput",
        names: [.long("plain")],
        help: "Emit stable line-based output"
      ),
      .make(
        label: "quiet",
        names: [.short("q"), .long("quiet")],
        help: "Only emit minimal output"
      ),
      .make(
        label: "noColor",
        names: [.long("no-color")],
        help: "Disable colored output"
      ),
      .make(
        label: "noInput",
        names: [.long("no-input")],
        help: "Disable interactive prompts"
      ),
    ]
  }

  static func withRuntimeFlags(_ signature: CommandSignature) -> CommandSignature {
    CommandSignature(
      arguments: signature.arguments,
      options: signature.options + runtimeOptions(),
      flags: signature.flags + runtimeFlags(),
      optionGroups: signature.optionGroups
    )
  }
}
