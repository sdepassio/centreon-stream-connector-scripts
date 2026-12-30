# Specification — robot-tests-ci

Robot Framework functional tests for the stream connectors, and their integration in the GitHub Actions CI.

- Spec version: v3
- Date: 2026-12-30
- Branch: `add-robot-tests`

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

## 4. Requirements

### Harness and environment

- **REQ-1** All the harness files (suites, keywords, engine/broker configuration, Dockerfiles, entry point script,
  Python requirements, documentation, and a `tests/robot/.gitignore` for the results directory) must live under
  `tests/robot/`. Outside it, only the new workflow (REQ-25) and the changes of REQ-29 and REQ-30 are allowed.
- **REQ-2** The harness must provide one Docker image definition per distribution packaged by the project: el8, el9,
  el10, bookworm and trixie. They must be built from the same base images as the existing `test-packages` jobs
  (`almalinux:8`, `almalinux:9`, `almalinux:10`, `debian:bookworm`, `debian:trixie`, pulled from Docker Hub), for the
  `linux/amd64` platform.
- **REQ-3** Each image must install centreon-engine and centreon-broker (the engine broker module, `cbd`, and the Lua
  output) from the Centreon `standard` repository, at the Centreon version given for its distribution in section 6,
  with the channels of section 6. Packages must be installed from the same repositories as `test-packages` (Centreon
  `standard` and `plugins`, plus EPEL and powertools/crb on el, Debian on deb), limited to the selected channels. With
  the `checkout` source, the image must also install explicitly the runtime Lua dependencies declared in
  `packaging/connectors-lib/centreon-stream-connectors-lib.yaml` and `packaging/connectors/splunk.json`. With the
  other sources, the package manager resolves them.
- **REQ-4** Each image must contain Robot Framework at a version pinned in a requirements file under `tests/robot/`,
  installed in a Python virtual environment inside the image. Robot Framework must run inside the test container, next
  to engine and broker.
- **REQ-5** The code under test must come from one of three sources, chosen when the harness is run:
  - **packages**: `centreon-stream-connectors-lib` and `centreon-stream-connector-splunk` package files (`.rpm` or
    `.deb`) given in a local directory, one sub-directory per distribution. They must be installed together from those
    files, never replaced by a version from a repository. This is the pull request source in CI;
  - **repository**: the same two packages installed from the `unstable` channel of the Centreon `plugins` repository,
    pinned to that channel (for example `dnf --repo` / `apt -t`) even when `stable` is also enabled. This is the
    nightly source;
  - **checkout**: the library and the connector of the repository checkout, mounted read-only at run time to the
    paths broker uses (`/usr/share/lua/<lua version>/centreon-stream-connectors-lib/` and
    `/usr/share/centreon-broker/lua/`). The Lua version must be found from the `liblua` library the broker Lua module
    is linked against, and the harness must stop with a clear message if it cannot be found. No stream connectors
    package is installed. This is the local default, and CI must not use it.

  With the packages and repository sources, the stream connectors packages must be installed in the last image layer,
  after engine, broker and the dependencies.

- **REQ-6** Engine and broker must run as plain processes in the container (no systemd), using a minimal static
  configuration committed under `tests/robot/`:
  - engine: hosts and services dedicated to the tests, each with an explicit, fixed host ID and service ID; passive
    checks accepted, active checks disabled; `max_check_attempts=1` for every host and service, except the ones used
    for SOFT states (REQ-16, REQ-17); `passive_host_checks_are_soft=0`; `enable_notifications=0`,
    `enable_flap_detection=0`, `enable_event_handlers=0`; state retention disabled; external command file enabled;
  - engine broker module connected to `cbd` over the loopback interface;
  - `cbd`: only Lua outputs for the connectors under test, no SQL/storage output.
- **REQ-7** Each suite must provide its own Lua output definitions (one or more outputs, with typed parameters) in its
  suite directory. The shared keywords must build the `cbd` configuration from a common base and these definitions,
  start engine and broker in the Suite Setup with empty logs and without any broker queue or retention file left by a
  previous suite, and stop them in the Suite Teardown.
