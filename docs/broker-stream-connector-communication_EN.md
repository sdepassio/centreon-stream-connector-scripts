# Communication Between Centreon Broker and Stream Connectors

**Scope:** `centreon-collect/broker/lua` (C++ side), `modules/centreon-stream-connectors-lib` and `centreon-certified/*`, `community-powered/*` (Lua side)

---

## 1. Overview

A Centreon Stream Connector is a Lua script executed **inside Centreon Broker**, through a dedicated Broker module: `broker/lua` (packaged as `70-lua.so`). Broker embeds a Lua interpreter, loads the connector script as one more configured **output endpoint**, and drives it through four well-known entry points that the script may define at module level:

| Entry point | Mandatory | Called by Broker | Purpose |
|---|---|---|---|
| `init(conf)` | Yes | Once, when the endpoint is (re)opened | Initialize the connector (build `EventQueue`, read parameters) |
| `filter(category, element)` | No (legacy only) | Once per event, before `write()` | Cheap accept/reject gate on BBDO category/element only |
| `write(event)` | Yes | Once per event that passed the filter | Validate, format, and buffer the event |
| `flush()` | No | Periodically, and from `write()` | Send buffered events to the external system |

Everything below explains how these four calls are wired into Broker's internal event pipeline (multiplexing engine, muxer, retention queue, acknowledgment), how a BBDO event becomes a Lua value, and how the shared `centreon-stream-connectors-lib` (the `sc_*` modules) implements the script side of the contract.

---

## 2. High-Level Architecture

Centreon Broker is built around a central publish/subscribe bus (the **multiplexing engine**). Every configured output — `unified_sql`, `graphite`, `influxdb`, a Lua stream connector, etc. — gets its own **muxer** (a private, disk-backed retention queue subscribed to the engine) and its own **`processing::failover`** thread that drains that muxer and pushes events into the endpoint's `io::stream`. A stream connector is just one more parallel spoke off this bus: a slow or stuck script never blocks other outputs, it only grows its own retention queue.

```mermaid
flowchart LR
    subgraph Engine["multiplexing::engine (in-process pub/sub)"]
    end

    BBDOIn["BBDO input feeder\n(events produced by Engine/pollers)"] -- "publish(event)" --> Engine

    Engine -- subscribe --> MuxSQL["muxer #unified_sql"]
    Engine -- subscribe --> MuxLua["muxer #lua\n(disk-backed retention queue)"]

    MuxSQL --> FailoverSQL["processing::failover thread"] --> UnifiedSQLStream["unified_sql stream"]

    MuxLua --> FailoverLua["processing::failover thread"]
    FailoverLua --> LuaStream["lua::stream"]
    LuaStream --> LuaBinding["luabinding (lua_State)"]
    LuaBinding --> Script["Stream connector script\n(init / filter / write / flush)"]
    Script -- "HTTP / TCP / Kafka / ..." --> ExternalAPI["External system\n(Splunk, ServiceNow, Kafka, ...)"]
```

Key takeaways:

- The **multiplexing engine** fans out every BBDO event to every subscribed muxer. The Lua connector's muxer is independent from `unified_sql`'s — one failing or slow script does not affect the other outputs.
- The **`processing::failover`** thread is the actual driver of the `write()`/`flush()` calls (see §7); the Lua interpreter itself only runs synchronously inside that single thread.
- The **`lua::stream`** is a thin, write-only adapter (`read()` always throws `exceptions::shutdown`): a stream connector is a pure output, never a source of events for Broker.

---

## 3. Loading and Configuring a Stream Connector

Configuration happens in `broker/lua/src/factory.cc` when Broker builds its endpoints from the poller's configuration:

- `factory::has_endpoint` matches any configured endpoint of `type == "lua"`.
- `factory::set_default_values` forces `cache=no` and computes a CRC32C checksum of the script file (`script_sha`), so Broker can detect that the script changed on disk and restart the endpoint accordingly.
- `factory::new_endpoint` reads:
  - **`path`** (mandatory) — the Lua script file to load; throws if missing.
  - **`lua_parameter`** — a list of `{name, type, value}` entries from the connector's GUI configuration. `type` is `string`, `number`, or `password` (decrypted via the credentials manager, values are stored as `encrypt::...`). This becomes a `std::map<std::string, misc::variant>` — exactly the table handed to the script's `init()`.
  - The Broker **object cache** (hosts, services, groups, severities, BAs/BVs) is loaded from `<cache_dir>/.cache.global` and attached to the connector so `broker_cache` can serve lookups (see §6).
