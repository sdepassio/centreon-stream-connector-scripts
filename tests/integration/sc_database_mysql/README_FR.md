# Test d'intégration de sc_database (backend mysql)

Ce test exécute le module `sc_database` avec son backend mysql contre un vrai serveur MySQL ou MariaDB. Contrairement au test de packaging (`tests/packaging/library`), qui simule `luasql.mysql`, il vérifie le comportement du vrai driver et du vrai serveur.

## Prérequis

- Docker avec le plugin `docker compose`
- Un accès réseau pour télécharger les images `debian:bookworm` et de la base de données

Rien n'est installé sur votre ordinateur : la base de données et le test tournent dans des conteneurs, supprimés à la fin.

## Utilisation

```bash
# MariaDB 11.4, Lua 5.3 et Lua 5.4
./tests/integration/sc_database_mysql/run.sh

# un autre serveur de base de données
DB_IMAGE=mysql:8.4 ./tests/integration/sc_database_mysql/run.sh

# une seule version de Lua
LUA_VERSIONS=5.4 ./tests/integration/sc_database_mysql/run.sh
```

Le script renvoie 0 si tous les tests passent, 1 sinon.

## Ce qui est testé

- les échecs de connexion (mauvais mot de passe, serveur injoignable, base inconnue) et le trigger `open_connection` / on-fail (erreur transmise, mot de passe jamais transmis)
- la lecture des paramètres de connexion depuis les paramètres `sc_database.mysql.*`
- l'échappement : des chaînes contenant des quotes, des antislashs, une tentative d'injection SQL, des retours à la ligne, un octet NUL, des caractères unicode, ainsi que la chaîne vide, sont stockées et relues sans modification, et utilisables dans une clause `WHERE`. Les décimaux et les entiers (y compris 2^53 + 1) ne perdent pas de précision. `true` et `nil` deviennent `1` et `NULL`
- les résultats des requêtes (lignes, résultat vide, requêtes d'écriture) et les triggers de `sc_database:execute`
- une erreur de requête n'ouvre pas de nouvelle connexion, et son message d'erreur est transmis au trigger on-fail
- une connexion coupée par le serveur est rouverte, la requête est relancée, et le trigger `open_connection` / on-success configure la nouvelle session
- la fermeture de la connexion

## Fichiers

| Fichier                 | Description                                                        |
| ----------------------- | ------------------------------------------------------------------ |
| `run.sh`                | démarre les conteneurs, renvoie le résultat du test, supprime tout |
| `docker-compose.yml`    | le service de base de données et le service de test                |
| `Dockerfile`            | image de test : Debian bookworm, Lua 5.3 et 5.4, `lua-sql-mysql`   |
| `sc_database_mysql.lua` | le script de test                                                  |

La bibliothèque est lue depuis le répertoire `modules` du dépôt, monté en lecture seule dans le conteneur de test. Les identifiants écrits dans `docker-compose.yml` ne servent qu'à la base de test jetable.
