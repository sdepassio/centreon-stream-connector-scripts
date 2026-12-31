# Specification — robot-tests-ci

Robot Framework functional tests for the stream connectors, and their integration in the GitHub Actions CI.

- Spec version: v4.3
- Date: 2026-12-31
- Branch of this document: `add-robot-tests` (fork only); code branches: one per lot (section 10)

## 1. Context

No Jira ticket. The need comes from a scoping discussion with the user, summarised in
`docs/robot-tests-ci/brief.md`. User decisions are recorded in `docs/robot-tests-ci/STATUS.md`.

Today the repository has no functional test of the stream connectors running inside a real centreon-broker. The
existing tests (`tests/packaging/`, run by `.github/actions/test-packages`) only check that packages install, that the
Lua modules load, and that each apiv2 connector file can be executed by a plain `lua` interpreter outside broker.
Nothing checks what a connector actually formats and sends when broker gives it real events.

Decisions made by the user:

- Start from scratch: no reuse of earlier work from other branches.
- A single pilot connector: `centreon-certified/splunk/splunk-events-apiv2.lua`. Other connectors come in later
  iterations.
- Real centreon-engine and centreon-broker, installed from the Centreon repositories in Docker images. No broker
  simulation.
- All the distributions packaged by the project, both on pull requests and in the nightly run.
- CI: on every pull request in scope (job-level path filter), on a nightly schedule at 02:00 UTC on `develop`, and on
  manual dispatch. A manual dispatch of `stream-connectors-ci.yml` always runs the robot jobs. Not a required check at
  first. GitHub default notifications only.
- Observation through `send_data_test` only.
- On pull requests, the tests install the stream connectors packages built in the same CI run from the PR code. In
  the nightly run, they install the packages published in the `unstable` channel of the Centreon `plugins` repository.
- Centreon repository channel: `stable` on pull requests; `unstable` plus `stable` in the nightly run, with the
  repository each package comes from recorded in the results.
- Changing `stream-connectors-ci.yml` and `stream-connectors.yml` is accepted, and so is the extra packaging cost on
  pull requests in the robot scope.
- Images are built in each job with a Docker layer cache, except in the nightly run (no cache).
- Locally, the default source of the code under test is the repository checkout.
- The development is delivered in seven lots (section 10), each one developed, reviewed, validated and committed on its
  own.
- The work is done on the fork `sdepassio/centreon-stream-connector-scripts` only. Nothing is pushed to the official
  Centreon repository and no pull request is opened there. The deliverable is the set of lot branches
  `robot-tests/lot-<n>` on the fork (section 10). Any integration into the Centreon repository is outside this work
  (section 3).
- CI checks are done locally or on the fork. GitHub Actions is enabled on the fork for LOT-6 only: manual dispatches
  of `stream-connectors-ci.yml` on the LOT-6 branch, and two pull requests opened on the fork itself, based on the
  LOT-6 branch and closed without merge (section 10). Nothing is pushed to the fork's `develop`. The checks that need
  the Centreon repository (packaging secrets, default branch) are outside this work (section 3).
- Each lot is developed and committed on its own branch, created from the branch of the previous lot (section 10). The
  working documents (`docs/robot-tests-ci/`, `.claude/`) stay on the `add-robot-tests` branch of the fork; the lot
  branches contain neither `.claude/` nor `docs/robot-tests-ci/`.

How packages are built and shared today (facts from the repository, used by this spec):

- `stream-connectors-ci.yml` runs on every PR. Its `detect-changes` job (`dorny/paths-filter`) decides which jobs run,
  and its `ci-status` job (`if: always()`) aggregates the result, so the workflow has no `on.paths`.
- `stream-connectors-lib.yml` (reusable) builds the library package. It is saved in the GitHub Actions cache under the
  key `<sha>-<run_id>-<package_extension>-<distrib>`.
- `stream-connectors.yml` (reusable) builds one package per connector directory listed in the `connectors` output of
  its `detect-changes` job, saved under the key `<sha>-<run_id>-<package_extension>-<connector_path>-<distrib>`
  (`connector_path` = `splunk` for the pilot package `centreon-stream-connector-splunk`). Its `test-packages` jobs
  restore them with `actions/cache/restore` and `path: ./*.<package_extension>`. When its `use_local_lib` input is
  true, they also restore the library of the run instead of using the published one.
- Artifacts are only uploaded when the PR carries the `upload-artifacts` label, so the cache is the sharing mechanism.
- The keys contain `github.run_id`. A job that restores these packages must therefore be part of the
  `stream-connectors-ci.yml` run.
- Pushes to `develop` deliver the changed packages to the `unstable` channel of the Centreon `plugins` repository. On
  pull requests nothing is delivered. On `workflow_dispatch`, the connectors listed in `delivered_connectors` are
  delivered when `stream-connectors` succeeds, and the library when `build_lib` is set and it changed (or
  `deliver_lib` is set).

## 2. Goal

Provide a Robot Framework harness that runs a real centreon-engine and centreon-broker in Docker, injects events, and
checks the payloads the pilot connector `splunk-events-apiv2` formats. The harness runs locally and in GitHub Actions
on every packaged distribution, tests the packages built from the PR on pull requests and the published packages
every night, and lets more connectors be added later.

## 3. Scope / Out of scope

### Scope

- A Robot Framework harness under `tests/robot/`: Docker images (one per distribution), engine and broker test
  configuration, shared keywords, and a single entry point script with three sources for the code under test (built
  packages, published packages, repository checkout).
- A functional test suite for the pilot `splunk-events-apiv2.lua`. It covers the events the pilot accepts with its
  default parameters (`accepted_categories=neb`, `accepted_elements=host_status,service_status`), the default filters
  that apply to them (`hard_only`, `acknowledged`, `in_downtime`, service status dedup), and the missing mandatory
  parameter case.
- A new reusable workflow `.github/workflows/robot-tests.yml`, also triggered by a nightly schedule and by manual
  dispatch.
- Limited changes to `stream-connectors-ci.yml` and `stream-connectors.yml`, so that on pull requests the robot jobs
  run in the same run as the packaging jobs, behind a job-level path filter and a dedicated status job.
- Harness documentation in English and French (two separate files).

### Out of scope

- Any connector other than the pilot, including `splunk-metrics-apiv2.lua` and every apiv1 connector.
- Any change to the connectors code, to the shared library `modules/centreon-stream-connectors-lib/`, or to packaging
  (`packaging/`).
- Any change to `.github/` other than the new workflow and the changes listed in REQ-29 and REQ-30.
- Making the robot tests a required check.
- Sending to a real Splunk instance, or to any service outside the test container.
- Testing the HTTP/cURL sending path of the connector (request headers, HTTP return code handling, proxy, retries),
  and a local HTTP receiver. This may come in a later iteration.
- Acknowledgement and downtime events as payloads: the pilot does not accept them by default and has no format
  function for them.
- Optional features: `format_file` templates, custom code, triggers, macros, host/service group filters, metrics,
  BAM.
- Host status dedup (`enable_host_status_dedup`) as a tested behaviour.
- BBDO 2 (only the BBDO version used by default by the installed broker is tested).
- Centreon Web, a database (MariaDB) and the SQL/storage outputs of broker.
- arm64 images (the Centreon RPM repositories used by the project are x86_64).
- Running the robot tests on pushes to `develop` or `master` and on release tags (the nightly run covers `develop`).
- A dependency scan in `robot-tests.yml` (Python dependency changes arrive through PRs, already scanned by
  `stream-connectors-ci.yml`).
- Extra notification channels for nightly failures.
- Changes to the root `README.md` or `CONTRIBUTE.md`.
- Any push or pull request to the official Centreon repository, and the integration of the lot branches into it.
- The checks that can only run on the Centreon repository (packaging secrets, default branch), to be done if and when
  the code is integrated into Centreon: the full run of AC-15 (first pull request in the robot scope), the part of
  AC-16 after the packaging jobs (manual dispatch), AC-18 (push into `develop`), the layer cache of REQ-26b, the real
  run of LOT-5 (first nightly of `robot-tests.yml`, AC-19) and the observation of an unchanged delivery (REQ-31). They
  stay in this specification as the checks to make at that point; within this work they are covered by review and by
  the fork checks only (sections 8 to 10).

## 4. Requirements

### Harness and environment

- **REQ-1** All the harness files (suites, keywords, engine/broker configuration, Dockerfiles, entry point script,
  Python requirements, documentation, and a `tests/robot/.gitignore` for the results directory) must live under
  `tests/robot/`. Outside it, only the new workflow (REQ-25a, REQ-25b) and the changes of REQ-29 and REQ-30 are
  allowed.
- **REQ-2a** The harness must provide a Docker image definition for el9, built from the same base image as the existing
  `test-packages` job (`almalinux:9`, pulled from Docker Hub), for the `linux/amd64` platform.
- **REQ-2b** The harness must provide a Docker image definition for each other distribution packaged by the project:
  el8, el10, bookworm and trixie, built from the same base images as the existing `test-packages` jobs (`almalinux:8`,
  `almalinux:10`, `debian:bookworm`, `debian:trixie`, pulled from Docker Hub), for the `linux/amd64` platform. With
  REQ-2a, the harness then has one image definition per packaged distribution.
- **REQ-3a** The el9 image must install centreon-engine and centreon-broker (the engine broker module, `cbd`, and the
  Lua output) from the Centreon `standard` repository, at the Centreon version given for el9 in section 6, with the
  `stable` channel. Packages must be installed from the same repositories as `test-packages` (Centreon `standard` and
  `plugins`, plus EPEL and crb), limited to the selected channels. With the `checkout` source, the image must also
  install explicitly the runtime Lua dependencies declared in
  `packaging/connectors-lib/centreon-stream-connectors-lib.yaml` and `packaging/connectors/splunk.json`.
- **REQ-3b** The el8, el10, bookworm and trixie images must install the same packages as the el9 image (REQ-3a), at the
  Centreon version given for their distribution in section 6, from the same repositories as `test-packages` for that
  distribution (Centreon `standard` and `plugins`, plus EPEL and powertools/crb on el, Debian on deb), limited to the
  selected channels, with the same explicit runtime Lua dependencies for the `checkout` source.
- **REQ-3c** Each image must support the channels of section 6: `stable`, or `unstable`, which enables `unstable` plus
  `stable`. With the packages and repository sources (REQ-5b), the package manager resolves the runtime Lua
  dependencies.
- **REQ-4a** The el9 image must contain Robot Framework at a version pinned in a requirements file under
  `tests/robot/`, installed in a Python virtual environment inside the image. Robot Framework must run inside the test
  container, next to engine and broker.
- **REQ-4b** The el8, el10, bookworm and trixie images must contain Robot Framework from the same requirements file,
  installed and run the same way as in the el9 image (REQ-4a).
