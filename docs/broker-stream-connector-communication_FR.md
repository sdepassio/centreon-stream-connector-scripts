# Communication entre Centreon Broker et les Stream Connectors

**Périmètre :** `centreon-collect/broker/lua` (côté C++), `modules/centreon-stream-connectors-lib` et `centreon-certified/*`, `community-powered/*` (côté Lua)

---

## 1. Vue d'ensemble

Un Stream Connector Centreon est un script Lua exécuté **à l'intérieur de Centreon Broker**, via un module Broker dédié : `broker/lua` (packagé sous la forme `70-lua.so`). Broker embarque un interpréteur Lua, charge le script du connecteur comme un **endpoint de sortie** configuré parmi d'autres, et pilote son exécution à travers quatre points d'entrée bien définis que le script peut déclarer au niveau du module :

| Point d'entrée | Obligatoire | Appelé par Broker | Rôle |
|---|---|---|---|
| `init(conf)` | Oui | Une fois, à l'ouverture (ou réouverture) de l'endpoint | Initialiser le connecteur (construction de `EventQueue`, lecture des paramètres) |
| `filter(category, element)` | Non (pattern historique) | Une fois par événement, avant `write()` | Filtre léger d'acceptation/rejet basé uniquement sur la catégorie/l'élément BBDO |
| `write(event)` | Oui | Une fois par événement ayant passé le filtre | Valider, formater et mettre en file l'événement |
| `flush()` | Non | Périodiquement, et depuis `write()` | Envoyer les événements accumulés vers le système externe |

La suite de ce document explique comment ces quatre appels s'insèrent dans le pipeline interne d'événements de Broker (moteur de multiplexage, muxer, file de rétention, accusés de réception), comment un événement BBDO devient une valeur Lua, et comment la bibliothèque partagée `centreon-stream-connectors-lib` (les modules `sc_*`) implémente la partie script du contrat.

---

## 2. Architecture générale

Centreon Broker repose sur un bus central de type publish/subscribe (le **multiplexing engine**). Chaque sortie configurée — `unified_sql`, `graphite`, `influxdb`, un stream connector Lua, etc. — dispose de son propre **muxer** (une file de rétention privée, persistée sur disque, abonnée au moteur) et de son propre thread **`processing::failover`** qui vide ce muxer et transmet les événements au `io::stream` de l'endpoint. Un stream connector n'est donc qu'une branche parallèle de plus sur ce bus : un script lent ou bloqué ne bloque jamais les autres sorties, il ne fait que faire grossir sa propre file de rétention.

```mermaid
flowchart LR
    subgraph Engine["multiplexing::engine (pub/sub interne)"]
    end

    BBDOIn["Flux d'entrée BBDO\n(événements produits par le moteur/les pollers)"] -- "publish(event)" --> Engine

    Engine -- abonnement --> MuxSQL["muxer #unified_sql"]
    Engine -- abonnement --> MuxLua["muxer #lua\n(file de rétention sur disque)"]

    MuxSQL --> FailoverSQL["thread processing::failover"] --> UnifiedSQLStream["stream unified_sql"]

    MuxLua --> FailoverLua["thread processing::failover"]
    FailoverLua --> LuaStream["lua::stream"]
    LuaStream --> LuaBinding["luabinding (lua_State)"]
    LuaBinding --> Script["Script stream connector\n(init / filter / write / flush)"]
    Script -- "HTTP / TCP / Kafka / ..." --> ExternalAPI["Système externe\n(Splunk, ServiceNow, Kafka, ...)"]
```

Points clés :

- Le **multiplexing engine** diffuse chaque événement BBDO à tous les muxers abonnés. Le muxer du connecteur Lua est indépendant de celui d'`unified_sql` — un script en échec ou lent n'affecte pas les autres sorties.
- Le thread **`processing::failover`** est le véritable pilote des appels `write()`/`flush()` (voir §7) ; l'interpréteur Lua lui-même ne s'exécute que de façon synchrone dans ce seul thread.
- Le **`lua::stream`** est un adaptateur fin, en écriture seule (`read()` lève systématiquement `exceptions::shutdown`) : un stream connector est une sortie pure, jamais une source d'événements pour Broker.

