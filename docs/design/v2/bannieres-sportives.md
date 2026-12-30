# Bannières sportives — Taiiku no Sensei

14 photographies générées pour le projet, JPEG haute qualité, 2172 × 724 px (3:1), environ 2,3 Mo au total. Aucun contenu élève, aucun texte incrusté. Le catalogue `App/SportBanners.xcassets` est indépendant d'`Assets.xcassets` pour éviter tout conflit avec les travaux en cours.

| Activité | Nom d'asset SwiftUI |
|---|---|
| Volley-ball / accueil | `banner-volley-ball` |
| Basket-ball | `banner-basket-ball` |
| Badminton | `banner-badminton` |
| Athlétisme / demi-fond / 3 × 500 m | `banner-athletisme` |
| Musculation | `banner-musculation` |
| Handball | `banner-handball` |
| Danse | `banner-danse` |
| Step | `banner-step` |
| Course d'orientation / CO | `banner-course-orientation` |
| Escalade | `banner-escalade` |
| Natation | `banner-natation` |
| Gymnastique | `banner-gymnastique` |
| Tennis de table / ping-pong | `banner-tennis-de-table` |
| Football | `banner-football` |

## Intégration
- Le catalogue autonome est sous `App/`, source du target Sensei via XcodeGen. Vérifier sa compilation avec Xcode et le rendu sur simulateurs.
- Afficher les images par leur nom d'asset (ex. `Image("banner-danse")`). Garder les titres en texte natif, les identifiants d'accessibilité et le contraste.
- Normaliser accents, espaces et traits d'union pour résoudre les alias; utiliser un fond neutre pour une activité inconnue. Ne pas modifier le modèle ni restreindre le champ activité libre.
- Conserver le sujet à droite, avec un recadrage proportionnel adapté à iPad et iPhone; ajouter un dégradé natif si nécessaire, et tester les grandes tailles de texte, le mode sombre et les orientations.
- Retirer le pictogramme de ballon sur l'accueil si la photographie contient déjà le ballon. Ne modifier aucun comportement métier.

Ce lot ne modifie que le catalogue d'images et cette documentation. Les vues Swift et la CI restent à intégrer et à vérifier par Claude une fois le développement terminé. Aucun test Xcode physique réalisé dans ce lot.
