import Foundation
import Testing
@testable import SenseiCore

private func table(_ text: String) throws -> CSVTable {
    try readCSV(Data(text.utf8))
}

private func names(_ text: String) throws -> [String] {
    let csv = try table(text)
    return studentNames(in: csv, columns: guessNameColumns(csv))
}

private func utf16(_ text: String, bigEndian: Bool) -> Data {
    var data = Data(bigEndian ? [0xFE, 0xFF] : [0xFF, 0xFE])
    for unit in text.utf16 {
        let pair = [UInt8(unit >> 8), UInt8(unit & 0xFF)]
        data.append(contentsOf: bigEndian ? pair : pair.reversed())
    }
    return data
}

private let accented = "Nom;Prénom\nÉxemple;Zoé\n"
private let accentedTable = CSVTable(header: ["Nom", "Prénom"], rows: [["Éxemple", "Zoé"]])

// MARK: Encodings

@Test func readsUTF8WithAndWithoutByteOrderMark() throws {
    #expect(try table(accented) == accentedTable)
    #expect(try readCSV(Data([0xEF, 0xBB, 0xBF]) + Data(accented.utf8)) == accentedTable)
}

@Test(arguments: [false, true])
func readsUTF16WithByteOrderMark(bigEndian: Bool) throws {
    #expect(try readCSV(utf16(accented, bigEndian: bigEndian)) == accentedTable)
}

@Test func readsWindows1252() throws {
    var data = Data("Nom;Pr".utf8)
    data.append(0xE9) // é
    data.append(contentsOf: Data("nom\n".utf8))
    data.append(contentsOf: [0x8C, 0x75, 0x92, 0x41, 0x3B, 0xC9, 0x6C, 0x8A, 0x0A]) // Œu’A;ÉlŠ
    #expect(try readCSV(data) == CSVTable(header: ["Nom", "Prénom"], rows: [["Œu’A", "ÉlŠ"]]))
}

@Test func refusesBinaryFiles() {
    let zip = Data([0x50, 0x4B, 0x03, 0x04, 0x14, 0x00, 0x00, 0x00, 0x08, 0x00])
    #expect(throws: CSVError.unreadable) { try readCSV(zip) }
}

@Test func refusesTruncatedUTF16() {
    #expect(throws: CSVError.unreadable) { try readCSV(Data([0xFF, 0xFE, 0x41])) }
}

@Test(arguments: ["", "\n\r\n  \n", ";;\n ; ; \n", "sep=;\n", "Nom;Prénom\n"])
func refusesFilesWithoutStudents(text: String) {
    #expect(throws: CSVError.empty) { try table(text) }
}

// MARK: Separators, quotes and line ends

@Test(arguments: [";", ",", "\t"])
func findsTheSeparator(separator: String) throws {
    let text = "Exemple\(separator)Alice\nModèle\(separator)Bruno\n"
    #expect(try table(text).rows == [["Exemple", "Alice"], ["Modèle", "Bruno"]])
}

@Test func ignoresSeparatorsInsideQuotes() throws {
    let text = "\"Exemple, Alice\";\"A, B, C\"\n\"Modèle, Bruno\";D\n"
    #expect(try table(text).rows == [["Exemple, Alice", "A, B, C"], ["Modèle, Bruno", "D"]])
}

@Test func keepsOneColumnWhenNoSeparatorIsConsistent() throws {
    let text = "Élève A\nÉlève B, dit Bé\nÉlève C\n"
    #expect(try table(text).rows == [["Élève A"], ["Élève B, dit Bé"], ["Élève C"]])
}

@Test func honoursTheExcelSeparatorLine() throws {
    #expect(try table("sep=,\r\nExemple,Alice;x\r\n").rows == [["Exemple", "Alice;x"]])
}

@Test func readsQuotesAndLineBreaksInsideThem() throws {
    let text = "\"Exemple \"\"Bis\"\"\";\"Alice\nAnne\"\nModèle;Bruno\n"
    #expect(try table(text).rows == [["Exemple \"Bis\"", "Alice\nAnne"], ["Modèle", "Bruno"]])
}

