import Foundation

/// Reads a pasted list, one student per line. Namesakes are kept.
public func parseStudentNames(_ text: String) -> [String] {
    text.split(whereSeparator: \.isNewline).compactMap { line in
        // Tabs, non-breaking spaces and runs of spaces become a single space.
        let collapsed = line.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        // Leading list marker: "1.", "2)", "-", "•", "*", or the en and em dashes of iOS autocorrect.
        let name = collapsed.replacing(/^(?:[0-9]+[.)]|[-\u{2013}\u{2014}•*]) */, with: "")
        return name.isEmpty ? nil : name
    }
}

/// Names appearing more than once, ignoring case and accents, each in its first spelling.
public func duplicateNames(_ names: [String]) -> Set<String> {
    var firstSpellings: [String: String] = [:]
    var duplicates: Set<String> = []
    for name in names {
        let key = name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        if let first = firstSpellings[key] {
            duplicates.insert(first)
        } else {
            firstSpellings[key] = name
        }
    }
    return duplicates
}
