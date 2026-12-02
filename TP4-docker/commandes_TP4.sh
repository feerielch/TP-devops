#!/usr/bin/env bash
# Commandes du TP4 – à lancer depuis la racine tp-docker/
# Usage : copie/colle bloc par bloc (les parties interactives sont marquées [INTERACTIF])
# Chaque bloc est suivi d'un "# Q.." : note ce que tu observes pour ta réponse.

############ EXERCICE 1 – partie C (nginx) ############
docker run -d --name web -p 8080:80 nginx
curl http://localhost:8080                      # page "Welcome to nginx!"
docker logs web                                  # (ou docker logs -f web, Ctrl+C)
docker exec web sh -c 'echo "<h1>Bonjour TP Docker</h1>" > /usr/share/nginx/html/index.html'
curl http://localhost:8080                      # affiche ta page
docker top web
docker stats --no-stream
docker inspect -f '{{.NetworkSettings.IPAddress}}' web         # Q7 : IP
docker inspect -f '{{json .NetworkSettings.Ports}}' web        # Q7 : ports
docker stop web && docker rm web
docker run -d --name web -p 8080:80 nginx
curl http://localhost:8080                      # Q9 : page d'origine (modif perdue)

############ EXERCICE 1 – partie D (image quiz) ############
docker build -t quiz:1.0 ex1/app
docker images
docker run quiz:1.0                              # Q10 : EOFError sans -it
docker ps -a
# [INTERACTIF] docker run -it --rm quiz:1.0
# [INTERACTIF] docker run -it --rm -e APP_ENV=prod quiz:1.0
docker rm -f web alpine1 2>/dev/null

############ EXERCICE 2 – volumes ############
docker run --name sans-volume alpine sh -c "echo 'donnée importante' > /data.txt && cat /data.txt"
docker rm sans-volume
docker run --rm alpine cat /data.txt             # Q1 : erreur, fichier absent
docker volume create mes-donnees
docker volume ls
docker volume inspect mes-donnees
docker run --rm -v mes-donnees:/data alpine sh -c "echo 'persistant' > /data/message.txt"
docker run --rm -v mes-donnees:/data alpine cat /data/message.txt   # Q2
docker run -dit --name a -v mes-donnees:/data alpine
docker run -dit --name b -v mes-donnees:/data alpine
docker exec a sh -c "echo 'écrit par a' > /data/from-a.txt"
docker exec b cat /data/from-a.txt               # Q3
docker run -d --name site -p 8081:80 -v "$(pwd)/ex2/site:/usr/share/nginx/html:ro" nginx
curl http://localhost:8081
# modifie le titre dans ex2/site/index.html puis :
curl http://localhost:8081                       # Q4 : modif visible tout de suite
docker exec site sh -c "echo test > /usr/share/nginx/html/test.txt"   # Q5 : échec (read-only)
docker run -d --name pg -e POSTGRES_PASSWORD=secret -v pgdata:/var/lib/postgresql/data postgres:16-alpine
sleep 8
docker exec pg psql -U postgres -c "CREATE TABLE etudiants (id SERIAL PRIMARY KEY, nom TEXT);"
docker exec pg psql -U postgres -c "INSERT INTO etudiants (nom) VALUES ('Amine'), ('Lina');"
docker exec pg psql -U postgres -c "SELECT * FROM etudiants;"
docker rm -f pg
docker run -d --name pg -e POSTGRES_PASSWORD=secret -v pgdata:/var/lib/postgresql/data postgres:16-alpine
sleep 8
docker exec pg psql -U postgres -c "SELECT * FROM etudiants;"          # Q7 : données conservées
docker volume inspect pgdata                                            # Q8 : Mountpoint
docker run --rm -v pgdata:/data -v "$(pwd)":/backup alpine tar czf /backup/pgdata-backup.tgz -C /data .
ls -lh pgdata-backup.tgz
docker rm -f pg site a b
docker volume rm mes-donnees pgdata

############ EXERCICE 3 – réseaux ############
docker network ls
docker network inspect bridge
docker run -dit --name c1 alpine
docker run -dit --name c2 alpine
IP=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' c2); echo $IP
docker exec c1 ping -c 2 $IP                     # OK
docker exec c1 ping -c 2 c2                      # Q2 : échec (pas de DNS)
docker rm -f c1 c2
docker network create tp-net
docker run -dit --name c1 --network tp-net alpine
docker run -dit --name c2 --network tp-net alpine
docker exec c1 ping -c 2 c2                      # Q3 : OK par le nom
docker network inspect tp-net
docker rm -f c1 c2
docker run -d --name web --network tp-net -v "$(pwd)/ex3/web:/usr/share/nginx/html:ro" nginx
docker run --rm --network tp-net alpine wget -qO- http://web           # Q4
curl --max-time 3 http://localhost:8082 || echo "inaccessible depuis l'hôte"   # Q5
docker rm -f web
docker run -d --name web --network tp-net -p 8082:80 -v "$(pwd)/ex3/web:/usr/share/nginx/html:ro" nginx
curl http://localhost:8082                       # Q6
docker network create autre-net
docker run -dit --name intrus --network autre-net alpine
docker exec intrus ping -c 2 web                 # échec
docker network connect tp-net intrus
docker exec intrus ping -c 2 web                 # OK
docker network disconnect tp-net intrus
docker exec intrus ping -c 2 web                 # échec
docker rm -f web intrus c1 c2 2>/dev/null
docker network rm tp-net autre-net

############ EXERCICE 4 – Compose + Redis ############
cd ex4
docker compose up -d --build
docker compose ps
curl http://localhost:5000/; curl http://localhost:5000/; curl http://localhost:5000/
docker compose logs web
docker compose exec redis redis-cli GET visites
docker compose down
docker compose up -d
curl http://localhost:5000/                      # Q2 : compteur conservé (4)
docker compose down -v
docker compose up -d
curl http://localhost:5000/                      # Q3 : repart à 1
docker network ls | grep ex4                     # Q4 : ex4_default
docker compose up -d --scale web=2               # Q5 : conflit sur le port 5000
docker compose down -v
cd ..

############ EXERCICE 5 – synthèse ############
cd ex5
cp -n .env.example .env
docker compose config
docker compose up -d --build
docker compose ps                                # attendre "healthy"
curl http://localhost:8080/tasks
curl -X POST -H "Content-Type: application/json" -d '{"title":"Réviser Docker"}' http://localhost:8080/tasks
curl -X PUT http://localhost:8080/tasks/1/done
curl -X DELETE http://localhost:8080/tasks/2
curl http://localhost:8080/tasks
docker compose down
docker compose up -d
sleep 8; curl http://localhost:8080/tasks        # Q3 : tâches conservées
docker compose down -v
docker compose up -d
sleep 8; curl http://localhost:8080/tasks        # Q3 : 2 tâches initiales
docker run --rm --network tp5_frontend alpine ping -c 1 api     # OK
docker run --rm --network tp5_frontend alpine ping -c 1 db      # échec
docker run --rm --network tp5_backend alpine ping -c 1 proxy    # échec
# Adminer : http://localhost:8081 (PostgreSQL, serveur: db, user/mdp/base de .env)
docker compose stop db
curl -i http://localhost:8080/tasks              # Q6 : 503
docker compose start db
sleep 8; curl http://localhost:8080/tasks
docker compose down -v
cd ..
