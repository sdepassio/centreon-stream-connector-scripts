# Spécification — robot-tests-ci

Tests fonctionnels Robot Framework des stream connectors et intégration dans la CI GitHub Actions.

- Version de la spec : v4.3
- Date : 2026-12-31
- Branche de ce document : `add-robot-tests` (fork uniquement) ; branches de code : une par lot (section 10)

## 1. Contexte

Pas de ticket Jira. Le besoin vient d'une discussion de cadrage avec l'utilisatrice, résumée dans
`docs/robot-tests-ci/brief.md`. Ses décisions sont consignées dans `docs/robot-tests-ci/STATUS.md`.

Aujourd'hui, le dépôt n'a aucun test fonctionnel des stream connectors exécutés dans un vrai centreon-broker. Les
tests existants (`tests/packaging/`, lancés par `.github/actions/test-packages`) vérifient seulement que les paquets
s'installent, que les modules Lua se chargent, et que chaque connecteur apiv2 peut être exécuté par un interpréteur
`lua` simple, hors de broker. Rien ne vérifie ce qu'un connecteur formate et envoie réellement quand broker lui
transmet de vrais événements.

Décisions prises par l'utilisatrice :

- Repartir de zéro : aucune réutilisation de travaux antérieurs d'autres branches.
- Un seul connecteur pilote : `centreon-certified/splunk/splunk-events-apiv2.lua`. Les autres connecteurs viendront
  dans des itérations suivantes.
- Vrais centreon-engine et centreon-broker, installés depuis les dépôts Centreon dans des images Docker. Pas de
  simulation de broker.
- Toutes les distributions packagées par le projet, sur les pull requests comme en exécution nightly.
- CI : à chaque pull request dans le périmètre (filtre de chemins au niveau des jobs), en nightly planifié à 02:00 UTC
  sur `develop`, et en déclenchement manuel. Un déclenchement manuel de `stream-connectors-ci.yml` lance toujours les
  jobs robot. Pas de check obligatoire au départ. Notifications GitHub par défaut uniquement.
- Observation par `send_data_test` uniquement.
- Sur les pull requests, les tests installent les paquets stream connectors construits dans la même exécution CI à
  partir du code de la PR. En nightly, ils installent les paquets publiés dans le canal `unstable` du dépôt Centreon
  `plugins`.
- Canal des dépôts Centreon : `stable` sur les pull requests ; `unstable` plus `stable` en nightly, avec le dépôt
  d'origine de chaque paquet consigné dans les résultats.
- La modification de `stream-connectors-ci.yml` et `stream-connectors.yml` est acceptée, ainsi que le surcoût de
  packaging sur les pull requests du périmètre robot.
- Images construites dans chaque job avec un cache de couches Docker, sauf en nightly (sans cache).
- En local, la source par défaut du code testé est le checkout du dépôt.
- Le développement est livré en sept lots (section 10), chacun développé, relu, validé et commité séparément.
- Le travail se fait uniquement sur le fork `sdepassio/centreon-stream-connector-scripts`. Rien n'est poussé sur le
  dépôt officiel Centreon et aucune pull request n'y est ouverte. Le livrable est l'ensemble des branches de lots
  `robot-tests/lot-<n>` sur le fork (section 10). Une éventuelle intégration dans le dépôt Centreon est hors de ce
  travail (section 3).
- Les vérifications CI se font en local ou sur le fork. GitHub Actions est activé sur le fork pour LOT-6 uniquement :
  déclenchements manuels de `stream-connectors-ci.yml` sur la branche de LOT-6, et deux pull requests ouvertes sur le
  fork lui-même, basées sur la branche de LOT-6 et fermées sans fusion (section 10). Rien n'est poussé sur le
  `develop` du fork. Les vérifications qui demandent le dépôt Centreon (secrets de packaging, branche par défaut) sont
  hors de ce travail (section 3).
- Chaque lot est développé et commité sur sa propre branche, créée depuis la branche du lot précédent (section 10).
  Les documents de travail (`docs/robot-tests-ci/`, `.claude/`) restent sur la branche `add-robot-tests` du fork ; les
  branches de lots ne contiennent ni `.claude/` ni `docs/robot-tests-ci/`.

Comment les paquets sont construits et partagés aujourd'hui (faits tirés du dépôt, utilisés par cette spec) :

- `stream-connectors-ci.yml` s'exécute sur chaque PR. Son job `detect-changes` (`dorny/paths-filter`) décide quels jobs
  s'exécutent, et son job `ci-status` (`if: always()`) agrège le résultat ; le workflow n'a donc pas de `on.paths`.
- `stream-connectors-lib.yml` (réutilisable) construit le paquet de la bibliothèque. Il est sauvegardé dans le cache
  GitHub Actions sous la clé `<sha>-<run_id>-<package_extension>-<distrib>`.
- `stream-connectors.yml` (réutilisable) construit un paquet par répertoire de connecteur listé dans la sortie
  `connectors` de son job `detect-changes`, sauvegardé sous la clé
  `<sha>-<run_id>-<package_extension>-<connector_path>-<distrib>` (`connector_path` = `splunk` pour le paquet du pilote
  `centreon-stream-connector-splunk`). Ses jobs `test-packages` les restaurent avec `actions/cache/restore` et
  `path: ./*.<package_extension>`. Quand son entrée `use_local_lib` vaut true, ils restaurent aussi la bibliothèque de
  l'exécution au lieu d'utiliser celle publiée.
- Les artefacts ne sont envoyés que si la PR porte le label `upload-artifacts` ; le cache est donc le mécanisme de
  partage.
- Les clés contiennent `github.run_id`. Un job qui restaure ces paquets doit donc faire partie de l'exécution de
  `stream-connectors-ci.yml`.
- Les pushs sur `develop` livrent les paquets modifiés dans le canal `unstable` du dépôt Centreon `plugins`. Sur les
  pull requests, rien n'est livré. Sur `workflow_dispatch`, les connecteurs listés dans `delivered_connectors` sont
  livrés quand `stream-connectors` réussit, et la bibliothèque quand `build_lib` est coché et qu'elle a changé (ou que
  `deliver_lib` est coché).

## 2. Objectif

Fournir un harness Robot Framework qui exécute un vrai centreon-engine et un vrai centreon-broker dans Docker, injecte
des événements et vérifie les payloads formatés par le connecteur pilote `splunk-events-apiv2`. Le harness s'exécute
en local et dans GitHub Actions sur chaque distribution packagée, teste les paquets construits depuis la PR sur les
pull requests et les paquets publiés chaque nuit, et permet d'ajouter d'autres connecteurs plus tard.

## 3. Périmètre / Hors périmètre

### Périmètre

- Un harness Robot Framework sous `tests/robot/` : images Docker (une par distribution), configuration de test
  d'engine et de broker, mots-clés partagés, et un script point d'entrée unique avec trois sources pour le code testé
  (paquets construits, paquets publiés, checkout du dépôt).
- Une suite de tests fonctionnels pour le pilote `splunk-events-apiv2.lua`. Elle couvre les événements acceptés par le
  pilote avec ses paramètres par défaut (`accepted_categories=neb`, `accepted_elements=host_status,service_status`), les
  filtres par défaut qui s'y appliquent (`hard_only`, `acknowledged`, `in_downtime`, dédoublonnage des statuts de
  service), et le cas du paramètre obligatoire manquant.
- Un nouveau workflow réutilisable `.github/workflows/robot-tests.yml`, également déclenché par un planning nightly et
  manuellement.
- Des modifications limitées de `stream-connectors-ci.yml` et `stream-connectors.yml`, pour que sur les pull requests
  les jobs robot s'exécutent dans la même exécution que les jobs de packaging, derrière un filtre de chemins au niveau
  des jobs et un job de statut dédié.
- La documentation du harness en anglais et en français (deux fichiers séparés).

### Hors périmètre

- Tout connecteur autre que le pilote, y compris `splunk-metrics-apiv2.lua` et tous les connecteurs apiv1.
- Toute modification du code des connecteurs, de la bibliothèque partagée `modules/centreon-stream-connectors-lib/`
  ou du packaging (`packaging/`).
- Toute modification de `.github/` autre que le nouveau workflow et les modifications listées dans REQ-29 et REQ-30.
- Faire des tests robot un check obligatoire.
- L'envoi vers une vraie instance Splunk, ou vers tout service hors du conteneur de test.
- Le test du chemin d'envoi HTTP/cURL du connecteur (en-têtes de requête, gestion du code retour HTTP, proxy,
  réessais), et un récepteur HTTP local. Cela pourra venir dans une itération ultérieure.
- Les événements d'acquittement et de downtime comme payloads : le pilote ne les accepte pas par défaut et n'a pas de
  fonction de formatage pour eux.
- Les fonctionnalités optionnelles : gabarits `format_file`, code personnalisé, triggers, macros, filtres de groupes
  d'hôtes/services, métriques, BAM.
- Le dédoublonnage des statuts d'hôte (`enable_host_status_dedup`) comme comportement testé.
- BBDO 2 (seule la version de BBDO utilisée par défaut par le broker installé est testée).
- Centreon Web, une base de données (MariaDB) et les sorties SQL/storage de broker.
- Les images arm64 (les dépôts RPM Centreon utilisés par le projet sont en x86_64).
- L'exécution des tests robot sur les pushs vers `develop` ou `master` et sur les tags de release (le nightly couvre
  `develop`).
- Un scan de dépendances dans `robot-tests.yml` (les modifications de dépendances Python arrivent par des PR, déjà
  scannées par `stream-connectors-ci.yml`).
- Des canaux de notification supplémentaires pour les échecs du nightly.
- Les modifications du `README.md` racine ou de `CONTRIBUTE.md`.
- Tout push ou toute pull request vers le dépôt officiel Centreon, et l'intégration des branches de lots dans ce
  dépôt.
- Les vérifications qui ne peuvent tourner que sur le dépôt Centreon (secrets de packaging, branche par défaut), à
  faire si et quand le code est intégré dans Centreon : l'exécution complète d'AC-15 (première pull request dans le
  périmètre robot), la partie d'AC-16 qui suit les jobs de packaging (déclenchement manuel), AC-18 (push dans
  `develop`), le cache de couches de REQ-26b, l'exécution réelle de LOT-5 (premier nightly de `robot-tests.yml`,
  AC-19) et l'observation d'une livraison inchangée (REQ-31). Elles restent dans cette spécification comme les
  vérifications à faire à ce moment-là ; dans ce travail, elles ne sont couvertes que par la revue et par les
  vérifications sur le fork (sections 8 à 10).

## 4. Exigences

### Harness et environnement

- **REQ-1** Tous les fichiers du harness (suites, mots-clés, configuration engine/broker, Dockerfiles, script point
  d'entrée, dépendances Python, documentation, et un `tests/robot/.gitignore` pour le répertoire de résultats) doivent
  se trouver sous `tests/robot/`. En dehors, seuls le nouveau workflow (REQ-25a, REQ-25b) et les modifications de
  REQ-29 et REQ-30 sont autorisés.
- **REQ-2a** Le harness doit fournir une définition d'image Docker pour el9, construite à partir de la même image de
  base que le job `test-packages` existant (`almalinux:9`, tirée de Docker Hub), pour la plateforme `linux/amd64`.
- **REQ-2b** Le harness doit fournir une définition d'image Docker pour chaque autre distribution packagée par le
  projet : el8, el10, bookworm et trixie, construites à partir des mêmes images de base que les jobs `test-packages`
  existants (`almalinux:8`, `almalinux:10`, `debian:bookworm`, `debian:trixie`, tirées de Docker Hub), pour la
  plateforme `linux/amd64`. Avec REQ-2a, le harness a alors une définition d'image par distribution packagée.
- **REQ-3a** L'image el9 doit installer centreon-engine et centreon-broker (le module broker d'engine, `cbd` et la
  sortie Lua) depuis le dépôt Centreon `standard`, à la version de Centreon indiquée pour el9 en section 6, avec le
  canal `stable`. Les paquets doivent être installés depuis les mêmes dépôts que `test-packages` (Centreon `standard`
  et `plugins`, plus EPEL et crb), limités aux canaux sélectionnés. Avec la source `checkout`, l'image doit aussi
  installer explicitement les dépendances Lua d'exécution déclarées dans
  `packaging/connectors-lib/centreon-stream-connectors-lib.yaml` et `packaging/connectors/splunk.json`.
- **REQ-3b** Les images el8, el10, bookworm et trixie doivent installer les mêmes paquets que l'image el9 (REQ-3a), à
  la version de Centreon indiquée pour leur distribution en section 6, depuis les mêmes dépôts que `test-packages` pour
  cette distribution (Centreon `standard` et `plugins`, plus EPEL et powertools/crb sur el, Debian sur deb), limités aux
  canaux sélectionnés, avec les mêmes dépendances Lua d'exécution explicites pour la source `checkout`.
- **REQ-3c** Chaque image doit prendre en charge les canaux de la section 6 : `stable`, ou `unstable`, qui active
  `unstable` plus `stable`. Avec les sources packages et repository (REQ-5b), le gestionnaire de paquets résout les
  dépendances Lua d'exécution.
- **REQ-4a** L'image el9 doit contenir Robot Framework, à une version figée dans un fichier de dépendances sous
  `tests/robot/`, installé dans un environnement virtuel Python dans l'image. Robot Framework doit s'exécuter dans le
  conteneur de test, à côté d'engine et de broker.
- **REQ-4b** Les images el8, el10, bookworm et trixie doivent contenir Robot Framework depuis le même fichier de
  dépendances, installé et exécuté de la même façon que dans l'image el9 (REQ-4a).
