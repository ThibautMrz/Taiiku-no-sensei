# Plan de réalisation de Taiiku no Sensei, étapes 1 et 2

28 déc. 2026 · @Thibaut

Ce plan contient 17 tâches. Les tâches 11 à 17 viennent du [plan de reprise v2](../../design/v2/Plan-Taiiku-v2.md), lots A et B. Elles passent avant la tâche 10. Les lots C à F sont dans la feuille de route.

Pour les tâches 1 à 10 : À la fin, Taiiku no Sensei est installée sur l’iPad avec les classes, les groupes, les séquences simples, les absences, les oublis, les dispenses et la sauvegarde.

## Résumé pour Thibaut

| Tâches | Ce que tu peux voir | Coût |
| --- | --- | --- |
| 1 | L’appli vide se compile en ligne | 0 $ prévu |
| 2 à 4 | Les règles de calcul sont testées | 0 $ prévu |
| 5 à 9 | Des captures de chaque écran, sur iPad et iPhone | 0 $ prévu |
| 10 | L’appli sur l’iPad | Compte Apple, 99 $ par an |

Tes actions :

1. Fait : le dépôt `ThibautMrz/Taiiku-no-sensei` existe. Il est public depuis le 28 décembre 2026.
2. Avant la tâche 10 : crée le compte développeur Apple. Fais-le seulement si les captures te conviennent. Regarde aussi la version d’iPadOS de l’iPad. Si c’est la 17, les tests doivent d’abord tourner sur cette version.
3. Avant d’entrer de vrais élèves : la professeure demande l’avis du lycée sur la protection des données.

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
- Dépôt public depuis le 28 décembre 2026 : les minutes de Mac ne sont plus comptées, mais peu de Mac sont libres à la fois. Rien de personnel dans le dépôt. Les tests de `SenseiCore` tournent sur Linux. Le Mac tourne à la demande, une fois par tâche d’écran au minimum.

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

- [x] Copier la conception et ce plan en Markdown dans `docs/superpowers/specs/` et `docs/superpowers/plans/`.
- [x] Écrire `ScreenshotTests.testHome` : lancer avec `-demo`, vérifier que `app.staticTexts["Taiiku no Sensei"].exists` est vrai, puis appeler `capture("accueil")`.
- [x] Écrire `project.yml` avec les cibles `Sensei`, `SenseiTests` et `SenseiUITests`, et le paquet local `Core`.
- [x] Écrire `pick-simulator.sh <iPad|iPhone>`. Il affiche l’identifiant du premier simulateur disponible de cette famille, lu avec `xcrun simctl list devices available -j`. Il échoue si la liste est vide.
- [x] Écrire `core.yml` : sur chaque envoi, `swift test --package-path Core` sur `ubuntu-latest`.
- [x] Écrire `app.yml` : à la demande et sur chaque demande de fusion, sur `macos-latest`. Il installe XcodeGen, génère le projet, lance `xcodebuild test` sur un iPad puis un iPhone, extrait les captures du fichier `.xcresult` et les publie sous le nom `captures`.
- [x] Vérifier : les deux automatisations sont vertes et `captures` contient une image iPad et une image iPhone.
- [x] Noter la durée de Mac utilisée dans `README.md`, puis valider le code : `chore: socle et compilation en ligne`.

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

- [x] Écrire les tests. `day("2026-12-01")` est une fonction d’aide qui donne ce jour à Paris.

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

- [x] Lancer `swift test --package-path Core`. Résultat attendu : échec, types inconnus.
- [x] Écrire `Attendance.swift` avec les signatures ci-dessus. `init` retire l’oubli si le statut est `absent`.
- [x] Relancer les tests. Résultat attendu : succès. Valider : `feat(core): règles de présence`.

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

- [x] Écrire les tests.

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

- [x] Ajouter `currentSequenceUsesSameOrder` : `currentSequenceIndex` choisit la séquence qui contient aujourd’hui, sinon la dernière terminée, sinon la première à venir.
- [x] Lancer les tests et constater l’échec. Écrire les fonctions. Relancer et constater le succès.
- [x] Valider : `feat(core): listes d'élèves et dates`.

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

