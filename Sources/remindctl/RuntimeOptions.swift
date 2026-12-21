import Commander
import RemindCore

struct RuntimeOptions: Sendable {
  let noInput: Bool
  let outputFormat: OutputFormat

  init(parsedValues: ParsedValues) throws {
    noInput = parsedValues.flag("noInput")
    let format = try Self.outputFormat(named: parsedValues.option("format")?.lowercased())
    if parsedValues.flag("jsonOutput") {
      outputFormat = .json
    } else if parsedValues.flag("plainOutput") {
      outputFormat = .plain
    } else if parsedValues.flag("quiet") {
      outputFormat = .quiet
    } else {
      outputFormat = format
    }
  }

  static func outputFormat(named format: String?) throws -> OutputFormat {
    switch format {
    case "json":
      return .json
    case "plain":
      return .plain
    case "quiet":
      return .quiet
    case "table":
      return .table
    case "standard", "text", nil:
      return .standard
    default:
      throw RemindCoreError.operationFailed(
        "Invalid output format: \"\(format ?? "")\" (use standard|table|plain|json|quiet)")
    }
  }
}
