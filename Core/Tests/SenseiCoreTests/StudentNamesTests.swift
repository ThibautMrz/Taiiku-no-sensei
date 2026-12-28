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
