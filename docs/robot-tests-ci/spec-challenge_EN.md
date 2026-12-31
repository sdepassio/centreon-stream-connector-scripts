# Spec challenge — robot-tests-ci

- Spec reviewed: v4.3 (`spec_EN.md`, `spec_FR.md`, 2026-12-31; v4.2 committed in 6569786, v4.3 not committed)
- Iteration: 6 (targeted: C-39 to C-42, one branch per lot, work on the fork only, delivery plan)
- **Verdict: APPROVED**
- Count: 0 blocking, 0 major, 3 minor

## Iteration 6

### Status of the iteration 5 findings

| ID   | Status   | Comment                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| ---- | -------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| C-39 | resolved | §1 records the decision (Actions on the fork for LOT-6 only), Q-1 is gone, LOT-5 says "GitHub Actions is not used". §10 LOT-6 lists the two manual dispatches of AC-16 (`build_lib=false`, `build_connectors` true and false) with the expected `detect-changes` outputs, job graph, `stream-connectors` running despite the failed library build and the `robot-status` message, and says delivery is not a discriminating observation on the fork. PR A (in scope) and PR B (out of scope, AC-17) are based on `robot-tests/lot-6` as decided on Q-2 v4.2, closed without merge, throwaway branches deleted. Checked: `on.pull_request` of `stream-connectors-ci.yml` has no branch filter, so a pull request based on `robot-tests/lot-6` does trigger the workflow. |
| C-40 | resolved | AC-22 places the copy at `centreon-certified/splunk/<other name>.lua`, accepted by REQ-5c.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| C-41 | resolved | AC-19 checks the conventions of REQ-28a, including a concurrency expression that differs for two manual dispatches on the same branch, and cites REQ-28a.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| C-42 | resolved | The branch pushed to the fork is `robot-tests/lot-6` (the AC-21c branch, no `.claude/` nor `docs/`), never `add-robot-tests`; each push and pull request is confirmed by the user.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |

### User decisions

- **One branch per lot**: §10 rules name `robot-tests/lot-<n>`, each created from the previous lot branch
  (`robot-tests/lot-1a` from `develop`), never `.claude/` nor `docs/`, review on
  `git diff <previous lot>...<lot>`. AC-21a (LOT-1a, rerun on LOT-1b to LOT-4) lists the lot's files against the
  previous lot branch, all under `tests/robot/`; AC-21b (LOT-5) allows `robot-tests.yml` in addition; AC-21c (LOT-6)
  checks the cumulated diff against `develop` (exactly the two shared workflows modified, nothing under `.claude/`,
  `docs/`, `modules/`, `centreon-certified/`, `packaging/`). Consistent. In the repository, `develop`,
  `origin/develop`, `sdepassio/develop` and `robot-tests/lot-1a` are all at `be9d6bf` today; see C-43 if `develop`
  moves.
- **Nothing pushed nor opened on Centreon, fork only**: §1, §3 (out of scope), §10 rules and §11 say so; Q-3 is
  closed. The former "after the merge, by the user" checks (full AC-15, AC-16 after the packaging jobs, AC-18, layer
  cache of REQ-26b, real run of LOT-5/AC-19, unchanged delivery of REQ-31) are kept as out-of-scope checks "if and
  when the code is integrated into Centreon", listed in §3, §9 item 7 and §10 LOT-6, and the residual risk is stated
  in §8 ("a regression of the main CI that review and the fork checks cannot show stays possible"). A search for
  "merge", "final pull request" and "Centreon repository" (EN) and "fusion", "PR finale", "dépôt Centreon" (FR)
  outside the changelog finds no leftover that assumes a push or a pull request to Centreon. The §8 "Fork PRs"
  paragraph describes the behaviour on fork pull requests, which now also applies to PR A and PR B: correct.

### Traceability, lots and EN/FR

- 55 REQ and 35 AC defined in each file; the §10 table holds each one exactly once ("AC-3 to AC-9" expanded),
  checked by script on both files. EN and FR hold the same sequence of `REQ`/`AC`/`LOT`/`Q`/`C` references (`diff`
  empty) and the same `robot-tests/lot-*` names. The FR diff v4.2→v4.3 mirrors the EN one.
