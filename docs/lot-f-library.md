# Lot F — bibliothèque locale

## Intégration par Claude

- `LibraryView()` : Plus › Bibliothèque (insérée dans la navigation existante, pas de pile propre).
- `LibraryLinksView(sequence: TeachingSequence)` et `LibraryLinksView(session: ClassSession)` : dans la préparation des séquences et séances. Les deux écrans donnent accès aux documents et associations ; supprimer un lien ne supprime pas la ressource.
- Après ouverture **réussie** du conteneur SwiftData et avant toute manipulation de fichiers, appeler `try await cleanLibraryAtLaunch(context: container.mainContext)` une seule fois. Ne le faire ni si la base ne s'ouvre pas, ni après une restauration en cours d'utilisation. La fonction refuse de nettoyer si un transfert a déjà commencé, et a besoin d'une lecture réussie des empreintes référencées. Le stockage de démonstration est séparé du vrai stockage, même en DEBUG.

## Contrat et stockage

- Les fiches et les liens passent par `SenseiStore` et la sauvegarde existante. Les fichiers sont copiés avant tout enregistrement de fiche, par blocs de 1 Mio, SHA-256 et limite 500 000 000 octets, dans Application Support/Library/<empreinte>. Un même fichier peut avoir plusieurs fiches.
- L'import ne suit ni n'exporte les liens symboliques. Le nom de fichier d'une fiche restaurée ne sert jamais de chemin canonique. Les aperçus locaux utilisent une copie temporaire vérifiée avec une extension adaptée, nettoyée au lancement suivant. Un seul fichier canonique est conservé par empreinte. Les exemplaires sans aucune fiche (import annulé, sauvegarde refusée, dernière fiche supprimée ou remplacée) sont nettoyés au prochain lancement, pas pendant une transaction ou en concurrence avec un import.
- Consultation hors ligne de PDF/Word/vidéos via Quick Look du système ; partage ou édition externe d'une copie par action explicite. Pour remplacer un Word modifié dans une autre app, utilise « Importer une version modifiée » dans la fiche. Les autres fiches restent liées à leur version. La compatibilité avec tous les codecs/applications Word dépend du système. Aucun téléchargement automatique, lien web signalé « Demande le réseau » et ouverture explicite dans le navigateur.
- La sauvegarde chiffrée conserve fiches et liens seulement ; la bibliothèque a un export distinct des fichiers dans un nouveau dossier choisi (non chiffré, avertissement visible). Aucun remplacement d'un dossier existant. Après restauration, les ressources manquantes affichent « Fichier à remettre ». Remettre un fichier individuel vérifie l'empreinte ; importer le dossier d'export vérifie chaque fichier référencé, sans créer de fiche. Les dossiers ignorent les fichiers non référencés. Un import interrompu garde les fichiers déjà vérifiés.
- La synchronisation iCloud et les outils sportifs optionnels après essai terrain ne font pas partie de cette PR.

## Tests

`LibraryTests` : PDF fictif importé deux fois : un fichier canonique, conservation après suppression de la première fiche, ouverture hors ligne via PDFKit ; suppression du dernier lien physique au prochain lancement. Sauvegarde/restore métadonnées dans une base neuve, fichier absent puis retour par export/import du dossier, lien conservé sans duplication. Mauvais hash, nom de fichier restauré dangereux, fichier supérieur à 500 Mo (fichier clairsemé), répertoire et type non pris en charge refusés. Échec de commit laisse un orphelin et aucune fiche ; nettoyage au lancement suivant, validation des URL, attaches uniques et échec de suppression avec rollback.

Après raccordement : vérifier sur iPhone/iPad l'affichage du PDF et du Word hors ligne, vidéo locale, partage externe explicite, fichier sélectionné depuis Fichiers, annulation pendant une grande copie, import/export dossier et restitution des fiches ; VoiceOver, police maximale et mode sombre. La CI PR compile et lance les tests unitaires. Aucun essai physique ni suite UI complète avant la fin de l'intégration.