* [x] Écrire `ModelRulesTests.schemaFitsCloudKit` : pour chaque entité de `Schema`, chaque attribut non facultatif a une valeur par défaut, aucun attribut n’est unique et chaque relation est facultative.
* [x] Écrire les tests de `SenseiStore`, avec une base en mémoire.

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

- [x] Ajouter `overlapIsRefused`, `sameDatesAllowedForAnotherClass`, `archivedStudentKeepsHistory`, `todayIsNotLate` et `yesterdayNeedsValidation`.
- [x] Lancer `app.yml` et constater l’échec. Écrire les modèles et `SenseiStore`. Relancer et constater le succès.
- [x] Écrire `DemoData.load(into:)` : la classe « 2de 4 » avec 28 élèves fictifs, la classe « Tle 6 », un groupe « Groupe badminton » mixte, une séquence de 6 séances dont 3 passées et 1 à valider.
- [x] Valider : `feat: base de données`.

## Task 5: classes, groupes et élèves

**Fichiers :** `App/Screens/Roster/ClassTabsView.swift`, `ClassEditorView.swift`, `GroupEditorView.swift`, `StudentImportView.swift`, `ScreenshotTests.swift`.

**Utilise :** `SenseiStore`, `parseStudentNames`, `duplicateNames`.

- [x] Écrire `testCreateClassWithPastedList` : créer « 2de 9 », coller trois noms, vérifier que l’aperçu affiche « 3 élèves », confirmer, vérifier que l’onglet « 2de 9 » existe. Capturer `classe-import`.
- [x] Écrire `testDeleteClassAsksFirst` : supprimer, vérifier le texte « Supprimer la classe et toutes les données de ses élèves ? », annuler, vérifier que l’onglet existe encore.
- [x] Écrire les écrans. Les onglets montrent d’abord les classes, puis les groupes. Un groupe se remplit en cochant des élèves, classe par classe.
- [x] Un homonyme affiche « Deux élèves ont le même nom » dans l’aperçu. L’import reste possible.
- [x] Les classes, les groupes et les élèves archivés sont dans une liste « Archives ». Ils peuvent revenir.
- [x] Lancer `app.yml`, vérifier les captures iPad et iPhone, puis valider : `feat: classes, groupes et élèves`.

## Task 6: séquences simples

**Fichiers :** `App/Screens/Sequence/SequenceEditorView.swift`, `SessionDatesView.swift`, `ScreenshotTests.swift`.

**Utilise :** `createSequence`, `weeklyDates`, `StoreError.overlap`.

- [x] Écrire `testCreateSequence` : activité « Badminton », 4 séances, vérifier 4 dates espacées de 7 jours. Capturer `sequence`.
- [x] Écrire `testOverlapMessage` : créer une séquence aux mêmes dates et vérifier le message « Cette classe suit déjà « Badminton » jusqu’au » suivi de la date. Pour un groupe, le message commence par « Ce groupe ».
- [x] Écrire les écrans. Le nombre de séances va de 1 à 30. Chaque date se change, s’ajoute ou se supprime.
- [x] Supprimer une séance qui contient des présences demande une confirmation.
- [x] Lancer `app.yml`, vérifier les captures, puis valider : `feat: séquences simples`.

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

* [x] Écrire `testMarkAndValidate` : toucher « Absent » pour « Élève B », valider, vérifier que son total augmente de 1. Relancer l’appli avec -demo-keep et vérifier que la marque existe encore. Capturer `suivi`.
* [x] Écrire `testKitDisabledWhenAbsent` : le bouton « Oubli » est inactif pour un élève absent.
* [x] Écrire `testPastSessionShowsToValidate` : « À valider » est visible dans les données fictives.
* [x] Écrire les écrans, lancer `app.yml`, vérifier les captures, puis valider : `feat: tableau de suivi`.
* [x] Envoyer les captures `suivi` à Thibaut. C’est l’écran principal de l’appli.

## Task 8: fiche de l’élève et dispenses

**Fichiers :** `App/Screens/StudentCard/StudentCardView.swift`, `ExemptionEditorView.swift`, `ScreenshotTests.swift`.

