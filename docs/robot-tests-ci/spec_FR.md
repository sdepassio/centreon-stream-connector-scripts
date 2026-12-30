# Spécification — robot-tests-ci

Tests fonctionnels Robot Framework des stream connectors et intégration dans la CI GitHub Actions.

- Version de la spec : v3
- Date : 2026-12-30
- Branche : `add-robot-tests`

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

## 4. Exigences

### Harness et environnement

- **REQ-1** Tous les fichiers du harness (suites, mots-clés, configuration engine/broker, Dockerfiles, script point
  d'entrée, dépendances Python, documentation, et un `tests/robot/.gitignore` pour le répertoire de résultats) doivent
  se trouver sous `tests/robot/`. En dehors, seuls le nouveau workflow (REQ-25) et les modifications de REQ-29 et
  REQ-30 sont autorisés.
- **REQ-2** Le harness doit fournir une définition d'image Docker par distribution packagée par le projet : el8, el9,
  el10, bookworm et trixie. Elles doivent être construites à partir des mêmes images de base que les jobs
  `test-packages` existants (`almalinux:8`, `almalinux:9`, `almalinux:10`, `debian:bookworm`, `debian:trixie`, tirées
  de Docker Hub), pour la plateforme `linux/amd64`.
- **REQ-3** Chaque image doit installer centreon-engine et centreon-broker (le module broker d'engine, `cbd` et la
  sortie Lua) depuis le dépôt Centreon `standard`, à la version de Centreon indiquée pour sa distribution en section 6,
  avec les canaux de la section 6. Les paquets doivent être installés depuis les mêmes dépôts que `test-packages`
  (Centreon `standard` et `plugins`, plus EPEL et powertools/crb sur el, Debian sur deb), limités aux canaux
  sélectionnés. Avec la source `checkout`, l'image doit aussi installer explicitement les dépendances Lua d'exécution
  déclarées dans `packaging/connectors-lib/centreon-stream-connectors-lib.yaml` et `packaging/connectors/splunk.json`.
  Avec les autres sources, le gestionnaire de paquets les résout.
- **REQ-4** Chaque image doit contenir Robot Framework, à une version figée dans un fichier de dépendances sous
  `tests/robot/`, installé dans un environnement virtuel Python dans l'image. Robot Framework doit s'exécuter dans le
  conteneur de test, à côté d'engine et de broker.
- **REQ-5** Le code testé doit provenir de l'une de trois sources, choisie au lancement du harness :
  - **packages** : des fichiers de paquets `centreon-stream-connectors-lib` et `centreon-stream-connector-splunk`
    (`.rpm` ou `.deb`) fournis dans un répertoire local, un sous-répertoire par distribution. Ils doivent être
    installés ensemble depuis ces fichiers, jamais remplacés par une version d'un dépôt. C'est la source des pull
    requests en CI ;
  - **repository** : les deux mêmes paquets installés depuis le canal `unstable` du dépôt Centreon `plugins`, épinglés
    sur ce canal (par exemple `dnf --repo` / `apt -t`) même quand `stable` est aussi activé. C'est la source du
    nightly ;
  - **checkout** : la bibliothèque et le connecteur du checkout du dépôt, montés en lecture seule à l'exécution aux
    chemins utilisés par broker (`/usr/share/lua/<version lua>/centreon-stream-connectors-lib/` et
    `/usr/share/centreon-broker/lua/`). La version de Lua doit être déterminée à partir de la bibliothèque `liblua` à
    laquelle le module Lua de broker est lié, et le harness doit s'arrêter avec un message clair s'il ne la trouve
    pas. Aucun paquet stream connectors n'est installé. C'est la source par défaut en local, et la CI ne doit pas
    l'utiliser.

  Avec les sources packages et repository, les paquets stream connectors doivent être installés dans la dernière
  couche de l'image, après engine, broker et les dépendances.

- **REQ-6** Engine et broker doivent s'exécuter comme de simples processus dans le conteneur (sans systemd), avec une
  configuration statique minimale versionnée sous `tests/robot/` :
  - engine : des hôtes et services dédiés aux tests, chacun avec un identifiant d'hôte et de service explicite et
    fixe ; checks passifs acceptés, checks actifs désactivés ; `max_check_attempts=1` pour chaque hôte et service, sauf
    ceux utilisés pour les états SOFT (REQ-16, REQ-17) ; `passive_host_checks_are_soft=0` ; `enable_notifications=0`,
    `enable_flap_detection=0`, `enable_event_handlers=0` ; rétention d'état désactivée ; fichier de commandes externes
    activé ;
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

- **REQ-9** Les tests doivent produire les événements broker en écrivant des commandes externes dans le fichier de
  commandes d'engine : `PROCESS_HOST_CHECK_RESULT`, `PROCESS_SERVICE_CHECK_RESULT`, `ACKNOWLEDGE_SVC_PROBLEM` et
  `SCHEDULE_SVC_DOWNTIME`.
- **REQ-10** Chaque sortie du pilote doit être configurée avec `send_data_test=1` (le connecteur écrit alors chaque
  payload dans son fichier de log sous la forme d'une ligne `[send_data]: <payload>` au lieu de l'envoyer), un
  `logfile` dédié, et `log_level=2` (pour que les avertissements des filtres soient écrits). `send_data_test` et
  `log_level` doivent être déclarés avec le type `number` dans les paramètres Lua de `cbd` (la bibliothèque revient à
  la valeur par défaut pour une chaîne). Le Suite Setup doit vérifier que le log de chaque sortie contient
  `overriding parameter: send_data_test with value: 1`. `http_server_url` doit pointer vers une adresse loopback
  factice. Les mots-clés doivent extraire les payloads du fichier de log, analyser chacun comme une suite d'objets JSON
  concaténés (le format construit par `EventQueue:build_payload`), et vérifier les champs analysés, jamais la chaîne
  brute.
- **REQ-11** Les vérifications ne doivent pas reposer sur des attentes fixes :
  - une vérification positive doit interroger le fichier de log jusqu'à ce que le payload attendu apparaisse ou
    qu'un délai expire. Le délai doit être configurable, avec une valeur par défaut de 30 s (avec les valeurs par
    défaut, un événement peut rester plus de 5 s en file d'attente avant le flush) ;
  - un **aller-retour de contrôle sur la sortie X** est un changement d'état HARD d'un service de contrôle dédié
    (`max_check_attempts=1`), dont l'état alterne entre OK et CRITICAL à chaque utilisation et dont la sortie porte un
    jeton unique, suivi de l'attente de son payload sur la sortie X. Chaque sortie Lua a sa propre file d'attente :
    l'ordre n'est garanti qu'à l'intérieur d'une sortie. Une fois le payload de contrôle écrit sur X, tous les
    événements antérieurs sont passés par les filtres de X ;
  - une vérification négative (aucun payload attendu) ou une vérification de comptage dans le log (un avertissement de
    filtre attendu) sur la sortie X doit être faite après un aller-retour de contrôle sur X qui suit l'injection. Une
    vérification de comptage compare le nombre obtenu après cet aller-retour avec un nombre relevé après un aller-retour
    de contrôle sur X fait juste avant l'injection.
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
  (REQ-11, allers-retours sur la sortie sans dédoublonnage).
- **REQ-18** Un nouveau résultat de check qui conserve le même état HARD, avec une heure de check au moins 1 s après la
  première (le dédoublonnage compare des horodatages en secondes), ne doit pas produire de nouveau payload
  (`enable_service_status_dedup=1`).
- **REQ-19** Un changement d'état d'un service avec un acquittement sticky ne doit produire aucun payload
  (`acknowledged=0`), et le nombre d'avertissements `is not in an valid ack state` doit augmenter (REQ-11).
- **REQ-20** Un changement d'état d'un service en downtime actif ne doit produire aucun payload (`in_downtime=0`), et
  le nombre d'avertissements `is not in a valid downtime state` doit augmenter (REQ-11).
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
- **REQ-23** L'ajout d'un connecteur dont les dépendances sont déjà dans les images ne doit demander aucune
  modification de la structure des Dockerfiles, des mots-clés partagés ou de la logique du script point d'entrée. Les
  modifications nécessaires doivent se limiter à la liste suivante, et le README doit les décrire (REQ-32) :
  - son répertoire de suite, avec ses définitions de sorties Lua ;
  - son paquet dans la liste des paquets des sources packages et repository (REQ-5) ;
  - dans `stream-connectors-ci.yml`, ses chemins dans le filtre `robot` et son répertoire dans `extra_connectors`
    (REQ-29) ;
  - dans `robot-tests.yml`, la restauration de son paquet par clé de cache (REQ-26).

### Exécution locale

- **REQ-24** Un script point d'entrée unique sous `tests/robot/` doit construire l'image et exécuter les suites dans
  Docker, pour une distribution ou pour toutes. Il doit :
  - accepter la source du code testé (REQ-5 : `checkout` par défaut, `packages` avec un répertoire, `repository`) et
    le canal Centreon (`stable` par défaut, ou `unstable`, qui active `unstable` plus `stable`) ;
  - forcer la plateforme `linux/amd64` ;
  - fonctionner sous Linux et sous macOS avec Docker Desktop ;
  - accepter des options de construction Docker supplémentaires fournies par l'appelant (par exemple un cache de
    couches en CI), sans chemin de construction séparé ;
  - écrire les résultats dans un répertoire ignoré par `tests/robot/.gitignore` : `output.xml`, `log.html`,
    `report.html` de Robot, les logs d'engine, de broker et des connecteurs, et un fichier de versions contenant la
    source, le canal, la sortie de `rpm -q`/`dpkg-query` (version et dépôt d'origine) pour centreon-engine,
    centreon-broker, `centreon-stream-connectors-lib` et `centreon-stream-connector-splunk`, et, pour la source
    packages, les noms des fichiers installés ;
  - indiquer quel paquet n'a pas pu être installé, et depuis quel canal, quand la construction de l'image échoue sur un
    paquet manquant ;
  - se terminer avec un code non nul si une distribution échoue, après avoir exécuté les autres ;
  - ne rien modifier sur l'hôte en dehors de ce répertoire et de Docker.

### CI

- **REQ-25** Un nouveau workflow `.github/workflows/robot-tests.yml` doit avoir trois déclencheurs :
  - `workflow_call`, avec des entrées pour la source (`packages` ou `repository`) et le canal. Il est appelé par
    `stream-connectors-ci.yml` sur les pull requests et en déclenchement manuel (REQ-29) ;
  - `schedule`, chaque jour à 02:00 UTC (`0 2 * * *`, exécuté par GitHub sur la branche par défaut `develop`) ;
  - `workflow_dispatch`, qui se comporte comme le nightly.

  En nightly et sur son propre déclenchement manuel, la source est `repository` et le canal est `unstable`.

- **REQ-26** Le workflow doit exécuter un job par distribution (el8, el9, el10, bookworm, trixie) avec
  `fail-fast: false`, et chaque job doit appeler le script point d'entrée de REQ-24 (chemin d'exécution unique pour la
  CI et le local). Avec la source `packages`, chaque job doit restaurer depuis le cache GitHub Actions, avec
  `fail-on-cache-miss`, le paquet de la bibliothèque (clé `<sha>-<run_id>-<package_extension>-<distrib>`) et le paquet
  du pilote (clé `<sha>-<run_id>-<package_extension>-splunk-<distrib>`) construits plus tôt dans la même exécution.
  Les restaurations doivent utiliser la même version de `actions/cache/restore` et le même `path` que `test-packages`
  (`./*.<package_extension>`), sinon la version du cache diffère et la restauration échoue. Les images doivent être
  construites avec un cache de couches Docker (backend laissé à l'implémentation), sauf en nightly et sur son
  déclenchement manuel, qui doivent construire sans cache.
- **REQ-27** Chaque job doit envoyer son répertoire de résultats (REQ-24) comme artefact dont le nom contient la
  distribution, quel que soit le résultat du job.
- **REQ-28** Le workflow doit suivre les conventions du dépôt :
  - actions épinglées par SHA de commit, avec la version en commentaire ;
  - runner `ubuntu-26.04` ;
  - permission `contents` en lecture seule ;
  - un groupe de concurrence avec `cancel-in-progress` pour ses propres déclencheurs, dont le nom ne peut pas entrer
    en collision avec le groupe du workflow appelant lorsqu'il s'exécute via `workflow_call` ;
  - un passage propre des jobs existants `actionlint` et `yaml-lint`.

  En plus, chaque job de test doit définir `timeout-minutes` (60 par défaut).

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
  - un nouveau job `robot-status` (`if: always()`) réussit lorsque `robot` vaut `false` ou que `robot-tests` a réussi.
    Sinon il échoue, avec le message `robot tests skipped: a packaging job failed` lorsque `robot-tests` a été ignoré,
    et un message indiquant que les tests robot ont échoué dans les autres cas ;
  - `robot-tests` et `robot-status` ne doivent pas être ajoutés aux `needs` de `ci-status`.
- **REQ-30** `stream-connectors.yml` doit recevoir une entrée optionnelle `extra_connectors` (liste JSON de
  répertoires de connecteurs, `[]` par défaut). Ses connecteurs doivent être ajoutés à la sortie `connectors` de son
  job `detect-changes`, et jamais à `delivered_connectors`. Rien d'autre ne change dans ce workflow.
- **REQ-31** Aucun autre fichier sous `.github/` ne doit être modifié. Le comportement de livraison doit rester le même
  pour chaque déclencheur : la bibliothèque ou un connecteur construit uniquement pour les tests robot ne doit jamais
  être livré, et ne doit jamais remplacer, dans les jobs `test-packages` existants, la bibliothèque contre laquelle ils
  testent aujourd'hui.

### Documentation

- **REQ-32** Le harness doit être documenté dans `tests/robot/README_EN.md` et `tests/robot/README_FR.md`, avec les
  mêmes sections :
  - prérequis ;
  - exécution locale (une distribution, toutes ; les trois sources et le canal) ;
  - lecture des résultats ;
  - injection et observation des événements (aller-retour de contrôle par sortie) ;
  - ajout d'un connecteur, pas à pas (la liste de REQ-23) ;
  - comportement en CI (pull requests : filtre de chemins, paquets construits dans l'exécution, job de statut et ses
    messages, effet sur `ci-status`, PR de forks ; nightly et déclenchement manuel ; artefacts) ;
  - mise à jour de la version de Centreon d'une distribution.

## 5. Critères d'acceptation

Les noms d'objets (`robot-host-1`, `svc-hard`, …) et les valeurs de paramètres sont des exemples. L'implémentation
peut en choisir d'autres, tant que chaque cas de test utilise ses propres objets (REQ-13).

Mise en place commune à AC-2 à AC-11 : trois sorties du pilote dans le même `cbd`, chacune avec son propre fichier de
log, `send_data_test=1` et `log_level=2` (type nombre), `http_server_url=http://127.0.0.1:9/`,
`splunk_index=robot_index`, `splunk_source=robot_source`, `splunk_host=robot-central` :

- la sortie principale, avec `splunk_token=dummy-token` et tous les autres paramètres à leur valeur par défaut ;
- la sortie sans dédoublonnage, comme la principale avec en plus `enable_service_status_dedup=0` ;
- la sortie sans jeton, comme la principale sans `splunk_token`.

« Après un aller-retour de contrôle » signifie un aller-retour de contrôle (REQ-11) sur la sortie vérifiée, la sortie
principale sauf mention contraire.

- **AC-1** (REQ-2, REQ-3, REQ-4, REQ-5, REQ-6, REQ-7, REQ-12, REQ-24)
  Étant donné une machine avec Docker,
  quand `tests/robot/<point d'entrée> el9` est lancé avec la source (`checkout`) et le canal (`stable`) par défaut,
  alors l'image el9 est construite, le checkout est monté en lecture seule, `centengine` et `cbd` démarrent dans le
  conteneur, les allers-retours de contrôle du Suite Setup réussissent, la suite du pilote s'exécute, le script se
  termine avec 0, et le répertoire de résultats contient `output.xml`, `log.html`, `report.html`, `centengine.log`, le
  log de broker, les trois logs de connecteur et le fichier de versions. Le fichier de versions montre centreon-engine
  et centreon-broker à la version de Centreon d'el9 de la section 6, issus du canal `stable`.
- **AC-2** (REQ-9, REQ-10, REQ-14)
  Étant donné le service passif `robot-host-1/svc-hard` en HARD OK,
  quand `PROCESS_SERVICE_CHECK_RESULT;robot-host-1;svc-hard;2;CRITICAL <jeton>` est écrit dans le fichier de
  commandes,
  alors dans le délai imparti le log de la sortie principale contient une ligne `[send_data]:` avec exactement un objet
  JSON dont `event.output` contient `<jeton>`, avec `index` = `robot_index`, `source` = `robot_source`, `sourcetype` =
  `_json`, `host` = `robot-central`, un `time` entier, et `event` = { `event_type`: `service`, `state`: 2,
  `state_type`: 1, `hostname`: `robot-host-1`, `service_description`: `svc-hard` }. Aucun second objet avec
  `<jeton>` n'existe après un aller-retour de contrôle.
- **AC-3** (REQ-9, REQ-10, REQ-15)
  Étant donné l'hôte passif `robot-host-2` en HARD UP,
  quand `PROCESS_HOST_CHECK_RESULT;robot-host-2;1;DOWN <jeton>` est écrit,
  alors dans le délai imparti exactement un objet de payload a un `event.output` contenant `<jeton>`, avec
  `event` = { `event_type`: `host`, `state`: 1, `state_type`: 1, `hostname`: `robot-host-2` } et sans clé
  `service_description`.
- **AC-4** (REQ-11, REQ-16)
  Étant donné le service passif `robot-host-1/svc-soft` avec `max_check_attempts=3` en HARD OK,
  quand un seul `PROCESS_SERVICE_CHECK_RESULT` avec l'état 2 et `<jeton>` est écrit,
  alors après un aller-retour de contrôle aucun objet de payload de la sortie principale n'a de sortie contenant
  `<jeton>`.
- **AC-5** (REQ-11, REQ-17)
  Étant donné `robot-host-1/svc-soft-2` (`max_check_attempts=3`, son propre identifiant de service fixe) en HARD OK, et
  le nombre `N` d'avertissements `event is not in an valid state type` avec `Current state type: 0` dans le log de la
  sortie sans dédoublonnage, relevé après un aller-retour de contrôle sur la sortie sans dédoublonnage,
  quand un seul résultat avec l'état 2 et `<jeton>` est écrit,
  alors après un aller-retour de contrôle sur la sortie sans dédoublonnage, cette sortie n'a aucun objet de payload
  dont la sortie contient `<jeton>`, son nombre de ces avertissements est supérieur à `N`, et son log contient
  `service_id: <ID de svc-soft-2> is not in a validated downtime, ack or hard/soft state`.
- **AC-6** (REQ-11, REQ-18)
  Étant donné `robot-host-1/svc-dedup` dont le payload HARD CRITICAL (`<jeton-1>`) a été reçu sur la sortie principale,
  quand au moins 1 s plus tard un second résultat avec l'état 2 et `<jeton-2>` est écrit,
  alors après un aller-retour de contrôle il existe exactement un objet de payload de la sortie principale pour
  `svc-dedup`, et aucun n'a de sortie contenant `<jeton-2>`.
- **AC-7** (REQ-9, REQ-11, REQ-19)
  Étant donné `robot-host-1/svc-ack` dont le payload HARD CRITICAL a été reçu,
  quand `ACKNOWLEDGE_SVC_PROBLEM;robot-host-1;svc-ack;2;0;0;robot;<commentaire>` (sticky) est écrit, qu'un aller-retour
  de contrôle est fait et que le nombre `N` d'avertissements `is not in an valid ack state` dans le log de la sortie
  principale est relevé, puis qu'un résultat avec l'état 1 (WARNING) et `<jeton>` est écrit,
  alors après un aller-retour de contrôle aucun objet de payload n'a de sortie contenant `<jeton>`, et le nombre de ces
  avertissements est supérieur à `N`.
- **AC-8** (REQ-9, REQ-11, REQ-20)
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
- **AC-10** (REQ-8, REQ-10)
  Étant donné une exécution complète de la suite du pilote,
  alors le conteneur de test s'exécute avec `--network none`, le log de chaque sortie contient
  `overriding parameter: send_data_test with value: 1`, et aucun log de sortie ne contient de ligne
  `HTTP POST request`.
- **AC-11** (REQ-13)
  Étant donné la suite du pilote,
  quand elle est lancée avec l'option Robot `--randomize tests`,
  alors tous les cas de test réussissent.
- **AC-12** (REQ-24)
  Étant donné une machine avec Docker,
  quand le script point d'entrée est lancé pour toutes les distributions,
  alors la suite s'exécute sur el8, el9, el10, bookworm et trixie. Un échec sur une distribution n'empêche pas les
  autres de s'exécuter, et le script se termine avec un code non nul si au moins une distribution a échoué.
- **AC-13** (REQ-5, REQ-24)
  Étant donné un répertoire local contenant, pour el9, un fichier de paquet `centreon-stream-connectors-lib` et un
  fichier de paquet `centreon-stream-connector-splunk`,
  quand le script point d'entrée est lancé pour el9 avec la source `packages` et ce répertoire,
  alors la suite réussit, rien du checkout n'est monté, et le fichier de versions liste ces deux noms de fichiers.
- **AC-14** (REQ-3, REQ-5, REQ-24)
  Étant donné une machine avec Docker,
  quand le script point d'entrée est lancé pour el9 avec la source `repository` et le canal `unstable`,
  alors le fichier de versions montre les deux paquets stream connectors issus du canal `unstable` du dépôt `plugins`,
  et centreon-engine et centreon-broker à la version de Centreon d'el9 de la section 6, avec leur dépôt d'origine.
- **AC-15** (REQ-26, REQ-27, REQ-29, REQ-30)
  Étant donné une pull request qui ne modifie que des fichiers sous `tests/robot/`,
  quand `stream-connectors-ci.yml` s'exécute,
  alors `robot` vaut `true`, les paquets de la bibliothèque et de `splunk` sont construits pour les cinq
  distributions, `delivered_connectors` de `stream-connectors` vaut `[]`, les jobs `test-packages` existants de
  `splunk` utilisent la bibliothèque publiée (pas de `lib_cache_key`), cinq jobs `robot-tests` restaurent les paquets
  depuis le cache avec les clés de REQ-26, exécutent la suite avec le canal `stable`, et chacun envoie un artefact
  nommé d'après sa distribution, même en cas d'échec. `robot-status` rapporte le résultat.
- **AC-16** (REQ-29, REQ-31)
  Étant donné un déclenchement manuel de `stream-connectors-ci.yml` avec `build_lib=false`,
  quand il s'exécute,
  alors les jobs robot s'exécutent sur les paquets de la bibliothèque et de `splunk` construits dans cette exécution,
  `use_local_lib` vaut `false` (les jobs `test-packages` existants ne reçoivent pas de `lib_cache_key`),
  `stream-connectors-lib-delivery` est ignoré, et les connecteurs livrés sont les mêmes qu'avant la modification :
  avec `build_connectors=true`, ceux de `delivered_connectors` ; avec `build_connectors=false`, aucun
  (`stream-connectors-delivery` est ignoré).
- **AC-17** (REQ-29)
  Étant donné une pull request qui ne modifie qu'un fichier d'un autre connecteur (par exemple sous
  `centreon-certified/kafka/`),
  quand `stream-connectors-ci.yml` s'exécute,
  alors `robot` vaut `false`, `robot-tests` est ignoré, `robot-status` réussit, et les autres jobs s'exécutent comme
  aujourd'hui (la bibliothèque n'est pas construite, `splunk` ne fait pas partie des connecteurs construits).