- **REQ-8** The test container must run without network access (`docker run --network none`). Network access is only
  used while the image is built.

### Event injection and observation

- **REQ-9** Tests must produce broker events by writing external commands to the engine command file:
  `PROCESS_HOST_CHECK_RESULT`, `PROCESS_SERVICE_CHECK_RESULT`, `ACKNOWLEDGE_SVC_PROBLEM` and `SCHEDULE_SVC_DOWNTIME`.
- **REQ-10** Every pilot output must be configured with `send_data_test=1` (the connector then writes each payload to
  its log file as a `[send_data]: <payload>` line instead of sending it), a dedicated `logfile`, and `log_level=2` (so
  the filter warnings are written). `send_data_test` and `log_level` must be declared with the `number` type in the
  `cbd` Lua parameters (the library falls back to the default value for a string). The Suite Setup must check that
  each output log contains `overriding parameter: send_data_test with value: 1`. `http_server_url` must point to a
  loopback placeholder address. The keywords must extract the payloads from the log file, parse each one as a sequence
  of concatenated JSON objects (the format built by `EventQueue:build_payload`), and assert on the parsed fields,
  never on the raw string.
- **REQ-11** Assertions must not rely on fixed sleeps:
  - a positive assertion must poll the log file until the expected payload appears or a timeout expires. The timeout
    must be configurable, with a default of 30 s (with the defaults, an event can stay queued more than 5 s before the
    flush);
  - a **control round-trip on output X** is a HARD state change of a dedicated control service
    (`max_check_attempts=1`), whose state alternates between OK and CRITICAL at each use and whose output carries a
    unique token, followed by waiting for its payload on output X. Each Lua output has its own queue: ordering only
    holds inside one output. Once the control payload is written on X, every earlier event has gone through the
    filters of X;
  - a negative assertion (no payload expected) or a log count assertion (a filter warning expected) on output X must
    be made after a control round-trip on X that follows the injection. A log count assertion compares the count after
    that round-trip with a count taken after a control round-trip on X done just before the injection.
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
  log must increase (REQ-11, round-trips on the dedup-off output).
- **REQ-18** A new check result that keeps the same HARD state, with a check time at least 1 s after the first one
  (the dedup compares timestamps in seconds), must not produce a new payload (`enable_service_status_dedup=1`).
- **REQ-19** A state change of a service with a sticky acknowledgement must not produce any payload (`acknowledged=0`),
  and the count of `is not in an valid ack state` warnings must increase (REQ-11).
- **REQ-20** A state change of a service in an active downtime must not produce any payload (`in_downtime=0`), and the
  count of `is not in a valid downtime state` warnings must increase (REQ-11).
- **REQ-21** On a **no-token output** (a third pilot output, configured like the main one but without `splunk_token`,
  with its own log file), the connector must log `Skipping event because a mandatory parameter is not set` and must not
  produce any payload. The log line is checked with polling. The absence of payload needs no control round-trip:
  `write` returns before formatting for every event on this output, so no `[send_data]:` line can ever be written.

### Extensibility

- **REQ-22** Engine/broker lifecycle, `cbd` configuration building, command injection, control round-trip, payload
  extraction and waiting must be shared keywords in a resource file that does not depend on the pilot. Pilot-specific
  items (Lua output definitions, expected fields) must stay in the pilot suite directory.
- **REQ-23** Adding a connector whose dependencies are already in the images must not require any change to the
  Dockerfiles' structure, to the shared keywords or to the entry point script's logic. The required changes must be
  limited to the following list, and the README must describe them (REQ-32):
  - its suite directory, with its Lua output definitions;
  - its package in the package list of the packages and repository sources (REQ-5);
  - in `stream-connectors-ci.yml`, its paths in the `robot` filter and its directory in `extra_connectors` (REQ-29);
  - in `robot-tests.yml`, the restore of its package by cache key (REQ-26).

### Local run

