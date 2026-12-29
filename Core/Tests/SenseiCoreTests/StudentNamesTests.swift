import Testing

@testable import SenseiCore

@Test func cleansPastedList() {
  #expect(parseStudentNames("1. DUPONT  Léa\r\n\n\t2) MARTIN Noé \nMARTIN Noé\n- LE GOFF Jean-Paul")
          == ["DUPONT Léa", "MARTIN Noé", "MARTIN Noé", "LE GOFF Jean-Paul"])
  #expect(duplicateNames(["MARTIN Noé", "DUPONT Léa", "martin noé"]) == ["MARTIN Noé"])
  #expect(parseStudentNames(" \n\t") == [])
}

@Test func stripsListMarkersAndOddSpaces() {
  #expect(parseStudentNames("• DURAND Zoé\n* PETIT Tom\n12.ROUX\u{00A0}\u{00A0}Ana\n3)\tBLANC\u{202F}Max\n-\n4.")
          == ["DURAND Zoé", "PETIT Tom", "ROUX Ana", "BLANC Max"])
}

@Test func keepsHyphensApostrophesAndParticles() {
  let names = ["N'DIAYE Awa", "d'ARC Jeanne", "de LA TOUR Marie-Ève", "LE GOFF Jean-Paul", "O’BRIEN Liam"]
  #expect(parseStudentNames(names.joined(separator: "\n")) == names)
}

@Test func duplicatesIgnoreCaseAccentsAndUnicodeForm() {
  // "é" composed (U+00E9) against "e" followed by a combining acute accent (U+0301)
  #expect(duplicateNames(["Ren\u{00E9}", "Rene\u{0301}"]) == ["Ren\u{00E9}"])
  #expect(duplicateNames(["LEA", "Léa", "léa"]) == ["LEA"])
  #expect(duplicateNames(["Élève A", "Élève B"]) == [])
}

@Test func stripsLongDashMarkers() {
  // iOS autocorrect turns a leading "-" into an en dash or an em dash.
  #expect(parseStudentNames("\u{2013} DURAND Zoé\n\u{2014}PETIT Tom\n\u{2013}\nLE GOFF Jean\u{2013}Paul")
          == ["DURAND Zoé", "PETIT Tom", "LE GOFF Jean\u{2013}Paul"])
}

@Test func stripsABareNumberOnlyBeforeAFullName() {
  #expect(parseStudentNames("3 Élève C\n4\tLE GOFF Jean\n5 de LA TOUR Marie-Ève")
          == ["Élève C", "LE GOFF Jean", "de LA TOUR Marie-Ève"])
  #expect(parseStudentNames("15 filles\n1 élève\n15 Filles et garçons") == ["15 filles", "1 élève", "15 Filles et garçons"])
}

@Test func stripsTheNumbersOfAListInOrder() {
    #expect(parseStudentNames("1 Dupont\n2 Zoé\n3 Élève C") == ["Dupont", "Zoé", "Élève C"])
    // Under the list or above it, a count keeps its number.
    #expect(
        parseStudentNames("Classe\n1 Dupont\n2 Zoé\n5 Exemple\n2 Dispensés\n9 absents")
            == ["Classe", "Dupont", "Zoé", "Exemple", "2 Dispensés", "9 absents"])
    // Counts alone, or a few numbers among names, are not such a list.
    #expect(parseStudentNames("15 Filles\n13 Garçons") == ["15 Filles", "13 Garçons"])
    #expect(parseStudentNames("Zoé\nLéa\n1 Dupont\n2 Exemple") == ["Zoé", "Léa", "1 Dupont", "2 Exemple"])
}

// MARK: Search

@Test(arguments: [
    "Exemple", "exemple zoé", "ZOE", "emp", "zoe exemple", "  zoé  ", "", "jean pierre", "jean-p", "d'a", "d’a",
])
func findsANameByAnyPart(query: String) {
    #expect(nameMatches("EXEMPLE d’Arc  Zoé Jean-Pierre", query))
}

@Test func findsOnlyWhatHoldsEveryWord() {
    #expect(!nameMatches("Élève A", "Élève B"))
    #expect(!nameMatches("Élève A", "eleves"))
    #expect(nameMatches("2de 4", "2DE"))
    #expect(!nameMatches("2de 14", "2de 4"))
}