- **AC-18** (REQ-29, REQ-31)
  Étant donné un push sur `develop`,
  quand `stream-connectors-ci.yml` s'exécute,
  alors `robot` vaut `false`, aucun job robot ne s'exécute, et les connecteurs construits et livrés sont les mêmes
  qu'avant la modification.
- **AC-19** (REQ-25, REQ-26)
  Étant donné `robot-tests.yml` sur `develop`,
  alors il contient un déclencheur `schedule` `0 2 * * *` et un déclencheur `workflow_dispatch`, et un déclenchement
  manuel exécute cinq jobs avec la source `repository`, le canal `unstable` et sans cache de couches Docker.
- **AC-20** (REQ-14, REQ-15)
  Étant donné une modification locale, non commitée, qui retire le champ `output` de `EventQueue:format_event_service`,
  quand la suite du pilote est lancée avec la source `checkout`,
  alors le test d'AC-2 échoue et son message nomme le champ manquant. (Vérification ponctuelle par mutation pendant le
  développement ; la modification est annulée.)
- **AC-21** (REQ-1, REQ-28, REQ-29, REQ-30, REQ-31)
  Étant donné la pull request qui ajoute le harness,
  alors les jobs `actionlint` et `yaml-lint` réussissent, et `git diff develop --stat` ne montre, parmi les fichiers
  existants, que des modifications de `.github/workflows/stream-connectors-ci.yml` et
  `.github/workflows/stream-connectors.yml`, et aucune sous `modules/`, `centreon-certified/` ou `packaging/`.