- `connector::open()` builds a fresh `lua::stream` (and therefore a fresh `luabinding` / Lua state) each time the endpoint is (re)opened — e.g. after a configuration reload or a script change.

---

## 4. The Lua Module Contract (`init` / `filter` / `write` / `flush`)

The contract is enforced by `luabinding` (`broker/lua/src/luabinding.cc`) when it loads the script:

1. The script is compiled and executed once, top to bottom, to define its globals.
2. `init` **must** exist, or the endpoint fails to start.
3. `write` **must** exist, or the endpoint fails to start.
4. `filter` is optional. If present, `luabinding` does a one-time dry-run call `filter(1, 2)` at load time just to validate that the function returns a boolean.
5. `flush` is optional; if absent, Broker's periodic flush calls are simply no-ops.
6. The script may declare `broker_api_version = 1` or `2` (default `1`) — this selects whether events are handed to the script as plain Lua **tables** (v1) or as lazy **userdata** objects (v2, cheaper — see §5).

```mermaid
sequenceDiagram
    participant Failover as processing::failover (thread)
    participant Binding as luabinding (lua_State)
    participant Script as Stream connector script

    Failover->>Binding: construct stream (loads script)
    Binding->>Script: compile & run script body
    Binding->>Script: init(conf)
    Script-->>Binding: (builds EventQueue, sc_* modules)

    loop for each BBDO event delivered by the muxer
        Failover->>Binding: write(event)
        opt filter() is defined
            Binding->>Script: filter(category, element)
            Script-->>Binding: true / false
        end
        alt filter rejected (false)
            Binding-->>Failover: return 0 (nothing acked yet)
        else accepted (or no filter defined)
            Binding->>Script: write(event_table_or_userdata)
            Script-->>Binding: true / false / nil
            alt true
                Binding-->>Failover: N events acked
            else false
                Binding-->>Failover: 0 (not acked yet, retry at normal pace)
            else nil or non-boolean (treated as error)
                Binding-->>Failover: -1
                Failover->>Failover: increase_retry_delay_and_wait()<br/>1s, 2s, 4s, ... capped at max_retry_delay (default 30s)
            end
        end
        Failover->>Failover: muxer.ack_events(N)
    end

    Note over Failover,Binding: when idle, or periodically
    Failover->>Binding: flush()
    Binding->>Script: flush()
    Script-->>Binding: true / false
    Binding-->>Failover: N events acked (true) or 0 (false)
    Failover->>Failover: muxer.ack_events(N)
```

`write()`/`filter()` therefore have three meaningful return values — `true`, `false`, and `nil`/non-boolean — each driving different acknowledgment and retry behavior in Broker; see §7 for the full detail, including the exponential backoff triggered by `nil`.

**Legacy vs. modern connector pattern.** Older connectors (BBDO/API v1 style, e.g. `centreon-certified/splunk/splunk-states-http-apiv1.lua`) define an explicit `filter(category, element)` that only inspects the two small BBDO integers and returns `true`/`false` before Broker even builds the full event. Modern connectors built on `centreon-stream-connectors-lib` (e.g. `centreon-certified/splunk/splunk-events-apiv2.lua`) do **not** define `filter()` at all: every event reaches `write()`, which then does its own, much richer filtering via `sc_event` (category, element, status, groups, severity, downtime/acknowledgement state — see §8.3). The functional effect on Broker's side is the same (an unwanted event is never buffered/sent), but the rejection now happens *inside* Lua instead of at the C++/Lua boundary.

---

## 5. From BBDO Event to Lua Value

Each BBDO event (`io::data`) reaching `write()` is converted according to `broker_api_version`, implemented in `broker/lua/src/broker_event.cc`:

- **API v1 — eager table** (`broker_event::create_as_table`): builds a full Lua table on every call.
  - Legacy event types (declared with a `mapping::entry[]`, e.g. `neb::host_status`) are converted field by field using their mapped name and typed getter (`BOOL`, `INT`, `STRING`, `TIME`, …), honoring `invalid_on_zero` / `invalid_on_minus_one` (pushes `nil` instead of the sentinel value).
  - Pure protobuf/BBDO events with no legacy mapping (e.g. `neb::pb_host_status`, `bam::pb_ba_status`) fall back to **protobuf reflection**: every field of the message is walked via `google::protobuf::Reflection`/`FieldDescriptor` and pushed under its proto field name, including nested messages (recursively) and repeated fields (as 1-indexed Lua arrays). Enum fields are pushed as their raw integer value.