- **REQ-5a** The harness must support the **checkout** source: the library and the connector of the repository
  checkout, mounted read-only at run time to the paths broker uses
  (`/usr/share/lua/<lua version>/centreon-stream-connectors-lib/` and `/usr/share/centreon-broker/lua/`). The Lua
  version must be found from the `liblua` library the broker Lua module is linked against, and the harness must stop
  with a clear message if it cannot be found. No stream connectors package is installed. This is the local default,
  and CI must not use it. The connector file(s) to mount must come from the suite data (the connector path given in
  the suite's Lua output definitions), never from a path written in the entry point script.
- **REQ-5c** With the `checkout` source, the entry point script must only accept, as a connector path read from the
  suite data (REQ-5a), a path of the form `centreon-certified/<directory>/<file>.lua` with no `..` component. It must
  refuse a path when the file, its directory or the `centreon-certified` directory itself is a symbolic link. On a
  refused path, it must stop with a clear message before starting the test container. The script must provide a
  self-test of these cases that runs without building an image.
- **REQ-5b** The harness must also support two other sources for the code under test, the source being chosen when the
  harness is run:
  - **packages**: `centreon-stream-connectors-lib` and `centreon-stream-connector-splunk` package files (`.rpm` or
    `.deb`) given in a local directory, one sub-directory per distribution. They must be installed together from those
    files, never replaced by a version from a repository. This is the pull request source in CI;
  - **repository**: the same two packages installed from the `unstable` channel of the Centreon `plugins` repository,
    pinned to that channel (for example `dnf --repo` / `apt -t`) even when `stable` is also enabled. This is the
    nightly source.

  With these two sources, the stream connectors packages must be installed in the last image layer, after engine,
  broker and the dependencies.

- **REQ-6** Engine and broker must run as plain processes in the container (no systemd), using a minimal static
  configuration committed under `tests/robot/`:
  - engine: hosts and services dedicated to the tests, each with an explicit, fixed host ID and service ID; passive
    checks accepted, active checks disabled; `max_check_attempts=1` for every host and service, except the ones used
    for SOFT states (REQ-16, REQ-17); `enable_notifications=0`,
    `enable_flap_detection=0`, `enable_event_handlers=0`; `check_reaper_interval=1` (shorter delay before check
    results are processed, hence a shorter suite); state retention disabled; external command file enabled;
  - engine broker module connected to `cbd` over the loopback interface;
  - `cbd`: only Lua outputs for the connectors under test, no SQL/storage output.
- **REQ-7** Each suite must provide its own Lua output definitions (one or more outputs, with typed parameters) in its
  suite directory. The shared keywords must build the `cbd` configuration from a common base and these definitions,
  start engine and broker in the Suite Setup with empty logs and without any broker queue or retention file left by a
  previous suite, and stop them in the Suite Teardown.
- **REQ-8** The test container must run without network access (`docker run --network none`). Network access is only
  used while the image is built.

### Event injection and observation

- **REQ-9a** Tests must produce broker events by writing external commands to the engine command file, starting with
  `PROCESS_SERVICE_CHECK_RESULT`.
- **REQ-9b** The shared keywords must also inject `PROCESS_HOST_CHECK_RESULT`, `ACKNOWLEDGE_SVC_PROBLEM` and
  `SCHEDULE_SVC_DOWNTIME` through the engine command file.
- **REQ-10a** Every pilot output must be configured with `send_data_test=1` (the connector then writes each payload to
  its log file as a `[send_data]: <payload>` line instead of sending it), a dedicated `logfile`, and `log_level=2` (so
  the filter warnings are written). `send_data_test` and `log_level` must be declared with the `number` type in the
  `cbd` Lua parameters (the library falls back to the default value for a string). The Suite Setup must check that
  each output log contains `overriding parameter: send_data_test with value: 1`. `http_server_url` must point to a
  loopback placeholder address.
- **REQ-10b** The keywords must extract the payloads from the log file (`[send_data]:` lines, REQ-10a), parse each one
  as a sequence of concatenated JSON objects (the format built by `EventQueue:build_payload`), and assert on the parsed
  fields, never on the raw string.
- **REQ-11a** Assertions must not rely on fixed sleeps:
  - a positive assertion must poll the log file until the expected payload appears or a timeout expires. The timeout
    must be configurable, with a default of 30 s (with the defaults, an event can stay queued more than 5 s before the
    flush);
  - a **control round-trip on output X** is a HARD state change of a dedicated control service
    (`max_check_attempts=1`), whose state alternates between OK and CRITICAL at each use and whose output carries a
    unique token, followed by waiting for its payload on output X. Each Lua output has its own queue: ordering only
    holds inside one output. Once the control payload is written on X, every earlier event has gone through the
    filters of X;
  - a negative assertion (no payload expected) on output X must be made after a control round-trip on X that follows
    the injection.
- **REQ-11b** A log count assertion (a filter warning expected) on output X must be made after a control round-trip on
  X that follows the injection (REQ-11a). It compares the count after that round-trip with a count taken after a
  control round-trip on X done just before the injection.
- **REQ-12** The Suite Setup must wait for a first control round-trip on each output that can produce payloads before
  any test case runs. This proves that engine has sent its configuration to `cbd` (the connector drops events of hosts
  unknown to the broker cache, `skip_anon_events=1`) and that the pilot is loaded.
- **REQ-13** Test cases must not depend on each other: each test case must use its own host or service objects, and
  each check result output must carry a token unique to the test case. Test cases of a suite run one after the other.

### Pilot coverage (`splunk-events-apiv2.lua`)

Unless stated otherwise, the requirements below are about the **main output**: default filter parameters.

- **REQ-14** A service HARD state change must produce exactly one payload object whose `event.output` contains the
  token. A second object with that token is a test failure. The envelope must carry the configured `index`, `source`
  and `host` values, `sourcetype` = `_json` (connector default) and an integer `time`. `event` must carry
  `event_type` = `service`, `state`, `state_type` = 1, `hostname`, `service_description` and `output` matching the
  injected check result.
- **REQ-15** A host HARD state change must produce exactly one payload object whose `event.output` contains the token,
  with `event_type` = `host`, `state`, `state_type` = 1, `hostname` and `output` matching the injected check result,
  and no `service_description`.
- **REQ-16** A service SOFT state must not produce any payload on the main output. (With the default parameters the
  service dedup filter runs before the `hard_only` filter and drops this event first, so this requirement checks the
  behaviour, not the `hard_only` filter.)
- **REQ-17** The `hard_only` filter must be proven on its own with a **dedup-off output**: a second pilot output,
  configured like the main one but with `enable_service_status_dedup=0` and its own log file. With dedup disabled, the
  event reaches `is_valid_event_state_type`. A service SOFT state must produce no payload with its token on that
  output, and the count of `event is not in an valid state type` warnings with `Current state type: 0` in that output
  log must increase (REQ-11b, round-trips on the dedup-off output).
- **REQ-18** A new check result that keeps the same HARD state, with a check time at least 1 s after the first one
  (the dedup compares timestamps in seconds), must not produce a new payload (`enable_service_status_dedup=1`).
- **REQ-19** A state change of a service with a sticky acknowledgement must not produce any payload (`acknowledged=0`),
  and the count of `is not in an valid ack state` warnings must increase (REQ-11b).
- **REQ-20** A state change of a service in an active downtime must not produce any payload (`in_downtime=0`), and the
  count of `is not in a valid downtime state` warnings must increase (REQ-11b).
- **REQ-21** On a **no-token output** (a third pilot output, configured like the main one but without `splunk_token`,
  with its own log file), the connector must log `Skipping event because a mandatory parameter is not set` and must not
  produce any payload. The log line is checked with polling. The absence of payload needs no control round-trip:
  `write` returns before formatting for every event on this output, so no `[send_data]:` line can ever be written.

### Extensibility

- **REQ-22** Engine/broker lifecycle, `cbd` configuration building, command injection, control round-trip, payload
  extraction and waiting must be shared keywords in a resource file that does not depend on the pilot. Pilot-specific
  items (Lua output definitions, expected fields) must stay in the pilot suite directory.
- **REQ-23a** Adding a connector whose dependencies are already in the images must not require any change to the
  Dockerfiles' structure, to the shared keywords or to the entry point script's logic. With the `checkout` source, the
  only required change must be its suite directory, with its Lua output definitions, which give the path of its
  connector file in the checkout (REQ-5a). The README must describe it (REQ-32g).
- **REQ-23b** With the packages and repository sources (REQ-5b), the only additional change required to add a
  connector must be its package in the package list of these sources. The README must describe it (REQ-32d).
- **REQ-23c** In CI, the only additional changes required to add a connector must be, in `stream-connectors-ci.yml`, its
  paths in the `robot` filter and its directory in `extra_connectors` (REQ-29), and, in `robot-tests.yml`, the restore
  of its package by cache key (REQ-26b). The README must describe them (REQ-32f).

### Local run

- **REQ-24a** A single entry point script under `tests/robot/` must build the image and run the suites in Docker for one
  distribution. It must:
  - use the `checkout` source (REQ-5a) and the `stable` channel by default;
  - force the `linux/amd64` platform;
  - work on Linux and on macOS with Docker Desktop;
  - write the results to a directory ignored by `tests/robot/.gitignore`: Robot `output.xml`, `log.html`,
    `report.html`, the engine, broker and connector logs, and a versions file holding the source, the channel, and the
    `rpm -q`/`dpkg-query` output (version and repository of origin) for centreon-engine and centreon-broker;
  - not change anything on the host outside that directory and Docker.
- **REQ-24b** The entry point script must also run the suites for all the distributions, and exit with a non-zero code
  if a distribution fails, after running the other ones.
- **REQ-24c** The entry point script must:
  - accept the source of the code under test (`checkout` by default, `packages` with a directory, `repository`; REQ-5a,
    REQ-5b) and the Centreon channel (`stable` by default, or `unstable`, which enables `unstable` plus `stable`;
    REQ-3c);
  - add to the versions file the `rpm -q`/`dpkg-query` output (version and repository of origin) for
    `centreon-stream-connectors-lib` and `centreon-stream-connector-splunk`, and, for the packages source, the names of
    the installed files;
  - when the image build fails on a missing package, fail with a message that names the missing package(s), the
    distribution and the enabled channels.
- **REQ-24d** The entry point script must accept extra Docker build options from the caller (for example `--no-cache`
  to force a rebuild, or a CI layer cache), without a separate build path.

### CI

- **REQ-25a** A new workflow `.github/workflows/robot-tests.yml` must have these triggers:
  - `schedule`, every day at 02:00 UTC (`0 2 * * *`, run by GitHub on the default branch `develop`);
  - `workflow_dispatch`, which behaves like the nightly run.

  In the nightly run and on its own manual dispatch, the source is `repository` and the channel is `unstable`.

- **REQ-25b** `robot-tests.yml` must also have a `workflow_call` trigger, with inputs for the source (`packages` or
  `repository`) and the channel. It is called by `stream-connectors-ci.yml` on pull requests and manual dispatch
  (REQ-29).
- **REQ-26a** The workflow must run one job per distribution (el8, el9, el10, bookworm, trixie) with `fail-fast: false`,
  and each job must call the entry point script of REQ-24a (single execution path for CI and local runs). In the
  nightly run and on its manual dispatch, images must be built without cache.
- **REQ-26b** With the `packages` source, each job must restore from the GitHub Actions cache, with
  `fail-on-cache-miss`, the library package (key `<sha>-<run_id>-<package_extension>-<distrib>`) and the pilot package
  (key `<sha>-<run_id>-<package_extension>-splunk-<distrib>`) built earlier in the same run. The restores must use the
  same `actions/cache/restore` version and the same `path` as `test-packages` (`./*.<package_extension>`), otherwise
  the cache version differs and the restore misses. When the workflow runs through `workflow_call`, images must be
  built with a Docker layer cache (backend left to the implementer).
- **REQ-27** Each job must upload its results directory (REQ-24a) as an artifact whose name contains the distribution,
  whatever the outcome of the job.
- **REQ-28a** The workflow must follow the repository conventions:
  - actions pinned by commit SHA with the version in a comment;
  - `ubuntu-26.04` runner;
  - read-only `contents` permission;
  - a concurrency group with `cancel-in-progress` for its own triggers, such that two manual dispatches on the same
    branch do not cancel each other;
  - a clean pass of the existing `actionlint` and `yaml-lint` jobs.

  In addition, each test job must set `timeout-minutes` (60 by default).

- **REQ-28b** The name of the concurrency group of `robot-tests.yml` must not collide with the group of the calling
  workflow when it runs through `workflow_call`.

- **REQ-29** `stream-connectors-ci.yml` must be changed as follows, and only as follows:
  - `detect-changes` gets a `robot` output. On `pull_request`, it is the result of a new path filter that holds the
    existing `ci` and `lib_code` anchors, `centreon-certified/splunk/**`, `packaging/connectors/splunk.json`,
    `packaging/connectors/centreon-stream-connectors.yaml`, `.github/scripts/render-connector-nfpm.sh`,
    `tests/robot/**` and `.github/workflows/robot-tests.yml`. On `workflow_dispatch`, it is `true`. On `push` (branches
    and tags), it is `false`;
  - `stream-connectors-lib` also runs when `robot` is `true`;
  - `stream-connectors` also runs when `robot` is `true`, and receives `extra_connectors: ["splunk"]` in that case
    (REQ-30). A failure of the library build must only block it when `lib` is `true`, as today;
  - the `use_local_lib` input passed to `stream-connectors` becomes
    `needs.detect-changes.outputs.lib == 'true' && needs.stream-connectors-lib.result == 'success'`, so that a library
    built only for the robot tests never changes which library the existing `test-packages` jobs use;
  - `stream-connectors-delivery` additionally requires that `connectors` or `lib` is `true` (or `promote_connectors`
    for tags, as today), so that a `stream-connectors` run forced only by `robot` never delivers anything;
  - a new `robot-tests` job calls `robot-tests.yml` with the `packages` source and the `stable` channel. It needs
    `detect-changes`, `stream-connectors-lib` and `stream-connectors`, and runs only when `robot` is `true` and both
    build jobs succeeded;
  - a new `robot-status` job (`if: always()`, `permissions: {}`) succeeds when `robot` is `false` or `robot-tests`
    succeeded. Otherwise it fails, with an explicit message saying that `detect-changes` did not run when it did not
    succeed, the message `robot tests skipped: a packaging job failed` when `robot-tests` was skipped, and a message
    saying the robot tests failed otherwise;
  - `robot-tests` and `robot-status` must not be added to the `needs` of `ci-status`.
- **REQ-30** `stream-connectors.yml` must get an optional input `extra_connectors` (JSON list of connector
  directories, default `[]`). Its connectors must be added to the `connectors` output of its `detect-changes` job, and
  never to `delivered_connectors`. They must be added after `published_packages` is computed (today from
  `unique_folders`, in the `list-connectors` step), so that `published_packages`, used by the existing `test-packages`
  jobs, stays exactly the same as without the input. The `connectors` output must be written only once, after
  `published_packages` is computed and the `extra_connectors` are added. Nothing else in this workflow changes.
- **REQ-31** No other file under `.github/` may be modified. Delivery behaviour must stay the same for every trigger:
  the library or a connector built only for the robot tests must never be delivered, and must never replace, in the
  existing `test-packages` jobs, the library they test against today.

### Documentation

The harness documentation is written in `tests/robot/README_EN.md` and `tests/robot/README_FR.md`, which must always
have the same sections. Each lot of section 10 completes them, so that they only describe what exists.

- **REQ-32a** The README files must document:
  - prerequisites;
  - running locally, for one distribution, with the default source (`checkout`) and channel (`stable`);
  - reading the results.
- **REQ-32b** The section on how events are injected and observed must also describe the log count assertion
  (REQ-11b) and the outputs used by the pilot suite (main, dedup-off, no-token).
- **REQ-32c** The README files must also document running locally for all the distributions, and how to update the
  Centreon version of a distribution.
- **REQ-32d** The README files must also document the three sources and the channel when running locally, the package
  list step of adding a connector (REQ-23b), and the fact that, locally, the Docker layer cache keeps the `unstable`
  packages of an earlier build, with the option to force a rebuild (REQ-24d).
- **REQ-32e** The README files must also document the CI behaviour of the nightly run and of the manual dispatch of
  `robot-tests.yml`, and the artifacts, which publish the configurations and logs of the suites.
- **REQ-32f** The README files must also document the CI behaviour on pull requests (path filter, packages built in the
  run, status job and its messages, effect on `ci-status`, fork PRs) and the CI steps of adding a connector (REQ-23c).
- **REQ-32g** The README files must also document:
  - how events are injected and observed (control round-trip per output);
  - how to add a connector, step by step, with the `checkout` source (REQ-23a), including the accepted form of the
    connector path (REQ-5c);
  - that the suites must only contain dummy values (tokens, URLs, names), because their configurations and logs are
    copied to the results directory;
  - how to run the self-test of the entry point script (REQ-5c).

## 5. Acceptance criteria

Object names (`robot-host-1`, `svc-hard`, …) and parameter values are examples. The implementation may choose others,
as long as each test case uses its own objects (REQ-13).

Common setup for AC-2 to AC-11: three pilot outputs in the same `cbd`, each with its own log file, `send_data_test=1`
and `log_level=2` (number type), `http_server_url=http://127.0.0.1:9/`, `splunk_index=robot_index`,
`splunk_source=robot_source`, `splunk_host=robot-central`:

- the main output, with `splunk_token=dummy-token` and every other parameter at its default value;
- the dedup-off output, like the main one plus `enable_service_status_dedup=0`;
- the no-token output, like the main one without `splunk_token`.

The main output comes with LOT-1a; the dedup-off and no-token outputs come with LOT-2 (section 10).

"After a control round-trip" means a control round-trip (REQ-11a) on the output under assertion, main output unless
stated otherwise.

- **AC-1a** (REQ-2a, REQ-3a, REQ-4a, REQ-5a, REQ-6, REQ-7, REQ-10a, REQ-24a)
  Given a machine with Docker,
  when `tests/robot/<entry point> el9` is run with the default source (`checkout`) and channel (`stable`),
  then the el9 image is built, the checkout is mounted read-only, `centengine` and `cbd` start inside the container,
  the Suite Setup finds `overriding parameter: send_data_test with value: 1` in the main output log (pilot loaded), a
  smoke test case of the pilot suite passes, the script exits with 0, and the results directory contains
  `output.xml`, `log.html`, `report.html`, `centengine.log`, the broker log, the main output connector log and the
  versions file. The versions file shows centreon-engine and centreon-broker at the Centreon version of el9 in section
  6, from the `stable` channel.
- **AC-1b** (REQ-17, REQ-21, REQ-24a)
  Given the pilot suite with its three outputs,
  when the AC-1a command is run,
  then the results directory contains the three connector logs.
- **AC-1c** (REQ-12)
  Given the pilot suite at the end of LOT-1b,
  when the AC-1a command is run,
  then `log.html` shows that the Suite Setup completed a control round-trip on the main output before the first test
  case started, and the run succeeds.
- **AC-2** (REQ-9a, REQ-10b, REQ-11a, REQ-14)
  Given the passive service `robot-host-1/svc-hard` in HARD OK,
  when `PROCESS_SERVICE_CHECK_RESULT;robot-host-1;svc-hard;2;CRITICAL <token>` is written to the command file,
  then within the timeout the main output log contains a `[send_data]:` line with exactly one JSON object whose
  `event.output` contains `<token>`, with `index` = `robot_index`, `source` = `robot_source`, `sourcetype` = `_json`,
  `host` = `robot-central`, an integer `time`, and `event` = { `event_type`: `service`, `state`: 2, `state_type`: 1,
  `hostname`: `robot-host-1`, `service_description`: `svc-hard` }. No second object with `<token>` exists after a
  control round-trip.
- **AC-3** (REQ-9b, REQ-10b, REQ-15)
  Given the passive host `robot-host-2` in HARD UP,
  when `PROCESS_HOST_CHECK_RESULT;robot-host-2;1;DOWN <token>` is written,
  then within the timeout exactly one payload object has `event.output` containing `<token>`, with
  `event` = { `event_type`: `host`, `state`: 1, `state_type`: 1, `hostname`: `robot-host-2` } and no
  `service_description` key.
- **AC-4** (REQ-11a, REQ-16)
  Given the passive service `robot-host-1/svc-soft` with `max_check_attempts=3` in HARD OK,
  when a single `PROCESS_SERVICE_CHECK_RESULT` with state 2 and `<token>` is written,
  then after a control round-trip no payload object of the main output has an output containing `<token>`.
- **AC-5** (REQ-11b, REQ-17)
  Given `robot-host-1/svc-soft-2` (`max_check_attempts=3`, its own fixed service ID) in HARD OK, and the count `N` of
  `event is not in an valid state type` warnings with `Current state type: 0` in the dedup-off output log, taken after
  a control round-trip on the dedup-off output,
  when a single result with state 2 and `<token>` is written,
  then after a control round-trip on the dedup-off output, that output has no payload object with an output
  containing `<token>`, its count of those warnings is greater than `N`, and its log contains
  `service_id: <svc-soft-2 ID> is not in a validated downtime, ack or hard/soft state`.
- **AC-6** (REQ-11a, REQ-18)
  Given `robot-host-1/svc-dedup` whose HARD CRITICAL payload (`<token-1>`) has been received on the main output,
  when at least 1 s later a second result with state 2 and `<token-2>` is written,
  then after a control round-trip exactly one main output payload object exists for `svc-dedup`, and none has an
  output containing `<token-2>`.
- **AC-7** (REQ-9b, REQ-11b, REQ-19)
  Given `robot-host-1/svc-ack` whose HARD CRITICAL payload has been received,
  when `ACKNOWLEDGE_SVC_PROBLEM;robot-host-1;svc-ack;2;0;0;robot;<comment>` (sticky) is written, a control round-trip
  is done and the count `N` of `is not in an valid ack state` warnings in the main output log is taken, then a result
  with state 1 (WARNING) and `<token>` is written,
  then after a control round-trip no payload object has an output containing `<token>`, and the count of those
  warnings is greater than `N`.
- **AC-8** (REQ-9b, REQ-11b, REQ-20)
  Given `robot-host-1/svc-downtime` in HARD OK,
  when a fixed `SCHEDULE_SVC_DOWNTIME` starting now and lasting one hour is written, the downtime is active (visible in
  the engine log), a control round-trip is done and the count `N` of `is not in a valid downtime state` warnings is
  taken, then a result with state 2 and `<token>` is written,
  then after a control round-trip no payload object has an output containing `<token>`, and the count of those
  warnings is greater than `N`.
- **AC-9** (REQ-21)
  Given the no-token output,
  when the AC-2 event is injected,
  then within the timeout the no-token output log contains
  `Skipping event because a mandatory parameter is not set`, and at the end of the suite it contains no `[send_data]:`
  line.
- **AC-10** (REQ-8, REQ-10a)
  Given a full run of the pilot suite,
  then the test container runs with `--network none`, each output log contains
  `overriding parameter: send_data_test with value: 1`, and no output log contains an `HTTP POST request` line.
- **AC-11** (REQ-13)
  Given the pilot suite,
  when it is run with the Robot option `--randomize tests`,
  then all the test cases pass.
- **AC-12** (REQ-2b, REQ-3b, REQ-4b, REQ-24b)
  Given a machine with Docker,
  when the entry point script is run for all distributions,
  then the suite runs on el8, el9, el10, bookworm and trixie. A failure on one distribution does not prevent the others
  from running, and the script exits with a non-zero code if at least one distribution failed.
- **AC-13** (REQ-5b, REQ-24c)
  Given a local directory holding, for el9, a `centreon-stream-connectors-lib` and a `centreon-stream-connector-splunk`
  package file,
  when the entry point script is run for el9 with the `packages` source and that directory,
  then the suite passes, neither the library nor a connector of the checkout is mounted in the container (the
  `tests/robot/` directory is mounted for every source), and the versions file lists those two file names.
- **AC-14** (REQ-3c, REQ-5b, REQ-24c)
  Given a machine with Docker,
  when the entry point script is run for el9 with the `repository` source and the `unstable` channel,
  then the versions file shows both stream connectors packages coming from the `unstable` channel of the `plugins`
  repository, and centreon-engine and centreon-broker at the Centreon version of el9 in section 6, with their
  repository of origin.
- **AC-15** (REQ-25b, REQ-26b, REQ-27, REQ-28b, REQ-29, REQ-30)
  Given a pull request that only changes files under `tests/robot/`,
  when `stream-connectors-ci.yml` runs,
  then `robot` is `true`, the library and the `splunk` packages are built for the five distributions,
  `delivered_connectors` of `stream-connectors` is `[]`, the existing `test-packages` jobs of `splunk` use the
  published library (no `lib_cache_key`), five `robot-tests` jobs restore the packages from the cache with the keys
  of REQ-26b, run the suite with the `stable` channel, and each uploads an artifact named after its distribution, even
  when it fails. `robot-status` reports the result. (Outside this work: checked if and when the code is integrated
  into Centreon, on its first pull request in the robot scope there; within this work, covered by the LOT-6 review and
  by pull request A on the fork; see sections 3 and 9.)
- **AC-16** (REQ-29, REQ-31)
  Given a manual dispatch of `stream-connectors-ci.yml` with `build_lib=false`,
  when it runs,
  then the robot jobs run on the library and `splunk` packages built in that run, `use_local_lib` is `false` (the
  existing `test-packages` jobs get no `lib_cache_key`), `stream-connectors-lib-delivery` is skipped, and the
  connectors delivered are the same as before the change: with `build_connectors=true`, the ones in
  `delivered_connectors`; with `build_connectors=false`, none (`stream-connectors-delivery` is skipped). (Within this
  work, both dispatches are run on the fork on the LOT-6 branch, up to the packaging jobs, which fail there without
  the secrets; the part after the packaging jobs is outside this work, to be checked if and when the code is
  integrated into Centreon; see sections 3 and 10, LOT-6.)
- **AC-17** (REQ-29)
  Given a pull request that only changes a file of another connector (for example under `centreon-certified/kafka/`),
  when `stream-connectors-ci.yml` runs,
  then `robot` is `false`, `robot-tests` is skipped, `robot-status` succeeds, and the other jobs run as they do today
  (the library is not built, `splunk` is not in the built connectors). (Checked with pull request B on the fork; see
  section 10, LOT-6.)
- **AC-18** (REQ-29, REQ-31)
  Given a push to `develop`,
  when `stream-connectors-ci.yml` runs,
  then `robot` is `false`, no robot job runs, and the built and delivered connectors are the same as before the change.
  (Outside this work: checked if and when the code is integrated into Centreon, on a push into its `develop`;
  within this work, covered by the LOT-6 review table; see section 3.)
- **AC-19** (REQ-25a, REQ-26a, REQ-27, REQ-28a)
  Given `robot-tests.yml` at the end of LOT-5, checked locally (review, `actionlint`, `yamllint`),
  then it holds a `schedule` trigger `0 2 * * *` and a `workflow_dispatch` trigger, one job per distribution (el8,
  el9, el10, bookworm, trixie) with `fail-fast: false`, and each job calls the entry point script with the
  `repository` source, the `unstable` channel and the explicit `--no-cache` build option (REQ-24d), and uploads its
  results directory with `if: always()` as an artifact whose name contains the distribution. It also follows the
  conventions of REQ-28a: every action pinned by commit SHA with the version in a comment, `ubuntu-26.04` runner,
  `permissions: contents: read`, `timeout-minutes` on each test job, and a concurrency group whose expression differs
  for two manual dispatches on the same branch (for example it contains `github.run_id` under `workflow_dispatch`), so
  that they do not cancel each other. Optionally, the command
  line of one job is run locally. The real run (first nightly) is outside this work (section 3).
- **AC-20** (REQ-14, REQ-15)
  Given two local, uncommitted changes to `EventQueue:format_event_service`, applied one at a time: (a) removal of
  the `output` field, (b) removal of the `service_description` field,
  when the pilot suite is run with the `checkout` source after each change,
  then with (a) the run fails and the failure message names `output` (the failure comes from the Suite Setup, because
  the control round-trip of REQ-11a uses a control service and waits for its output); with (b) the AC-2 test itself
  fails and its message names `service_description`. (One-off mutation check during development; each change is
  reverted.)
- **AC-21a** (REQ-1)
  Given the branch of LOT-1a, `robot-tests/lot-1a`, at the end of the lot (and, as non-regression, the branches of
  LOT-1b to LOT-4 at the end of their lot),
  then `git diff --diff-filter=M --name-only develop` is empty, and every file listed by
  `git diff --name-only <branch of the previous lot>` (`develop` for LOT-1a) is under `tests/robot/`.
- **AC-21b** (REQ-1, REQ-28a)
  Given the branch of LOT-5, `robot-tests/lot-5`, at the end of the lot,
  then `actionlint` and `yamllint` pass, `git diff --diff-filter=M --name-only develop` is empty, and every file
  listed by `git diff --name-only robot-tests/lot-4` is under `tests/robot/` or is `.github/workflows/robot-tests.yml`.
- **AC-21c** (REQ-1, REQ-28a, REQ-29, REQ-30, REQ-31)
  Given the branch of LOT-6, `robot-tests/lot-6`, on the fork at the end of the lot (it holds the commits of the seven
  lots),
  then `actionlint` and `yamllint` pass, `git diff --diff-filter=M --name-only develop` lists exactly
  `.github/workflows/stream-connectors-ci.yml` and `.github/workflows/stream-connectors.yml`, and
  `git diff --name-only develop` lists only files under `tests/robot/` and `.github/workflows/` (none under
  `.claude/`, `docs/`, `modules/`, `centreon-certified/` or `packaging/`).
- **AC-22** (REQ-5a, REQ-22, REQ-23a)
  Given a temporary, uncommitted second suite directory that reuses the shared keywords and provides its own Lua output
  definitions, which name a connector file of the checkout other than the pilot's, at a path accepted by REQ-5c (for
  example a temporary, uncommitted copy of the pilot connector at `centreon-certified/splunk/<other name>.lua`),
  when the entry point script is run with the `checkout` source,
  then that suite is run too, with its own `cbd` configuration, that connector file is mounted under
  `/usr/share/centreon-broker/lua/` and loaded by broker, without any change to the Dockerfiles, the entry point script
  or the workflows.
  For AC-23a to AC-23g, "the README files" means `tests/robot/README_EN.md` and `tests/robot/README_FR.md`, and each
  criterion also requires that both files have the same sections.

