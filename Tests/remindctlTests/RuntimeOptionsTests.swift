import Testing

@testable import remindctl

struct RuntimeOptionsTests {
  @Test("Output flags keep precedence while invalid formats still fail")
  func outputFlags() throws {
    func format(_ args: [String]) throws -> OutputFormat {
      let values = try CommandRouter().program.resolve(arguments: ["remindctl", "show"] + args).parsedValues
      return try RuntimeOptions(parsedValues: values).outputFormat
    }
    #expect(try format(["--format", "TABLE"]) == .table)
    #expect(try format(["--quiet", "--format", "table"]) == .quiet)
    #expect(try format(["--plain", "--quiet"]) == .plain)
    #expect(try format(["--json", "--plain", "--quiet"]) == .json)
    #expect(throws: Error.self) { try format(["--json", "--format", "invalid"]) }
  }

  @Test("Runtime format validation rejects unknown values")
  func rejectsUnknownFormat() throws {
    #expect(try RuntimeOptions.outputFormat(named: "json") == .json)
    #expect(try RuntimeOptions.outputFormat(named: "table") == .table)
    #expect(throws: Error.self) {
      _ = try RuntimeOptions.outputFormat(named: "jsn")
    }
  }
}
