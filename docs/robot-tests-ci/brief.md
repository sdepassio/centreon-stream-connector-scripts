# Brief — robot-tests-ci

Résumé du besoin issu de la discussion avec l'utilisateur (2026-12-30). Pas de ticket Jira.

## Besoin

Développer des tests fonctionnels Robot Framework pour les stream connectors du dépôt, et les
intégrer à la CI GitHub Actions.

## Décisions de cadrage

- **Point de départ : de zéro.** Le harness est conçu sans s'appuyer sur des travaux antérieurs
  d'autres branches.
- **Périmètre de la première livraison : un connecteur pilote**,
  `centreon-certified/splunk/splunk-events-apiv2.lua`. Le harness doit valider l'approche et la CI ;
  les autres connecteurs viendront dans des itérations suivantes (le harness doit donc permettre
  d'en ajouter facilement, sans sur-conception).
- **Environnement de test : vrai centreon-engine + centreon-broker**, installés depuis les dépôts
  Centreon dans des images Docker. Pas de simulation de broker.
- **Distributions : toutes les distributions packagées par le projet**, sur PR comme en nightly.
- **Déclenchement CI : à chaque pull request et en exécution planifiée (nightly).**

## Attendus

- Envoyer différents types d'événements au connecteur et vérifier le contenu réellement formaté et
  envoyé par celui-ci.
- Exécutable en local dans Docker comme en CI.
- Documentation du harness (comment lancer, comment ajouter un connecteur) en anglais et en français.
