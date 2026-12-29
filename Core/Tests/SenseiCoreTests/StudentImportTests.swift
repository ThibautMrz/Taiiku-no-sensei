import Testing
@testable import SenseiCore

private typealias Doubt = ImportedName.Doubt

@Test func aListWithoutNamesakeRaisesNoDoubt() {
    let list = importedNames(["Élève A", "Élève B"], inClass: ["Élève C"], archived: [])
    #expect(list.map(\.name) == ["Élève A", "Élève B"])
    #expect(list.map(\.number) == [1, 2])
    #expect(list.allSatisfy { $0.doubt == nil && $0.isAddedByDefault })
    #expect(namesToAdd(list, choices: [:]) == ["Élève A", "Élève B"])
}

@Test func twinsOfTheListAreBothCheckedAndBothAdded() {
    let list = importedNames(["Élève A", "Élève B", "eleve  a"], inClass: [], archived: [])
    #expect(list.map(\.doubt) == [.repeated(2), nil, .repeated(2)])
    #expect(namesToAdd(list, choices: [:]) == ["Élève A", "Élève B", "eleve  a"])
    // One of the two can be left out, and only that one.
    #expect(namesToAdd(list, choices: [list[2].id: false]) == ["Élève A", "Élève B"])
    #expect(namesToAdd(list, choices: [list[0].id: false]) == ["Élève B", "eleve  a"])
}

@Test func aNameOfTheClassIsLeftOutUnlessChosen() {
    let list = importedNames(
        ["ELEVE A", "Élève B", "Élève C", "Élève A"], inClass: ["Élève A"], archived: ["Élève B"])
    #expect(list.map(\.doubt) == [.inClass, .archivedInClass, nil, .inClass])
    #expect(namesToAdd(list, choices: [:]) == ["Élève C"])
    #expect(namesToAdd(list, choices: [list[0].id: true]) == ["ELEVE A", "Élève C"])
}

@Test func aChoiceStaysOnItsNameWhenAnotherLineIsAdded() {
    let before = importedNames(["Élève A", "Élève A"], inClass: [], archived: [])
    let after = importedNames(["Élève Z", "Élève A", "Élève A"], inClass: [], archived: [])
    #expect(namesToAdd(after, choices: [before[1].id: false]) == ["Élève Z", "Élève A"])
    #expect(Set(after.map(\.id)).count == 3)
}

@Test func aDoubtIsToldInWords() {
    let list = importedNames(
        ["Élève A", "Élève A", "Élève B", "Élève C", "Élève D"], inClass: ["Élève B"], archived: ["Élève C"])
    #expect(
        list.map(\.doubtText) == [
            "N° 1 · 2 fois dans la liste", "N° 2 · 2 fois dans la liste", "N° 3 · déjà dans la classe",
            "N° 4 · déjà dans la classe, archivé", nil,
        ])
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
