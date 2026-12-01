# API de sauvegarde distante

Cette API ne remplace pas SQLite sur l'iPhone : l'application reste **Local First**. Elle reçoit les archives ZIP complètes et les conserve dans PostgreSQL Render pour disposer d'une copie hors du téléphone.

## Routes

- `GET /health` : contrôle de disponibilité.
- `POST /api/v1/backups` : envoi multipart d'un fichier ZIP, authentification Bearer.
- `GET /api/v1/backups` : liste des 100 dernières sauvegardes.
- `GET /api/v1/backups/{id}/download` : téléchargement après vérification SHA-256.

Une archive doit contenir `manifest.json`, être un ZIP valide et ne pas contenir de chemin absolu ou de traversée de répertoire. Taille maximale : 100 Mo. Les sauvegardes sont stockées dans PostgreSQL, pas sur le système de fichiers éphémère du service.

## Configuration

Render fournit `DATABASE_URL` et génère `APP_API_TOKEN`. Les appels protégés utilisent `Authorization: Bearer <APP_API_TOKEN>`. Le jeton doit être conservé dans le Trousseau iOS et ne doit jamais être intégré en dur dans l'application.

## Déploiement

Le Blueprint racine `render.yaml` crée l'API et son PostgreSQL dans la région Frankfurt. Le service web est sur le plan gratuit (mise en veille après inactivité). PostgreSQL utilise le plus petit plan payant afin que la base n'expire pas comme les bases gratuites.

Cette API est une première brique de sauvegarde distante : le client iOS doit encore être relié à ces routes avant que les sauvegardes automatiques dans le cloud soient utilisables.