@Test(arguments: ["\r\n", "\n", "\r"])
func readsEveryLineEnd(end: String) throws {
    let text = ["Exemple;Alice", "Modèle;Bruno"].joined(separator: end)
    #expect(try table(text).rows == [["Exemple", "Alice"], ["Modèle", "Bruno"]])
}

@Test func keepsEveryLineAfterAMissingClosingQuote() throws {
    let text = "Exemple;Alice\n\"Modèle;Bruno\nTest;Chloé\n"
    #expect(try table(text).rows == [["Exemple", "Alice"], ["\"Modèle", "Bruno"], ["Test", "Chloé"]])
}

@Test func keepsReadingQuotedCellsAfterAnUnclosedQuote() throws {
    let text = "\"a\n" + String(repeating: "\"\"b\n", count: 4_000)
    let rows = try table(text).rows
    #expect(rows.count == 4_001)
    #expect(rows.first == ["\"a"])
    #expect(rows.last == ["b"])
}

@Test func dropsBlankRowsAndPadsShortOnes() throws {
    let text = "Exemple;Alice;6A\n\n;;\nModèle\n"
    #expect(try table(text).rows == [["Exemple", "Alice", "6A"], ["Modèle", "", ""]])
}

@Test func readsAtMost5000Rows() throws {
    let rows = String(repeating: "Exemple;A\n\n", count: 5_000)
    #expect(try table("Nom;Prénom\n" + rows).rows.count == 5_000)
    #expect(throws: CSVError.tooManyRows) { try table("Nom;Prénom\n" + rows + "Exemple;B\n") }
}

// MARK: Header

@Test(arguments: [
    "NOM", " prenom ", "Élève", "Nom de famille", "Nom complet", "Nom et prénom", "Civilité", "SEXE",
    "Classe", "Né(e) le", "Date de naissance", "Last Name", "first name",
])
func recognisesAHeader(title: String) throws {
    #expect(try table("\(title);Autre\nx;y\n").header == [title, "Autre"])
}

@Test func keepsTheFirstRowWhenItIsNotAHeader() throws {
    let csv = try table("Élève A;6A\nÉlève B;6A\n")
    #expect(csv.header == nil)
    #expect(csv.rows.count == 2)
}

@Test(arguments: [
    "Liste 6A\nNom;Prénom\nExemple;Alice\n", "Classe;6A\n;\nNom;Prénom\nExemple;Alice\n",
    "Collège Test\nListe du 01/09\nNom;Prénom\nExemple;Alice\n",
])
func findsTheHeaderUnderTitleLines(text: String) throws {
    let csv = try table(text)
    #expect(csv == CSVTable(header: ["Nom", "Prénom"], rows: [["Exemple", "Alice"]]))
    #expect(try names(text) == ["Exemple Alice"])
}

/// "élève" is here the profile of each person, not a title.
@Test func aTitleRepeatedUnderItselfIsNotAHeader() throws {
    let csv = try table("élève;Exemple;Alice\nélève;Modèle;Bruno\n")
    #expect(csv.header == nil)
    #expect(csv.rows.count == 2)
    #expect(try table("parent;Exemple;Alice\nélève;Modèle;Bruno\n").rows.count == 2)
}

@Test func theFirstLineCanBeReadAsTitlesOrNot() throws {
    let csv = try table("Nom;Prénom\nExemple;Alice\n")
    let without = csv.withHeader(false)
    #expect(without == CSVTable(header: nil, rows: [["Nom", "Prénom"], ["Exemple", "Alice"]]))
    #expect(without.withHeader(true) == csv)
    // Nothing to change.
    #expect(csv.withHeader(true) == csv)
    #expect(without.withHeader(false) == without)
    #expect(CSVTable(header: nil, rows: []).withHeader(true) == CSVTable(header: nil, rows: []))
}

// MARK: Name columns