**Utilise :** `totals`, `addExemption`, `mark`.

- [x] Écrire `testAddExemption` : ouvrir « Élève D », ajouter une dispense de deux semaines, revenir au tableau, vérifier « D » sur les séances de la période. Capturer `fiche-eleve`.
- [x] Écrire la fiche : totaux de l’année, totaux par séquence, liste datée des absences et des oublis, liste des dispenses. Les séances de classe et de groupe sont réunies.
- [x] Écrire la saisie d’une dispense avec deux dates seulement et le texte « N’écris pas le motif médical. ». Le bouton « Enregistrer » est inactif si la fin précède le début.
- [x] Une dispense se modifie et se supprime. Les séances de la période se recalculent.
- [x] Lancer `app.yml`, vérifier les captures, puis valider : `feat: fiche de l'élève et dispenses`.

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

- [x] Écrire les tests de format : aller-retour identique, `Data("abc".utf8)` donne `.corrupt`, `formatVersion: 2` donne `.newerVersion(2)`, un lien vers un identifiant absent donne `.corrupt`.
- [x] Écrire les tests de rappel : vrai après 7 jours, faux après 6 jours, vrai sans aucune sauvegarde si des données existent, faux si la base est vide.
- [x] Écrire les tests de restauration :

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

- [x] Lancer les tests et constater l’échec. Écrire le code. `encodeBackup` trie les listes par `id` et les clés JSON, pour un résultat stable. `restore` contrôle tout le fichier avant de supprimer les données actuelles, puis enregistre une seule fois. En cas d’erreur, elle annule tout.
- [x] Écrire l’écran avec « Créer une sauvegarde » et « Restaurer ». Avant l’enregistrement, afficher : « Ce fichier contient des données d’élèves et n’a pas de mot de passe. Choisis un lieu protégé. ». Avant la restauration, afficher : « La restauration remplace toutes les données actuelles. ».
- [x] Afficher le rappel « Dernière sauvegarde : il y a plus de 7 jours » en haut du tableau de suivi.
- [x] Lancer les deux automatisations, vérifier la capture `sauvegarde`, puis valider : `feat: sauvegarde et restauration`.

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

## Reprise du 28 décembre 2026 : lots A et B

Source : [plan de reprise v2](../../design/v2/Plan-Taiiku-v2.md). Images : [planche de référence](../../design/v2/00-reference.webp) et [écrans numérotés](../../design/v2/ecrans/). La planche fixe la direction visuelle. Les écrans numérotés sont des propositions.

### Écarts entre le plan v2 et le code au commit bd5de9c

| Point du plan v2 | État dans le code | Suite |
| --- | --- | --- |
| Service et écran de sauvegarde, test de restauration | Livrés (tâche 9). 139 tests passés sur iPad, exécution 52338161211 | Fait |
| Format JSON v1, UUID, marques manuelles, archives, dispenses | Livrés et testés | Fait |
| Copie chiffrée et clé de récupération | Absentes. Le fichier est en clair | Tâche 11 |
| Base temporaire, effectifs avant de confirmer | Le fichier est contrôlé en mémoire. Seule la date s’affiche | Tâche 11 |
| État « Vérifiée » | Le contenu est relu avant l’enregistrement, pas après | Tâche 11 |
| Verrouillage local | Absent | Tâche 12 |
| Accueil, barre latérale, onglets, écran Plus | Absents. L’appli ouvre les classes | Tâche 13 |
| Dates et noms fixes, colonne du jour surlignée | Livrés (tâche 7) | Garder |
| Inspecteur à droite sur iPad | Absent | Tâche 14 |
| Tableau complet sur iPhone | Absent. Une seule séance et 4 marques | Tâche 14 |
| Présent, absent ou dispensé. D + O possible | Livrés et testés | Garder |
| Fiche par année ou par séquence, tuiles, séances touchées par une dispense | Fiche livrée, sans ces éléments | Tâche 15 |
| Liste des classes, recherche | Onglets seulement | Tâche 16 |
| Import CSV avec aperçu | Absent. Le collage existe | Tâche 16 |
| Essais sur iPhone | Aucun depuis la tâche 7 | Tâche 17 |

