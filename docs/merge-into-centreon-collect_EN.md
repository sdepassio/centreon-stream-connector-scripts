# Merging stream-connector-scripts into centreon-collect — pros and cons

2026-12-01

The merge would let the stream connectors be tested against the broker built in the same pull request. But the two repositories ship on incompatible release models, and that mismatch is the deciding factor.

## Context

|              | centreon-stream-connector-scripts                                                               | centreon-collect                                                             |
| ------------ | ----------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------- |
| Branching    | a single `develop` branch                                                                       | `develop` + one branch per Centreon version (`dev-22.04.x` to `dev-26.10.x`) |
| Releases     | dated (`centreon-stream-connectors-YYYYMMDD`), one package for every supported Centreon version | one release per Centreon major version                                       |
| Size         | 440 commits                                                                                     | 10,609 commits, 161 MB of git history                                        |
| Content      | Lua, architecture-independent packages                                                          | C++ built with vcpkg                                                         |
| Contributors | integration team and community (`community-powered/`, external forks)                           | broker/engine C++ team                                                       |

centreon-collect already hosts side projects with their own versioning: `lua-curl`, `gorgone` and `perl-libs`.

## Pros

1. **The broker Lua API and the library change together.** A change to the API (`broker/lua`) or to BBDO events could ship in the same pull request as its adaptation in `centreon-stream-connectors-lib`. The meta-service fix (#394) would not have needed coordination across two repositories.
2. **Tests run on the real broker, before the release.** The Robot Framework harness in this repository installs engine and broker from the package repositories, so it tests code that is already published. In collect, it would run against the broker built in the same pull request, next to `tests/broker-engine/lua.robot`. A regression would be caught before delivery, not after.
3. **There is precedent.** `lua-curl`, `gorgone` and `perl-libs` already live in collect, with their own workflows and version numbers. The Lua dependencies (`lua-cffi`, `lua-openssl`, `lua-lsqlite3`, `lua-tz`, etc.) would follow the `lua-curl.yml` model.
4. **Less CI to maintain.** `get-environment`, `docker-packaging`, `release-new`, `actionlint` and the security scans exist in both repositories. Pulp delivery is already shared.
5. **Dependencies are managed next to the broker.** Breakages such as downtime-replay, broken because `lua-lsqlite3` and `lua-openssl` are missing from the unstable channel, would be avoided.

## Cons

1. **The release models are incompatible (the blocking point).** Two options, neither clean:
   - backport every connector fix to the 7 `dev-XX.x` branches, which risks divergence;
   - or keep a subfolder that lives only on `develop` with its own dated releases, which makes an exception in collect's process and blurs which branch is the source of truth.
2. **Customer fixes ship slower.** Today a ServiceNow or Splunk fix ships the same day. In collect it would go through collect's code freeze and release process, unless a parallel pipeline is maintained.
3. **CI costs more and gets noisier.** Without strict `paths:` filters, a Lua pull request triggers the C++ and vcpkg build, and the reverse. The feedback loop for contributors gets much longer.
4. **External contributions get harder.** Forking and cloning 161 MB of C++ to fix a Lua script discourages the community. The CLA, the external label and the review circuit become collect's.
5. **Review ownership needs clarifying.** Precise CODEOWNERS are required, or Lua pull requests wait on the C++ team, and the reverse.
6. **The migration has a cost.**
   - preserve history with `git subtree` or `git filter-repo`;
   - keep the `centreon-stream-connectors-*` tags from clashing with collect's release tooling;
   - rewrite the workflows;
   - check for broken links: docs.centreon.com, and raw GitHub links to `.lua` files that customers may download directly (not verified);
   - decide what to do with `deprecated/` and `training_course/`.

## Recommendation

Keep the repositories separate and add cross-repository testing. The main real gain of the merge is testing connectors against the broker built in the same pull request. The main obstacle is a product released by date living in a repository organised by version.

Cross-repository testing captures most of the gain:

- collect's Robot CI fetches the stream connectors library and runs a few reference connectors;
- this repository's CI also tests against collect's nightly packages.

The merge only makes sense if the stream connectors move under the collect team's ownership and adopt its per-version release cadence.
