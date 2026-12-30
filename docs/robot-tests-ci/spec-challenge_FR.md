# Challenge de spécification — robot-tests-ci

- Spec relue : v3 (`spec_EN.md`, `spec_FR.md`, 2026-12-30)
- Itération : 3
- **Verdict : APPROUVÉ**
- Décompte : 0 bloquant, 0 majeur, 2 mineurs

## Vérifications faites dans le dépôt

### Second effet de bord signalé par le rédacteur (déclenchement manuel avec `build_lib=false` et `build_connectors=false`)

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

### Aucun changement de livraison quand aucun fichier robot n'est touché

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

### Autres vérifications

- **Cohérence EN/FR** : 32 REQ et 23 AC dans les deux fichiers. La séquence des références REQ/AC/C/Q est identique
  (`diff` vide). Les chaînes et valeurs (`robot tests skipped: a packaging job failed`, 30 s, `0 2 * * *`, 60 min)
  sont identiques. REQ-29 concorde entre EN et FR.
- **Faits du §1** : les clés de cache, `path: ./*.<package_extension>`, le sens de `use_local_lib` (`lib_cache_key`
  vide quand il vaut `false`) et les règles de livraison en déclenchement manuel correspondent à
  `stream-connectors.yml` et `stream-connectors-ci.yml`.

## Statut des constats de l'itération 2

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

## Constats

| ID   | Sévérité | Emplacement                       | Constat                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       | Proposition                                                                                                                                                                                                                                                                                       |
| ---- | -------- | --------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| C-30 | mineur   | REQ-30 (`published_packages`)     | REQ-30 ne dit pas si `extra_connectors` est ajouté avant ou après le calcul de `published_packages`. Sur une PR qui modifie la bibliothèque sans modifier de connecteur (`lib` = `robot` = `true`, `build_all_connectors=false`, `test_published_connectors=true`) : si `splunk` est ajouté d'abord à `unique_folders`, il sort de `published_packages`, et son test « paquet publié contre nouvelle bibliothèque » est remplacé par le test du paquet construit à partir du même code. S'il est ajouté après, `splunk` est testé des deux façons. Les deux sont acceptables, mais « rien d'autre ne change » n'est pas tout à fait vrai dans le premier cas. | Le préciser en une ligne dans REQ-30. Le plus simple : ajouter les connecteurs supplémentaires à `connectors` uniquement, après le calcul de `published_packages`, pour que la liste des paquets publiés reste exactement celle d'aujourd'hui.                                                    |
| C-31 | mineur   | REQ-5 (source `checkout`), REQ-23 | Avec la source `checkout`, le connecteur est monté « vers `/usr/share/centreon-broker/lua/` ». REQ-23 interdit toute modification de la logique du script pour un nouveau connecteur. Rien ne dit comment le script sait quel(s) fichier(s) de connecteur monter : toute l'arborescence `centreon-certified/` aplatie, un chemin donné dans les définitions de sorties Lua de la suite, ou le fichier du pilote écrit dans le code (ce qui contredirait REQ-23). AC-22 peut passer avec une seconde suite qui réutilise le pilote : il ne révélerait pas ce point.                                                                                            | Préciser dans REQ-5 que les fichiers à monter viennent des données de la suite (par exemple le chemin du connecteur dans les définitions de sorties Lua), ou que tous les connecteurs apiv2 du checkout sont montés. Ajouter ce point à la section « ajouter un connecteur » du README si besoin. |

## Taille et simplicité

La v3 est plus courte que la v2 sur les parties sur-spécifiées (SHA-256, scan, AC-23). Le câblage CI reste le minimum
imposé par la décision de l'utilisateur « paquets de la PR construits dans l'exécution ». Il ne reste aucune
configurabilité spéculative.

## Questions à remonter à l'utilisateur

Aucune. Les deux constats mineurs peuvent être corrigés par le rédacteur ou pendant l'implémentation, sans décision de
l'utilisateur.
