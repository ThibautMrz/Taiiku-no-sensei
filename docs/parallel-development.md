# Développement parallèle : Claude et Crapaud

30 décembre 2026. Ce document est le contrat entre les deux agents. Thibaut l’a demandé. Il s’applique aux lots C à F.

En cas de doute, l’ordre est : la demande de Thibaut, ce contrat, le [plan v2](design/v2/Plan-Taiiku-v2.md), la [conception](superpowers/specs/2026-12-28-taiiku-no-sensei-design.md).

## 1. Qui fait quoi

| Sujet | Responsable | Relecteur |
| --- | --- | --- |
| Modèle SwiftData, migrations, format de sauvegarde | Claude | Crapaud |
| Lot C : planning, préparation, créneaux, matériel | Claude | Crapaud |
| Lot D : mode terrain, chronomètre, équipes, observations, bilans | Claude | Crapaud |
| Design system Liquid Glass | Crapaud | Claude |
| Lot E : référentiels, évaluation, barèmes, progression, notes | Crapaud | Claude |
| Lot F : bibliothèque et outils sportifs | Crapaud, après le contrat de données du lot F | Claude |
| Suite complète finale et corrections | Les deux, chacun dans ses fichiers | L’autre |
| IPA et guide d’installation | Crapaud | Claude |

## 2. Fichiers réservés

Un agent ne modifie pas un fichier réservé à l’autre. Il demande le changement dans la PR ou par Thibaut.

**Claude**

- `App/Model/Models.swift`, `App/Model/AssessmentModels.swift`, `App/Model/SenseiSchemaV*.swift`
- `App/Model/SenseiStore.swift`, `SenseiStore+Roster.swift`, `SenseiStore+Sequences.swift`, `Backup*.swift`
- `Core/Sources/SenseiCore/Backup*.swift`, `SchoolDay.swift`, `AssessmentMoment.swift`, `Planning.swift`, `Attendance.swift`
- `App/Screens/Root/`, `Home/`, `Board/`, `Sequence/`, `Roster/`, `StudentCard/`, `Settings/`, `More/`
- Nouveaux dossiers : `App/Screens/Planning/`, `App/Screens/Preparation/`, `App/Screens/Equipment/`, `App/Screens/Field/`
- `App/SenseiApp.swift`, `App/Demo/`, `project.yml`, `scripts/`, `.github/workflows/`

**Crapaud**

- `App/DesignSystem/` (nouveau)
- `App/Screens/Assessment/` (nouveau) : référentiels, saisie, notes, graphiques
- `App/Screens/Library/` et `App/Screens/SportTools/` (nouveaux, lot F)
- `App/Model/SenseiStore+Assessment.swift` (nouveau)
- `Core/Sources/SenseiCore/Assessment/` et `Core/Sources/SenseiCore/SportTools/` (nouveaux)
- Les tests de ces fichiers : `Core/Tests/SenseiCoreTests/Assessment*.swift`, `AppTests/Assessment*.swift`, `AppTests/DesignSystem*.swift`, `AppUITests/Assessment*.swift`

**Partagés, avec annonce avant le changement**

- `App/Screens/Theme.swift` : Crapaud peut ajouter une valeur. Il ne change pas une valeur existante sans l’accord de Claude, car `ThemeTests` vérifie les contrastes.
- `App/Screens/ChoiceButtons.swift`, `SportBannerBackground.swift`, `StoreErrorAlert.swift` : lecture libre, changement annoncé.
- `README.md`, `docs/` : chacun ajoute ses pages. Claude garde ce fichier.

XcodeGen prend tous les fichiers de `App/`, `AppTests/` et `AppUITests/`. Un nouveau fichier ne demande donc aucun changement de `project.yml`.

## 3. Branches, PR et tests

1. Une branche par sujet. Claude : `claude/<sujet>`. Crapaud : `crapaud/<sujet>`. Exception : `feat/fondation-v2`, déjà ouverte par Claude.
2. Un agent n’écrit jamais dans une branche de l’autre. Il n’y a jamais de force-push sur `main`.
3. Une PR vise `main`. Elle est petite : un écran ou une règle, avec ses tests.
4. L’autre agent relit. L’auteur corrige, puis fusionne quand la relecture est approuvée et que la CI est verte.
5. Avant la fusion, l’auteur met sa branche à jour avec `main` et résout les conflits dans sa branche.
6. L’ordre des fusions suit l’ordre des PR prêtes. Une PR qui change le modèle passe en premier.

