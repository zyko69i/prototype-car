# Prototype Car — Magasin de Pièces Auto

Prototype de navigation de l'application de gestion d'un magasin de pièces automobiles, basé sur le dossier de conception V1.

## État du dépôt

- `index.html` : prototype mobile-first avec les neuf rubriques principales, les sous-rubriques, la recherche et une navigation par panneaux.
- `schema.sql` : schéma relationnel SQLite de départ couvrant véhicules, achats, démontage, catalogue, unités de stock, compatibilités, ventes, paiements, fournisseurs, médias, audit et sauvegardes.

## Lancer la démonstration

Ouvrir `index.html` dans un navigateur. Aucun serveur n'est nécessaire.

> Les indicateurs et contenus affichés sont fictifs. Le prototype valide l'ergonomie et la navigation ; il ne persiste pas encore les opérations et n'est pas encore connecté à SQLite.

## Principes V1

- Approche local-first et usage mobile.
- Navigation principale par vignettes/cartes, avec sous-rubriques.
- Catalogue de pièces distinct des exemplaires physiques en stock.
- Montants conservés en centimes dans SQLite.
- Pas de synchronisation multi-appareils ni de boutique Internet imposée dans le périmètre V1.

## Prochaines étapes

1. Confirmer Android, iPhone ou les deux, et le mode mono-utilisateur ou multi-utilisateur sur appareil.
2. Valider les écrans et les parcours du prototype.
3. Choisir la technologie mobile et intégrer SQLite local.
4. Développer les services métier et les formulaires avec validations.
5. Implémenter les médias, sauvegardes/restaurations, sécurité et tests.

Le schéma SQL est une base de développement à faire évoluer avec les migrations et les tests d'intégrité avant tout usage réel.