- **AC-22** (REQ-22, REQ-23)
  Étant donné un second répertoire de suite temporaire, non commité, qui réutilise les mots-clés partagés et fournit
  ses propres définitions de sorties Lua,
  quand le script point d'entrée est lancé avec la source `checkout`,
  alors cette suite est aussi exécutée, avec sa propre configuration de `cbd`, sans aucune modification des
  Dockerfiles, du script point d'entrée ou des workflows.
- **AC-23** (REQ-32)
  Étant donné `tests/robot/README_EN.md` et `tests/robot/README_FR.md`,
  alors les deux fichiers existent avec les mêmes sections. Une personne qui suit la section « ajout d'un connecteur »
  peut produire la suite d'AC-22 sans lire le code du harness, et la section liste chaque modification CI de REQ-23.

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
  de Lua est déterminée à l'exécution (REQ-5).

- **Canaux** :

  | Exécution                                                 | Code testé                                                  | Canaux activés        |
  | --------------------------------------------------------- | ----------------------------------------------------------- | --------------------- |
  | Pull request, déclenchement de `stream-connectors-ci.yml` | paquets construits dans l'exécution (cache)                 | `stable`              |
  | Nightly, déclenchement de `robot-tests.yml`               | paquets du dépôt `plugins`, épinglés sur `unstable` (REQ-5) | `unstable` + `stable` |
  | Local par défaut                                          | checkout                                                    | `stable`              |

  `stable` est conservé en nightly comme repli pour les dépendances absentes d'`unstable`. Engine et broker viennent
  de la version disponible la plus élevée ; le fichier de versions montre leur dépôt d'origine.