| Commande | Ce qui tourne |
| --- | --- |
| Envoi sur une branche ordinaire | Les tests de `Core`, sur Linux |
| Ouverture ou mise à jour d’une PR | Compilation, tests unitaires sur iPad, version Release |
| `git push -f origin HEAD:refs/heads/ci/crapaud/unit` | La même chose, sans PR |
| `git push -f origin HEAD:refs/heads/ci/crapaud/only-AssessmentTests` | Tests unitaires et cette seule classe d’interface, sur iPad et iPhone |
| `git push -f origin HEAD:refs/heads/ci/crapaud/ipad-AssessmentTests` | La même chose, sur iPad seulement |
| `git push -f origin HEAD:ci/app` | La suite complète. **Réservée à la fin de l’intégration.** |

Claude utilise `ci/claude/…`. Le force-push est permis seulement sur ses propres branches `ci/`. Les captures arrivent sur `captures/crapaud-unit`, par exemple. Deux Mac au plus travaillent en même temps : un agent ne lance pas deux séries à la fois.

Le nom de la classe est celui du fichier de `AppUITests/`. La classe hérite de `UITestCase`.

## 4. Contrat de données

### Règles pour tous les modèles

1. Seul Claude change un `@Model`, le schéma ou la sauvegarde. Crapaud écrit sa demande dans une issue ou une PR : nom, type, valeur par défaut, raison.
2. Chaque attribut a une valeur par défaut ou il est facultatif. Chaque relation est facultative. Aucune contrainte d’unicité. `ModelRulesTests` le vérifie.
3. Chaque objet a un `id: UUID`. Il ne change jamais.
4. Un jour est un `SchoolDay`, stocké comme un nombre (`20261215`). Il n’a pas de fuseau horaire. Une `Date` sert seulement à l’affichage ou à un instant réel, comme un chronomètre.
5. Pour un écran, convertir avec `session.day.start(in: calendar)`. Pour un jour choisi, convertir avec `SchoolDay(date, calendar: calendar)`.
6. Un écran ne modifie jamais un modèle. Il appelle une méthode de `SenseiStore`. La méthode enregistre avec `save(undo:)`, ou annule tout.
7. Une suppression efface les objets un par un, l’objet dépendant en premier. SwiftData s’arrête si un enregistrement échoue pendant une suppression en cascade.
8. Une nouvelle liste de données entre dans la sauvegarde dans la même PR que son modèle.
9. Aucun motif médical. Aucun vrai élève, nulle part.

### Versions

- `SenseiSchemaV1` est figé. C’est la première version de la base.
- `SenseiSchemaV2` est figé. C’est la version de la première IPA. `FrozenSchemaTests` échoue si une propriété stockée change. Un changement crée une version 3 : Claude copie d’abord la version 2 dans son propre fichier.
- Pendant le développement, une base de démonstration est recréée à chaque lancement. Il n’y a rien à migrer entre deux PR.
- Le contenu d’une sauvegarde est en version 3. Les fichiers de version 1 restent lisibles. L’enveloppe chiffrée reste en version 2.
- Une sauvegarde garde une seule marque par élève et par séance, une seule évaluation par moment, un seul résultat par critère et une seule correction par séquence. L’écran de contrôle affiche le nombre de doublons.
- Un fichier est refusé avant toute écriture si un rang n’a pas de niveau dans son critère, si un résultat porte sur le critère d’un autre référentiel, si une note sort de 0 à 20 ou si une correction n’a pas de séquence. `SenseiStore+Assessment.swift` doit donc refuser ces cas à la saisie : sinon, la sauvegarde échoue. Il refuse aussi de supprimer un niveau déjà utilisé.
- Une nouvelle liste absente d’un ancien fichier est vide (`decodeIfPresent`).

### Lot E : modèles prêts

Ces modèles sont dans `App/Model/AssessmentModels.swift`. Ils sont déjà sauvegardés, restaurés et supprimés avec leur classe ou leur séquence.

