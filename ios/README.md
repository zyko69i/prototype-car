# Application native iPhone

## Décisions V1
- Plateforme : iPhone.
- Utilisation : une personne sur un appareil.
- Interface : SwiftUI.
- Persistance : SQLite locale, en cohérence avec le modèle relationnel V1.
- Réseau : aucune dépendance réseau pour les opérations courantes.

## Architecture actuelle
```
ios/
├── project.yml
├── Resources/
│   └── schema.sql
└── Sources/
    ├── MagasinPiecesAutoApp.swift
    ├── SQLiteStore.swift
    └── VehiclesViews.swift
```

SQLite est ouvert depuis le répertoire Application Support. Le schéma embarqué est exécuté au premier démarrage lorsque la table `vehicles` n’existe pas. Les écritures véhicule sont transactionnelles et les champs saisis sont transmis par requêtes préparées.

## Parcours actuellement livré
1. Ouvrir l’accueil et afficher les neuf rubriques.
2. Ouvrir Véhicules.
3. Consulter les véhicules réellement enregistrés dans SQLite.
4. Ajouter un véhicule (marque et modèle obligatoires ; année et kilométrage validés).

## À faire avant une utilisation réelle
- Migrations versionnées du schéma et tests d’intégrité.
- Modification/archivage des fiches véhicule et historique des statuts.
- Brancher les autres modules sur les tables V1.
- Stockage des photos/documents avec liens et contrôles de fichiers.
- Export et restauration atomiques de la base et des médias.
- Protection d’accès (Face ID / code appareil) et politique de sauvegarde iOS.
- Tests sur simulateur et appareil physique, y compris interruption et manque d’espace.

Ne pas saisir de données clients ou comptables réelles dans cette première tranche de prototype.