- **REQ-24** A single entry point script under `tests/robot/` must build the image and run the suites in Docker, for one
  distribution or for all of them. It must:
  - accept the source of the code under test (REQ-5: `checkout` by default, `packages` with a directory, `repository`)
    and the Centreon channel (`stable` by default, or `unstable`, which enables `unstable` plus `stable`);
  - force the `linux/amd64` platform;
  - work on Linux and on macOS with Docker Desktop;
  - accept extra Docker build options from the caller (for example a CI layer cache), without a separate build path;
  - write the results to a directory ignored by `tests/robot/.gitignore`: Robot `output.xml`, `log.html`,
    `report.html`, the engine, broker and connector logs, and a versions file holding the source, the channel, the
    `rpm -q`/`dpkg-query` output (version and repository of origin) for centreon-engine, centreon-broker,
    `centreon-stream-connectors-lib` and `centreon-stream-connector-splunk`, and, for the packages source, the names of
    the installed files;
  - report which package could not be installed, and from which channel, when the image build fails on a missing
    package;
  - exit with a non-zero code if a distribution fails, after running the other ones;
  - not change anything on the host outside that directory and Docker.

### CI

- **REQ-25** A new workflow `.github/workflows/robot-tests.yml` must have three triggers:
  - `workflow_call`, with inputs for the source (`packages` or `repository`) and the channel. It is called by
    `stream-connectors-ci.yml` on pull requests and manual dispatch (REQ-29);
  - `schedule`, every day at 02:00 UTC (`0 2 * * *`, run by GitHub on the default branch `develop`);
  - `workflow_dispatch`, which behaves like the nightly run.

  In the nightly run and on its own manual dispatch, the source is `repository` and the channel is `unstable`.

- **REQ-26** The workflow must run one job per distribution (el8, el9, el10, bookworm, trixie) with `fail-fast: false`,
  and each job must call the entry point script of REQ-24 (single execution path for CI and local runs). With the
  `packages` source, each job must restore from the GitHub Actions cache, with `fail-on-cache-miss`, the library
  package (key `<sha>-<run_id>-<package_extension>-<distrib>`) and the pilot package (key
  `<sha>-<run_id>-<package_extension>-splunk-<distrib>`) built earlier in the same run. The restores must use the same
  `actions/cache/restore` version and the same `path` as `test-packages` (`./*.<package_extension>`), otherwise the
  cache version differs and the restore misses. Images must be built with a Docker layer cache (backend left to the
  implementer), except in the nightly run and on its manual dispatch, which must build without cache.
- **REQ-27** Each job must upload its results directory (REQ-24) as an artifact whose name contains the distribution,
  whatever the outcome of the job.
- **REQ-28** The workflow must follow the repository conventions:
  - actions pinned by commit SHA with the version in a comment;
  - `ubuntu-26.04` runner;
  - read-only `contents` permission;
  - a concurrency group with `cancel-in-progress` for its own triggers, whose name cannot collide with the group of
    the calling workflow when it runs through `workflow_call`;
  - a clean pass of the existing `actionlint` and `yaml-lint` jobs.

  In addition, each test job must set `timeout-minutes` (60 by default).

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
  - a new `robot-status` job (`if: always()`) succeeds when `robot` is `false` or `robot-tests` succeeded. Otherwise it
    fails, with the message `robot tests skipped: a packaging job failed` when `robot-tests` was skipped, and a message
    saying the robot tests failed otherwise;
  - `robot-tests` and `robot-status` must not be added to the `needs` of `ci-status`.
- **REQ-30** `stream-connectors.yml` must get an optional input `extra_connectors` (JSON list of connector
  directories, default `[]`). Its connectors must be added to the `connectors` output of its `detect-changes` job, and
  never to `delivered_connectors`. Nothing else in this workflow changes.
- **REQ-31** No other file under `.github/` may be modified. Delivery behaviour must stay the same for every trigger:
  the library or a connector built only for the robot tests must never be delivered, and must never replace, in the
  existing `test-packages` jobs, the library they test against today.

### Documentation

- **REQ-32** The harness must be documented in `tests/robot/README_EN.md` and `tests/robot/README_FR.md`, with the
  same sections:
  - prerequisites;
  - running locally (one distribution, all of them; the three sources and the channel);
  - reading the results;
  - how events are injected and observed (control round-trip per output);
  - how to add a connector, step by step (the list of REQ-23);
  - CI behaviour (pull requests: path filter, packages built in the run, status job and its messages, effect on
    `ci-status`, fork PRs; nightly and manual dispatch; artifacts);
  - how to update the Centreon version of a distribution.

