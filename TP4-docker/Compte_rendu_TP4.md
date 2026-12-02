# Compte rendu – TP N° 4 : Docker

## Exercice 1 — Docker simple et interaction

**Dockerfile (ex1/app/Dockerfile)**
```dockerfile
FROM python:3.12-slim
WORKDIR /app
COPY hello.py .
CMD ["python", "hello.py"]
```

- **Q1.** Docker (1) contacte le démon, (2) télécharge (pull) l'image `hello-world` depuis Docker Hub car elle est absente en local, (3) crée un conteneur à partir de l'image, (4) l'exécute : le programme produit le message affiché, (5) le démon renvoie la sortie au client Docker qui l'affiche dans le terminal.
- **Q2.** `-i` (interactive) garde STDIN ouvert pour pouvoir taper des commandes ; `-t` alloue un pseudo-terminal (TTY) pour un affichage correct du shell.
- **Q3.** Un conteneur vit tant que son processus principal (PID 1) tourne. Ici c'est `sh` : quand on fait `exit`, il se termine, donc le conteneur s'arrête.
- **Q4.** Oui, `/fichier-test` existe toujours : `docker start` redémarre le *même* conteneur, dont la couche d'écriture (read/write layer) est conservée tant qu'il n'est pas supprimé.
- **Q5.** Non. `docker rm` détruit le conteneur et sa couche d'écriture ; le nouveau conteneur repart de l'image, qui est immuable. Conclusion : les données écrites dans un conteneur sont éphémères.
- **Q6.** `--rm` supprime automatiquement le conteneur dès son arrêt (pas de conteneur « Exited » qui traîne dans `docker ps -a`).
- **Q7.** L'IP (typiquement `172.17.0.x`) se trouve dans `NetworkSettings.IPAddress` ; le mapping dans `NetworkSettings.Ports` : `80/tcp -> 0.0.0.0:8080` (port 80 du conteneur publié sur le 8080 de l'hôte). Commande : `docker inspect -f '{{.NetworkSettings.IPAddress}}' web`.
- **Q8.** `docker run` *crée* un nouveau conteneur à partir d'une image et le démarre ; `docker exec` exécute une commande dans un conteneur *déjà en cours d'exécution*.
- **Q9.** Non. Le conteneur a été supprimé puis recréé depuis l'image `nginx`, dont la page d'accueil est celle d'origine : la modification vivait dans la couche d'écriture du conteneur supprimé.
- **Q10.** Sans `-it`, le script appelle `input()` mais STDIN est fermé : Python lève `EOFError` et le conteneur s'arrête immédiatement (statut `Exited (1)` visible avec `docker ps -a`). Avec `-it`, le quiz est interactif.
- **Q11.** Une **image** est un modèle immuable en lecture seule (couches empilées) ; un **conteneur** est une instance en cours d'exécution (ou arrêtée) d'une image, avec une couche d'écriture propre. Analogie : classe / objet.
- Étape 16 : avec `-e APP_ENV=prod`, la ligne « Environnement » affiche `prod` (au lieu de `dev`) et le message « mode production : résultats non enregistrés » apparaît à la fin.

## Exercice 2 — Les volumes

- **Q1.** Le fichier était dans la couche d'écriture du conteneur `sans-volume`, supprimée avec lui ; le nouveau conteneur repart de l'image Alpine, sans ce fichier.
- **Q2.** Oui, `persistant` est retrouvé : les données sont dans le volume `mes-donnees`, géré par Docker et indépendant du cycle de vie des conteneurs.
- **Q3.** Exemples : un conteneur qui écrit des journaux/fichiers et un autre qui les lit ou les sauvegarde ; un conteneur d'upload (PHP/Node) et nginx qui sert les mêmes fichiers statiques ; un conteneur de sauvegarde qui lit le volume d'une base.
- **Q4.** Oui, immédiatement : le dossier hôte est monté directement dans le conteneur (même fichiers), nginx lit donc la nouvelle version à chaque requête. (Ctrl+F5 évite le cache du navigateur.)
- **Q5.** Le montage est en lecture seule (`:ro`) : toute écriture est refusée (`Read-only file system`).
- **Q6.**