- **AC-23a** (REQ-32a)
  Given the README files at the end of LOT-1a,
  then both files exist with the sections of REQ-32a.
- **AC-23b** (REQ-32b)
  Given the README files at the end of LOT-2,
  then the injection and observation section describes the log count assertion and the three outputs of the pilot
  suite.
- **AC-23c** (REQ-32c)
  Given the README files at the end of LOT-3,
  then they describe how to run the suites for all the distributions and how to update the Centreon version of a
  distribution.
- **AC-23d** (REQ-23b, REQ-32d)
  Given the README files at the end of LOT-4,
  then they describe the three sources and the channel, the Docker layer cache that keeps the `unstable` packages
  locally and the option to force a rebuild, and the "add a connector" section lists the package list step.
- **AC-23e** (REQ-32e)
  Given the README files at the end of LOT-5,
  then the CI section describes the nightly run, the manual dispatch of `robot-tests.yml` and the artifacts, and
  says that the artifacts publish the configurations and logs of the suites.
- **AC-23f** (REQ-23c, REQ-32f)
  Given the README files at the end of LOT-6,
  then the CI section describes the pull request behaviour listed in REQ-32f, and the "add a connector" section lists
  every CI change of REQ-23c.
- **AC-23g** (REQ-23a, REQ-32g)
  Given the README files at the end of LOT-1b,
  then they hold the sections of REQ-32g. Someone following the "add a connector" section can produce the suite of
  AC-22 without reading the harness code.
