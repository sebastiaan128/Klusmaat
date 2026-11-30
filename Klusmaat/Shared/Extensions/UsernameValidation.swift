import Foundation

extension String {
  var isValidUsername: Bool {
    let regex = #"^[a-z0-9._]{3,20}$"#
    return self.range(of: regex, options: .regularExpression) != nil
  }

  var trimmed: String {
    trimmingCharacters(in: .whitespacesAndNewlines)
  }
}
