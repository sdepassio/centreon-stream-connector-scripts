# Replay du statut après une plage de maintenance

**Ticket :** CTOR-2043  
**Périmètre :** `sc_event`, `sc_storage`, tous les stream connectors de type événement

---

## Vue fonctionnelle

### Problème

Quand un hôte ou un service entre en plage de maintenance (downtime), les stream connectors configurés avec `in_downtime=0` ignorent silencieusement toutes les alertes de cet objet. C'est le comportement attendu : le système cible (PagerDuty, ServiceNow, Datadog, etc.) n'est pas notifié pendant la maintenance.

Cependant, si le statut de l'objet **change** pendant la maintenance (par exemple, un service passe de `OK` à `CRITICAL`), le connector n'a aucun moyen de le communiquer. Quand la maintenance se termine, le système cible ignore l'état dégradé et aucune alerte n'est jamais envoyée.

### Solution

Cette évolution ajoute un replay automatique du statut à la fin de la maintenance :

1. **Quand la maintenance démarre**, le statut courant de l'hôte ou du service est enregistré.
2. **Pendant la maintenance**, si le statut change par rapport à la valeur enregistrée à l'étape 1, le dernier événement est stocké. Si le statut revient à sa valeur d'origine, l'événement stocké est supprimé.
3. **Quand la maintenance se termine**, si un événement de changement de statut a été stocké, il est rejoué via le pipeline de traitement normal du connector. Le système cible est notifié de l'état réel exactement une fois.

### Comportements clés

| Scénario | Résultat |
|---|---|
| Statut inchangé pendant la maintenance | Aucun événement envoyé à la fin |
| Statut changé puis revenu à l'état initial | Aucun événement envoyé à la fin |
| Statut changé, encore dégradé à la fin de la maintenance | Un seul événement envoyé à la fin |
| `in_downtime` ≠ 0 (les événements en maintenance sont acceptés) | Fonctionnalité inactive, comportement inchangé |

Le replay envoie **un seul événement** — le dernier changement d'état enregistré. Il n'y a pas de flood d'événements accumulés.

---

## Vue technique

### Fichiers modifiés

| Fichier | Modification |
|---|---|
| `modules/centreon-stream-connectors-lib/sc_storage.lua` | Nouveaux patterns de clés valides pour les objets en maintenance |
| `modules/centreon-stream-connectors-lib/sc_event.lua` | Détection début/fin de maintenance, stockage et replay d'événements |
| Tous les connectors événement sous `centreon-certified/` | Enregistrement du handler dans `init()` |

---

### `sc_storage.lua`

Deux nouveaux patterns de clés acceptés ont été ajoutés à la liste des clés valides :

```lua
"downtime_host_%d+"          -- ex. downtime_host_42
"downtime_service_%d+_%d+"   -- ex. downtime_service_42_99
```

Ces clés conservent l'état de maintenance d'un hôte ou service donné entre les redémarrages de broker, via le backend de stockage persistant.

---

### `sc_event.lua`

#### Nouvelle fonction : `sc_event.set_pending_event_handler(handler)`

Fonction au niveau du module qui enregistre un callback. Ce callback est invoqué par la bibliothèque quand un événement en attente doit être dispatché (c'est-à-dire quand la maintenance se termine et qu'un changement de statut a été enregistré).

```lua
-- signature du handler
function(broker_event_table)
  -- broker_event_table : l'événement host_status ou service_status stocké,
  -- avec scheduled_downtime_depth forcé à 0
end
```

Le handler est enregistré une fois par connector, dans `init()`.

---

#### Modifiée : `is_valid_element()`

Quand l'élément est un événement de maintenance (`bbdo.elements.downtime`) **et** que `params.in_downtime == 0`, la fonction effectue un traitement supplémentaire avant de retourner le résultat de validité standard :

