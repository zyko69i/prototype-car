# État d'implémentation iOS V1

Ce document suit le dossier fonctionnel fourni dans le ZIP. Il décrit l'état réel du code, pas une promesse de livraison.

## Flux reliés à SQLite locale

- [x] Accueil iPhone et navigation des neuf rubriques principales.
- [x] Véhicules : liste et création.
- [x] Achats de véhicules : vendeur, date, prix d'achat, transport, autres frais ; total calculé en centimes et lien vers le véhicule.
- [x] Fournisseurs : création et consultation des fiches.
- [x] Clients : création et consultation des fiches.
- [x] Catalogue : création et consultation des références de pièces.
- [x] Stock : création d'exemplaires physiques distincts, provenance véhicule, état, prix, emplacement et mouvement d'entrée.
- [x] Épaves/démontage : dossier lié au véhicule, opérations datées, transitions de statut et historique.
- [x] Commandes clients : création d'une commande avec description/prix figés et réservation transactionnelle d'un exemplaire physique ; la même unité ne peut pas être réservée deux fois.
- [x] Paiements : encaissements partiels ou complets, contrôle du solde restant et calcul distinct du total commandé et encaissé.
- [x] Fournisseurs : commande fournisseur avec ligne de produit, réceptions partielles, création d'une unité physique par exemplaire reçu et provenance conservée via la ligne fournisseur.
- [x] Livraison au comptoir après encaissement complet, sortie du stock et historique de livraison.
- [x] Retours : motif, état au retour, décision de remise en stock ou rebut et remboursement contrôlé par rapport aux encaissements.
- [x] Médias : import de photos depuis la photothèque et de documents image/PDF vers le stockage local, empreinte SHA-256 et liens SQLite aux véhicules et unités de stock.
- [x] Tableau de bord et statistiques de base calculés depuis SQLite : véhicules, stock disponible, commandes, épaves ouvertes, encaissements, soldes, valeur de vente du stock et coût d'acquisition des véhicules.
- [x] Verrouillage facultatif de l'interface par Face ID/Touch ID avec verrouillage au retour d'arrière-plan ; le verrouillage ne chiffre pas la base SQLite.
- [x] Recherche transversale SQLite sur véhicules, références, unités de stock, clients, fournisseurs et commandes.
- [x] Compatibilités catalogue par marque, modèle, génération, plage d'années et variante moteur.
- [x] Génération d'un QR code par exemplaire physique contenant seulement son identifiant opaque.
- [x] Journal local des créations et opérations importantes de ces flux.

## À développer avant la V1 complète

- [ ] Modification, archivage et historique détaillé des véhicules.
- [ ] Import en masse et recherche inverse des compatibilités par véhicule.
- [ ] Commandes fournisseurs multi-lignes, annulation et rapprochement des coûts de réception.
- [ ] Remises et commandes multi-lignes, remboursements et soldes clients avec historique complet.
- [ ] Expéditions avec suivi, échanges et garanties.
- [ ] Attachements de médias aux autres types d'entités, aperçu et suppression sécurisée.
- [ ] Lecture/scannage des QR codes et actions contextuelles depuis le résultat scanné.
- [ ] Statistiques détaillées par période, marge réelle, retours, catégories, fournisseurs et exports de rapports.
- [ ] Chiffrement de la base locale et gestion des clés si le niveau de sécurité du dossier l'exige.
- [x] Sauvegarde ZIP locale de la base SQLite et des médias, manifest versionné, empreintes SHA-256, contrôle des chemins, validation SQLite et restauration avec rollback en cas d'échec.
- [ ] Export JSON/CSV et reset protégé.
- [ ] Migrations versionnées et tests d'intégration/acceptation sur l'ensemble des flux.
- [ ] Compilation iOS, validation sur simulateur et appareil iPhone physique (CI macOS encore en attente).

## Règles à préserver

- SQLite est la source de vérité ; l'application doit fonctionner hors connexion.
- Les montants sont stockés en centimes entiers.
- Le catalogue décrit un type de pièce ; chaque exemplaire physique est une ligne distincte.
- Chaque unité de stock doit conserver sa provenance et son historique de mouvements.
- Les commandes, paiements et éléments comptables ne doivent pas être supprimés comme de simples données de test.
- Les sauvegardes sont exportées vers Fichiers/ordinateur ; aucun serveur ni synchronisation cloud n'est requis.