### Décisions

1. La copie chiffrée remplace la copie en clair. Le contenu garde le format logique 1. L’enveloppe porte `formatVersion: 2`. L’appli lit encore les fichiers en clair.
2. Le chiffrement utilise CryptoKit, la bibliothèque d’Apple. L’appli n’ajoute donc aucune bibliothèque externe.
3. Seuls les onglets qui fonctionnent sont visibles : Accueil, Classes, Plus. Planning et Activités arrivent avec le lot C.
4. L’accueil ne montre que des fonctions actives. Il n’a pas six tuiles tant que les lots C à F ne sont pas livrés.
5. Aucune photo libre de droits n’est fournie. La bannière est donc un dessin fait dans l’appli. La tâche 18 la remplace par des photos.
6. Les deux boutons « Absent » et « Oubli » restent dans le tableau. L’inspecteur s’ajoute à eux.
7. Les tests des tâches 1 à 9 restent. Un test ne change que si son chemin d’accès change.

## Task 11: copie chiffrée et contrôle avant restauration

**Fichiers :** `Core/Sources/SenseiCore/BackupEnvelope.swift` et `RecoveryKey.swift` avec leurs tests, `App/Model/BackupCipher.swift`, `App/Model/RecoveryKeyStore.swift`, `App/Model/BackupService.swift`, `App/Screens/Settings/BackupView.swift`, `RecoveryKeyView.swift`, `AppTests/BackupCipherTests.swift`, `BackupServiceTests.swift`, `AppUITests/BackupTests.swift`, `scripts/select-tests.sh`.

**Produit :**

```swift
// Core
public struct RecoveryKey: Equatable, Sendable {   // 160 bits
  public init?(bytes: Data)                         // 20 octets
  public init?(text: String)                        // espaces, tirets et minuscules acceptés ; O=0, I=L=1
  public var bytes: Data
  public var text: String }                         // base 32 de Crockford, 8 groupes de 4, séparés par des tirets
public struct BackupEnvelope: Codable, Equatable, Sendable {
  public let formatVersion: Int                     // 2
  public let salt: Data, keyCheck: Data, sealed: Data }
public enum BackupFileKind: Equatable, Sendable { case plain, encrypted(BackupEnvelope) }
public func backupFileKind(_ data: Data) throws -> BackupFileKind   // BackupError.corrupt, .newerVersion
public struct BackupFileContent { public let createdAt: Date; public let content: BackupContent }
public func decodeBackupFile(_ data: Data) throws -> BackupFileContent
// App
enum BackupCipherError: Error { case wrongKey, damaged }
struct BackupCipher { static func seal(_ plain: Data, with key: RecoveryKey) throws -> Data
  static func open(_ envelope: BackupEnvelope, with key: RecoveryKey) throws -> Data }
```

**Règles :**

- Clé de chiffrement : HKDF-SHA256 de la clé de récupération, avec un sel aléatoire de 16 octets par fichier. Contenu scellé par AES-GCM 256. La version et le sel sont authentifiés.
- `keyCheck` vient de la même clé par une seconde dérivation. Il sépare « clé erronée » et « fichier abîmé ».
- La clé de récupération est créée au hasard, une fois par appareil. Elle reste dans le trousseau, sur cet appareil seulement. Elle n’est jamais dans un journal ni dans le fichier.
- Première copie : l’appli montre la clé, propose de la copier et demande de ressaisir son dernier groupe. Texte : « Conserve cette clé hors de l’iPad. Sans elle, personne ne peut ouvrir tes sauvegardes sur un autre appareil. »
- « Voir la clé de récupération » reste disponible dans l’écran de sauvegarde. Si le verrouillage est actif, elle demande une authentification.
- Restauration : l’appli essaie d’abord la clé de l’appareil. Si elle ne convient pas, elle demande la clé du fichier. Un appareil sans clé garde celle qui a ouvert le fichier.
- Avant de confirmer, l’appli restaure dans une base temporaire en mémoire, compare le résultat au fichier, puis affiche la date et les effectifs du fichier et ceux de l’appareil. Texte conservé : « La restauration remplace toutes les données actuelles. »
- Après l’enregistrement, l’appli relit le fichier écrit, le déchiffre et le compare. Elle affiche « Copie du … · Vérifiée » seulement dans ce cas. Sinon : « Copie du … · Non vérifiée ».
- Chaque changement du modèle augmente les deux versions : celle du contenu et celle de l’enveloppe. Une ancienne appli répond alors que le fichier est plus récent. Elle ne dit pas qu’il est abîmé.
- Le rappel dépend du dernier enregistrement réussi. Texte à 7 jours pile : « Dernière sauvegarde : il y a 7 jours ou plus ».
- Le travail lent ne bloque pas l’écran. Les données lues ne restent pas en mémoire après une annulation.

