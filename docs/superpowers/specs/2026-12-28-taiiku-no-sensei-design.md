# Conception de l’appli du prof d’EPS

28 déc. 2026 · @Thibaut

L’appli réunit sur l’iPad le suivi des élèves, les évaluations, les séquences et les vidéos d’une professeure d’EPS de lycée. Elle est réservée à son usage personnel.

## But

Aujourd’hui, les appels et les notes sont dans Pronote. Les séquences sont dans des fichiers Word. Deux problèmes en résultent :

- Au début d’un cours, elle voit mal les absences des cours précédents.
- Elle utilise trop d’outils et peut oublier une information.

L’appli réussit si elle répond en quelques secondes, au gymnase, à quatre questions : qui était absent, qui oublie son matériel, qui progresse, et que fait-on aujourd’hui.

## Ce que l’appli fait et ne fait pas

| Sujet | Dans l’appli | Hors de l’appli |
| --- | --- | --- |
| Absences | Historique par élève et par séance | L’appel officiel reste dans Pronote |
| Notes | Calcul, correction, historique | Elle reporte les notes dans Pronote |
| Compétences | Trois évaluations par séquence et graphiques | Aucun envoi vers les outils d’examen |
| Vidéos | Liens YouTube et fichiers existants | Aucun tournage, aucun montage |
| Personnes | Une seule utilisatrice | Aucun compte élève, aucun partage |

Trois erreurs rendraient l’appli inutile :

- La saisie prend plus de temps que sur papier.
- Une copie oubliée fausse l’historique sans prévenir.
- Une panne d’iPad efface l’année.

## Façon de construire

| Approche | Avantage | Limite | Choix |
| --- | --- | --- | --- |
| Appli web sur l’iPad | Gratuite, rapide à essayer | Pas de synchronisation, sauvegarde manuelle | Non |
| Vraie appli Apple | Bien intégrée à l’iPad, synchronisation iCloud possible | Compte Apple à 99 $ par an, départ plus lent | **Choisie par Thibaut** |
| Appli web avec serveur | iPad et iPhone synchronisés | Données des élèves sur un serveur | Non |

Il n’y a pas de Mac au départ. Un Mac en ligne fabrique donc l’appli. L’appli n’est pas publiée sur l’App Store.

## Les écrans

La direction visuelle vient de la [planche de référence](../../design/v2/00-reference.webp). Le [plan de reprise v2](../../design/v2/Plan-Taiiku-v2.md) décrit les écrans, les couleurs et les lots.

- iPhone et iPad étroit : des onglets en bas. iPad large : une barre latérale, le contenu et un inspecteur repliable.
- Une section apparaît seulement quand elle fonctionne. Au lot B : Accueil, Classes, Plus.
- L’accueil montre les séances du jour, les séances à valider et le rappel de sauvegarde. Le suivi s’ouvre en deux actions au plus.
- Une photo illustre l’activité : sur l’accueil, au-dessus du suivi et dans la feuille d’une séquence. L’appli la choisit d’après le nom de l’activité. Il y a 14 photos ([liste](../../design/v2/bannieres-sportives.md)). Une activité inconnue a un dessin de gymnase, bleu et sans ballon.
- Le texte des bannières est blanc, en clair et en sombre. Un voile bleu couvre la photo sous le texte. VoiceOver ignore les photos.
- Vert : présent. Rose : absent. Orange : oubli. Violet : dispensé. Une lettre ou un mot accompagne toujours la couleur.

L’écran principal est conçu pour l’iPad à l’horizontale. L’appli a les mêmes fonctions sur iPhone, avec des écrans plus étroits. La langue est le français.

### 1. Classes, groupes et élèves

- Il y a un onglet par classe et un onglet par groupe.
- Une classe a un nom, un niveau (seconde, première, terminale), une voie (générale et technologique, ou professionnelle) et une année scolaire.
- Un groupe réunit des élèves d’une ou de plusieurs classes.
- Un élève appartient à une seule classe. Il peut aussi appartenir à plusieurs groupes. Sa fiche réunit toutes ses séances, en classe et en groupe.
- Pour remplir une classe, elle colle une liste de noms, un élève par ligne, ou importe un fichier CSV avec un aperçu. L’appli ne fusionne jamais deux homonymes. Elle peut aussi ajouter un élève à la main.
- Un élève qui quitte la classe est archivé. Son historique reste visible.
- En fin d’année, elle archive la classe ou la supprime. La suppression demande une confirmation et efface toutes les données de ses élèves.

### 2. Suivi des séances

Le tableau montre tous les élèves en lignes et les séances en colonnes, avec la date exacte.