@Test(arguments: [
    ("Classe;Prénom;Nom", CSVNameColumns(lastName: 2, firstName: 1)),
    ("Classe;Élève;Sexe", CSVNameColumns(fullName: 1)),
    ("Né(e) le;Nom complet;Classe", CSVNameColumns(fullName: 1)),
    ("Sexe;Nom et prénom;Classe", CSVNameColumns(fullName: 1)),
    ("Classe;Nom;Sexe", CSVNameColumns(fullName: 1)),
    ("Classe;Prénom usuel;Nom d’usage", CSVNameColumns(lastName: 2, firstName: 1)),
    ("Classe;Nom usuel;Prénom de l'élève", CSVNameColumns(lastName: 1, firstName: 2)),
    ("Classe;Nom de l'élève;Sexe", CSVNameColumns(fullName: 1)),
    ("Classe;Prénom et nom;Sexe", CSVNameColumns(fullName: 1)),
    ("Classe;Last name;First name", CSVNameColumns(lastName: 1, firstName: 2)),
])
func guessesColumnsFromTheHeader(header: String, expected: CSVNameColumns) throws {
    #expect(guessNameColumns(try table(header + "\nx;y;z\n")) == expected)
}

@Test func guessesAFullNameForASingleColumn() throws {
    #expect(guessNameColumns(try table("Élève A\nÉlève B\n")) == CSVNameColumns(fullName: 0))
}

@Test func skipsDatesNumbersClassesAndSexWithoutHeader() throws {
    let text = """
    1;6A;01/09/2015;F;Exemple;Alice;Terminale B
    2;6A;02/10/2015;M;Modèle;Bruno;Terminale B
    """
    #expect(guessNameColumns(try table(text)) == CSVNameColumns(lastName: 4, firstName: 5))
}

@Test func guessesNothingWhenNoColumnHoldsText() throws {
    #expect(guessNameColumns(try table("1;6A\n2;6B\n")) == CSVNameColumns())
}

@Test func guessesFromTheRowsWhenTheHeaderNamesNoNameColumn() throws {
    #expect(guessNameColumns(try table("Classe;Identité\n6A;Élève A\n")) == CSVNameColumns(fullName: 1))
}

@Test func columnsAreCalledByTheirTitleOrByWhatTheyHold() throws {
    #expect(columnTitles(try table("Nom; ;Prénom\nExemple;6A;Alice\n")) == ["Nom", "Colonne 2 (6A)", "Prénom"])
    #expect(columnTitles(try table("Exemple;\n;Alice\n")) == ["Colonne 1 (Exemple)", "Colonne 2 (Alice)"])
    #expect(columnTitles(CSVTable(header: ["", "Nom"], rows: [])) == ["Colonne 1", "Nom"])
}

@Test(arguments: [
    "Nom de naissance;Nom d'usage;Prénom", "Nom d'usage;Nom de naissance;Prénom", "Nom;Nom usuel;Prénom",
])
func prefersTheUsualName(header: String) throws {
    let csv = try table(header + "\nExemple;Modèle;Alice\n")
    let usual = try #require(csv.header?.firstIndex { $0.hasPrefix("Nom d'usage") || $0 == "Nom usuel" })
    #expect(
        guessNameColumns(csv) == CSVNameColumns(lastName: usual, firstName: 2, lastNameFallback: 1 - usual))
}

@Test func prefersTheUsualFirstNameAndTheNameToThatOfBirth() throws {
    #expect(
        guessNameColumns(try table("Nom de naissance;Nom;Prénom;Prénom usuel\nTest;Exemple;Alice;Ali\n"))
            == CSVNameColumns(lastName: 1, firstName: 3, lastNameFallback: 0, firstNameFallback: 2))
}

/// Many files fill the usual name only when it is another one. Each row then
/// takes its own: no line decides for the class.
@Test(arguments: [
    // Filled only when it is another one.
    ("Exemple;;Alice\nModèle;Test;Bruno\nEssai; ;Chloé", ["Exemple Alice", "Test Bruno", "Essai Chloé"]),
    // One blank cell.
    ("Exemple;Usage;Alice\nModèle;Test;Bruno\nEssai;;Chloé", ["Usage Alice", "Test Bruno", "Essai Chloé"]),
    // A line under the list.
    ("Exemple;Usage;Alice\nModèle;Test;Bruno\nTotal;;", ["Usage Alice", "Test Bruno", "Total"]),
])
func aBlankUsualNameIsReplacedInItsRowOnly(rows: String, expected: [String]) throws {
    #expect(try names("Nom de naissance;Nom d'usage;Prénom\n" + rows + "\n") == expected)
}

