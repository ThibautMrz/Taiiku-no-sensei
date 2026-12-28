# Plan de réalisation de Taiiku no Sensei, étapes 1 et 2

28 déc. 2026 · @Thibaut

Ce plan contient 10 tâches. À la fin, Taiiku no Sensei est installée sur l’iPad avec les classes, les groupes, les séquences simples, les absences, les oublis, les dispenses et la sauvegarde.

## Résumé pour Thibaut

| Tâches | Ce que tu peux voir | Coût |
| --- | --- | --- |
| 1 | L’appli vide se compile en ligne | 0 $ prévu |
| 2 à 4 | Les règles de calcul sont testées | 0 $ prévu |
| 5 à 9 | Des captures de chaque écran, sur iPad et iPhone | 0 $ prévu |
| 10 | L’appli sur l’iPad | Compte Apple, 99 $ par an |

Tes actions :

1. Avant la tâche 1 : autorise la création d’un dépôt GitHub privé nommé `sensei`.
2. Avant la tâche 10 : crée le compte développeur Apple. Fais-le seulement si les captures te conviennent.
3. Avant d’entrer de vrais élèves : ta femme demande l’avis du lycée sur la protection des données.

Le reste du document s’adresse au constructeur.

## Cadre technique

> **Pour l’agent qui réalise le plan :** utiliser la compétence superpowers:subagent-driven-development ou superpowers:executing-plans, tâche par tâche. Les cases à cocher suivent l’avancement.

**But :** livrer sur iPad et iPhone un suivi des séances qui montre les absences passées au moment de l’appel.

**Architecture :** le paquet Swift `SenseiCore` contient les règles pures, sans écran ni base de données. L’appli `Sensei` contient les modèles SwiftData, un magasin de données unique `SenseiStore` et les écrans SwiftUI. Les règles se testent sur Linux, ce qui économise les minutes de Mac.

**Outils :** Swift, SwiftUI, SwiftData, Swift Testing, XCUITest, XcodeGen, GitHub Actions, TestFlight.

