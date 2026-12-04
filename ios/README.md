# Application native iPhone — V1 locale

## Décisions confirmées
- Plateforme : iPhone uniquement.
- Utilisation : mono-utilisateur, sur un appareil.
- Interface : SwiftUI, cible iOS 17+.
- Source de vérité : SQLite locale dans Application Support.
- Fonctionnement : hors connexion ; aucun serveur, compte distant, Render ou synchronisation cloud.
- Photos et documents : fichiers locaux dans Application Support, avec empreinte SHA-256 et liens SQLite.
- Sauvegardes : ZIP exportable vers Fichiers/ordinateur ; restauration locale avec contrôles d'intégrité.

## Architecture
- `Sources/MagasinPiecesAutoApp.swift` : application, navigation, état local, sécurité et paramètres.
- `Sources/SQLiteStore.swift` : accès SQLite préparé, transactions, flux métier, métriques, snapshot et restauration.
- `Sources/VehiclesViews.swift` : liste, ajout et détail des véhicules.
- `Sources/LocalBusinessViews.swift` : achats, fournisseurs, commandes fournisseurs/réceptions, clients, commandes/ventes, paiements, livraison, retours, catalogue, compatibilités, stock, démontage, recherche et pièces jointes.
- `Sources/LocalMediaStore.swift` : stockage local des photos et documents.
- `Sources/LocalBackupService.swift` et `SimpleZIPArchive.swift` : sauvegarde ZIP locale et restauration contrôlée.
- `Resources/schema.sql` : schéma relationnel SQLite V1.
- `Scripts/validate_schema.py` : validation du schéma et des principales relations métier.
- `Scripts/validate_zip.swift` : tests du ZIP, CRC32 et chemins.

## Flux déjà reliés à SQLite
- Véhicules : création, consultation et fiche détail.
- Achats de véhicules : prix d'achat, transport, autres frais et total en centimes.
- Fournisseurs : fiches, commandes à une ligne et réceptions partielles.
- Catalogue : références, générations, années et variantes moteur compatibles.
- Stock : exemplaires physiques distincts, provenance véhicule/fournisseur, état, prix, emplacement et mouvements.
- Épaves : dossiers, opérations de démontage, clôture et historique des statuts.
- Clients : fiches et commandes à une ligne avec réservation atomique d'une unité physique.
- Paiements : encaissements partiels ou complets et contrôle du solde.
- Livraison au comptoir après encaissement complet ; retours, décision de remise en stock/rebut et remboursement contrôlé.
- Médias : import de photos et documents image/PDF pour véhicules et unités de stock.
- Recherche locale multi-rubriques ; génération d'un QR code contenant l'identifiant opaque d'une unité.
- Tableau de bord et statistiques de base calculés depuis les données locales.
- Verrouillage facultatif de l'interface par Face ID/Touch ID. Cela ne chiffre pas SQLite.
- Sauvegarde ZIP de SQLite et des médias, manifeste versionné, empreintes SHA-256, validation SQLite et restauration avec tentative de rollback.

## Générer et lancer
Prérequis : macOS, Xcode et XcodeGen.

```bash
cd ios
xcodegen generate
open MagasinPiecesAuto.xcodeproj
```

Dans Xcode, sélectionner un simulateur iPhone ou un iPhone connecté. Pour un appareil physique, configurer une équipe de signature.

## Validation actuelle
- Le workflow GitHub Actions valide le schéma SQLite et les relations métier.
- Un test Swift autonome vérifie le ZIP, son aller-retour, le CRC32 et le rejet des chemins dangereux.
- La génération XcodeGen et la compilation iOS sont lancées par le workflow macOS ; le job macOS est actuellement en attente d'un runner.
- Aucun test sur iPhone physique n'a encore été réalisé.

## Reste à terminer avant usage réel
- Modification, archivage et historique complet des véhicules.
- Commandes fournisseurs et clients multi-lignes, remises, annulations et échanges.
- Expéditions avec suivi et garanties.
- Pièces jointes pour toutes les entités, aperçus et suppression sécurisée.
- Lecture des QR codes.
- Statistiques détaillées et exports JSON/CSV.
- Reset protégé, chiffrement local éventuel et migrations versionnées.
- Tests d'acceptation complets sur simulateur et appareil physique.

Ne pas utiliser ce prototype avec des données clients ou comptables réelles avant validation complète et sauvegarde testée.
