# Spec challenge — robot-tests-ci

- Spec reviewed: v3 (`spec_EN.md`, `spec_FR.md`, 2026-12-30)
- Iteration: 3
- **Verdict: APPROVED**
- Count: 0 blocking, 0 major, 2 minor

## Checks done against the repository

### Second side effect found by the writer (dispatch with `build_lib=false` and `build_connectors=false`)

Confirmed in `.github/workflows/stream-connectors-ci.yml`:

- Today, on `workflow_dispatch`, `lib` = `build_lib`, `connectors` = `build_connectors`, and `ci` is always `true`.
  `stream-connectors` only runs when `connectors` or `lib` is `true`, so with both inputs unchecked no build job runs.
- With the `robot` forcing, `stream-connectors` would run, with `build_all_connectors = (ci == 'true') = true`.
  `stream-connectors-delivery` today only checks `stream-connectors.result == 'success'` and
  `delivered_connectors != '[]'`. `delivered_connectors` comes from the `stream-connectors.yml` path filter, which does
  not depend on the inputs. So connectors could be delivered from a dispatch where the user asked for nothing. The side
  effect is real.

The fix (REQ-29) is correct and minimal:

- **Delivery condition** "`connectors` or `lib` is `true` (or `promote_connectors`)": today `stream-connectors` never
  runs without `connectors` or `lib` at `true`, so this extra condition is a no-op for every existing case. It only
  blocks the new case (run forced by `robot` alone). `promote_connectors` stays in its own OR branch, so tags are not
  affected.
- **Forced library build failure only blocks `stream-connectors` when `lib` is `true`**: same result as today when
  `lib` is `true`. When `lib` is `false`, the library job did not run before (result `skipped`, which did not block),
  so not blocking on its failure keeps the current behaviour of the existing connectors build.
- **Library delivery**: `deliver_lib` needs `build_lib` on dispatch and `lib_code` on PR/push. A library built only
  for `robot` (dispatch with `build_lib=false`, or a PR without `lib_code`) has `deliver_lib = false`.
  `stream-connectors-lib-delivery` stays skipped. No change needed, and the spec makes none.

### No change to delivery when no robot file is touched

Case by case, with the expressions of REQ-29:

| Trigger                                              | `robot` | Result                                                                                                                                                                                                                     |
| ---------------------------------------------------- | ------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| PR outside the robot filter                          | `false` | Conditions identical to today. `use_local_lib`: the library job only runs when `lib` is `true`, so `lib == 'true' && success` is the same as `success`. The delivery condition is a no-op. Same `extra_connectors` (`[]`). |
| Push `develop` / `master`                            | `false` | Same reasoning, identical graph and delivery (AC-18).                                                                                                                                                                      |
| Release tag                                          | `false` | `lib`/`connectors` = `false`, builds skipped as today. Deliveries through `promote_lib` / `promote_connectors`, untouched.                                                                                                 |
| Dispatch `build_lib=true`                            | `true`  | Library already built, `use_local_lib` unchanged, delivery unchanged. `splunk` is already in the connectors (`build_all_connectors`).                                                                                      |
| Dispatch `build_lib=false`, `build_connectors=true`  | `true`  | Library forced but `use_local_lib = false` (as today, where the job was skipped). Its failure does not block. `deliver_lib = false`. Connector delivery identical (AC-16).                                                 |
| Dispatch `build_lib=false`, `build_connectors=false` | `true`  | New builds (library and all connectors, cost stated in §8), nothing delivered (AC-16).                                                                                                                                     |

The only visible effects outside the robot jobs are stated in §8: forced packaging and `test-packages` jobs can turn
`ci-status` red, a dispatch always builds everything, and fork PRs. Delivery is unchanged for every trigger, so REQ-31
holds.

### Other checks

- **EN/FR consistency**: 32 REQ and 23 AC in both files. The sequence of REQ/AC/C/Q references is identical (`diff`
  is empty). Strings and values (`robot tests skipped: a packaging job failed`, 30 s, `0 2 * * *`, 60 min) are
  identical. REQ-29 matches between EN and FR.
- **Facts in §1**: the cache keys, `path: ./*.<package_extension>`, the meaning of `use_local_lib` (`lib_cache_key`
  empty when `false`) and the dispatch delivery rules match `stream-connectors.yml` and `stream-connectors-ci.yml`.

