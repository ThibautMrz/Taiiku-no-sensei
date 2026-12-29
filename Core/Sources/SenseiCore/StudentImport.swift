// The names about to be added to a class, and what has to be checked first.

/// One name of a list. Two students with the same name are never merged: each
/// one is added or left out by itself.
public struct ImportedName: Identifiable, Equatable, Sendable {
    /// The name and its rank among its namesakes, so that a choice stays with it
    /// when the other lines change.
    public struct ID: Hashable, Sendable {
        let key: String
        let rank: Int
    }

    public enum Doubt: Equatable, Sendable {
        /// This many times in the list.
        case repeated(Int)
        case inClass
        case archivedInClass
    }

    public let id: ID
    public let name: String
    /// Place in the list, from 1.
    public let number: Int
    /// Nil when there is nothing to check.
    public let doubt: Doubt?

    /// Twins of the list are two students; a name of the class is the same one.
    public var isAddedByDefault: Bool {
        switch doubt {
        case nil, .repeated: true
        case .inClass, .archivedInClass: false
        }
    }

    /// "N° 3 · 2 fois dans la liste"
    public var doubtText: String? {
        let reason: String
        switch doubt {
        case nil: return nil
        case .repeated(let count): reason = "\(count) fois dans la liste"
        case .inClass: reason = "déjà dans la classe"
        case .archivedInClass: reason = "déjà dans la classe, archivé"
        }
        return "N° \(number) · \(reason)"
    }
}

/// The list with the names to check. `inClass` and `archived` are the students
/// that the class already has.
public func importedNames(_ names: [String], inClass: [String], archived: [String]) -> [ImportedName] {
    let (inClass, archived) = (Set(inClass.map(nameKey)), Set(archived.map(nameKey)))
    let keys = names.map(nameKey)
    let counts = Dictionary(keys.map { ($0, 1) }, uniquingKeysWith: +)
    var ranks: [String: Int] = [:]
    return zip(names, keys).enumerated().map { index, item in
        let (name, key) = item
        ranks[key, default: 0] += 1
        let count = counts[key, default: 1]
        let doubt: ImportedName.Doubt? =
            if inClass.contains(key) {
                .inClass
            } else if archived.contains(key) {
                .archivedInClass
            } else if count > 1 {
                .repeated(count)
            } else {
                nil
            }
        return ImportedName(
            id: ImportedName.ID(key: key, rank: ranks[key, default: 1]), name: name, number: index + 1,
            doubt: doubt)
    }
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
