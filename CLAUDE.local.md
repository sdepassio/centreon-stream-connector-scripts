# Harness local CTOR-1382 (non commité)

Ticket : CTOR-1382, ajout de tests Robot Framework pour les stream connectors.
Branche : `CTOR-1382-ajouter-des-tests-robots-pour-les-stream-connectors`, rebasée sur
`develop` le 2026-12-23. Sauvegarde de l'état précédent : `backup/CTOR-1382-pre-rebase`.
L'ancienne copie poussée, `origin/add_robot_tests`, est obsolète : ne jamais faire de force push dessus.

## Règles

- Ne jamais pousser ni ouvrir de PR sans demande explicite. Commits en local uniquement, jamais de `--no-verify`.
- Code et commentaires en anglais. La documentation va dans deux fichiers séparés, `_EN.md` et `_FR.md`.
- Tout lancer dans Docker, ne rien installer sur l'hôte (macOS, donc sed version BSD).
- Ne jamais indexer `.claude/`, `CLAUDE.local.md` ni `docs/CTOR-1382/`.
- Les modifications du code Lua des connecteurs vont dans des commits dédiés, et si possible dans une PR à part.

## Harness de tests

- Architecture et pièges : `tests/robot/README_FR.md`. À lire avant de toucher au harness.
- Construire l'image d'une distribution : `cd tests/robot && docker compose build robot-tests` (el9).
  Les autres services s'appellent `robot-tests-<distrib>`.
- Lancer les tests : `tests/robot/run.sh <distrib|all> [fichier-de-suite]`.
- Résultats : `tests/robot/results/<distrib>/` (`output.xml`, `log.html`).
- Baseline el9 au 2026-12-23 : 67 tests réussis sur 80. Les échecs connus concernent bigquery, graphite-metrics et splunk-metrics.

## Pipeline d'agents (`.claude/agents/`)

Les agents s'enchaînent dans cet ordre :

1. sc-researcher, puis sc-spec-writer, puis **validation par l'utilisatrice**.
2. sc-planner, puis **validation par l'utilisatrice**.
3. Une boucle sc-developer → sc-tester → sc-reviewer, de 3 tours au maximum. Elle s'arrête quand la relecture ne remonte plus aucun point bloquant.

Les agents se passent leur travail par des fichiers dans `docs/CTOR-1382/<sujet>/` :
`study_*`, `spec_*`, `plan_*` et `test-report_*`. Les relectures vont dans `review/CTOR-1382-<sujet>_*`.
