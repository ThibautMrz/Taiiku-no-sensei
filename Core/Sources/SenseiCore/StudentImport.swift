// The names about to be added to a class, and what has to be checked first.

/// One name of a list. Two students with the same name are never merged: each
/// one is added or left out by itself.
public struct ImportedName: Identifiable, Equatable, Sendable {
    /// The name, its rank among its namesakes and the kind of its doubt: a choice
    /// stays with the name when other lines change, and ends with the doubt it was
    /// made for.
    public struct ID: Hashable, Sendable {
        let key: String
        let rank: Int
        let isTwin: Bool
        let isUnlikely: Bool
        /// Whether the doubt comes from a student of the class.
        public let dependsOnClass: Bool
    }

    /// Why a name has to be checked: one reason at least.
    public struct Doubt: Equatable, Sendable {
        /// How many times the list has it.
        let count: Int
        /// The student of the class with this name.
        let known: Known?
        /// More like a total than a name.
        public let isUnlikely: Bool
        /// "2 fois dans la liste, déjà dans la classe : Zoé Exemple"
        public let text: String

        public var isTwin: Bool { count > 1 }
    }

    struct Known: Equatable, Sendable {
        let name: String
        let isArchived: Bool
    }

    public let id: ID
    public let name: String
    /// Place in the list, from 1.
    public let number: Int
    /// Nil when there is nothing to check.
    public let doubt: Doubt?

    /// Twins of the list are two students; a name of the class is the same one.
    public var isAddedByDefault: Bool {
        doubt.map { $0.known == nil && !$0.isUnlikely } ?? true
    }
}

/// The list with the names to check. `inClass` and `archived` are the students
/// that the class already has. "EXEMPLE Zoé" and "Zoé Exemple" are the same name.
public func importedNames(_ names: [String], inClass: [String], archived: [String]) -> [ImportedName] {
    let known = Dictionary(
        grouping: inClass.map { ImportedName.Known(name: $0, isArchived: false) }
            + archived.map { ImportedName.Known(name: $0, isArchived: true) },
        by: { unorderedKey($0.name) })
    let keys = names.map(unorderedKey)
    let counts = Dictionary(keys.map { ($0, 1) }, uniquingKeysWith: +)
    var ranks: [String: Int] = [:]
    return zip(names, keys).enumerated().map { index, item in
        let (name, key) = item
        ranks[key, default: 0] += 1
        // The one written in the same order, or else any of them.
        let same = known[key].flatMap { list in list.first { nameKey($0.name) == nameKey(name) } ?? list.first }
        let doubt = ImportedName.Doubt(
            of: name, count: counts[key, default: 1], known: same, isUnlikely: isUnlikelyName(name))
        let id = ImportedName.ID(
            key: key, rank: ranks[key, default: 1], isTwin: doubt?.isTwin ?? false,
            isUnlikely: doubt?.isUnlikely ?? false, dependsOnClass: same != nil)
        return ImportedName(id: id, name: name, number: index + 1, doubt: doubt)
    }
}

extension ImportedName.Doubt {
    /// Nil without any reason.
    fileprivate init?(of name: String, count: Int, known: ImportedName.Known?, isUnlikely: Bool) {
        var reasons: [String] = []
        if isUnlikely { reasons.append("ne ressemble pas à un nom") }
        if count > 1 { reasons.append("\(count) fois dans la liste") }
        if let known {
            let isSameSpelling = nameKey(known.name) == nameKey(name)
            reasons.append(
                "déjà dans la classe" + (known.isArchived ? ", archivé" : "")
                    + (isSameSpelling ? "" : " : \(known.name)"))
        }
        if reasons.isEmpty { return nil }
        self.init(count: count, known: known, isUnlikely: isUnlikely, text: reasons.joined(separator: ", "))
    }
}

/// The same whatever the order of the words, as a file has the last name first.
private func unorderedKey(_ name: String) -> String {
    nameKey(name.replacing(",", with: " ")).split(separator: " ").sorted().joined(separator: " ")
}

/// A digit, or a first word such as "Total" or "Filles", what is left of "15 Filles Dispensées":
/// the line of a count, not a student.
private func isUnlikelyName(_ name: String) -> Bool {
    let first = nameKey(name).prefix(while: \.isLetter)
    return name.contains(where: \.isNumber)
        || [
            "total", "totaux", "effectif", "effectifs", "nombre", "eleves", "fille", "filles", "garcon", "garcons",
            "absent", "absents", "absente", "absentes", "present", "presents", "presente", "presentes",
            "dispense", "dispenses", "dispensee", "dispensees", "inapte", "inaptes",
        ].contains(first)
}

/// `choices` holds what was decided by hand: true to add, false to leave out.
public func namesToAdd(_ list: [ImportedName], choices: [ImportedName.ID: Bool]) -> [String] {
    list.filter { choices[$0.id] ?? $0.isAddedByDefault }.map(\.name)
}

/// "Ajouter 28 élèves"
public func addStudentsText(_ count: Int) -> String {
    count == 0 ? "Ajouter" : "Ajouter \(count) \(count > 1 ? "élèves" : "élève")"
}

/// "28 élèves et 6 séances seront effacés.", or nil when there is nothing to erase.
public func erasedText(students: Int, sessions: Int) -> String? {
    let studentText = "\(students) \(students > 1 ? "élèves" : "élève")"
    let sessionText = "\(sessions) \(sessions > 1 ? "séances" : "séance")"
    return switch (students, sessions) {
    case (0, 0): nil
    case (_, 0): "\(studentText) \(students > 1 ? "seront effacés" : "sera effacé")."
    case (0, _): "\(sessionText) \(sessions > 1 ? "seront effacées" : "sera effacée")."
    default: "\(studentText) et \(sessionText) seront effacés."
    }
}