---

## 3. Chargement et configuration d'un Stream Connector

La configuration est effectuée dans `broker/lua/src/factory.cc` lorsque Broker construit ses endpoints à partir de la configuration du poller :

- `factory::has_endpoint` fait correspondre tout endpoint configuré avec `type == "lua"`.
- `factory::set_default_values` force `cache=no` et calcule une somme de contrôle CRC32C du fichier du script (`script_sha`), afin que Broker puisse détecter un changement du script sur disque et redémarrer l'endpoint en conséquence.
- `factory::new_endpoint` lit :
  - **`path`** (obligatoire) — le fichier script Lua à charger ; lève une exception si absent.
  - **`lua_parameter`** — une liste d'entrées `{name, type, value}` provenant de la configuration GUI du connecteur. `type` vaut `string`, `number` ou `password` (déchiffré via le gestionnaire d'identifiants, les valeurs étant stockées sous la forme `encrypt::...`). Ceci devient une `std::map<std::string, misc::variant>` — exactement la table transmise à `init()` du script.
  - Le **cache d'objets** de Broker (hôtes, services, groupes, sévérités, BA/BV) est chargé depuis `<cache_dir>/.cache.global` et attaché au connecteur pour que `broker_cache` puisse servir les recherches (voir §6).
- `connector::open()` construit un nouveau `lua::stream` (et donc un nouvel état Lua `luabinding`) à chaque (ré)ouverture de l'endpoint — par exemple après un rechargement de configuration ou un changement du script.

---

## 4. Le contrat du module Lua (`init` / `filter` / `write` / `flush`)

Ce contrat est appliqué par `luabinding` (`broker/lua/src/luabinding.cc`) lors du chargement du script :

1. Le script est compilé puis exécuté une première fois, de haut en bas, pour définir ses variables globales.
2. `init` **doit** exister, sinon l'endpoint échoue au démarrage.
3. `write` **doit** exister, sinon l'endpoint échoue au démarrage.
4. `filter` est optionnel. S'il est présent, `luabinding` effectue un appel de test unique `filter(1, 2)` au chargement, uniquement pour vérifier que la fonction retourne bien un booléen.
5. `flush` est optionnel ; en son absence, les appels de flush périodiques de Broker sont simplement des no-ops.
6. Le script peut déclarer `broker_api_version = 1` ou `2` (par défaut `1`) — ce qui détermine si les événements sont transmis au script sous forme de **tables** Lua classiques (v1) ou d'objets **userdata** paresseux (v2, moins coûteux — voir §5).

```mermaid
sequenceDiagram
    participant Failover as processing::failover (thread)
    participant Binding as luabinding (lua_State)
    participant Script as Script stream connector

    Failover->>Binding: construction du stream (chargement du script)
    Binding->>Script: compilation & exécution du corps du script
    Binding->>Script: init(conf)
    Script-->>Binding: (construction d'EventQueue, des modules sc_*)

    loop pour chaque événement BBDO livré par le muxer
        Failover->>Binding: write(event)
        opt filter() est défini
            Binding->>Script: filter(category, element)
            Script-->>Binding: true / false
        end
        alt filtre rejeté (false)
            Binding-->>Failover: retourne 0 (rien n'est encore accusé)
        else accepté (ou pas de filtre défini)
            Binding->>Script: write(event_table_ou_userdata)
            Script-->>Binding: true / false / nil
            alt true
                Binding-->>Failover: N événements accusés
            else false
                Binding-->>Failover: 0 (pas encore accusé, nouvelle tentative au rythme normal)
            else nil ou non-booléen (traité comme une erreur)
                Binding-->>Failover: -1
                Failover->>Failover: increase_retry_delay_and_wait()<br/>1s, 2s, 4s, ... plafonné à max_retry_delay (30s par défaut)
            end
        end
        Failover->>Failover: muxer.ack_events(N)
    end

    Note over Failover,Binding: à l'inactivité, ou périodiquement
    Failover->>Binding: flush()
    Binding->>Script: flush()
    Script-->>Binding: true / false
    Binding-->>Failover: N événements accusés (true) ou 0 (false)
    Failover->>Failover: muxer.ack_events(N)
```