## Status of iteration 2 findings

| ID   | Status                     | Comment                                                                                                                                                                                                                                                                                                                |
| ---- | -------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| C-18 | resolved                   | Round-trip defined per output (REQ-11). REQ-12 covers every output that can produce payloads. AC-5 synchronises on the dedup-off output, both for N and for the final count. REQ-21/AC-9: polling for the log line, absence of payload true by construction.                                                           |
| C-19 | resolved                   | `use_local_lib` restricted to `lib == 'true'` (REQ-29, REQ-31). AC-16 replaced by the dispatch case, which tests both sub-cases. The second side effect is fixed (see above).                                                                                                                                          |
| C-20 | refusal accepted (partial) | REQ-23 is now accurate and lists the four places (suite, package list, filter + `extra_connectors`, restore by key). The README must describe them (REQ-32, AC-23). That fixes the major part, a false statement. Refusing the single JSON list for one connector is justified (YAGNI). See C-31 for one missing item. |
| C-21 | resolved                   | REQ-3: same repositories as `test-packages`, explicit Lua dependencies only for `checkout`.                                                                                                                                                                                                                            |
| C-22 | resolved                   | REQ-26: same `actions/cache/restore` version and same `path`.                                                                                                                                                                                                                                                          |
| C-23 | resolved                   | §8 (effect on `ci-status`, fork PRs) and REQ-32.                                                                                                                                                                                                                                                                       |
| C-24 | resolved                   | Explicit `robot-status` message (REQ-29), §8.                                                                                                                                                                                                                                                                          |
| C-25 | resolved                   | REQ-7 (no queue or retention file left), §8.                                                                                                                                                                                                                                                                           |
| C-26 | resolved                   | REQ-5: packages pinned to `unstable`. AC-14 and §6 match.                                                                                                                                                                                                                                                              |
| C-27 | resolved                   | Scan removed from REQ-28, out of scope in §3.                                                                                                                                                                                                                                                                          |
| C-28 | resolved                   | SHA-256 removed, versions file = `rpm -q`/`dpkg-query` plus file names. AC-23 merged.                                                                                                                                                                                                                                  |
| C-29 | resolved                   | REQ-5 (last layer), REQ-26 (backend left free), §8 (quota).                                                                                                                                                                                                                                                            |

## Findings

| ID   | Severity | Location                          | Finding                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      | Proposal                                                                                                                                                                                                                                                   |
| ---- | -------- | --------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| C-30 | minor    | REQ-30 (`published_packages`)     | REQ-30 does not say whether `extra_connectors` is added before or after `published_packages` is computed. On a PR that changes the library without changing a connector (`lib` = `robot` = `true`, `build_all_connectors=false`, `test_published_connectors=true`): if `splunk` is added to `unique_folders` first, it leaves `published_packages`, so its "published package vs new library" test is replaced by a test of the package built from the same code. If it is added after, `splunk` is tested both ways. Both are acceptable, but "nothing else changes" is not exactly true in the first case. | Say it in one line in REQ-30. Simplest: add the extra connectors to `connectors` only, after `published_packages` is computed, so the published list stays exactly as it is today.                                                                         |
| C-31 | minor    | REQ-5 (`checkout` source), REQ-23 | With the `checkout` source, the connector is mounted "to `/usr/share/centreon-broker/lua/`". REQ-23 forbids any change to the script logic for a new connector. Nothing says how the script knows which connector file(s) to mount: the whole `centreon-certified/` tree flattened, a path given in the Lua output definitions of the suite, or the pilot file written in the code (which would contradict REQ-23). AC-22 can pass with a second suite that reuses the pilot, so it would not reveal this.                                                                                                   | State in REQ-5 that the files to mount come from the suite data (for example the connector path in the Lua output definitions), or that every apiv2 connector of the checkout is mounted. Add this item to the README "add a connector" section if needed. |

## Size and simplicity

v3 is shorter than v2 in the parts that were over-specified (SHA-256, scan, AC-23), and the CI wiring is still the
minimum needed by the user decision "PR packages built in the run". No speculative configuration is left.

## Questions for the user

None. The two minor findings can be fixed by the writer or during implementation, with no user decision.