- **AC-24** (REQ-5c)
  Given the entry point script at the end of LOT-1b,
  when its self-test is run (no image is built),
  then it accepts `centreon-certified/splunk/splunk-events-apiv2.lua` and refuses, each with a clear message: a path
  outside `centreon-certified/` (for example `modules/x.lua`), a path with more or fewer directory levels than
  `centreon-certified/<directory>/<file>.lua`, a file that does not end in `.lua`, a path with a `..` component, and a
  symbolic link on the file, on its directory and on `centreon-certified` (links created in a temporary directory). The
  self-test exits with 0 only if every case behaves as expected.
- **AC-25** (REQ-24d)
  Given the el9 image already built once locally,
  when the entry point script is run for el9 with the extra build option `--no-cache`,
  then the build log shows that no layer is taken from the cache, whereas a run without the option reuses the cached
  layers.

## 6. Technical constraints

- **Distributions and Centreon versions** (taken from `.github/actions/test-packages/action.yml`):

  | Distribution | Base image      | Package format | Centreon (engine/broker) | Lua (indicative) |
  | ------------ | --------------- | -------------- | ------------------------ | ---------------- |
  | el8          | almalinux:8     | rpm            | 25.10                    | 5.3              |
  | el9          | almalinux:9     | rpm            | 25.10                    | 5.4              |
  | el10         | almalinux:10    | rpm            | 26.10                    | 5.4              |
  | bookworm     | debian:bookworm | deb            | 25.10                    | 5.3              |
  | trixie       | debian:trixie   | deb            | 26.10                    | 5.4              |

  The Lua column is a hypothesis to check when the images are built. With the checkout source, the Lua version is
  found at run time (REQ-5a).