| Modèle | Contenu | Relations |
| --- | --- | --- |
| `AssessmentFramework` | nom, activité, niveau et voie facultatifs, nombre de niveaux (2 à 6, 4 par défaut), archivé | critères, séquences |
| `FrameworkCriterion` | nom, description, position (depuis 0), moment de la note, obligatoire | référentiel, niveaux, résultats |
| `CriterionLevel` | rang (depuis 1), description, points | critère |
| `Assessment` | moment (`diagnostic`, `formative`, `final`), jour facultatif | séquence, résultats |
| `CriterionResult` | rang, ou `nil` si non évalué | évaluation, critère, élève |
| `Grade` | titre, jour, valeur sur 20, correction ou note simple | élève, séquence facultative |

`TeachingSequence.framework` est le référentiel de la séquence.

Règles à faire respecter par `SenseiStore+Assessment.swift` :

1. Une séquence a au plus une évaluation par moment.
2. Un élève a au plus un résultat par critère et par évaluation.
3. Pas de résultat : rien n’est saisi. Résultat avec `rank == nil` : « non évalué ». Rang 1 : le niveau le plus bas. Ces trois cas restent distincts.
4. Un référentiel est verrouillé quand une de ses séquences a un résultat. Pour le changer, l’appli en fait une copie avec de nouveaux `id`.
5. Une séquence ne change plus de référentiel quand elle a un résultat.
6. La note calculée n’est jamais stockée. Une correction est un `Grade` avec `isCorrection == true` et une séquence. Un élève en a une au plus par séquence. L’écran montre les deux valeurs.
7. Une note simple est un `Grade` avec `isCorrection == false`.

Règles de calcul, dans `Core/Sources/SenseiCore/Assessment/`, sans SwiftData :

1. Note = points obtenus ÷ points possibles × 20, arrondie au demi-point.
2. Le maximum d’un critère est le plus grand nombre de points de ses niveaux.
3. Chaque critère prend ses points au moment `gradeMoment`.
4. Un critère obligatoire sans niveau, ou un maximum nul : aucune note proposée. L’écran affiche « note incomplète ».
5. Exemple à tester : 10/12 et 6/8 donnent 16/20.
6. Une courbe laisse un vide pour « non évalué ». Elle ne montre pas de zéro.
7. L’appli ne fournit aucun barème officiel.

### Lot C : données

- `ClassSession` : `startMinute` et `durationMinutes` (minutes depuis minuit, les deux ou aucun), `place`, `isCancelled`, `objective`, `notes`. Sans horaire, l’écran affiche « Horaire à préciser ». Deux séances du même jour doivent avoir des horaires qui ne se touchent pas.
- Une séance annulée ne compte dans aucun total et n’est jamais à valider. Tout nouveau calcul suit cette règle.
- `TimeSlot`, `SchoolBreak`, `WeekLetterStart` : créneaux, jours sans cours, semaines A. Les changer ne modifie aucune séance existante.
- `SessionPhase` : phase ordonnée d’une séance, avec sa durée.
- `EquipmentItem` et `EquipmentBooking` : inventaire, quantité par séance, case cochée. Un article figure une fois au plus dans une séance.
- L’ordre des séances est celui de `inOrder()` : jour, puis heure. Ne trie pas par jour seul.

### Lot D : données

- Le chronomètre est dans `ClassSession.clock` (`FieldClock`). Il garde des dates, jamais un compteur. Il n’est pas sauvegardé. Annuler la séance l’arrête. Il reste sur sa phase quand la préparation change : cette phase ne peut pas être supprimée pendant ce temps.
- `SessionTeam` et `TeamMember` : équipes d’une séance, élèves et rôles. Un élève figure une fois au plus dans une séance.
- `ClassSession.report` (`SessionReport`) : objectif, observations, consigne à reprendre, matériel rangé.
- Terminer une séance ou écrire un bilan ne valide jamais le suivi.

### Lot F : données

Les deux modèles, leur sauvegarde et leur suppression sont dans `LibraryModels.swift` et `BackupLibrary.swift`. Copier une séquence copie ses liens vers les documents, pas les fichiers. Crapaud écrit le stockage des fichiers et les écrans.

- `LibraryItem` : `id`, `title`, `activity`, `kindRaw` (`word`, `pdf`, `video`, `link`), `link` (adresse d’un lien), `fileHash` (SHA-256 du fichier, en hexadécimal), `fileName`, `byteCount`, `isArchived`.
- `LibraryUse` : lie un `LibraryItem` à une `TeachingSequence` ou à une `ClassSession`, jamais aux deux.