## 5. Acceptance criteria

Object names (`robot-host-1`, `svc-hard`, …) and parameter values are examples. The implementation may choose others,
as long as each test case uses its own objects (REQ-13).

Common setup for AC-2 to AC-11: three pilot outputs in the same `cbd`, each with its own log file, `send_data_test=1`
and `log_level=2` (number type), `http_server_url=http://127.0.0.1:9/`, `splunk_index=robot_index`,
`splunk_source=robot_source`, `splunk_host=robot-central`:

- the main output, with `splunk_token=dummy-token` and every other parameter at its default value;
- the dedup-off output, like the main one plus `enable_service_status_dedup=0`;
- the no-token output, like the main one without `splunk_token`.

"After a control round-trip" means a control round-trip (REQ-11) on the output under assertion, main output unless
stated otherwise.

- **AC-1** (REQ-2, REQ-3, REQ-4, REQ-5, REQ-6, REQ-7, REQ-12, REQ-24)
  Given a machine with Docker,
  when `tests/robot/<entry point> el9` is run with the default source (`checkout`) and channel (`stable`),
  then the el9 image is built, the checkout is mounted read-only, `centengine` and `cbd` start inside the container,
  the Suite Setup control round-trips succeed, the pilot suite runs, the script exits with 0, and the results directory
  contains `output.xml`, `log.html`, `report.html`, `centengine.log`, the broker log, the three connector logs and the
  versions file. The versions file shows centreon-engine and centreon-broker at the Centreon version of el9 in
  section 6, from the `stable` channel.
- **AC-2** (REQ-9, REQ-10, REQ-14)
  Given the passive service `robot-host-1/svc-hard` in HARD OK,
  when `PROCESS_SERVICE_CHECK_RESULT;robot-host-1;svc-hard;2;CRITICAL <token>` is written to the command file,
  then within the timeout the main output log contains a `[send_data]:` line with exactly one JSON object whose
  `event.output` contains `<token>`, with `index` = `robot_index`, `source` = `robot_source`, `sourcetype` = `_json`,
  `host` = `robot-central`, an integer `time`, and `event` = { `event_type`: `service`, `state`: 2, `state_type`: 1,
  `hostname`: `robot-host-1`, `service_description`: `svc-hard` }. No second object with `<token>` exists after a
  control round-trip.
- **AC-3** (REQ-9, REQ-10, REQ-15)
  Given the passive host `robot-host-2` in HARD UP,
  when `PROCESS_HOST_CHECK_RESULT;robot-host-2;1;DOWN <token>` is written,
  then within the timeout exactly one payload object has `event.output` containing `<token>`, with
  `event` = { `event_type`: `host`, `state`: 1, `state_type`: 1, `hostname`: `robot-host-2` } and no
  `service_description` key.
- **AC-4** (REQ-11, REQ-16)
  Given the passive service `robot-host-1/svc-soft` with `max_check_attempts=3` in HARD OK,
  when a single `PROCESS_SERVICE_CHECK_RESULT` with state 2 and `<token>` is written,
  then after a control round-trip no payload object of the main output has an output containing `<token>`.
- **AC-5** (REQ-11, REQ-17)
  Given `robot-host-1/svc-soft-2` (`max_check_attempts=3`, its own fixed service ID) in HARD OK, and the count `N` of
  `event is not in an valid state type` warnings with `Current state type: 0` in the dedup-off output log, taken after
  a control round-trip on the dedup-off output,
  when a single result with state 2 and `<token>` is written,
  then after a control round-trip on the dedup-off output, that output has no payload object with an output
  containing `<token>`, its count of those warnings is greater than `N`, and its log contains
  `service_id: <svc-soft-2 ID> is not in a validated downtime, ack or hard/soft state`.