- **REQ-5a** Le harness doit prendre en charge la source **checkout** : la bibliothèque et le connecteur du checkout du
  dépôt, montés en lecture seule à l'exécution aux chemins utilisés par broker
  (`/usr/share/lua/<version lua>/centreon-stream-connectors-lib/` et `/usr/share/centreon-broker/lua/`). La version de
  Lua doit être déterminée à partir de la bibliothèque `liblua` à laquelle le module Lua de broker est lié, et le
  harness doit s'arrêter avec un message clair s'il ne la trouve pas. Aucun paquet stream connectors n'est installé.
  C'est la source par défaut en local, et la CI ne doit pas l'utiliser. Le ou les fichiers de connecteur à monter
  doivent venir des données de la suite (le chemin du connecteur donné dans les définitions de sorties Lua de la
  suite), jamais d'un chemin écrit dans le script point d'entrée.
- **REQ-5c** Avec la source `checkout`, le script point d'entrée ne doit accepter, comme chemin de connecteur lu dans
  les données de la suite (REQ-5a), qu'un chemin de la forme `centreon-certified/<dossier>/<fichier>.lua` sans
  composant `..`. Il doit refuser un chemin dont le fichier, le dossier ou le dossier `centreon-certified` lui-même est
  un lien symbolique. Sur un chemin refusé, il doit s'arrêter avec un message clair avant de démarrer le conteneur de
  test. Le script doit fournir un auto-test de ces cas qui s'exécute sans construire d'image.
- **REQ-5b** Le harness doit aussi prendre en charge deux autres sources pour le code testé, la source étant choisie au
  lancement du harness :
  - **packages** : des fichiers de paquets `centreon-stream-connectors-lib` et `centreon-stream-connector-splunk`
    (`.rpm` ou `.deb`) fournis dans un répertoire local, un sous-répertoire par distribution. Ils doivent être
    installés ensemble depuis ces fichiers, jamais remplacés par une version d'un dépôt. C'est la source des pull
    requests en CI ;
  - **repository** : les deux mêmes paquets installés depuis le canal `unstable` du dépôt Centreon `plugins`, épinglés
    sur ce canal (par exemple `dnf --repo` / `apt -t`) même quand `stable` est aussi activé. C'est la source du
    nightly.

  Avec ces deux sources, les paquets stream connectors doivent être installés dans la dernière couche de l'image, après
  engine, broker et les dépendances.

- **REQ-6** Engine et broker doivent s'exécuter comme de simples processus dans le conteneur (sans systemd), avec une
  configuration statique minimale versionnée sous `tests/robot/` :
  - engine : des hôtes et services dédiés aux tests, chacun avec un identifiant d'hôte et de service explicite et
    fixe ; checks passifs acceptés, checks actifs désactivés ; `max_check_attempts=1` pour chaque hôte et service, sauf
    ceux utilisés pour les états SOFT (REQ-16, REQ-17) ; `enable_notifications=0`,
    `enable_flap_detection=0`, `enable_event_handlers=0` ; `check_reaper_interval=1` (délai plus court avant le
    traitement des résultats de check, donc une suite plus courte) ; rétention d'état désactivée ; fichier de commandes
    externes activé ;
  - module broker d'engine connecté à `cbd` par l'interface loopback ;
  - `cbd` : uniquement des sorties Lua pour les connecteurs testés, aucune sortie SQL/storage.
- **REQ-7** Chaque suite doit fournir ses propres définitions de sorties Lua (une ou plusieurs sorties, avec des
  paramètres typés) dans son répertoire. Les mots-clés partagés doivent construire la configuration de `cbd` à partir
  d'une base commune et de ces définitions, démarrer engine et broker dans le Suite Setup avec des logs vides et sans
  aucun fichier de file d'attente ou de rétention de broker laissé par une suite précédente, et les arrêter dans le
  Suite Teardown.
- **REQ-8** Le conteneur de test doit s'exécuter sans accès réseau (`docker run --network none`). L'accès réseau sert
  uniquement pendant la construction de l'image.

### Injection et observation des événements

- **REQ-9a** Les tests doivent produire les événements broker en écrivant des commandes externes dans le fichier de
  commandes d'engine, à commencer par `PROCESS_SERVICE_CHECK_RESULT`.
- **REQ-9b** Les mots-clés partagés doivent aussi injecter `PROCESS_HOST_CHECK_RESULT`, `ACKNOWLEDGE_SVC_PROBLEM` et
  `SCHEDULE_SVC_DOWNTIME` par le fichier de commandes d'engine.
- **REQ-10a** Chaque sortie du pilote doit être configurée avec `send_data_test=1` (le connecteur écrit alors chaque
  payload dans son fichier de log sous la forme d'une ligne `[send_data]: <payload>` au lieu de l'envoyer), un
  `logfile` dédié, et `log_level=2` (pour que les avertissements des filtres soient écrits). `send_data_test` et
  `log_level` doivent être déclarés avec le type `number` dans les paramètres Lua de `cbd` (la bibliothèque revient à
  la valeur par défaut pour une chaîne). Le Suite Setup doit vérifier que le log de chaque sortie contient
  `overriding parameter: send_data_test with value: 1`. `http_server_url` doit pointer vers une adresse loopback
  factice.
- **REQ-10b** Les mots-clés doivent extraire les payloads du fichier de log (lignes `[send_data]:`, REQ-10a), analyser
  chacun comme une suite d'objets JSON concaténés (le format construit par `EventQueue:build_payload`), et vérifier les
  champs analysés, jamais la chaîne brute.
- **REQ-11a** Les vérifications ne doivent pas reposer sur des attentes fixes :
  - une vérification positive doit interroger le fichier de log jusqu'à ce que le payload attendu apparaisse ou
    qu'un délai expire. Le délai doit être configurable, avec une valeur par défaut de 30 s (avec les valeurs par
    défaut, un événement peut rester plus de 5 s en file d'attente avant le flush) ;
  - un **aller-retour de contrôle sur la sortie X** est un changement d'état HARD d'un service de contrôle dédié
    (`max_check_attempts=1`), dont l'état alterne entre OK et CRITICAL à chaque utilisation et dont la sortie porte un
    jeton unique, suivi de l'attente de son payload sur la sortie X. Chaque sortie Lua a sa propre file d'attente :
    l'ordre n'est garanti qu'à l'intérieur d'une sortie. Une fois le payload de contrôle écrit sur X, tous les
    événements antérieurs sont passés par les filtres de X ;
  - une vérification négative (aucun payload attendu) sur la sortie X doit être faite après un aller-retour de
    contrôle sur X qui suit l'injection.
- **REQ-11b** Une vérification de comptage dans le log (un avertissement de filtre attendu) sur la sortie X doit être
  faite après un aller-retour de contrôle sur X qui suit l'injection (REQ-11a). Elle compare le nombre obtenu après cet
  aller-retour avec un nombre relevé après un aller-retour de contrôle sur X fait juste avant l'injection.
- **REQ-12** Le Suite Setup doit attendre un premier aller-retour de contrôle sur chaque sortie capable de produire des
  payloads avant tout cas de test. Cela prouve qu'engine a envoyé sa configuration à `cbd` (le connecteur ignore les
  événements des hôtes inconnus du cache de broker, `skip_anon_events=1`) et que le pilote est chargé.
- **REQ-13** Les cas de test ne doivent pas dépendre les uns des autres : chaque cas de test doit utiliser ses propres
  objets hôte ou service, et chaque sortie de résultat de check doit porter un jeton propre au cas de test. Les cas de
  test d'une suite s'exécutent l'un après l'autre.

### Couverture du pilote (`splunk-events-apiv2.lua`)

Sauf mention contraire, les exigences ci-dessous portent sur la **sortie principale** : paramètres de filtre par
défaut.

- **REQ-14** Un changement d'état HARD d'un service doit produire exactement un objet de payload dont `event.output`
  contient le jeton. Un second objet avec ce jeton fait échouer le test. L'enveloppe doit porter les valeurs configurées
  de `index`, `source` et `host`, `sourcetype` = `_json` (valeur par défaut du connecteur) et un `time` entier. `event`
  doit porter `event_type` = `service`, `state`, `state_type` = 1, `hostname`, `service_description` et `output`
  correspondant au résultat de check injecté.
- **REQ-15** Un changement d'état HARD d'un hôte doit produire exactement un objet de payload dont `event.output`
  contient le jeton, avec `event_type` = `host`, `state`, `state_type` = 1, `hostname` et `output` correspondant au
  résultat de check injecté, et sans `service_description`.
- **REQ-16** Un état SOFT d'un service ne doit produire aucun payload sur la sortie principale. (Avec les paramètres par
  défaut, le filtre de dédoublonnage des services s'exécute avant le filtre `hard_only` et rejette cet événement en
  premier ; cette exigence vérifie donc le comportement, pas le filtre `hard_only`.)
- **REQ-17** Le filtre `hard_only` doit être prouvé seul avec une **sortie sans dédoublonnage** : une deuxième sortie du
  pilote, configurée comme la principale mais avec `enable_service_status_dedup=0` et son propre fichier de log. Avec
  le dédoublonnage désactivé, l'événement atteint `is_valid_event_state_type`. Un état SOFT d'un service ne doit
  produire aucun payload avec son jeton sur cette sortie, et le nombre d'avertissements
  `event is not in an valid state type` avec `Current state type: 0` dans le log de cette sortie doit augmenter
  (REQ-11b, allers-retours sur la sortie sans dédoublonnage).
- **REQ-18** Un nouveau résultat de check qui conserve le même état HARD, avec une heure de check au moins 1 s après la
  première (le dédoublonnage compare des horodatages en secondes), ne doit pas produire de nouveau payload
  (`enable_service_status_dedup=1`).
- **REQ-19** Un changement d'état d'un service avec un acquittement sticky ne doit produire aucun payload
  (`acknowledged=0`), et le nombre d'avertissements `is not in an valid ack state` doit augmenter (REQ-11b).
- **REQ-20** Un changement d'état d'un service en downtime actif ne doit produire aucun payload (`in_downtime=0`), et
  le nombre d'avertissements `is not in a valid downtime state` doit augmenter (REQ-11b).
- **REQ-21** Sur une **sortie sans jeton** (une troisième sortie du pilote, configurée comme la principale mais sans
  `splunk_token`, avec son propre fichier de log), le connecteur doit écrire
  `Skipping event because a mandatory parameter is not set` et ne doit produire aucun payload. La ligne de log est
  vérifiée par interrogation répétée. L'absence de payload ne demande aucun aller-retour de contrôle : `write` retourne
  avant le formatage pour chaque événement de cette sortie, donc aucune ligne `[send_data]:` ne peut jamais être écrite.

### Extensibilité

- **REQ-22** Le cycle de vie d'engine/broker, la construction de la configuration de `cbd`, l'injection de commandes,
  l'aller-retour de contrôle, l'extraction des payloads et l'attente doivent être des mots-clés partagés, dans un
  fichier de ressources qui ne dépend pas du pilote. Les éléments propres au pilote (définitions de sorties Lua, champs
  attendus) doivent rester dans le répertoire de la suite du pilote.
- **REQ-23a** L'ajout d'un connecteur dont les dépendances sont déjà dans les images ne doit demander aucune
  modification de la structure des Dockerfiles, des mots-clés partagés ou de la logique du script point d'entrée. Avec
  la source `checkout`, la seule modification nécessaire doit être son répertoire de suite, avec ses définitions de
  sorties Lua, qui donnent le chemin de son fichier de connecteur dans le checkout (REQ-5a). Le README doit la décrire
  (REQ-32g).
- **REQ-23b** Avec les sources packages et repository (REQ-5b), la seule modification supplémentaire nécessaire pour
  ajouter un connecteur doit être son paquet dans la liste des paquets de ces sources. Le README doit la décrire
  (REQ-32d).
- **REQ-23c** En CI, les seules modifications supplémentaires nécessaires pour ajouter un connecteur doivent être, dans
  `stream-connectors-ci.yml`, ses chemins dans le filtre `robot` et son répertoire dans `extra_connectors` (REQ-29), et,
  dans `robot-tests.yml`, la restauration de son paquet par clé de cache (REQ-26b). Le README doit les décrire
  (REQ-32f).

### Exécution locale

