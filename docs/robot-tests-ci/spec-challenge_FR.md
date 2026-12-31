# Challenge de spécification — robot-tests-ci

- Spec relue : v4.3 (`spec_EN.md`, `spec_FR.md`, 2026-12-31 ; v4.2 commitée en 6569786, v4.3 non commitée)
- Itération : 6 (ciblée : C-39 à C-42, une branche par lot, travail sur le fork uniquement, plan de livraison)
- **Verdict : APPROUVÉ**
- Décompte : 0 bloquant, 0 majeur, 3 mineurs

## Itération 6

### Statut des constats de l'itération 5

| ID   | Statut | Commentaire                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| ---- | ------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| C-39 | résolu | Le §1 consigne la décision (Actions sur le fork pour LOT-6 uniquement), Q-1 a disparu, LOT-5 dit « GitHub Actions n'est pas utilisé ». Le §10 LOT-6 liste les deux déclenchements manuels d'AC-16 (`build_lib=false`, `build_connectors` à true et à false) avec les sorties attendues de `detect-changes`, le graphe de jobs, `stream-connectors` qui tourne malgré l'échec du build de la bibliothèque et le message de `robot-status`, et dit que la livraison n'est pas une observation discriminante sur le fork. PR A (dans le périmètre) et PR B (hors périmètre, AC-17) ont pour base `robot-tests/lot-6`, comme décidé sur Q-2 v4.2, sont fermées sans fusion, branches jetables supprimées. Vérifié : `on.pull_request` de `stream-connectors-ci.yml` n'a pas de filtre de branche, donc une pull request basée sur `robot-tests/lot-6` déclenche bien le workflow. |
| C-40 | résolu | AC-22 place la copie en `centreon-certified/splunk/<autre nom>.lua`, chemin accepté par REQ-5c.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| C-41 | résolu | AC-19 vérifie les conventions de REQ-28a, dont une expression de concurrence différente pour deux déclenchements manuels sur la même branche, et cite REQ-28a.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |
| C-42 | résolu | La branche poussée sur le fork est `robot-tests/lot-6` (celle d'AC-21c, sans `.claude/` ni `docs/`), jamais `add-robot-tests` ; chaque push et chaque pull request est confirmé par l'utilisatrice.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |

### Décisions de l'utilisatrice

- **Une branche par lot** : les règles du §10 nomment `robot-tests/lot-<n>`, chacune créée depuis la branche du lot
  précédent (`robot-tests/lot-1a` depuis `develop`), jamais `.claude/` ni `docs/`, relecture sur
  `git diff <lot précédent>...<lot>`. AC-21a (LOT-1a, rejoué sur LOT-1b à LOT-4) liste les fichiers du lot par rapport
  à la branche du lot précédent, tous sous `tests/robot/` ; AC-21b (LOT-5) autorise en plus `robot-tests.yml` ;
  AC-21c (LOT-6) vérifie le diff cumulé par rapport à `develop` (exactement les deux workflows partagés modifiés, rien
  sous `.claude/`, `docs/`, `modules/`, `centreon-certified/`, `packaging/`). Cohérent. Dans le dépôt, `develop`,
  `origin/develop`, `sdepassio/develop` et `robot-tests/lot-1a` sont tous à `be9d6bf` aujourd'hui ; voir C-43 si
  `develop` avance.
- **Aucun push ni PR sur centreon, fork uniquement** : le §1, le §3 (hors périmètre), les règles du §10 et le §11 le
  disent ; Q-3 est close. Les anciennes vérifications « après la fusion, par l'utilisatrice » (AC-15 complet, AC-16
  après les jobs de packaging, AC-18, cache de couches de REQ-26b, exécution réelle de LOT-5/AC-19, livraison
  inchangée de REQ-31) sont conservées comme vérifications hors périmètre « si et quand le code est intégré dans
  Centreon », listées au §3, au §9 point 7 et au §10 LOT-6, et le risque résiduel est écrit au §8 (« une régression de
  la CI principale que la revue et les vérifications sur le fork ne peuvent pas montrer reste possible »). Une recherche
  de « merge », « final pull request », « Centreon repository » (EN) et « fusion », « PR finale », « dépôt Centreon »
  (FR) hors changelog ne trouve aucun reste qui suppose un push ou une pull request vers centreon. Le paragraphe
  « PR de forks » du §8 décrit le comportement sur les pull requests de forks, qui vaut aussi pour PR A et PR B :
  correct.

### Traçabilité, lots et EN/FR

- 55 REQ et 35 AC définis dans chaque fichier ; le tableau du §10 contient chacun exactement une fois (« AC-3 à AC-9 »
  développé), vérifié par script sur les deux fichiers. EN et FR contiennent la même séquence de références
  `REQ`/`AC`/`LOT`/`Q`/`C` (`diff` vide) et les mêmes noms `robot-tests/lot-*`. Le diff FR v4.2→v4.3 suit le diff EN.
- La v4.3 ne touche ni au §4 (exigences) ni au tableau du §10 : `git diff 6569786` ne montre que l'en-tête, le §1, le
  §3, AC-15 à AC-19, AC-21c, le §8, le §9, les règles/LOT-5/LOT-6 du §10, le §11 et le changelog. Les changements de
  la v4.2 sont ceux de son changelog (C-39 à C-42, branches par lot) et suivent les propositions de l'itération 5.
  Aucun autre changement de fond.
- Lots inchangés depuis l'itération 5 : chacun testable seul, tailles plausibles (LOT-1a ~330, LOT-1b ~250, LOT-2
  ~300, LOT-3 ~150, LOT-4 ~170, LOT-5 ~90, LOT-6 ~130 dont ~80 dans les workflows partagés).

### Constats

