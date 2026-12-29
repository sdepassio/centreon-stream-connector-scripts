# Downtime Status Replay

**Ticket:** CTOR-2043  
**Scope:** `sc_event`, `sc_storage`, all event stream connectors

---

## Functional Overview

### Problem

When a host or service enters a scheduled downtime, stream connectors configured with `in_downtime=0` silently drop all alerts for that object. This is the expected behaviour: the target system (PagerDuty, ServiceNow, Datadog, etc.) is not notified while the downtime is active.

However, if the status of the object **changes** during the downtime (for example, a service goes from `OK` to `CRITICAL`), the connector has no way to communicate this. When the downtime ends, the target system is unaware of the degraded state, and no alert is ever sent.

### Solution

This feature adds automatic status replay at downtime end:

1. **When a downtime starts**, the current status of the host or service is recorded.
2. **During the downtime**, if the status changes relative to the value recorded at step 1, the most recent event is stored. If the status returns to its original value, the stored event is discarded.
3. **When the downtime ends**, if a status-change event was stored, it is replayed through the connector's normal processing pipeline. The target system is notified of the actual state exactly once.

### Key Behaviours

| Scenario | Result |
|---|---|
| Status unchanged during downtime | No event sent on downtime end |
| Status changed during downtime, then restored | No event sent on downtime end |
| Status changed during downtime, still degraded at downtime end | One event sent on downtime end |
| `in_downtime` ≠ 0 (downtime events are accepted) | Feature inactive, behaviour unchanged |

The replay sends **one event** only — the last recorded state change. There is no flood of accumulated events.

---

## Technical Overview

### Modified Files

| File | Change |
|---|---|
| `modules/centreon-stream-connectors-lib/sc_storage.lua` | New valid storage key patterns for downtime objects |
| `modules/centreon-stream-connectors-lib/sc_event.lua` | Downtime start/end detection, event storage and replay logic |
| All event connectors under `centreon-certified/` | Register the pending event handler in `init()` |

---

### `sc_storage.lua`

Two new accepted key patterns were added to the valid keys list:

```lua
"downtime_host_%d+"          -- e.g. downtime_host_42
"downtime_service_%d+_%d+"   -- e.g. downtime_service_42_99
```

These keys hold the downtime state for a given host or service across broker restarts via the persistent storage backend.

---

### `sc_event.lua`

#### New function: `sc_event.set_pending_event_handler(handler)`

A module-level function that registers a callback. This callback is invoked by the library when a stored pending event must be dispatched (i.e., when the downtime ends and a status change was recorded).

```lua
-- handler signature
function(broker_event_table)
  -- broker_event_table: the stored host_status or service_status event,
  -- with scheduled_downtime_depth forced to 0
end
```

The handler is set once per connector, in `init()`.

---

#### Modified: `is_valid_element()`

When the element is a downtime event (`bbdo.elements.downtime`) **and** `params.in_downtime == 0`, the function now performs additional processing before returning the standard validity result:

**On downtime start** (`is_valid_downtime_event_start()` returns true):
- Reads the current state of the host/service from `broker_cache`
- Stores `{ object_type, status, downtime_start, downtime_end }` under the key `downtime_host_<id>` or `downtime_service_<host_id>_<svc_id>` in persistent storage

**On downtime end** (`is_valid_downtime_event_end()` returns true):
- Reads `{ object_type, status, broker_event }` from storage
- If a `broker_event` is present and a handler is registered:
  - Deletes `broker_event` from storage immediately (prevents duplicate dispatch on the second end event — broker sends both a cancellation and a deletion event)
  - Decodes the JSON-serialised event
  - Sets `scheduled_downtime_depth = 0` on the decoded event
  - Calls `pending_event_handler(decoded_event)`

---

#### Modified: `is_valid_event_downtime_state()`

When `params.in_downtime == 0` and `scheduled_downtime_depth > 0` (the event is in an active downtime):

- Resolves the storage key for the object (`downtime_host_*` or `downtime_service_*`)
- Reads the stored `status` (recorded at downtime start)
- Compares it with the current `event.state`:
  - **Different** → stores `broker.json_encode(self.broker_event)` under the key `broker_event` (overwrites any previously stored event)
  - **Same** → stores `nil` under `broker_event` (clears any previously stored event)
- Returns `false` regardless (the event is still dropped during the downtime)

The event is serialised as a JSON string explicitly to remain independent of the storage backend's internal type handling.

---

### Event Connectors

Every event connector under `centreon-certified/` was updated to register the handler inside its `init()` function:

```lua
function init(conf)
  queue = EventQueue.new(conf)
  sc_event.set_pending_event_handler(function(pending_broker_event)
    write(pending_broker_event)
  end)
end
```

When the pending event handler fires, it calls `write()` with the stored broker event. Since `scheduled_downtime_depth` is already set to `0`, the event passes `is_valid_event_downtime_state()` and is processed normally through the connector's validation, formatting, and flush pipeline.

Metrics connectors (`*-metrics-apiv2.lua`) were not modified as they do not handle host/service status events.

---

### Data Flow Diagram

```
[Downtime start event received]
  └── is_valid_element()
        └── is_valid_downtime_event_start() == true
              └── broker_cache: read current status
              └── storage: set downtime_<type>_<id> = { status, object_type, ... }

[Host/service status event received during downtime]
  └── is_valid_event_downtime_state()
        └── scheduled_downtime_depth > 0 AND in_downtime == 0
              └── storage: read stored status
              ├── state != stored.status  → storage: set broker_event = json_encode(event)
              └── state == stored.status  → storage: set broker_event = nil
        └── return false  (event is dropped)

[Downtime end event received]
  └── is_valid_element()
        └── is_valid_downtime_event_end() == true
              └── storage: read { broker_event }
              └── broker_event != nil AND handler registered
                    └── storage: delete broker_event  (dedup guard)
                    └── broker.json_decode(broker_event)
                    └── decoded.scheduled_downtime_depth = 0
                    └── pending_event_handler(decoded_event)
                          └── write(decoded_event)  [connector]
                                └── normal validation + format + flush
```

---

### Configuration

No new parameters are exposed. The feature activates automatically for any connector where `in_downtime=0` (the default). Setting `in_downtime=1` or higher disables the feature because downtime filtering is not applied in that case.

