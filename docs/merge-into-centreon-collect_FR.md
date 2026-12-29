# Fusion de stream-connector-scripts dans centreon-collect — pour et contre

2026-12-01

La fusion permettrait de tester les stream connectors contre le broker compilé dans la même pull request. Mais les deux dépôts livrent selon des modèles de release incompatibles, et c'est ce point qui tranche.

## Contexte

|               | centreon-stream-connector-scripts                                                                                | centreon-collect                                                                |
| ------------- | ---------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------- |
| Branches      | une seule branche `develop`                                                                                      | `develop` + une branche par version de Centreon (`dev-22.04.x` à `dev-26.10.x`) |
| Releases      | par date (`centreon-stream-connectors-YYYYMMDD`), un seul paquet pour toutes les versions de Centreon supportées | une release par version majeure de Centreon                                     |
| Taille        | 440 commits                                                                                                      | 10 609 commits, 161 Mo d'historique git                                         |
| Contenu       | Lua, paquets indépendants de l'architecture                                                                      | C++ compilé avec vcpkg                                                          |
| Contributeurs | équipe intégration et communauté (`community-powered/`, forks externes)                                          | équipe C++ broker/engine                                                        |

centreon-collect héberge déjà des projets annexes avec leur propre versionnement : `lua-curl`, `gorgone` et `perl-libs`.

## Pour

1. **L'API Lua de broker et la lib évoluent ensemble.** Un changement de l'API (`broker/lua`) ou des événements BBDO pourrait être livré dans la même pull request que son adaptation dans `centreon-stream-connectors-lib`. Le fix sur les méta-services (#394) n'aurait pas eu à être coordonné entre deux dépôts.
2. **Des tests sur le vrai broker, avant la release.** Le harness Robot Framework de ce dépôt installe engine et broker depuis les dépôts de paquets, donc il teste du code déjà publié. Dans collect, il tournerait contre le broker compilé dans la même pull request, à côté de `tests/broker-engine/lua.robot`. Une régression serait détectée avant la livraison et non après.
3. **Il y a déjà des précédents.** `lua-curl`, `gorgone` et `perl-libs` sont déjà dans collect, avec leurs propres workflows et numéros de version. Les dépendances Lua (`lua-cffi`, `lua-openssl`, `lua-lsqlite3`, `lua-tz`, etc.) suivraient le modèle de `lua-curl.yml`.
4. **Moins de CI à maintenir.** `get-environment`, `docker-packaging`, `release-new`, `actionlint` et les scans de sécurité existent dans les deux dépôts. La livraison Pulp est déjà partagée.
5. **Les dépendances sont gérées à côté du broker.** On éviterait des pannes comme celle de downtime-replay, cassé parce que `lua-lsqlite3` et `lua-openssl` manquent dans le canal unstable.

## Contre

1. **Les modèles de release sont incompatibles (point bloquant).** Deux options, aucune propre :
   - backporter chaque correctif de connecteur sur les 7 branches `dev-XX.x`, avec un risque de divergence ;
   - ou garder un sous-dossier qui ne vit que sur `develop` avec ses propres releases par date, ce qui crée une exception dans le processus de collect et brouille la branche de référence.
2. **Les correctifs clients partent plus lentement.** Aujourd'hui, un fix ServiceNow ou Splunk part le jour même. Dans collect, il passerait par le gel de code et le processus de release de collect, sauf à maintenir un pipeline parallèle.
3. **La CI coûte plus cher et fait plus de bruit.** Sans filtres `paths:` stricts, une pull request Lua déclenche le build C++ et vcpkg, et inversement. La boucle de retour des contributeurs s'allonge nettement.
4. **Les contributions externes deviennent plus difficiles.** Forker et cloner 161 Mo de C++ pour corriger un script Lua décourage la communauté. Le CLA, le label « external » et le circuit de review deviennent ceux de collect.
5. **La responsabilité des reviews doit être clarifiée.** Il faut des CODEOWNERS précis, sinon les pull requests Lua attendent l'équipe C++, et inversement.
6. **La migration a un coût.**
   - conserver l'historique avec `git subtree` ou `git filter-repo` ;
   - éviter que les tags `centreon-stream-connectors-*` entrent en conflit avec l'outillage de release de collect ;
   - réécrire les workflows ;
   - vérifier les liens cassés : docs.centreon.com, et liens raw GitHub vers des `.lua` que des clients téléchargent peut-être directement (non vérifié) ;
   - décider quoi faire de `deprecated/` et `training_course/`.

## Recommandation

Garder les dépôts séparés et ajouter des tests croisés. Le principal gain réel de la fusion est de tester les connecteurs contre le broker compilé dans la même pull request. Le principal frein est un produit livré par date dans un dépôt organisé par version.

Des tests croisés apportent l'essentiel du gain :

- la CI Robot de collect récupère la lib des stream connectors et lance quelques connecteurs de référence ;
- la CI de ce dépôt teste aussi contre les paquets nightly de collect.

La fusion n'a de sens que si les stream connectors passent sous la responsabilité de l'équipe collect et adoptent son rythme de release par version.
