import Foundation

/// Reads a pasted list, one student per line. Namesakes are kept.
public func parseStudentNames(_ text: String) -> [String] {
    let names = text.split(whereSeparator: \.isNewline).compactMap { line in
        // Tabs, non-breaking spaces and runs of spaces become a single space.
        let collapsed = line.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        // Leading list marker: "1.", "2)", "-", "•", "*", or the en and em dashes of iOS autocorrect.
        let name = collapsed.replacing(/^(?:[0-9]+[.)]|[-\u{2013}\u{2014}•*]) */, with: "")
        return name.isEmpty ? nil : name
    }
    // "1 Dupont", "2 Zoé": when most lines have a number above the ones before, these
    // are the numbers of the list. A count under it, "2 Dispensés", is not above.
    var highest = -1
    let isNext = names.map { name in
        guard let number = bareNumber(name), number > highest else { return false }
        highest = number
        return true
    }
    let nextCount = isNext.count { $0 }
    let isNumberedList = nextCount > 1 && nextCount * 2 > names.count
    return zip(names, isNext).map { name, isNext in
        withoutBareNumber(name, capitalizedWords: isNumberedList && isNext ? 1 : 2)
    }
}

private func bareNumber(_ name: String) -> Int? {
    name.split(separator: " ").first.flatMap { $0.allSatisfy(\.isWholeNumber) ? Int($0) : nil }
}

/// "3 LE GOFF Jean" as "LE GOFF Jean", but "15 filles" as it is: that number is
/// a count, and the line has to be told apart from a student. The number goes only
/// before this many words with a capital.
private func withoutBareNumber(_ name: String, capitalizedWords: Int) -> String {
    let words = name.split(separator: " ")
    guard let number = words.first, number.allSatisfy(\.isWholeNumber),
        words.dropFirst().count(where: { $0.first?.isUppercase == true }) >= capitalizedWords
    else { return name }
    return words.dropFirst().joined(separator: " ")
}

/// Names appearing more than once, ignoring case and accents, each in its first spelling.
public func duplicateNames(_ names: [String]) -> Set<String> {
    var firstSpellings: [String: String] = [:]
    var duplicates: Set<String> = []
    for name in names {
        let key = nameKey(name)
        if let first = firstSpellings[key] {
            duplicates.insert(first)
        } else {
            firstSpellings[key] = name
        }
    }
    return duplicates
}

/// The same for two spellings of one name: case, accents, spaces, hyphens and
/// the kind of apostrophe do not count.
func nameKey(_ name: String) -> String {
    name.replacing("\u{2019}", with: "'").replacing("-", with: " ")
        .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        .split(whereSeparator: \.isWhitespace).joined(separator: " ")
}

/// Whether a search finds this name: by any part of it, or by the starts of
/// several of its words in any order. An empty search finds everything.
public func nameMatches(_ name: String, _ query: String) -> Bool {
    let (name, query) = (nameKey(name), nameKey(query))
    if query.isEmpty || name.contains(query) { return true }
    let words = name.split(separator: " ")
    return query.split(separator: " ").allSatisfy { part in words.contains { $0.hasPrefix(part) } }
}