@Test func aBlankUsualFirstNameIsReplacedInItsRowOnly() throws {
    let text = "Nom;Prénom;Prénom usuel\nExemple;Alice;\nModèle;Bruno;Nono\n"
    #expect(try names(text) == ["Exemple Alice", "Modèle Nono"])
}

/// Without a first name column too.
@Test func aBlankUsualNameAloneIsReplacedInItsRow() throws {
    #expect(try names("Nom;Nom d'usage\nExemple Alice;\nModèle Bruno;Test Bruno\n") == ["Exemple Alice", "Test Bruno"])
    // The other first name is not a last name.
    #expect(try names("Prénom;Prénom usuel;Identité\nAlice;;Exemple\nBruno;Nono;Modèle\n") == ["Exemple Alice", "Modèle Nono"])
}

/// Two columns with the same title can be those of a parent.
@Test func aSecondColumnOfTheSameKindReplacesNothing() throws {
    #expect(try names("Nom;Prénom;Nom;Prénom\nExemple;;Modèle;Bruno\n") == ["Exemple"])
}

@Test func aColumnChosenByHandIsTheOnlyOneRead() throws {
    let csv = try table("Nom de naissance;Nom d'usage;Prénom;Prénom usuel\nExemple;;Alice;\nModèle;Test;Bruno;Nono\n")
    var columns = guessNameColumns(csv)
    #expect(studentNames(in: csv, columns: columns) == ["Exemple Alice", "Test Nono"])
    columns.lastName = 1
    #expect(columns == CSVNameColumns(lastName: 1, firstName: 3, firstNameFallback: 2))
    columns.firstName = 3
    #expect(columns == CSVNameColumns(lastName: 1, firstName: 3))
    #expect(studentNames(in: csv, columns: columns) == ["Test Nono"])
}

/// Alone, a first name would lose the last one.
@Test func aFirstNameTitleIsCompletedFromTheRows() throws {
    #expect(
        guessNameColumns(try table("Classe;Identité;Prénom\n6A;Exemple;Alice\n"))
            == CSVNameColumns(lastName: 1, firstName: 2))
    #expect(
        guessNameColumns(try table("Prénom;Identité\nAlice;Exemple\n"))
            == CSVNameColumns(lastName: 1, firstName: 0))
    #expect(guessNameColumns(try table("Classe;Prénom\n6A;Alice\n")) == CSVNameColumns(firstName: 1))
}

// MARK: Names

@Test func writesLastNameThenFirstNameKeepingNamesakesInOrder() throws {
    let text = "Prénom;Nom\nZoé;EXEMPLE\nAlice;MODÈLE\nZoé;EXEMPLE\n"
    #expect(try names(text) == ["EXEMPLE Zoé", "MODÈLE Alice", "EXEMPLE Zoé"])
}

@Test func cleansNamesAsAPastedListAndDropsEmptyOnes() throws {
    let text = "Élève;Classe\n\"  1. Élève\u{00A0}\u{00A0}A \";6A\n;6A\n\"Élève\nB\";6A\n"
    #expect(try names(text) == ["Élève A", "Élève B"])
}

@Test func dropsTheCommaOfAFullName() throws {
    #expect(try names("Élève;Classe\nEXEMPLE, Zoé;6A\n\"MODÈLE,Léa\";6A\n") == ["EXEMPLE Zoé", "MODÈLE Léa"])
}

@Test func keepsARowWithOnlyOneOfTheTwoNames() throws {
    #expect(try names("Nom;Prénom\nExemple;\n;Alice\n") == ["Exemple", "Alice"])
}

@Test func ignoresMissingOrUnknownColumns() throws {
    let csv = try table("Exemple;Alice\n")
    #expect(studentNames(in: csv, columns: CSVNameColumns()) == [])
    #expect(studentNames(in: csv, columns: CSVNameColumns(fullName: 7)) == [])
}