| Critère | Volume nommé | Bind mount |
|---|---|---|
| Gestion | Géré par Docker (`docker volume ...`) | Géré par l'utilisateur (chemin de l'hôte) |
| Emplacement | `/var/lib/docker/volumes/<nom>/_data` | N'importe quel dossier de l'hôte (chemin absolu) |
| Cas d'usage | Données persistantes d'une appli (bases de données), portabilité | Développement (code source modifié en direct), fichiers de configuration |

- **Q7.** Oui, les lignes Amine et Lina sont toujours là : les données PostgreSQL sont dans le volume `pgdata`, qui survit à `docker rm -f pg` ; le nouveau conteneur remonte le même volume.
- **Q8.** `docker volume inspect pgdata` → champ `Mountpoint` : `/var/lib/docker/volumes/pgdata/_data` (dans la VM Docker sous Docker Desktop / WSL2).
- **Étape 12 – commande de sauvegarde :**
```bash
docker run --rm -v pgdata:/data -v "$(pwd)":/backup alpine \
  tar czf /backup/pgdata-backup.tgz -C /data .
```
(Restauration : `docker run --rm -v pgdata:/data -v "$(pwd)":/backup alpine tar xzf /backup/pgdata-backup.tgz -C /data`.)

## Exercice 3 — Les réseaux