| ID   | Sévérité | Emplacement                                                            | Constat                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  | Proposition                                                                                                                                                                                                                                                                                                                                                                                                       |
| ---- | -------- | ---------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| C-43 | mineur   | AC-21a, AC-21b, AC-21c                                                 | Les vérifications utilisent `git diff --diff-filter=M --name-only develop` (deux points : sommet de `develop` comparé à la copie de travail). Le `develop` local suit `origin` = `centreon/centreon-stream-connector-scripts`. S'il est mis à jour pendant le travail (plusieurs lots, plusieurs jours), les fichiers modifiés en amont apparaissent comme modifiés (changements inversés) : AC-21a/b ne seraient plus vides et AC-21c listerait plus que les deux workflows, pour une raison sans rapport avec le lot. La règle de relecture utilise trois points (`<précédent>...<lot>`), les AC deux. | Comparer avec la base de fusion : `git diff --diff-filter=M --name-only develop...HEAD` (et `git diff --name-only develop...HEAD` dans AC-21c), ou nommer le commit de base (`be9d6bf`, départ de `robot-tests/lot-1a`). En option, utiliser la même forme à trois points pour les « fichiers du lot » (`<lot précédent>...HEAD`) et dire que la vérification porte sur le lot commité (copie de travail propre). |
| C-44 | mineur   | Règle du §10 « chaque AC ... que sa validation vérifie », AC-15, AC-18 | AC-15 et AC-18 sont affectés à LOT-6, mais aucun des deux ne peut être exécuté dans ce travail (hors périmètre, §3) ; il en va de même pour une partie d'AC-16 et pour le cache de couches de REQ-26b. La règle dit que la validation du lot vérifie chacun de ses AC : le rapport de validation de LOT-6 n'a donc pas de statut défini pour eux, et un testeur pourrait bloquer LOT-6 ou les déclarer en échec.                                                                                                                                                                                         | Dans la règle du §10 (ou dans la vérification de LOT-6), ajouter l'exception : AC-15, AC-18 et la partie d'AC-16 qui suit les jobs de packaging sont rapportés dans la validation de LOT-6 comme « hors de ce travail, couverts par le tableau de relecture et la PR A / les déclenchements », et LOT-6 est validé sans eux.                                                                                      |
| C-45 | mineur   | §1, règles du §10, LOT-6                                               | Le livrable est « l'ensemble des branches de lots `robot-tests/lot-<n>` sur le fork », mais seul le push de `robot-tests/lot-6` est décrit (LOT-6). Rien ne dit quand `robot-tests/lot-1a` à `robot-tests/lot-5` sont poussées sur le fork (après la validation de chaque lot, ou toutes à la fin), ni que chaque push est confirmé par l'utilisatrice. Les pousser ne déclenche aucun workflow (`push` seulement sur `develop`, `master` et les tags de release ; `schedule` et `workflow_dispatch` de `robot-tests.yml` demandent la branche par défaut).                                              | Dans les règles du §10 : chaque branche de lot est poussée sur le fork une fois le lot validé et commité, avec la confirmation de l'utilisatrice à ce moment-là ; cela ne déclenche aucun workflow (raison ci-dessus). Ou dire que seule `robot-tests/lot-6` est poussée si c'est l'intention, et corriger le §1 en conséquence.                                                                                  |

### Questions à remonter à l'utilisatrice

