import Commander
import Foundation
import RemindCore

struct CommandRouter {
  let rootName = "remindctl"
  let version: String
  let program: Program

  static let commandSpecs: [CommandSpec] = [
    ShowCommand.spec,
    ListCommand.spec,
    SearchCommand.spec,
    InfoCommand.spec,
    AddCommand.spec,
    EditCommand.spec,
    CompleteCommand.spec,
    DeleteCommand.spec,
    StatusCommand.spec,
    AuthorizeCommand.spec,
    DoctorCommand.spec,
    ExportCommand.spec,
    LinkCommand.spec,
    OpenCommand.spec,
    CompletionCommand.spec,
  ]

  init() {
    self.version = CommandRouter.resolveVersion()
    let descriptor = CommandDescriptor(
      name: rootName,
      abstract: "Manage Apple Reminders from the terminal",
      discussion: nil,
      signature: CommandSignature(),
      subcommands: Self.commandSpecs.map(\.descriptor),
      defaultSubcommandName: "show"
    )
    self.program = Program(descriptors: [descriptor])
  }

  func run(argv: [String] = CommandLine.arguments) async -> Int32 {
    var argv = applyAliases(argv)
    let controlArguments = argv.prefix { $0 != "--" }

    if controlArguments.contains("--version") || controlArguments.contains("-V") {
      Swift.print(version)
      return 0
    }

    if controlArguments.contains("--help") || controlArguments.contains("-h") {
      printHelp(for: argv)
      return 0
    }

    argv = rewriteImplicitShow(argv)

    do {
      let invocation = try program.resolve(arguments: [rootName] + argv.dropFirst())
      guard let commandName = invocation.path.last,
        let spec = Self.commandSpecs.first(where: { $0.name == commandName })
      else {
        Console.printError("Unknown command")
        HelpPrinter.printRoot(version: version, rootName: rootName, commands: Self.commandSpecs)
        return 1
      }
      let runtime = try RuntimeOptions(parsedValues: invocation.parsedValues)
      try await spec.run(invocation.parsedValues, runtime)
      return 0
    } catch let error as CommanderProgramError {
      Console.printError(error.description)
      if case .missingSubcommand = error {
        HelpPrinter.printRoot(version: version, rootName: rootName, commands: Self.commandSpecs)
      }
      return 1
    } catch {
      Console.printError(error.localizedDescription)
      return 1
    }
  }

  private func applyAliases(_ argv: [String]) -> [String] {
    guard argv.count >= 2 else { return argv }
    var copy = argv
    switch copy[1] {
    case "lists", "ls": copy[1] = "list"
    case "rm": copy[1] = "delete"
    case "done": copy[1] = "complete"
    default: break
    }
    return copy
  }

  private func rewriteImplicitShow(_ argv: [String]) -> [String] {
    guard argv.count >= 2 else { return argv }
    let token = argv[1]
    guard !token.hasPrefix("-"), !Self.commandSpecs.contains(where: { $0.name == token }),
      ReminderFiltering.parse(token) != nil
    else { return argv }
    var copy = argv
    copy.insert("show", at: 1)
    return copy
  }

  private func printHelp(for argv: [String]) {
    let name = argv.dropFirst().first { $0 != "--help" && $0 != "-h" }
    if let spec = Self.commandSpecs.first(where: { $0.name == name }) {
      HelpPrinter.printCommand(rootName: rootName, spec: spec)
    } else {
      HelpPrinter.printRoot(version: version, rootName: rootName, commands: Self.commandSpecs)
    }
  }

  private static func resolveVersion() -> String {
    if let envVersion = ProcessInfo.processInfo.environment["REMINDCTL_VERSION"], !envVersion.isEmpty {
      return envVersion
    }
    return RemindctlVersion.current
  }
}
