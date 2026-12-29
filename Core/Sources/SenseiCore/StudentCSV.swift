import Foundation

/// The cells of a CSV file. Every row, and the header when there is one, has the same number of cells.
public struct CSVTable: Equatable, Sendable {
    public let header: [String]?
    public let rows: [[String]]
}

extension CSVTable {
    /// The same cells, with the first line read as titles or as a student.
    public func withHeader(_ hasHeader: Bool) -> CSVTable {
        if hasHeader, header == nil, let first = rows.first {
            return CSVTable(header: first, rows: Array(rows.dropFirst()))
        }
        if !hasHeader, let header { return CSVTable(header: nil, rows: [header] + rows) }
        return self
    }
}

public enum CSVError: Error, Equatable {
    case unreadable, empty, tooManyRows
}

/// The columns holding the names, by index. A fallback is read in the rows where its
/// column is blank, and goes when that column is chosen again.
public struct CSVNameColumns: Equatable, Sendable {
    public var lastName: Int? { didSet { lastNameFallback = nil } }
    public var firstName: Int? { didSet { firstNameFallback = nil } }
    public var fullName: Int?
    public private(set) var lastNameFallback: Int?
    public private(set) var firstNameFallback: Int?

    public init(
        lastName: Int? = nil, firstName: Int? = nil, fullName: Int? = nil,
        lastNameFallback: Int? = nil, firstNameFallback: Int? = nil
    ) {
        self.lastName = lastName
        self.firstName = firstName
        self.fullName = fullName
        self.lastNameFallback = lastNameFallback
        self.firstNameFallback = firstNameFallback
    }
}

private let maxRows = 5_000

/// Reads a CSV file as exported by Pronote or a spreadsheet: any usual encoding and separator.
public func readCSV(_ data: Data) throws -> CSVTable {
    var text = Array(try decode(data).unicodeScalars)[...]
    let separator = declaredSeparator(&text) ?? guessSeparator(text)
    // One more than the limit for the header, and one more to notice a larger file.
    var rows = records(in: text, separator: separator, limit: maxRows + 2)

    var header: [String]?
    if let index = headerIndex(in: rows) {
        header = rows[index]
        // The lines above it, such as the name of the class, hold no student.
        rows.removeFirst(index + 1)
    }
    guard rows.count <= maxRows else { throw CSVError.tooManyRows }
    guard !rows.isEmpty else { throw CSVError.empty }

    let width = max(header?.count ?? 0, rows.map(\.count).max() ?? 0)
    func padded(_ row: [String]) -> [String] {
        row + Array(repeating: "", count: width - row.count)
    }
    return CSVTable(header: header.map(padded), rows: rows.map(padded))
}

/// Finds the name columns from the header titles, or else from what the rows hold.
public func guessNameColumns(_ table: CSVTable) -> CSVNameColumns {
    if let header = table.header {
        let titles = header.map(foldTitle)
        /// The name used in class first, that of birth last. The next one replaces it
        /// in the rows where it is blank; not one of the same kind, which can be a parent's.
        func best(_ known: Set<String>, usual: Set<String>, birth: Set<String> = []) -> (Int?, fallback: Int?) {
            func rank(_ column: Int) -> Int {
                usual.contains(titles[column]) ? 0 : birth.contains(titles[column]) ? 2 : 1
            }
            let columns = titles.indices.filter { known.contains(titles[$0]) }
            guard let first = columns.min(by: { (rank($0), $0) < (rank($1), $1) }) else { return (nil, nil) }
            let others = columns.filter { rank($0) > rank(first) }
            return (first, others.min { (rank($0), $0) < (rank($1), $1) })
        }
        let (last, lastFallback) = best(
            lastNameTitles, usual: ["nom d'usage", "nom usuel"], birth: ["nom de naissance"])
        let (first, firstFallback) = best(firstNameTitles, usual: ["prenom usuel", "prenom d'usage"])
        let full = titles.firstIndex { fullNameTitles.contains($0) }
        if let last, let first {
            return CSVNameColumns(
                lastName: last, firstName: first, lastNameFallback: lastFallback, firstNameFallback: firstFallback)
        }
        if full == nil, let last, let lastFallback {
            return CSVNameColumns(lastName: last, lastNameFallback: lastFallback)
        }
        if let column = full ?? last { return CSVNameColumns(fullName: column) }
        if let first {
            return CSVNameColumns(
                lastName: nameLikeColumns(table).first { !firstNameTitles.contains(titles[$0]) },
                firstName: first, firstNameFallback: firstFallback)
        }
    }

    let columns = nameLikeColumns(table)
    if columns.count >= 2 { return CSVNameColumns(lastName: columns[0], firstName: columns[1]) }
    return CSVNameColumns(fullName: columns.first)
}

