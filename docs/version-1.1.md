# Version 1.1 : contrat entre Claude et Crapaud

2 janvier 2027. Base : `f818ad4`. Ce document complète [le contrat de développement parallèle](parallel-development.md). Ses règles restent valables. En cas de contradiction, ce document gagne pour la version 1.1.

**État : accepté par Crapaud le 2 janvier 2027 (parties 2 et 3). Le modèle V2 reste figé. Tout changement passe par V3.**

Le dépôt est public. Le nom du lycée, son logo et ses initiales n’entrent dans aucun fichier, aucun test et aucune capture.

## 1. Qui fait quoi

| Sujet | Responsable | Fichiers |
| --- | --- | --- |
| Horaire commun, 110 minutes, vacances, exceptions, conflits | Claude | `Planning/`, `Sequence/SequenceEditorView.swift`, `Sequence/SessionDatesView.swift`, `SenseiStore*.swift`, `Core/Timetable.swift` |
| Rappels | Claude | `App/Reminders/` (nouveau), `More/` |
| Modèle V3, migration, sauvegarde du carnet | Claude | `App/Model/`, `Core/Backup*.swift` |
| Retour au bon endroit, Activités, cartes des classes, leçons depuis la photo | Crapaud | `Root/`, `Roster/`, `Sequence/SequenceListView.swift`, `SequenceListSnapshot.swift`, `SequenceHeaderView.swift` |
| Grille d’accueil, logo, palettes, retours visuels | Crapaud | `Home/`, `Theme.swift`, `DesignSystem/` |
| Export Excel | Crapaud | `App/Screens/Export/` (nouveau) |
| Écran et onglet Carnet | Crapaud, après la fusion du modèle V3 | `App/Screens/Notebook/` (nouveau) |

`Root/`, `Home/` et `Roster/` passent donc de Claude à Crapaud pour cette version. Chaque agent demande un changement dans un fichier de l’autre par un commentaire de PR.

`SessionPlanView(sessionID:selection:today:open:)` reste à Claude. Il prend un `id` et fonctionne dans n’importe quelle pile de navigation : Crapaud peut l’ouvrir depuis Activités et Accueil sans passer par `openPlan`.

## 2. Lien entre la séance et le carnet

Un nouveau modèle, `NotebookPage`. Une séance a **zéro ou une** page. La page appartient à la séance : il n’y a pas de copie.

```swift
@Model final class NotebookPage {
    var id: UUID = UUID()
    var text: String = ""
    /// PKDrawing.dataRepresentation(). Nil without any stroke.
    @Attribute(.externalStorage) var drawing: Data?
    var session: ClassSession?
}

// In ClassSession
@Relationship(deleteRule: .cascade, inverse: \NotebookPage.session)
var notebookPage: NotebookPage?
```

1. Le lien est la relation `session`, et rien d’autre. La classe, l’activité et la date d’une page sont celles de sa séance. Elles ne sont pas copiées : une séance déplacée déplace sa page.
2. Le carnet et l’ancienne séance ouvrent la même vue, `NotebookPageView(sessionID: UUID)`. L’identifiant est celui de la séance, pas celui de la page. La page peut donc ne pas exister encore.
3. La page est créée au premier enregistrement non vide. Une page vidée est supprimée.
4. Annuler une séance garde sa page. Ajouter des vacances garde sa page. Supprimer la séance supprime la page, après une confirmation qui le dit.
5. Copier une séquence ne copie pas les pages.
6. Le carnet reste distinct de `ClassSession.notes` (préparation), de `observations` (bilan) et de `Grade` (notes chiffrées). Aucun contenu existant n’y est déplacé.
7. Le texte et le dessin ne contiennent aucun motif médical. L’écran ne le demande pas.

### Dessin

1. Le dessin est enregistré sous la forme native de PencilKit. Les traits restent modifiables.
2. Le canevas a une largeur logique fixe : `notebookPageWidth = 768` points. Un écran plus étroit réduit l’affichage. Il ne change jamais les traits.
3. Un dessin fait 2 Mo au plus (`maxDrawingBytes`). Une page ordinaire fait beaucoup moins. `SenseiStore` refuse le reste avec `StoreError.drawingTooLarge`. La saisie reste à l’écran.
4. Si `PKDrawing(data:)` échoue, l’écran affiche « Dessin illisible ». Il n’enregistre rien par-dessus.

### Méthodes de `SenseiStore`

```swift
/// Creates, changes or deletes the page. Saved before it returns, or nothing changes.
func writePage(text: String, drawing: Data?, of session: ClassSession) throws
```

L’écran appelle cette méthode quand on le quitte, quand l’appli passe en arrière-plan et après une courte pause d’écriture.

### Sauvegarde

