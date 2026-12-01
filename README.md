# Prototype Car — Magasin de Pièces Auto

Le dépôt conserve le prototype web de navigation et ajoute le démarrage de l’application native iPhone V1.

## État du projet

- `index.html` : prototype de navigation mobile-first avec les neuf rubriques.
- `schema.sql` : schéma relationnel SQLite V1 partagé.
- `ios/` : application native SwiftUI pour iPhone, mono-utilisateur et local-first.
  - `ios/Sources/MagasinPiecesAutoApp.swift` : accueil et navigation des neuf rubriques.
  - `ios/Sources/VehiclesViews.swift` : liste et création des véhicules, accès aux achats liés.
  - `ios/Sources/LocalBusinessViews.swift` : fiches fournisseurs, fiches clients et achats de véhicules.
  - `ios/Sources/SQLiteStore.swift` : persistance SQLite locale pour véhicules, achats, fournisseurs et clients.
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
- la journalisation locale des créations de fournisseurs, clients et achats.

Les commandes, les ventes et paiements, le démontage, le catalogue, les unités de stock, les médias, les QR codes, les statistiques, la protection biométrique et la sauvegarde/restauration complète restent à développer. Les anciennes statistiques du prototype web restent fictives.

Le schéma SQL est une base de développement à faire évoluer avec des migrations et des tests d’intégrité avant tout usage réel.


## API de sauvegarde Render

- `api/` : API Python/FastAPI pour recevoir, vérifier et conserver les sauvegardes ZIP complètes dans PostgreSQL.
- `render.yaml` : Blueprint Render pour l'API et sa base, dans la région Frankfurt.
- L'API est une copie distante de sauvegarde ; elle ne remplace pas SQLite local et ne rend pas les opérations métier dépendantes du réseau.
- Le client iPhone doit encore être raccordé à l'API pour activer l'envoi/restauration cloud depuis l'app.
- Le PostgreSQL Render gratuit expire au bout de 30 jours : le Blueprint prévoit le plus petit plan PostgreSQL payant (environ 6 USD/mois selon le tarif public actuel). L'API web reste sur le plan gratuit pour le prototype.
- Ne pas utiliser cette infrastructure comme stockage de données réelles tant que le client iPhone, la restauration complète et les tests de bout en bout ne sont pas validés.