Aucune. C-43 à C-45 peuvent être intégrés par le rédacteur sans nouveau tour de challenge. Note pour le coordinateur
(pas un constat de spec) : les sections « Points ouverts » et « Pour reprendre » de `STATUS.md` sont périmées (elles
parlent encore d'AC-18/AC-19 « après fusion » et des étapes de reprise de la phase 3).

## Itération 5 (spec v4.1, historique)

### Statut des constats de l'itération 4

| ID   | Statut | Commentaire                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| ---- | ------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| C-32 | résolu | LOT-1a « environnement démarré » / LOT-1b « observation », avec REQ-10a/10b, AC-1a/AC-1c, REQ-32a/32g, AC-23a/23g découpés comme proposé. Écart accepté : REQ-5c (validation du chemin, ~70 lignes avec son auto-test) est dans LOT-1b, pas dans LOT-1a. Cela garde LOT-1a à ~330 lignes ; LOT-1a ne lit que des données de suite commitées, en local, donc l'absence provisoire de validation est acceptable, et la note de relecture de LOT-1a le dit. |
| C-33 | résolu | Tableau des conditions par déclencheur obligatoire dans la relecture de LOT-6, le §8 dit que REQ-31 n'est vérifiée que par revue avant la fusion, AC-15/AC-16 vérifiés après la fusion par l'utilisatrice. La partie fork doit maintenant suivre la nouvelle décision : voir C-39.                                                                                                                                                                       |
| C-34 | résolu | LOT-5 vérifié en local (revue, `actionlint`, `yamllint`, ligne de commande en option), AC-19 reformulé en contrôle statique, exécution réelle après la fusion.                                                                                                                                                                                                                                                                                           |
| C-35 | résolu | Variante acceptée : REQ-24d dans LOT-4 avec AC-25 (reconstruction forcée par `--no-cache`, visible dans le log BuildKit), observable en local et documentée par REQ-32d ; AC-19 vérifie le `--no-cache` explicite dans le workflow. Mieux que mon option LOT-6. Le cache de couches de REQ-26b est vérifié après la fusion (sans AC), acceptable.                                                                                                        |
| C-36 | résolu | Dockerfiles par famille autorisés (§10 LOT-3), REQ-2a/2b inchangées, estimations baissées.                                                                                                                                                                                                                                                                                                                                                               |
| C-37 | résolu | Nouvelle règle au §10, chaque constat placé dans le lot qui crée le code (détail ci-dessous).                                                                                                                                                                                                                                                                                                                                                            |
| C-38 | résolu | AC-21a à AC-21c utilisent `--diff-filter=M` et les fichiers touchés par les commits du lot ; AC-21c exclut aussi `.claude/` et `docs/`.                                                                                                                                                                                                                                                                                                                  |

### Constats de revue réintégrés (V2)

| Constat                                                                                     | Lot                  | Créé par ce lot                        | Vérification                                                                                  |
| ------------------------------------------------------------------------------------------- | -------------------- | -------------------------------------- | --------------------------------------------------------------------------------------------- |
| REQ-5c validation du chemin, liens symboliques, auto-test                                   | LOT-1b               | oui (script d'entrée)                  | AC-24, exécutable sans image ; voir C-40 pour AC-22                                           |
| REQ-6 `check_reaper_interval=1`                                                             | LOT-1a               | oui (configuration d'engine)           | revue de la configuration d'engine (historique) ; acceptable pour une valeur de configuration |
| REQ-24c message de paquet manquant (paquets, distribution, canaux)                          | LOT-4                | oui (options de source et de canal)    | revue et exécution locale ponctuelle (décision de l'utilisatrice sur Q-2)                     |
| REQ-28a deux déclenchements manuels ne s'annulent pas                                       | LOT-5                | oui (`robot-tests.yml`)                | revue seulement, absent d'AC-19 et d'AC-21b : voir C-41                                       |
| REQ-29 `robot-status` avec `permissions: {}`, message quand `detect-changes` n'a pas tourné | LOT-6                | oui                                    | tableau de relecture de LOT-6 ; le message « packaging job failed » est visible sur le fork   |
| REQ-30 écriture unique de `connectors`                                                      | LOT-6                | oui                                    | revue, et `published_packages` inchangé dans les sorties du déclenchement sur le fork         |
| Points README de REQ-32d, REQ-32e, REQ-32g                                                  | LOT-4, LOT-5, LOT-1b | oui (chacun décrit le code de son lot) | AC-23d, AC-23e, AC-23g                                                                        |

### Traçabilité, lots et EN/FR

- 55 REQ et 35 AC définis dans chaque fichier (90 identifiants, même liste) ; le tableau du §10 contient chacun
  exactement une fois (vérifié par script, « AC-3 à AC-9 » développé). EN et FR contiennent la même séquence de
  références `REQ`/`AC`/`LOT`/`Q` (`diff` vide) ; les tableaux du §10 ne diffèrent que par « to »/« à ».
- Chaque REQ a un AC dans son propre lot, sauf les points vérifiés par revue listés plus haut (valeur de REQ-6,
  message de REQ-24c, conventions de REQ-28a) et les REQ de LOT-6 dont les AC sont vérifiés après la fusion (AC-15,
  AC-16) ou par le tableau de relecture.
- LOT-1a est testable seul : AC-1a ne demande aucune injection (le Suite Setup vérifie `overriding parameter:
send_data_test`, REQ-10a), AC-10 tient avec une seule sortie. LOT-1b ajoute l'aller-retour de contrôle, donc la
  mutation (a) d'AC-20 échoue bien dans le Suite Setup comme écrit. LOT-2 à LOT-6 sont inchangés depuis l'itération 4,
  hormis REQ-24d/AC-25 passés dans LOT-4, qui n'ont besoin de rien de LOT-5.
- Tailles plausibles : LOT-1a ~330 (moitié de configuration statique), LOT-1b ~250, LOT-2 ~300, LOT-3 ~150, LOT-4
  ~170, LOT-5 ~90, LOT-6 ~130 (~80 dans les workflows partagés).

### Fond inchangé depuis la v3.2

`git diff --word-diff HEAD` (HEAD contient la v3) ne montre que les changements v3.1/v3.2 déjà vérifiés à
l'itération 4, les découpages en lots et les constats V2 listés plus haut (REQ-5c, REQ-6, message de REQ-24c,
REQ-28a, `robot-status` de REQ-29, REQ-30, REQ-32d/e/g), plus AC-19 (contrôle statique), AC-25 et les décisions du
§1. Aucun autre changement de fond.

### Vérifications de LOT-6 sur le fork (nouvelle décision de l'utilisatrice)

Vérifié dans le dépôt et sur GitHub (lecture seule) :

- `stream-connectors-ci.yml` tourne sur `workflow_dispatch`, `pull_request`, et `push` sur `develop`, `master` et les
  tags de release seulement. Aucun workflow du dépôt ne tourne sur le push d'une autre branche : pousser la branche de
  LOT-6 sur le fork ne déclenche rien, seul le déclenchement manuel le fait.
- Le `develop` du fork est à `be9d6bf`, comme le `develop` local : `stream-connectors-ci.yml` y est, donc
  `gh workflow run stream-connectors-ci.yml --ref <branche LOT-6>` fonctionne et utilise la version du fichier de la
  branche. `centreon/security-tools` est public, donc `dependency-scan` peut tourner.
- Un déclenchement manuel met toujours `robot` et `ci` à `true`. Il montre les sorties de `detect-changes` des deux
  workflows, le graphe de jobs pour `robot=true`, que `stream-connectors` tourne quand même si le build forcé de la
  bibliothèque échoue avec `build_lib=false` (REQ-29), `use_local_lib=false`, et le message « packaging job failed »
  de `robot-status`. Les jobs de livraison sont de toute façon ignorés sur le fork (le packaging échoue), donc
  « livraison ignorée » n'y est pas une observation discriminante ; REQ-31 reste vérifiée par revue, comme le dit le §8.
- Les cas `pull_request` (filtre `robot` dans et hors périmètre, AC-17) demandent des pull requests ouvertes sur le
  fork (base : le `develop` du fork), et AC-18 demande un push sur `develop`, refusé par l'utilisatrice (C-34). Aucun
  des deux n'est couvert par la décision « pousser la branche de LOT-6 et y lancer `stream-connectors-ci.yml` ».

### Constats

| ID   | Sévérité | Emplacement                                               | Constat                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       | Proposition                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| ---- | -------- | --------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| C-39 | majeur   | §9 points 6 et 7, §10 vérification de LOT-5 et LOT-6, Q-1 | Q-1 est tranchée (Actions activé sur le fork pour LOT-6 uniquement) mais la spec garde les vérifications sur le fork conditionnelles. Le §9 point 6 prévoit aussi, sur le fork, « une PR dans le périmètre, une PR hors périmètre (AC-17), un push sur une branche (AC-18) » : le push de la branche de LOT-6 ne déclenche rien, AC-18 demande un push sur le `develop` du fork (refusé), et les cas PR demandent d'ouvrir des pull requests sur le fork, ce que la décision ne couvre pas. Un testeur qui suit la spec tenterait des push ou des PR non autorisés, ou déclarerait AC-17/AC-18 non vérifiés. LOT-6 modifie la CI partagée : sa vérification doit être exacte. | v4.2 : (1) consigner la décision au §1/§10 et retirer Q-1 ; LOT-5 dit « Actions non utilisé pour LOT-5 ». (2) Vérifications de LOT-6 sur le fork = les deux déclenchements manuels d'AC-16 (`build_lib=false`, `build_connectors` à true et à false) sur la branche de LOT-6 : sorties de `detect-changes` des deux workflows, graphe de jobs, `stream-connectors` qui tourne malgré l'échec du build de la bibliothèque, message de `robot-status` ; préciser que la livraison est de toute façon ignorée sur le fork (non discriminant). (3) Le filtre `pull_request` (dans et hors périmètre) et le cas `push` sont vérifiés par le tableau de relecture avant la fusion, puis AC-17 et AC-18 après la fusion par l'utilisatrice (AC-18 sur le push de fusion dans `develop`, AC-17 sur la première PR hors périmètre) ; les ajouter au §9 point 7. (4) En option, si l'utilisatrice l'accepte (question ci-dessous) : deux pull requests sur le fork lui-même (branche de LOT-6, et une branche jetable avec une modification sous `centreon-certified/kafka/`), fermées ensuite, pour observer AC-17 et le filtre `robot` dans le périmètre avant la fusion. |
| C-40 | mineur   | AC-22, REQ-5c                                             | REQ-5c et AC-22 arrivent dans le même lot (LOT-1b). AC-22 suggère « une copie temporaire du connecteur pilote sous un autre nom de fichier » sans dire où. Une copie hors de `centreon-certified/<dossier>/` (par exemple dans le dossier de la suite temporaire) est désormais refusée par REQ-5c : AC-22 échouerait pour une raison sans rapport avec l'extensibilité.                                                                                                                                                                                                                                                                                                      | Dans AC-22, préciser que la copie est placée à un chemin accepté par REQ-5c (par exemple `centreon-certified/splunk/<autre nom>.lua`, non commité).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| C-41 | mineur   | AC-19, AC-21b, REQ-28a                                    | REQ-28a liste des conventions vérifiables (actions épinglées par SHA avec la version en commentaire, `ubuntu-26.04`, `contents` en lecture seule, concurrence qui n'annule pas un déclenchement manuel par un autre, `timeout-minutes`), mais AC-19 et AC-21b ne vérifient que `actionlint` et `yamllint`. La règle de concurrence fait partie des constats V2 à réintégrer (C-37) ; si aucun AC ne la nomme, elle peut de nouveau être oubliée.                                                                                                                                                                                                                              | Ajouter à AC-19 (contrôle statique, sans surcoût) : actions épinglées par SHA avec la version en commentaire, `ubuntu-26.04`, `permissions: contents: read`, `timeout-minutes`, et un groupe de concurrence dont l'expression diffère pour deux déclenchements manuels sur la même branche (par exemple contient `github.run_id` pour `workflow_dispatch`).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| C-42 | mineur   | §10 règles, vérification de LOT-6                         | `add-robot-tests` porte les commits `.claude/` et `docs/robot-tests-ci/` (4a3daab, ecdd6ca). La pousser sur le fork pour LOT-6 les publierait, alors que l'utilisatrice les veut hors de la PR finale.                                                                                                                                                                                                                                                                                                                                                                                                                                                                        | Dans la vérification de LOT-6, pousser sur le fork la branche reconstruite depuis `develop` avec les seuls commits des lots (la branche d'AC-21c), pas `add-robot-tests` ; le push reste soumis à la confirmation de l'utilisatrice (`STATUS.md`).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |

### Questions à remonter à l'utilisatrice

- **PR sur le fork (C-39, point 4)** : en plus des déclenchements manuels sur la branche de LOT-6, peut-on ouvrir deux
  pull requests sur le fork lui-même (base : le `develop` du fork, fermées ensuite, rien n'est fusionné) pour vérifier
  AC-17 et le filtre de chemins `robot` avant la fusion ? Sinon, ces cas sont vérifiés par le tableau de relecture,
  puis après la fusion par toi.

## Itération 4 (spec v4, historique)

- Spec relue : v4 (`spec_EN.md`, `spec_FR.md`, 2026-12-31)
- Itération : 4 (ciblée sur le plan de livraison, section 10)
- **Verdict : À REVOIR**
- Décompte : 0 bloquant, 2 majeurs, 5 mineurs

### Fond inchangé entre la v3.2 et la v4

`HEAD` (ecdd6ca) contient la spec **v3**, pas la v3.2 : `git diff -- docs/robot-tests-ci/spec_EN.md` montre donc aussi
les changements de la v3.1 et de la v3.2. Chaque différence trouvée est soit annoncée dans l'historique, soit une
renumérotation :

- v3.1 : REQ-30 (`extra_connectors` ajouté après `published_packages`, C-30), REQ-5a et REQ-23a (chemin du connecteur
  issu des données de la suite, C-31), AC-22 (fichier de connecteur autre que celui du pilote).
- v3.2 : REQ-6 (retrait de `passive_host_checks_are_soft`), AC-13 (reformulation), AC-20 (seconde mutation), §6
  (`liblua` sur Debian).
- v4 : découpages seulement. Chaque REQ/AC découpé, une fois recombiné, redonne le texte de la v3. Deux points vérifiés
  en détail :
  - REQ-24 : les lignes `rpm -q`/`dpkg-query` des deux paquets stream connectors passent dans REQ-24c (LOT-4). L'état
    final est celui de la v3 ; avant LOT-4, seule la source `checkout` existe, et ces lignes diraient de toute façon
    « non installé ».
  - REQ-26 : « cache de couches sauf nightly et son déclenchement manuel » devient « pas de cache en nightly et en
    déclenchement manuel » (REQ-26a) plus « cache de couches sous `workflow_call` » (REQ-26b). Équivalent, puisque le
    workflow n'a que ces trois déclencheurs.
- AC-19 : la seule nouvelle formulation est la phrase sur les artefacts, déjà exigée par REQ-27 (et les citations de
  REQ-24d et REQ-27). AC-21a et AC-21b sont de nouvelles vérifications, mais elles ne font qu'appliquer REQ-1 à la fin
  de LOT-1 et de LOT-5.
- Sections 6 à 9 : seulement la renumérotation des références, la note `liblua` (v3.2), le renvoi à la section 10 et
  le dernier point de la section 9.

### Traçabilité et cohérence EN/FR

- 52 REQ et 31 AC sont définis dans chaque fichier. Chacun apparaît dans exactement une ligne du tableau du §10
  (vérifié par script : ni doublon, ni manque, ni surplus), et les listes par lot sous le tableau concordent avec lui.
- Chaque REQ a au moins un AC dans son propre lot, sauf le signalement du paquet manquant de REQ-24c (Q-2, voir plus
  bas) et REQ-24d (C-35).
- EN et FR contiennent la même séquence de 668 références `REQ`/`AC`/`LOT`/`Q` (`diff` vide). Le tableau du §10 est
  identique ; l'AC-19 FR contient la phrase sur les artefacts. Aucune divergence de sens trouvée dans les §10 et §11.

### Indépendance et ordre des lots

- LOT-1 : chaque REQ est exercée par ses AC avec la seule sortie principale (REQ-11a via la vérification « pas de
  second objet » d'AC-2, REQ-12 via AC-1a, REQ-22 et REQ-23a via AC-22). La mutation (a) d'AC-20 échoue dans le Suite
  Setup avec une seule sortie, comme annoncé.
- LOT-2 ajoute des sorties, des objets et des mots-clés au-dessus de LOT-1 ; REQ-12 est générique (« chaque sortie qui
  peut produire des payloads »), la sortie sans dédoublonnage est donc prise en compte sans modifier la logique de
  LOT-1. La non-régression est prévue (AC-10 sur trois logs).
- LOT-3 ne dépend de LOT-2 que parce qu'AC-12 exécute la suite complète ; LOT-4 a besoin des cinq images ; LOT-5 a
  besoin de `repository` et des cinq images ; LOT-6 a besoin de LOT-5, LOT-4 et de la vérification de stabilité. Ordre
  et dépendances sont cohérents.
- Les estimations de LOT-2 à LOT-6 sont plausibles (les ~70 lignes de LOT-6 dans les workflows partagés correspondent
  aux 72 lignes du premier développement consignées dans `STATUS.md`). LOT-3 peut être réduit, voir C-36.

### Taille de LOT-1 (Q-1) : recommandation

L'alternative de Q-1 n'atteint pas son but. Un aller-retour de contrôle (REQ-11a) est « un changement d'état HARD du
service de contrôle **suivi de l'attente de son payload sur la sortie X** ». Un Suite Setup de LOT-1a « avec son
aller-retour de contrôle » demande donc déjà l'injection de commande (REQ-9a), l'interrogation répétée du log, et
l'extraction et l'analyse des payloads (REQ-10). LOT-1b ne garderait que le cas de test d'AC-2 et ses vérifications de
champs : environ 50 lignes contre environ 500. La charge de relecture de LOT-1 ne bougerait pas.

Un découpage qui équilibre vraiment la charge coupe entre **environnement** et **observation** :

- **LOT-1a — environnement démarré** (~330 lignes, dont environ la moitié de configuration statique) : REQ-1, REQ-2a,
  REQ-3a, REQ-4a, REQ-5a, REQ-6, REQ-7, REQ-8, REQ-24a, et la partie configuration de REQ-10 (paramètres des sorties,
  typage numérique, vérification dans le Suite Setup de `overriding parameter: send_data_test with value: 1`). AC :
  AC-1a sans l'aller-retour de contrôle (image construite, checkout monté en lecture seule, `centengine` et `cbd`
  démarrés, pilote chargé, un cas de test de fumée, code de sortie 0, résultats et fichier de versions), AC-10, AC-21a,
  sections README prérequis / exécution / résultats.
- **LOT-1b — observation** (~200 lignes) : REQ-9a, la partie payload de REQ-10 (extraction, analyse des objets JSON
  concaténés), REQ-11a, REQ-12, REQ-14, REQ-22, REQ-23a. AC : AC-2, AC-20, AC-22, la partie aller-retour de contrôle
  d'AC-1a, sections README injection/observation et « ajout d'un connecteur ».

Chaque moitié est fonctionnelle et testable seule, et la logique la plus lourde à relire (interrogation répétée,
aller-retour, analyse, source des risques d'instabilité passés) est relue à part de la plomberie. Le coût est une
renumérotation de plus (REQ-10, AC-1a, REQ-32a/AC-23a). Si l'utilisatrice préfère ne plus modifier la spec, le repli
est de garder LOT-1 entier et de le relire en deux passes (fichiers statiques, puis script et mots-clés). Je recommande
le découpage : l'utilisatrice a demandé ce plan parce que la relecture était trop grosse, et LOT-1 est le lot qui
contient le plus de logique nouvelle.

### LOT-6 et vérifications CI sur le fork (Q-3)

Garder la partie `workflow_call` de `robot-tests.yml` dans LOT-6 est justifié : les clés de cache contiennent
`github.run_id`, un lot séparé n'aurait donc aucun AC exécutable, et LOT-6 reste petit (~120 lignes, dont ~70 dans des
fichiers partagés).

Vérifié dans le dépôt sur ce que le fork peut montrer :

- Dans `stream-connectors-ci.yml`, `detect-changes` dépend de `dependency-scan`, un workflow réutilisable de
  `centreon/security-tools` appelé sans `secrets: inherit`. Dans `stream-connectors.yml`, `detect-changes` n'utilise
  aucun secret ; `package` a besoin de `HARBOR_CENTREON_PULL_*` et des secrets GPG. Sur le fork, si `dependency-scan`
  tourne, les sorties `robot`, `lib`, `connectors`, `delivered_connectors` et `published_packages` et le graphe de
  jobs sont donc observables ; rien de ce qui suit le packaging ne l'est.
- `gh run list` sur `sdepassio/centreon-stream-connector-scripts` ne renvoie aucune exécution : Actions n'a sans doute
  jamais tourné sur le fork (désactivé par défaut sur les forks).
- `workflow_dispatch` ne fonctionne que pour un fichier de workflow présent sur la branche par défaut (`develop` sur le
  fork). `stream-connectors-ci.yml` y est, donc les déclenchements d'AC-16 avec `--ref <branche>` sont possibles ;
  `robot-tests.yml` n'y est pas (C-34).

### Constats

| ID   | Sévérité | Emplacement                                     | Constat                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             | Proposition                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| ---- | -------- | ----------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| C-32 | majeur   | §10 LOT-1, Q-1                                  | LOT-1 est estimé à ~550 lignes, presque le double de la cible, dans un plan fait parce que la relecture était trop grosse. L'alternative de Q-1 n'est pas efficace : l'aller-retour de contrôle du Suite Setup de LOT-1a demande déjà l'injection, l'interrogation répétée et l'analyse des payloads, LOT-1b ferait donc ~50 lignes.                                                                                                                                                                                                                                | Remplacer l'alternative de Q-1 par le découpage environnement / observation décrit plus haut (LOT-1a ~330, LOT-1b ~200), en découpant REQ-10, AC-1a et REQ-32a/AC-23a en conséquence, et le soumettre à l'utilisatrice comme option recommandée, avec « LOT-1 entier, relu en deux passes » comme repli.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| C-33 | majeur   | §9 point 6, §10 LOT-6, Q-3, AC-15, AC-16        | Le §9 point 6 prévoit toujours AC-15 sur « la PR qui ajoute le harness ». Avec la décision de l'utilisatrice (aucun push sur `centreon/*`), cette PR est une PR de fork, où le §8 dit que le packaging échoue et que `robot-status` est rouge : AC-15 ne peut jamais y passer, ni sur le fork. Q-3 renvoie la vérification complète « après la fusion » sans dire qui la fait, où, ni ce qu'exige alors la validation de LOT-6. Le principal risque résiduel, une régression de livraison (REQ-31), n'est alors couvert que par la revue, et la spec ne le dit pas. | Trancher Q-3 dans les §9 et §10 : (1) sur le fork, observer les sorties de `detect-changes` des deux workflows (`robot`, `connectors` avec `splunk`, `delivered_connectors` = `[]`, `published_packages` inchangé), le graphe de jobs et le message de `robot-status`, pour une PR dans le périmètre, une PR hors périmètre, un push et les deux déclenchements d'AC-16 ; prérequis : Actions activé sur le fork et `dependency-scan` qui y tourne ; (2) rendre obligatoire dans la relecture du code de LOT-6 le tableau des expressions par déclencheur (comme à l'itération 3) ; (3) consigner le reste d'AC-15/AC-16 (restauration du cache, jobs robot sur les paquets construits, artefacts, livraison ignorée) comme vérification après fusion par un mainteneur ayant accès au dépôt Centreon ; (4) écrire au §8 que REQ-31 est vérifiée par revue avant la fusion. |
| C-34 | mineur   | §10 vérification de LOT-5, AC-19                | « Déclenchement manuel sur le fork » n'est pas possible tel qu'écrit : `workflow_dispatch` exige le fichier de workflow sur la branche par défaut du fork, et Actions n'a jamais tourné sur le fork.                                                                                                                                                                                                                                                                                                                                                                | Décrire la procédure : activer Actions sur le fork, mettre `robot-tests.yml` sur le `develop` du fork (ou basculer la branche par défaut du fork sur la branche du lot le temps de la vérification), puis `gh workflow run robot-tests.yml --ref <branche>`. Les deux demandent un push sur le fork, à faire approuver par l'utilisatrice.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| C-35 | mineur   | REQ-24d dans LOT-5, AC-19                       | Sur les runners hébergés par GitHub, un `docker build` simple n'a pas de cache de couches : AC-19 « sans cache de couches Docker » est vrai sans REQ-24d. REQ-24d (options de construction supplémentaires) n'est pas observable dans LOT-5 ; son seul vrai consommateur est le cache de couches de REQ-26b dans LOT-6. Aucun AC n'observe non plus ce cache de couches (manque déjà présent en v3).                                                                                                                                                                | Déplacer REQ-24d dans LOT-6, où il sert, et y vérifier le cache de couches dans le log de construction (import du cache). Ou le garder dans LOT-5 et préciser qu'AC-19 vérifie l'option explicite « sans cache » dans le log du job.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| C-36 | mineur   | REQ-2a, REQ-2b, tailles de LOT-3 et LOT-4 (§10) | Les estimations supposent cinq Dockerfiles séparés (~45 lignes chacun dans LOT-3, puis ~15 lignes chacun dans LOT-4). REQ-2 demande une « définition » d'image par distribution, ce qui permet un Dockerfile par famille (el, deb) avec des arguments de construction (image de base, version de Centreon, format d'URL des dépôts). Cinq fichiers presque identiques coûtent plus cher à écrire, relire et maintenir.                                                                                                                                              | Indiquer au §10 que LOT-3 peut transformer le Dockerfile el9 en fichier de famille el et ajouter un fichier de famille deb avec des arguments de construction (au choix du développeur), et baisser les estimations de LOT-3 et LOT-4 le cas échéant. Aucune modification de REQ nécessaire.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |
| C-37 | mineur   | §10 LOT-1 (estimation), LOT-6                   | Les constats de revue du premier développement acceptés par l'utilisatrice en V2 (`STATUS.md`) ne sont pas repris dans le plan : validation du chemin de connecteur lu dans les données de la suite et refus des liens symboliques, avec son test (S-1, S-6, REQ-5a, LOT-1), et `permissions` sur `robot-status` (S-2, LOT-6). Ils reviendront une revue plus tard, et l'estimation de LOT-1 ne les compte pas.                                                                                                                                                     | Ajouter une ligne au §10 : les constats de V2 s'appliquent aux lots qui créent le code concerné (S-1/S-6 dans LOT-1 ou LOT-1a, S-2 dans LOT-6), et les compter dans l'estimation de LOT-1. Le coordinateur peut transmettre ces constats au développeur sans le code archivé.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| C-38 | mineur   | AC-21a, AC-21b                                  | `git diff develop --stat` liste ensemble fichiers ajoutés et modifiés : « aucune modification de fichier existant » se lit à l'œil. La branche porte aussi des fichiers `.claude/` et `docs/` absents de `develop` (commit 4a3daab) ; ce sont des ajouts, donc AC-21a à AC-21c restent vrais, mais ils seront dans la PR finale.                                                                                                                                                                                                                                    | Utiliser `git diff --diff-filter=M --name-only develop` (vide pour AC-21a et AC-21b, les deux workflows pour AC-21c). La présence de `.claude/` et `docs/robot-tests-ci/` dans la PR finale est une question pour l'utilisatrice, pas une modification de spec.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             |

### Statut des constats de l'itération 3

| ID   | Statut | Commentaire                                                                                                         |
| ---- | ------ | ------------------------------------------------------------------------------------------------------------------- |
| C-30 | résolu | REQ-30 : connecteurs supplémentaires ajoutés après le calcul de `published_packages` (v3.1).                        |
| C-31 | résolu | REQ-5a et REQ-23a : chemin du connecteur issu des définitions de sorties Lua de la suite ; AC-22 le détecte (v3.1). |

### Questions à remonter à l'utilisatrice

- **Q-1 (LOT-1)** : découper LOT-1 en « environnement » (~330 lignes) et « observation » (~200 lignes) comme recommandé
  en C-32, ou le garder entier (~550 lignes) avec une relecture en deux passes ?
- **Q-2 (signalement du paquet manquant)** : d'accord avec la proposition du rédacteur (revue plus vérification locale
  ponctuelle dans LOT-4, sans nouvel AC).
- **Q-3 (AC-15, AC-16)** : acceptes-tu qu'avant la fusion, AC-15 et AC-16 ne soient vérifiés sur le fork que jusqu'aux
  jobs de packaging, plus une revue du graphe de jobs, et que le reste (et REQ-31 en conditions réelles) soit vérifié
  après la fusion par un mainteneur du dépôt Centreon ? Qui serait-ce ?
- **Fork (LOT-5, LOT-6)** : peut-on activer Actions sur `sdepassio/centreon-stream-connector-scripts`, et pousser
  `robot-tests.yml` sur le `develop` du fork (ou basculer temporairement sa branche par défaut) pour le déclenchement
  manuel de LOT-5 ?
- **Contenu de la PR finale** : `.claude/` et `docs/robot-tests-ci/` doivent-ils faire partie de la PR qui ajoute le
  harness ?

## Itération 3 (spec v3, historique)

- Spec relue : v3 (`spec_EN.md`, `spec_FR.md`, 2026-12-30)
- Itération : 3
- **Verdict : APPROUVÉ**
- Décompte : 0 bloquant, 0 majeur, 2 mineurs

### Vérifications faites dans le dépôt

#### Second effet de bord signalé par le rédacteur (déclenchement manuel avec `build_lib=false` et `build_connectors=false`)

Confirmé dans `.github/workflows/stream-connectors-ci.yml` :

- Aujourd'hui, sur `workflow_dispatch`, `lib` = `build_lib`, `connectors` = `build_connectors`, et `ci` vaut toujours
  `true`. `stream-connectors` ne s'exécute que si `connectors` ou `lib` vaut `true` : avec les deux entrées décochées,
  aucun job de construction ne tourne.
- Avec le forçage `robot`, `stream-connectors` tournerait, avec `build_all_connectors = (ci == 'true') = true`.
  `stream-connectors-delivery` ne vérifie aujourd'hui que `stream-connectors.result == 'success'` et
  `delivered_connectors != '[]'`. `delivered_connectors` vient du filtre de chemins de `stream-connectors.yml`, qui ne
  dépend pas des entrées. Des connecteurs pourraient donc être livrés par un déclenchement où l'utilisateur n'a rien
  demandé. L'effet de bord est réel.

La correction (REQ-29) est juste et minimale :

- **Condition de livraison** « `connectors` ou `lib` vaut `true` (ou `promote_connectors`) » : aujourd'hui,
  `stream-connectors` ne tourne jamais sans `connectors` ou `lib` à `true`. Cette condition supplémentaire est donc sans
  effet dans tous les cas existants. Elle ne bloque que le nouveau cas (exécution forcée par `robot` seul).
  `promote_connectors` reste dans sa propre branche du OU : les tags ne sont pas concernés.
- **L'échec du build forcé de la bibliothèque ne bloque `stream-connectors` que si `lib` vaut `true`** : même résultat
  qu'aujourd'hui quand `lib` vaut `true`. Quand `lib` vaut `false`, le job de la bibliothèque ne tournait pas avant
  (résultat `skipped`, non bloquant). Ne pas bloquer sur son échec conserve donc le comportement actuel du build des
  connecteurs existant.
- **Livraison de la bibliothèque** : `deliver_lib` exige `build_lib` en déclenchement manuel, et `lib_code` sur PR et
  push. Une bibliothèque construite uniquement pour `robot` (déclenchement manuel avec `build_lib=false`, ou PR sans
  `lib_code`) a `deliver_lib = false`. `stream-connectors-lib-delivery` reste ignoré. Aucune modification n'est
  nécessaire, et la spec n'en fait aucune.

#### Aucun changement de livraison quand aucun fichier robot n'est touché

Cas par cas, avec les expressions de REQ-29 :

| Déclencheur                                                      | `robot` | Résultat                                                                                                                                                                                                                                             |
| ---------------------------------------------------------------- | ------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| PR hors du filtre robot                                          | `false` | Conditions identiques à aujourd'hui. `use_local_lib` : le job de la bibliothèque ne tourne que si `lib` vaut `true`, donc `lib == 'true' && success` équivaut à `success`. La condition de livraison est sans effet. Même `extra_connectors` (`[]`). |
| Push `develop` / `master`                                        | `false` | Même raisonnement, graphe et livraison identiques (AC-18).                                                                                                                                                                                           |
| Tag de release                                                   | `false` | `lib`/`connectors` = `false`, constructions ignorées comme aujourd'hui. Livraisons via `promote_lib` / `promote_connectors`, inchangées.                                                                                                             |
| Déclenchement manuel `build_lib=true`                            | `true`  | Bibliothèque déjà construite, `use_local_lib` et livraison inchangés. `splunk` fait déjà partie des connecteurs (`build_all_connectors`).                                                                                                            |
| Déclenchement manuel `build_lib=false`, `build_connectors=true`  | `true`  | Bibliothèque forcée mais `use_local_lib = false` (comme aujourd'hui, où le job était ignoré). Son échec ne bloque pas. `deliver_lib = false`. Livraison des connecteurs identique (AC-16).                                                           |
| Déclenchement manuel `build_lib=false`, `build_connectors=false` | `true`  | Nouvelles constructions (bibliothèque et tous les connecteurs, coût signalé au §8), rien n'est livré (AC-16).                                                                                                                                        |

Les seuls effets visibles hors des jobs robot sont signalés au §8 : les jobs de packaging et `test-packages` forcés
peuvent rendre `ci-status` rouge, un déclenchement manuel construit toujours tout, et le cas des PR de forks. La
livraison est inchangée pour chaque déclencheur : REQ-31 est respectée.

#### Autres vérifications

- **Cohérence EN/FR** : 32 REQ et 23 AC dans les deux fichiers. La séquence des références REQ/AC/C/Q est identique
  (`diff` vide). Les chaînes et valeurs (`robot tests skipped: a packaging job failed`, 30 s, `0 2 * * *`, 60 min)
  sont identiques. REQ-29 concorde entre EN et FR.
- **Faits du §1** : les clés de cache, `path: ./*.<package_extension>`, le sens de `use_local_lib` (`lib_cache_key`
  vide quand il vaut `false`) et les règles de livraison en déclenchement manuel correspondent à
  `stream-connectors.yml` et `stream-connectors-ci.yml`.

### Statut des constats de l'itération 2

| ID   | Statut                  | Commentaire                                                                                                                                                                                                                                                                                                                                                   |
| ---- | ----------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| C-18 | résolu                  | Aller-retour défini par sortie (REQ-11). REQ-12 couvre chaque sortie qui peut produire des payloads. AC-5 se synchronise sur la sortie sans dédoublonnage, pour N et pour le compte final. REQ-21/AC-9 : attente active pour la ligne de log, absence de payload vraie par construction.                                                                      |
| C-19 | résolu                  | `use_local_lib` restreint à `lib == 'true'` (REQ-29, REQ-31). AC-16 remplacé par le cas du déclenchement manuel, qui teste les deux sous-cas. Le second effet de bord est corrigé (voir plus haut).                                                                                                                                                           |
| C-20 | refus accepté (partiel) | REQ-23 est désormais exacte et liste les quatre endroits (suite, liste des paquets, filtre + `extra_connectors`, restauration par clé). Le README doit les décrire (REQ-32, AC-23). La partie majeure, une affirmation fausse, est corrigée. Le refus de la liste JSON unique pour un seul connecteur est justifié (YAGNI). Voir C-31 pour un point manquant. |
| C-21 | résolu                  | REQ-3 : mêmes dépôts que `test-packages`, dépendances Lua explicites seulement pour `checkout`.                                                                                                                                                                                                                                                               |
| C-22 | résolu                  | REQ-26 : même version d'`actions/cache/restore` et même `path`.                                                                                                                                                                                                                                                                                               |
| C-23 | résolu                  | §8 (effet sur `ci-status`, PR de forks) et REQ-32.                                                                                                                                                                                                                                                                                                            |
| C-24 | résolu                  | Message explicite de `robot-status` (REQ-29), §8.                                                                                                                                                                                                                                                                                                             |
| C-25 | résolu                  | REQ-7 (aucun fichier de file d'attente ou de rétention conservé), §8.                                                                                                                                                                                                                                                                                         |
| C-26 | résolu                  | REQ-5 : paquets épinglés sur `unstable`. AC-14 et §6 concordent.                                                                                                                                                                                                                                                                                              |
| C-27 | résolu                  | Scan retiré de REQ-28, hors périmètre au §3.                                                                                                                                                                                                                                                                                                                  |
| C-28 | résolu                  | SHA-256 retiré, fichier de versions = `rpm -q`/`dpkg-query` plus noms de fichiers. AC-23 fusionné.                                                                                                                                                                                                                                                            |
| C-29 | résolu                  | REQ-5 (dernière couche), REQ-26 (backend laissé libre), §8 (quota).                                                                                                                                                                                                                                                                                           |

### Constats

| ID   | Sévérité | Emplacement                       | Constat                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       | Proposition                                                                                                                                                                                                                                                                                       |
| ---- | -------- | --------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| C-30 | mineur   | REQ-30 (`published_packages`)     | REQ-30 ne dit pas si `extra_connectors` est ajouté avant ou après le calcul de `published_packages`. Sur une PR qui modifie la bibliothèque sans modifier de connecteur (`lib` = `robot` = `true`, `build_all_connectors=false`, `test_published_connectors=true`) : si `splunk` est ajouté d'abord à `unique_folders`, il sort de `published_packages`, et son test « paquet publié contre nouvelle bibliothèque » est remplacé par le test du paquet construit à partir du même code. S'il est ajouté après, `splunk` est testé des deux façons. Les deux sont acceptables, mais « rien d'autre ne change » n'est pas tout à fait vrai dans le premier cas. | Le préciser en une ligne dans REQ-30. Le plus simple : ajouter les connecteurs supplémentaires à `connectors` uniquement, après le calcul de `published_packages`, pour que la liste des paquets publiés reste exactement celle d'aujourd'hui.                                                    |
| C-31 | mineur   | REQ-5 (source `checkout`), REQ-23 | Avec la source `checkout`, le connecteur est monté « vers `/usr/share/centreon-broker/lua/` ». REQ-23 interdit toute modification de la logique du script pour un nouveau connecteur. Rien ne dit comment le script sait quel(s) fichier(s) de connecteur monter : toute l'arborescence `centreon-certified/` aplatie, un chemin donné dans les définitions de sorties Lua de la suite, ou le fichier du pilote écrit dans le code (ce qui contredirait REQ-23). AC-22 peut passer avec une seconde suite qui réutilise le pilote : il ne révélerait pas ce point.                                                                                            | Préciser dans REQ-5 que les fichiers à monter viennent des données de la suite (par exemple le chemin du connecteur dans les définitions de sorties Lua), ou que tous les connecteurs apiv2 du checkout sont montés. Ajouter ce point à la section « ajouter un connecteur » du README si besoin. |

### Taille et simplicité

La v3 est plus courte que la v2 sur les parties sur-spécifiées (SHA-256, scan, AC-23). Le câblage CI reste le minimum
imposé par la décision de l'utilisateur « paquets de la PR construits dans l'exécution ». Il ne reste aucune
configurabilité spéculative.

### Questions à remonter à l'utilisateur

Aucune. Les deux constats mineurs peuvent être corrigés par le rédacteur ou pendant l'implémentation, sans décision de
l'utilisateur.