- [x] Ajouter `ci/unit` à `select-tests.sh` : tests unitaires sur iPad, sans test d’interface.
- [x] Écrire les tests de `RecoveryKey` et de l’enveloppe. Constater l’échec, écrire le code, constater le succès.
- [x] Écrire les tests de l’appli : aller-retour chiffré, clé erronée, octet modifié, fichier tronqué, version future, ancien fichier en clair, sel différent à chaque copie, base temporaire sans effet sur la base réelle, export puis nouvelle base puis comparaison des liens, des marques manuelles, des archives et des dispenses.
- [x] Écrire les tests de l’écran : première copie avec la clé, restauration avec une clé saisie, clé erronée, annulation, manque d’espace. Capturer `sauvegarde`, `sauvegarde-cle`, `sauvegarde-controle`.
- [x] Lancer les tests, vérifier les captures, puis valider : `feat: sauvegarde chiffrée`.

## Task 12: verrouillage local

**Fichiers :** `App/Model/AppLock.swift`, `App/Screens/Settings/LockView.swift`, `App/SenseiApp.swift`, `project.yml`, `AppTests/AppLockTests.swift`, `AppUITests/LockTests.swift`.

- Le réglage « Verrouiller l’appli » est inactif au départ. L’activer demande une authentification réussie.
- L’appli utilise `LAPolicy.deviceOwnerAuthentication` : Face ID ou Touch ID, sinon le code de l’appareil.
- Un appareil sans code ne peut pas activer le réglage. Texte : « Ajoute d’abord un code à cet appareil. »
- L’appli se verrouille quand elle passe en arrière-plan. Elle masque son contenu dans le sélecteur d’applis, même si une feuille est ouverte.
- Le verrouillage ne perd ni la saisie, ni l’écran affiché. Il ne remplace pas la clé de récupération.

- [x] Écrire les tests de `AppLock` avec un faux authentificateur : succès, échec, annulation, retour au premier plan, appareil sans code.
- [x] Écrire le code et l’écran. Capturer `verrouillage`.
- [x] Lancer les tests, puis valider : `feat: verrouillage local`.

## Task 13: accueil et navigation

**Fichiers :** `App/Screens/Root/RootView.swift`, `AppSection.swift`, `App/Screens/Home/HomeView.swift`, `HomeSnapshot.swift`, `App/Screens/More/MoreView.swift`, `App/Screens/Theme.swift`, `App/SenseiApp.swift`, `ClassTabsView.swift`, `AppTests/HomeSnapshotTests.swift`, `AppUITests/HomeTests.swift`, `UITestCase.swift`.

**Repères :** planche de référence, écrans 01, 16 et 21.