- **REQ-24a** Un script point d'entrée unique sous `tests/robot/` doit construire l'image et exécuter les suites dans
  Docker pour une distribution. Il doit :
  - utiliser par défaut la source `checkout` (REQ-5a) et le canal `stable` ;
  - forcer la plateforme `linux/amd64` ;
  - fonctionner sous Linux et sous macOS avec Docker Desktop ;
  - écrire les résultats dans un répertoire ignoré par `tests/robot/.gitignore` : `output.xml`, `log.html`,
    `report.html` de Robot, les logs d'engine, de broker et des connecteurs, et un fichier de versions contenant la
    source, le canal et la sortie de `rpm -q`/`dpkg-query` (version et dépôt d'origine) pour centreon-engine et
    centreon-broker ;
  - ne rien modifier sur l'hôte en dehors de ce répertoire et de Docker.
- **REQ-24b** Le script point d'entrée doit aussi exécuter les suites pour toutes les distributions, et se terminer avec
  un code non nul si une distribution échoue, après avoir exécuté les autres.
- **REQ-24c** Le script point d'entrée doit :
  - accepter la source du code testé (`checkout` par défaut, `packages` avec un répertoire, `repository` ; REQ-5a,
    REQ-5b) et le canal Centreon (`stable` par défaut, ou `unstable`, qui active `unstable` plus `stable` ; REQ-3c) ;
  - ajouter au fichier de versions la sortie de `rpm -q`/`dpkg-query` (version et dépôt d'origine) pour
    `centreon-stream-connectors-lib` et `centreon-stream-connector-splunk`, et, pour la source packages, les noms des
    fichiers installés ;
  - quand la construction de l'image échoue sur un paquet manquant, échouer avec un message qui nomme le ou les paquets
    manquants, la distribution et les canaux activés.
- **REQ-24d** Le script point d'entrée doit accepter des options de construction Docker supplémentaires fournies par
  l'appelant (par exemple `--no-cache` pour forcer la reconstruction, ou un cache de couches en CI), sans chemin de
  construction séparé.

### CI

- **REQ-25a** Un nouveau workflow `.github/workflows/robot-tests.yml` doit avoir ces déclencheurs :
  - `schedule`, chaque jour à 02:00 UTC (`0 2 * * *`, exécuté par GitHub sur la branche par défaut `develop`) ;
  - `workflow_dispatch`, qui se comporte comme le nightly.

  En nightly et sur son propre déclenchement manuel, la source est `repository` et le canal est `unstable`.

- **REQ-25b** `robot-tests.yml` doit aussi avoir un déclencheur `workflow_call`, avec des entrées pour la source
  (`packages` ou `repository`) et le canal. Il est appelé par `stream-connectors-ci.yml` sur les pull requests et en
  déclenchement manuel (REQ-29).
- **REQ-26a** Le workflow doit exécuter un job par distribution (el8, el9, el10, bookworm, trixie) avec
  `fail-fast: false`, et chaque job doit appeler le script point d'entrée de REQ-24a (chemin d'exécution unique pour la
  CI et le local). En nightly et sur son déclenchement manuel, les images doivent être construites sans cache.
- **REQ-26b** Avec la source `packages`, chaque job doit restaurer depuis le cache GitHub Actions, avec
  `fail-on-cache-miss`, le paquet de la bibliothèque (clé `<sha>-<run_id>-<package_extension>-<distrib>`) et le paquet
  du pilote (clé `<sha>-<run_id>-<package_extension>-splunk-<distrib>`) construits plus tôt dans la même exécution.
  Les restaurations doivent utiliser la même version de `actions/cache/restore` et le même `path` que `test-packages`
  (`./*.<package_extension>`), sinon la version du cache diffère et la restauration échoue. Quand le workflow
  s'exécute via `workflow_call`, les images doivent être construites avec un cache de couches Docker (backend laissé à
  l'implémentation).
- **REQ-27** Chaque job doit envoyer son répertoire de résultats (REQ-24a) comme artefact dont le nom contient la
  distribution, quel que soit le résultat du job.
- **REQ-28a** Le workflow doit suivre les conventions du dépôt :
  - actions épinglées par SHA de commit, avec la version en commentaire ;
  - runner `ubuntu-26.04` ;
  - permission `contents` en lecture seule ;
  - un groupe de concurrence avec `cancel-in-progress` pour ses propres déclencheurs, tel que deux déclenchements
    manuels sur la même branche ne s'annulent pas ;
  - un passage propre des jobs existants `actionlint` et `yaml-lint`.

  En plus, chaque job de test doit définir `timeout-minutes` (60 par défaut).

- **REQ-28b** Le nom du groupe de concurrence de `robot-tests.yml` ne doit pas entrer en collision avec le groupe du
  workflow appelant lorsqu'il s'exécute via `workflow_call`.
- **REQ-29** `stream-connectors-ci.yml` doit être modifié comme suit, et uniquement comme suit :
  - `detect-changes` reçoit une sortie `robot`. Sur `pull_request`, c'est le résultat d'un nouveau filtre de chemins
    qui contient les ancres existantes `ci` et `lib_code`, `centreon-certified/splunk/**`,
    `packaging/connectors/splunk.json`, `packaging/connectors/centreon-stream-connectors.yaml`,
    `.github/scripts/render-connector-nfpm.sh`, `tests/robot/**` et `.github/workflows/robot-tests.yml`. Sur
    `workflow_dispatch`, elle vaut `true`. Sur `push` (branches et tags), elle vaut `false` ;
  - `stream-connectors-lib` s'exécute aussi quand `robot` vaut `true` ;
  - `stream-connectors` s'exécute aussi quand `robot` vaut `true`, et reçoit `extra_connectors: ["splunk"]` dans ce cas
    (REQ-30). Un échec de la construction de la bibliothèque ne doit le bloquer que lorsque `lib` vaut `true`, comme
    aujourd'hui ;
  - l'entrée `use_local_lib` passée à `stream-connectors` devient
    `needs.detect-changes.outputs.lib == 'true' && needs.stream-connectors-lib.result == 'success'`, pour qu'une
    bibliothèque construite uniquement pour les tests robot ne change jamais la bibliothèque utilisée par les jobs
    `test-packages` existants ;
  - `stream-connectors-delivery` exige en plus que `connectors` ou `lib` vaille `true` (ou `promote_connectors` pour
    les tags, comme aujourd'hui), pour qu'une exécution de `stream-connectors` forcée uniquement par `robot` ne livre
    jamais rien ;
  - un nouveau job `robot-tests` appelle `robot-tests.yml` avec la source `packages` et le canal `stable`. Il dépend de
    `detect-changes`, `stream-connectors-lib` et `stream-connectors`, et ne s'exécute que lorsque `robot` vaut `true`
    et que les deux jobs de construction ont réussi ;
  - un nouveau job `robot-status` (`if: always()`, `permissions: {}`) réussit lorsque `robot` vaut `false` ou que
    `robot-tests` a réussi. Sinon il échoue, avec un message explicite indiquant que `detect-changes` n'a pas tourné
    lorsqu'il n'a pas réussi, le message `robot tests skipped: a packaging job failed` lorsque `robot-tests` a été
    ignoré, et un message indiquant que les tests robot ont échoué dans les autres cas ;
  - `robot-tests` et `robot-status` ne doivent pas être ajoutés aux `needs` de `ci-status`.
- **REQ-30** `stream-connectors.yml` doit recevoir une entrée optionnelle `extra_connectors` (liste JSON de
  répertoires de connecteurs, `[]` par défaut). Ses connecteurs doivent être ajoutés à la sortie `connectors` de son
  job `detect-changes`, et jamais à `delivered_connectors`. Ils doivent être ajoutés après le calcul de
  `published_packages` (aujourd'hui à partir de `unique_folders`, dans l'étape `list-connectors`), pour que
  `published_packages`, utilisé par les jobs `test-packages` existants, reste exactement le même que sans l'entrée.
  La sortie `connectors` ne doit être écrite qu'une fois, après le calcul de `published_packages` et l'ajout des
  `extra_connectors`. Rien d'autre ne change dans ce workflow.
- **REQ-31** Aucun autre fichier sous `.github/` ne doit être modifié. Le comportement de livraison doit rester le même
  pour chaque déclencheur : la bibliothèque ou un connecteur construit uniquement pour les tests robot ne doit jamais
  être livré, et ne doit jamais remplacer, dans les jobs `test-packages` existants, la bibliothèque contre laquelle ils
  testent aujourd'hui.

### Documentation

La documentation du harness est écrite dans `tests/robot/README_EN.md` et `tests/robot/README_FR.md`, qui doivent
toujours avoir les mêmes sections. Chaque lot de la section 10 les complète, pour qu'elles ne décrivent que ce qui
existe.

- **REQ-32a** Les fichiers README doivent documenter :
  - les prérequis ;
  - l'exécution locale, pour une distribution, avec la source (`checkout`) et le canal (`stable`) par défaut ;
  - la lecture des résultats.
- **REQ-32b** La section sur l'injection et l'observation des événements doit aussi décrire la vérification de
  comptage (REQ-11b) et les sorties utilisées par la suite du pilote (principale, sans dédoublonnage, sans jeton).
- **REQ-32c** Les fichiers README doivent aussi documenter l'exécution locale pour toutes les distributions, et la mise
  à jour de la version de Centreon d'une distribution.
- **REQ-32d** Les fichiers README doivent aussi documenter les trois sources et le canal en exécution locale,
  l'étape « liste des paquets » de l'ajout d'un connecteur (REQ-23b), et le fait qu'en local le cache de couches
  Docker conserve les paquets `unstable` d'une construction précédente, avec l'option pour forcer la reconstruction
  (REQ-24d).
- **REQ-32e** Les fichiers README doivent aussi documenter le comportement en CI du nightly et du déclenchement manuel
  de `robot-tests.yml`, et les artefacts, qui publient les configurations et les logs des suites.
- **REQ-32f** Les fichiers README doivent aussi documenter le comportement en CI sur les pull requests (filtre de
  chemins, paquets construits dans l'exécution, job de statut et ses messages, effet sur `ci-status`, PR de forks) et
  les étapes CI de l'ajout d'un connecteur (REQ-23c).
- **REQ-32g** Les fichiers README doivent aussi documenter :
  - l'injection et l'observation des événements (aller-retour de contrôle par sortie) ;
  - l'ajout d'un connecteur, pas à pas, avec la source `checkout` (REQ-23a), y compris la forme acceptée du chemin du
    connecteur (REQ-5c) ;
  - le fait que les suites ne doivent contenir que des valeurs factices (jetons, URL, noms), car leurs configurations et
    leurs logs sont copiés dans le répertoire de résultats ;
  - le lancement de l'auto-test du script point d'entrée (REQ-5c).

## 5. Critères d'acceptation

Les noms d'objets (`robot-host-1`, `svc-hard`, …) et les valeurs de paramètres sont des exemples. L'implémentation
peut en choisir d'autres, tant que chaque cas de test utilise ses propres objets (REQ-13).

Mise en place commune à AC-2 à AC-11 : trois sorties du pilote dans le même `cbd`, chacune avec son propre fichier de
log, `send_data_test=1` et `log_level=2` (type nombre), `http_server_url=http://127.0.0.1:9/`,
`splunk_index=robot_index`, `splunk_source=robot_source`, `splunk_host=robot-central` :

- la sortie principale, avec `splunk_token=dummy-token` et tous les autres paramètres à leur valeur par défaut ;
- la sortie sans dédoublonnage, comme la principale avec en plus `enable_service_status_dedup=0` ;
- la sortie sans jeton, comme la principale sans `splunk_token`.

La sortie principale arrive avec LOT-1a ; les sorties sans dédoublonnage et sans jeton arrivent avec LOT-2 (section 10).

« Après un aller-retour de contrôle » signifie un aller-retour de contrôle (REQ-11a) sur la sortie vérifiée, la sortie
principale sauf mention contraire.

- **AC-1a** (REQ-2a, REQ-3a, REQ-4a, REQ-5a, REQ-6, REQ-7, REQ-10a, REQ-24a)
  Étant donné une machine avec Docker,
  quand `tests/robot/<point d'entrée> el9` est lancé avec la source (`checkout`) et le canal (`stable`) par défaut,
  alors l'image el9 est construite, le checkout est monté en lecture seule, `centengine` et `cbd` démarrent dans le
  conteneur, le Suite Setup trouve `overriding parameter: send_data_test with value: 1` dans le log de la sortie
  principale (pilote chargé), un cas de test de fumée de la suite du pilote réussit, le script se termine avec 0, et le
  répertoire de résultats contient `output.xml`, `log.html`, `report.html`, `centengine.log`, le
  log de broker, le log de connecteur de la sortie principale et le fichier de versions. Le fichier de versions montre
  centreon-engine et centreon-broker à la version de Centreon d'el9 de la section 6, issus du canal `stable`.
- **AC-1b** (REQ-17, REQ-21, REQ-24a)
  Étant donné la suite du pilote avec ses trois sorties,
  quand la commande d'AC-1a est lancée,
  alors le répertoire de résultats contient les trois logs de connecteur.
- **AC-1c** (REQ-12)
  Étant donné la suite du pilote à la fin de LOT-1b,
  quand la commande d'AC-1a est lancée,
  alors `log.html` montre que le Suite Setup a terminé un aller-retour de contrôle sur la sortie principale avant le
  début du premier cas de test, et l'exécution réussit.
- **AC-2** (REQ-9a, REQ-10b, REQ-11a, REQ-14)
  Étant donné le service passif `robot-host-1/svc-hard` en HARD OK,
  quand `PROCESS_SERVICE_CHECK_RESULT;robot-host-1;svc-hard;2;CRITICAL <jeton>` est écrit dans le fichier de
  commandes,
  alors dans le délai imparti le log de la sortie principale contient une ligne `[send_data]:` avec exactement un objet
  JSON dont `event.output` contient `<jeton>`, avec `index` = `robot_index`, `source` = `robot_source`, `sourcetype` =
  `_json`, `host` = `robot-central`, un `time` entier, et `event` = { `event_type`: `service`, `state`: 2,
  `state_type`: 1, `hostname`: `robot-host-1`, `service_description`: `svc-hard` }. Aucun second objet avec
  `<jeton>` n'existe après un aller-retour de contrôle.
- **AC-3** (REQ-9b, REQ-10b, REQ-15)
  Étant donné l'hôte passif `robot-host-2` en HARD UP,
  quand `PROCESS_HOST_CHECK_RESULT;robot-host-2;1;DOWN <jeton>` est écrit,
  alors dans le délai imparti exactement un objet de payload a un `event.output` contenant `<jeton>`, avec
  `event` = { `event_type`: `host`, `state`: 1, `state_type`: 1, `hostname`: `robot-host-2` } et sans clé
  `service_description`.
- **AC-4** (REQ-11a, REQ-16)
  Étant donné le service passif `robot-host-1/svc-soft` avec `max_check_attempts=3` en HARD OK,
  quand un seul `PROCESS_SERVICE_CHECK_RESULT` avec l'état 2 et `<jeton>` est écrit,
  alors après un aller-retour de contrôle aucun objet de payload de la sortie principale n'a de sortie contenant
  `<jeton>`.
- **AC-5** (REQ-11b, REQ-17)
  Étant donné `robot-host-1/svc-soft-2` (`max_check_attempts=3`, son propre identifiant de service fixe) en HARD OK, et
  le nombre `N` d'avertissements `event is not in an valid state type` avec `Current state type: 0` dans le log de la
  sortie sans dédoublonnage, relevé après un aller-retour de contrôle sur la sortie sans dédoublonnage,
  quand un seul résultat avec l'état 2 et `<jeton>` est écrit,
  alors après un aller-retour de contrôle sur la sortie sans dédoublonnage, cette sortie n'a aucun objet de payload
  dont la sortie contient `<jeton>`, son nombre de ces avertissements est supérieur à `N`, et son log contient
  `service_id: <ID de svc-soft-2> is not in a validated downtime, ack or hard/soft state`.
- **AC-6** (REQ-11a, REQ-18)
  Étant donné `robot-host-1/svc-dedup` dont le payload HARD CRITICAL (`<jeton-1>`) a été reçu sur la sortie principale,
  quand au moins 1 s plus tard un second résultat avec l'état 2 et `<jeton-2>` est écrit,
  alors après un aller-retour de contrôle il existe exactement un objet de payload de la sortie principale pour
  `svc-dedup`, et aucun n'a de sortie contenant `<jeton-2>`.
- **AC-7** (REQ-9b, REQ-11b, REQ-19)
  Étant donné `robot-host-1/svc-ack` dont le payload HARD CRITICAL a été reçu,
  quand `ACKNOWLEDGE_SVC_PROBLEM;robot-host-1;svc-ack;2;0;0;robot;<commentaire>` (sticky) est écrit, qu'un aller-retour
  de contrôle est fait et que le nombre `N` d'avertissements `is not in an valid ack state` dans le log de la sortie
  principale est relevé, puis qu'un résultat avec l'état 1 (WARNING) et `<jeton>` est écrit,
  alors après un aller-retour de contrôle aucun objet de payload n'a de sortie contenant `<jeton>`, et le nombre de ces
  avertissements est supérieur à `N`.
- **AC-8** (REQ-9b, REQ-11b, REQ-20)
  Étant donné `robot-host-1/svc-downtime` en HARD OK,
  quand un `SCHEDULE_SVC_DOWNTIME` fixe commençant maintenant et durant une heure est écrit, que le downtime est actif
  (visible dans le log d'engine), qu'un aller-retour de contrôle est fait et que le nombre `N` d'avertissements
  `is not in a valid downtime state` est relevé, puis qu'un résultat avec l'état 2 et `<jeton>` est écrit,
  alors après un aller-retour de contrôle aucun objet de payload n'a de sortie contenant `<jeton>`, et le nombre de ces
  avertissements est supérieur à `N`.
- **AC-9** (REQ-21)
  Étant donné la sortie sans jeton,
  quand l'événement d'AC-2 est injecté,
  alors dans le délai imparti le log de la sortie sans jeton contient
  `Skipping event because a mandatory parameter is not set`, et à la fin de la suite il ne contient aucune ligne
  `[send_data]:`.
- **AC-10** (REQ-8, REQ-10a)
  Étant donné une exécution complète de la suite du pilote,
  alors le conteneur de test s'exécute avec `--network none`, le log de chaque sortie contient
  `overriding parameter: send_data_test with value: 1`, et aucun log de sortie ne contient de ligne
  `HTTP POST request`.
- **AC-11** (REQ-13)
  Étant donné la suite du pilote,
  quand elle est lancée avec l'option Robot `--randomize tests`,
  alors tous les cas de test réussissent.
- **AC-12** (REQ-2b, REQ-3b, REQ-4b, REQ-24b)
  Étant donné une machine avec Docker,
  quand le script point d'entrée est lancé pour toutes les distributions,
  alors la suite s'exécute sur el8, el9, el10, bookworm et trixie. Un échec sur une distribution n'empêche pas les
  autres de s'exécuter, et le script se termine avec un code non nul si au moins une distribution a échoué.
- **AC-13** (REQ-5b, REQ-24c)
  Étant donné un répertoire local contenant, pour el9, un fichier de paquet `centreon-stream-connectors-lib` et un
  fichier de paquet `centreon-stream-connector-splunk`,
  quand le script point d'entrée est lancé pour el9 avec la source `packages` et ce répertoire,
  alors la suite réussit, ni la bibliothèque ni un connecteur du checkout n'est monté dans le conteneur (le
  répertoire `tests/robot/` est monté pour toutes les sources), et le fichier de versions liste ces deux noms de
  fichiers.
- **AC-14** (REQ-3c, REQ-5b, REQ-24c)
  Étant donné une machine avec Docker,
  quand le script point d'entrée est lancé pour el9 avec la source `repository` et le canal `unstable`,
  alors le fichier de versions montre les deux paquets stream connectors issus du canal `unstable` du dépôt `plugins`,
  et centreon-engine et centreon-broker à la version de Centreon d'el9 de la section 6, avec leur dépôt d'origine.
- **AC-15** (REQ-25b, REQ-26b, REQ-27, REQ-28b, REQ-29, REQ-30)
  Étant donné une pull request qui ne modifie que des fichiers sous `tests/robot/`,
  quand `stream-connectors-ci.yml` s'exécute,
  alors `robot` vaut `true`, les paquets de la bibliothèque et de `splunk` sont construits pour les cinq
  distributions, `delivered_connectors` de `stream-connectors` vaut `[]`, les jobs `test-packages` existants de
  `splunk` utilisent la bibliothèque publiée (pas de `lib_cache_key`), cinq jobs `robot-tests` restaurent les paquets
  depuis le cache avec les clés de REQ-26b, exécutent la suite avec le canal `stable`, et chacun envoie un artefact
  nommé d'après sa distribution, même en cas d'échec. `robot-status` rapporte le résultat. (Hors de ce travail :
  vérifié si et quand le code est intégré dans Centreon, sur sa première pull request dans le périmètre robot ; dans
  ce travail, couvert par la relecture de LOT-6 et par la pull request A sur le fork ; voir sections 3 et 9.)
- **AC-16** (REQ-29, REQ-31)
  Étant donné un déclenchement manuel de `stream-connectors-ci.yml` avec `build_lib=false`,
  quand il s'exécute,
  alors les jobs robot s'exécutent sur les paquets de la bibliothèque et de `splunk` construits dans cette exécution,
  `use_local_lib` vaut `false` (les jobs `test-packages` existants ne reçoivent pas de `lib_cache_key`),
  `stream-connectors-lib-delivery` est ignoré, et les connecteurs livrés sont les mêmes qu'avant la modification :
  avec `build_connectors=true`, ceux de `delivered_connectors` ; avec `build_connectors=false`, aucun
  (`stream-connectors-delivery` est ignoré). (Dans ce travail, les deux déclenchements sont lancés sur le fork, sur la
  branche de LOT-6, jusqu'aux jobs de packaging, qui y échouent faute de secrets ; la partie qui suit les jobs de
  packaging est hors de ce travail, à vérifier si et quand le code est intégré dans Centreon ; voir sections 3 et 10,
  LOT-6.)
- **AC-17** (REQ-29)
  Étant donné une pull request qui ne modifie qu'un fichier d'un autre connecteur (par exemple sous
  `centreon-certified/kafka/`),
  quand `stream-connectors-ci.yml` s'exécute,
  alors `robot` vaut `false`, `robot-tests` est ignoré, `robot-status` réussit, et les autres jobs s'exécutent comme
  aujourd'hui (la bibliothèque n'est pas construite, `splunk` ne fait pas partie des connecteurs construits). (Vérifié
  avec la pull request B sur le fork ; voir section 10, LOT-6.)
- **AC-18** (REQ-29, REQ-31)
  Étant donné un push sur `develop`,
  quand `stream-connectors-ci.yml` s'exécute,
  alors `robot` vaut `false`, aucun job robot ne s'exécute, et les connecteurs construits et livrés sont les mêmes
  qu'avant la modification. (Hors de ce travail : vérifié si et quand le code est intégré dans Centreon, sur un push
  dans son `develop` ; dans ce travail, couvert par le tableau de relecture de LOT-6 ; voir section 3.)
- **AC-19** (REQ-25a, REQ-26a, REQ-27, REQ-28a)
  Étant donné `robot-tests.yml` à la fin de LOT-5, vérifié en local (revue, `actionlint`, `yamllint`),
  alors il contient un déclencheur `schedule` `0 2 * * *` et un déclencheur `workflow_dispatch`, un job par
  distribution (el8, el9, el10, bookworm, trixie) avec `fail-fast: false`, et chaque job appelle le script point
  d'entrée avec la source `repository`, le canal `unstable` et l'option de construction explicite `--no-cache`
  (REQ-24d), et envoie son répertoire de résultats avec `if: always()` comme artefact dont le nom contient la
  distribution. Il suit aussi les conventions de REQ-28a : chaque action épinglée par SHA de commit avec la version en
  commentaire, runner `ubuntu-26.04`, `permissions: contents: read`, `timeout-minutes` sur chaque job de test, et un
  groupe de concurrence dont l'expression diffère pour deux déclenchements manuels sur la même branche (par exemple
  elle contient `github.run_id` sous `workflow_dispatch`), afin qu'ils ne s'annulent pas. En option, la ligne de
  commande d'un job est lancée en local. L'exécution réelle (premier nightly) est
  hors de ce travail (section 3).
