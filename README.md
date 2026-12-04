# Prototype Car — Magasin de Pièces Auto

Le dépôt conserve le prototype web de navigation et ajoute le démarrage de l’application native iPhone V1.

## État du projet

- `index.html` : prototype de navigation mobile-first avec les neuf rubriques.
- `schema.sql` : schéma relationnel SQLite V1 partagé.
- `ios/` : application native SwiftUI pour iPhone, mono-utilisateur et local-first.
  - `ios/Sources/MagasinPiecesAutoApp.swift` : accueil et navigation des neuf rubriques.
  - `ios/Sources/VehiclesViews.swift` : liste et création des véhicules, accès aux achats liés.
  - `ios/Sources/LocalBusinessViews.swift` : fiches fournisseurs, commandes et réceptions, clients, ventes, achats de véhicules, catalogue, stock, dossiers de démontage et pièces jointes.
  - `ios/Sources/SQLiteStore.swift` : persistance SQLite locale pour véhicules, achats, fournisseurs, clients, catalogue, stock, démontage, commandes, paiements, livraisons, retours, médias et statistiques.
  - `ios/Resources/schema.sql` : schéma embarqué dans l’application.
  - `ios/project.yml` : configuration XcodeGen.

## Cible confirmée

- iPhone uniquement.
- Un seul utilisateur sur l’appareil.
- Base locale SQLite, sans compte distant ni synchronisation obligatoire.
- Photos et documents stockés localement.
- Sauvegarde/restauration ZIP complète à développer avant usage réel ; export manuel vers Fichiers/ordinateur, sans serveur.

## Générer et lancer l’application iOS

Prérequis : macOS, Xcode et [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
cd ios
xcodegen generate
open MagasinPiecesAuto.xcodeproj
```

Dans Xcode, sélectionner un simulateur iPhone ou un iPhone connecté, puis lancer le schéma `MagasinPiecesAuto`. Pour installer sur un appareil physique, configurer une équipe de signature dans Xcode.

## État fonctionnel honnête

La première tranche native fournit :
- l’accueil iPhone avec les neuf rubriques principales ;
- une base SQLite créée dans Application Support au premier lancement ;
- la liste et l'ajout de véhicules ;
- l'enregistrement des achats de véhicules, rattachés à un véhicule, avec coût total calculé en centimes ;
- la création et la consultation des fiches fournisseurs ;
- la création et la consultation des fiches clients ;
- la journalisation locale des créations de fournisseurs, clients, achats, références catalogue et unités de stock ;
- la création de références catalogue distinctes des exemplaires physiques ;
- l'ajout d'exemplaires de stock avec véhicule source, état, prix, emplacement et mouvement d'entrée initial ;
- l'ouverture d'un dossier d'épave lié à un véhicule, le suivi des opérations de démontage et la clôture avec mise à jour de statut du véhicule ;
- la création de commandes clients avec description et prix figés, réservation transactionnelle d'un exemplaire physique et blocage d'une double réservation ;
- l'enregistrement de paiements partiels ou complets, avec contrôle du solde restant et distinction entre commandé et encaissé ;
- la remise au comptoir après encaissement complet, les retours, la décision de remise en stock ou rebut et les remboursements tracés ;
- les commandes fournisseurs et réceptions partielles, chaque exemplaire reçu étant créé en stock avec sa provenance fournisseur et son mouvement d'entrée ;
- l'import local de photos via la photothèque et de documents PDF/images, avec empreinte SHA-256 et liens SQLite vers les véhicules et les exemplaires de stock ;
- le verrouillage de l'interface par Face ID/Touch ID facultatif, sans prétendre chiffrer SQLite ;
- la recherche locale multi-rubriques, les compatibilités par génération/motorisation et la génération de QR codes contenant uniquement l'identifiant opaque d'un exemplaire ;
- le tableau de bord et les premiers indicateurs financiers/activité calculés depuis SQLite, sans chiffres fictifs.

Les remboursements complexes et échanges, l'import en masse des compatibilités, la lecture des QR codes, les statistiques détaillées et le reset protégé restent à développer. La sauvegarde ZIP locale (base SQLite + médias) et la restauration contrôlée sont implémentées dans le code ; la compilation iOS et les essais sur iPhone restent à valider. Les anciennes statistiques du prototype web restent fictives.

Le schéma SQL est une base de développement à faire évoluer avec des migrations et des tests d’intégrité avant tout usage réel.
