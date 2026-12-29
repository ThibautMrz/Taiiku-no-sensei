# Taiiku no Sensei

Appli iPad et iPhone de suivi des séances d'EPS.

- Conception : `docs/superpowers/specs/`
- Plan : `docs/superpowers/plans/`
- Règles de calcul : `Core/`, testées sur Linux avec `swift test --package-path Core`
- Appli : `App/`, projet Xcode généré par XcodeGen à partir de `project.yml`

## Compiler en ligne

Il n'y a pas de Mac : l'appli est compilée et testée par GitHub Actions.

- `core.yml` teste `Core/` à chaque envoi.
- `app.yml` compile et teste l'appli sur un iPad puis un iPhone. Il tourne à la demande : `git push -f origin HEAD:ci/app`. La série entière dépasse la limite de 60 minutes : lancer une classe à la fois, comme ci-dessous.
- `git push -f origin HEAD:ci/only-SequenceTests` lance les tests unitaires (`SenseiTests`) et la seule classe de tests d'interface `SequenceTests`, sur iPad et iPhone. Le nom est celui d'un fichier de `AppUITests/`, en lettres et chiffres ; sinon l'exécution échoue avec un message. `ci/app`, les demandes de tirage et les lancements à la main lancent tout. `summary.txt` indique la sélection (ligne `tests:`).
- `git push -f origin HEAD:ci/ipad-SequenceTests` fait la même sélection, sur iPad seulement. `summary.txt` l'indique, et l'iPhone y figure comme `not run`.
- `git push -f origin HEAD:ci/unit` lance les seuls tests unitaires, sur iPad, sans test d'interface. C'est le moyen le plus court de vérifier que l'appli compile. Cette exécution construit aussi la version Release, celle qui s'installe, et `scripts/check-release.sh` vérifie qu'elle ne contient rien de la démonstration. Les temps d'une année entière (`FULL YEAR`) sont dans `summary.txt`.
- Une exécution annulée avec 0 étape n'a pas trouvé de Mac libre : ce n'est pas un test en échec. Attendre, puis relancer, avec trois exécutions en attente au plus.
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