- **Q1.** `bridge` : réseau par défaut, réseau virtuel privé sur l'hôte avec NAT (les conteneurs communiquent par IP). `host` : le conteneur partage la pile réseau de l'hôte (pas d'isolation, pas de mapping de ports). `none` : aucune interface réseau (isolation totale, seulement loopback).
- **Q2.** Le bridge par défaut n'a pas de DNS interne : la résolution de noms de conteneurs n'y est pas disponible, seulement les IP.
- **Q3.** Sur un réseau défini par l'utilisateur, Docker fournit un serveur DNS embarqué qui résout le nom (et l'alias) des conteneurs en leur IP.
- **Q4.** Le client est sur le même réseau `tp-net` que `web` et le contacte directement sur son port interne (80) ; la publication de port n'est utile que pour l'accès depuis l'extérieur du réseau Docker (l'hôte).
- **Q5.** Non : aucun port n'est publié, donc rien n'écoute sur le 8082 de l'hôte ; le conteneur n'est joignable que depuis `tp-net`.
- **Q6.** Accès par nom : communication interne conteneur ↔ conteneur dans le même réseau, port interne, via DNS Docker. Port publié : redirection hôte:port → conteneur:port, destinée aux clients externes (navigateur de l'hôte, autres machines).
- **Étape 12–13 (résultat attendu).** `intrus` (sur `autre-net`) → `ping web` échoue (`bad address 'web'`) ; après `docker network connect tp-net intrus` → le ping réussit ; après `disconnect` → échoue de nouveau.
- **Q7.** L'isolation limite la surface d'attaque et le principe du moindre privilège : par exemple la base de données n'est accessible que par l'API (réseau backend), pas par le proxy ni par Internet ; une compromission du front n'expose pas directement la base. Elle permet aussi de séparer des applications.

**Schéma de la partie E**
```
   [ autre-net ]                  [ tp-net ]
   ┌─────────┐                   ┌─────────┐
   │ intrus  │ ── ✗ (isolé) ──   │   web   │
   └─────────┘                   └─────────┘

   après "network connect tp-net intrus" :
   intrus est dans autre-net ET tp-net → ping web ✔
   après "disconnect" : intrus de nouveau isolé → ping web ✗
```

## Exercice 4 — Docker Compose

Fichiers : `ex4/app/Dockerfile`, `ex4/docker-compose.yml` (fournis dans le dossier).

- **Q1.** Pour tirer parti du cache de couches : tant que `requirements.txt` ne change pas, la couche `pip install` est réutilisée. Si on copiait tout le code d'abord, chaque modification de `app.py` invaliderait le cache et réinstallerait toutes les dépendances.
- **Q2.** Oui, le compteur est conservé : `down` supprime les conteneurs et le réseau mais pas les volumes ; Redis (avec `appendonly yes`) recharge ses données depuis `redis-data`.
- **Q3.** Non, le compteur repart à 1 : `-v` supprime aussi les volumes nommés, donc les données Redis sont perdues.
- **Q4.** Compose crée un réseau par défaut `ex4_default` auquel les deux services sont rattachés ; le DNS interne résout le nom du service `redis` (c'est ce que contient `REDIS_HOST=redis`).
- **Q5.** `--scale web=2` échoue (ou ne démarre qu'une instance utilisable) : les deux répliques essaieraient de publier le même port hôte 5000 → conflit « port is already allocated ». Solution : ne pas publier de port fixe (ou `5000-5001:5000`) et placer un reverse proxy / load balancer devant.

## Exercice 5 — Projet de synthèse

Fichiers : `ex5/app/Dockerfile`, `ex5/app/.dockerignore`, `ex5/.env`, `ex5/docker-compose.yml` (fournis).

- **Q1.** Principe de réduction de la surface d'exposition : le proxy est le seul point d'entrée, où l'on peut centraliser TLS, limitation de débit, journalisation… ; l'API n'est joignable que via lui (pas de contournement) et on évite de publier des ports inutiles.
- **Q2.** `depends_on` seul garantit uniquement l'ordre de *démarrage* des conteneurs, pas que PostgreSQL accepte déjà des connexions (initialisation en cours). Avec `condition: service_healthy`, Compose attend que le healthcheck (`pg_isready`) passe avant de lancer `api`.
- **Q3.** Les tâches survivent à `down` (le volume `pgdata` est conservé) mais pas à `down -v` (volume supprimé). Après `down -v`, la base est vide au prochain `up` : PostgreSQL ré-exécute alors `init.sql` (dossier `docker-entrypoint-initdb.d`, exécuté seulement à l'initialisation d'un volume vide), d'où le retour des deux tâches initiales.
- **Q4.** `ping api` depuis `tp5_frontend` : ✔ (api est sur frontend). `ping db` : ✘ `bad address` (db n'est que sur backend). `ping proxy` depuis `tp5_backend` : ✘ (proxy n'est que sur frontend). Les réseaux isolent le proxy de la base.
- **Q5.** Le nom de serveur est `db` (nom du service sur le réseau backend, résolu par le DNS Docker). `localhost` désigne le conteneur Adminer lui-même, où aucune base n'écoute.
- **Q6.** Pendant la panne, l'API (après ses 3 tentatives de connexion) renvoie `503 Base de données indisponible` via le proxy (JSON d'erreur) ; l'API et le proxy restent en vie. Après `docker compose start db`, la base redevient disponible et `curl` retourne de nouveau les tâches sans redémarrer l'API (les données sont conservées dans le volume).
- **Q7.** Séparer configuration et code : les secrets ne sont pas écrits dans le fichier Compose versionné et sont modifiables par environnement. Le fichier `.env` ne doit **jamais être committé** : l'ajouter au `.gitignore` et ne versionner que `.env.example` (sans vrais secrets).

### Commandes de test
```bash
cd ex5
cp .env.example .env
docker compose config
docker compose up -d --build
docker compose ps
curl http://localhost:8080/tasks
curl -X POST -H "Content-Type: application/json" -d '{"title":"Réviser Docker"}' http://localhost:8080/tasks
curl -X PUT http://localhost:8080/tasks/1/done
curl -X DELETE http://localhost:8080/tasks/2
```