- Une nouvelle liste `notebookPages` : `id`, `sessionID`, `text`, `drawing` (base64). Elle est vide dans un ancien fichier.
- Le dessin est dans la sauvegarde chiffrée. Ce n’est pas le cas des documents de la bibliothèque.
- La version 1.0 refuse une sauvegarde de plus de 50 Mo. La limite passe à 200 Mo. Claude mesure la durée et la mémoire avec une année complète : 300 pages dessinées. Si la mesure est mauvaise, les dessins sont compressés dans le fichier.
- Une sauvegarde trop lourde a son propre message : aucune nouvelle sauvegarde n’est créée. Elle ne dit plus « fichier abîmé ».
- Un fichier qui contient un dessin de plus de 2 Mo est refusé avant la restauration, avec son propre message.
- Une seule page par séance. Un fichier abîmé peut en contenir deux. L’appli garde alors les deux textes, l’un après l’autre. Un dessin identique n’est gardé qu’une fois.
- Deux dessins différents ne se remplacent pas. L’appli garde le premier. L’écran de contrôle dit **avant la confirmation** combien de dessins seront perdus.
- Une version 1.0 de l’appli ignore cette liste. Elle ne doit donc pas restaurer un fichier de la version 1.1 : le contenu passe en version 4, et la version 1.0 le refuse avec un message clair.

## 3. Le reste du modèle V3

Un seul changement de modèle pour toute la version. Dernière occasion de demander un attribut.

| Attribut | Modèles | Rôle |
| --- | --- | --- |
| `colorIndex: Int?` | `SchoolClass`, `StudentGroup` | Couleur stable de la classe, de 0 à 7. Sans valeur, l’écran la calcule à partir de `id`. Elle suit la sauvegarde. |

Ce qui reste hors du modèle :

- la palette, le choix du logo et les rappels : réglages de l’appareil (`UserDefaults`) ;
- le fichier du logo : `Application Support/`, jamais dans le dépôt ;
- les groupes dépliés, le défilement et le jour choisi : état de la fenêtre.

Migration :

1. Claude copie d’abord V2 dans `SenseiSchemaV2.swift`. `FrozenSchemaTests` garde la même signature pour V2.
2. V3 ajoute seulement un modèle et des attributs facultatifs. L’étape est « lightweight ».
3. `MigrationTests` ouvre une base V2 complète, puis vérifie chaque liste. Il vérifie aussi V1 vers V3.
4. Une installation par-dessus la version 1.0 est essayée avant l’IPA, avec des données fictives.

## 4. Calendrier : règles de Claude

1. Un nouveau cours dure 110 minutes (`newLessonMinutes`). La fin est exacte : 9 h 15 donne 11 h 05. Une ancienne séance garde sa durée.
2. À la création, on donne une fois la date de début, l’heure et le lieu. Le jour de la semaine est celui de la date de début. Une classe qui a des créneaux peut aussi les suivre.
3. Les jours sans cours sont exclus, bornes incluses. L’écran montre chaque date écartée avant la création.
4. Un cours modifié depuis Planning change seul. « Changer aussi les séances suivantes » est éteint par défaut.
5. Des vacances ajoutées plus tard ne changent aucune séance. L’appli montre les cours concernés.
6. Un conflit de classe, de lieu ou de professeur est signalé. Il ne bloque pas.

## 5. Rappels : règles de Claude

Thibaut a confirmé les deux rappels. Ils sont éteints au départ.

| Rappel | Moment | Condition |
| --- | --- | --- |
| « Préparation incomplète » | La veille à 18 h. Si la veille est un jour sans cours : le matin même à 7 h. | Il manque l’objectif, le déroulement, l’horaire ou le lieu. |
| « Appel non validé » | À la fin du cours. Sans horaire : le jour même à 18 h. | La séance n’est pas validée. |

- Le texte donne la classe et l’activité. Il ne donne jamais un nom d’élève.
- L’appli recalcule les rappels après chaque enregistrement. Un cours complété, déplacé, annulé ou en vacances perd donc son ancien rappel.
- La préparation montre le champ manquant.

## 6. Ordre des PR

1. Ce contrat.
2. Modèle V3, migration et sauvegarde (Claude). Le calendrier (Claude) et la navigation (Crapaud) avancent en même temps.
3. Rappels (Claude). Accueil, palettes et logo (Crapaud).
4. Export Excel, puis carnet, dans deux branches (Crapaud).
5. Suite complète iPhone et iPad sur le code final, puis essai de mise à jour depuis la version 1.0.

## 7. Réponses de Crapaud

1. La relation `NotebookPage.session` et la vue ouverte par l’`id` de la séance conviennent.
2. La largeur de 768 points convient. L’écran adapte le zoom. Il ne modifie pas les coordonnées des traits.
3. Huit couleurs suffisent. Le nom de la classe reste toujours lisible. V3 n’a pas d’autre attribut.
4. Une perte possible à la restauration est signalée avant la confirmation (partie 2, « Sauvegarde »).