`write()`/`filter()` ont donc trois valeurs de retour significatives — `true`, `false`, et `nil`/non-booléen — chacune déclenchant un comportement différent d'accusé de réception et de nouvelle tentative côté Broker ; voir le §7 pour le détail complet, y compris le backoff exponentiel déclenché par `nil`.

**Pattern historique vs. pattern moderne.** Les connecteurs plus anciens (style BBDO/API v1, par ex. `centreon-certified/splunk/splunk-states-http-apiv1.lua`) définissent un `filter(category, element)` explicite qui n'examine que les deux petits entiers BBDO et retourne `true`/`false` avant même que Broker ne construise l'événement complet. Les connecteurs modernes construits sur `centreon-stream-connectors-lib` (par ex. `centreon-certified/splunk/splunk-events-apiv2.lua`) ne définissent **pas** `filter()` : chaque événement arrive jusqu'à `write()`, qui effectue alors son propre filtrage, bien plus riche, via `sc_event` (catégorie, élément, statut, groupes, sévérité, état de downtime/acquittement — voir §8.3). L'effet côté Broker est identique (un événement non désiré n'est jamais bufferisé ni envoyé), mais le rejet a désormais lieu *à l'intérieur* de Lua plutôt qu'à la frontière C++/Lua.

---

## 5. De l'événement BBDO à la valeur Lua

Chaque événement BBDO (`io::data`) arrivant dans `write()` est converti selon `broker_api_version`, implémenté dans `broker/lua/src/broker_event.cc` :

- **API v1 — table construite immédiatement** (`broker_event::create_as_table`) : construit une table Lua complète à chaque appel.
  - Les types d'événements historiques (déclarés avec un tableau `mapping::entry[]`, par ex. `neb::host_status`) sont convertis champ par champ en utilisant leur nom mappé et leur accesseur typé (`BOOL`, `INT`, `STRING`, `TIME`, …), en respectant les attributs `invalid_on_zero` / `invalid_on_minus_one` (pousse `nil` au lieu de la valeur sentinelle).
  - Les événements purement protobuf/BBDO sans mapping historique (par ex. `neb::pb_host_status`, `bam::pb_ba_status`) utilisent la **réflexion protobuf** : chaque champ du message est parcouru via `google::protobuf::Reflection`/`FieldDescriptor` et poussé sous son nom de champ proto, y compris les messages imbriqués (récursivement) et les champs répétés (sous forme de tableaux Lua indexés à partir de 1). Les champs de type énumération sont poussés sous leur valeur entière brute.
- **API v2 — userdata paresseux** (`broker_event::create`) : l'événement est enveloppé dans un userdata Lua (métatable `broker_event`) autour du `shared_ptr<io::data>` sous-jacent. L'accès aux champs passe par les métaméthodes `__index`/`__pairs`/`__next`, qui exécutent la même logique de recherche (mapping ou réflexion) **à la demande**, évitant le coût de construction d'une table pour des champs que le script ne lit jamais. Comme la pression mémoire générée par de nombreux petits objets userdata n'est pas automatiquement détectée par les heuristiques du GC de Lua lors d'écritures fréquentes, `luabinding` déclenche périodiquement un passage complet du ramasse-miettes.

### Exemple : `neb::host_status` sous forme de table Lua

La conversion historique basée sur le mapping (`broker/neb/src/host_status.cc`) produit des clés telles que :

```lua
{
  _type = <id de type bbdo>, category = 1, element = 12,  -- io::neb, neb::de_host_status
  host_id = ..., state = ..., state_type = ..., checked = ...,
  last_check = ..., last_state_change = ..., last_hard_state = ...,
  last_hard_state_change = ..., scheduled_downtime_depth = ...,
  acknowledged = ..., acknowledgement_type = ..., flapping = ...,
  percent_state_change = ..., latency = ..., execution_time = ...,
  check_type = ..., check_attempt = ..., max_check_attempts = ...,
  output = "...", perfdata = "...", ...
}
```

Le message protobuf moderne équivalent (`bbdo/neb.proto`, `neb::pb_host_status`) produit le même type de table (construite par réflexion plutôt que par une table de mapping), avec des noms de champs repris directement de la définition `.proto`.

---

## 6. L'API `broker_cache`

Un stream connector a fréquemment besoin d'informations contextuelles qui ne font pas partie de l'événement lui-même — le nom d'un hôte, ses groupes, sa sévérité, la description d'une BA, etc. Broker maintient un cache d'objets en mémoire (et sur disque, `.cache.global`) alimenté depuis la configuration, et l'expose à Lua via la table globale `broker_cache` (`broker/lua/src/broker_cache.cc`) :

| Fonction | Retourne |
|---|---|
| `broker_cache:get_host(host_id)` | Informations sur l'hôte (table en API v1, userdata `broker_event` en API v2) |
| `broker_cache:get_service(host_id, service_id)` | Informations sur le service |
| `broker_cache:get_hostname(host_id)` | Nom de l'hôte (chaîne) |
| `broker_cache:get_service_description(host_id, service_id)` | Description du service (chaîne) |
| `broker_cache:get_hostgroups(host_id)` | Tableau de `{group_id, group_name}` |
| `broker_cache:get_servicegroups(host_id, service_id)` | Tableau de `{group_id, group_name}` |
| `broker_cache:get_ba(ba_id)` / `get_bv(bv_id)` / `get_bvs(ba_id)` | Données de dimension BAM |
| `broker_cache:get_severity(host_id[, service_id])` | Niveau de sévérité, ou `nil` |
| `broker_cache:get_instance_name(instance_id)` | Nom du poller |
| `broker_cache:get_action_url(...)` / `get_notes(...)` / `get_notes_url(...)` | Chaînes de métadonnées configurées |
| `broker_cache:get_check_command(...)` | Commande de vérification configurée |

Broker expose également une table utilitaire générique `broker` (`broker_utils.cc` : `json_encode`/`json_decode`, `base64_encode`/`decode`, `md5`, `parse_perfdata`, `url_encode`, `bbdo_version`, ...) ainsi qu'un objet `broker_log` permettant d'écrire dans le propre journal de Broker, indépendamment de tout fichier de log spécifique au connecteur.

---

## 7. Accusés de réception et rétention

Broker ne demande jamais « l'événement #1234 a-t-il été traité ? » — l'accusé de réception est purement **basé sur un comptage**, porté par la **valeur de retour** de `write()`/`flush()` :

- `luabinding::write()` retourne :
  - `-1` si le script a levé une erreur, ou retourné `nil` (y compris un simple `return` sans valeur) ou toute autre valeur non booléenne → traité comme un échec du stream, **pas seulement comme « non accusé ».** `processing::failover` réagit en appelant `increase_retry_delay_and_wait()` : un **backoff exponentiel** qui retarde le *prochain* appel à `write()` de 1s, 2s, 4s, 8s, 16s, plafonné par défaut à **30 secondes** (configurable par endpoint via le paramètre `max_retry_delay`), au lieu de retenter immédiatement au rythme normal. Ce comportement de backoff déclenché par `nil` a été ajouté par le commit Broker `110eda5808` (ticket `MON-193976`, ~2026-02) ; avant ce changement, un retour `nil`/non booléen de `write()` se comportait exactement comme `false` (pas de délai). Il ne s'applique actuellement qu'à `write()`/`filter()` — le chemin erreur/non-booléen de `flush()` est inchangé et se résout toujours en `0` sans backoff, car l'appel à `flush()` en période d'inactivité dans `processing::failover` ne vérifie pas de valeur de retour négative.
  - `0` si rien ne peut encore être accusé — soit `filter()` a rejeté l'événement, soit `write()` a retourné `false`. Le compteur d'événements depuis le dernier accusé réussi continue de s'accumuler, mais Broker retente au rythme normal (pas de backoff).
  - `N > 0` si `write()` a retourné `true` — **tous** les événements accumulés depuis le dernier accusé (y compris ceux silencieusement filtrés) deviennent accusables d'un coup, et tout délai de nouvelle tentative accumulé est réinitialisé.
- `luabinding::flush()` suit la même convention (`true`/`false`/`0`), et retourne `0` immédiatement si le script ne définit aucune fonction `flush`.
- `processing::failover` est le véritable consommateur de ces valeurs : après chaque appel à `write()`, il indique au muxer `muxer.ack_events(N)`, libérant `N` événements de la file de rétention sur disque. À l'inactivité, il appelle périodiquement `flush()` et applique la même logique `ack_events(N)` — c'est ainsi qu'un connecteur qui **agrège** (accumule plusieurs événements puis envoie en une fois) obtient malgré tout un accusé complet, même sans nouveau trafic entrant.

Comme l'accusé de réception doit être **contigu depuis le début de la file**, un événement filtré n'est pas retiré indépendamment de la rétention — il ne quitte la file que lorsqu'un appel ultérieur à `write()`/`flush()` retourne `true` et accuse tout le lot accumulé. Si le script continue de retourner `false` (ou d'échouer), les événements s'accumulent dans la file de rétention sur disque du muxer jusqu'à ce qu'il recommence à accuser réception.

