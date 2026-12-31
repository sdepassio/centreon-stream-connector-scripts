# robot-tests-ci — Tests Robot Framework des stream connectors et intégration CI

Phase courante : 1 (découpage en lots de la spec) — redéveloppement par lots
Branche : add-robot-tests

## Journal

- 2026-12-30 — Phase 0 — cadrage avec l'utilisateur, `brief.md` rédigé.
- 2026-12-30 — Phase 1 — spec-redacteur : spec v1 produite (26 REQ, 18 AC, 8 questions ouvertes Q-1..Q-8).
- 2026-12-30 — Phase 1 — spec-critique lancé sur la v1 (itération 1) ; Q-1..Q-8 soumises à l'utilisateur.
- 2026-12-30 — Phase 1 — spec-critique : v1 À REVOIR (1 bloquant C-1, 6 majeurs C-2..C-7, 10 mineurs). Distributions confirmées (el8, el9, el10, bookworm, trixie). En attente des réponses de l'utilisateur (Q-1..Q-8, C-1, C-7) avant la révision v2.
- 2026-12-30 — Phase 1 — spec-redacteur : spec v2 (32 REQ, 24 AC), C-1..C-17 tous acceptés ; modifie désormais `stream-connectors-ci.yml` et `stream-connectors.yml` ; 7 nouvelles questions (Q-1..Q-7 v2) soumises à l'utilisateur.
- 2026-12-30 — Phase 1 — spec-critique lancé sur la v2 (itération 2).
- 2026-12-30 — Phase 1 — spec-critique : v2 À REVOIR (0 bloquant, 3 majeurs C-18..C-20, 9 mineurs). C-1..C-17 résolus. D'accord avec les décisions Q-1..Q-7 v2 sous conditions (C-19, C-26, C-23).
- 2026-12-30 — Phase 1 — spec-redacteur lancé pour la v3 (itération 3, dernière avant escalade).
- 2026-12-30 — Phase 1 — spec-redacteur : spec v3 (32 REQ, 23 AC), C-18..C-29 acceptés sauf C-20 en partie (liste JSON unique refusée) ; second effet de bord de livraison trouvé et traité (REQ-29, AC-16) ; aucune question ouverte.
- 2026-12-30 — Phase 1 — spec-critique lancé sur la v3 (itération 3).
- 2026-12-30 — Phase 1 — spec-critique : v3 APPROUVÉE (0 bloquant, 0 majeur, 2 mineurs C-30, C-31). Second effet de bord et sa correction vérifiés. En attente de la validation V1.
- 2026-12-30 — Phase 1 — V1 obtenue ; spec-redacteur : v3.1 (C-30, C-31 intégrés, diff vérifié par le coordinateur : REQ-5, REQ-23, REQ-30, AC-22 seulement).
- 2026-12-30 — Phase 2 — testeur lancé en mode préparation (itération 1).
- 2026-12-30 — Phase 2 — testeur : test-plan EN/FR + suite pilote (9 tests Robot, lua_outputs.json) ; rouge confirmé en dryrun (ressource harness absente) ; AC-1..AC-23 tous couverts (Robot, procédures locales L-1..L-7, procédures CI C-1..C-5, statiques S-1..S-4).
- 2026-12-30 — Phase 2 — developpeur lancé en TDD (itération 1), boucle sur el9 puis les 4 autres distributions.
- 2026-12-30 — Phase 2 — developpeur : harness implémenté ; 9/9 sur les 5 distributions (checkout), 9/9 sur el9 et bookworm (packages, repository) ; 6 écarts signalés (passive_host_checks_are_soft, AC-20, AC-13, liblua deb, double écriture de `connectors`, lecture sed de lua_outputs.json).
- 2026-12-30 — Phase 3 — relecteur-code et securite lancés en parallèle (itération 1).
- 2026-12-30 — Phase 3 — securite : APPROVED (0 critical/high/medium, 5 low S-1..S-5 ; S-1 chemin de connecteur non validé dans run.sh en local, S-2 `permissions` manquant sur robot-status).
- 2026-12-30 — Phase 3 — relecteur-code : APPROVED (0 bloquant/majeur, 9 mineurs R-1..R-9, 2 nits) ; el9 9/9 revérifié ; workflows : livraison inchangée revérifiée par simulation. Écarts 1-3 = reformulation de spec à soumettre. Validation V2 en attente.
- 2026-12-30 — Phase 3 — V2 obtenue ; spec-redacteur lancé pour la v3.2 (4 écarts), developpeur lancé sur S-1, S-2, R-1, R-2, R-3, R-4, R-8, R-9, R-11, S-5 (itération 2).
- 2026-12-30 — Phase 3 — spec-redacteur : spec v3.2 produite (REQ-6, AC-13, AC-20, note liblua §6, changelog) ; 32 REQ, 23 AC, vérifié.
- 2026-12-30 — Phase 3 — developpeur : 11 constats corrigés (nouveau test tests/robot/run_test.sh pour S-1, rouge puis vert) ; 9/9 sur les 5 distributions (checkout), suite el9 93 s ; linters sans nouveau constat. Vérifié par le coordinateur : run_test.sh vert dans Docker, une seule écriture de `connectors`, modules/ intact. Revues itération 2 lancées.
- 2026-12-30 — Phase 3 — relecteur-code itération 2 : APPROVED ; R-1..R-4, R-8, R-9, R-11 résolus ; nouveaux R-12 (mineur, run_test.sh non documenté) et R-13 (nit) ; recommande de documenter run_test.sh sans l’ajouter à la CI.
- 2026-12-30 — Phase 3 — securite itération 2 : APPROVED (0 critical/high/medium) ; S-1, S-2, S-5 corrigés ; nouveau S-6 (low : lien symbolique sur le dossier centreon-certified lui-même non refusé, reliquat de S-1). developpeur relancé sur S-6, R-12, R-13 (itération 3, compléments de S-1).
- 2026-12-30 — Phase 3 — developpeur itération 3 : S-6 (refus du lien symbolique sur centreon-certified), R-12 (run_test.sh documenté), R-13 corrigés ; vérifié par le coordinateur (run_test.sh 6/6 dans Docker). Phase 3 close.
- 2026-12-30 — Phase 4 — testeur lancé en mode validation, procédures locales et statiques ; procédures CI en attente de l’accord de l’utilisateur pour un push.
- 2026-12-31 — Phase 4 — testeur arrêté par le coordinateur avant son rapport : l'utilisateur demande de découper le développement (relecture trop grosse). Circuit des agents mis à jour pour livrer lot par lot.
- 2026-12-31 — Développement monolithique archivé sur la branche locale `wip/robot-tests-ci-monolithe` (70c6d89, non poussée : code, plan de test, revues, rapport de test partiel) ; `add-robot-tests` revenue à ecdd6ca + spec v3.2 et STATUS. spec-redacteur lancé pour la v4 (plan de livraison en 6 lots).
- 2026-12-31 — Phase 1 — spec-redacteur : spec v4 (52 REQ, 31 AC, §10 Delivery plan en 6 lots ; LOT-1 ~550 lignes) ; Q-1..Q-3 v4 soumises à l’utilisateur ; spec-critique lancé (itération 4, ciblée sur le découpage).
- 2026-12-31 — Phase 1 — spec-critique itération 4 : v4 À REVOIR (0 bloquant, 2 majeurs C-32 découpage de LOT-1, C-33 vérification AC-15/AC-16 ; 5 mineurs C-34..C-38). Questions soumises à l’utilisateur.
- 2026-12-31 — Phase 1 — spec-redacteur lancé pour la v4.1 (C-32..C-38, corrections acceptées en V2 à réintégrer dans la spec).
- 2026-12-31 — Phase 1 — spec-redacteur : spec v4.1 (55 REQ, 35 AC, 7 lots, C-32..C-38 acceptés, corrections V2 réintégrées) ; Q-1 tranchée ; spec-critique lancé (itération 5).
- 2026-12-31 — Phase 1 — spec-critique itération 5 : v4.1 À REVOIR (0 bloquant, 1 majeur C-39 : vérifications sur le fork à aligner sur la décision Q-1 ; 3 mineurs C-40..C-42). C-32..C-38 résolus.
- 2026-12-31 — Phase 1 — spec-redacteur lancé pour la v4.2 (C-39..C-42).
- 2026-12-31 — Phase 1 — spec-redacteur : spec v4.2 (55 REQ, 35 AC ; C-39..C-42 acceptés ; une branche par lot `robot-tests/lot-<n>`) ; Q-2/Q-3 v4.2 soumises à l'utilisateur. Commits bde9caa (.claude) et 6569786 (docs) poussés sur `sdepassio/add-robot-tests`. Worktree `../centreon-stream-connector-scripts-lots` créé sur `robot-tests/lot-1a` (depuis origin/develop be9d6bf, sans suivi amont).