**Au démarrage de la maintenance** (`is_valid_downtime_event_start()` retourne true) :
- Lit l'état courant de l'hôte/service depuis `broker_cache`
- Stocke `{ object_type, status, downtime_start, downtime_end }` sous la clé `downtime_host_<id>` ou `downtime_service_<host_id>_<svc_id>` dans le stockage persistant

**À la fin de la maintenance** (`is_valid_downtime_event_end()` retourne true) :
- Lit `{ object_type, status, broker_event }` depuis le stockage
- Si un `broker_event` est présent et qu'un handler est enregistré :
  - Supprime `broker_event` du stockage immédiatement (évite un dispatch en double sur le deuxième événement de fin — broker envoie à la fois un événement d'annulation et un événement de suppression)
  - Décode l'événement sérialisé en JSON
  - Force `scheduled_downtime_depth = 0` sur l'événement décodé
  - Appelle `pending_event_handler(decoded_event)`

---

#### Modifiée : `is_valid_event_downtime_state()`

Quand `params.in_downtime == 0` et que `scheduled_downtime_depth > 0` (l'événement est dans une maintenance active) :

- Résout la clé de stockage pour l'objet (`downtime_host_*` ou `downtime_service_*`)
- Lit le `status` stocké (enregistré au démarrage de la maintenance)
- Compare avec l'`event.state` courant :
  - **Différent** → stocke `broker.json_encode(self.broker_event)` sous la clé `broker_event` (écrase tout événement précédemment stocké)
  - **Identique** → stocke `nil` sous `broker_event` (efface tout événement précédemment stocké)
- Retourne `false` dans tous les cas (l'événement est toujours ignoré pendant la maintenance)

L'événement est sérialisé en chaîne JSON de façon explicite pour rester indépendant de la gestion interne des types par le backend de stockage.

---

### Connectors événement

Chaque connector événement sous `centreon-certified/` a été mis à jour pour enregistrer le handler dans sa fonction `init()` :

```lua
function init(conf)
  queue = EventQueue.new(conf)
  sc_event.set_pending_event_handler(function(pending_broker_event)
    write(pending_broker_event)
  end)
end
```

Quand le handler d'événement en attente se déclenche, il appelle `write()` avec l'événement broker stocké. Comme `scheduled_downtime_depth` est déjà mis à `0`, l'événement passe `is_valid_event_downtime_state()` et est traité normalement dans le pipeline de validation, de formatage et de flush du connector.

Les connectors de métriques (`*-metrics-apiv2.lua`) n'ont pas été modifiés car ils ne traitent pas les événements de statut hôte/service.

---

### Diagramme de flux

```
[Réception d'un événement de début de maintenance]
  └── is_valid_element()
        └── is_valid_downtime_event_start() == true
              └── broker_cache : lecture du statut courant
              └── storage : écriture downtime_<type>_<id> = { status, object_type, ... }

[Réception d'un événement de statut hôte/service pendant la maintenance]
  └── is_valid_event_downtime_state()
        └── scheduled_downtime_depth > 0 ET in_downtime == 0
              └── storage : lecture du statut stocké
              ├── state != stored.status  → storage : écriture broker_event = json_encode(event)
              └── state == stored.status  → storage : écriture broker_event = nil
        └── return false  (événement ignoré)

[Réception d'un événement de fin de maintenance]
  └── is_valid_element()
        └── is_valid_downtime_event_end() == true
              └── storage : lecture { broker_event }
              └── broker_event != nil ET handler enregistré
                    └── storage : suppression broker_event  (garde anti-doublon)
                    └── broker.json_decode(broker_event)
                    └── decoded.scheduled_downtime_depth = 0
                    └── pending_event_handler(decoded_event)
                          └── write(decoded_event)  [connector]
                                └── validation + formatage + flush normaux
```

---

### Configuration

Aucun nouveau paramètre n'est exposé. La fonctionnalité s'active automatiquement pour tout connector où `in_downtime=0` (valeur par défaut). Mettre `in_downtime=1` ou plus désactive la fonctionnalité car le filtrage des maintenances n'est pas appliqué dans ce cas.