/// The columns where most of the filled cells look like names.
private func nameLikeColumns(_ table: CSVTable) -> [Int] {
    (table.rows.first?.indices ?? 0..<0).filter { column in
        let values = table.rows.map { fold($0[column]) }.filter { !$0.isEmpty }
        return values.count(where: looksLikeName) * 2 > values.count
    }
}

/// What to call each column: its title, or its number with the first thing it holds.
public func columnTitles(_ table: CSVTable) -> [String] {
    (0..<(table.header ?? table.rows.first ?? []).count).map { column in
        func clean(_ cell: String) -> String { cell.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
        if let title = table.header.map({ clean($0[column]) }), !title.isEmpty { return title }
        let sample = table.rows.lazy.map { clean($0[column]) }.first { !$0.isEmpty }
        return "Colonne \(column + 1)" + (sample.map { " (\($0))" } ?? "")
    }
}

/// The names to add, "LAST First" as Pronote prints them, in the order of the file. Namesakes are kept.
public func studentNames(in table: CSVTable, columns: CSVNameColumns) -> [String] {
    let parts: [(column: Int?, fallback: Int?)] =
        columns.fullName.map { [($0, nil)] }
        ?? [(columns.lastName, columns.lastNameFallback), (columns.firstName, columns.firstNameFallback)]
    let lines = table.rows.map { row in
        func cell(_ column: Int?) -> String {
            guard let column, row.indices.contains(column) else { return "" }
            // A cell may hold line breaks; "EXEMPLE, Zoé" is a last name then a first name.
            return row[column].replacing(",", with: " ").split(whereSeparator: \.isWhitespace).joined(separator: " ")
        }
        return parts.map { part in
            let name = cell(part.column)
            return name.isEmpty ? cell(part.fallback) : name
        }.joined(separator: " ")
    }
    // The rest is cleaned like a pasted list.
    return parseStudentNames(lines.joined(separator: "\n"))
}

// MARK: - Encoding

private func decode(_ data: Data) throws -> String {
    let bytes = [UInt8](data)
    let text: String
    if bytes.starts(with: [0xFF, 0xFE]) || bytes.starts(with: [0xFE, 0xFF]) {
        guard bytes.count.isMultiple(of: 2) else { throw CSVError.unreadable }
        let bigEndian = bytes[0] == 0xFE
        let units = stride(from: 2, to: bytes.count, by: 2).map { index in
            let (high, low) = bigEndian ? (bytes[index], bytes[index + 1]) : (bytes[index + 1], bytes[index])
            return UInt16(high) << 8 | UInt16(low)
        }
        text = String(decoding: units, as: UTF16.self)
    } else {
        let body = bytes.starts(with: [0xEF, 0xBB, 0xBF]) ? bytes.dropFirst(3) : bytes[...]
        text = String(bytes: body, encoding: .utf8) ?? decodeWindows1252(body)
    }
    // Text never holds NUL: this is a zip, a spreadsheet or another binary file.
    guard !text.unicodeScalars.contains("\0") else { throw CSVError.unreadable }
    return text
}

/// The characters of the bytes 0x80 to 0x9F; the other bytes are their own code point.
/// Done by hand so that Linux and Apple platforms read the same text.
private let windows1252: [Unicode.Scalar] = Array(
    "€\u{81}‚ƒ„…†‡ˆ‰Š‹Œ\u{8D}Ž\u{8F}\u{90}‘’“”•–—˜™š›œ\u{9D}žŸ".unicodeScalars
)

private func decodeWindows1252(_ bytes: ArraySlice<UInt8>) -> String {
    var scalars = String.UnicodeScalarView()
    for byte in bytes {
        scalars.append((0x80...0x9F).contains(byte) ? windows1252[Int(byte) - 0x80] : Unicode.Scalar(byte))
    }
    return String(scalars)
}

// MARK: - Cells

private let separators: [Unicode.Scalar] = [";", "\t", ","]

/// The "sep=;" line that Excel understands. It is removed from the text.
private func declaredSeparator(_ text: inout ArraySlice<Unicode.Scalar>) -> Unicode.Scalar? {
    let line = text.prefix { $0 != "\r" && $0 != "\n" }
    guard line.count == 5, String(String.UnicodeScalarView(line.prefix(4))).lowercased() == "sep=",
          let separator = line.last, separators.contains(separator)
    else { return nil }
    text = text.dropFirst(line.count)
    return separator
}

/// The separator giving the same number of columns, two or more, to the most of the first rows.
private func guessSeparator(_ text: ArraySlice<Unicode.Scalar>) -> Unicode.Scalar {
    var best: (separator: Unicode.Scalar, share: Double) = ("\0", 0)
    for separator in separators {
        let widths = records(in: text, separator: separator, limit: 20).map(\.count)
        let counts = Dictionary(widths.map { ($0, 1) }, uniquingKeysWith: +)
        // The most frequent width; the wider one when two are as frequent.
        guard let common = counts.max(by: { ($0.value, $0.key) < ($1.value, $1.key) }), common.key >= 2
        else { continue }
        let share = Double(common.value) / Double(widths.count)
        if share > best.share { best = (separator, share) }
    }
    // NUL never appears in the text: without any candidate, each line stays in one cell.
    return best.separator
}

/// Splits the text into rows of cells (RFC 4180), skipping blank rows and stopping at `limit` rows.
private func records(in text: ArraySlice<Unicode.Scalar>, separator: Unicode.Scalar, limit: Int) -> [[String]] {
    // Where the last run of an odd number of quotes starts: only such a run can close a quoted cell.
    var lastClosingRun = text.startIndex - 1
    var index = text.startIndex
    while index < text.endIndex {
        let end = text[index...].firstIndex { $0 != "\"" } ?? text.endIndex
        if !(end - index).isMultiple(of: 2) { lastClosingRun = index }
        index = max(end, index + 1)
    }

    var rows: [[String]] = []
    var row: [String] = []
    var cell = String.UnicodeScalarView()
    var quoted = false
    var atCellStart = true

    func endCell() {
        row.append(String(cell))
        cell = .init()
        atCellStart = true
    }
    func endRow() {
        endCell()
        // A row of spaces and separators is blank, whichever separator the file uses.
        let blank = row.allSatisfy { $0.unicodeScalars.allSatisfy { $0.properties.isWhitespace || separators.contains($0) } }
        if !blank { rows.append(row) }
        row = []
    }

    index = text.startIndex
    while index < text.endIndex, rows.count < limit {
        let scalar = text[index]
        index += 1
        if quoted {
            if scalar != "\"" {
                cell.append(scalar)
            } else if index < text.endIndex, text[index] == "\"" {
                cell.append(scalar)
                index += 1
            } else {
                quoted = false
            }
        } else if scalar == separator {
            endCell()
        } else if scalar == "\r" || scalar == "\n" {
            if scalar == "\r", index < text.endIndex, text[index] == "\n" { index += 1 }
            endRow()
        } else {
            if scalar == "\"", atCellStart {
                let end = text[index...].firstIndex { $0 != "\"" } ?? text.endIndex
                // A quote that nothing closes is an ordinary character, so that no line is swallowed.
                quoted = !(end - index).isMultiple(of: 2) || lastClosingRun >= end
            }
            if !quoted { cell.append(scalar) }
            atCellStart = false
        }
    }
    if rows.count < limit { endRow() }
    return rows
}

// MARK: - Columns

private let lastNameTitles: Set = [
    "nom", "nom de famille", "nom d'usage", "nom usuel", "nom de naissance", "nom de l'eleve", "nom eleve",
    "last name",
]
private let firstNameTitles: Set = [
    "prenom", "prenoms", "prenom usuel", "prenom d'usage", "premier prenom", "prenom de l'eleve", "prenom eleve",
    "first name",
]
private let fullNameTitles: Set = fullNameSureTitles.union(["eleve", "eleves"])
private let fullNameSureTitles: Set = [
    "nom complet", "nom et prenom", "nom et prenoms", "noms et prenoms", "nom prenom", "prenom et nom", "prenom nom",
    "nom et prenom de l'eleve",
]
private let headerTitles = lastNameTitles.union(firstNameTitles).union(fullNameTitles)
    .union(["civilite", "sexe", "classe", "ne(e) le", "date de naissance"])
/// Those that nobody would write beside a name. "Élève" can also tell who a person is.
private let sureTitles = lastNameTitles.union(firstNameTitles).union(fullNameSureTitles)

/// The first of the top lines that surely names a column, as a file can start
/// with the class or the school. Otherwise the first line, when it holds a title.
private func headerIndex(in rows: [[String]]) -> Int? {
    func holdsTitle(_ index: Int, among titles: Set<String>) -> Bool {
        rows[index].indices.contains { column in
            let title = foldTitle(rows[index][column])
            // Twice in its column, it is a value and not a title.
            return titles.contains(title)
                && rows.count { $0.indices.contains(column) && foldTitle($0[column]) == title } == 1
        }
    }
    let top = rows.indices.prefix(10)
    return top.first { holdsTitle($0, among: sureTitles) }
        ?? top.prefix(1).first { holdsTitle($0, among: headerTitles) }
}

/// The same with the straight apostrophe of the titles above.
private func foldTitle(_ text: String) -> String {
    fold(text).replacing("\u{2019}", with: "'")
}

/// Ignores accents, case and extra spaces.
private func fold(_ text: String) -> String {
    text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
}

/// Letters and no digit, and neither a sex, a civility nor a school level. Takes a folded value.
private func looksLikeName(_ value: String) -> Bool {
    let others: Set = ["f", "g", "m", "m.", "mr", "mme", "mlle", "fille", "garcon", "feminin", "masculin"]
    let levels = ["seconde", "premiere", "terminale"]
    return value.contains(where: \.isLetter) && !value.contains(where: \.isNumber)
        && !others.contains(value) && !levels.contains { value.hasPrefix($0) }
}