**Exemple concret — le connecteur TrueSight.** `centreon-certified/truesight/truesight.lua` s'appuie délibérément sur ce backoff déclenché par `nil` pour faire face à un serveur BMC TrueSight cible pouvant devenir injoignable pendant des périodes prolongées — en production, un serveur injoignable a fait grossir indéfiniment le fichier de log du connecteur pendant toute une coupure d'un week-end, avant l'introduction de ce mécanisme. Son `send_data()` positionne un indicateur d'instance (`self.truesight_command_failed = true`) chaque fois que la commande `msend` sous-jacente retourne un code non nul. La fonction `flush()` au niveau du module — vers laquelle `write()` délègue systématiquement via `return flush()`, de sorte que la valeur réellement vue par Broker est celle retournée par `flush()` — vérifie cet indicateur lorsqu'un envoi de lot échoue : si l'échec est spécifiquement dû à l'injoignabilité de TrueSight, elle exécute un simple `return` (`nil`) au lieu de `return false`, ce qui amène Broker à appliquer un backoff exponentiel plutôt que de marteler les nouvelles tentatives à pleine vitesse et de saturer les logs.

---

## 8. Le script Stream Connector (côté Lua)

### 8.1 La bibliothèque partagée (`modules/centreon-stream-connectors-lib`)