```
[ 2de 4 ]  [ 1re 2 ]  [ Groupe badminton ]
Badminton              [ + Séance ]
------------------------------------------
Élève      01/12   08/12   15/12   Total
Élève A    ✓       ✓       ✓
Élève B    A       ✓       A       2 abs.
Élève C    ✓       O       ✓       1 oubli
Élève D    D       D       D       dispense
------------------------------------------
A = absent   O = oubli   D = dispensé
```

1. Elle fait l’appel dans Pronote.
2. Elle ouvre la classe ou le groupe. La séance du jour est sélectionnée.
3. Tous les élèves sont présents par défaut. Elle touche les absents et les oublis.
4. Elle valide la séance.

Règles :

- Un élève est présent, absent ou dispensé. L’oubli de matériel s’ajoute à « présent » ou à « dispensé », jamais à « absent ».
- Une dispense a une date de début et une date de fin. L’appli la reporte sur chaque séance de cette période. Elle peut corriger une séance à la main.
- L’appli ne demande jamais le motif médical d’une dispense.
- Une séance passée et non validée porte la mention « À valider ». Elle ne compte pas dans les totaux avant la validation.
- Une séance validée reste modifiable.
- Un élève archivé ou sorti du groupe garde ses marques. Il n’est plus compté dans une séance à valider.
- Choisir « Présent » après une erreur annule la marque. Une dispense ajoutée plus tard s’applique alors.
- Les totaux du tableau portent sur la séquence en cours. La fiche de l’élève montre aussi l’année entière.
- La fiche de l’élève réunit ses absences, ses oublis, ses dispenses, ses notes et ses graphiques.

### 3. Séquences et séances

- Une séquence appartient à une classe ou à un groupe. Une classe ou un groupe suit une seule séquence à la fois.
- Une séquence a une activité, un titre, un objectif, une date de début et un référentiel facultatif.
- Elle indique le nombre de séances. L’appli crée une séance par semaine. Elle peut changer, ajouter ou supprimer chaque date.
- Une séance a une date, un objectif, un déroulé en texte libre, des vidéos et des fichiers joints.
- Elle peut joindre ses fichiers Word et PDF actuels à une séquence ou à une séance. L’appli les affiche. La modification se fait dans Word.
- Elle peut copier une séquence vers une autre classe ou un autre groupe. La copie reprend la préparation, pas le suivi des élèves.

### 4. Vidéos

- La bibliothèque contient des liens YouTube et des vidéos importées depuis Photos ou Fichiers.
- Une vidéo a un titre, une activité et une remarque facultative. Elle se cherche par titre et par activité.
- Une vidéo peut servir dans plusieurs séances.
- Une vidéo importée se lit sans réseau. Un lien YouTube demande du réseau.

### 5. Référentiels, évaluations et notes

Référentiels :

- Un référentiel a un nom, une activité, un niveau de classe et une liste de critères. Elle saisit le référentiel officiel ou crée le sien.
- Un référentiel a 4 niveaux par défaut, réglables de 2 à 6. Chaque critère a une description et un nombre de points pour chaque niveau.
- Un référentiel déjà utilisé est verrouillé. Pour le changer, elle en fait une copie.

Évaluations :

- Une séquence a trois évaluations : début (diagnostique), milieu (formative), fin (évaluative). Les critères sont les mêmes aux trois moments.
- Un élève peut être « non évalué » sur un critère. Le graphique laisse alors un vide.

```
Élève B · Badminton · 2de 4

Niveau 4 |
Niveau 3 |                     ●
Niveau 2 |          ●
Niveau 1 |  ●
         +---------------------------
           Début     Milieu    Fin
```

- Le graphique de l’élève montre la moyenne des niveaux. Elle peut afficher un seul critère.
- Le graphique de la classe montre, à chaque moment, le nombre d’élèves par niveau.

Notes :

- Note proposée = points obtenus ÷ points possibles × 20, arrondie au demi-point.
- La note utilise l’évaluation de fin. Un critère peut utiliser celle du milieu.
- L’appli affiche les points du milieu, les points de la fin, puis le total. Elle peut ainsi suivre la règle 12 + 8 du bac.
- S’il manque un critère, l’appli affiche « note incomplète » et ne propose rien.
- Elle peut remplacer la note proposée. L’appli garde les deux valeurs.
- Elle peut aussi créer une note simple sur 20, sans référentiel.