- **AC-6** (REQ-11, REQ-18)
  Given `robot-host-1/svc-dedup` whose HARD CRITICAL payload (`<token-1>`) has been received on the main output,
  when at least 1 s later a second result with state 2 and `<token-2>` is written,
  then after a control round-trip exactly one main output payload object exists for `svc-dedup`, and none has an
  output containing `<token-2>`.
- **AC-7** (REQ-9, REQ-11, REQ-19)
  Given `robot-host-1/svc-ack` whose HARD CRITICAL payload has been received,
  when `ACKNOWLEDGE_SVC_PROBLEM;robot-host-1;svc-ack;2;0;0;robot;<comment>` (sticky) is written, a control round-trip
  is done and the count `N` of `is not in an valid ack state` warnings in the main output log is taken, then a result
  with state 1 (WARNING) and `<token>` is written,
  then after a control round-trip no payload object has an output containing `<token>`, and the count of those
  warnings is greater than `N`.
- **AC-8** (REQ-9, REQ-11, REQ-20)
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
- **AC-10** (REQ-8, REQ-10)
  Given a full run of the pilot suite,
  then the test container runs with `--network none`, each output log contains
  `overriding parameter: send_data_test with value: 1`, and no output log contains an `HTTP POST request` line.
- **AC-11** (REQ-13)
  Given the pilot suite,
  when it is run with the Robot option `--randomize tests`,
  then all the test cases pass.
- **AC-12** (REQ-24)
  Given a machine with Docker,
  when the entry point script is run for all distributions,
  then the suite runs on el8, el9, el10, bookworm and trixie. A failure on one distribution does not prevent the others
  from running, and the script exits with a non-zero code if at least one distribution failed.
- **AC-13** (REQ-5, REQ-24)
  Given a local directory holding, for el9, a `centreon-stream-connectors-lib` and a `centreon-stream-connector-splunk`
  package file,
  when the entry point script is run for el9 with the `packages` source and that directory,
  then the suite passes, nothing from the checkout is mounted, and the versions file lists those two file names.
- **AC-14** (REQ-3, REQ-5, REQ-24)
  Given a machine with Docker,
  when the entry point script is run for el9 with the `repository` source and the `unstable` channel,
  then the versions file shows both stream connectors packages coming from the `unstable` channel of the `plugins`
  repository, and centreon-engine and centreon-broker at the Centreon version of el9 in section 6, with their
  repository of origin.
- **AC-15** (REQ-26, REQ-27, REQ-29, REQ-30)
  Given a pull request that only changes files under `tests/robot/`,
  when `stream-connectors-ci.yml` runs,
  then `robot` is `true`, the library and the `splunk` packages are built for the five distributions,
  `delivered_connectors` of `stream-connectors` is `[]`, the existing `test-packages` jobs of `splunk` use the
  published library (no `lib_cache_key`), five `robot-tests` jobs restore the packages from the cache with the keys
  of REQ-26, run the suite with the `stable` channel, and each uploads an artifact named after its distribution, even
  when it fails. `robot-status` reports the result.
- **AC-16** (REQ-29, REQ-31)
  Given a manual dispatch of `stream-connectors-ci.yml` with `build_lib=false`,
  when it runs,
  then the robot jobs run on the library and `splunk` packages built in that run, `use_local_lib` is `false` (the
  existing `test-packages` jobs get no `lib_cache_key`), `stream-connectors-lib-delivery` is skipped, and the
  connectors delivered are the same as before the change: with `build_connectors=true`, the ones in
  `delivered_connectors`; with `build_connectors=false`, none (`stream-connectors-delivery` is skipped).
- **AC-17** (REQ-29)
  Given a pull request that only changes a file of another connector (for example under `centreon-certified/kafka/`),
  when `stream-connectors-ci.yml` runs,
  then `robot` is `false`, `robot-tests` is skipped, `robot-status` succeeds, and the other jobs run as they do today
  (the library is not built, `splunk` is not in the built connectors).
- **AC-18** (REQ-29, REQ-31)
  Given a push to `develop`,
  when `stream-connectors-ci.yml` runs,
  then `robot` is `false`, no robot job runs, and the built and delivered connectors are the same as before the change.