- v4.3 does not touch §4 (requirements) nor the §10 table: `git diff 6569786` only shows the header, §1, §3, AC-15 to
  AC-19, AC-21c, §8, §9, §10 rules/LOT-5/LOT-6, §11 and the changelog. v4.2 changes are those listed in its changelog
  (C-39 to C-42, branches per lot) and match the iteration 5 proposals. No other change of substance.
- Lots unchanged since iteration 5: each one testable on its own, sizes plausible (LOT-1a ~330, LOT-1b ~250, LOT-2
  ~300, LOT-3 ~150, LOT-4 ~170, LOT-5 ~90, LOT-6 ~130 with ~80 in shared workflows).

### Findings

| ID   | Severity | Location                                                        | Finding                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  | Proposal                                                                                                                                                                                                                                                                                                                                                                |
| ---- | -------- | --------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| C-43 | minor    | AC-21a, AC-21b, AC-21c                                          | The checks use `git diff --diff-filter=M --name-only develop` (two dots: `develop` tip against the working tree). Local `develop` tracks `origin` = `centreon/centreon-stream-connector-scripts`. If it is updated during the work (several lots, several days), files changed upstream show as modified (reversed changes): AC-21a/b would no longer be empty and AC-21c would list more than the two workflows, for a reason unrelated to the lot. The review rule uses three dots (`<previous>...<lot>`), the AC two. | Compare with the merge base: `git diff --diff-filter=M --name-only develop...HEAD` (and `git diff --name-only develop...HEAD` in AC-21c), or name the base commit (`be9d6bf`, start of `robot-tests/lot-1a`). Optionally use the same three-dot form for "files of the lot" (`<previous lot>...HEAD`) and say the check runs on the committed lot (clean working tree). |
| C-44 | minor    | §10 rule "each AC ... whose validation checks it", AC-15, AC-18 | AC-15 and AC-18 are assigned to LOT-6, but neither can be run within this work (out of scope, §3); the same holds for part of AC-16 and for the layer cache of REQ-26b. The rule says the lot's validation checks each of its AC, so the LOT-6 validation report has no defined status for them, and a tester could block LOT-6 or report them as failed.                                                                                                                                                                | In the §10 rule (or in LOT-6 verification), add the exception: AC-15, AC-18 and the part of AC-16 after the packaging jobs are reported in the LOT-6 validation as "outside this work, covered by the review table and PR A / the dispatches", and LOT-6 is validated without them.                                                                                     |
| C-45 | minor    | §1, §10 rules, LOT-6                                            | The deliverable is "the set of lot branches `robot-tests/lot-<n>` on the fork", but only the push of `robot-tests/lot-6` is described (LOT-6). When `robot-tests/lot-1a` to `robot-tests/lot-5` are pushed to the fork is not said (after each lot's validation, or all at the end), nor that each push is confirmed by the user. Pushing them triggers no workflow (`push` only on `develop`, `master` and release tags; `schedule` and `workflow_dispatch` of `robot-tests.yml` need the default branch).              | In the §10 rules: each lot branch is pushed to the fork after the lot is validated and committed, with the user's confirmation at that time; it triggers no workflow (reason above). Or state that only `robot-tests/lot-6` is pushed if that is the intent, and correct §1 accordingly.                                                                                |

### Questions for the user

None. C-43 to C-45 can be applied by the writer without a new challenge round. Note for the coordinator (not a spec
finding): the "Open points" and "To resume" sections of `STATUS.md` are stale (they still mention AC-18/AC-19 "after
the merge" and the phase 3 resume steps).

## Iteration 5 (spec v4.1, history)

### Status of the iteration 4 findings

| ID   | Status   | Comment                                                                                                                                                                                                                                                                                                                                                                                                   |
| ---- | -------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| C-32 | resolved | LOT-1a "environment started" / LOT-1b "observation", with REQ-10a/10b, AC-1a/AC-1c, REQ-32a/32g, AC-23a/23g split as proposed. Accepted deviation: REQ-5c (path validation, ~70 lines with its self-test) sits in LOT-1b, not LOT-1a. It keeps LOT-1a at ~330; LOT-1a only reads committed suite data, locally, so the temporary absence of validation is acceptable, and the LOT-1a review note says so. |
| C-33 | resolved | Table of conditions per trigger mandatory in the LOT-6 review, §8 says REQ-31 is only verified by review before the merge, AC-15/AC-16 checked after the merge by the user. The fork part must now follow the new decision: see C-39.                                                                                                                                                                     |
| C-34 | resolved | LOT-5 verified locally (review, `actionlint`, `yamllint`, optional command line), AC-19 reworded as a static check, real run after the merge.                                                                                                                                                                                                                                                             |
| C-35 | resolved | Variant accepted: REQ-24d in LOT-4 with AC-25 (rebuild forced with `--no-cache`, visible in the BuildKit log), which is observable locally and is what REQ-32d documents; AC-19 checks the explicit `--no-cache` in the workflow. Better than my LOT-6 option. The layer cache of REQ-26b is checked after the merge (no AC), acceptable.                                                                 |
| C-36 | resolved | Family Dockerfiles allowed (§10 LOT-3), REQ-2a/2b unchanged, estimates lowered.                                                                                                                                                                                                                                                                                                                           |
| C-37 | resolved | New §10 rule, each finding placed in the lot that creates the code (details below).                                                                                                                                                                                                                                                                                                                       |
| C-38 | resolved | AC-21a to AC-21c use `--diff-filter=M` and the files touched by the lot commits; AC-21c also excludes `.claude/` and `docs/`.                                                                                                                                                                                                                                                                             |

### Reintegrated review findings (V2)

| Finding                                                                                 | Lot                  | Created by that lot                  | Verification                                                                         |
| --------------------------------------------------------------------------------------- | -------------------- | ------------------------------------ | ------------------------------------------------------------------------------------ |
| REQ-5c path validation, symbolic links, self-test                                       | LOT-1b               | yes (entry point script)             | AC-24, runnable without an image; see C-40 for AC-22                                 |
| REQ-6 `check_reaper_interval=1`                                                         | LOT-1a               | yes (engine configuration)           | review of the engine configuration (changelog); acceptable for a configuration value |
| REQ-24c missing package message (packages, distrib, channels)                           | LOT-4                | yes (source and channel options)     | review and one-off local run (user decision on Q-2)                                  |
| REQ-28a manual dispatches do not cancel each other                                      | LOT-5                | yes (`robot-tests.yml`)              | review only, not named in AC-19 or AC-21b: see C-41                                  |
| REQ-29 `robot-status` with `permissions: {}`, message when `detect-changes` did not run | LOT-6                | yes                                  | LOT-6 review table; the "packaging job failed" message is visible on a fork dispatch |
| REQ-30 single write of `connectors`                                                     | LOT-6                | yes                                  | review, and `published_packages` unchanged in the fork dispatch outputs              |
| REQ-32d, REQ-32e, REQ-32g README points                                                 | LOT-4, LOT-5, LOT-1b | yes (each describes code of its lot) | AC-23d, AC-23e, AC-23g                                                               |

### Traceability, lots and EN/FR

- 55 REQ and 35 AC defined in each file (90 identifiers, same list); the §10 table holds each of them exactly once
  (checked by script, "AC-3 to AC-9" expanded). EN and FR contain the same sequence of `REQ`/`AC`/`LOT`/`Q`
  references (`diff` empty); the §10 tables only differ by "to"/"à".
- Each REQ has an AC in its own lot, except the review-only items listed above (REQ-6 value, REQ-24c message, REQ-28a
  conventions) and the LOT-6 REQs whose AC are checked after the merge (AC-15, AC-16) or by the review table.
- LOT-1a is testable alone: AC-1a needs no injection (the Suite Setup checks `overriding parameter: send_data_test`,
  REQ-10a), AC-10 holds with one output. LOT-1b adds the control round-trip, so AC-20 (a) now fails in the Suite Setup
  as written. LOT-2 to LOT-6 are unchanged since iteration 4, apart from REQ-24d/AC-25 moving to LOT-4, which needs
  nothing from LOT-5.
- Sizes are plausible: LOT-1a ~330 (half static configuration), LOT-1b ~250, LOT-2 ~300, LOT-3 ~150, LOT-4 ~170,
  LOT-5 ~90, LOT-6 ~130 (~80 in shared workflows).

### Substance unchanged since v3.2

`git diff --word-diff HEAD` (HEAD holds v3) only shows the v3.1/v3.2 changes already checked at iteration 4, the
lot splits, and the V2 findings listed above (REQ-5c, REQ-6, REQ-24c message, REQ-28a, REQ-29 `robot-status`,
REQ-30, REQ-32d/e/g), plus AC-19 (static check), AC-25 and the §1 decisions. No other change of substance.

### Fork checks of LOT-6 (new user decision)

Checked in the repository and on GitHub (read only):

- `stream-connectors-ci.yml` runs on `workflow_dispatch`, `pull_request`, and `push` on `develop`, `master` and the
  release tags only. No workflow of the repository runs on a push of another branch: pushing the LOT-6 branch to the
  fork triggers nothing, only the dispatch does.
- The fork's `develop` is at `be9d6bf`, same as the local `develop`: `stream-connectors-ci.yml` is there, so
  `gh workflow run stream-connectors-ci.yml --ref <LOT-6 branch>` works and uses the branch version of the file.
  `centreon/security-tools` is public, so `dependency-scan` can run.
- A dispatch always sets `robot` and `ci` to `true`. It shows the `detect-changes` outputs of both workflows, the job
  graph for `robot=true`, that `stream-connectors` still runs when the forced library build fails with
  `build_lib=false` (REQ-29), `use_local_lib=false`, and the `robot-status` "packaging job failed" message. The
  delivery jobs are skipped on the fork in any case (packaging fails), so "delivery skipped" is not a discriminating
  observation there; REQ-31 stays review-only, as §8 says.
- The `pull_request` cases (`robot` filter in and out of scope, AC-17) need pull requests opened on the fork (base: the
  fork's `develop`), and AC-18 needs a push to `develop`, which the user refused (C-34). Neither is covered by the
  decision "push the LOT-6 branch and dispatch `stream-connectors-ci.yml` on it".

### Findings

| ID   | Severity | Location                                               | Finding                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          | Proposal                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| ---- | -------- | ------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| C-39 | major    | §9 item 6 and 7, §10 LOT-5 and LOT-6 verification, Q-1 | Q-1 is decided (Actions enabled on the fork for LOT-6 only) but the spec still makes the fork checks conditional. §9 item 6 also lists, on the fork, "a PR in scope, a PR out of scope (AC-17), a branch push (AC-18)": a push of the LOT-6 branch triggers nothing, AC-18 needs a push to the fork's `develop` (refused), and the PR cases need pull requests opened on the fork, not covered by the decision. A tester following the spec would try pushes or PRs the user did not authorise, or report AC-17/AC-18 as unchecked. LOT-6 changes the shared CI: its verification must be exact. | v4.2: (1) record the decision in §1/§10 and remove Q-1; LOT-5 says "Actions not used for LOT-5". (2) Fork checks of LOT-6 = the two dispatches of AC-16 (`build_lib=false`, `build_connectors` true and false) on the LOT-6 branch: `detect-changes` outputs of both workflows, job graph, `stream-connectors` running despite the failed library build, `robot-status` message; say that delivery is skipped on the fork anyway (not discriminating). (3) The `pull_request` filter (in and out of scope) and the `push` case are verified by the review table before the merge, and AC-17 and AC-18 after the merge by the user (AC-18 on the merge push to `develop`, AC-17 on the first PR out of scope); add them to §9 item 7. (4) Optional, if the user agrees (question below): two pull requests on the fork itself (LOT-6 branch, and a throwaway branch with a change under `centreon-certified/kafka/`), closed afterwards, to observe AC-17 and the in-scope `robot` filter before the merge. |
| C-40 | minor    | AC-22, REQ-5c                                          | REQ-5c and AC-22 come in the same lot (LOT-1b). AC-22 suggests "a temporary copy of the pilot connector under another file name" without saying where. A copy outside `centreon-certified/<directory>/` (for example in the temporary suite directory) is now refused by REQ-5c, so AC-22 would fail for a reason unrelated to extensibility.                                                                                                                                                                                                                                                    | In AC-22, say that the copy is placed at a path accepted by REQ-5c (for example `centreon-certified/splunk/<other name>.lua`, uncommitted).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |
| C-41 | minor    | AC-19, AC-21b, REQ-28a                                 | REQ-28a lists checkable conventions (SHA pins with version comment, `ubuntu-26.04`, read-only `contents`, concurrency that does not cancel a manual dispatch with another, `timeout-minutes`) but AC-19 and AC-21b only check `actionlint` and `yamllint`. The concurrency rule is one of the V2 findings to reintegrate (C-37); without being named in an AC, it can be missed again.                                                                                                                                                                                                           | Add to AC-19 (static check, no extra cost): actions pinned by SHA with the version in a comment, `ubuntu-26.04`, `permissions: contents: read`, `timeout-minutes`, and a concurrency group whose expression differs for two manual dispatches on the same branch (for example contains `github.run_id` for `workflow_dispatch`).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| C-42 | minor    | §10 rules, LOT-6 verification                          | `add-robot-tests` carries the `.claude/` and `docs/robot-tests-ci/` commits (4a3daab, ecdd6ca). Pushing it to the fork for LOT-6 would publish them, whereas the user wants them out of the final PR.                                                                                                                                                                                                                                                                                                                                                                                            | In the LOT-6 verification, push to the fork the branch rebuilt from `develop` with the lot commits only (the AC-21c branch), not `add-robot-tests`; the push stays subject to the user's confirmation (`STATUS.md`).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |

### Questions for the user

- **Fork PRs (C-39, item 4)**: besides the dispatches on the LOT-6 branch, may we open two pull requests on the fork
  itself (base: the fork's `develop`, closed afterwards, nothing merged) to check AC-17 and the `robot` path filter
  before the merge? Otherwise these cases are checked by the review table, then after the merge by you.

## Iteration 4 (spec v4, history)

- Spec reviewed: v4 (`spec_EN.md`, `spec_FR.md`, 2026-12-31)
- Iteration: 4 (targeted on the delivery plan, section 10)
- **Verdict: CHANGES REQUESTED**
- Count: 0 blocking, 2 major, 5 minor

### Substance unchanged between v3.2 and v4

`HEAD` (ecdd6ca) holds spec **v3**, not v3.2, so `git diff -- docs/robot-tests-ci/spec_EN.md` also shows the v3.1 and
v3.2 changes. Every difference found is either announced in the changelog or a renumbering:

- v3.1: REQ-30 (`extra_connectors` added after `published_packages`, C-30), REQ-5a and REQ-23a (connector path from
  the suite data, C-31), AC-22 (connector file other than the pilot's).
- v3.2: REQ-6 (`passive_host_checks_are_soft` removed), AC-13 (rewording), AC-20 (second mutation), §6 (`liblua` on
  Debian).
- v4: splits only. Each split REQ/AC, recombined, gives the v3 text back. Two points checked in detail:
  - REQ-24: the `rpm -q`/`dpkg-query` lines of the two stream connectors packages move to REQ-24c (LOT-4). The final
    state is the same as v3; before LOT-4 only `checkout` exists, so these lines would say "not installed" anyway.
  - REQ-26: "layer cache except nightly and its dispatch" becomes "no cache in nightly and its dispatch" (REQ-26a) plus
    "layer cache under `workflow_call`" (REQ-26b). Equivalent, since the workflow has only these three triggers.
- AC-19: the only new wording is the artifact sentence, already required by REQ-27 (and the REQ-24d, REQ-27 citations).
  AC-21a and AC-21b are new checks, but they only apply REQ-1 at the end of LOT-1 and LOT-5.
- Sections 6 to 9: only reference renumbering, the `liblua` note (v3.2), the pointer to section 10 and the last bullet
  of section 9.

### Traceability and EN/FR consistency

- 52 REQ and 31 AC are defined in each file. Each of them appears in exactly one row of the §10 table (checked by
  script: no duplicate, no missing, no extra), and the per-lot lists below the table match the table.
- Each REQ has at least one AC in its own lot, except the missing package report of REQ-24c (Q-2, see below) and
  REQ-24d (C-35).
- EN and FR hold the same sequence of 668 `REQ`/`AC`/`LOT`/`Q` references (`diff` empty). The §10 table is identical;
  the FR AC-19 carries the artifact sentence. No divergence of meaning found in §10 and §11.

### Lot independence and order

- LOT-1: every REQ is exercised by its AC with the main output only (REQ-11a through the "no second object" check of
  AC-2, REQ-12 through AC-1a, REQ-22 and REQ-23a through AC-22). AC-20 mutation (a) fails in the Suite Setup with one
  output, as stated.
- LOT-2 adds outputs, objects and keywords on top of LOT-1; REQ-12 is generic ("each output that can produce
  payloads"), so the dedup-off output is picked up without changing LOT-1 logic. Non-regression is stated (AC-10 over
  three logs).
- LOT-3 needs LOT-2 only because AC-12 runs the full suite; LOT-4 needs the five images; LOT-5 needs `repository` and
  the five images; LOT-6 needs LOT-5, LOT-4 and the stability check. Order and dependencies are consistent.
- Size estimates of LOT-2 to LOT-6 are plausible (LOT-6 ~70 lines in the shared workflows matches the 72 lines of the
  first development recorded in `STATUS.md`). LOT-3 can shrink, see C-36.

### LOT-1 size (Q-1): recommendation

The Q-1 alternative does not reach its goal. A control round-trip (REQ-11a) is "a HARD state change of the control
service **followed by waiting for its payload on output X**". So a LOT-1a Suite Setup "with its control round-trip"
already needs command injection (REQ-9a), log polling and payload extraction and parsing (REQ-10). LOT-1b would only
keep the AC-2 test case and its field assertions: about 50 lines against about 500. The review load of LOT-1 would not
move.

A split that does balance the load cuts between **environment** and **observation**:

- **LOT-1a — environment up** (~330 lines, about half of it static configuration): REQ-1, REQ-2a, REQ-3a, REQ-4a,
  REQ-5a, REQ-6, REQ-7, REQ-8, REQ-24a, and the configuration part of REQ-10 (output parameters, number typing,
  Suite Setup check of `overriding parameter: send_data_test with value: 1`). AC: AC-1a without the control
  round-trip (image built, checkout mounted read-only, `centengine` and `cbd` started, pilot loaded, one smoke test
  case, exit 0, results and versions file), AC-10, AC-21a, README sections prerequisites / run / results.
- **LOT-1b — observation** (~200 lines): REQ-9a, the payload part of REQ-10 (extraction, parsing of concatenated JSON
  objects), REQ-11a, REQ-12, REQ-14, REQ-22, REQ-23a. AC: AC-2, AC-20, AC-22, the control round-trip part of AC-1a,
  README sections injection/observation and "add a connector".

Each half is functional and testable alone, and the most review-heavy logic (polling, round-trip, parsing, the source
of the past flakiness risks) is reviewed separately from the plumbing. The cost is one more renumbering (REQ-10,
AC-1a, REQ-32a/AC-23a). If the user prefers no further spec change, the fallback is to keep LOT-1 whole and review it
in two passes (static files, then script and keywords). I recommend the split: the user asked for this plan because
the review was too big, and LOT-1 is the lot with the most new logic.

### LOT-6 and CI checks on the fork (Q-3)

Keeping the `workflow_call` part of `robot-tests.yml` in LOT-6 is justified: the cache keys contain `github.run_id`,
so a separate lot would have no runnable AC, and LOT-6 stays small (~120 lines, ~70 in shared files).

Checked in the repository about what the fork can show:

- In `stream-connectors-ci.yml`, `detect-changes` needs `dependency-scan`, a reusable workflow from
  `centreon/security-tools` called without `secrets: inherit`. In `stream-connectors.yml`, `detect-changes` needs no
  secret; `package` needs `HARBOR_CENTREON_PULL_*` and the GPG secrets. So on the fork, if `dependency-scan` runs, the
  `robot`, `lib`, `connectors`, `delivered_connectors` and `published_packages` outputs and the job graph are
  observable; nothing after packaging is.
- `gh run list` on `sdepassio/centreon-stream-connector-scripts` returns no run: Actions has probably never run on the
  fork (disabled by default on forks).
- `workflow_dispatch` only works for a workflow file present on the default branch (`develop` on the fork).
  `stream-connectors-ci.yml` is there, so AC-16 dispatches with `--ref <branch>` are possible; `robot-tests.yml` is
  not (C-34).

### Findings

| ID   | Severity | Location                                  | Finding                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  | Proposal                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| ---- | -------- | ----------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| C-32 | major    | §10 LOT-1, Q-1                            | LOT-1 is estimated at ~550 lines, almost twice the target, in a plan made because the review was too big. The Q-1 alternative is not effective: the LOT-1a Suite Setup control round-trip already needs injection, polling and payload parsing, so LOT-1b would be ~50 lines.                                                                                                                                                                                                            | Replace the Q-1 alternative with the environment / observation split described above (LOT-1a ~330, LOT-1b ~200), splitting REQ-10, AC-1a and REQ-32a/AC-23a accordingly, and submit it to the user as the recommended option, with "LOT-1 whole, reviewed in two passes" as fallback.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     |
| C-33 | major    | §9 item 6, §10 LOT-6, Q-3, AC-15, AC-16   | §9 item 6 still plans AC-15 on "the PR that adds the harness". With the user decision (no push to `centreon/*`), that PR is a fork PR, where §8 says packaging fails and `robot-status` is red: AC-15 can never pass there, nor on the fork. Q-3 moves the full check "after the merge" without saying who does it, where, or what LOT-6 validation then requires. The main residual risk, a delivery regression (REQ-31), is then covered by review only, and the spec does not say it. | Resolve Q-3 in §9 and §10: (1) on the fork, observe the `detect-changes` outputs of both workflows (`robot`, `connectors` with `splunk`, `delivered_connectors` = `[]`, `published_packages` unchanged), the job graph and the `robot-status` message, for a PR in scope, a PR out of scope, a push and the two AC-16 dispatches; prerequisites: Actions enabled on the fork and `dependency-scan` running there; (2) make the per-trigger expression table (as in iteration 3) a required item of the LOT-6 code review; (3) record the rest of AC-15/AC-16 (cache restore, robot jobs on built packages, artifacts, delivery skipped) as a post-merge check by a maintainer with access to the Centreon repository; (4) state in §8 that REQ-31 is verified by review before the merge. |
| C-34 | minor    | §10 LOT-5 verification, AC-19             | "Manual dispatch on the fork" is not possible as written: `workflow_dispatch` needs the workflow file on the fork's default branch, and Actions has never run on the fork.                                                                                                                                                                                                                                                                                                               | State the procedure: enable Actions on the fork, put `robot-tests.yml` on the fork's `develop` (or switch the fork's default branch to the lot branch for the check), then `gh workflow run robot-tests.yml --ref <branch>`. Both need a push to the fork, to be approved by the user.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| C-35 | minor    | REQ-24d in LOT-5, AC-19                   | On GitHub-hosted runners a plain `docker build` has no layer cache, so AC-19 "no Docker layer cache" is true without REQ-24d. REQ-24d (extra build options) is not observable in LOT-5; its only real consumer is the layer cache of REQ-26b in LOT-6. No AC observes that layer cache either (gap already in v3).                                                                                                                                                                       | Move REQ-24d to LOT-6, where it is used, and check the layer cache there from the build log (cache import). Or keep it in LOT-5 and state that AC-19 checks the explicit no-cache option in the job log.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| C-36 | minor    | REQ-2a, REQ-2b, §10 LOT-3 and LOT-4 sizes | The estimates assume five separate Dockerfiles (~45 lines each in LOT-3, then ~15 lines each in LOT-4). REQ-2 asks for one image "definition" per distribution, which allows one Dockerfile per family (el, deb) with build arguments (base image, Centreon version, repository URL format). Five near-duplicate files cost more to write, review and maintain.                                                                                                                          | Say in §10 that LOT-3 may turn the el9 Dockerfile into an el family file and add a deb family file with build arguments (implementer's choice), and lower the LOT-3 and LOT-4 estimates if so. No REQ change needed.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| C-37 | minor    | §10 LOT-1 (estimate), LOT-6               | The first development review findings accepted by the user at V2 (`STATUS.md`) are not carried into the plan: validation of the connector path read from the suite data and refusal of symbolic links, with its test (S-1, S-6, REQ-5a, LOT-1), and `permissions` on `robot-status` (S-2, LOT-6). They will come back one review later, and the LOT-1 estimate does not count them.                                                                                                      | Add one line in §10: the V2 findings apply to the lots that create the code concerned (S-1/S-6 in LOT-1 or LOT-1a, S-2 in LOT-6), and count them in the LOT-1 estimate. The coordinator can give the developer those findings without the archived code.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| C-38 | minor    | AC-21a, AC-21b                            | `git diff develop --stat` lists added and modified files together, so "no change to existing files" is read by eye. The branch also carries `.claude/` and `docs/` files that are not on `develop` (commit 4a3daab); they are added files, so AC-21a to AC-21c hold, but they will be in the final PR.                                                                                                                                                                                   | Use `git diff --diff-filter=M --name-only develop` (empty for AC-21a and AC-21b, the two workflows for AC-21c). Whether `.claude/` and `docs/robot-tests-ci/` belong to the final PR is a user question, not a spec change.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |

### Status of iteration 3 findings

| ID   | Status   | Comment                                                                                                  |
| ---- | -------- | -------------------------------------------------------------------------------------------------------- |
| C-30 | resolved | REQ-30: extra connectors added after `published_packages` is computed (v3.1).                            |
| C-31 | resolved | REQ-5a and REQ-23a: connector path from the suite's Lua output definitions; AC-22 now catches it (v3.1). |

### Questions for the user

- **Q-1 (LOT-1)**: split LOT-1 into "environment" (~330 lines) and "observation" (~200 lines) as recommended in C-32,
  or keep it whole (~550 lines) with a review in two passes?
- **Q-2 (missing package report)**: agree with the writer's proposal (review plus a one-off local check in LOT-4, no
  new AC).
- **Q-3 (AC-15, AC-16)**: do you accept that, before the merge, AC-15 and AC-16 are only checked on the fork up to the
  packaging jobs plus a review of the job graph, and that the rest (and REQ-31 in real conditions) is checked after
  the merge by a maintainer of the Centreon repository? Who would that be?
- **Fork (LOT-5, LOT-6)**: may Actions be enabled on `sdepassio/centreon-stream-connector-scripts`, and may
  `robot-tests.yml` be pushed to the fork's `develop` (or the default branch switched temporarily) for the LOT-5
  dispatch?
- **Final PR content**: should `.claude/` and `docs/robot-tests-ci/` be part of the PR that adds the harness?

## Iteration 3 (spec v3, history)

- Spec reviewed: v3 (`spec_EN.md`, `spec_FR.md`, 2026-12-30)
- Iteration: 3
- **Verdict: APPROVED**
- Count: 0 blocking, 0 major, 2 minor

### Checks done against the repository

#### Second side effect found by the writer (dispatch with `build_lib=false` and `build_connectors=false`)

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

#### No change to delivery when no robot file is touched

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

#### Other checks

- **EN/FR consistency**: 32 REQ and 23 AC in both files. The sequence of REQ/AC/C/Q references is identical (`diff`
  is empty). Strings and values (`robot tests skipped: a packaging job failed`, 30 s, `0 2 * * *`, 60 min) are
  identical. REQ-29 matches between EN and FR.
- **Facts in §1**: the cache keys, `path: ./*.<package_extension>`, the meaning of `use_local_lib` (`lib_cache_key`
  empty when `false`) and the dispatch delivery rules match `stream-connectors.yml` and `stream-connectors-ci.yml`.

### Status of iteration 2 findings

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

### Findings

| ID   | Severity | Location                          | Finding                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      | Proposal                                                                                                                                                                                                                                                   |
| ---- | -------- | --------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| C-30 | minor    | REQ-30 (`published_packages`)     | REQ-30 does not say whether `extra_connectors` is added before or after `published_packages` is computed. On a PR that changes the library without changing a connector (`lib` = `robot` = `true`, `build_all_connectors=false`, `test_published_connectors=true`): if `splunk` is added to `unique_folders` first, it leaves `published_packages`, so its "published package vs new library" test is replaced by a test of the package built from the same code. If it is added after, `splunk` is tested both ways. Both are acceptable, but "nothing else changes" is not exactly true in the first case. | Say it in one line in REQ-30. Simplest: add the extra connectors to `connectors` only, after `published_packages` is computed, so the published list stays exactly as it is today.                                                                         |
| C-31 | minor    | REQ-5 (`checkout` source), REQ-23 | With the `checkout` source, the connector is mounted "to `/usr/share/centreon-broker/lua/`". REQ-23 forbids any change to the script logic for a new connector. Nothing says how the script knows which connector file(s) to mount: the whole `centreon-certified/` tree flattened, a path given in the Lua output definitions of the suite, or the pilot file written in the code (which would contradict REQ-23). AC-22 can pass with a second suite that reuses the pilot, so it would not reveal this.                                                                                                   | State in REQ-5 that the files to mount come from the suite data (for example the connector path in the Lua output definitions), or that every apiv2 connector of the checkout is mounted. Add this item to the README "add a connector" section if needed. |

### Size and simplicity

v3 is shorter than v2 in the parts that were over-specified (SHA-256, scan, AC-23), and the CI wiring is still the
minimum needed by the user decision "PR packages built in the run". No speculative configuration is left.

### Questions for the user

None. The two minor findings can be fixed by the writer or during implementation, with no user decision.
