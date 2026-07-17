import Foundation

/// Best-effort E.164 phone normalization. Contact matching only works when both
/// users store numbers in the same normalized form, so we funnel everything here.
///
/// NOTE: this is a pragmatic heuristic (default region assumed US/+1). For robust
/// international handling, swap in a real library like PhoneNumberKit later.
enum PhoneNumber {
    /// Common region → calling code. Extend as needed.
    private static let callingCodes: [String: String] = [
        "US": "1", "CA": "1", "GB": "44", "AU": "61", "DE": "49",
        "FR": "33", "IN": "91", "MX": "52", "BR": "55", "JP": "81"
    ]

    static func defaultCallingCode(region: String = Locale.current.region?.identifier ?? "US") -> String {
        callingCodes[region.uppercased()] ?? "1"
    }

    /// Returns a normalized E.164 string like "+14155550123", or nil if it can't.
    static func normalize(_ raw: String, region: String = Locale.current.region?.identifier ?? "US") -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }

        if trimmed.hasPrefix("+") {
            let digits = trimmed.dropFirst().filter(\.isNumber)
            return digits.isEmpty ? nil : "+\(digits)"
        }

        var digits = trimmed.filter(\.isNumber)
        if digits.isEmpty { return nil }

        // International prefix "00" → "+"
        if digits.hasPrefix("00") {
            digits = String(digits.dropFirst(2))
            return digits.isEmpty ? nil : "+\(digits)"
        }

        let cc = defaultCallingCode(region: region)
        // US-style: 10 digits → prepend +1; 11 digits starting with the code → +digits.
        if cc == "1" {
            if digits.count == 11, digits.hasPrefix("1") { return "+\(digits)" }
            if digits.count == 10 { return "+1\(digits)" }
        }
        if digits.hasPrefix(cc) { return "+\(digits)" }
        return "+\(cc)\(digits)"
    }
}
