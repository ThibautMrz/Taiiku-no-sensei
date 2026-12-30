import Testing

@testable import SenseiCore

struct SportBannerTests {
    @Test(arguments: [
        ("Volley-ball", SportBanner.volleyball), ("volley", .volleyball), ("VOLLEYBALL", .volleyball),
        ("Beach-volley", .volleyball), ("Basket-ball", .basketball), ("Basket 3x3", .basketball),
        ("Badminton", .badminton), ("Bad", .badminton),
        ("Athlétisme", .athletics), ("Athle\u{301}tisme", .athletics), ("Demi-fond", .athletics),
        ("Demi fond", .athletics), ("Relais 4 x 60 m", .athletics), ("Haies", .athletics),
        ("Course de vitesse", .athletics), ("Lancer de javelot", .athletics), ("Saut en hauteur", .athletics),
        ("Musculation", .strength), ("Muscu", .strength), ("Handball", .handball), ("Hand", .handball),
        ("Danse", .dance), ("  danse   contemporaine ", .dance), ("Hip-hop", .dance), ("Salsa", .dance),
        ("Step", .step), ("STEP\u{A0}débutant", .step),
        ("Course d'orientation", .orienteering), ("Course d’orientation", .orienteering), ("CO", .orienteering),
        ("C.O.", .orienteering), ("Escalade", .climbing), ("Natation", .swimming),
        ("Gymnastique", .gymnastics), ("Gym", .gymnastics), ("Tennis de table", .tableTennis),
        ("Ping-pong", .tableTennis), ("TT", .tableTennis), ("Tennis table", .tableTennis),
        ("1/2 fond", .athletics), ("Saut", .athletics), ("Sauts", .athletics), ("Saut hauteur", .athletics),
        ("Marathon", .athletics), ("Cross", .athletics), ("Cross-country", .athletics),
        ("Course de cross", .athletics), ("Endurance", .athletics), ("Lancer", .athletics),
        ("Orientation", .orienteering), ("Savoir nager", .swimming), ("Sauvetage aquatique", .swimming),
        ("Grimper", .climbing), ("Renfo", .strength), ("Football", .football), ("Foot", .football), ("Futsal", .football),
    ])
    func aNameHasItsBanner(_ activity: String, _ banner: SportBanner) {
        #expect(sportBanner(for: activity) == banner)
    }

    @Test(arguments: ["3 × 500 m", "3x500m", "3 X 500 m", "3×500\u{A0}m", "500 m", "2 x 300 mètres", "3x500", "3 x 500", "3 × 500", "800 m", "1000m",
        "4 x 60 m"])
    func aDistanceIsAthletics(_ activity: String) {
        #expect(sportBanner(for: activity) == .athletics)
    }

    @Test(arguments: [
        "", "   ", "×", "Tennis", "Acrosport", "Ultimate", "Rugby", "Cours", "Cohésion", "Co-animation",
        "Badge", "Handicap", "Gymnase", "Stepper", "Football américain", "3 x 3", "3x3", "4 x 4", "Arts du cirque",
        "Cross-training", "Cross fit", "CrossFit", "AP orientation", "Parcoursup orientation", "Saut de cheval", "Classe de 500", "30 m", "2nde",
    ])
    func anotherActivityHasNone(_ activity: String) {
        #expect(sportBanner(for: activity) == nil)
    }

    /// The sport wins over the event, then the first named, then the longer name.
    @Test(arguments: [
        ("Relais natation", SportBanner.swimming), ("3 x 50 m crawl", .swimming), ("Step et danse", .step),
        ("Danse et step", .dance), ("Musculation et course de durée", .strength), ("Volley 4 x 4", .volleyball),
        ("Badminton puis tennis de table", .badminton),
    ])
    func oneOfTwoIsChosen(_ activity: String, _ banner: SportBanner) {
        #expect(sportBanner(for: activity) == banner)
    }

    @Test func everyBannerCanBeReached() {
        #expect(SportBanner.allCases.count == 14)
        for banner in SportBanner.allCases {
            // The names of the assets are those of the activities.
            let name = banner.rawValue.replacing("banner-", with: "")
            #expect(sportBanner(for: name) == banner, "\(name)")
        }
    }
}
