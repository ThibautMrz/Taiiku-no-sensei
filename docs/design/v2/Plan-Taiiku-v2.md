# Taiiku no Sensei — Plan de reprise v2

28 décembre 2026 · iPad paysage en priorité · iPhone en parité fonctionnelle · français

**Première livraison utile** — Au gymnase, retrouver les absents du cours précédent, saisir les exceptions du jour et conserver une année de suivi, même sans réseau. Pronote reste le registre officiel de l’appel et des notes. Une seule enseignante, aucun accès élève, aucun envoi automatique.

## 1. Point de départ vérifié

[Dépôt](https://github.com/ThibautMrz/Taiiku-no-sensei) · [instantané examiné](https://github.com/ThibautMrz/Taiiku-no-sensei/commit/5dea5a9c6a8afaa428c3d5b755d74572a66cb4c5) · branche feat/etapes-1-2. Lecture du code et des fichiers de tests, sans exécution Xcode. Relever les changements depuis cet instantané avant toute intervention.

Complément au document docs/superpowers/specs/2026-12-28-taiiku-no-sensei-design.md et au plan docs/superpowers/plans/2026-12-28-taiiku-no-sensei-etapes-1-2.md. Conserver les tests et les tâches détaillées du plan initial. Les changements de priorité, la direction artistique et les décisions de sauvegarde sont précisés ici. Le dépôt existe déjà. Supprimer du plan la demande de création de « sensei ».

| Tâches initiales | Observé sur la branche | Suite |
|---|---|---|
| 1–4 | project.yml, workflows, SenseiCore, SwiftData et tests | Garder les cibles et le schéma. Relever le résultat réel des tests. |
| 5–6 | Roster, archives, import de texte, Sequence, éditeur et dates | Réutiliser les écrans. CSV et horaires complets viendront ensuite. |
| 7–8 | Board, StudentCard, ExemptionEditorView, snapshots et tests UI | Conserver les comportements et identifiants. Ajouter les variantes compactes et larges. |
| 9 | BackupContent, encodeBackup, decodeBackup, backupIsDue et BackupTests existent | Vérifier les ajouts récents. Compléter le service SwiftData, les écrans et le test de restauration si encore absents. |
| 10 | Installation sur appareil non vérifiée | Vérifier signature, distribution et restauration sur appareil avant utilisation réelle. |

## 2. Ordre des changements

### A · Terminer le suivi et la sauvegarde avant d’élargir le périmètre

- [ ] Examiner la branche active, les modifications locales et les PR en cours. Conserver le travail non publié. Relever la version du modèle et une capture de référence par appareil avec DemoData.
- [ ] Exécuter `swift test --package-path Core`. Reprendre les suites SwiftData et UI de la branche selon README.md, notamment RosterTests, SequenceTests, BoardTests et StudentCardTests. Ne pas écraser une branche CI utilisée par une autre session.
- [ ] Finaliser la tâche 9. Relier App/Model/BackupService.swift à App/Screens/Settings/BackupView.swift et ajouter AppTests/BackupServiceTests.swift si nécessaire. Conserver le format logique JSON v1 et les UUID. Tester le cycle export → nouvelle base → comparaison des liens, marques manuelles, archives et dispenses. Rappel à 7 jours après le dernier export réussi si données présentes.
- [ ] Décision proposée en remplacement de la copie en clair du plan initial — enveloppe chiffrée et authentifiée avec une bibliothèque éprouvée, clé de récupération conservée séparément et vérifiée sur un second appareil. Distinguer déverrouillage local et clé d’archive. Prévoir la lecture des anciennes copies v1. N’afficher « vérifiée » qu’après contrôle réel. Tester clé erronée, fichier tronqué, version future, manque d’espace et annulation.
- [ ] Restaurer d’abord dans une base temporaire, valider références et contenus, afficher date, effectifs et avertissement de remplacement puis confirmer. Garantir le retour à l’état précédent en cas d’échec. La copie manuelle vers l’iPhone remplace son contenu. Éviter les modifications concurrentes avant la synchronisation.
- [ ] Conserver le fonctionnement hors ligne. Avant données réelles, faire valider par le lycée les conditions de stockage, de sauvegarde système, de conservation et de suppression. Aucun motif médical, aucun nom réel dans démos, journaux ou captures. Verrouillage local proposé avec solution de repli par code de l’appareil.

**Sortie A** — Restaurer une année fictive sur une installation vierge, modifier une séance puis relancer l’application. Un échec de sauvegarde reste visible et ne doit pas faire croire à un succès.

### B · Appliquer le design sans remplacer le suivi

- [ ] Dans SenseiApp.swift, insérer une racine de navigation autour des vues existantes. Garder modelContainer, DatabaseErrorView, modes de démo, tests d’échec et préférence de couleur. Une seule source de vérité pour classe ou groupe, séquence et séance sélectionnés.
- [ ] Conserver ClassTabsView et ClassContentView sous Classes. Réutiliser DayChoice au changement de jour. Une classe sans séquence ouvre sa liste avec une action de création. Un groupe peut réunir plusieurs classes. Un élève garde son historique dans chaque contexte.
- [ ] Réutiliser BoardGridView, BoardMetrics, BoardSnapshot, MarkCell et SessionEntryView. iPad large — dates et noms fixes au défilement, colonne du jour surlignée, inspecteur à droite. iPhone — liste du jour avec accès à l’historique et au tableau complet. Préserver les gestes et l’annulation existants. La fiche reste accessible depuis le nom.
- [ ] Présent par défaut en brouillon. Statuts exclusifs présent, absent ou dispensé. Oubli indépendant autorisé pour présent ou dispensé. Afficher D + O si cumul. Une absence exclut l’oubli. Dispense à dates inclusives, corrections manuelles prioritaires. Une séance passée sans validation affiche « À valider ». Calculer les totaux sur les seules séances validées. Une correction après validation met à jour le total sans doublon.
- [ ] Préserver collage, ajout individuel, gestion des homonymes, groupes et archives. Ajouter ensuite import CSV avec aperçu, encodage, colonnes et résolution des doublons. Ne pas fusionner automatiquement deux noms identiques. Archiver par défaut et expliciter l’impact d’une suppression définitive.
- [ ] Accueil minimal avec les vraies séances du jour, les validations en attente et les accès disponibles. Masquer les fonctions futures tant qu’elles sont inactives. Vérifier 0, 1 et 35 élèves, noms longs, retour après interruption, grands caractères, contraste sombre et présentation étroite de l’iPad.

**Sortie B** — Sur iPhone et iPad, ouvrir le suivi depuis l’accueil en deux actions maximum. Avec 30 élèves, retrouver le cours précédent, saisir une absence, un oubli et une dispense, valider, corriger et rouvrir. Refaire le test hors ligne. Préparer l’installation de la tâche 10 après revue des captures et des sauvegardes. Une installation de test doit pouvoir être renouvelée sans perdre les données.

### C · Planning et préparation

- [ ] Étendre ClassSession par migration additive. Une date existante sans horaire reste visible comme « Horaire à préciser ». Distinguer début, durée, lieu, annulation et validation. Conserver les identifiants lors d’un déplacement, y compris si deux cours tombent le même jour. Mettre à jour export et import en même temps que le modèle.
- [ ] Vues semaine, mois et liste. Créneaux A/B, exceptions, vacances configurables, conflits de classe ou d’installation. Demander si une modification porte sur cette occurrence ou les prochaines. Aucune régénération des séances validées. Une seule séquence active par classe ou groupe selon le cadrage initial.
- [ ] Séquence avec APSA, titre, objectifs, calendrier hebdomadaire ajustable et référentiel facultatif. Copier la préparation vers un autre groupe sans présences, notes ni bilans. Séance avec texte libre et phases ordonnées, durée calculée, documents, matériel quantifié et organisation. Signaler un écart de durée sans bloquer la préparation.
- [ ] Inventaire, disponibilité et liste à cocher distincte pour chaque séance. Gérer les réservations incompatibles. Tester une séance déplacée, une annulée et une copie de cycle.

### D · Mode terrain et bilan

- [ ] Lancer depuis la séance. Persister phase, temps de départ et pauses. Recalculer le temps restant après verrouillage et relance. Réduire conserve le chronomètre. Confirmer la fin. Ne jamais valider implicitement l’appel.
- [ ] Accès immédiat au suivi, groupes et observations. Écarter les absents des équipes et permettre un rôle adapté aux dispensés. Conserver les ajustements manuels. Exemple de 28 participants en 8 équipes, quatre de 4 et quatre de 3.
- [ ] Enregistrer objectif atteint, observations, rangement et consigne à reprendre. Une reprise crée une proposition pour la prochaine séance, sans écraser sa préparation.

### E · Évaluation et progression

- [ ] Référentiels personnels par APSA, niveau et voie. De 2 à 6 niveaux, 4 par défaut. Critères, descriptions, points et moment de référence. Verrouillage après usage, modification par duplication. Aucun barème officiel implicite.
- [ ] Diagnostic, formative et finale avec mêmes critères. NE reste vide dans les courbes. Montrer la moyenne des niveaux renseignés, le détail par critère et la distribution de classe. Distinguer un zéro d’une donnée absente.
- [ ] Chaque critère utilise la fin ou le milieu selon le référentiel. Afficher la provenance de chaque point. Total obtenu / maximum × 20, arrondi au demi-point. Si critère obligatoire absent ou maximum nul, aucune proposition. Garder note calculée et correction distinctes. Autoriser une note simple sur 20. Exemple fictif 10/12 + 6/8 = 16/20. Le partage 12 et 8 est paramétrable.
- [ ] Exports PDF et CSV limités à la sélection avec aperçu et confirmation. Report manuel dans Pronote.

### F · Ressources et synchronisation

- [ ] Bibliothèque par titre et APSA, Word et PDF consultables, édition externe, vidéos locales disponibles hors ligne, liens YouTube signalés comme dépendants du réseau. Les pièces réutilisées ne sont stockées qu’une fois. Archive versionnée avec pièces et import des versions antérieures.
- [ ] Outils optionnels après essai terrain — 3 × 500 m, rotations volley, montante-descendante badminton, charges de musculation, départs et retours en orientation. Prioriser selon les activités réellement enseignées.
- [ ] Synchronisation iCloud désactivée initialement, à étudier après accord du lycée. Prévoir conflits, suppressions, doublons, absence de compte et réconciliation après travail hors réseau. Tester sur deux appareils avec données fictives. Conserver une sauvegarde indépendante.

## 3. Contrat visuel et repères

La planche 00-reference.webp validée fait foi pour les bannières photo, les six tuiles, la semaine en grille et les onglets de séance. Les écrans complémentaires sont des propositions. Les variantes 01 et 03 simplifient les bannières pour montrer la structure. Le 02 illustre le mode Liste du planning. En production, garder les photos de la référence et la vue Semaine par défaut. Utiliser des médias autorisés, sans extraire les textes de la planche. Le nom de l’app reste Taiiku no Sensei. EPS Lycée est le titre de l’accueil.

- iPhone compact — Accueil, Planning, Classes, Activités, Plus. Navigation native, retour système, actions principales au-dessus de la zone sûre.
- iPad paysage — barre latérale, contenu et inspecteur repliable. En fenêtre étroite, garder la sélection au retour en pile. Les dimensions 390 × 844 et 1194 × 834 sont des repères en points.
- Police système évolutive, SF Symbols, titre 26, section 19, contenu 15–17, légendes 13. Grille de 8, marges de 16, cartes de rayon 14–18, cibles tactiles de 44 points minimum. Bleu système, fonds groupés, vert présence, rose absence, orange oubli, violet dispense. Toujours ajouter un signe ou un libellé. Utiliser les couleurs sémantiques en sombre.
- Les exemples montrent des extraits de listes défilantes et des moments distincts. Le lundi 25 janvier 2027, 14 h–15 h 55, les phases totalisent 115 minutes. Le suivi affiche 28 présents dont un oubli, 1 absent et 1 dispensé. Le brouillon du 25 est exclu des totaux précédents.

| Écrans PNG | Parcours | Lot |
|---|---|---|
| 01, 21 | Accueil iPhone et iPad | B puis C |
| 04, 05, 24 | Classes, effectif, import | B |
| 06, 23 | Fiche élève et dispense | B puis E pour la courbe |
| 07, 18 | Suivi compact et tableau iPad | B |
| 16, 17 | Plus et sauvegarde | A puis B |
| 02, 08, 09 | Planning, séquence, création | C |
| 03, 15, 22 | Séance, matériel et préparation iPad | C |
| 10, 11, 20 | Terrain, équipes, bilan | D |
| 12, 19 | Évaluation et référentiels | E |
| 13, 14 | Activités et bibliothèque | C puis F |

Pour chaque lot, joindre les fichiers modifiés, les tests effectivement lancés, les éventuels échecs et les captures des deux tailles. Comparer les résultats aux références et expliquer les écarts. Aucun changement de dépôt, de nom ou de cible de déploiement requis.