- **API v2 — lazy userdata** (`broker_event::create`): the event is wrapped as Lua userdata (metatable `broker_event`) around the underlying `shared_ptr<io::data>`. Field access goes through `__index`/`__pairs`/`__next` metamethods that run the exact same mapping-or-reflection lookup **on demand**, avoiding the cost of building a table for fields the script never reads. Since when writes are frequent GC pressure from many small userdata objects is not automatically detected by Lua's heuristics, `luabinding` periodically nudges a full GC pass.

### Example: `neb::host_status` as a Lua table

Legacy, mapping-based conversion (`broker/neb/src/host_status.cc`) yields keys such as:

```lua
{
  _type = <bbdo type id>, category = 1, element = 12,  -- io::neb, neb::de_host_status
  host_id = ..., state = ..., state_type = ..., checked = ...,
  last_check = ..., last_state_change = ..., last_hard_state = ...,
  last_hard_state_change = ..., scheduled_downtime_depth = ...,
  acknowledged = ..., acknowledgement_type = ..., flapping = ...,
  percent_state_change = ..., latency = ..., execution_time = ...,
  check_type = ..., check_attempt = ..., max_check_attempts = ...,
  output = "...", perfdata = "...", ...
}
```

The equivalent modern protobuf message (`bbdo/neb.proto`, `neb::pb_host_status`) produces the same kind of table (built via reflection instead of a mapping table), with field names taken directly from the `.proto` definition.

---

## 6. The `broker_cache` API

A stream connector frequently needs contextual information that is not part of the event itself — a host's name, its groups, its severity, an BA's description, etc. Broker maintains an in-memory (and on-disk, `.cache.global`) object cache populated from the configuration, and exposes it to Lua as the global `broker_cache` table (`broker/lua/src/broker_cache.cc`):

| Function | Returns |
|---|---|
| `broker_cache:get_host(host_id)` | Host info (table in API v1, `broker_event` userdata in API v2) |
| `broker_cache:get_service(host_id, service_id)` | Service info |
| `broker_cache:get_hostname(host_id)` | Host name (string) |
| `broker_cache:get_service_description(host_id, service_id)` | Service description (string) |
| `broker_cache:get_hostgroups(host_id)` | Array of `{group_id, group_name}` |
| `broker_cache:get_servicegroups(host_id, service_id)` | Array of `{group_id, group_name}` |
| `broker_cache:get_ba(ba_id)` / `get_bv(bv_id)` / `get_bvs(ba_id)` | BAM dimension data |
| `broker_cache:get_severity(host_id[, service_id])` | Severity level, or `nil` |
| `broker_cache:get_instance_name(instance_id)` | Poller name |
| `broker_cache:get_action_url(...)` / `get_notes(...)` / `get_notes_url(...)` | Configured metadata strings |
| `broker_cache:get_check_command(...)` | Configured check command |

Broker also exposes a generic `broker` utility table (`broker_utils.cc`: `json_encode`/`json_decode`, `base64_encode`/`decode`, `md5`, `parse_perfdata`, `url_encode`, `bbdo_version`, ...) and a `broker_log` object for writing to Broker's own log, independent of any connector-specific log file.

---

## 7. Acknowledgment and Retention

Broker never asks "was event #1234 processed?" — acknowledgment is purely **count-based**, carried by the **return value** of `write()`/`flush()`:

- `luabinding::write()` returns:
  - `-1` if the script errored, or returned `nil` (including a bare `return` with no value) or any other non-boolean value → treated as a stream failure, **not just "unacknowledged."** `processing::failover` reacts by calling `increase_retry_delay_and_wait()`: an **exponential backoff** that delays the *next* `write()` call by 1s, 2s, 4s, 8s, 16s, capped by default at **30 seconds** (configurable per-endpoint via the `max_retry_delay` parameter), instead of retrying immediately at normal pace. This backoff-on-`nil` behavior was added in Broker commit `110eda5808` (ticket `MON-193976`, ~2026-02); before that change, a `nil`/non-boolean return from `write()` behaved exactly like `false` (no delay). It currently applies only to `write()`/`filter()` — `flush()`'s error/non-boolean path is unchanged and still resolves to `0` with no backoff, since Broker's idle-time `flush()` call in `processing::failover` does not check for a negative return value.
  - `0` if nothing can be acknowledged yet — either `filter()` rejected the event, or `write()` returned `false`. The event count since the last successful ack keeps accumulating, but Broker retries at its normal pace (no backoff).
  - `N > 0` if `write()` returned `true` — **all** events accumulated since the last ack (including any silently filtered ones) become acknowledgeable at once, and any accumulated retry delay is reset.