Chaque connecteur sous `centreon-certified/` et `community-powered/` s'appuie sur une bibliothèque Lua partagée qui implémente la logique effective d'`init`/`write`/`flush` derrière une classe commune `EventQueue` :

| Module | Responsabilité |
|---|---|
| `sc_params` | Table de paramètres par défaut (mappings catégorie/élément BBDO, `max_buffer_size`, `max_all_queues_age`, ...), fusionne et valide la configuration utilisateur |
| `sc_event` | Encapsule un événement brut de Broker ; le valide/filtre (catégorie, élément, statut, groupes, sévérité, état de downtime/acquittement/flapping) |
| `sc_broker` | Enveloppe fine et tolérante aux valeurs nulles autour de l'API `broker_cache` (voir §6) |
| `sc_storage` | Persistance interchangeable (par ex. SQLite) pour un état devant survivre entre plusieurs appels à `write()` (par ex. les valeurs de référence des downtimes) |
| `sc_macros` | Remplace les macros `{...}`/`$...$` dans les modèles définis par l'utilisateur avec les données de l'événement/du cache |
| `sc_flush` | Détient les files d'événements par couple catégorie/élément et la logique de décision d'agrégation/envoi |
| `sc_common` | Fonctions utilitaires génériques (découpage de chaînes, conversion de types, échappement JSON/XML, détection de version BBDO) |
| `sc_logger` | Journalisation fichier propre au connecteur, indépendante de `broker_log` |