- **AC-19** (REQ-25, REQ-26)
  Given `robot-tests.yml` on `develop`,
  then it holds a `schedule` trigger `0 2 * * *` and a `workflow_dispatch` trigger, and a manual dispatch runs five
  jobs with the `repository` source, the `unstable` channel and no Docker layer cache.
- **AC-20** (REQ-14, REQ-15)
  Given a local, uncommitted change that removes the `output` field from `EventQueue:format_event_service`,
  when the pilot suite is run with the `checkout` source,
  then the AC-2 test fails and its message names the missing field. (One-off mutation check during development; the
  change is reverted.)
- **AC-21** (REQ-1, REQ-28, REQ-29, REQ-30, REQ-31)
  Given the pull request that adds the harness,
  then the `actionlint` and `yaml-lint` jobs pass, and `git diff develop --stat` shows, among existing files, changes
  only to `.github/workflows/stream-connectors-ci.yml` and `.github/workflows/stream-connectors.yml`, and none under
  `modules/`, `centreon-certified/` or `packaging/`.
- **AC-22** (REQ-22, REQ-23)
  Given a temporary, uncommitted second suite directory that reuses the shared keywords and provides its own Lua output
  definitions,
  when the entry point script is run with the `checkout` source,
  then that suite is run too, with its own `cbd` configuration, without any change to the Dockerfiles, the entry point
  script or the workflows.
- **AC-23** (REQ-32)
  Given `tests/robot/README_EN.md` and `tests/robot/README_FR.md`,
  then both files exist with the same sections. Someone following the "add a connector" section can produce the suite
  of AC-22 without reading the harness code, and the section lists every CI change of REQ-23.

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
  found at run time (REQ-5).

- **Channels**:

  | Run                                                  | Code under test                                             | Channels enabled      |
  | ---------------------------------------------------- | ----------------------------------------------------------- | --------------------- |
  | Pull request, dispatch of `stream-connectors-ci.yml` | packages built in the run (cache)                           | `stable`              |
  | Nightly, dispatch of `robot-tests.yml`               | `plugins` repository packages, pinned to `unstable` (REQ-5) | `unstable` + `stable` |
  | Local default                                        | checkout                                                    | `stable`              |

  `stable` is kept in the nightly run as a fallback for dependencies missing from `unstable`. Engine and broker come
  from the highest available version; the versions file shows their repository of origin.

- **Repository URL formats**: the Centreon repository formats differ between rpm and deb, and between deb versions (see
  the comments in `test-packages/action.yml`). The images must reuse the same URL formats.
- **Package sharing**: GitHub Actions cache, keys and `path` of REQ-26, valid only inside the `stream-connectors-ci.yml`
  run that built them.
- **Packaging secrets**: the packaging jobs use the internal registry and GPG secrets (`secrets: inherit`). The robot
  jobs themselves need no secret.
- **Connector API**: apiv2 only (`init`, `write`, `flush`).
- **BBDO**: the default version of the installed broker (BBDO 3 for 25.10 and 26.10). The library maps
  `host_status`/`service_status` to `pb_host_status`/`pb_service_status` by itself (`sc_params.lua`).
- **Parameter typing**: `check_boolean_number_option_syntax` only accepts the numbers 1 and 0, and `log_level` falls
  back to 1 when it is not set (REQ-10).
- **Filter order** (`ScEvent:is_valid_service_status_event`): status, then service status dedup, then
  `is_valid_event_states` (state type `hard_only`, then acknowledgement, then downtime, then flapping).
- **Dedup**: a service event is not a duplicate when `last_hard_state_change` equals `last_check` or `last_update`
  (seconds).
- **Flush**: with the defaults (`max_buffer_size=1`, `max_all_queues_age=5`), a single event can stay queued for more
  than 5 seconds before it is written. Each Lua output has its own queue and flush timer.
- **Python**: Robot Framework must run on a Python version it supports on every distribution. On el8 this may require a
  Python newer than the default `python3` (hypothesis to check).
- **Platform**: `linux/amd64`. On Apple Silicon, the images run under emulation (slower).
- **No secrets** are needed by the tests (dummy token, no external service).

