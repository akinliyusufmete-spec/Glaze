import Foundation

/// A plain-text report a user can paste into a bug report. It lists settings and counts, never
/// the contents of notes or drawings.
struct DiagnosticsReport: Equatable {
    struct Section: Equatable {
        var title: String
        var lines: [String]
    }

    var sections: [Section]

    var text: String {
        sections
            .filter { !$0.lines.isEmpty }
            .map { "== \($0.title) ==\n" + $0.lines.joined(separator: "\n") }
            .joined(separator: "\n\n") + "\n"
    }

    /// `key: value` lines in a stable order.
    static func lines(_ pairs: [(String, String)]) -> [String] {
        pairs.map { "\($0.0): \($0.1)" }
    }

    /// Keeps a long log line from flooding the report.
    static func trimmed(_ line: String, limit: Int = 240) -> String {
        let single = line.replacingOccurrences(of: "\n", with: " ")
        return single.count > limit ? String(single.prefix(limit)) + "…" : single
    }
}