- **Channels**:

  | Run                                                  | Code under test                                              | Channels enabled      |
  | ---------------------------------------------------- | ------------------------------------------------------------ | --------------------- |
  | Pull request, dispatch of `stream-connectors-ci.yml` | packages built in the run (cache)                            | `stable`              |
  | Nightly, dispatch of `robot-tests.yml`               | `plugins` repository packages, pinned to `unstable` (REQ-5b) | `unstable` + `stable` |
  | Local default                                        | checkout                                                     | `stable`              |

  `stable` is kept in the nightly run as a fallback for dependencies missing from `unstable`. Engine and broker come
  from the highest available version; the versions file shows their repository of origin.

- **Repository URL formats**: the Centreon repository formats differ between rpm and deb, and between deb versions (see
  the comments in `test-packages/action.yml`). The images must reuse the same URL formats.
- **Package sharing**: GitHub Actions cache, keys and `path` of REQ-26b, valid only inside the `stream-connectors-ci.yml`
  run that built them.
- **Packaging secrets**: the packaging jobs use the internal registry and GPG secrets (`secrets: inherit`). The robot
  jobs themselves need no secret.
- **Connector API**: apiv2 only (`init`, `write`, `flush`).
- **BBDO**: the default version of the installed broker (BBDO 3 for 25.10 and 26.10). The library maps
  `host_status`/`service_status` to `pb_host_status`/`pb_service_status` by itself (`sc_params.lua`).
- **Parameter typing**: `check_boolean_number_option_syntax` only accepts the numbers 1 and 0, and `log_level` falls
  back to 1 when it is not set (REQ-10a).
- **Filter order** (`ScEvent:is_valid_service_status_event`): status, then service status dedup, then
  `is_valid_event_states` (state type `hard_only`, then acknowledgement, then downtime, then flapping).
- **Dedup**: a service event is not a duplicate when `last_hard_state_change` equals `last_check` or `last_update`
  (seconds).
- **Flush**: with the defaults (`max_buffer_size=1`, `max_all_queues_age=5`), a single event can stay queued for more
  than 5 seconds before it is written. Each Lua output has its own queue and flush timer.
- **Python**: Robot Framework must run on a Python version it supports on every distribution. On el8 this may require a
  Python newer than the default `python3` (hypothesis to check).
- **Lua library on deb**: on the Debian images (bookworm, trixie), the broker package does not declare its dependency
  on `liblua<version>-0`, although its Lua module (`70-lua.so`) is linked to it, and no other package of the chain
  pulls it. The harness installs it explicitly, for every source. This missing dependency is outside the scope of this
  work and is to be reported to the centreon-collect packaging team.
- **Platform**: `linux/amd64`. On Apple Silicon, the images run under emulation (slower).
- **No secrets** are needed by the tests (dummy token, no external service).

## 7. Impacted areas

Section 10 gives the files touched by each lot.

New files:

- `tests/robot/`: Dockerfiles, engine/broker configuration, shared resource file, pilot suite with its three Lua output
  definitions, entry point script, requirements file, `.gitignore`, `README_EN.md`, `README_FR.md`.
- `.github/workflows/robot-tests.yml`.

Changed files (**CI, shared pipeline**, owned by `@centreon/owners-pipelines` through CODEOWNERS):

- `.github/workflows/stream-connectors-ci.yml`: `robot` filter output, conditions of `stream-connectors-lib`,
  `stream-connectors` and `stream-connectors-delivery`, `use_local_lib` expression, new `robot-tests` and
  `robot-status` jobs (REQ-29).
- `.github/workflows/stream-connectors.yml`: `extra_connectors` input (REQ-30).

Explicitly flagged:

- **Shared library** (`modules/centreon-stream-connectors-lib/`): no change. It is under test, not modified.
- **Packaging** (`packaging/`, packaging Dockerfiles, `.github/scripts/render-connector-nfpm.sh`): no change. The
  existing packaging jobs are reused.
- **CI**: the main CI workflow is changed (above). On PRs in scope, the library and the pilot are packaged and tested by
  `test-packages` even when they did not change, and the robot jobs add runner time. The nightly run adds runner time
  every night. Delivery is unchanged (REQ-31).

## 8. Risks & regressions

- **Regression of the main CI** (`stream-connectors-ci.yml`, `stream-connectors.yml`): a wrong condition could skip a
  build, build too much, change which library the existing tests use, or deliver a package that should not be
  delivered. Mitigation: REQ-29 to REQ-31, AC-15 to AC-18, and the table of the job conditions per trigger, mandatory
  in the code review of LOT-6. Within this work, REQ-31 (no change to delivery) is only verified by that review: no
  delivery can be observed on the fork. AC-15, the part of AC-16 after the packaging jobs, AC-18, the layer cache of
  REQ-26b and the real run of LOT-5 are only covered by review and by the fork checks: they are run for real only if
  and when the code is integrated into Centreon, outside this work (section 3). Until then, a regression of the main
  CI that review and the fork checks cannot show stays possible.
- **Effect on `ci-status`**: the robot jobs are not in its `needs`, but the packaging and `test-packages` jobs forced
  by `robot` are. A PR that only changes `tests/robot/` can turn `ci-status` red if the forced packaging of the library
  or the pilot fails.
- **Fork PRs**: the packaging jobs need secrets that fork PRs do not get. On a fork PR in the robot scope, packaging
  fails, `robot-tests` is skipped and `robot-status` is red, with the "packaging job failed" message (same failure as
  the existing packaging jobs). This is also the expected status of the pull requests opened on the fork for LOT-6.
- **Unrelated packaging failures**: `stream-connectors` covers the tests of every built connector. A `test-packages`
  failure on another connector skips the robot tests; `robot-status` then says so explicitly (REQ-29).
- **Package availability**: a Centreon version or channel may be missing for a distribution (26.10 for el10/trixie),
  or a dependency may be missing from a channel. The image build then fails for reasons unrelated to the PR. The
  entry point script names the missing packages, the distribution and the enabled channels (REQ-24c). In the nightly
  run, `stable` is enabled as a fallback for dependencies.
- **Published packages in the nightly run**: the `unstable` channel only holds what has been delivered from `develop`.
  A delivery failure means the nightly run tests an older version. The versions file shows it. The stream connectors
  packages are pinned to `unstable`, so a higher `stable` version cannot replace them silently (REQ-5b).
- **No-token output queue**: `write` returns `false` for every event on that output, so broker keeps these events in
  its queue, possibly in retention files. Mitigation: clean broker state at each Suite Setup (REQ-7).
- **Flaky tests**: timing with a real engine and broker (startup, broker cache, flush delay, per-output queues,
  same-second timestamps). Mitigation: REQ-11a to REQ-13, REQ-18, AC-11, and the stability check in section 9.
- **Engine behaviour**: extra status events (notifications, flapping) could break "exactly one payload". Mitigation:
  REQ-6.
- **Startup events**: engine sends the initial status of every object at startup, which may produce payloads.
  Mitigation: unique tokens (REQ-13) and the Suite Setup control round-trips (REQ-12).
- **Stale layer cache on PRs**: a cached image layer does not pick up a new `stable` engine/broker until the cache is
  evicted. The nightly run builds without cache (REQ-26a). A GitHub Actions cache backend shares the repository cache
  quota with the package caches.
- **CI cost and duration** (hypothesis, to measure): about 5 to 10 minutes per robot job, mostly to build the image,
  plus the forced library and pilot packaging on PRs in scope. A manual dispatch of `stream-connectors-ci.yml` now
  always builds the library and all the connectors (`ci` is `true` on dispatch).
- **Upstream changes**: a new broker or engine version (external command syntax, configuration format, log format) may
  break the harness without any change in the repository. The nightly run on `unstable` is meant to catch them early.
- **Supply chain**: new Python dependencies (Robot Framework), pinned (REQ-4a, REQ-4b), scanned on PRs by the existing
  `dependency-scan` of `stream-connectors-ci.yml`.

## 9. Test strategy

- The deliverable is itself a test suite. No Lua code is changed, so no busted unit test is expected.
- Validation of the harness:
  1. local run on each distribution with the checkout source (AC-1a, AC-1b, AC-1c, AC-12), and the self-test of the
     entry point script (AC-24);
  2. local run with the packages source and with the repository source on at least one rpm and one deb distribution
     (AC-13, AC-14), and the extra build option (AC-25);
  3. mutation check (AC-20) to prove that the assertions detect a real regression;
  4. random order run (AC-11);
  5. stability: three consecutive green runs per distribution, locally or in CI, before the robot jobs are enabled on
     PRs;
  6. CI, within this work: `actionlint` and `yamllint`; local check of `robot-tests.yml` (AC-19); for LOT-6, the
     table of the job conditions per trigger in the code review, AC-21c and, on the fork (GitHub Actions enabled for
     LOT-6 only), the two manual dispatch cases of AC-16 and the two pull requests A (in scope) and B (out of scope,
     AC-17) described in section 10, LOT-6: `detect-changes` outputs of both workflows, job graph and `robot-status`
     message;
  7. CI, outside this work, to be done if and when the code is integrated into Centreon (section 3): AC-15 on a
     first pull request in the robot scope there, the part of AC-16 after the packaging jobs on a manual dispatch
     there, AC-18 on a push into `develop`, the layer cache of REQ-26b, and the real run of AC-19 on the first
     nightly. Within this work, these points are only covered by item 6.
- Existing tests (`tests/packaging/`, `test-packages`) are unchanged and must keep passing.
- Each lot of section 10 is validated on its own with its AC, and reruns the AC of the earlier lots that can be run at
  that point as non-regression.

## 10. Delivery plan

Rules:

- The lots are delivered in the order LOT-1a, LOT-1b, LOT-2, LOT-3, LOT-4, LOT-5, LOT-6. Each lot is developed,
  reviewed, validated and committed before the next one starts.
- One branch per lot (user decision, `STATUS.md`): each lot is developed and committed on its own branch, named
  `robot-tests/lot-<n>` (`robot-tests/lot-1a`, `robot-tests/lot-1b`, `robot-tests/lot-2` to `robot-tests/lot-6`),
  created from the branch of the previous lot (`robot-tests/lot-1a` from `develop`). The review of a lot covers
  `git diff <branch of the previous lot>...<branch of the lot>`.
