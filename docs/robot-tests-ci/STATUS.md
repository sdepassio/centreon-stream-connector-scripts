# robot-tests-ci — Tests Robot Framework des stream connectors et intégration CI

Phase courante : 1 (spécification) — validation V1 en attente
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

## Points ouverts

- **Validation V1 en attente** : la spec v3 a été présentée à l'utilisateur le 2026-12-30.
  Proposition du coordinateur : faire intégrer les deux mineurs C-30 et C-31 par `spec-redacteur`
  (v3.1, sans nouveau tour de challenge), puis passer en phase 2. Pas encore de réponse.
  - C-30 (REQ-30) : ajouter `extra_connectors` **après** le calcul de `published_packages`.
  - C-31 (REQ-5/REQ-23) : en source `checkout`, le chemin du connecteur à monter vient des
    données de la suite (pas de chemin en dur dans le script).

## Pour reprendre

1. Relancer `/coordinateur robot-tests-ci` : lire ce fichier, puis reposer la question V1 à
   l'utilisateur.
2. Après V1 : phase 2 (`testeur` en mode préparation, puis `developpeur` en TDD).
3. Rien n'est commité : `docs/robot-tests-ci/` est non suivi dans git.