- `RootView` entoure les vues existantes. Il garde `modelContainer`, `DatabaseErrorView`, les modes de démonstration, les tests d’échec et la préférence de couleur.
- iPhone et iPad étroit : `TabView` avec Accueil, Classes, Plus. iPad large : `NavigationSplitView` avec les mêmes entrées et « Mes classes ». Compatible avec iOS 17.
- `AppSelection` est la seule source de vérité pour la section, la classe ou le groupe, la séquence et la séance choisis. Elle survit au passage de large à étroit. `DayChoice` garde son rôle au changement de jour.
- `HomeSnapshot` donne les vraies séances du jour, les séances à valider (la plus ancienne d’abord) et les prochains jours de la semaine. Une séance n’a pas d’heure : l’accueil n’en invente pas.
- L’accueil a une bannière dessinée « EPS Lycée », les tuiles « Classes et élèves » et « Sauvegarde », la bande « Ma semaine », les séances du jour, les séances à valider et le rappel de sauvegarde.
- Toucher une séance ouvre son tableau, sur la bonne séance. Le suivi s’ouvre depuis l’accueil en deux actions au plus.
- Sans classe, l’accueil propose « Créer une classe ». Sans séance du jour, il écrit « Aucune séance aujourd’hui ».
- `MoreView` contient Archives, Sauvegarde et Verrouillage. Le menu « ⋯ » actuel reste.
- `Theme` contient les couleurs des états, les rayons de 14 à 18 et les marges de 16. Chaque couleur a une version sombre. Contraste du texte : 4,5 pour 1 au minimum.
- Les tests existants arrivent directement aux classes par l’argument de test `-open-classes`, réservé aux versions de test.

- [x] Écrire les tests de `HomeSnapshot` : jour sans séance, deux séances le même jour, séance de groupe, classe archivée exclue, ordre des retards, changement d’heure.
- [x] Écrire `HomeTests` : ouvrir le tableau depuis l’accueil en deux actions, aller-retour entre les sections sans perdre la classe, base vide. Capturer `accueil`, `accueil-sombre`, `accueil-vide`, `plus`.
- [x] Écrire le code, lancer les tests, puis valider : `feat: accueil et navigation`.

## Task 14: tableau avec inspecteur, suivi compact et tableau complet

**Fichiers :** `BoardView.swift`, `BoardGridView.swift`, `BoardMetrics.swift`, `MarkCell.swift`, `SessionEntryView.swift`, nouveau `BoardInspectorView.swift`, `BoardMetricsTests.swift`, `BoardSnapshotTests.swift`, `BoardTests.swift`.

**Repères :** écrans 18 et 07.

- iPad large : un inspecteur repliable à droite montre la date, « 3/6 », le nombre de présents, d’absents et de dispensés, l’élève choisi, ses trois états exclusifs, l’oubli, son historique, puis le bouton « Valider la séance ».
- Toucher une case ou un bouton choisit l’élève dans l’inspecteur. Toucher le nom ouvre toujours la fiche.
- « Oubli » est inactif pour un absent, avec le texte « Indisponible si absent ».
- L’inspecteur utilise les fonctions existantes de `SenseiStore`. Le double toucher sur « Absent » rend toujours la marque d’avant.
- Une séance non validée affiche : « Brouillon · Les totaux excluent cette séance. »
- `BoardMetrics` a un mode serré quand l’inspecteur ou la barre latérale prend la place. Il garde au moins deux séances visibles et des cibles de 44 points.
- iPhone : les trois compteurs au-dessus de la liste du jour. Un bouton « Tableau » ouvre le tableau complet, avec noms et dates fixes. « Jour » revient à la liste.
- D et O s’affichent ensemble : « D + O ».

- [x] Écrire les tests de mesure et de compteurs. Constater l’échec.
- [x] Écrire les tests d’écran : changer l’état dans l’inspecteur et voir la case, valider, corriger, rouvrir ; tableau complet sur iPhone. Capturer `suivi`, `suivi-sombre`, `suivi-tableau`.
- [x] Écrire le code, lancer les tests, puis valider : `feat: tableau avec inspecteur`.

## Task 15: fiche de l’élève et dispense

**Fichiers :** `StudentCardView.swift`, `StudentCardSnapshot.swift`, `ExemptionEditorView.swift` et leurs tests.

**Repères :** écrans 06 et 23, sans la courbe ni les notes, qui sont au lot E.

- La fiche a un choix « Année / Séquence » et trois tuiles : absences, oublis, dispenses. L’année ne compte que l’année scolaire en cours. Les totaux par séquence restent.
- L’éditeur de dispense liste les séances touchées, avec « Validée » ou « Brouillon ». Il écrit : « Les corrections faites à la main sont conservées. »
- « N’écris pas le motif médical. » reste.