- Each REQ and each AC belongs to exactly one lot: the lot that delivers it, and whose validation checks it. An AC may
  cite a REQ of an earlier lot.
- A delivered REQ stays in force: later lots must not break it. Each lot reruns, as non-regression, the AC of the
  earlier lots that can be run at that point.
- Size: lines added or changed, excluding the README files and `docs/`. Robot suites, keywords, configuration files,
  Dockerfiles, scripts and workflows count. The figures are estimates; the target is about 300 lines per lot.
- Each lot updates `tests/robot/README_EN.md` and `tests/robot/README_FR.md` together, so that they only describe what
  exists at the end of the lot.
- Only LOT-6 changes files that exist on `develop` (shared CI workflows).
- The lot branches only hold the harness (`tests/robot/`), the CI workflows of REQ-1 and the README files of the
  harness, never `.claude/` nor `docs/`. The working documents (`docs/robot-tests-ci/`, `.claude/`) stay on the
  `add-robot-tests` branch of the fork.
- The deliverable is the set of lot branches on the fork (user decision, `STATUS.md`). Nothing is pushed to the
  official Centreon repository and no pull request is opened there; any integration into Centreon is outside this
  work (section 3).
- The review findings of the first, single-block development accepted by the user are part of the requirements of the
  lot that creates the code concerned: REQ-5c (LOT-1b), `check_reaper_interval` in REQ-6 (LOT-1a), the missing package
  message of REQ-24c (LOT-4), the README points of REQ-32d (LOT-4), REQ-32e (LOT-5) and REQ-32g (LOT-1b), the manual
  dispatch concurrency of REQ-28a (LOT-5), `robot-status` in REQ-29 and the single write of `connectors` in REQ-30
  (LOT-6). They are counted in the estimates.

| Lot    | REQ                                                                                      | AC                                         | Estimated size |
| ------ | ---------------------------------------------------------------------------------------- | ------------------------------------------ | -------------- |
| LOT-1a | REQ-1, REQ-2a, REQ-3a, REQ-4a, REQ-5a, REQ-6, REQ-7, REQ-8, REQ-10a, REQ-24a, REQ-32a    | AC-1a, AC-10, AC-21a, AC-23a               | ~330           |
| LOT-1b | REQ-5c, REQ-9a, REQ-10b, REQ-11a, REQ-12, REQ-14, REQ-22, REQ-23a, REQ-32g               | AC-1c, AC-2, AC-20, AC-22, AC-23g, AC-24   | ~250           |
| LOT-2  | REQ-9b, REQ-11b, REQ-13, REQ-15, REQ-16, REQ-17, REQ-18, REQ-19, REQ-20, REQ-21, REQ-32b | AC-1b, AC-3 to AC-9, AC-11, AC-23b         | ~300           |
| LOT-3  | REQ-2b, REQ-3b, REQ-4b, REQ-24b, REQ-32c                                                 | AC-12, AC-23c                              | ~150           |
| LOT-4  | REQ-3c, REQ-5b, REQ-23b, REQ-24c, REQ-24d, REQ-32d                                       | AC-13, AC-14, AC-23d, AC-25                | ~170           |
| LOT-5  | REQ-25a, REQ-26a, REQ-27, REQ-28a, REQ-32e                                               | AC-19, AC-21b, AC-23e                      | ~90            |
| LOT-6  | REQ-23c, REQ-25b, REQ-26b, REQ-28b, REQ-29, REQ-30, REQ-31, REQ-32f                      | AC-15, AC-16, AC-17, AC-18, AC-21c, AC-23f | ~130           |

Total: 55 REQ and 35 AC, each in exactly one lot.

### LOT-1a — Environment started on el9

- **Goal**: build the el9 image and start, locally, with the `checkout` source, a real engine and broker with the main
  pilot output, checked by a smoke test case. No event is injected yet.
- **REQ**: REQ-1, REQ-2a, REQ-3a, REQ-4a, REQ-5a, REQ-6, REQ-7, REQ-8, REQ-10a, REQ-24a, REQ-32a.
- **AC**: AC-1a, AC-10, AC-21a, AC-23a.
- **Files** (all new, under `tests/robot/`): `.gitignore`; Python requirements file; el9 Dockerfile; engine
  configuration (main file and objects: the AC-2 host and service, the control service); `cbd` base configuration;
  shared resource file (lifecycle, `cbd` configuration building, Suite Setup and Teardown); pilot suite directory with
  the main output definition and the smoke test case; entry point script; `README_EN.md`, `README_FR.md`.
- **Dependency**: none (starts from `develop`).
- **Estimated size**: about 330 lines, slightly above the target; about half of them are static configuration
  (Dockerfile, engine objects, `cbd` base), which reads quickly.
- **Note for the review**: the entry point script reads the connector path from the suite data (REQ-5a); its
  validation comes in LOT-1b (REQ-5c) and is not expected in this lot.
- **README**: prerequisites; running el9 with the default source and channel; reading the results.
- **Verification**: local, in Docker.

### LOT-1b — Observation

- **Goal**: inject a service check result, observe the payload of the main output, and synchronise on the control
  round-trip; make the harness extensible and validate the connector path read from the suite data.
- **REQ**: REQ-5c, REQ-9a, REQ-10b, REQ-11a, REQ-12, REQ-14, REQ-22, REQ-23a, REQ-32g.
- **AC**: AC-1c, AC-2, AC-20, AC-22, AC-23g, AC-24.
- **Files** (under `tests/robot/`): shared resource file and its helper library, if any (command injection, polling,
  payload extraction and parsing, control round-trip, Suite Setup wait); pilot suite (AC-2 test case, which may
  replace the smoke test case); entry point script (connector path validation and its self-test); README files.
- **Dependency**: LOT-1a.
- **Estimated size**: about 250 lines (keywords and helper ~150, AC-2 test case ~30, path validation and self-test
  ~70). REQ-5c is placed here rather than in LOT-1a to keep both lots close to the target; it sits next to AC-22,
  which exercises the connector path read from the suite data. AC-20 and AC-22 are one-off checks with temporary,
  uncommitted changes and add no committed line.
- **README**: how events are injected and observed (control round-trip per output, polling, negative assertion);
  adding a connector with the `checkout` source, including the accepted connector path; dummy values only in the
  suites; running the self-test.
- **Verification**: local, el9, including AC-20 and AC-22. Non-regression: AC-1a, AC-10, AC-21a.

### LOT-2 — Rest of the pilot suite

- **Goal**: complete the pilot suite: host event, SOFT state, `hard_only` filter, dedup, acknowledgement, downtime,
  missing token, independence of the test cases.
- **REQ**: REQ-9b, REQ-11b, REQ-13, REQ-15, REQ-16, REQ-17, REQ-18, REQ-19, REQ-20, REQ-21, REQ-32b.
- **AC**: AC-1b, AC-3, AC-4, AC-5, AC-6, AC-7, AC-8, AC-9, AC-11, AC-23b.
- **Files** (under `tests/robot/`): pilot suite (test cases of AC-3 to AC-9) and its dedup-off and no-token output
  definitions; engine objects (second host, SOFT, dedup, acknowledgement and downtime services); shared resource file
  (host check result, acknowledgement and downtime injection, log count assertion); README files.
- **Dependency**: LOT-1b.
- **Estimated size**: about 300 lines (seven test cases ~150, two output definitions ~30, engine objects ~60,
  keywords ~60).
- **README**: the injection and observation section describes the log count assertion and the three outputs.
- **Verification**: local, el9, including a run with `--randomize tests` (AC-11). Non-regression: the AC of LOT-1a and
  LOT-1b are rerun with the three outputs (AC-10 then covers the three output logs).

### LOT-3 — The four other distributions

- **Goal**: run the full pilot suite on el8, el10, bookworm and trixie, and on all the distributions in one command.
- **REQ**: REQ-2b, REQ-3b, REQ-4b, REQ-24b, REQ-32c.
- **AC**: AC-12, AC-23c.
- **Files** (under `tests/robot/`): image definitions for el8, el10, bookworm and trixie (with the explicit `liblua`
  install on Debian and, if needed, a newer Python on el8, section 6); entry point script (all distributions, exit
  code, per-distribution build values); README files.
- **Image definitions**: the developer may turn the el9 Dockerfile into an el family Dockerfile and add a deb family
  Dockerfile, with build arguments (base image, Centreon version, repository URL format), instead of five separate
  files. Each distribution still has its own image definition (REQ-2a, REQ-2b). The estimate assumes the family
  files; with five separate files, it is about 250 lines.
- **Dependency**: LOT-2 (AC-12 runs the full suite).
- **Estimated size**: about 150 lines (el family changes ~20, deb family Dockerfile ~50, per-distribution values and
  all-distributions loop in the entry point script ~60, el8 Python ~20).
- **README**: running the suites for all the distributions; updating the Centreon version of a distribution.
- **Verification**: local, on the five distributions (AC-12 also reruns the AC of LOT-1a, LOT-1b and LOT-2
  everywhere).

### LOT-4 — `packages` and `repository` sources, channels

- **Goal**: test the stream connectors packages, from local files or from the `unstable` channel of the `plugins`
  repository, and support the `unstable` channel, on the five images; let the caller pass extra Docker build options.
- **REQ**: REQ-3c, REQ-5b, REQ-23b, REQ-24c, REQ-24d, REQ-32d.
- **AC**: AC-13, AC-14, AC-23d, AC-25.
- **Files** (under `tests/robot/`): the image definitions (channel selection, stream connectors packages installed in
  the last layer, from files or pinned to `unstable`); entry point script (source and channel options, packages
  directory, versions file additions, missing package message, extra Docker build options); README files.
- **Dependency**: LOT-3 (the sources apply to the five images).
- **Estimated size**: about 170 lines (about 15 lines per family Dockerfile, about 130 in the entry point script, about
  10 for the extra build options).
- **README**: the three sources and the channel; the content of the versions file for each source; the Docker layer
  cache that keeps the `unstable` packages locally and the option to force a rebuild; the package list step of adding
  a connector.
- **Verification**: local, on el9 (AC-13, AC-14, AC-25) and on one deb distribution (section 9, item 2). The missing
  package message of REQ-24c is checked by review and by a one-off local run that requests a package that does not
  exist (no AC).

### LOT-5 — `robot-tests.yml` alone (nightly and manual dispatch)

- **Goal**: run the suite every night and on manual dispatch, on the five distributions, with the `repository` source
  and the `unstable` channel, without touching the existing workflows.
- **REQ**: REQ-25a, REQ-26a, REQ-27, REQ-28a, REQ-32e.
- **AC**: AC-19, AC-21b, AC-23e.
- **Files**: new `.github/workflows/robot-tests.yml` (`schedule` and `workflow_dispatch` triggers, five jobs calling
  the entry point script with `--no-cache`, artifact upload, concurrency, permissions, timeout); README files.