**Conception :** [Conception de l’appli du prof d’EPS](https://claude.ai/artifact/MTsxTwg6u4nw7HannsVg54). La tâche 1 copie les deux documents dans le dépôt.

### Contraintes globales

- iPadOS 17 et iOS 17 au minimum. iPad à l’horizontale d’abord, mêmes fonctions sur iPhone.
- Nom affiché : « Taiiku no Sensei ». Nom technique : `Sensei`. Le nom affiché et l’identifiant `com.thibautmrz.sensei` sont définis une seule fois, dans `project.yml`.
- Textes de l’interface en français. Code en anglais.
- L’appli fonctionne sans réseau. Aucune bibliothèque externe dans l’appli.
- Chaque modèle SwiftData a un `id: UUID`, une valeur par défaut pour chaque attribut, des relations facultatives et aucune contrainte d’unicité. `cloudKitDatabase` vaut `.none`.
- Chaque toucher est enregistré aussitôt. Fermer l’appli ne perd rien.
- Les dates se comparent par jour, avec `Calendar`, jamais par ajout de secondes.
- L’appli ne demande jamais le motif médical d’une dispense.
- Les élèves des tests et des captures sont fictifs : « Élève A », « Élève B ».
- Zone à toucher : 44 points au minimum.
- Budget : environ 190 minutes de Mac par mois. Les tests de `SenseiCore` tournent sur Linux. Le Mac tourne à la demande, une fois par tâche d’écran au minimum.

### Points à surveiller

1. Une liste collée contient des lignes vides, des tabulations, des numéros ou deux élèves du même nom. L’appli nettoie la liste et garde les homonymes. Test en tâche 3.
2. Un élève arrive en cours d’année. Il n’est ni présent ni absent aux séances déjà validées. Test en tâche 4.
3. Une dispense est saisie après la validation d’une séance. La séance se corrige, sauf si une marque a été posée à la main. Test en tâche 4.
4. Le changement d’heure tombe pendant la séquence. Chaque séance garde le bon jour. Test en tâche 3.
5. Un fichier de sauvegarde est abîmé ou trop récent. L’appli le refuse et garde les données actuelles. Test en tâche 9.

### Fichiers

| Fichier | Rôle |
| --- | --- |
| `project.yml` | Définition du projet Xcode |
| `Core/Sources/SenseiCore/Attendance.swift` | Marques, dispenses, totaux |
| `Core/Sources/SenseiCore/Planning.swift` | Dates, séquence en cours, chevauchement |
| `Core/Sources/SenseiCore/StudentNames.swift` | Lecture d’une liste collée |
| `Core/Sources/SenseiCore/Backup.swift` | Format et contrôle de la sauvegarde |
| `App/Model/Models.swift` | Modèles SwiftData |
| `App/Model/SenseiStore.swift` | Lecture et écriture des données |
| `App/Model/BackupService.swift` | Création et restauration d’une sauvegarde |
| `App/Screens/` | Un sous-dossier par écran : `Roster`, `Sequence`, `Board`, `StudentCard`, `Settings` |
| `App/Demo/DemoData.swift` | Données fictives, en version de test seulement |
| `AppTests/`, `AppUITests/` | Tests des données, captures d’écran |
| `.github/workflows/` | `core.yml`, `app.yml`, `testflight.yml` |

## Task 1: socle et compilation en ligne

**Fichiers :** `project.yml`, `Core/Package.swift`, `App/SenseiApp.swift`, `App/Demo/DemoData.swift`, `AppUITests/ScreenshotTests.swift`, `scripts/pick-simulator.sh`, `.github/workflows/core.yml`, `.github/workflows/app.yml`, `.gitignore`, `docs/superpowers/`.

**Produit :** l’argument de lancement `-demo`, qui remet à zéro une base de test séparée et la remplit de données fictives. L’argument -demo-keep rouvre cette base sans l’effacer. La fonction de test `capture(_ name: String)`, qui ajoute une capture au résultat.

- [ ] Copier la conception et ce plan en Markdown dans `docs/superpowers/specs/` et `docs/superpowers/plans/`.
- [ ] Écrire `ScreenshotTests.testHome` : lancer avec `-demo`, vérifier que `app.staticTexts["Taiiku no Sensei"].exists` est vrai, puis appeler `capture("accueil")`.
- [ ] Écrire `project.yml` avec les cibles `Sensei`, `SenseiTests` et `SenseiUITests`, et le paquet local `Core`.
- [ ] Écrire `pick-simulator.sh <iPad|iPhone>`. Il affiche l’identifiant du premier simulateur disponible de cette famille, lu avec `xcrun simctl list devices available -j`. Il échoue si la liste est vide.
- [ ] Écrire `core.yml` : sur chaque envoi, `swift test --package-path Core` sur `ubuntu-latest`.
- [ ] Écrire `app.yml` : à la demande et sur chaque demande de fusion, sur `macos-latest`. Il installe XcodeGen, génère le projet, lance `xcodebuild test` sur un iPad puis un iPhone, extrait les captures du fichier `.xcresult` et les publie sous le nom `captures`.
- [ ] Vérifier : les deux automatisations sont vertes et `captures` contient une image iPad et une image iPhone.
- [ ] Noter la durée de Mac utilisée dans `README.md`, puis valider le code : `chore: socle et compilation en ligne`.

## Task 2: règles de présence

**Fichiers :** `Attendance.swift`, `Core/Tests/SenseiCoreTests/AttendanceTests.swift`.

**Produit :**

```swift
public enum AttendanceStatus: String, Codable, CaseIterable, Sendable { case present, absent, exempt }
public struct AttendanceMark: Codable, Equatable, Sendable {
  public let status: AttendanceStatus
  public let forgotKit: Bool
  public init(status: AttendanceStatus = .present, forgotKit: Bool = false)
  public func withStatus(_ status: AttendanceStatus) -> AttendanceMark
  public func togglingKit() -> AttendanceMark
}
public struct DayRange: Codable, Equatable, Sendable {
  public let start: Date, end: Date
  public init?(start: Date, end: Date)          // nil si end < start
  public func contains(_ date: Date, calendar: Calendar) -> Bool   // bornes comprises
}
public func defaultMark(on date: Date, exemptions: [DayRange], calendar: Calendar) -> AttendanceMark
public struct AttendanceEntry: Sendable { public let mark: AttendanceMark; public let isValidated: Bool
  public init(mark: AttendanceMark, isValidated: Bool) }
public struct AttendanceTotals: Equatable, Sendable {
  public let absences: Int, forgottenKits: Int, exemptions: Int
  public init(_ entries: [AttendanceEntry])
}
```

- [ ] Écrire les tests. `day("2026-12-01")` est une fonction d’aide qui donne ce jour à Paris.

```swift
@Test func absentNeverKeepsForgottenKit() {
  #expect(AttendanceMark(forgotKit: true).withStatus(.absent) == AttendanceMark(status: .absent))
  #expect(AttendanceMark(status: .absent, forgotKit: true).forgotKit == false)
  #expect(AttendanceMark(status: .absent).togglingKit().forgotKit == false)
}
@Test func exemptCanForgetKit() {
  #expect(AttendanceMark(status: .exempt).togglingKit().forgotKit)
}
@Test func exemptionIncludesBothBounds() {
  let e = [DayRange(start: day("2026-12-01"), end: day("2026-12-15"))!]
  #expect(defaultMark(on: day("2026-12-01"), exemptions: e, calendar: paris).status == .exempt)
  #expect(defaultMark(on: day("2026-12-15"), exemptions: e, calendar: paris).status == .exempt)
  #expect(defaultMark(on: day("2026-12-16"), exemptions: e, calendar: paris).status == .present)
}
@Test func totalsIgnoreUnvalidatedSessions() {
  let absent = AttendanceMark(status: .absent)
  let t = AttendanceTotals([.init(mark: absent, isValidated: true), .init(mark: absent, isValidated: false),
                            .init(mark: .init(forgotKit: true), isValidated: true)])
  #expect(t.absences == 1 && t.forgottenKits == 1 && t.exemptions == 0)
}
```

- [ ] Lancer `swift test --package-path Core`. Résultat attendu : échec, types inconnus.
- [ ] Écrire `Attendance.swift` avec les signatures ci-dessus. `init` retire l’oubli si le statut est `absent`.
- [ ] Relancer les tests. Résultat attendu : succès. Valider : `feat(core): règles de présence`.

## Task 3: listes d’élèves et dates

**Fichiers :** `StudentNames.swift`, `Planning.swift`, `StudentNamesTests.swift`, `PlanningTests.swift`.

**Utilise :** `DayRange`.

**Produit :**

```swift
public func parseStudentNames(_ text: String) -> [String]
public func duplicateNames(_ names: [String]) -> Set<String>
public func weeklyDates(from start: Date, count: Int, calendar: Calendar) -> [Date]
public func defaultSessionIndex(dates: [Date], today: Date, calendar: Calendar) -> Int?
public func currentSequenceIndex(_ ranges: [DayRange], today: Date, calendar: Calendar) -> Int?
public func firstOverlap(of range: DayRange, in others: [DayRange], calendar: Calendar) -> Int?
```

- [ ] Écrire les tests.

```swift
@Test func cleansPastedList() {
  #expect(parseStudentNames("1. DUPONT  Léa\r\n\n\t2) MARTIN Noé \nMARTIN Noé\n- LE GOFF Jean-Paul")
          == ["DUPONT Léa", "MARTIN Noé", "MARTIN Noé", "LE GOFF Jean-Paul"])
  #expect(duplicateNames(["MARTIN Noé", "DUPONT Léa", "martin noé"]) == ["MARTIN Noé"])
  #expect(parseStudentNames(" \n\t") == [])
}
@Test func weeklyDatesSurviveClockChange() {
  // Heure d'été le 28 mars 2027
  #expect(weeklyDates(from: day("2027-03-22"), count: 3, calendar: paris)
          == [day("2027-03-22"), day("2027-03-29"), day("2027-04-05")])
}
@Test func picksTodayThenLatestPastThenFirst() {
  let d = [day("2026-12-01"), day("2026-12-08"), day("2026-12-15")]
  #expect(defaultSessionIndex(dates: d, today: day("2026-12-08"), calendar: paris) == 1)
  #expect(defaultSessionIndex(dates: d, today: day("2026-12-10"), calendar: paris) == 1)
  #expect(defaultSessionIndex(dates: d, today: day("2026-11-01"), calendar: paris) == 0)
  #expect(defaultSessionIndex(dates: [], today: day("2026-12-08"), calendar: paris) == nil)
}
@Test func overlapCountsSharedDay() {
  let a = DayRange(start: day("2026-12-01"), end: day("2026-12-15"))!
  #expect(firstOverlap(of: .init(start: day("2026-12-15"), end: day("2027-01-20"))!, in: [a], calendar: paris) == 0)
  #expect(firstOverlap(of: .init(start: day("2026-12-16"), end: day("2027-01-20"))!, in: [a], calendar: paris) == nil)
}
```

- [ ] Ajouter `currentSequenceUsesSameOrder` : `currentSequenceIndex` choisit la séquence qui contient aujourd’hui, sinon la dernière terminée, sinon la première à venir.
- [ ] Lancer les tests et constater l’échec. Écrire les fonctions. Relancer et constater le succès.
- [ ] Valider : `feat(core): listes d'élèves et dates`.

Les vacances ne sont pas connues de l’appli. La professeure supprime ou déplace les dates concernées.

## Task 4: base de données

**Fichiers :** `Models.swift`, `SenseiStore.swift`, `AppTests/ModelRulesTests.swift`, `AppTests/SenseiStoreTests.swift`.

**Utilise :** toutes les fonctions des tâches 2 et 3.

**Modèles :**

| Modèle | Attributs, en plus de `id` | Relations |
| --- | --- | --- |
| `SchoolClass` | `name`, `levelRaw`, `trackRaw`, `schoolYear`, `isArchived` | `students`, `sequences` : supprimés avec la classe |
| `StudentGroup` | `name`, `schoolYear`, `isArchived` | `students` : conservés ; `sequences` : supprimées |
| `Student` | `fullName`, `isArchived` | `schoolClass`, `groups`, `attendances` et `exemptions` : supprimées avec l’élève |
| `TeachingSequence` | `title`, `activity`, `objective`, `startDate` | `schoolClass` ou `group`, `sessions` : supprimées |
| `ClassSession` | `date`, `isValidated` | `sequence`, `attendances` : supprimées |
| `Attendance` | `statusRaw`, `forgotKit`, `isManual` | `student`, `session` |
| `Exemption` | `startDate`, `endDate` | `student` |

`levelRaw` vaut `seconde`, `premiere` ou `terminale`. `trackRaw` vaut `gt` ou `pro`.

**Produit :**

```swift
enum SequenceOwner { case schoolClass(SchoolClass), group(StudentGroup) }
@MainActor final class SenseiStore {
  init(context: ModelContext, calendar: Calendar = .current)
  func addStudents(_ names: [String], to schoolClass: SchoolClass) throws -> [Student]
  func createSequence(title: String, activity: String, objective: String, start: Date,
                      sessionCount: Int, owner: SequenceOwner) throws -> TeachingSequence
  func rows(for sequence: TeachingSequence) -> [Student]
  func mark(for student: Student, in session: ClassSession) -> AttendanceMark?
  func setMark(_ mark: AttendanceMark, for student: Student, in session: ClassSession) throws
  func validate(_ session: ClassSession) throws
  func needsValidation(_ session: ClassSession, today: Date) -> Bool
  func totals(for student: Student, in sequence: TeachingSequence?) -> AttendanceTotals   // nil = année
  func addExemption(_ range: DayRange, to student: Student) throws
  func updateExemption(_ exemption: Exemption, to range: DayRange) throws
  func delete(_ exemption: Exemption) throws
  func delete(_ schoolClass: SchoolClass) throws
  func delete(_ group: StudentGroup) throws
}
enum StoreError: Error, Equatable { case overlap(title: String, end: Date) }
```

**Règles de `SenseiStore` :**

- `setMark` crée une présence avec `isManual = true`.
- `validate` crée une présence avec `isManual = false` pour chaque élève actif sans présence.
- `mark` rend la marque posée à la main si elle existe. Sinon, elle rend `defaultMark` avec les dispenses de l’élève. Elle rend `nil` si la séance est validée et si l’élève n’y a aucune présence.
- `rows` réunit les élèves actifs et les élèves archivés qui ont une présence dans la séquence. L’ordre est alphabétique, avec `localizedStandardCompare`.
- `needsValidation` est vrai si le jour de la séance est avant aujourd’hui et si la séance n’est pas validée.
- `createSequence` lève `StoreError.overlap` si la même classe ou le même groupe suit déjà une séquence à ces dates.

* [ ] Écrire `ModelRulesTests.schemaFitsCloudKit` : pour chaque entité de `Schema`, chaque attribut non facultatif a une valeur par défaut, aucun attribut n’est unique et chaque relation est facultative.
* [ ] Écrire les tests de `SenseiStore`, avec une base en mémoire.

```swift
@Test func lateStudentHasNoMarkInValidatedSession() throws {
  try store.validate(session1)
  let late = try store.addStudents(["Élève Z"], to: classe)[0]
  #expect(store.mark(for: late, in: session1) == nil)
  #expect(store.mark(for: late, in: session2) == AttendanceMark())
}
@Test func lateExemptionFixesValidatedSessionButKeepsManualMark() throws {
  try store.setMark(AttendanceMark(status: .absent), for: eleveB, in: session1)
  try store.validate(session1)
  let range = DayRange(start: session1.date, end: session1.date)!
  try store.addExemption(range, to: eleveA)
  try store.addExemption(range, to: eleveB)
  #expect(store.mark(for: eleveA, in: session1)?.status == .exempt)
  #expect(store.mark(for: eleveB, in: session1)?.status == .absent)
}
@Test func yearTotalsAddClassAndGroup() throws {
  // eleveA est absent une fois en classe et une fois en groupe, séances validées
  #expect(store.totals(for: eleveA, in: classSequence).absences == 1)
  #expect(store.totals(for: eleveA, in: nil).absences == 2)
}
@Test func deletingClassKeepsGroupAndOtherStudents() throws {
  try store.delete(classe)
  #expect(group.students?.map(\.fullName) == ["Élève d'une autre classe"])
  #expect(try context.fetchCount(FetchDescriptor<Exemption>()) == 0)
}
```

- [ ] Ajouter `overlapIsRefused`, `sameDatesAllowedForAnotherClass`, `archivedStudentKeepsHistory`, `todayIsNotLate` et `yesterdayNeedsValidation`.
- [ ] Lancer `app.yml` et constater l’échec. Écrire les modèles et `SenseiStore`. Relancer et constater le succès.
- [ ] Écrire `DemoData.load(into:)` : la classe « 2de 4 » avec 28 élèves fictifs, la classe « Tle 6 », un groupe « Groupe badminton » mixte, une séquence de 6 séances dont 3 passées et 1 à valider.
- [ ] Valider : `feat: base de données`.

## Task 5: classes, groupes et élèves

**Fichiers :** `App/Screens/Roster/ClassTabsView.swift`, `ClassEditorView.swift`, `GroupEditorView.swift`, `StudentImportView.swift`, `ScreenshotTests.swift`.

**Utilise :** `SenseiStore`, `parseStudentNames`, `duplicateNames`.

- [ ] Écrire `testCreateClassWithPastedList` : créer « 2de 9 », coller trois noms, vérifier que l’aperçu affiche « 3 élèves », confirmer, vérifier que l’onglet « 2de 9 » existe. Capturer `classe-import`.
- [ ] Écrire `testDeleteClassAsksFirst` : supprimer, vérifier le texte « Supprimer la classe et toutes les données de ses élèves ? », annuler, vérifier que l’onglet existe encore.
- [ ] Écrire les écrans. Les onglets montrent d’abord les classes, puis les groupes. Un groupe se remplit en cochant des élèves, classe par classe.
- [ ] Un homonyme affiche « Deux élèves ont le même nom » dans l’aperçu. L’import reste possible.
- [ ] Les classes, les groupes et les élèves archivés sont dans une liste « Archives ». Ils peuvent revenir.
- [ ] Lancer `app.yml`, vérifier les captures iPad et iPhone, puis valider : `feat: classes, groupes et élèves`.

## Task 6: séquences simples

**Fichiers :** `App/Screens/Sequence/SequenceEditorView.swift`, `SessionDatesView.swift`, `ScreenshotTests.swift`.

**Utilise :** `createSequence`, `weeklyDates`, `StoreError.overlap`.

- [ ] Écrire `testCreateSequence` : activité « Badminton », 4 séances, vérifier 4 dates espacées de 7 jours. Capturer `sequence`.
- [ ] Écrire `testOverlapMessage` : créer une séquence aux mêmes dates et vérifier le message « Cette classe suit déjà « Badminton » jusqu’au » suivi de la date. Pour un groupe, le message commence par « Ce groupe ».
- [ ] Écrire les écrans. Le nombre de séances va de 1 à 30. Chaque date se change, s’ajoute ou se supprime.
- [ ] Supprimer une séance qui contient des présences demande une confirmation.
- [ ] Lancer `app.yml`, vérifier les captures, puis valider : `feat: séquences simples`.

## Task 7: tableau de suivi

**Fichiers :** `App/Screens/Board/BoardView.swift`, `MarkCell.swift`, `SessionEntryView.swift`, `ScreenshotTests.swift`.

**Utilise :** `rows`, `mark`, `setMark`, `validate`, `needsValidation`, `totals`, `defaultSessionIndex`, `currentSequenceIndex`.

**Comportement :**

- À l’ouverture, la séquence en cours et la séance du jour sont sélectionnées.
- La colonne des noms et la colonne « Total » restent visibles pendant le défilement.
- Dans la séance sélectionnée, chaque élève a deux boutons : « Absent » et « Oubli ». Un second toucher annule. Un appui long propose « Présent », « Absent » et « Dispensé ».
- Les cases affichent ✓, A, O, D ou « – » si l’élève n’était pas inscrit. « D » et « O » peuvent apparaître ensemble. La lettre suffit pour comprendre, sans la couleur.
- « Total » affiche par exemple « 2 abs. », « 1 oubli » ou « dispense ».
- Une séance en retard affiche « À valider » dans son en-tête.
- Sur iPhone, l’écran montre une seule séance et les 4 dernières marques de chaque élève.

* [ ] Écrire `testMarkAndValidate` : toucher « Absent » pour « Élève B », valider, vérifier que son total augmente de 1. Relancer l’appli avec -demo-keep et vérifier que la marque existe encore. Capturer `suivi`.
* [ ] Écrire `testKitDisabledWhenAbsent` : le bouton « Oubli » est inactif pour un élève absent.
* [ ] Écrire `testPastSessionShowsToValidate` : « À valider » est visible dans les données fictives.
* [ ] Écrire les écrans, lancer `app.yml`, vérifier les captures, puis valider : `feat: tableau de suivi`.
* [ ] Envoyer les captures `suivi` à Thibaut. C’est l’écran principal de l’appli.

## Task 8: fiche de l’élève et dispenses

**Fichiers :** `App/Screens/StudentCard/StudentCardView.swift`, `ExemptionEditorView.swift`, `ScreenshotTests.swift`.

**Utilise :** `totals`, `addExemption`, `mark`.

- [ ] Écrire `testAddExemption` : ouvrir « Élève D », ajouter une dispense de deux semaines, revenir au tableau, vérifier « D » sur les séances de la période. Capturer `fiche-eleve`.
- [ ] Écrire la fiche : totaux de l’année, totaux par séquence, liste datée des absences et des oublis, liste des dispenses. Les séances de classe et de groupe sont réunies.
- [ ] Écrire la saisie d’une dispense avec deux dates seulement et le texte « N’écris pas le motif médical. ». Le bouton « Enregistrer » est inactif si la fin précède le début.
- [ ] Une dispense se modifie et se supprime. Les séances de la période se recalculent.
- [ ] Lancer `app.yml`, vérifier les captures, puis valider : `feat: fiche de l'élève et dispenses`.

## Task 9: sauvegarde et restauration

**Fichiers :** `Core/Sources/SenseiCore/Backup.swift`, `BackupTests.swift`, `App/Model/BackupService.swift`, `AppTests/BackupServiceTests.swift`, `App/Screens/Settings/BackupView.swift`.

**Produit :**

```swift
public struct BackupContent: Codable, Equatable, Sendable   // une liste plate par modèle, liens par UUID
public enum BackupError: Error, Equatable { case corrupt, newerVersion(Int) }
public func encodeBackup(_ content: BackupContent, createdAt: Date) throws -> Data
public func decodeBackup(_ data: Data) throws -> BackupContent
public func backupIsDue(last: Date?, now: Date, hasData: Bool, calendar: Calendar) -> Bool
@MainActor struct BackupService { let context: ModelContext
  func export(now: Date) throws -> Data
  func restore(_ data: Data) throws }
```

Le fichier est un JSON avec `formatVersion: 1` et l’extension `.senseibackup`. L’étape 4 ajoutera les vidéos dans un nouveau format et lira toujours la version 1.

- [ ] Écrire les tests de format : aller-retour identique, `Data("abc".utf8)` donne `.corrupt`, `formatVersion: 2` donne `.newerVersion(2)`, un lien vers un identifiant absent donne `.corrupt`.
- [ ] Écrire les tests de rappel : vrai après 7 jours, faux après 6 jours, vrai sans aucune sauvegarde si des données existent, faux si la base est vide.
- [ ] Écrire les tests de restauration :

```swift
@Test func badFileKeepsCurrentData() throws {
  #expect(throws: BackupError.corrupt) { try service.restore(Data("abc".utf8)) }
  #expect(try context.fetchCount(FetchDescriptor<Student>()) == 28)
}
@Test func restoreReplacesEverything() throws {
  let saved = try service.export(now: day("2026-12-28"))
  try store.delete(classe)
  try service.restore(saved)
  #expect(try service.export(now: day("2026-12-28")) == saved)
}
```

- [ ] Lancer les tests et constater l’échec. Écrire le code. `encodeBackup` trie les listes par `id` et les clés JSON, pour un résultat stable. `restore` contrôle tout le fichier avant de supprimer les données actuelles, puis enregistre une seule fois. En cas d’erreur, elle annule tout.
- [ ] Écrire l’écran avec « Créer une sauvegarde » et « Restaurer ». Avant l’enregistrement, afficher : « Ce fichier contient des données d’élèves et n’a pas de mot de passe. Choisis un lieu protégé. ». Avant la restauration, afficher : « La restauration remplace toutes les données actuelles. ».
- [ ] Afficher le rappel « Dernière sauvegarde : il y a plus de 7 jours » en haut du tableau de suivi.
- [ ] Lancer les deux automatisations, vérifier la capture `sauvegarde`, puis valider : `feat: sauvegarde et restauration`.

## Task 10: installation sur l’iPad

**Fichiers :** `.github/workflows/testflight.yml`, `ExportOptions.plist`, `App/PrivacyInfo.xcprivacy`, `App/Assets.xcassets`, `docs/installation.md`.

**Condition :** Thibaut a validé les captures et a créé le compte développeur Apple.

- [ ] Écrire `docs/installation.md`, avec les étapes de Thibaut : créer la fiche « Taiiku no Sensei » dans App Store Connect, créer une clé d’accès avec le rôle Admin, enregistrer les secrets `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8` et `APPLE_TEAM_ID` dans GitHub, inviter la professeure comme testeuse interne. Les secrets ne passent jamais par une conversation.
- [ ] Ajouter une icône provisoire de 1024 pixels et la déclaration de confidentialité : aucune donnée collectée, usage de `UserDefaults` déclaré.
- [ ] Écrire `testflight.yml` : à la demande et le 1er de chaque mois. Il lance les tests, crée l’archive avec la signature gérée par Apple (`-allowProvisioningUpdates` et la clé d’accès), puis l’envoie à TestFlight. Le numéro de version interne est `github.run_number`.
- [ ] Lancer l’envoi. Résultat attendu : la version apparaît dans TestFlight.
- [ ] Contrôler sur l’iPad, avec des élèves fictifs et en mode avion : créer une classe, faire un suivi, fermer l’appli, la rouvrir, créer une sauvegarde, la restaurer.
- [ ] Installer une deuxième version par-dessus la première et vérifier que les données existent encore.
- [ ] Valider : `feat: installation par TestFlight`.

## Suite

Les étapes 3 (évaluation), 4 (préparation et vidéos) et 5 (iCloud) auront chacune leur plan. Il est utile de les écrire après deux semaines d’usage réel de cette première version.