- **AC-20** (REQ-14, REQ-15)
  Étant donné deux modifications locales, non commitées, de `EventQueue:format_event_service`, appliquées l'une après
  l'autre : (a) retrait du champ `output`, (b) retrait du champ `service_description`,
  quand la suite du pilote est lancée avec la source `checkout` après chaque modification,
  alors avec (a) l'exécution échoue et le message d'échec nomme `output` (l'échec vient du Suite Setup, car
  l'aller-retour de contrôle de REQ-11a utilise un service de contrôle et attend sa sortie) ; avec (b) le test d'AC-2
  lui-même échoue et son message nomme `service_description`. (Vérification ponctuelle par mutation pendant le
  développement ; chaque modification est annulée.)
- **AC-21a** (REQ-1)
  Étant donné la branche de LOT-1a, `robot-tests/lot-1a`, à la fin du lot (et, en non-régression, les branches de
  LOT-1b à LOT-4 à la fin de leur lot),
  alors `git diff --diff-filter=M --name-only develop` est vide, et chaque fichier listé par
  `git diff --name-only <branche du lot précédent>` (`develop` pour LOT-1a) est sous `tests/robot/`.
- **AC-21b** (REQ-1, REQ-28a)
  Étant donné la branche de LOT-5, `robot-tests/lot-5`, à la fin du lot,
  alors `actionlint` et `yamllint` réussissent, `git diff --diff-filter=M --name-only develop` est vide, et chaque
  fichier listé par `git diff --name-only robot-tests/lot-4` est sous `tests/robot/` ou est
  `.github/workflows/robot-tests.yml`.
- **AC-21c** (REQ-1, REQ-28a, REQ-29, REQ-30, REQ-31)
  Étant donné la branche de LOT-6, `robot-tests/lot-6`, sur le fork à la fin du lot (elle contient les commits des
  sept lots),
  alors `actionlint` et `yamllint` réussissent, `git diff --diff-filter=M --name-only develop` liste exactement
  `.github/workflows/stream-connectors-ci.yml` et `.github/workflows/stream-connectors.yml`, et
  `git diff --name-only develop` ne liste que des fichiers sous `tests/robot/` et `.github/workflows/` (aucun sous
  `.claude/`, `docs/`, `modules/`, `centreon-certified/` ou `packaging/`).
- **AC-22** (REQ-5a, REQ-22, REQ-23a)
  Étant donné un second répertoire de suite temporaire, non commité, qui réutilise les mots-clés partagés et fournit
  ses propres définitions de sorties Lua, qui désignent un fichier de connecteur du checkout autre que celui du pilote
  à un chemin accepté par REQ-5c (par exemple une copie temporaire, non commitée, du connecteur pilote à
  `centreon-certified/splunk/<autre nom>.lua`),
  quand le script point d'entrée est lancé avec la source `checkout`,
  alors cette suite est aussi exécutée, avec sa propre configuration de `cbd`, ce fichier de connecteur est monté sous
  `/usr/share/centreon-broker/lua/` et chargé par broker, sans aucune modification des Dockerfiles, du script point
  d'entrée ou des workflows.
  Pour AC-23a à AC-23g, « les fichiers README » désigne `tests/robot/README_EN.md` et `tests/robot/README_FR.md`, et
  chaque critère exige aussi que les deux fichiers aient les mêmes sections.

- **AC-23a** (REQ-32a)
  Étant donné les fichiers README à la fin de LOT-1a,
  alors les deux fichiers existent avec les sections de REQ-32a.
- **AC-23b** (REQ-32b)
  Étant donné les fichiers README à la fin de LOT-2,
  alors la section sur l'injection et l'observation décrit la vérification de comptage et les trois sorties de la suite
  du pilote.
- **AC-23c** (REQ-32c)
  Étant donné les fichiers README à la fin de LOT-3,
  alors ils décrivent comment exécuter les suites pour toutes les distributions et comment mettre à jour la version de
  Centreon d'une distribution.
- **AC-23d** (REQ-23b, REQ-32d)
  Étant donné les fichiers README à la fin de LOT-4,
  alors ils décrivent les trois sources et le canal, le cache de couches Docker qui conserve les paquets `unstable` en
  local et l'option pour forcer la reconstruction, et la section « ajout d'un connecteur » liste l'étape « liste des
  paquets ».
- **AC-23e** (REQ-32e)
  Étant donné les fichiers README à la fin de LOT-5,
  alors la section CI décrit le nightly, le déclenchement manuel de `robot-tests.yml` et les artefacts, et indique que
  les artefacts publient les configurations et les logs des suites.
- **AC-23f** (REQ-23c, REQ-32f)
  Étant donné les fichiers README à la fin de LOT-6,
  alors la section CI décrit le comportement sur les pull requests listé dans REQ-32f, et la section « ajout d'un
  connecteur » liste chaque modification CI de REQ-23c.
- **AC-23g** (REQ-23a, REQ-32g)
  Étant donné les fichiers README à la fin de LOT-1b,
  alors ils contiennent les sections de REQ-32g. Une personne qui suit la section « ajout d'un connecteur » peut
  produire la suite d'AC-22 sans lire le code du harness.
- **AC-24** (REQ-5c)
  Étant donné le script point d'entrée à la fin de LOT-1b,
  quand son auto-test est lancé (aucune image n'est construite),
  alors il accepte `centreon-certified/splunk/splunk-events-apiv2.lua` et refuse, chacun avec un message clair : un
  chemin hors de `centreon-certified/` (par exemple `modules/x.lua`), un chemin avec plus ou moins de niveaux de
  dossiers que `centreon-certified/<dossier>/<fichier>.lua`, un fichier qui ne se termine pas par `.lua`, un chemin avec
  un composant `..`, et un lien symbolique sur le fichier, sur son dossier et sur `centreon-certified` (liens créés dans
  un répertoire temporaire). L'auto-test se termine avec 0 seulement si chaque cas se comporte comme attendu.
- **AC-25** (REQ-24d)
  Étant donné l'image el9 déjà construite une fois en local,
  quand le script point d'entrée est lancé pour el9 avec l'option de construction supplémentaire `--no-cache`,
  alors le log de construction montre qu'aucune couche n'est reprise du cache, alors qu'une exécution sans l'option
  réutilise les couches en cache.

## 6. Contraintes techniques

- **Distributions et versions de Centreon** (tirées de `.github/actions/test-packages/action.yml`) :

  | Distribution | Image de base   | Format de paquet | Centreon (engine/broker) | Lua (indicatif) |
  | ------------ | --------------- | ---------------- | ------------------------ | --------------- |
  | el8          | almalinux:8     | rpm              | 25.10                    | 5.3             |
  | el9          | almalinux:9     | rpm              | 25.10                    | 5.4             |
  | el10         | almalinux:10    | rpm              | 26.10                    | 5.4             |
  | bookworm     | debian:bookworm | deb              | 25.10                    | 5.3             |
  | trixie       | debian:trixie   | deb              | 26.10                    | 5.4             |

  La colonne Lua est une hypothèse à vérifier lors de la construction des images. Avec la source checkout, la version
  de Lua est déterminée à l'exécution (REQ-5a).

- **Canaux** :

  | Exécution                                                 | Code testé                                                   | Canaux activés        |
  | --------------------------------------------------------- | ------------------------------------------------------------ | --------------------- |
  | Pull request, déclenchement de `stream-connectors-ci.yml` | paquets construits dans l'exécution (cache)                  | `stable`              |
  | Nightly, déclenchement de `robot-tests.yml`               | paquets du dépôt `plugins`, épinglés sur `unstable` (REQ-5b) | `unstable` + `stable` |
  | Local par défaut                                          | checkout                                                     | `stable`              |

  `stable` est conservé en nightly comme repli pour les dépendances absentes d'`unstable`. Engine et broker viennent
  de la version disponible la plus élevée ; le fichier de versions montre leur dépôt d'origine.

- **Formats d'URL des dépôts** : les formats des dépôts Centreon diffèrent entre rpm et deb, et entre versions deb (voir
  les commentaires de `test-packages/action.yml`). Les images doivent réutiliser les mêmes formats d'URL.
- **Partage des paquets** : cache GitHub Actions, clés et `path` de REQ-26b, valables uniquement dans l'exécution de
  `stream-connectors-ci.yml` qui les a construits.
- **Secrets de packaging** : les jobs de packaging utilisent les secrets du registre interne et GPG
  (`secrets: inherit`). Les jobs robot eux-mêmes n'ont besoin d'aucun secret.
- **API des connecteurs** : apiv2 uniquement (`init`, `write`, `flush`).
- **BBDO** : la version par défaut du broker installé (BBDO 3 pour 25.10 et 26.10). La bibliothèque fait elle-même la
  correspondance de `host_status`/`service_status` vers `pb_host_status`/`pb_service_status` (`sc_params.lua`).
- **Typage des paramètres** : `check_boolean_number_option_syntax` n'accepte que les nombres 1 et 0, et `log_level`
  revient à 1 lorsqu'il n'est pas défini (REQ-10a).
- **Ordre des filtres** (`ScEvent:is_valid_service_status_event`) : statut, puis dédoublonnage des statuts de service,
  puis `is_valid_event_states` (type d'état `hard_only`, puis acquittement, puis downtime, puis flapping).
- **Dédoublonnage** : un événement de service n'est pas un doublon lorsque `last_hard_state_change` est égal à
  `last_check` ou `last_update` (secondes).
- **Flush** : avec les valeurs par défaut (`max_buffer_size=1`, `max_all_queues_age=5`), un événement seul peut rester
  en file d'attente plus de 5 secondes avant d'être écrit. Chaque sortie Lua a sa propre file d'attente et son propre
  minuteur de flush.
- **Python** : Robot Framework doit s'exécuter sur une version de Python qu'il prend en charge, sur chaque
  distribution. Sur el8, cela peut demander un Python plus récent que le `python3` par défaut (hypothèse à vérifier).
- **Bibliothèque Lua sur deb** : sur les images Debian (bookworm, trixie), le paquet broker ne déclare pas sa
  dépendance à `liblua<version>-0`, alors que son module Lua (`70-lua.so`) y est lié, et aucun autre paquet de la
  chaîne ne la tire. Le harness l'installe explicitement, pour toutes les sources. Cette dépendance manquante est hors
  du périmètre de ce travail et doit être signalée à l'équipe qui package centreon-collect.
- **Plateforme** : `linux/amd64`. Sur Apple Silicon, les images s'exécutent en émulation (plus lentement).
- **Aucun secret** n'est nécessaire aux tests (jeton factice, aucun service externe).

## 7. Zones impactées

La section 10 donne les fichiers touchés par chaque lot.

Nouveaux fichiers :

- `tests/robot/` : Dockerfiles, configuration engine/broker, fichier de ressources partagé, suite du pilote avec ses
  trois définitions de sorties Lua, script point d'entrée, fichier de dépendances, `.gitignore`, `README_EN.md`,
  `README_FR.md`.
- `.github/workflows/robot-tests.yml`.

Fichiers modifiés (**CI, pipeline partagé**, propriété de `@centreon/owners-pipelines` via CODEOWNERS) :

- `.github/workflows/stream-connectors-ci.yml` : sortie de filtre `robot`, conditions de `stream-connectors-lib`,
  `stream-connectors` et `stream-connectors-delivery`, expression de `use_local_lib`, nouveaux jobs `robot-tests` et
  `robot-status` (REQ-29).
- `.github/workflows/stream-connectors.yml` : entrée `extra_connectors` (REQ-30).

Signalés explicitement :

- **Bibliothèque partagée** (`modules/centreon-stream-connectors-lib/`) : aucune modification. Elle est testée, pas
  modifiée.
- **Packaging** (`packaging/`, Dockerfiles de packaging, `.github/scripts/render-connector-nfpm.sh`) : aucune
  modification. Les jobs de packaging existants sont réutilisés.
- **CI** : le workflow CI principal est modifié (ci-dessus). Sur les PR du périmètre, la bibliothèque et le pilote sont
  packagés et testés par `test-packages` même s'ils n'ont pas changé, et les jobs robot ajoutent du temps de runner. Le
  nightly ajoute du temps de runner chaque nuit. La livraison est inchangée (REQ-31).

## 8. Risques et régressions

- **Régression de la CI principale** (`stream-connectors-ci.yml`, `stream-connectors.yml`) : une mauvaise condition
  pourrait sauter une construction, trop construire, changer la bibliothèque utilisée par les tests existants, ou
  livrer un paquet qui ne devrait pas l'être. Atténuation : REQ-29 à REQ-31, AC-15 à AC-18, et le tableau des
  conditions des jobs par déclencheur, obligatoire dans la relecture du code de LOT-6. Dans ce travail, REQ-31 (aucun
  changement de la livraison) n'est vérifiée que par cette revue : aucune livraison n'est observable sur le fork.
  AC-15, la partie d'AC-16 qui suit les jobs de packaging, AC-18, le cache de couches de REQ-26b et l'exécution réelle
  de LOT-5 ne sont couverts que par la revue et par les vérifications sur le fork : ils ne sont exécutés réellement
  que si et quand le code est intégré dans Centreon, hors de ce travail (section 3). D'ici là, une régression de la CI
  principale que la revue et les vérifications sur le fork ne peuvent pas montrer reste possible.
- **Effet sur `ci-status`** : les jobs robot ne sont pas dans ses `needs`, mais les jobs de packaging et
  `test-packages` forcés par `robot` y sont. Une PR qui ne modifie que `tests/robot/` peut faire passer `ci-status` au
  rouge si le packaging forcé de la bibliothèque ou du pilote échoue.
- **PR de forks** : les jobs de packaging ont besoin de secrets que les PR de forks ne reçoivent pas. Sur une PR de
  fork dans le périmètre robot, le packaging échoue, `robot-tests` est ignoré et `robot-status` est rouge, avec le
  message « packaging job failed » (même échec que les jobs de packaging existants). C'est aussi le statut
  attendu des pull requests ouvertes sur le fork pour LOT-6.
- **Échecs de packaging sans rapport** : `stream-connectors` englobe les tests de chaque connecteur construit. Un échec
  de `test-packages` sur un autre connecteur fait ignorer les tests robot ; `robot-status` le dit alors explicitement
  (REQ-29).
- **Disponibilité des paquets** : une version ou un canal de Centreon peut manquer pour une distribution (26.10 pour
  el10/trixie), ou une dépendance peut manquer dans un canal. La construction de l'image échoue alors pour des raisons
  sans lien avec la PR. Le script point d'entrée nomme les paquets manquants, la distribution et les canaux activés
  (REQ-24c). En nightly, `stable`
  est activé comme repli pour les dépendances.
- **Paquets publiés en nightly** : le canal `unstable` ne contient que ce qui a été livré depuis `develop`. Un échec de
  livraison signifie que le nightly teste une version plus ancienne. Le fichier de versions le montre. Les paquets
  stream connectors sont épinglés sur `unstable`, donc une version `stable` plus élevée ne peut pas les remplacer
  silencieusement (REQ-5b).
- **File d'attente de la sortie sans jeton** : `write` retourne `false` pour chaque événement de cette sortie, donc
  broker conserve ces événements dans sa file d'attente, éventuellement dans des fichiers de rétention. Atténuation :
  état de broker propre à chaque Suite Setup (REQ-7).
- **Tests instables** : timing avec de vrais engine et broker (démarrage, cache de broker, délai de flush, files
  d'attente par sortie, horodatages dans la même seconde). Atténuation : REQ-11a à REQ-13, REQ-18, AC-11, et la
  vérification de stabilité de la section 9.
- **Comportement d'engine** : des événements de statut supplémentaires (notifications, flapping) pourraient casser
  « exactement un payload ». Atténuation : REQ-6.
- **Événements de démarrage** : engine envoie l'état initial de chaque objet au démarrage, ce qui peut produire des
  payloads. Atténuation : jetons uniques (REQ-13) et allers-retours de contrôle du Suite Setup (REQ-12).
- **Cache de couches périmé sur les PR** : une couche d'image en cache ne récupère pas un nouvel engine/broker
  `stable` tant que le cache n'est pas évincé. Le nightly construit sans cache (REQ-26a). Un backend de cache GitHub
  Actions partage le quota de cache du dépôt avec les caches de paquets.
- **Coût et durée de la CI** (hypothèse, à mesurer) : environ 5 à 10 minutes par job robot, surtout pour construire
  l'image, plus le packaging forcé de la bibliothèque et du pilote sur les PR du périmètre. Un déclenchement manuel de
  `stream-connectors-ci.yml` construit désormais toujours la bibliothèque et tous les connecteurs (`ci` vaut `true` en
  déclenchement manuel).
- **Évolutions amont** : une nouvelle version de broker ou d'engine (syntaxe des commandes externes, format de
  configuration, format des logs) peut casser le harness sans aucune modification du dépôt. Le nightly sur `unstable`
  doit permettre de les détecter tôt.
- **Chaîne d'approvisionnement** : nouvelles dépendances Python (Robot Framework), figées (REQ-4a, REQ-4b), scannées sur les PR
  par le `dependency-scan` existant de `stream-connectors-ci.yml`.

## 9. Stratégie de test

- Le livrable est lui-même une suite de tests. Aucun code Lua n'est modifié, donc aucun test unitaire busted n'est
  attendu.
- Validation du harness :
  1. exécution locale sur chaque distribution avec la source checkout (AC-1a, AC-1b, AC-1c, AC-12), et auto-test du
     script point d'entrée (AC-24) ;
  2. exécution locale avec la source packages et avec la source repository sur au moins une distribution rpm et une
     distribution deb (AC-13, AC-14), et option de construction supplémentaire (AC-25) ;
  3. vérification par mutation (AC-20) pour prouver que les vérifications détectent une vraie régression ;
  4. exécution en ordre aléatoire (AC-11) ;
  5. stabilité : trois exécutions vertes consécutives par distribution, en local ou en CI, avant d'activer les jobs
     robot sur les PR ;
  6. CI, dans ce travail : `actionlint` et `yamllint` ; vérification locale de `robot-tests.yml` (AC-19) ; pour LOT-6,
     le tableau des conditions des jobs par déclencheur dans la relecture du code, AC-21c et, sur le fork (GitHub
     Actions activé pour LOT-6 uniquement), les deux cas de déclenchement manuel d'AC-16 et les deux pull requests A
     (dans le périmètre) et B (hors périmètre, AC-17) décrites à la section 10, LOT-6 : sorties de `detect-changes`
     des deux workflows, graphe de jobs et message de `robot-status` ;
  7. CI, hors de ce travail, à faire si et quand le code est intégré dans Centreon (section 3) : AC-15 sur une
     première pull request dans le périmètre robot sur ce dépôt, la partie d'AC-16 qui suit les jobs de packaging sur
     un déclenchement manuel sur ce dépôt, AC-18 sur un push dans `develop`, le cache de couches de REQ-26b, et
     l'exécution réelle d'AC-19 au premier nightly. Dans ce travail, ces points ne sont couverts que par le point 6.
- Les tests existants (`tests/packaging/`, `test-packages`) sont inchangés et doivent continuer de réussir.
- Chaque lot de la section 10 est validé seul avec ses AC, et réexécute en non-régression les AC des lots précédents
  exécutables à ce stade.

## 10. Plan de livraison

Règles :

- Les lots sont livrés dans l'ordre LOT-1a, LOT-1b, LOT-2, LOT-3, LOT-4, LOT-5, LOT-6. Chaque lot est développé, relu,
  validé et commité avant que le suivant ne commence.
- Une branche par lot (décision de l'utilisatrice, `STATUS.md`) : chaque lot est développé et commité sur sa propre
  branche, nommée `robot-tests/lot-<n>` (`robot-tests/lot-1a`, `robot-tests/lot-1b`, `robot-tests/lot-2` à
  `robot-tests/lot-6`), créée depuis la branche du lot précédent (`robot-tests/lot-1a` depuis `develop`). La relecture
  d'un lot porte sur `git diff <branche du lot précédent>...<branche du lot>`.
- Chaque REQ et chaque AC appartient à exactement un lot : celui qui le livre, et dont la validation le vérifie. Un AC
  peut citer une REQ d'un lot précédent.
- Une REQ livrée reste en vigueur : les lots suivants ne doivent pas la casser. Chaque lot réexécute, en
  non-régression, les AC des lots précédents exécutables à ce stade.
- Taille : lignes ajoutées ou modifiées, hors fichiers README et `docs/`. Les suites Robot, mots-clés, fichiers de
  configuration, Dockerfiles, scripts et workflows comptent. Les chiffres sont des estimations ; la cible est d'environ
  300 lignes par lot.
- Chaque lot met à jour `tests/robot/README_EN.md` et `tests/robot/README_FR.md` ensemble, pour qu'ils ne décrivent que
  ce qui existe à la fin du lot.
- Seul LOT-6 modifie des fichiers qui existent sur `develop` (workflows CI partagés).
- Les branches de lots ne contiennent que le harness (`tests/robot/`), les workflows CI de REQ-1 et les fichiers README
  du harness, jamais `.claude/` ni `docs/`. Les documents de travail (`docs/robot-tests-ci/`, `.claude/`) restent sur
  la branche `add-robot-tests` du fork.
- Le livrable est l'ensemble des branches de lots sur le fork (décision de l'utilisatrice, `STATUS.md`). Rien n'est
  poussé sur le dépôt officiel Centreon et aucune pull request n'y est ouverte ; une éventuelle intégration dans
  Centreon est hors de ce travail (section 3).
- Les constats de revue du premier développement, d'un seul bloc, acceptés par l'utilisatrice font partie des
  exigences du lot qui crée le code concerné : REQ-5c (LOT-1b), `check_reaper_interval` dans REQ-6 (LOT-1a), le message
  de paquet manquant de REQ-24c (LOT-4), les points README de REQ-32d (LOT-4), REQ-32e (LOT-5) et REQ-32g (LOT-1b), la
  concurrence des déclenchements manuels de REQ-28a (LOT-5), `robot-status` dans REQ-29 et l'écriture unique de
  `connectors` dans REQ-30 (LOT-6). Ils sont comptés dans les estimations.

| Lot    | REQ                                                                                      | AC                                         | Taille estimée |
| ------ | ---------------------------------------------------------------------------------------- | ------------------------------------------ | -------------- |
| LOT-1a | REQ-1, REQ-2a, REQ-3a, REQ-4a, REQ-5a, REQ-6, REQ-7, REQ-8, REQ-10a, REQ-24a, REQ-32a    | AC-1a, AC-10, AC-21a, AC-23a               | ~330           |
| LOT-1b | REQ-5c, REQ-9a, REQ-10b, REQ-11a, REQ-12, REQ-14, REQ-22, REQ-23a, REQ-32g               | AC-1c, AC-2, AC-20, AC-22, AC-23g, AC-24   | ~250           |
| LOT-2  | REQ-9b, REQ-11b, REQ-13, REQ-15, REQ-16, REQ-17, REQ-18, REQ-19, REQ-20, REQ-21, REQ-32b | AC-1b, AC-3 à AC-9, AC-11, AC-23b          | ~300           |
| LOT-3  | REQ-2b, REQ-3b, REQ-4b, REQ-24b, REQ-32c                                                 | AC-12, AC-23c                              | ~150           |
| LOT-4  | REQ-3c, REQ-5b, REQ-23b, REQ-24c, REQ-24d, REQ-32d                                       | AC-13, AC-14, AC-23d, AC-25                | ~170           |
| LOT-5  | REQ-25a, REQ-26a, REQ-27, REQ-28a, REQ-32e                                               | AC-19, AC-21b, AC-23e                      | ~90            |
| LOT-6  | REQ-23c, REQ-25b, REQ-26b, REQ-28b, REQ-29, REQ-30, REQ-31, REQ-32f                      | AC-15, AC-16, AC-17, AC-18, AC-21c, AC-23f | ~130           |

Total : 55 REQ et 35 AC, chacun dans exactement un lot.

### LOT-1a — Environnement démarré sur el9

- **Objectif** : construire l'image el9 et démarrer en local, avec la source `checkout`, de vrais engine et broker avec
  la sortie principale du pilote, vérifiés par un cas de test de fumée. Aucun événement n'est encore injecté.
- **REQ** : REQ-1, REQ-2a, REQ-3a, REQ-4a, REQ-5a, REQ-6, REQ-7, REQ-8, REQ-10a, REQ-24a, REQ-32a.
- **AC** : AC-1a, AC-10, AC-21a, AC-23a.
- **Fichiers** (tous nouveaux, sous `tests/robot/`) : `.gitignore` ; fichier de dépendances Python ; Dockerfile el9 ;
  configuration d'engine (fichier principal et objets : l'hôte et le service d'AC-2, le service de contrôle) ;
  configuration de base de `cbd` ; fichier de ressources partagé (cycle de vie, construction de la configuration de
  `cbd`, Suite Setup et Suite Teardown) ; répertoire de la suite du pilote avec la définition de la sortie principale
  et le cas de test de fumée ; script point d'entrée ; `README_EN.md`, `README_FR.md`.
- **Dépendance** : aucune (part de `develop`).
- **Taille estimée** : environ 330 lignes, un peu au-dessus de la cible ; environ la moitié est de la configuration
  statique (Dockerfile, objets d'engine, base de `cbd`), qui se lit vite.
- **Note pour la relecture** : le script point d'entrée lit le chemin du connecteur dans les données de la suite
  (REQ-5a) ; sa validation arrive dans LOT-1b (REQ-5c) et n'est pas attendue dans ce lot.
- **README** : prérequis ; exécution d'el9 avec la source et le canal par défaut ; lecture des résultats.
- **Vérification** : en local, dans Docker.

### LOT-1b — Observation

- **Objectif** : injecter un résultat de check de service, observer le payload de la sortie principale et se
  synchroniser sur l'aller-retour de contrôle ; rendre le harness extensible et valider le chemin du connecteur lu dans
  les données de la suite.
- **REQ** : REQ-5c, REQ-9a, REQ-10b, REQ-11a, REQ-12, REQ-14, REQ-22, REQ-23a, REQ-32g.
- **AC** : AC-1c, AC-2, AC-20, AC-22, AC-23g, AC-24.
- **Fichiers** (sous `tests/robot/`) : fichier de ressources partagé et sa bibliothèque d'aide, le cas échéant
  (injection de commandes, interrogation répétée, extraction et analyse des payloads, aller-retour de contrôle, attente
  dans le Suite Setup) ; suite du pilote (cas de test d'AC-2, qui peut remplacer le cas de test de fumée) ; script point
  d'entrée (validation du chemin du connecteur et son auto-test) ; fichiers README.
- **Dépendance** : LOT-1a.
- **Taille estimée** : environ 250 lignes (mots-clés et bibliothèque d'aide ~150, cas de test d'AC-2 ~30, validation du
  chemin et auto-test ~70). REQ-5c est placée ici plutôt que dans LOT-1a pour garder les deux lots proches de la
  cible ; elle est à côté d'AC-22, qui exerce le chemin du connecteur lu dans les données de la suite. AC-20 et AC-22
  sont des vérifications ponctuelles avec des modifications temporaires non commitées et n'ajoutent aucune ligne
  commitée.
- **README** : injection et observation des événements (aller-retour de contrôle par sortie, interrogation répétée,
  vérification négative) ; ajout d'un connecteur avec la source `checkout`, y compris le chemin de connecteur accepté ;
  valeurs factices uniquement dans les suites ; lancement de l'auto-test.
- **Vérification** : en local, el9, y compris AC-20 et AC-22. Non-régression : AC-1a, AC-10, AC-21a.

### LOT-2 — Reste de la suite du pilote

- **Objectif** : compléter la suite du pilote : événement d'hôte, état SOFT, filtre `hard_only`, dédoublonnage,
  acquittement, downtime, jeton manquant, indépendance des cas de test.
- **REQ** : REQ-9b, REQ-11b, REQ-13, REQ-15, REQ-16, REQ-17, REQ-18, REQ-19, REQ-20, REQ-21, REQ-32b.
- **AC** : AC-1b, AC-3, AC-4, AC-5, AC-6, AC-7, AC-8, AC-9, AC-11, AC-23b.
- **Fichiers** (sous `tests/robot/`) : suite du pilote (cas de test d'AC-3 à AC-9) et ses définitions de sorties sans
  dédoublonnage et sans jeton ; objets d'engine (deuxième hôte, services SOFT, dédoublonnage, acquittement et
  downtime) ; fichier de ressources partagé (injection de résultat de check d'hôte, d'acquittement et de downtime,
  vérification de comptage) ; fichiers README.
- **Dépendance** : LOT-1b.
- **Taille estimée** : environ 300 lignes (sept cas de test ~150, deux définitions de sorties ~30, objets d'engine
  ~60, mots-clés ~60).
- **README** : la section sur l'injection et l'observation décrit la vérification de comptage et les trois sorties.
- **Vérification** : en local, el9, y compris une exécution avec `--randomize tests` (AC-11). Non-régression : les AC
  de LOT-1a et LOT-1b sont réexécutés avec les trois sorties (AC-10 couvre alors les trois logs de sortie).

### LOT-3 — Les quatre autres distributions

- **Objectif** : exécuter la suite complète du pilote sur el8, el10, bookworm et trixie, et sur toutes les
  distributions en une commande.
- **REQ** : REQ-2b, REQ-3b, REQ-4b, REQ-24b, REQ-32c.
- **AC** : AC-12, AC-23c.
- **Fichiers** (sous `tests/robot/`) : définitions d'images pour el8, el10, bookworm et trixie (avec l'installation
  explicite de `liblua` sur Debian et, si besoin, un Python plus récent sur el8, section 6) ; script point d'entrée
  (toutes les distributions, code de sortie, valeurs de construction par distribution) ; fichiers README.
- **Définitions d'images** : le développeur peut transformer le Dockerfile el9 en Dockerfile de famille el et ajouter
  un Dockerfile de famille deb, avec des arguments de construction (image de base, version de Centreon, format d'URL
  des dépôts), au lieu de cinq fichiers séparés. Chaque distribution garde sa propre définition d'image (REQ-2a,
  REQ-2b). L'estimation suppose les fichiers de famille ; avec cinq fichiers séparés, elle est d'environ 250 lignes.
- **Dépendance** : LOT-2 (AC-12 exécute la suite complète).
- **Taille estimée** : environ 150 lignes (modifications de la famille el ~20, Dockerfile de famille deb ~50, valeurs
  par distribution et boucle sur toutes les distributions dans le script point d'entrée ~60, Python d'el8 ~20).
- **README** : exécution des suites pour toutes les distributions ; mise à jour de la version de Centreon d'une
  distribution.
- **Vérification** : en local, sur les cinq distributions (AC-12 réexécute aussi partout les AC de LOT-1a, LOT-1b et
  LOT-2).

### LOT-4 — Sources `packages` et `repository`, canaux

- **Objectif** : tester les paquets stream connectors, depuis des fichiers locaux ou depuis le canal `unstable` du
  dépôt `plugins`, et prendre en charge le canal `unstable`, sur les cinq images ; permettre à l'appelant de passer des
  options de construction Docker supplémentaires.
- **REQ** : REQ-3c, REQ-5b, REQ-23b, REQ-24c, REQ-24d, REQ-32d.
- **AC** : AC-13, AC-14, AC-23d, AC-25.
- **Fichiers** (sous `tests/robot/`) : les définitions d'images (choix du canal, paquets stream connectors installés
  dans la dernière couche, depuis des fichiers ou épinglés sur `unstable`) ; script point d'entrée (options de source
  et de canal, répertoire de paquets, ajouts au fichier de versions, message de paquet manquant, options de
  construction Docker supplémentaires) ; fichiers README.