- **Dependency**: LOT-4 (`repository` source, extra build options) and LOT-3 (five distributions).
- **Estimated size**: about 90 lines.
- **README**: the CI section describes the nightly run, the manual dispatch of `robot-tests.yml` and the artifacts,
  which publish the configurations and logs of the suites.
- **Verification**: local only (user decision, `STATUS.md`): review, `actionlint`, `yamllint`, and optionally the
  command line of one job run locally (no tool is installed without the user's approval). GitHub Actions is not used
  for LOT-5 and nothing is pushed to the fork's `develop`. The real run (first nightly) is outside this work
  (section 3). The stability check of section 9 (item 5) is completed during this lot, locally, before LOT-6.

### LOT-6 — Wiring on pull requests

- **Goal**: run the robot tests in the `stream-connectors-ci.yml` run on pull requests and manual dispatch, on the
  packages built in that run, without changing what is delivered.
- **REQ**: REQ-23c, REQ-25b, REQ-26b, REQ-28b, REQ-29, REQ-30, REQ-31, REQ-32f.
- **AC**: AC-15, AC-16, AC-17, AC-18, AC-21c, AC-23f.
- **Files**: `.github/workflows/stream-connectors-ci.yml` (REQ-29) and `.github/workflows/stream-connectors.yml`
  (REQ-30), the only existing files changed by the whole plan (**shared CI**); `.github/workflows/robot-tests.yml`
  (`workflow_call` trigger and inputs, package restore from the cache, Docker layer cache, concurrency group under
  `workflow_call`); README files.
- **Dependency**: LOT-5 (`robot-tests.yml`), LOT-4 (`packages` source), and the stability check of section 9.
- **Estimated size**: about 130 lines (about 80 in the two shared workflows, about 50 in `robot-tests.yml`). The
  `robot-tests.yml` changes stay in this lot rather than in a separate one: the cache keys contain `github.run_id`, so
  they can only be tested through a `stream-connectors-ci.yml` run, and a separate lot would have no runnable AC.
- **README**: the CI section describes the pull request behaviour (path filter, packages built in the run, status job
  and its messages, effect on `ci-status`, fork PRs); the "add a connector" section lists the CI steps.
- **Verification**:
  - review and local checks: `actionlint`, `yamllint`, AC-21c, and, mandatory in the code review, a table of the
    conditions and expressions of every changed or new job (`stream-connectors-lib`, `stream-connectors` with
    `use_local_lib` and `extra_connectors`, `stream-connectors-delivery`, `robot-tests`, `robot-status`) for each
    trigger (`pull_request` in scope, `pull_request` out of scope, `push` on a branch and on a tag, `workflow_dispatch`
    with and without `build_lib` and `build_connectors`). REQ-31 is only verified by this review within this work;
  - on the fork `sdepassio/centreon-stream-connector-scripts`, with GitHub Actions enabled for this lot only (user
    decision, `STATUS.md`). The branch pushed to the fork is the LOT-6 branch, `robot-tests/lot-6` (the branch of
    AC-21c, without `.claude/` nor `docs/`), never `add-robot-tests`. Each push
    and each pull request is confirmed by the user when it is made. Nothing is pushed to the fork's `develop` and
    nothing is merged. The packaging jobs fail there without the secrets, so delivery is skipped whatever the
    conditions: "delivery skipped" is not a discriminating observation on the fork, and REQ-31 stays verified by the
    review table above. Checks:
    - the two manual dispatches of AC-16 (`gh workflow run stream-connectors-ci.yml --ref <LOT-6 branch>`, with
      `build_lib=false`, once with `build_connectors=true` and once with `build_connectors=false`): `detect-changes`
      outputs of both workflows (`robot` and `ci` true, `use_local_lib` false), job graph, `stream-connectors` running
      even though the forced library build failed (REQ-29), and the `robot-status` message
      `robot tests skipped: a packaging job failed`;
    - pull request A, in scope: head = a throwaway branch created from the LOT-6 branch with one commit that only
      changes a file under `tests/robot/`; base = the LOT-6 branch pushed to the fork (user decision, `STATUS.md`).
      Expected: `robot` true, `lib` false, `connectors` with `splunk` (through `extra_connectors`),
      `delivered_connectors` = `[]`, `published_packages` unchanged, job graph, and the `robot-status` message
      `robot tests skipped: a packaging job failed`;
    - pull request B, out of scope (AC-17): head = a throwaway branch created from the LOT-6 branch with one commit
      that only changes a file under `centreon-certified/kafka/`; base = the LOT-6 branch. Expected: AC-17 (`robot`
      false, `robot-tests` skipped, `robot-status` successful, library not built, `splunk` not in the built
      connectors);
    - both pull requests are closed without merge, and their throwaway branches deleted from the fork. Their base is
      the LOT-6 branch, not the fork's `develop`: against `develop`, the diff of any pull request would also hold the
      changes of the lots (`tests/robot/**` and `stream-connectors.yml`, which match the `robot` and `ci` filters),
      so neither the out-of-scope case nor the "`tests/robot/` only" case could be observed;
  - outside this work, if and when the code is integrated into Centreon (section 3): AC-15 (first pull request in the
    robot scope there), the part of AC-16 after the packaging jobs (manual dispatch there), including the layer cache
    of REQ-26b, visible in the image build log, and AC-18 (push into `develop`).

## 11. Open questions

None.

## 12. Changelog

- **v1 — 2026-12-30**: first version, written from `brief.md` and the user decisions in `STATUS.md`.
- **v2 — 2026-12-30**: addresses the v1 challenge (C-1 to C-17) and the user answers to Q-1 to Q-8, C-1 and C-7.
  REQ-5 (three sources), REQ-26, REQ-29 and REQ-30 added; REQ-17 and AC-5 prove `hard_only` with a dedup-off output;
  all of C-1 to C-17 accepted. 32 REQ, 24 AC, 7 new open questions.
- **v3 — 2026-12-30**: addresses the v2 challenge (C-18 to C-29) and the user answers to Q-1 to Q-7 of v2 (all
  proposals accepted).
  - User decisions applied, questions removed (now listed in §1):
    - Q-1: `unstable` plus `stable` in the nightly run, repository of origin recorded (REQ-3, REQ-24, §6).
    - Q-2: published packages tested in the nightly run = `unstable` channel of `plugins` (REQ-5).
    - Q-3: changes to `stream-connectors-ci.yml` and `stream-connectors.yml` accepted (REQ-29, REQ-30).
    - Q-4: no Docker layer cache in the nightly run (REQ-26).
    - Q-5: extra packaging cost accepted; effect on `ci-status` stated (§8).
    - Q-6: manual dispatch of `stream-connectors-ci.yml` always runs the robot jobs (REQ-29), made safe by C-19.
    - Q-7: `checkout` source stays the local default (REQ-5).
  - Challenge findings:
    - C-18 accepted: control round-trip defined per output (REQ-11, REQ-12); AC-5 synchronises on the dedup-off
      output; AC-9 uses polling for the log line and no sync for the absence of payload (REQ-21).
    - C-19 accepted: `use_local_lib` restricted to `lib == 'true'` (REQ-29, REQ-31). Old AC-16 (trivially true on a
      PR) replaced by the `workflow_dispatch` / `build_lib=false` case. While checking it, a second side effect was
      found and fixed: on a dispatch with `build_lib=false` and `build_connectors=false`, `stream-connectors` would now
      run (forced by `robot`) and its `delivered_connectors` would be delivered. `stream-connectors-delivery` now also
      requires `connectors` or `lib` to be `true`, and a forced library build failure only blocks `stream-connectors`
      when `lib` is `true` (REQ-29, AC-16). The old AC-16 PR case (`tests/robot/` only) moved into AC-15, which now
      proves the forced build through `extra_connectors`.
    - C-20 accepted in part: REQ-23 now lists every place to change, and the README must describe them (REQ-32,
      AC-23). The single shared JSON list is refused for now: with one connector it is an abstraction without use; it
      can be introduced with the second connector.
    - C-21 accepted: same repositories as `test-packages`, explicit Lua dependencies only for the checkout source
      (REQ-3).
    - C-22 accepted: same `actions/cache/restore` version and `path` as `test-packages` (REQ-26).
    - C-23 accepted: effect on `ci-status` and fork PR behaviour stated (§8, REQ-32).
    - C-24 accepted: explicit `robot-status` message when the robot tests are skipped (REQ-29, §8).
    - C-25 accepted: clean broker queue/retention state at each Suite Setup (REQ-7), risk named (§8).
    - C-26 accepted: stream connectors packages pinned to `unstable` in the repository source (REQ-5, AC-14, §6).
    - C-27 accepted: `dependency-scan` removed from REQ-28, listed out of scope (§3).
    - C-28 accepted: SHA-256 removed, versions file = `rpm -q`/`dpkg-query` output plus installed file names (REQ-24,
      AC-13); AC-23 merged into AC-1 and AC-14.
    - C-29 accepted: stream connectors packages installed in the last image layer (REQ-5), cache backend left to the
      implementer (REQ-26), quota risk (§8).
  - Other simplifications: number typing required only for `send_data_test` and `log_level` (REQ-10); facts and
    decisions merged in §1; the "missing package" message moved from §8 into REQ-24. 32 REQ, 23 AC, no open question.
- **v3.1 — 2026-12-30**: addresses C-30, C-31; validated by the user (V1).
  - C-30 accepted: `extra_connectors` added to `connectors` after `published_packages` is computed, so the published
    list used by `test-packages` does not change (REQ-30).
  - C-31 accepted: with the `checkout` source, the connector file to mount comes from the suite's Lua output
    definitions, not from the entry point script (REQ-5, REQ-23); AC-22 now uses a connector file other than the
    pilot's, so a path written in the script would make it fail. 32 REQ, 23 AC, no open question.
- **v3.2 — 2026-12-30**: integrates the four gaps between code and spec accepted by the user at validation V2 (no new
  challenge round).
  - REQ-6: `passive_host_checks_are_soft` removed (rejected by centreon-engine 25.10 and 26.10; no effect with
    `max_check_attempts=1`).
  - AC-20: the removal of `output` makes the Suite Setup fail (control round-trip on a service, a consequence of
    REQ-11); a second mutation, removal of `service_description`, makes the AC-2 test itself fail.
  - AC-13: reworded to "neither the library nor a connector of the checkout is mounted", since `tests/robot/` is
    mounted for every source.
  - §6: note on the undeclared `liblua` dependency of the broker package on Debian, installed explicitly by the
    harness, to be reported to the centreon-collect packaging team. 32 REQ, 23 AC, no open question.
- **v4 — 2026-12-31**: delivery plan in six lots, decided by the user on 2026-12-31 (`STATUS.md`) after the first,
  single-block development was found too large to review. No change to the substance of the specification.
  - New section 10 "Delivery plan"; "Open questions" becomes section 11 and "Changelog" section 12. Section 1 records
    the decision; sections 5, 7 and 9 point to section 10.
  - REQ and AC that spanned several lots are split, without changing their content (old number → new numbers):
    - REQ-2 → REQ-2a (el9, LOT-1), REQ-2b (el8, el10, bookworm, trixie, LOT-3);
    - REQ-3 → REQ-3a (el9, `stable`, LOT-1), REQ-3b (other distributions, LOT-3), REQ-3c (channels, dependencies with
      the package sources, LOT-4);
    - REQ-4 → REQ-4a (el9, LOT-1), REQ-4b (other distributions, LOT-3);
    - REQ-5 → REQ-5a (`checkout`, LOT-1), REQ-5b (`packages`, `repository`, last layer, LOT-4);
    - REQ-9 → REQ-9a (`PROCESS_SERVICE_CHECK_RESULT`, LOT-1), REQ-9b (the three other commands, LOT-2);
    - REQ-11 → REQ-11a (polling, control round-trip, negative assertion, LOT-1), REQ-11b (log count assertion, LOT-2);
    - REQ-23 → REQ-23a (no structural change, suite directory, LOT-1), REQ-23b (package list, LOT-4), REQ-23c (CI
      changes, LOT-6);
    - REQ-24 → REQ-24a (one distribution, defaults, results, host untouched, LOT-1), REQ-24b (all distributions, exit
      code, LOT-3), REQ-24c (source and channel options, versions file additions, missing package report, LOT-4),
      REQ-24d (extra Docker build options, LOT-5);
    - REQ-25 → REQ-25a (`schedule`, `workflow_dispatch`, LOT-5), REQ-25b (`workflow_call`, LOT-6);
    - REQ-26 → REQ-26a (five jobs, entry point, no cache in the nightly run, LOT-5), REQ-26b (cache restore, layer
      cache under `workflow_call`, LOT-6);
    - REQ-28 → REQ-28a (conventions, LOT-5), REQ-28b (no collision with the caller's concurrency group, LOT-6);
    - REQ-32 → REQ-32a to REQ-32f (README content added by LOT-1 to LOT-6);
    - AC-1 → AC-1a (el9 run, main output log, LOT-1), AC-1b (three connector logs, LOT-2);
    - AC-21 → AC-21a (LOT-1), AC-21b (LOT-5), AC-21c (the former AC-21, LOT-6);
    - AC-23 → AC-23a to AC-23f (one per README step, LOT-1 to LOT-6).
  - Unchanged numbers: REQ-1, REQ-6 to REQ-8, REQ-10, REQ-12 to REQ-22, REQ-27, REQ-29 to REQ-31; AC-2 to AC-20,
    AC-22. Their cross-references now name the split numbers.
  - Traceability only: AC-2 now also cites REQ-11a; AC-15 cites REQ-25b, REQ-26b and REQ-28b; AC-19 cites REQ-24d and
    REQ-27 and states the artifact upload already required by REQ-27, so that REQ-27, delivered in LOT-5, has an AC in
    that lot.
  - 52 REQ, 31 AC, 3 open questions (Q-1 to Q-3).
- **v4.1 — 2026-12-31**: addresses the v4 challenge (C-32 to C-38) and the user answers of 2026-12-31 (`STATUS.md`),
  and integrates the review findings of the first development accepted by the user (V2).
  - C-32 accepted (user decision): LOT-1 split into LOT-1a "environment started" and LOT-1b "observation"; the plan
    now has seven lots. Splits (old number → new numbers):
    - REQ-10 → REQ-10a (output configuration, number typing, Suite Setup check, loopback URL, LOT-1a), REQ-10b
      (payload extraction and parsing, LOT-1b);
    - AC-1a → AC-1a (environment started, pilot loaded, smoke test case, LOT-1a), AC-1c (Suite Setup control
      round-trip, LOT-1b);
    - REQ-32a → REQ-32a (prerequisites, running, results, LOT-1a), REQ-32g (injection and observation, adding a
      connector, LOT-1b);
    - AC-23a → AC-23a (sections of REQ-32a, LOT-1a), AC-23g (sections of REQ-32g, "add a connector" usable, LOT-1b).
    - AC-1a no longer cites REQ-12 (now AC-1c) and cites REQ-10a; AC-2 and AC-3 cite REQ-10b; AC-10 cites REQ-10a.
  - C-33 accepted (user decision): fork checks of LOT-6 (`detect-changes` outputs, job graph, `robot-status` message);
    table of conditions per trigger mandatory in the LOT-6 review; §8 says REQ-31 is only verified by review before
    the merge; AC-15 and AC-16 checked after the merge by the user (§9 items 6 and 7, AC-15, AC-16, LOT-6). The fork
    checks need GitHub Actions on the fork, refused for LOT-5: new Q-1.
  - C-34 accepted as decided by the user: no Actions and no push on the fork's `develop`; LOT-5 verified locally
    (review, `actionlint`, `yamllint`, optional local run of a job command line), real run after the merge by the user.
    AC-19 reworded as a local check of the workflow content.
  - C-35 accepted, variant: REQ-24d moved from LOT-5 to LOT-4, where it is observable locally (new AC-25, force a
    rebuild with `--no-cache`) and needed by the README point on the local Docker cache (REQ-32d). AC-19 no longer
    cites REQ-24d and checks the explicit `--no-cache` option in the workflow. The layer cache of REQ-26b is checked
    after the merge in the build log (LOT-6 verification); no AC is added for it.
  - C-36 accepted: LOT-3 may use one Dockerfile per family (el, deb) with build arguments, left to the developer;
    REQ-2a and REQ-2b unchanged (one image definition per distribution). Fewer near-identical files to write and
    review, and the channel and source changes of LOT-4 are then made twice instead of five times. Estimates lowered:
    LOT-3 ~250 → ~150, LOT-4 ~200 → ~170 (including REQ-24d).
  - C-37 accepted: the accepted review findings of the first development become requirements of the lot that creates
    the code (new rule in §10):
    - new REQ-5c and AC-24 (connector path `centreon-certified/<directory>/<file>.lua`, no `..`, no symbolic link on
      the file, its directory or `centreon-certified`; self-test without image build; README in REQ-32g), LOT-1b;
    - REQ-6: `check_reaper_interval=1`, LOT-1a (checked by review of the engine configuration);
    - REQ-24c: the missing package message names the packages, the distribution and the enabled channels, LOT-4;
    - REQ-32g (dummy values only in the suites), REQ-32d (local Docker cache keeps the `unstable` packages, option
      to force a rebuild), REQ-32e (artifacts publish configurations and logs); AC-23d, AC-23e, AC-23g updated;
    - REQ-28a: two manual dispatches on the same branch must not cancel each other (REQ-28b unchanged), LOT-5;
    - REQ-29: `robot-status` with `permissions: {}` and an explicit message when `detect-changes` did not run, LOT-6;
    - REQ-30: the `connectors` output is written only once, after `published_packages` and `extra_connectors`, LOT-6.
  - C-38 accepted: AC-21a to AC-21c use `git diff --diff-filter=M --name-only develop` and check the files touched by
    the commits of the lot. User decision: the final pull request contains neither `.claude/` nor
    `docs/robot-tests-ci/`; the lot commits only touch the harness, the CI and the README files (§1, §10, AC-21c).
  - Q-2 of v4 closed (user decision): the missing package message of REQ-24c is checked by review and by a one-off
    local run in LOT-4 (§10). Q-1 and Q-3 of v4 closed by C-32 and C-33.
  - 55 REQ, 35 AC, 1 open question (Q-1).
- **v4.2 — 2026-12-31**: addresses the v4.1 challenge (C-39 to C-42) and the user decisions of 2026-12-31 on C-39
  and on one branch per lot (`STATUS.md`).
  - C-39 accepted (user decision): GitHub Actions enabled on the fork for LOT-6 only (§1). The fork checks are no
    longer conditional: the two manual dispatches of AC-16 on the LOT-6 branch, and two pull requests opened on the
    fork itself and closed without merge, A in scope and B out of scope (AC-17), whose content is described in §10.
    AC-18 is checked after the merge by the user on the merge push into `develop`; AC-15 stays checked after the merge
    by the user; the table of the job conditions per trigger stays mandatory in the LOT-6 review. Delivery is skipped
    on the fork whatever the conditions, so REQ-31 stays verified by review. LOT-5 does not use GitHub Actions. Changed:
    §1, AC-16, AC-17, AC-18, §9 items 6 and 7, §10 LOT-5 and LOT-6. Q-1 closed. Deviation, raised as Q-2: both pull
    requests are based on the LOT-6 branch rather than on the fork's `develop`, because against `develop` the
    out-of-scope case cannot be observed.
  - C-40 accepted: AC-22 places the temporary copy of the connector at a path accepted by REQ-5c
    (`centreon-certified/splunk/<other name>.lua`).
  - C-41 accepted: AC-19 also checks the conventions of REQ-28a, including the concurrency rule (two manual dispatches
    on the same branch do not cancel each other); AC-19 now cites REQ-28a.
  - C-42 accepted, adapted to the branch per lot decision: the branch pushed to the fork for LOT-6 is the LOT-6
    branch `robot-tests/lot-6` (the branch of AC-21c, without `.claude/` nor `docs/`), not `add-robot-tests` (§10
    LOT-6).
  - User decision of 2026-12-31 (`STATUS.md`), one branch per lot: each lot is developed and committed on its own
    branch `robot-tests/lot-<n>`, created from the branch of the previous lot (`robot-tests/lot-1a` from `develop`),
    holding only the harness, the CI and the README files; the working documents stay on `add-robot-tests` on the
    fork and never go to Centreon. Changed: header, §1, §10 rules, AC-21a to AC-21c (checked per lot branch, files
    of the lot listed against the previous lot branch), §10 LOT-6; the "branch rebuilt from `develop`" is gone. New
    Q-3 on how the lots are proposed to Centreon.
  - 55 REQ, 35 AC, 2 open questions (Q-2, Q-3).
- **v4.3 — 2026-12-31**: integrates the user answers of 2026-12-31 on Q-2 and Q-3 of v4.2 (`STATUS.md`). No change
  to the requirements or to the acceptance conditions themselves.
  - Q-2 closed: the two pull requests on the fork are based on `robot-tests/lot-6`, as already written in §10 LOT-6.
  - Q-3 closed: no push and no pull request to the official Centreon repository; the work is done on the fork only and
    the deliverable is the set of lot branches `robot-tests/lot-<n>` on the fork. Any integration into Centreon is out
    of scope. The checks planned "after the merge, by the user" (AC-15, the part of AC-16 after the packaging jobs,
    AC-18, the layer cache of REQ-26b, the real run of LOT-5 / AC-19, the observation of REQ-31) are kept, as checks
    outside this work to be done if and when the code is integrated into Centreon. Changed: header, §1, §3 (out of
    scope), AC-15, AC-16, AC-17, AC-18, AC-19, AC-21c (the LOT-6 branch on the fork), §8 (main CI regression, fork
    PRs), §9 items 6 and 7, §10 rules, LOT-5 and LOT-6, §11.
  - 55 REQ, 35 AC, no open question.