- **Formats d'URL des dépôts** : les formats des dépôts Centreon diffèrent entre rpm et deb, et entre versions deb (voir
  les commentaires de `test-packages/action.yml`). Les images doivent réutiliser les mêmes formats d'URL.
- **Partage des paquets** : cache GitHub Actions, clés et `path` de REQ-26, valables uniquement dans l'exécution de
  `stream-connectors-ci.yml` qui les a construits.
- **Secrets de packaging** : les jobs de packaging utilisent les secrets du registre interne et GPG
  (`secrets: inherit`). Les jobs robot eux-mêmes n'ont besoin d'aucun secret.
- **API des connecteurs** : apiv2 uniquement (`init`, `write`, `flush`).
- **BBDO** : la version par défaut du broker installé (BBDO 3 pour 25.10 et 26.10). La bibliothèque fait elle-même la
  correspondance de `host_status`/`service_status` vers `pb_host_status`/`pb_service_status` (`sc_params.lua`).
- **Typage des paramètres** : `check_boolean_number_option_syntax` n'accepte que les nombres 1 et 0, et `log_level`
  revient à 1 lorsqu'il n'est pas défini (REQ-10).
- **Ordre des filtres** (`ScEvent:is_valid_service_status_event`) : statut, puis dédoublonnage des statuts de service,
  puis `is_valid_event_states` (type d'état `hard_only`, puis acquittement, puis downtime, puis flapping).
- **Dédoublonnage** : un événement de service n'est pas un doublon lorsque `last_hard_state_change` est égal à
  `last_check` ou `last_update` (secondes).
- **Flush** : avec les valeurs par défaut (`max_buffer_size=1`, `max_all_queues_age=5`), un événement seul peut rester
  en file d'attente plus de 5 secondes avant d'être écrit. Chaque sortie Lua a sa propre file d'attente et son propre
  minuteur de flush.
- **Python** : Robot Framework doit s'exécuter sur une version de Python qu'il prend en charge, sur chaque
  distribution. Sur el8, cela peut demander un Python plus récent que le `python3` par défaut (hypothèse à vérifier).
- **Plateforme** : `linux/amd64`. Sur Apple Silicon, les images s'exécutent en émulation (plus lentement).
- **Aucun secret** n'est nécessaire aux tests (jeton factice, aucun service externe).

## 7. Zones impactées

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
  livrer un paquet qui ne devrait pas l'être. Atténuation : REQ-29 à REQ-31, AC-15 à AC-18, et une revue du graphe de
  jobs sur la PR qui ajoute le harness.
- **Effet sur `ci-status`** : les jobs robot ne sont pas dans ses `needs`, mais les jobs de packaging et
  `test-packages` forcés par `robot` y sont. Une PR qui ne modifie que `tests/robot/` peut faire passer `ci-status` au
  rouge si le packaging forcé de la bibliothèque ou du pilote échoue.
- **PR de forks** : les jobs de packaging ont besoin de secrets que les PR de forks ne reçoivent pas. Sur une PR de
  fork dans le périmètre robot, le packaging échoue, `robot-tests` est ignoré et `robot-status` est rouge, avec le
  message « packaging job failed » (même échec que les jobs de packaging existants).
- **Échecs de packaging sans rapport** : `stream-connectors` englobe les tests de chaque connecteur construit. Un échec
  de `test-packages` sur un autre connecteur fait ignorer les tests robot ; `robot-status` le dit alors explicitement
  (REQ-29).
- **Disponibilité des paquets** : une version ou un canal de Centreon peut manquer pour une distribution (26.10 pour
  el10/trixie), ou une dépendance peut manquer dans un canal. La construction de l'image échoue alors pour des raisons
  sans lien avec la PR. Le script point d'entrée indique le paquet et le canal manquants (REQ-24). En nightly, `stable`
  est activé comme repli pour les dépendances.
- **Paquets publiés en nightly** : le canal `unstable` ne contient que ce qui a été livré depuis `develop`. Un échec de
  livraison signifie que le nightly teste une version plus ancienne. Le fichier de versions le montre. Les paquets
  stream connectors sont épinglés sur `unstable`, donc une version `stable` plus élevée ne peut pas les remplacer
  silencieusement (REQ-5).
- **File d'attente de la sortie sans jeton** : `write` retourne `false` pour chaque événement de cette sortie, donc
  broker conserve ces événements dans sa file d'attente, éventuellement dans des fichiers de rétention. Atténuation :
  état de broker propre à chaque Suite Setup (REQ-7).
- **Tests instables** : timing avec de vrais engine et broker (démarrage, cache de broker, délai de flush, files
  d'attente par sortie, horodatages dans la même seconde). Atténuation : REQ-11 à REQ-13, REQ-18, AC-11, et la
  vérification de stabilité de la section 9.
- **Comportement d'engine** : des événements de statut supplémentaires (notifications, flapping) pourraient casser
  « exactement un payload ». Atténuation : REQ-6.
- **Événements de démarrage** : engine envoie l'état initial de chaque objet au démarrage, ce qui peut produire des
  payloads. Atténuation : jetons uniques (REQ-13) et allers-retours de contrôle du Suite Setup (REQ-12).
- **Cache de couches périmé sur les PR** : une couche d'image en cache ne récupère pas un nouvel engine/broker
  `stable` tant que le cache n'est pas évincé. Le nightly construit sans cache (REQ-26). Un backend de cache GitHub
  Actions partage le quota de cache du dépôt avec les caches de paquets.
- **Coût et durée de la CI** (hypothèse, à mesurer) : environ 5 à 10 minutes par job robot, surtout pour construire
  l'image, plus le packaging forcé de la bibliothèque et du pilote sur les PR du périmètre. Un déclenchement manuel de
  `stream-connectors-ci.yml` construit désormais toujours la bibliothèque et tous les connecteurs (`ci` vaut `true` en
  déclenchement manuel).
- **Évolutions amont** : une nouvelle version de broker ou d'engine (syntaxe des commandes externes, format de
  configuration, format des logs) peut casser le harness sans aucune modification du dépôt. Le nightly sur `unstable`
  doit permettre de les détecter tôt.
- **Chaîne d'approvisionnement** : nouvelles dépendances Python (Robot Framework), figées (REQ-4), scannées sur les PR
  par le `dependency-scan` existant de `stream-connectors-ci.yml`.

## 9. Stratégie de test

- Le livrable est lui-même une suite de tests. Aucun code Lua n'est modifié, donc aucun test unitaire busted n'est
  attendu.
- Validation du harness :
  1. exécution locale sur chaque distribution avec la source checkout (AC-1, AC-12) ;
  2. exécution locale avec la source packages et avec la source repository sur au moins une distribution rpm et une
     distribution deb (AC-13, AC-14) ;
  3. vérification par mutation (AC-20) pour prouver que les vérifications détectent une vraie régression ;
  4. exécution en ordre aléatoire (AC-11) ;
  5. stabilité : trois exécutions vertes consécutives par distribution, en local ou en CI, avant d'activer les jobs
     robot sur les PR ;
  6. CI : la PR qui ajoute le harness (AC-15, AC-21), une PR ou une exécution qui montre le cas hors périmètre (AC-17),
     le graphe de jobs d'un push sur `develop` (AC-18), les deux cas de déclenchement manuel d'AC-16 (sur une branche,
     pas sur `develop`), et un déclenchement manuel de `robot-tests.yml` (AC-19).
- Les tests existants (`tests/packaging/`, `test-packages`) sont inchangés et doivent continuer de réussir.

## 10. Questions ouvertes

Aucune.

## 11. Historique des modifications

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