### 8.2 `EventQueue` : le contrôleur du connecteur

`EventQueue.new(params)` est construit une seule fois, au moment d'`init()`, et réutilisé pour chaque appel ultérieur à `write()`/`flush()` :

```lua
function init(conf)
  queue = EventQueue.new(conf)
end

function write(event)
  queue.sc_event = sc_event.new(event, queue.sc_params.params, ...)
  if queue.sc_event:is_valid_category()
     and queue.sc_event:is_valid_element()
     and queue.sc_event:is_valid_event() then
    queue:format_accepted_event()   -- formatage + EventQueue:add()
  end
  return flush()
end
```

- **`EventQueue:format_accepted_event()`** choisit une fonction de formatage propre à la catégorie/l'élément (ou un modèle fourni par l'utilisateur), construit `formated_event`, puis appelle **`EventQueue:add()`**.
- **`EventQueue:add()`** pousse l'événement formaté dans la file propre à `sc_flush` pour ce couple catégorie/élément — le buffer appartient littéralement à `sc_flush`, pas à `EventQueue`.
- **`EventQueue:build_payload()` / `:send_data()`** sont des callbacks propres au connecteur (par ex. construction d'un corps JSON puis envoi via cURL) transmis à `sc_flush` sous forme de pointeurs de fonction, de sorte que la logique générique de flush n'ait jamais besoin de connaître le protocole HTTP.

### 8.3 `sc_event` : validation et filtrage

`sc_event` implémente, dans l'ordre, les vérifications qui déterminent si un événement mérite d'être conservé :

1. **`is_valid_category()`** / **`is_valid_element()`** — correspondance en liste blanche par rapport à la configuration utilisateur `accepted_categories` / `accepted_elements` (par ex. `"neb"`, `"host_status,service_status"`). C'est l'équivalent fonctionnel direct du `filter()` historique côté C++ (§4), désormais évalué en Lua.
2. **`is_valid_event()`** — répartit par catégorie (`neb`/`storage`/`bam`), exécute ensuite le code personnalisé du connecteur, puis parcourt des vérifications de champ plus poussées :
   - **Statut** (`is_valid_event_status`) : compare à une liste de statuts acceptés configurée, par ex. `host_status = "0,1,2"`.
   - Filtres sur le **type d'état / l'acquittement / le downtime / le flapping**.
   - **Liste blanche/noire de groupes** (`is_valid_hostgroup`/`is_valid_servicegroup`) : recherche les groupes de l'objet via `sc_broker`, puis applique `accepted_hostgroups` (liste blanche) et/ou `rejected_hostgroups` (liste noire).
   - Les **filtres de sévérité / de poller** suivent le même schéma accepté/rejeté.

Un événement qui échoue à l'une de ces vérifications est simplement abandonné en Lua — il n'atteint jamais `EventQueue:add()` — mais, comme indiqué au §7, du point de vue de Broker il est tout de même implicitement accusé la prochaine fois que `write()`/`flush()` accuse avec succès un lot.

### 8.4 `sc_flush` : agrégation

`sc_flush` maintient une file par couple catégorie/élément BBDO et décide du moment où envoyer réellement les données, sur la base de deux déclencheurs indépendants évalués dans le `flush()` du connecteur au niveau du module :

- **Basé sur la taille** : `sc_flush:get_queues_size() > params.max_buffer_size` (valeur par défaut `1`, c.-à-d. que par défaut chaque événement déclenche une tentative de flush immédiate).
- **Basé sur l'âge** : `os.time() - sc_flush.last_global_flush > params.max_all_queues_age` (valeur par défaut `5` secondes).

Lorsqu'un flush est déclenché, `sc_flush:flush_all_queues(build_payload, send_data)` appelle les callbacks `build_payload`/`send_data` du connecteur (agrégés, de façon homogène ou mixte selon `send_mixed_events`), et ne vide les files (`reset_all_queues()`) qu'en cas de succès. `sc_flush` lui-même ne retourne jamais qu'un **booléen** (l'envoi a-t-il réussi ?) — jamais un nombre d'événements.