## Décisions de l'utilisateur

- Pas de ticket : identifiant `robot-tests-ci`.
- Repartir de zéro (ne pas réutiliser les travaux d'autres branches).
- Pilote : `splunk-events-apiv2.lua`, les autres connecteurs plus tard.
- Vrai centreon-engine + centreon-broker (paquets Centreon dans Docker).
- Toutes les distributions packagées, sur PR et en nightly.
- CI : à chaque PR + exécution planifiée.
- (2026-12-30, réponses aux questions de la spec v1)
  - Q-1 : observation via `send_data_test` seul ; récepteur HTTP dans une itération ultérieure.
  - Q-2 : PR → paquets construits dans la même exécution CI (code de la PR) ; nightly → paquets
    stream-connectors publiés dans les dépôts de paquets Centreon.
  - Q-3 : canal `stable` sur les PR, `unstable` en nightly.
  - Q-4 / C-7 : filtre de chemins au niveau des jobs (modèle `detect-changes` + job de statut de
    `stream-connectors-ci.yml`), pas dans `on.paths` ; nightly et manuel lancent tout.
  - Q-5 : images construites à chaque job avec cache Docker.
  - Q-6 : pas de check obligatoire au départ.
  - Q-7 : notifications GitHub par défaut.
  - Q-8 : nightly à 02:00 UTC sur `develop`.
  - C-1 : prouver `hard_only` explicitement (sortie de test supplémentaire avec dédoublonnage désactivé).
- (2026-12-30, réponses aux questions de la spec v2 — « ok pour tout », propositions du rédacteur retenues)
  - Q-1 v2 : nightly sur `unstable` + `stable`, dépôt d'origine de chaque paquet consigné dans les résultats.
  - Q-2 v2 : paquets publiés testés en nightly = canal `unstable` du dépôt `plugins`.
  - Q-3 v2 : modification de `stream-connectors-ci.yml` et `stream-connectors.yml` acceptée.
  - Q-4 v2 : images construites sans cache en nightly.
  - Q-5 v2 : surcoût sur les PR du périmètre robot accepté.
  - Q-6 v2 : déclenchement manuel de `stream-connectors-ci.yml` lance toujours les jobs robot.
  - Q-7 v2 : source `checkout` par défaut en local.
- **2026-12-30 — Validation V1 : spec v3 validée**, sous réserve d'intégrer les mineurs C-30
  (`extra_connectors` ajouté après le calcul de `published_packages`) et C-31 (en source
  `checkout`, le chemin du connecteur vient des données de la suite). v3.1 sans nouveau tour de challenge.

- **2026-12-30 — Validation V2 : code validé**, avec :
  - les 4 écarts acceptés, à intégrer en spec v3.2 : retrait de `passive_host_checks_are_soft`
    (REQ-6) ; mutation de `service_description` ajoutée à la vérification d'AC-20 (L-6) ; AC-13
    reformulé (« ni la bibliothèque ni un connecteur du checkout n'est monté ») ; note `liblua` deb
    (à signaler à l'équipe packaging centreon-collect) ;
  - corrections : S-1, S-2, R-1, R-2, R-3, R-4, R-9, S-5 + R-8 (README), R-11 ;
  - laissés en l'état : R-5, R-6, R-7, R-10, S-3, S-4.

- **2026-12-30 — CI de la phase 4** : aucun push sur `centreon/*`. Vérification CI sur le fork
  `sdepassio/centreon-stream-connector-scripts` uniquement (robot-tests.yml en source `repository`
  et contrôles statiques ; le packaging y échouera faute de secrets).
- **2026-12-31 — Découpage** : la relecture du développement monolithique (~1 850 lignes) est trop
  grosse. On **refait le développement par incréments**, avec le circuit complet à chaque lot, en
  6 lots : LOT-1 socle local el9 + 1 test ; LOT-2 les 8 autres tests de la suite ; LOT-3 les 4
  autres distributions ; LOT-4 sources `packages` / `repository` ; LOT-5 `robot-tests.yml` seul
  (nightly + manuel) ; LOT-6 branchement sur les PR (`stream-connectors-ci.yml`,
  `stream-connectors.yml`). Le circuit des agents passe en livraison par lots pour tous les
  développements futurs.
- **2026-12-31 — Réponses sur la spec v4** :
  - Q-1 / C-32 : coupe du challenger, LOT-1a « environnement démarré » puis LOT-1b « observation ».
  - Q-3 / C-33 : proposition du challenger acceptée ; l'utilisateur vérifie lui-même AC-15/AC-16
    après fusion (première PR et premier nightly sur centreon).
  - C-34 : pas d'activation d'Actions ni de push sur le `develop` du fork ; LOT-5 vérifié en local
    (revue, contrôles statiques), exécution réelle après fusion.
  - PR finale vers centreon : ni `.claude/` ni `docs/robot-tests-ci/` ; les commits de lots ne
    doivent toucher que le harness et la CI (branche de PR reconstruite depuis `develop`).
  - Q-2 : proposition du rédacteur confirmée par l’utilisateur (vérification de REQ-24c en revue et essai local).
- **2026-12-31 — Q-1 v4.1** : GitHub Actions activé sur le fork pour le LOT-6 uniquement (push de
  la branche du LOT-6 sur le fork, confirmation demandée au moment du push).
- **2026-12-31 — C-39** : sur le fork, lancements manuels d'AC-16 sur la branche du LOT-6 **et**
  deux PR ouvertes sur le fork lui-même (base : son `develop`), fermées sans fusion, pour vérifier
  AC-17 et le filtre `robot` avant fusion (confirmation demandée au moment de les ouvrir). AC-18
  vérifié après fusion par l'utilisateur (push de fusion dans `develop`).
- **2026-12-31 — Branches** : une branche par lot, chacune créée depuis la branche du lot
  précédent (LOT-1a depuis `develop`), ne contenant que le harness, la CI et les README. Les
  documents de travail (`docs/robot-tests-ci/`, `.claude/`) restent sur `add-robot-tests` du fork,
  jamais poussés sur centreon. Règle ajoutée au skill coordinateur.
- **2026-12-31 — Réponses sur la spec v4.2** :
  - Q-2 : les deux PR de vérification sur le fork ont pour base `robot-tests/lot-6`.
  - Q-3 : **aucune PR sur le dépôt officiel centreon** ; on ne travaille que sur le fork. Les
    branches de lots sur le fork sont le livrable ; une éventuelle intégration dans centreon est hors
    de ce travail.
  - V1 de la v4.2 : l'utilisateur demande d'abord une relecture du challenger.
- 2026-12-31 — Phase 1 — spec-redacteur : spec v4.3 (Q-2, Q-3 intégrées ; vérifications « après fusion » devenues hors périmètre) ; spec-critique lancé (itération 6).
- 2026-12-31 — Phase 1 — spec-critique itération 6 : v4.3 APPROUVÉE (0 bloquant/majeur, 3 mineurs C-43..C-45). V1 en attente.
- 2026-12-31 — Session mise en pause par l’utilisateur, V1 de la v4.3 toujours en attente.

## Points ouverts

- Validation V1 de la spec v4.3 (approuvée par spec-critique, itération 6) en attente, avec
  intégration proposée des mineurs C-43 (base de comparaison des AC-21), C-44 (statut des AC hors
  périmètre dans LOT-6) et C-45 (push de chaque branche de lot sur le fork après validation).
- Vérifications hors périmètre (AC-15, fin d'AC-16, AC-18, cache de couches, exécution réelle de
  LOT-5, REQ-31) : à faire seulement si le code est intégré un jour dans centreon.

## Pour reprendre

1. Relancer `/coordinateur robot-tests-ci` et lire ce fichier.
2. Documents dans la copie principale (branche `add-robot-tests`) ; code des lots dans le worktree
   `../centreon-stream-connector-scripts-lots` (branche `robot-tests/lot-1a`, puis une branche par lot).
3. Après V1 : LOT-1a (testeur en préparation, puis développeur en TDD, revues, V2, validation, V3,
   commit sur la branche du lot).