Règles :

1. Les fichiers sont dans `Application Support/Library/`. Le nom d’un fichier est son `fileHash`. Deux fiches avec le même fichier partagent une seule copie.
2. Copie le fichier d’abord. Enregistre la fiche ensuite. Un fichier sans fiche est supprimé au lancement suivant.
3. Supprime un fichier seulement quand aucune fiche ne l’utilise.
4. Un fichier fait 500 Mo au plus (`maxLibraryFileBytes`). Un lien passe `isWebAddress`. Une sauvegarde refuse le reste : vérifie les deux à la saisie. Lis-le par morceaux, jamais en entier en mémoire.
5. La sauvegarde chiffrée contient les fiches, pas les fichiers. Une vidéo la rendrait trop lourde. Les fichiers ont leur propre export, vers un dossier choisi.
6. Après une restauration, une fiche sans fichier affiche « Fichier à remettre ». L’appli retrouve le fichier par son `fileHash`.
7. Un lien YouTube affiche « Demande le réseau ». L’appli ne télécharge rien.
8. Les outils sportifs font seulement des calculs. Ils ne stockent rien sans un accord dans ce document.

## 5. Interfaces entre les écrans

Crapaud livre ces vues. Claude les branche dans la navigation. Les noms sont fixes.

| Vue | Entrée | Place dans l’appli |
| --- | --- | --- |
| `FrameworkListView()` | aucune | Plus › Référentiels |
| `SequenceAssessmentView(sequence: TeachingSequence)` | une séquence | Menu « Séquence » du tableau |
| `StudentProgressView(student: Student)` | un élève | Fiche de l’élève |
| `LibraryView()` | aucune | Plus › Bibliothèque |
| `LibraryLinksView(sequence: TeachingSequence)` | une séquence | Menu « Séquence » du tableau |
| `LibraryLinksView(session: ClassSession)` | une séance | Préparation de la séance |

- Une vue lit le `modelContext` de l’environnement. Elle crée `SenseiStore(context:)` au moment d’enregistrer, comme `ExemptionEditorView`.
- Elle ne crée pas sa propre `NavigationStack`, sauf dans une feuille. `ClosableSheet` ajoute la navigation et le bouton « Fermer ».
- `SenseiApp` appelle `cleanLibraryAtLaunch(context:)` au lancement. Cette fonction supprime les fichiers sans fiche.
- Elle prend le jour dans `AppClock.now`, jamais dans `Date.now`. Les tests fixent ce jour.
- Une section apparaît seulement quand elle fonctionne.

**Design system**

- Il ne dépend d’aucun modèle ni de `SenseiStore`. Il ne contient aucun texte de l’appli.
- Les effets natifs sont sous `if #available(iOS 26, *)`. iOS et iPadOS 17 ont un rendu de remplacement lisible.
- Il respecte « Réduire la transparence », « Réduire les animations » et « Augmenter le contraste ».
- Les cibles font 44 points au moins. Le texte garde un contraste de 4,5:1 au moins.
- Il n’est pas appliqué aux écrans existants dans la même PR. Claude l’applique à ses écrans dans une PR à part, après sa relecture.

## 6. Interface, code et textes

- Aucune bibliothèque externe. L’appli fonctionne sans réseau.
- La logique est dans `Core` ou dans un instantané de valeurs (`BoardSnapshot` est l’exemple). L’écran affiche seulement.
- Les textes sont en français, avec le tutoiement. Le code et ses commentaires sont en anglais.
- Une couleur est toujours accompagnée d’un mot, d’une lettre ou d’un symbole.
- Chaque bouton a un libellé VoiceOver. Chaque écran accepte la plus grande taille de texte.
- Les tests et les captures utilisent « Élève A », « Élève B », etc.
- Le dépôt est public. Aucune clé, aucun mot de passe, aucune donnée personnelle.

## 7. Fin de l’intégration

1. Tous les lots sont dans `main`.
2. Claude fige `SenseiSchemaV2`.
3. Claude lance la suite complète, iPad et iPhone.
4. Chaque agent corrige les régressions de ses fichiers, avec des tests ciblés.
5. La suite complète est verte sur le dernier commit de `main`.
6. Crapaud génère l’IPA et le guide d’installation. TestFlight, iCloud et tout achat demandent l’accord de Thibaut.
