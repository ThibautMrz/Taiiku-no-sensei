# Design system — Liquid Glass

Lot autonome de Crapaud. Il ne modifie aucun écran existant, aucun modèle, ni les
couleurs de statut de `Theme`. Claude raccordera les composants aux écrans dont
il est responsable, après relecture et compilation du lot.

## API proposée

- `SenseiBackdrop()` : fond statique perle/bleu nuit, à poser sous une page
  (par exemple `.background { SenseiBackdrop().ignoresSafeArea() }`).
- `.senseiSurface(.control)` : contrôle flottant de petite taille, à appliquer
  après le padding et le frame. Sur iOS/iPadOS 26, effet SwiftUI `glassEffect` ;
  iOS/iPadOS 17–25, matériau `regularMaterial` et bord discret.
- `.senseiSurface(.panel)` : panneau de synthèse ou inspecteur, matériau
  dépoli et fond suffisamment couvrant.
- `.senseiSurface(.data)` : liste/tableau de données, fond opaque. Priorité à la
  lisibilité et au débit de défilement, pas d'effet sur chaque cellule.
- `SenseiGlassButtonStyle(kind: .primary)` / `.secondary` : boutons natifs,
  cible d'au moins 44 points, CTA principal bleu opaque. Utiliser un libellé
  accessible adapté au contexte (les icônes seules nécessitent un label).
- `SenseiGlassGroup(spacing: 8) { ... }` : regroupe quelques contrôles
  voisins, pas une liste ou grille entière.

Exemple de structure (les libellés appartiennent à l'écran) :

```swift
VStack {
    SenseiGlassGroup {
        HStack {
            Button(action: firstAction) { firstLabel }
            Button(action: secondAction) { secondLabel }
        }
        .buttonStyle(SenseiGlassButtonStyle())
    }

    tableView.padding().senseiSurface(.data)
    summaryView.padding().senseiSurface(.panel)

    Button(action: confirm) { confirmLabel }
        .buttonStyle(SenseiGlassButtonStyle(kind: .primary))
}
.background { SenseiBackdrop().ignoresSafeArea() }
```

Utiliser le style sur les vrais `Button`. Ne pas placer le verre dans chaque
cellule du tableau de suivi ni modifier les couleurs des états existants.
Laisser les photos de sport comme images distinctes, leur texte reste natif.

## Accessibilité

- Réduction de transparence ou contraste augmenté : fond opaque, sans matériau.
- Réduction des animations : aucun effet interactif ou morphing ajouté.
- Aucun texte incrusté, aucun libellé métier dans le design system.
- Les couleurs de texte et le fond de contrôle ont été choisis pour un rapport
  de contraste d'au moins 4,5:1 ; les tests bornent le voile protecteur sur noir
  et blanc en RGB et lumière linéaire. Les vues appelantes doivent conserver le
  texte natif et ne pas imposer des couleurs incompatibles.
- Les tailles suivent Dynamic Type et les libellés peuvent passer à la ligne.
  Aucun frame de hauteur fixe. Les boutons conservent leur sémantique VoiceOver.

## Vérification

Les tests DesignSystem vérifient la politique par rôle et accessibilité, les
contrastes calculés et la taille minimale des boutons avec UIHostingController.
La CI de la PR doit compiler les API iOS 26 et le fallback iOS 17. Le contraste
réel du matériau, le rendu des écrans raccordés, le mode sombre, les plus
grandes tailles de texte et iPad/iPhone en paysage restent à vérifier lors de
l'intégration. Aucune affirmation de rendu physique n'est faite par ce lot.

Sources API Apple :
- [Applying Liquid Glass to custom views](https://developer.apple.com/documentation/SwiftUI/Applying-Liquid-Glass-to-custom-views)
- [Accessible appearance](https://developer.apple.com/documentation/swiftui/accessible-appearance)
