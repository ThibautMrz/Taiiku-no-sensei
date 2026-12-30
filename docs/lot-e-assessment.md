# Lot E — évaluation et progression

Branche autonome de Crapaud. Les modèles et migrations restent ceux de Claude.

## Intégration de navigation (Claude)

- `FrameworkListView()` : Plus › Référentiels.
- `SequenceAssessmentView(sequence: TeachingSequence)` : menu de la séquence dans le tableau.
- `StudentProgressView(student: Student)` : fiche de l'élève.
- Les vues sont des destinations de navigation, pas de `NavigationStack` interne, sauf feuilles modales. Elles lisent `modelContext` et écrivent via `SenseiStore`.

## Règles

Les référentiels sont personnels, aucun barème officiel. Les niveaux vont de 2 à 6. Une fois un résultat saisi (NE compris), le référentiel et l'affectation de séquence sont verrouillés. La copie reçoit des UUID nouveaux, ne contient ni résultat ni séquence. L'archivage retire un référentiel du choix sans modifier son historique.

Non saisi, NE et niveau 1 sont distincts. Chaque critère utilise le moment spécifié. Un critère obligatoire non renseigné ou un maximum inutilisable rend la note incomplète. Un critère facultatif non renseigné est exclu des points obtenus **et** possibles ; s'il est renseigné, il est compté. Le maximum est le plus grand nombre de points du critère, pas le dernier rang. La proposition est arrondie au demi-point et jamais enregistrée. La correction est conservée à côté, unique par élève/séquence. La moyenne des niveaux ignore NE et non saisi ; les courbes interrompent le trait aux valeurs absentes.

La saisie est possible par élève ou par critère. La distribution affiche les effectifs par niveau, NE et non saisis. Les exports PDF et CSV demandent sélection explicite, aperçu et confirmation via le sélecteur système. Le CSV neutralise les valeurs ressemblant à des formules. Pas d'envoi automatique ; report Pronote manuel. Ne jamais déposer de noms réels ni de fichiers exportés dans le dépôt.

## Vérification

- Core : calcul pondéré 10/12 + 6/8 = 16/20, arrondi, NE / zéro, critère facultatif, rang inexistant, maximum nul, points extrêmes, distribution, CSV.
- Store : unicité, verrouillage, copie avec nouveaux IDs, refus de rang étranger/non fini, correction unique, note simple, rollback.
- À tester avec l'intégration Claude et la CI finale : créer un référentiel fictif, associer une séquence, saisir les trois moments, comparer la proposition et la correction, exporter seulement Élève A en CSV et PDF et contrôler le fichier ; revenir à la fiche, vérifier les trous de la courbe, archiver et dupliquer. Test iPad portrait/paysage + iPhone, grande taille de texte, VoiceOver et appareil physique.
- Aucune mise en production ni IPA à ce stade. Ce lot ne modifie aucun fichier de navigation, d'écrans existants ni de sauvegarde.
