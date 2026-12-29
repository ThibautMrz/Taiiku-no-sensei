import Testing
@testable import SenseiCore

private func texts(_ names: [String], inClass: [String] = [], archived: [String] = []) -> [String?] {
    importedNames(names, inClass: inClass, archived: archived).map { $0.doubt?.text }
}

@Test func aListWithoutNamesakeRaisesNoDoubt() {
    let list = importedNames(["Élève A", "Élève B"], inClass: ["Élève C"], archived: [])
    #expect(list.map(\.name) == ["Élève A", "Élève B"])
    #expect(list.map(\.number) == [1, 2])
    #expect(list.allSatisfy { $0.doubt == nil && $0.isAddedByDefault })
    #expect(namesToAdd(list, choices: [:]) == ["Élève A", "Élève B"])
}

@Test func twinsOfTheListAreBothCheckedAndBothAdded() {
    let list = importedNames(["Élève A", "Élève B", "eleve  a"], inClass: [], archived: [])
    #expect(list.map { $0.doubt?.isTwin } == [true, nil, true])
    #expect(namesToAdd(list, choices: [:]) == ["Élève A", "Élève B", "eleve  a"])
    // One of the two can be left out, and only that one.
    #expect(namesToAdd(list, choices: [list[2].id: false]) == ["Élève A", "Élève B"])
    #expect(namesToAdd(list, choices: [list[0].id: false]) == ["Élève B", "eleve  a"])
}

@Test func aNameOfTheClassIsLeftOutUnlessChosen() {
    let list = importedNames(
        ["ELEVE A", "Élève B", "Élève C"], inClass: ["Élève A"], archived: ["Élève B"])
    #expect(list.map(\.isAddedByDefault) == [false, false, true])
    #expect(namesToAdd(list, choices: [:]) == ["Élève C"])
    #expect(namesToAdd(list, choices: [list[0].id: true]) == ["ELEVE A", "Élève C"])
}

/// A file has "NOM Prénom" where the teacher typed "Prénom Nom".
@Test func theOrderOfTheWordsDoesNotHideAKnownName() {
    let list = importedNames(
        ["EXEMPLE Zoé", "MODELE Léa", "TEST, Jean-Paul", "ESSAI Ana", "Ana Essai", "AUTRE Zoé"],
        inClass: ["Zoé Exemple", "Léa Modèle"], archived: ["Jean Paul Test"])
    #expect(
        list.map { $0.doubt?.text } == [
            "déjà dans la classe : Zoé Exemple", "déjà dans la classe : Léa Modèle",
            "déjà dans la classe, archivé : Jean Paul Test", "2 fois dans la liste", "2 fois dans la liste", nil,
        ])
    #expect(namesToAdd(list, choices: [:]) == ["ESSAI Ana", "Ana Essai", "AUTRE Zoé"])
    #expect(Set(list.map(\.id)).count == 6)
}

@Test func theClosestSpellingOfTheClassIsTheOneTold() {
    #expect(
        texts(["Thomas Martin"], inClass: ["Martin Thomas", "Thomas Martin"]) == ["déjà dans la classe"])
}

@Test func everyReasonIsTold() {
    #expect(
        texts(["Élève A", "Élève A", "Élève B", "Élève C"], inClass: ["Élève A"], archived: ["Élève B"]) == [
            "2 fois dans la liste, déjà dans la classe", "2 fois dans la liste, déjà dans la classe",
            "déjà dans la classe, archivé", nil,
        ])
}

@Test(arguments: ["Total 2", "TOTAL", "Total : deux", "Effectif", "Effectifs", "nombre d'élèves", "28 élèves", "6A", "Élève 4",
    "15 filles", "13 garçons", "1 élève", "2 dispensés", "15 Filles", "28 Élèves Présents",
    "15 Filles Dispensées", "12 Garçons Inaptes", "1 Fille Dispensée", "1 Garçon Inapte", "Filles : quinze",
    "3 Absents Excusés", "1 Absente Excusée", "2 Dispensées Longue Durée", "Présents : 26", "Inapte", "Absentes",
])
func aLineThatIsNotANameIsLeftOutUnlessChosen(line: String) {
    let list = importedNames(parseStudentNames(line), inClass: [], archived: [])
    #expect(list.map { $0.doubt?.text } == ["ne ressemble pas à un nom"])
    #expect(list.map { $0.doubt?.isUnlikely } == [true])
    #expect(namesToAdd(list, choices: [:]) == [])
    #expect(namesToAdd(list, choices: [list[0].id: true]) == [list[0].name])
}

@Test func ordinaryNamesAreNeverTakenForATotal() {
    let demo = ["Élève A", "Élève AJ", "Élève F Prénom-Composé", "Élève d'une autre classe", "TOTALLI Zoé", "Zoé Total",
        "PRÉSENTIN Zoé", "ABSENTI Léa", "Dispensac Bruno", "INAPTEL Ana", "Zoé Présent",
    ]
    #expect(texts(demo).allSatisfy { $0 == nil })
    // The numbers of a pasted list are not a part of the names.
    let pasted = parseStudentNames("1. Élève A\n2) Élève B\n3 Élève C\n4\tÉlève D\n- Élève E")
    #expect(pasted == ["Élève A", "Élève B", "Élève C", "Élève D", "Élève E"])
    #expect(texts(pasted).allSatisfy { $0 == nil })
}

/// Pasted alone, two counts look like a numbered list.
@Test func countsPastedAloneAddNobody() {
    let list = importedNames(parseStudentNames("12 Absents\n15 Présents"), inClass: [], archived: [])
    #expect(list.count == 2)
    #expect(namesToAdd(list, choices: [:]) == [])
}

@Test func aChoiceStaysOnItsNameWhenAnotherLineIsAdded() {
    let before = importedNames(["Élève A", "Élève A"], inClass: [], archived: [])
    let after = importedNames(["Élève Z", "Élève A", "Élève A"], inClass: [], archived: [])
    #expect(namesToAdd(after, choices: [before[1].id: false]) == ["Élève Z", "Élève A"])
    #expect(Set(after.map(\.id)).count == 3)
}

/// After a change of class, a choice made for a doubt goes with it.
@Test func aChoiceEndsWithItsDoubt() {
    let known = importedNames(["Élève A", "Élève B"], inClass: ["Élève A"], archived: [])
    let unknown = importedNames(["Élève A", "Élève B"], inClass: [], archived: [])
    #expect(namesToAdd(unknown, choices: [known[0].id: false]) == ["Élève A", "Élève B"])
    #expect(namesToAdd(known, choices: [unknown[0].id: true]) == ["Élève B"])
    #expect(known.map(\.id.dependsOnClass) == [true, false])
    // A name without any doubt can be left out too.
    #expect(namesToAdd(known, choices: [known[1].id: false]) == [])
}

@Test(arguments: [(0, "Ajouter"), (1, "Ajouter 1 élève"), (28, "Ajouter 28 élèves")])
func theButtonTellsHowManyAreAdded(count: Int, text: String) {
    #expect(addStudentsText(count) == text)
}

@Test(arguments: [
    (28, 6, "28 élèves et 6 séances seront effacés."), (1, 1, "1 élève et 1 séance seront effacés."),
    (28, 1, "28 élèves et 1 séance seront effacés."), (1, 0, "1 élève sera effacé."),
    (2, 0, "2 élèves seront effacés."), (0, 1, "1 séance sera effacée."), (0, 6, "6 séances seront effacées."),
    (0, 0, nil),
])
func aDeletionTellsWhatItErases(students: Int, sessions: Int, text: String?) {
    #expect(erasedText(students: students, sessions: sessions) == text)
}
