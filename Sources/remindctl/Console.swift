import Foundation

struct Console {
  static var isTTY: Bool {
    isatty(STDIN_FILENO) != 0
  }

  static func readLine(prompt: String) -> String? {
    Swift.print(prompt, terminator: " ")
    return Swift.readLine()
  }

  static func confirm(_ prompt: String) -> Bool {
    guard let input = readLine(prompt: "\(prompt) [y/N]") else { return false }
    return ["y", "yes"].contains(input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
  }

  static func printError(_ message: String) {
    FileHandle.standardError.write(Data((message + "\n").utf8))
  }
}