Le `flush()` du connecteur, au niveau du module, traduit ce booléen en ce qui est retourné à Broker (§7) : `true` s'il n'y avait rien en attente ou si l'envoi du lot a réussi ; `false` si un envoi a échoué, ou si des événements sont en attente mais pas encore assez anciens/nombreux pour être envoyés.

---

## 9. Exemple de bout en bout : un événement `host_status`

```mermaid
sequenceDiagram
    participant Engine as multiplexing::engine
    participant Failover as processing::failover
    participant Binding as luabinding
    participant EQ as EventQueue / sc_event / sc_flush
    participant API as API externe (ex. Splunk)

    Engine->>Failover: dispatch de l'événement neb::host_status
    Failover->>Binding: write(event)
    Binding->>Binding: conversion event -> table/userdata Lua (broker_event.cc)
    Binding->>EQ: write(event)
    EQ->>EQ: sc_event.new(event) + is_valid_category/element/event()
    alt l'événement passe tous les filtres
        EQ->>EQ: format_accepted_event() -> add() (mis en file dans sc_flush)
    else événement rejeté
        EQ-->>Binding: (aucune action, événement abandonné)
    end
    EQ->>EQ: flush() : vérifie max_buffer_size / max_all_queues_age
    alt flush déclenché
        EQ->>API: build_payload() + send_data() (POST HTTP / etc.)
        API-->>EQ: succès / échec
    end
    EQ-->>Binding: true (envoyé ou rien en attente) / false
    Binding-->>Failover: N événements accusés / 0
    Failover->>Engine: muxer.ack_events(N)
```

---

## 10. Références des fichiers clés

| Sujet | Fichier |
|---|---|
| Analyse de la configuration de l'endpoint, hash du script, chargement du cache | `broker/lua/src/factory.cc` |
| Cycle de vie de l'endpoint (`open()`) | `broker/lua/src/connector.cc` |
| État Lua, contrat `init`/`write`/`filter`/`flush` | `broker/lua/src/luabinding.cc`, `broker/lua/inc/.../luabinding.hh` |
| Adaptateur de stream Broker↔Lua | `broker/lua/src/stream.cc` |
| Conversion événement → table/userdata Lua | `broker/lua/src/broker_event.cc` |
| Bindings `broker_cache` | `broker/lua/src/broker_cache.cc` |
| Bindings `broker`/`broker_log`/`broker_socket` | `broker/lua/src/broker_utils.cc`, `broker_log.cc`, `broker_socket.cc` |
| Boucle d'accusé de réception / rétention | `broker/core/src/processing/failover.cc` |
| Câblage endpoint → failover | `broker/core/src/config/applier/endpoint.cc` |
| Bibliothèque Lua partagée | `modules/centreon-stream-connectors-lib/*.lua` |
| Connecteur de référence (pattern moderne) | `centreon-certified/splunk/splunk-events-apiv2.lua` |
| Connecteur de référence (pattern historique `filter()`) | `centreon-certified/splunk/splunk-states-http-apiv1.lua` |
