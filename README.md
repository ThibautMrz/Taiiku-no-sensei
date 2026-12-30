# Taiiku no Sensei

Appli iPad et iPhone de suivi des séances d'EPS.

- Conception : `docs/superpowers/specs/`
- Plan : `docs/superpowers/plans/`
- Règles de calcul : `Core/`, testées sur Linux avec `swift test --package-path Core`
- Appli : `App/`, projet Xcode généré par XcodeGen à partir de `project.yml`

## Compiler en ligne

Il n'y a pas de Mac : l'appli est compilée et testée par GitHub Actions.

- `core.yml` teste `Core/` à chaque envoi.
- `app.yml` compile l'appli une fois, puis la teste sur plusieurs Mac, avec un seul appareil par Mac. Deux Mac au plus travaillent en même temps. Il tourne à la demande.
- `git push -f origin HEAD:ci/app` lance la série complète : toutes les classes de tests, sur iPad et sur iPhone, et la version Release. Les lancements à la main font de même. Une demande de tirage lance seulement les tests unitaires et la version Release, comme `ci/unit`. Le travail `result` est vert seulement si chaque classe a réussi sur chaque appareil.
- `git push -f origin HEAD:ci/only-SequenceTests` lance les tests unitaires (`SenseiTests`) et la seule classe `SequenceTests`, sur iPad et iPhone. Le nom est celui d'un fichier de `AppUITests/`, en lettres et chiffres ; sinon l'exécution échoue avec un message.
- `git push -f origin HEAD:ci/ipad-SequenceTests` fait la même sélection, sur iPad seulement.
- `git push -f origin HEAD:ci/unit` lance les seuls tests unitaires, sur iPad. C'est le moyen le plus court de vérifier que l'appli compile. Cette exécution construit aussi la version Release, celle qui s'installe, et `scripts/check-release.sh` vérifie qu'elle ne contient rien de la démonstration.
- Deux agents travaillent en parallèle. Chacun met son nom dans ses branches : `ci/claude/unit`, `ci/crapaud/only-BoardTests`. Voir `docs/parallel-development.md`.
- `summary.txt` a une ligne par classe et par appareil. `NOT RUN` indique une classe sans résultat. Le fichier donne aussi l'heure réglée sur chaque Mac et les temps d'une année entière (`FULL YEAR`).
- Un travail annulé avec 0 étape n'a pas trouvé de Mac libre : ce n'est pas un test en échec. Relancer les seuls travaux perdus : `gh run rerun <numéro> --failed`.
- Une nouvelle classe de tests d'interface est trouvée toute seule. Un fichier de `AppUITests/` sans classe ou sans test arrête l'exécution.
- Les tests d'interface utilisent des élèves fictifs et un jour fixe, le 15 décembre 2026 (`-demo-today`). L'appli publiée suit toujours la date de l'appareil.

Les captures et le résumé des échecs d'une branche `ci/X` sont sur la branche `captures/X`, remplacée à chaque exécution. Exemple pour `ci/app` :

```sh
git fetch origin +captures/app:refs/remotes/origin/captures/app
git show origin/captures/app:captures/summary.txt
mkdir -p /tmp/captures && git archive origin/captures/app captures | tar -x -C /tmp/captures
```

## Minutes de Mac

Le dépôt est public depuis le 28 décembre 2026 : les minutes ne sont plus comptées. Avant, le budget était d'environ 190 minutes par mois. Chaque exécution était comptée à la minute supérieure. Le tableau s'arrête à ce jour.

| Date | Étape | Exécutions | Minutes |
| --- | --- | --- | --- |
| 28 déc. 2026 | Tâche 1 : socle et compilation en ligne | 3 (4 min 29, 3 min 59, 3 min 45) | 13 |
| 28 déc. 2026 | Tâche 6 : séquences simples (`ci/only-SequenceTests`) | 2 (12 min 13, 10 min 55) | 24 |
| 28 déc. 2026 | Tâche 7 : tableau de suivi (`ci/only-BoardTests`) | 2 (11 min 21, 10 min 56) | 23 |
| 28 déc. 2026 | Tâche 7, correction (`ci/ipad-BoardTests`) | 2 (6 min 53, 7 min 49) | 15 |
| 28 déc. 2026 | Tâche 8 : fiche de l'élève et dispenses (`ci/ipad-StudentCardTests`) | 1 (6 min 33) | 7 |
| 28 déc. 2026 | Tâche 9 : sauvegarde et restauration (`ci/ipad-BackupTests`) | 1 (7 min 49) | 8 |
| 28 déc. 2026 | Tâche 11 : sauvegarde chiffrée (`ci/ipad-BackupTests`) | 1 (9 min 48) | 10 |