- **Dépendance** : LOT-3 (les sources s'appliquent aux cinq images).
- **Taille estimée** : environ 170 lignes (environ 15 lignes par Dockerfile de famille, environ 130 dans le script
  point d'entrée, environ 10 pour les options de construction supplémentaires).
- **README** : les trois sources et le canal ; le contenu du fichier de versions pour chaque source ; le cache de
  couches Docker qui conserve les paquets `unstable` en local et l'option pour forcer la reconstruction ; l'étape
  « liste des paquets » de l'ajout d'un connecteur.
- **Vérification** : en local, sur el9 (AC-13, AC-14, AC-25) et sur une distribution deb (section 9, point 2). Le
  message de paquet manquant de REQ-24c est vérifié en revue et par une exécution locale ponctuelle qui demande un
  paquet inexistant (pas d'AC).

### LOT-5 — `robot-tests.yml` seul (nightly et déclenchement manuel)

- **Objectif** : exécuter la suite chaque nuit et en déclenchement manuel, sur les cinq distributions, avec la source
  `repository` et le canal `unstable`, sans toucher aux workflows existants.
- **REQ** : REQ-25a, REQ-26a, REQ-27, REQ-28a, REQ-32e.
- **AC** : AC-19, AC-21b, AC-23e.
- **Fichiers** : nouveau `.github/workflows/robot-tests.yml` (déclencheurs `schedule` et `workflow_dispatch`, cinq
  jobs qui appellent le script point d'entrée avec `--no-cache`, envoi des artefacts, concurrence, permissions, délai
  maximal) ; fichiers README.
- **Dépendance** : LOT-4 (source `repository`, options de construction supplémentaires) et LOT-3 (cinq distributions).
- **Taille estimée** : environ 90 lignes.
- **README** : la section CI décrit le nightly, le déclenchement manuel de `robot-tests.yml` et les artefacts, qui
  publient les configurations et les logs des suites.
- **Vérification** : en local uniquement (décision de l'utilisatrice, `STATUS.md`) : revue, `actionlint`, `yamllint`,
  et éventuellement la ligne de commande d'un job lancée en local (aucun outil n'est installé sans l'accord de
  l'utilisatrice). GitHub Actions n'est pas utilisé pour LOT-5 et rien n'est poussé sur le `develop` du fork.
  L'exécution réelle (premier nightly) est hors de ce travail (section 3). La vérification de stabilité
  de la section 9 (point 5) est menée pendant ce lot, en local, avant LOT-6.

### LOT-6 — Branchement sur les pull requests

- **Objectif** : exécuter les tests robot dans l'exécution de `stream-connectors-ci.yml` sur les pull requests et en
  déclenchement manuel, sur les paquets construits dans cette exécution, sans changer ce qui est livré.
- **REQ** : REQ-23c, REQ-25b, REQ-26b, REQ-28b, REQ-29, REQ-30, REQ-31, REQ-32f.
- **AC** : AC-15, AC-16, AC-17, AC-18, AC-21c, AC-23f.
- **Fichiers** : `.github/workflows/stream-connectors-ci.yml` (REQ-29) et `.github/workflows/stream-connectors.yml`
  (REQ-30), les seuls fichiers existants modifiés par tout le plan (**CI partagée**) ;
  `.github/workflows/robot-tests.yml` (déclencheur `workflow_call` et ses entrées, restauration des paquets depuis le
  cache, cache de couches Docker, groupe de concurrence sous `workflow_call`) ; fichiers README.
- **Dépendance** : LOT-5 (`robot-tests.yml`), LOT-4 (source `packages`), et la vérification de stabilité de la
  section 9.
- **Taille estimée** : environ 130 lignes (environ 80 dans les deux workflows partagés, environ 50 dans
  `robot-tests.yml`). Les modifications de `robot-tests.yml` restent dans ce lot plutôt que dans un lot séparé : les
  clés de cache contiennent `github.run_id`, elles ne peuvent donc être testées que via une exécution de
  `stream-connectors-ci.yml`, et un lot séparé n'aurait aucun AC exécutable.
- **README** : la section CI décrit le comportement sur les pull requests (filtre de chemins, paquets construits dans
  l'exécution, job de statut et ses messages, effet sur `ci-status`, PR de forks) ; la section « ajout d'un
  connecteur » liste les étapes CI.
- **Vérification** :
  - revue et vérifications locales : `actionlint`, `yamllint`, AC-21c, et, obligatoire dans la relecture du code, un
    tableau des conditions et expressions de chaque job modifié ou nouveau (`stream-connectors-lib`, `stream-connectors`
    avec `use_local_lib` et `extra_connectors`, `stream-connectors-delivery`, `robot-tests`, `robot-status`) pour chaque
    déclencheur (`pull_request` dans le périmètre, `pull_request` hors périmètre, `push` sur une branche et sur un tag,
    `workflow_dispatch` avec et sans `build_lib` et `build_connectors`). REQ-31 n'est vérifiée que par cette revue dans
    ce travail ;
  - sur le fork `sdepassio/centreon-stream-connector-scripts`, avec GitHub Actions activé pour ce lot uniquement
    (décision de l'utilisatrice, `STATUS.md`). La branche poussée sur le fork est la branche de LOT-6,
    `robot-tests/lot-6` (la branche d'AC-21c, sans `.claude/` ni `docs/`), jamais `add-robot-tests`. Chaque push et
    chaque pull request est confirmé par l'utilisatrice au moment où il est fait. Rien n'est poussé sur le `develop` du
    fork et rien n'est fusionné. Les jobs de packaging y échouent faute de secrets, donc la livraison est ignorée
    quelles que soient les conditions : « livraison ignorée » n'est pas une observation discriminante sur le fork, et
    REQ-31 reste vérifiée par le tableau de relecture ci-dessus. Vérifications :
    - les deux déclenchements manuels d'AC-16 (`gh workflow run stream-connectors-ci.yml --ref <branche LOT-6>`, avec
      `build_lib=false`, une fois avec `build_connectors=true` et une fois avec `build_connectors=false`) : sorties de
      `detect-changes` des deux workflows (`robot` et `ci` à true, `use_local_lib` à false), graphe de jobs,
      `stream-connectors` qui s'exécute malgré l'échec du build forcé de la bibliothèque (REQ-29), et le message de
      `robot-status` `robot tests skipped: a packaging job failed` ;
    - pull request A, dans le périmètre : tête = une branche jetable créée depuis la branche de LOT-6, avec un commit
      qui ne modifie qu'un fichier sous `tests/robot/` ; base = la branche de LOT-6 poussée sur le fork (décision de
      l'utilisatrice, `STATUS.md`). Attendu : `robot` à true, `lib` à false, `connectors` avec `splunk` (via
      `extra_connectors`), `delivered_connectors` = `[]`, `published_packages` inchangé, graphe de jobs, et le message
      de `robot-status` `robot tests skipped: a packaging job failed` ;
    - pull request B, hors périmètre (AC-17) : tête = une branche jetable créée depuis la branche de LOT-6, avec un
      commit qui ne modifie qu'un fichier sous `centreon-certified/kafka/` ; base = la branche de LOT-6. Attendu :
      AC-17 (`robot` à false, `robot-tests` ignoré, `robot-status` en succès, bibliothèque non construite, `splunk`
      absent des connecteurs construits) ;
    - les deux pull requests sont fermées sans fusion, et leurs branches jetables supprimées du fork. Leur base est la
      branche de LOT-6, pas le `develop` du fork : par rapport à `develop`, le diff de toute pull request contiendrait
      aussi les modifications des lots (`tests/robot/**` et `stream-connectors.yml`, qui correspondent aux filtres
      `robot` et `ci`), et ni le cas hors périmètre ni le cas « `tests/robot/` seul » ne seraient observables ;
  - hors de ce travail, si et quand le code est intégré dans Centreon (section 3) : AC-15 (première pull request dans
    le périmètre robot sur ce dépôt), la partie d'AC-16 qui suit les jobs de packaging (déclenchement manuel sur ce
    dépôt), y compris le cache de couches de REQ-26b, visible dans le log de construction de l'image, et AC-18 (push
    dans `develop`).

## 11. Questions ouvertes

Aucune.

## 12. Historique des modifications

- **v1 — 2026-12-30** : première version, rédigée à partir de `brief.md` et des décisions de l'utilisatrice dans
  `STATUS.md`.
- **v2 — 2026-12-30** : traite le challenge de la v1 (C-1 à C-17) et les réponses de l'utilisatrice à Q-1 à Q-8, C-1
  et C-7. Ajout de REQ-5 (trois sources), REQ-26, REQ-29 et REQ-30 ; REQ-17 et AC-5 prouvent `hard_only` avec une sortie
  sans dédoublonnage ; C-1 à C-17 tous acceptés. 32 REQ, 24 AC, 7 nouvelles questions ouvertes.
- **v3 — 2026-12-30** : traite le challenge de la v2 (C-18 à C-29) et les réponses de l'utilisatrice à Q-1 à Q-7 de la
  v2 (toutes les propositions acceptées).
  - Décisions de l'utilisatrice appliquées, questions retirées (désormais listées en §1) :
    - Q-1 : `unstable` plus `stable` en nightly, dépôt d'origine consigné (REQ-3, REQ-24, §6).
    - Q-2 : paquets publiés testés en nightly = canal `unstable` de `plugins` (REQ-5).
    - Q-3 : modifications de `stream-connectors-ci.yml` et `stream-connectors.yml` acceptées (REQ-29, REQ-30).
    - Q-4 : pas de cache de couches Docker en nightly (REQ-26).
    - Q-5 : surcoût de packaging accepté ; effet sur `ci-status` indiqué (§8).
    - Q-6 : le déclenchement manuel de `stream-connectors-ci.yml` lance toujours les jobs robot (REQ-29), rendu sûr par
      C-19.
    - Q-7 : la source `checkout` reste la source locale par défaut (REQ-5).
  - Constats du challenge :
    - C-18 accepté : aller-retour de contrôle défini par sortie (REQ-11, REQ-12) ; AC-5 se synchronise sur la sortie
      sans dédoublonnage ; AC-9 interroge le log pour la ligne attendue et ne synchronise pas l'absence de payload
      (REQ-21).
    - C-19 accepté : `use_local_lib` limité à `lib == 'true'` (REQ-29, REQ-31). L'ancien AC-16 (trivialement vrai sur
      une PR) est remplacé par le cas `workflow_dispatch` / `build_lib=false`. En le vérifiant, un second effet de bord
      a été trouvé et corrigé : sur un déclenchement manuel avec `build_lib=false` et `build_connectors=false`,
      `stream-connectors` s'exécuterait désormais (forcé par `robot`) et ses `delivered_connectors` seraient livrés.
      `stream-connectors-delivery` exige maintenant aussi que `connectors` ou `lib` vaille `true`, et un échec de la
      construction forcée de la bibliothèque ne bloque `stream-connectors` que lorsque `lib` vaut `true` (REQ-29,
      AC-16). Le cas PR de l'ancien AC-16 (`tests/robot/` seul) passe dans AC-15, qui prouve désormais la construction
      forcée via `extra_connectors`.
    - C-20 accepté en partie : REQ-23 liste maintenant chaque endroit à modifier, et le README doit les décrire
      (REQ-32, AC-23). La liste JSON unique partagée est refusée pour l'instant : avec un seul connecteur, c'est une
      abstraction sans usage ; elle pourra être introduite avec le deuxième connecteur.
    - C-21 accepté : mêmes dépôts que `test-packages`, dépendances Lua explicites uniquement pour la source checkout
      (REQ-3).
    - C-22 accepté : même version de `actions/cache/restore` et même `path` que `test-packages` (REQ-26).
    - C-23 accepté : effet sur `ci-status` et comportement sur les PR de forks indiqués (§8, REQ-32).
    - C-24 accepté : message explicite de `robot-status` quand les tests robot sont ignorés (REQ-29, §8).
    - C-25 accepté : état de file d'attente/rétention de broker propre à chaque Suite Setup (REQ-7), risque nommé (§8).
    - C-26 accepté : paquets stream connectors épinglés sur `unstable` dans la source repository (REQ-5, AC-14, §6).
    - C-27 accepté : `dependency-scan` retiré de REQ-28, listé hors périmètre (§3).
    - C-28 accepté : SHA-256 retiré, fichier de versions = sortie de `rpm -q`/`dpkg-query` plus noms des fichiers
      installés (REQ-24, AC-13) ; AC-23 fusionné dans AC-1 et AC-14.
    - C-29 accepté : paquets stream connectors installés dans la dernière couche de l'image (REQ-5), backend de cache
      laissé à l'implémentation (REQ-26), risque de quota (§8).
  - Autres simplifications : typage nombre exigé uniquement pour `send_data_test` et `log_level` (REQ-10) ; faits et
    décisions regroupés en §1 ; le message « paquet manquant » passe de §8 à REQ-24. 32 REQ, 23 AC, aucune question
    ouverte.
- **v3.1 — 2026-12-30** : traite C-30, C-31 ; validée par l'utilisatrice (V1).
  - C-30 accepté : `extra_connectors` ajouté à `connectors` après le calcul de `published_packages`, pour que la liste
    publiée utilisée par `test-packages` ne change pas (REQ-30).
  - C-31 accepté : avec la source `checkout`, le fichier de connecteur à monter vient des définitions de sorties Lua de
    la suite, pas du script point d'entrée (REQ-5, REQ-23) ; AC-22 utilise maintenant un fichier de connecteur autre
    que celui du pilote, si bien qu'un chemin écrit dans le script la ferait échouer. 32 REQ, 23 AC, aucune question
    ouverte.
- **v3.2 — 2026-12-30** : intègre les quatre écarts entre le code et la spec acceptés par l'utilisatrice à la
  validation V2 (sans nouveau tour de challenge).
  - REQ-6 : `passive_host_checks_are_soft` retirée (refusée par centreon-engine 25.10 et 26.10 ; sans effet avec
    `max_check_attempts=1`).
  - AC-20 : le retrait de `output` fait échouer le Suite Setup (aller-retour de contrôle sur un service, conséquence
    de REQ-11) ; une seconde mutation, le retrait de `service_description`, fait échouer le test d'AC-2 lui-même.
  - AC-13 : reformulé en « ni la bibliothèque ni un connecteur du checkout n'est monté », puisque `tests/robot/` est
    monté pour toutes les sources.
  - §6 : note sur la dépendance `liblua` non déclarée du paquet broker sur Debian, installée explicitement par le
    harness, à signaler à l'équipe qui package centreon-collect. 32 REQ, 23 AC, aucune question ouverte.
- **v4 — 2026-12-31** : plan de livraison en six lots, décidé par l'utilisatrice le 2026-12-31 (`STATUS.md`) après que
  le premier développement, d'un seul bloc, a été jugé trop gros à relire. Aucune modification du fond de la
  spécification.
  - Nouvelle section 10 « Plan de livraison » ; « Questions ouvertes » devient la section 11 et « Historique des
    modifications » la section 12. La section 1 consigne la décision ; les sections 5, 7 et 9 renvoient à la
    section 10.
  - Les REQ et AC qui couvraient plusieurs lots sont découpés, sans changer leur contenu (ancien numéro → nouveaux
    numéros) :
    - REQ-2 → REQ-2a (el9, LOT-1), REQ-2b (el8, el10, bookworm, trixie, LOT-3) ;
    - REQ-3 → REQ-3a (el9, `stable`, LOT-1), REQ-3b (autres distributions, LOT-3), REQ-3c (canaux, dépendances avec
      les sources de paquets, LOT-4) ;
    - REQ-4 → REQ-4a (el9, LOT-1), REQ-4b (autres distributions, LOT-3) ;
    - REQ-5 → REQ-5a (`checkout`, LOT-1), REQ-5b (`packages`, `repository`, dernière couche, LOT-4) ;
    - REQ-9 → REQ-9a (`PROCESS_SERVICE_CHECK_RESULT`, LOT-1), REQ-9b (les trois autres commandes, LOT-2) ;
    - REQ-11 → REQ-11a (interrogation répétée, aller-retour de contrôle, vérification négative, LOT-1), REQ-11b
      (vérification de comptage, LOT-2) ;
    - REQ-23 → REQ-23a (aucune modification de structure, répertoire de suite, LOT-1), REQ-23b (liste des paquets,
      LOT-4), REQ-23c (modifications CI, LOT-6) ;
    - REQ-24 → REQ-24a (une distribution, valeurs par défaut, résultats, hôte intact, LOT-1), REQ-24b (toutes les
      distributions, code de sortie, LOT-3), REQ-24c (options de source et de canal, ajouts au fichier de versions,
      signalement du paquet manquant, LOT-4), REQ-24d (options de construction Docker supplémentaires, LOT-5) ;
    - REQ-25 → REQ-25a (`schedule`, `workflow_dispatch`, LOT-5), REQ-25b (`workflow_call`, LOT-6) ;
    - REQ-26 → REQ-26a (cinq jobs, script point d'entrée, sans cache en nightly, LOT-5), REQ-26b (restauration depuis
      le cache, cache de couches sous `workflow_call`, LOT-6) ;
    - REQ-28 → REQ-28a (conventions, LOT-5), REQ-28b (pas de collision avec le groupe de concurrence de l'appelant,
      LOT-6) ;
    - REQ-32 → REQ-32a à REQ-32f (contenu du README ajouté par LOT-1 à LOT-6) ;
    - AC-1 → AC-1a (exécution el9, log de la sortie principale, LOT-1), AC-1b (trois logs de connecteur, LOT-2) ;
    - AC-21 → AC-21a (LOT-1), AC-21b (LOT-5), AC-21c (l'ancien AC-21, LOT-6) ;
    - AC-23 → AC-23a à AC-23f (un par étape du README, LOT-1 à LOT-6).
  - Numéros inchangés : REQ-1, REQ-6 à REQ-8, REQ-10, REQ-12 à REQ-22, REQ-27, REQ-29 à REQ-31 ; AC-2 à AC-20, AC-22.
    Leurs renvois citent désormais les numéros découpés.
  - Traçabilité seulement : AC-2 cite aussi REQ-11a ; AC-15 cite REQ-25b, REQ-26b et REQ-28b ; AC-19 cite REQ-24d et
    REQ-27 et énonce l'envoi des artefacts déjà exigé par REQ-27, pour que REQ-27, livrée dans LOT-5, ait un AC dans ce
    lot.
  - 52 REQ, 31 AC, 3 questions ouvertes (Q-1 à Q-3).
- **v4.1 — 2026-12-31** : traite le challenge de la v4 (C-32 à C-38) et les réponses de l'utilisatrice du 2026-12-31
  (`STATUS.md`), et intègre les constats de revue du premier développement acceptés par l'utilisatrice (V2).
  - C-32 accepté (décision de l'utilisatrice) : LOT-1 découpé en LOT-1a « environnement démarré » et LOT-1b
    « observation » ; le plan compte désormais sept lots. Découpages (ancien numéro → nouveaux numéros) :
    - REQ-10 → REQ-10a (configuration des sorties, typage numérique, vérification du Suite Setup, URL loopback,
      LOT-1a), REQ-10b (extraction et analyse des payloads, LOT-1b) ;
    - AC-1a → AC-1a (environnement démarré, pilote chargé, cas de test de fumée, LOT-1a), AC-1c (aller-retour de
      contrôle du Suite Setup, LOT-1b) ;
    - REQ-32a → REQ-32a (prérequis, exécution, résultats, LOT-1a), REQ-32g (injection et observation, ajout d'un
      connecteur, LOT-1b) ;
    - AC-23a → AC-23a (sections de REQ-32a, LOT-1a), AC-23g (sections de REQ-32g, « ajout d'un connecteur »
      utilisable, LOT-1b).
    - AC-1a ne cite plus REQ-12 (désormais AC-1c) et cite REQ-10a ; AC-2 et AC-3 citent REQ-10b ; AC-10 cite REQ-10a.
  - C-33 accepté (décision de l'utilisatrice) : vérifications de LOT-6 sur le fork (sorties de `detect-changes`, graphe
    de jobs, message de `robot-status`) ; tableau des conditions par déclencheur obligatoire dans la relecture de
    LOT-6 ; le §8 dit que REQ-31 n'est vérifiée que par revue avant la fusion ; AC-15 et AC-16 vérifiés après la fusion
    par l'utilisatrice (§9 points 6 et 7, AC-15, AC-16, LOT-6). Les vérifications sur le fork demandent GitHub Actions
    sur le fork, refusé pour LOT-5 : nouvelle Q-1.
  - C-34 accepté selon la décision de l'utilisatrice : ni Actions ni push sur le `develop` du fork ; LOT-5 vérifié en
    local (revue, `actionlint`, `yamllint`, éventuellement la ligne de commande d'un job lancée en local), exécution
    réelle après la fusion par l'utilisatrice. AC-19 reformulé en vérification locale du contenu du workflow.
  - C-35 accepté, variante : REQ-24d passe de LOT-5 à LOT-4, où elle est observable en local (nouvel AC-25, forcer la
    reconstruction avec `--no-cache`) et nécessaire au point README sur le cache Docker local (REQ-32d). AC-19 ne cite
    plus REQ-24d et vérifie l'option explicite `--no-cache` dans le workflow. Le cache de couches de REQ-26b est
    vérifié après la fusion dans le log de construction (vérification de LOT-6) ; aucun AC n'est ajouté pour lui.
  - C-36 accepté : LOT-3 peut utiliser un Dockerfile par famille (el, deb) avec des arguments de construction, au choix
    du développeur ; REQ-2a et REQ-2b inchangées (une définition d'image par distribution). Moins de fichiers presque
    identiques à écrire et relire, et les modifications de canal et de source de LOT-4 sont alors faites deux fois au
    lieu de cinq. Estimations baissées : LOT-3 ~250 → ~150, LOT-4 ~200 → ~170 (REQ-24d comprise).
  - C-37 accepté : les constats de revue du premier développement acceptés deviennent des exigences du lot qui crée le
    code (nouvelle règle au §10) :
    - nouvelles REQ-5c et AC-24 (chemin de connecteur `centreon-certified/<dossier>/<fichier>.lua`, sans `..`, sans
      lien symbolique sur le fichier, son dossier ou `centreon-certified` ; auto-test sans construction d'image ; README
      dans REQ-32g), LOT-1b ;
    - REQ-6 : `check_reaper_interval=1`, LOT-1a (vérifié en relisant la configuration d'engine) ;
    - REQ-24c : le message de paquet manquant nomme les paquets, la distribution et les canaux activés, LOT-4 ;
    - REQ-32g (valeurs factices uniquement dans les suites), REQ-32d (le cache Docker local conserve les paquets
      `unstable`, option pour forcer la reconstruction), REQ-32e (les artefacts publient configurations et logs) ;
      AC-23d, AC-23e, AC-23g mis à jour ;
    - REQ-28a : deux déclenchements manuels sur la même branche ne doivent pas s'annuler (REQ-28b inchangée), LOT-5 ;
    - REQ-29 : `robot-status` avec `permissions: {}` et un message explicite quand `detect-changes` n'a pas tourné,
      LOT-6 ;
    - REQ-30 : la sortie `connectors` n'est écrite qu'une fois, après `published_packages` et `extra_connectors`,
      LOT-6.
  - C-38 accepté : AC-21a à AC-21c utilisent `git diff --diff-filter=M --name-only develop` et vérifient les fichiers
    touchés par les commits du lot. Décision de l'utilisatrice : la pull request finale ne contient ni `.claude/` ni
    `docs/robot-tests-ci/` ; les commits des lots ne touchent que le harness, la CI et les fichiers README (§1, §10,
    AC-21c).
  - Q-2 de la v4 close (décision de l'utilisatrice) : le message de paquet manquant de REQ-24c est vérifié en revue et
    par une exécution locale ponctuelle dans LOT-4 (§10). Q-1 et Q-3 de la v4 closes par C-32 et C-33.
  - 55 REQ, 35 AC, 1 question ouverte (Q-1).
- **v4.2 — 2026-12-31** : traite le challenge de la v4.1 (C-39 à C-42) et les décisions de l'utilisatrice du
  2026-12-31 sur C-39 et sur une branche par lot (`STATUS.md`).
  - C-39 accepté (décision de l'utilisatrice) : GitHub Actions activé sur le fork pour LOT-6 uniquement (§1). Les
    vérifications sur le fork ne sont plus conditionnelles : les deux déclenchements manuels d'AC-16 sur la branche de
    LOT-6, et deux pull requests ouvertes sur le fork lui-même et fermées sans fusion, A dans le périmètre et B hors
    périmètre (AC-17), dont le contenu est décrit au §10. AC-18 est vérifié après la fusion par l'utilisatrice sur le
    push de fusion dans `develop` ; AC-15 reste vérifié après la fusion par l'utilisatrice ; le tableau des conditions
    des jobs par déclencheur reste obligatoire dans la relecture de LOT-6. La livraison est ignorée sur le fork quelles
    que soient les conditions, donc REQ-31 reste vérifiée par revue. LOT-5 n'utilise pas GitHub Actions. Modifiés :
    §1, AC-16, AC-17, AC-18, §9 points 6 et 7, §10 LOT-5 et LOT-6. Q-1 close. Écart, soumis en Q-2 : les deux pull
    requests ont pour base la branche de LOT-6 plutôt que le `develop` du fork, car par rapport à `develop` le cas hors
    périmètre n'est pas observable.
  - C-40 accepté : AC-22 place la copie temporaire du connecteur à un chemin accepté par REQ-5c
    (`centreon-certified/splunk/<autre nom>.lua`).
  - C-41 accepté : AC-19 vérifie aussi les conventions de REQ-28a, dont la règle de concurrence (deux déclenchements
    manuels sur la même branche ne s'annulent pas) ; AC-19 cite désormais REQ-28a.
  - C-42 accepté, adapté à la décision d'une branche par lot : la branche poussée sur le fork pour LOT-6 est la
    branche de LOT-6 `robot-tests/lot-6` (la branche d'AC-21c, sans `.claude/` ni `docs/`), pas `add-robot-tests`
    (§10 LOT-6).
  - Décision de l'utilisatrice du 2026-12-31 (`STATUS.md`), une branche par lot : chaque lot est développé et commité
    sur sa propre branche `robot-tests/lot-<n>`, créée depuis la branche du lot précédent (`robot-tests/lot-1a`
    depuis `develop`), qui ne contient que le harness, la CI et les fichiers README ; les documents de travail restent
    sur `add-robot-tests` sur le fork et ne vont jamais sur Centreon. Modifiés : en-tête, §1, règles du §10, AC-21a à
    AC-21c (vérifiés par branche de lot, fichiers du lot listés par rapport à la branche du lot précédent), §10 LOT-6 ;
    la « branche reconstruite depuis `develop` » disparaît. Nouvelle Q-3 sur la manière de proposer les lots à
    Centreon.
  - 55 REQ, 35 AC, 2 questions ouvertes (Q-2, Q-3).
- **v4.3 — 2026-12-31** : intègre les réponses de l'utilisatrice du 2026-12-31 à Q-2 et Q-3 de la v4.2
  (`STATUS.md`). Aucun changement des exigences ni des conditions d'acceptation elles-mêmes.
  - Q-2 close : les deux pull requests sur le fork ont pour base `robot-tests/lot-6`, comme déjà rédigé au §10 LOT-6.
  - Q-3 close : aucun push ni aucune pull request vers le dépôt officiel Centreon ; le travail se fait uniquement sur
    le fork et le livrable est l'ensemble des branches de lots `robot-tests/lot-<n>` sur le fork. Une éventuelle
    intégration dans Centreon est hors périmètre. Les vérifications prévues « après la fusion, par l'utilisatrice »
    (AC-15, la partie d'AC-16 qui suit les jobs de packaging, AC-18, le cache de couches de REQ-26b, l'exécution
    réelle de LOT-5 / AC-19, l'observation de REQ-31) sont conservées, comme vérifications hors de ce travail à faire
    si et quand le code est intégré dans Centreon. Modifiés : en-tête, §1, §3 (hors périmètre), AC-15, AC-16, AC-17,
    AC-18, AC-19, AC-21c (la branche de LOT-6 sur le fork), §8 (régression de la CI principale, PR de forks), §9
    points 6 et 7, règles du §10, LOT-5 et LOT-6, §11.
  - 55 REQ, 35 AC, aucune question ouverte.