- [x] Écrire les tests : élève suivi deux années, dispense qui touche une séance validée et une à venir, dispense sans séance.
- [x] Ajouter le test d’écran qui change la date d’une dispense, et celui du bouton « Enregistrer » inactif. Capturer `fiche-eleve`, `fiche-eleve-sombre`, `fiche-dispense`.
- [x] Écrire le code, lancer les tests, puis valider : `feat: fiche de l'élève par année et séquence`.

## Task 16: liste des classes, recherche et import CSV

**Fichiers :** `Core/Sources/SenseiCore/StudentCSV.swift` et ses tests, `App/Screens/Roster/ClassListView.swift`, `StudentImportView.swift`, `RosterListView.swift`, `RosterStoreTests.swift`, `RosterTests.swift`.

**Repères :** écrans 04, 05 et 24.

```swift
public struct CSVTable: Equatable, Sendable { public let header: [String]?; public let rows: [[String]] }
public enum CSVError: Error, Equatable { case unreadable, empty }
public func readCSV(_ data: Data) throws -> CSVTable
public struct CSVNameColumns: Equatable, Sendable { public var lastName: Int?; public var firstName: Int?; public var fullName: Int? }
public func guessNameColumns(_ table: CSVTable) -> CSVNameColumns
public func studentNames(in table: CSVTable, columns: CSVNameColumns) -> [String]
```

- Encodages : UTF-8 avec ou sans marque, UTF-16 avec marque, sinon Windows-1252. Séparateurs : point-virgule, virgule, tabulation. Guillemets et retours à la ligne dans une case acceptés.
- L’aperçu montre les noms et permet de changer les colonnes. Rien n’est enregistré avant la confirmation.
- Un nom déjà présent dans le fichier ou dans la classe est signalé. Elle choisit, pour chacun, « Ajouter » ou « Ignorer ». L’appli ne fusionne jamais deux élèves.
- La liste des classes a les choix Classes, Groupes et Archives, et une recherche de classe ou d’élève. Les onglets restent en haut du suivi.
- Archiver est l’action proposée d’abord. La suppression définitive dit combien d’élèves et de séances elle efface.

- [x] Écrire les tests du lecteur CSV. Constater l’échec, écrire le code, constater le succès.
- [x] Écrire les tests d’écran : import CSV avec un homonyme, recherche d’un élève. Capturer `classes`, `classe-import-csv`.
- [x] Écrire le code, lancer les tests, puis valider : `feat: liste des classes et import CSV`.

## Task 17: contrôle complet des lots A et B

- [ ] Tester 0, 1 et 35 élèves, un nom long, un retour après interruption, les grands caractères, le mode sombre et l’iPad en fenêtre étroite.
- [ ] Écrire `testFullLesson` : avec 30 élèves, retrouver la séance d’avant, saisir une absence, un oubli et une dispense, valider, corriger, relancer l’appli et retrouver les données.
- [ ] Lancer `ci/app` : tous les tests, iPad et iPhone.
- [x] Comparer les captures aux écrans de référence. Écrire les écarts dans ce plan.
- [ ] Envoyer à Thibaut les captures iPad paysage et iPhone, en clair et en sombre.

Sortie A : restaurer une année fictive sur une base vide, modifier une séance, relancer l’appli. Sortie B : ouvrir le suivi depuis l’accueil en deux actions au plus.

### Écarts avec les écrans de référence