- `luabinding::flush()` follows the same convention (`true`/`false`/`0`), and returns `0` immediately if the script defines no `flush` function.
- `processing::failover` is the actual consumer of these numbers: after each `write()` call it tells the muxer `muxer.ack_events(N)`, freeing `N` events from the on-disk retention queue. When idle, it periodically calls `flush()` and applies the same `ack_events(N)` logic — this is how a *batching* connector (accumulate several events, then send once) still gets everything acknowledged even without new incoming traffic.

Because acknowledgment must be **contiguous from the front of the queue**, a filtered-out event is not independently dropped from retention — it only leaves the queue when a later `write()`/`flush()` call returns `true` and acks the whole accumulated batch. If the script keeps returning `false` (or erroring), events pile up in the muxer's on-disk retention queue until it starts acknowledging again.

**Real-world example — the TrueSight connector.** `centreon-certified/truesight/truesight.lua` deliberately relies on the `nil`-triggered backoff to cope with a target BMC TrueSight server that can become unreachable for extended periods — in production, an unreachable server made a connector's own log file grow unbounded over an entire weekend outage before this pattern was introduced. Its `send_data()` sets an instance flag (`self.truesight_command_failed = true`) whenever the underlying `msend` command returns a non-zero status. The module-level `flush()` function — which `write()` always delegates to via `return flush()`, so the value Broker actually sees is whatever `flush()` returns — checks this flag when a batch send fails: if the failure was specifically due to TrueSight being unreachable, it issues a bare `return` (`nil`) instead of `return false`, causing Broker to back off exponentially instead of hammering retries at full speed and flooding logs.

---

## 8. The Stream Connector Script (Lua Side)

### 8.1 The shared library (`modules/centreon-stream-connectors-lib`)

Every connector under `centreon-certified/` and `community-powered/` is built on top of a shared Lua library that implements the actual `init`/`write`/`flush` logic behind a common `EventQueue` class:

| Module | Responsibility |
|---|---|
| `sc_params` | Default parameter table (BBDO category/element mappings, `max_buffer_size`, `max_all_queues_age`, ...), merges and validates user configuration |
| `sc_event` | Wraps one raw broker event; validates/filters it (category, element, status, groups, severity, downtime/ack/flapping state) |
| `sc_broker` | Thin, nil-safe wrapper around the `broker_cache` API (see §6) |
| `sc_storage` | Pluggable persistence (e.g. SQLite) for state that must survive across `write()` calls (e.g. downtime baselines) |
| `sc_macros` | Expands `{...}`/`$...$` macro placeholders in user-defined templates using event/cache data |
| `sc_flush` | Owns the per-category/element event queues and the batching/flush-decision logic |
| `sc_common` | Generic helpers (string split, type coercion, JSON/XML escaping, BBDO version detection) |
| `sc_logger` | Connector-specific file logging, independent of `broker_log` |

### 8.2 `EventQueue`: the connector controller

`EventQueue.new(params)` is built once, at `init()` time, and reused across every subsequent `write()`/`flush()` call:

```lua
function init(conf)
  queue = EventQueue.new(conf)
end

function write(event)
  queue.sc_event = sc_event.new(event, queue.sc_params.params, ...)
  if queue.sc_event:is_valid_category()
     and queue.sc_event:is_valid_element()
     and queue.sc_event:is_valid_event() then
    queue:format_accepted_event()   -- format + EventQueue:add()
  end
  return flush()
end
```

- **`EventQueue:format_accepted_event()`** picks a per-category/element formatter (or a user-supplied template), builds `formated_event`, then calls **`EventQueue:add()`**.
- **`EventQueue:add()`** pushes the formatted event into `sc_flush`'s own per-category/element queue — the buffer is literally owned by `sc_flush`, not by `EventQueue`.
- **`EventQueue:build_payload()` / `:send_data()`** are connector-specific callbacks (e.g. JSON body construction + a cURL POST) handed to `sc_flush` as function pointers, so the generic flush logic never needs to know about HTTP.

### 8.3 `sc_event`: validation and filtering

`sc_event` implements, in order, the checks that decide whether an event is worth keeping:

