import Foundation

/// The picture shown behind a sequence. The raw value is the name of the asset.
public enum SportBanner: String, CaseIterable, Sendable {
    case volleyball = "banner-volley-ball"
    case basketball = "banner-basket-ball"
    case badminton = "banner-badminton"
    case athletics = "banner-athletisme"
    case strength = "banner-musculation"
    case handball = "banner-handball"
    case dance = "banner-danse"
    case step = "banner-step"
    case orienteering = "banner-course-orientation"
    case climbing = "banner-escalade"
    case swimming = "banner-natation"
    case gymnastics = "banner-gymnastique"
    case tableTennis = "banner-tennis-de-table"
    case football = "banner-football"
}

/// The banner of an activity typed freely, or nil for the generic background.
///
/// Whole words only: "Cours" is not "CO". The name of a sport wins over an event
/// that several sports have, such as a relay. Between two sports, the first named
/// wins, and at the same place the longer name: "Tennis de table" is not "Tennis".
public func sportBanner(for activity: String) -> SportBanner? {
    let words = bannerWords(activity)
    if let banner = wholeNames[words.joined(separator: " ")] { return banner }
    if let sport = firstMatch(in: words, of: sportNames) { return sport.banner }
    return firstMatch(in: words, of: athleticEvents)?.banner ?? (hasDistance(words) ? .athletics : nil)
}

private struct SportName {
    let words: [String]
    /// Nil for a sport that has no picture, but whose name holds another one.
    let banner: SportBanner?

    init(_ name: String, _ banner: SportBanner?) {
        words = name.split(separator: " ").map(String.init)
        self.banner = banner
    }
}

private func names(_ banner: SportBanner?, _ names: String...) -> [SportName] {
    names.map { SportName($0, banner) }
}

/// As `bannerWords` writes them: small letters, no accent, one space.
private let sportNames: [SportName] =
    names(.volleyball, "volley", "volleyball", "volley ball", "beach volley")
    + names(.basketball, "basket", "basketball", "basket ball")
    + names(.badminton, "badminton", "bad")
    + names(.athletics, "athletisme", "athle", "demi fond", "1 2 fond")
    + names(.strength, "musculation", "muscu", "renforcement musculaire", "renfo")
    + names(.handball, "handball", "hand", "hand ball")
    + names(
        .dance, "danse", "danses", "hip hop", "breakdance", "break dance", "modern jazz", "salsa",
        "bachata", "tango", "valse", "zumba", "choregraphie")
    + names(.step, "step")
    + names(.orienteering, "co", "c o", "course d orientation", "course orientation")
    + names(.climbing, "escalade", "grimpe", "grimper")
    + names(
        .swimming, "natation", "nage", "nages", "crawl", "piscine", "savoir nager",
        "sauvetage aquatique")
    + names(.gymnastics, "gymnastique", "gym")
    + names(.tableTennis, "tennis de table", "tennis table", "table tennis", "ping pong", "ping")
    + names(.football, "football", "foot", "foot ball", "futsal")
    + names(nil, "football americain", "foot americain", "flag football")

private let athleticEvents: [SportName] =
    names(
        .athletics, "relais", "haies", "sprint", "course de vitesse", "vitesse", "course de duree",
        "course en duree", "course longue", "course a pied", "marathon", "cross country",
        "course de cross", "endurance", "lancer", "lancers", "javelot",
        "disque", "marteau", "poids", "saut en hauteur", "saut hauteur", "saut en longueur",
        "saut longueur", "saut a la perche", "saut perche", "triple saut", "pentabond")

/// Known only when nothing else is written: "Saut de cheval" is gymnastics,
/// "Cross-training" is not a race, and "AP orientation" is about studies.
private let wholeNames: [String: SportBanner] = [
    "saut": .athletics, "sauts": .athletics, "cross": .athletics, "orientation": .orienteering, "tt": .tableTennis,
]

private func firstMatch(in words: [String], of names: [SportName]) -> SportName? {
    for start in words.indices {
        let rest = words[start...]
        if let longest = names.filter({ rest.starts(with: $0.words) }).max(by: { $0.words.count < $1.words.count }) {
            return longest
        }
    }
    return nil
}

/// "3 × 500 m" and "800 m". Without metres, only from 100: "3 × 3" can be basketball.
private func hasDistance(_ words: [String]) -> Bool {
    words.indices.contains { index in
        guard let distance = Int(words[index]) else { return false }
        let isInMetres = index + 1 < words.count && ["m", "metres"].contains(words[index + 1])
        let isRepeated = index >= 2 && words[index - 1] == "x" && Int(words[index - 2]) != nil
        return isRepeated ? isInMetres || distance >= 100 : isInMetres && distance >= 100
    }
}

/// "3×500m" as "3", "x", "500", "m". "Co-animation" stays one word, so that it is
/// not "CO"; every other hyphen is a space.
private func bannerWords(_ text: String) -> [String] {
    let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).lowercased()
        .replacing("×", with: "x")
        .replacing(/\bco[-\u{2010}\u{2011}]/, with: "co")
        .replacing(/(\d)\s*x\s*(?=\d)/) { "\($0.output.1) x " }
        .replacing(/(\d)(?=[a-z])/) { "\($0.output.1) " }
    return folded.split { !$0.isLetter && !$0.isNumber }.map(String.init)
}