| Écran | Écart | Raison |
| --- | --- | --- |
| 01, 21 | L’accueil a deux tuiles, sans heures ni accès rapides. | Le planning et les activités sont dans les lots C à F. |
| 01, 21 | La barre a trois entrées au lieu de cinq. | L’appli ne montre pas de section vide. |
| 21 | Il n’y a pas de colonne « En cours ». | Le mode terrain est dans le lot D. |
| 04 | Les pastilles ont toutes la même couleur. | Une couleur différente ne dirait rien de plus. |
| 05 | Il n’y a pas de page « Élèves » séparée. | Toucher une classe ouvre son tableau, qui montre tous les élèves. |
| 06 | Il n’y a ni courbe ni note. | L’évaluation est dans le lot E. |
| 07 | Chaque ligne a deux boutons au lieu d’une pastille. Il n’y a pas de filtre ni de lieu. | L’appel se fait en un toucher. |
| 18 | L’inspecteur commence sous les onglets. La barre latérale est fermée au départ. | Le tableau garde plus de place. |
| 18 | La colonne du jour a deux boutons. Il n’y a pas de recherche dans le tableau. | La recherche est dans la liste des classes. |
| 16 | Il n’y a ni matériel, ni bilans, ni iCloud, ni préférences. | Ces parties sont dans les lots C à F. |
| 17 | L’écran ne montre pas la taille des données. | Il n’y a pas encore de vidéos ni de documents. |
| 23 | La phrase sur le motif médical est avant les séances. | Elle reste visible quand la liste est longue. |
| 24 | Chaque homonyme a son choix, « Ajouter » ou « Ignorer ». | L’appli ne fusionne jamais deux élèves. |

La tâche 10 reste en attente. Elle demande l’accord de Thibaut et un compte Apple.

## Task 18: bannières sportives

**Fichiers :** `Core/Sources/SenseiCore/SportBanner.swift` et ses tests, `App/Screens/SportBannerBackground.swift`, `HomeBanner.swift`, `SequenceHeaderView.swift`, `SequenceEditorView.swift`, `AppUITests/BannerTests.swift`.

**Repères :** [bannieres-sportives.md](../../design/v2/bannieres-sportives.md).

```swift
public func sportBanner(for activity: String) -> SportBanner?
```

- L’appli compare des mots entiers. « CO » donne la course d’orientation, « Cours » ne donne rien. Le champ de l’activité reste libre.
- L’accueil montre l’activité de la première séance du jour choisi, sinon celle de la première séance à valider, sinon le volley-ball.
- Le sujet de la photo reste à droite. Dans une bannière très large, la photo se fond dans le bleu.
- Sur iPhone, la bande du suivi garde sa hauteur.
- iPhone couché, ou très grand texte sur iPhone : la bannière et la ligne des séances à valider défilent avec les élèves. Le bouton « Valider la séance » reste au-dessus des onglets.

- [x] Écrire les tests du choix de la bannière, puis le code.
- [x] Mettre les photos sur l’accueil, au-dessus du suivi et dans la feuille d’une séquence.
- [x] Calculer le contraste du texte. Il est d’au moins 6 pour 1, même sur une photo blanche.
- [x] Vérifier les captures sur iPad et iPhone, dans les deux sens, en clair et en sombre.
- [x] Lancer les tests, puis valider : `feat: bannières sportives selon l’activité`.

## Feuille de route

Les lots C à F gardent les critères du [plan de reprise v2](../../design/v2/Plan-Taiiku-v2.md). Chaque lot aura son plan détaillé.

Avant le lot C :

- [ ] **Anciennes données** : garder un fichier de base créé par la version installée. Tester que la nouvelle version l’ouvre. Donner un numéro de version au modèle SwiftData.
- [ ] **Dates en voyage** : une date est gardée comme minuit à Paris. Sur un iPad réglé à l’heure de Londres, elle recule d’un jour. Garder un jour sans heure, ou fixer le fuseau. D’ici là, ne pas changer de date à l’étranger.

Plus tard :

- [ ] **Retirer un élève d’une séance** : « Présent » touché par erreur sur un « – » ajoute l’élève. Proposer « Retirer de cette séance » dans l’appui long et dans l’inspecteur.

Les lots :

- [ ] **C, planning et préparation** : heures et lieux par migration additive, vues semaine, mois et liste, créneaux A et B, vacances, phases de séance, copie de séquence, inventaire du matériel.
- [ ] **D, mode terrain et bilan** : chronomètre qui survit à une relance, équipes, observations, bilan de séance.
- [ ] **E, évaluation et progression** : référentiels de 2 à 6 niveaux, trois évaluations, courbes, note proposée, exports PDF et CSV.
- [ ] **F, ressources et synchronisation** : bibliothèque de documents et de vidéos, outils par activité, iCloud après l’accord du lycée.