1. **`is_valid_category()`** / **`is_valid_element()`** — whitelist match against the user's `accepted_categories` / `accepted_elements` configuration (e.g. `"neb"`, `"host_status,service_status"`). This is the direct functional equivalent of the legacy C++-facing `filter()` (§4), now evaluated in Lua.
2. **`is_valid_event()`** — dispatches by category (`neb`/`storage`/`bam`), then runs connector custom code, then walks further per-field checks:
   - **Status** (`is_valid_event_status`): compares against a configured accepted-status list, e.g. `host_status = "0,1,2"`.
   - **State type / acknowledgement / downtime / flapping** state filters.
   - **Group whitelist/blacklist** (`is_valid_hostgroup`/`is_valid_servicegroup`): looks the object's groups up via `sc_broker`, then applies `accepted_hostgroups` (whitelist) and/or `rejected_hostgroups` (blacklist).
   - **Severity / poller filters** follow the same accepted/rejected pattern.

An event that fails any of these checks is simply dropped in Lua — it never reaches `EventQueue:add()` — but as noted in §7, from Broker's perspective it is still implicitly acknowledged the next time `write()`/`flush()` successfully acks a batch.

### 8.4 `sc_flush`: batching

`sc_flush` maintains one queue per BBDO category/element pair and decides when to actually push data out, based on two independent triggers evaluated in the connector's module-level `flush()`:

- **Size-based**: `sc_flush:get_queues_size() > params.max_buffer_size` (default `1`, i.e. by default every event triggers an immediate flush attempt).
- **Age-based**: `os.time() - sc_flush.last_global_flush > params.max_all_queues_age` (default `5` seconds).

When a flush is triggered, `sc_flush:flush_all_queues(build_payload, send_data)` calls the connector's `build_payload`/`send_data` callbacks (batched, homogeneous or mixed depending on `send_mixed_events`), and clears the flushed queues (`reset_all_queues()`) only on success. `sc_flush` itself only ever returns a **boolean** (did the send succeed?) — never an event count.

The connector's module-level `flush()` translates that boolean into what gets returned to Broker (§7): `true` if there was nothing pending or the batch send succeeded; `false` if a send failed, or if pending events exist but are not yet old/big enough to flush.

---

## 9. End-to-End Example: One `host_status` Event

```mermaid
sequenceDiagram
    participant Engine as multiplexing::engine
    participant Failover as processing::failover
    participant Binding as luabinding
    participant EQ as EventQueue / sc_event / sc_flush
    participant API as External API (e.g. Splunk)

    Engine->>Failover: dispatch neb::host_status event
    Failover->>Binding: write(event)
    Binding->>Binding: convert event -> Lua table/userdata (broker_event.cc)
    Binding->>EQ: write(event)
    EQ->>EQ: sc_event.new(event) + is_valid_category/element/event()
    alt event passes all filters
        EQ->>EQ: format_accepted_event() -> add() (queued in sc_flush)
    else event rejected
        EQ-->>Binding: (no-op, event dropped)
    end
    EQ->>EQ: flush(): check max_buffer_size / max_all_queues_age
    alt flush triggered
        EQ->>API: build_payload() + send_data() (HTTP POST / etc.)
        API-->>EQ: success / failure
    end
    EQ-->>Binding: true (flushed or nothing pending) / false
    Binding-->>Failover: N events acked / 0
    Failover->>Engine: muxer.ack_events(N)
```

---

## 10. Key File References

| Concern | File |
|---|---|
| Endpoint config parsing, script hash, cache loading | `broker/lua/src/factory.cc` |
| Endpoint lifecycle (`open()`) | `broker/lua/src/connector.cc` |
| Lua state, `init`/`write`/`filter`/`flush` contract | `broker/lua/src/luabinding.cc`, `broker/lua/inc/.../luabinding.hh` |
| Broker↔Lua stream adapter | `broker/lua/src/stream.cc` |
| Event → Lua table/userdata conversion | `broker/lua/src/broker_event.cc` |
| `broker_cache` bindings | `broker/lua/src/broker_cache.cc` |
| `broker`/`broker_log`/`broker_socket` bindings | `broker/lua/src/broker_utils.cc`, `broker_log.cc`, `broker_socket.cc` |
| Ack/retention loop | `broker/core/src/processing/failover.cc` |
| Endpoint → failover wiring | `broker/core/src/config/applier/endpoint.cc` |
| Shared Lua library | `modules/centreon-stream-connectors-lib/*.lua` |
| Reference connector (modern pattern) | `centreon-certified/splunk/splunk-events-apiv2.lua` |
| Reference connector (legacy `filter()` pattern) | `centreon-certified/splunk/splunk-states-http-apiv1.lua` |