Au bac général et technologique, chaque épreuve d’EPS compte 12 points le jour J et 8 points surtout au fil de la séquence. Le bac professionnel a ses propres attendus ([académie de Bordeaux, session 2027](https://ent2d.ac-bordeaux.fr/disciplines/eps/wp-content/uploads/sites/33/2026/10/Vademecum-examens-Session-2027-1.pdf)). L’appli ne fournit aucun référentiel officiel tout prêt.

## Données et sauvegarde

- Au départ, l’appli garde les données sur l’appareil. Elle fonctionne sans réseau.
- Un bouton crée un fichier de sauvegarde complet, avec les vidéos et les fichiers joints. Elle choisit où l’enregistrer. Le même fichier restaure l’appli ou la copie sur l’iPhone.
- L’appli rappelle la sauvegarde après 7 jours.
- Une restauration remplace toutes les données. Elle demande une confirmation.
- Le fichier est chiffré. Une clé de récupération, créée par l’appli, permet de l’ouvrir sur un autre appareil. Elle garde cette clé hors de l’iPad. Cette décision du 28 décembre 2026 remplace la copie en clair.
- L’appli affiche « Vérifiée » seulement après avoir relu le fichier enregistré.
- Avant une restauration, l’appli contrôle le fichier dans une base temporaire et montre la date et les effectifs.
- Si un fichier a deux marques pour un élève et une séance, l’appli en garde une. La marque saisie à la main passe avant l’autre, et une absence passe avant une présence. L’écran de contrôle indique le nombre de doublons.
- Un jour de cours n’a pas de fuseau horaire. Un voyage ne change aucune date.
- Un verrouillage par Face ID, Touch ID ou code de l’appareil est proposé. Il est inactif au départ. Quand il est actif, voir la clé de récupération demande une nouvelle authentification.
- Si la sauvegarde iCloud de l’iPad est active, elle contient aussi les données de l’appli. Elle protège contre une panne, mais elle envoie les données chez Apple.
- Il faut donc demander l’avis du lycée sur la protection des données avant d’entrer de vrais élèves.
- La synchronisation iPad et iPhone par iCloud arrive à la dernière étape. Elle est désactivée par défaut. Elle demande l’accord du lycée.
- Dans les essais et les captures d’écran, les élèves sont fictifs.

## Fabrication sans Mac

- L’iPad appartient à la professeure et a un an. L’appli demande iPadOS 17 ou iOS 17 au minimum.
- L’appli est écrite en Swift, avec SwiftUI pour les écrans et SwiftData pour les données.
- Le code est dans un dépôt GitHub, public depuis le 28 décembre 2026. Un Mac en ligne de GitHub compile, teste et produit des captures d’écran. Les minutes de Mac ne sont plus comptées.
- Le dépôt est public : il ne contient aucune donnée personnelle, aucun vrai élève, aucune clé et aucun mot de passe.
- Aucun paiement n’est nécessaire avant l’installation. Thibaut juge d’abord les écrans sur des captures.
- L’installation sur l’iPad passe par TestFlight, l’outil d’essai d’Apple. Ce n’est pas une publication sur l’App Store. TestFlight demande quand même [le compte Apple payant](https://expo.dev/articles/testing-and-previewing/test-ios-app-without-mac). Thibaut crée ce compte lui-même.
- Une version TestFlight [expire après 90 jours](https://docs.expo.dev/submit/testflight). Une nouvelle version part donc automatiquement chaque mois.
- Le modèle de données respecte dès le départ [les règles d’iCloud](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices.md) : relations facultatives et aucune contrainte d’unicité.

## Étapes de livraison

La première installation répond au problème principal : voir les absences passées.

1. **Socle** : dépôt, compilation en ligne, captures d’écran. Aucun coût prévu.
2. **Suivi** : classes, groupes, élèves, séquences simples, séances, absences, oublis, dispenses, sauvegarde. Première installation sur l’iPad.
3. **Évaluation** : référentiels, trois évaluations, graphiques, notes.
4. **Préparation** : séances détaillées, fichiers Word, bibliothèque de vidéos.
5. **iCloud** : synchronisation iPad et iPhone, après l’accord du lycée.

Depuis le 28 décembre 2026, le travail suit les lots A à F du plan de reprise v2. Les lots A et B terminent l’étape 2. Le lot C et le lot F couvrent l’étape 4 et l’étape 5. Le lot E couvre l’étape 3. Le lot D ajoute un mode terrain.

Le premier plan de réalisation couvre les étapes 1 et 2. Chaque étape suivante a son propre plan.

Risque principal : la mise en service d’iCloud est plus difficile sans Mac. Si elle échoue, le fichier de sauvegarde reste le moyen de passer d’un appareil à l’autre.

## Ce que le constructeur décide

- Les couleurs, les icônes et la disposition fine. Les boutons restent faciles à toucher debout.
- Le format du fichier de sauvegarde. Une version récente doit lire les anciens fichiers.
- Le nom de l’appli est « Taiiku no Sensei ».