## 7. Impacted areas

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
  delivered. Mitigation: REQ-29 to REQ-31, AC-15 to AC-18, and a review of the job graph on the PR that adds the
  harness.
- **Effect on `ci-status`**: the robot jobs are not in its `needs`, but the packaging and `test-packages` jobs forced
  by `robot` are. A PR that only changes `tests/robot/` can turn `ci-status` red if the forced packaging of the library
  or the pilot fails.
- **Fork PRs**: the packaging jobs need secrets that fork PRs do not get. On a fork PR in the robot scope, packaging
  fails, `robot-tests` is skipped and `robot-status` is red, with the "packaging job failed" message (same failure as
  the existing packaging jobs).
- **Unrelated packaging failures**: `stream-connectors` covers the tests of every built connector. A `test-packages`
  failure on another connector skips the robot tests; `robot-status` then says so explicitly (REQ-29).
- **Package availability**: a Centreon version or channel may be missing for a distribution (26.10 for el10/trixie),
  or a dependency may be missing from a channel. The image build then fails for reasons unrelated to the PR. The
  entry point script reports the missing package and channel (REQ-24). In the nightly run, `stable` is enabled as a
  fallback for dependencies.
- **Published packages in the nightly run**: the `unstable` channel only holds what has been delivered from `develop`.
  A delivery failure means the nightly run tests an older version. The versions file shows it. The stream connectors
  packages are pinned to `unstable`, so a higher `stable` version cannot replace them silently (REQ-5).
- **No-token output queue**: `write` returns `false` for every event on that output, so broker keeps these events in
  its queue, possibly in retention files. Mitigation: clean broker state at each Suite Setup (REQ-7).
- **Flaky tests**: timing with a real engine and broker (startup, broker cache, flush delay, per-output queues,
  same-second timestamps). Mitigation: REQ-11 to REQ-13, REQ-18, AC-11, and the stability check in section 9.
- **Engine behaviour**: extra status events (notifications, flapping) could break "exactly one payload". Mitigation:
  REQ-6.
- **Startup events**: engine sends the initial status of every object at startup, which may produce payloads.
  Mitigation: unique tokens (REQ-13) and the Suite Setup control round-trips (REQ-12).
- **Stale layer cache on PRs**: a cached image layer does not pick up a new `stable` engine/broker until the cache is
  evicted. The nightly run builds without cache (REQ-26). A GitHub Actions cache backend shares the repository cache
  quota with the package caches.
- **CI cost and duration** (hypothesis, to measure): about 5 to 10 minutes per robot job, mostly to build the image,
  plus the forced library and pilot packaging on PRs in scope. A manual dispatch of `stream-connectors-ci.yml` now
  always builds the library and all the connectors (`ci` is `true` on dispatch).
- **Upstream changes**: a new broker or engine version (external command syntax, configuration format, log format) may
  break the harness without any change in the repository. The nightly run on `unstable` is meant to catch them early.
- **Supply chain**: new Python dependencies (Robot Framework), pinned (REQ-4), scanned on PRs by the existing
  `dependency-scan` of `stream-connectors-ci.yml`.

## 9. Test strategy

- The deliverable is itself a test suite. No Lua code is changed, so no busted unit test is expected.
- Validation of the harness:
  1. local run on each distribution with the checkout source (AC-1, AC-12);
  2. local run with the packages source and with the repository source on at least one rpm and one deb distribution
     (AC-13, AC-14);
  3. mutation check (AC-20) to prove that the assertions detect a real regression;
  4. random order run (AC-11);
  5. stability: three consecutive green runs per distribution, locally or in CI, before the robot jobs are enabled on
     PRs;
  6. CI: the PR that adds the harness (AC-15, AC-21), one PR or run that shows the out-of-scope case (AC-17), the job
     graph of a `develop` push (AC-18), the two manual dispatch cases of AC-16 (on a branch, not on `develop`), and
     one manual dispatch of `robot-tests.yml` (AC-19).
- Existing tests (`tests/packaging/`, `test-packages`) are unchanged and must keep passing.

## 10. Open questions

None.

## 11. Changelog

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
