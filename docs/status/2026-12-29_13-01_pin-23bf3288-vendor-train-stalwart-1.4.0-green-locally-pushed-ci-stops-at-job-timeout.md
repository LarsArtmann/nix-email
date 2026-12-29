# Status 2026-12-29 13:01: pin at `23bf3288` and the vendor train at Stalwart 1.4.0, green locally end to end and on the origin; origin CI stops at its job timeout while compiling the server

_Scope line._ **Verified here:** `date` (2026-12-29 13:01 CET);
`git rev-parse --short HEAD` (`3af7380`), `git rev-list --left-right
--count origin/master...HEAD` (`0 3`: the train itself is on the
origin at `5277613`, pushed by someone else on 2026-12-29; the last
documentation commits are not), `git status --short` (clean before this
report was written); `nix flake check` on the final tree (`all checks
passed!` on every run: 12:55:50 to 12:57:33, log `full-gate-2.log`; then
13:11:56 to 13:12:43, 13:18:28 to 13:19:27 and 13:23:20 to 13:24:54 with
this report in the tree, logs `full-gate-3.log` to `full-gate-5.log`;
the README lockstep, its
negative proof, the text gates and three eval checks executed, the VM
tests came from the store); the nine-check VM battery on the train
(EXIT:0, 21:47:59 to 22:00:04 on 2026-12-28, 12 min 05 s, every test
executed: `stalwart-e2e` and `stalwart-e2e-v1` 22 subtests each,
`stalwart-bind-e2e` 7, `stalwart-relay-e2e` 5, `stalwart-migrate-e2e`
10, `stalwart-migrate-1x-e2e` 11, `parsedmarc-e2e` 9,
`deliverability-e2e` 7, `mail-facts-e2e` 6; log `vm-battery-run1.log`);
the migration rehearsal alone (EXIT:0, 4 min 06 s, before its one-shot
subtest was rewritten; `rehearsal-run1.log`); the eleven eval-only
checks (EXIT:0, 1 min 17 s; `eval-checks.log`); the four packages
(`nix build .#stalwart_1 .#stalwart_1.webui .#stalwart_1.spam-filter
.#stalwart-migrate`, EXIT:0, 1 h 43 min 04 s on the rustc 1.100
platform, after a 25 s failure on the pin's default 1.99.1; `build.log`,
`build-attempt1-rustc-1.99.log`); `stalwart --version` on the built
binary and in the demo guest (`1.4.0`); the five consumer contracts
against this tree as override input (SystemNix `nix-email-contract`,
pbx-artmann `nix-email-contract`, `-cut`, `-flip`, `-retire`, both
EXIT:0 in 41 s; `contracts.log`); the demo-VM drills (one console
session, 24 min 35 s: smoke run 1 RED on one leg, run 2 six of six legs
exit 0; CardDAV suite three runs plus one re-query; JMAP excerpt 5/5
with a body identical to the 1.2.4 record; in-guest units, sockets and
journal); `nix fmt -- . --check`, the ruff floor, `check-md-anchors.py`
(182 files clean), `check-inventory.sh`, `check-vm-pipe-assertions.sh`,
the exporter selftest and export (all EXIT:0); `docs-gates freshness`
(FRESH after the fix in (d) item 4) and `docs-gates annotate` (CLEAN);
`buildflow --build-mode fast --max-time 30m` with
`BUILDFLOW_NO_RESULT_CACHE=1` (binary `4ce7f37`: the closing run at
13:12 on 2026-12-29, 35 steps success, 0 failed, EXIT:69 from the
findings gate on two `docs-gates` error findings, `cadence` and
`audit-all`, both older than this session and tracked by their own
TODO row; the first run at 23:59 on 2026-12-28 had a third,
`freshness`, fixed in (d) item 4; `buildflow-fast-2.log`,
`buildflow-fast.log`); CI by `gh run list` and by the job and
step list of run `52408858921`. Every log named here is under
`~/.cache/nix-email-vendor-1.4.0/`, which is a cache directory and not
committed. **NOT verified here:** the flake check in origin CI (run
`52408858921` on `5277613`: steps 1 to 14 green, step 15 cancelled at
its 55-minute job timeout while the runner compiled the server); a 1.2.x
store opened by 1.4.0 in place (the demo disk was virgin); anything on
aarch64 (`packages.aarch64-linux.stalwart_1` evaluates to 1.4.0 and is
not in cache.nixos.org); the migration-path sweep of 2026-11-02 and the
Hetzner port-block policy of 2026-09-14; whether any fleet host has
applied the 1.4.0 role-permission one-shot (pbx-artmann's lock already
names `5277613`, SystemNix's still names an older rev); a planted
negative proof for the five new `grep` assertions of the one-shot
subtest (each ran green on the real transcript; no mutation was
planted); buildflow's full mode; the nine earlier red CI runs (not
re-read).

## a) FULLY DONE

1. **The pin advanced.** `c555305` -> `23bf3288` in `flake.nix`,
   `flake.lock`, the lock guard and `docs/DOMAIN_LANGUAGE.md`. SystemNix's
   lock has carried that rev since 2026-12-17, so the pairing doctrine
   holds again. What the pin ships is in the README "Verified 2026-12-28"
   paragraph (by `nix eval`: `stalwart_1` 1.2.4 with no module,
   `stalwart_0_16` 0.16.27, `stalwart-cli` 2.0.1, `stalwart-migrate` 1.1.0,
   parsedmarc 11.0.4, `stalwart-vandelay` 2.0.1, bulwark 1.14.2,
   `pkgs.stalwart` still the 0.15.5 line, PR #552103 still open).
2. **The vendor train advanced.** Stalwart **1.4.0**, webui **2.3.1**,
   spam-filter **3.0.8**, stalwart-migrate **1.2.0**; parsedmarc 11.3.0
   stays (still upstream latest). The server builds on
   `rustPackages_1_100`: v1.4.0's `smallvec 2.0.0` declares rustc 1.100
   and cargo refuses the pin's default 1.99.1 (it is the only one of the
   817 vendored crates above 1.99); the 1.100.0 toolchain is in the pin's
   binary cache, so no rustc is built from source. The 1.4.0 hashes were
   derived, not taken: nixpkgs master carried only 1.3.2, so the source
   hash came from `nix flake prefetch` and `cargoHash` from a fake-hash
   build; the method reproduced the committed 1.2.4 hash first.
3. **The 1.4.0 role-permission one-shot is proven on a migrated store**,
   with assertions transcribed from the transcript: ONE restart with
   `STALWART_UPDATE_ROLE_PERMISSIONS=true` takes `System Administrator`
   from 475 to 480, `Group` from 270 to 276 and `User` from 292 to 298
   enabled permissions (the five `sysCalendarLink*`, plus
   `calendarLinkPublish` for the two user roles); `Tenant Administrator`
   stays at 53 and nothing is removed. The 1.2.0 tool already writes the
   v1.3 permissions into the migrated roles, so only the calendar-link set
   is added. `tests/stalwart-migrate-1x-e2e.nix`,
   `docs/probes/2026-12-28-migrate-1x-rehearsal-1.4.0/`.
4. **A server behavior change was caught and pinned.** Since 1.3.1
   unauthenticated mail without a `From` header and without a DMARC
   author domain is refused at DATA: `550 5.7.1 Missing author address in
   From header.` The demo smoke's catch-all leg sent exactly that and
   went RED on its first run; the leg now sends a valid message and the
   refusal is asserted as a sixth leg. `scripts/demo-smoke.py`,
   `docs/probes/2026-12-28-demo-smoke-1.4.0/`.
5. **Everything is green locally**: the eval checks, the VM battery 9/9,
   the five consumer contracts, the demo drills, the text gates, the
   README version lockstep and `nix flake check`.
6. **The documentation follows the train.** README (status block, the new
   "Verified 2026-12-28" paragraph, quickstart, architecture diagram,
   check descriptions, the ledger's train entry, webui pairing and a new
   "1.2.4 -> 1.4.0 delta" entry with ten cited points), CHANGELOG
   [Unreleased], FEATURES, TODO_LIST (the fleet-action, post-upgrade and
   vendor-train-watch rows rewritten, one row added, the CI read-back row
   extended by the tenth run), ROADMAP, AGENTS, CONTRIBUTING (nine VM
   tests), TELEMETRY, MONITORING (the `auth.failed` alert note),
   INBOXCLEAN, THREAT_MODEL and the catalog exporter (selftest PASS).
7. **Formatter drift from the pin advance is absorbed.** The newer
   alejandra and dprint reflowed `modules/mail-server.nix` and two test
   files (layout only, identical text) and re-indented two README lists;
   the generated VM test drivers are byte-identical, so the gate did not
   need to rebuild those tests.
8. **One inherited claim became a verified one**: the demo VM does not
   expose `/metrics/prometheus` (`services.stalwart.settings` of
   `nixosConfigurations.demo` has no `metrics` key, eval 2026-12-29).

## b) PARTIALLY DONE

1. **The 1.2.4 -> 1.4.0 delta entry** is source-level plus VM evidence for
   the wrapper's own surface. The two settings that disappeared since
   1.3.0 (`trustedProvider`, `httpRsvpUrl`) were checked with `git grep`
   in both consumer trees (neither sets them); no consumer host was run.
2. **The telemetry inventory**: 46 HELP series in the 1.4.0 dump were
   compared by NAME against the 41-name 1.2.4 file, and the catalog in
   source (one metric type added, `AuthCredentialsRequired`). HELP texts
   were not compared.
3. **The demo drills ran on a virgin store only.** No 1.2.x store was
   opened by 1.4.0 in place (no such disk existed on this host).

## c) NOT STARTED

Nothing in this lane. The follow-ups are rows in TODO_LIST (section f).

## d) TOTALLY FUCKED UP

1. **The demo smoke had sent an invalid message for eight months of
   trains.** Its catch-all leg never carried a `From` header; every
   server before 1.3.1 accepted it. The server change exposed the tool,
   not the other way round. Fixed in `scripts/demo-smoke.py`.
2. **The first server build failed in 25 s** on the pin's default rustc
   1.99.1. The toolchain floor was read from the vendored `Cargo.lock`
   after the failure, not before the build (improvement item 1).
3. **Two CardDAV runs started within the same second** and shared the
   suite's time-derived address-book name, so the second run reported
   MKCOL 405 and PUT 204. An invalid run, redone with a gap; recorded in
   the probe README.
4. **Two TODO row titles were renamed and broke two routed arrows** of
   the 2026-12-25 report: `docs-gates freshness` was red from about
   23:50 to 00:40. Fixed by restoring both old titles as the leading
   words of the rows (they stay true: 1.2.4 and 1.4.0).
5. **One TODO row reached a commit unformatted** (the daemon committed
   before the formatter ran); fixed forward within minutes and not
   pushed at that time.
6. **The origin's tenth CI run did not finish.** Run `52408858921` on
   `5277613` (2026-12-29 00:05Z to 01:00Z): fourteen steps green, the
   flake check cancelled at its 55-minute job timeout while the runner
   compiled 1.4.0 from source. Not caused by this session, but this train
   builds longer than any before it on the runner.

## e) WHAT WE SHOULD IMPROVE

1. **Read the toolchain floor before the first build of a new server
   version**: one scan of the vendored `Cargo.lock` for `rust-version`
   above the pin's default rustc. Add it to the bump procedure in the
   vendor-train-watch row.
2. **Map every "stricter" note of a server release onto the probes** the
   repo runs, before the demo drill; the missing-`From` refusal was in
   the changelog and was found only by a red leg.
3. **Pin the missing-`From` refusal in `stalwart-e2e.nix`**; today the
   demo smoke is its only assertion.
4. **Keep a demo disk of the outgoing train at every server advance**, so
   the in-place upgrade of a 1.x store can be drilled (the new TODO row).
5. **Run `docs-gates freshness` right after renaming a TODO row**: routed
   arrows pin quoted titles, and the gate is in the buildflow battery but
   not in `nix flake check`. The fast pre-push gate row should carry it.
6. **The e2e log interleaves two tests under one prefix**
   (`vm-test-run-stalwart-e2e>` for both `stalwart-e2e` and
   `stalwart-e2e-v1`, the same for the two migrate tests); a transcript
   excerpt must be filtered by test content, never by line window. The
   first rehearsal excerpt of this session mixed foreign lines and was
   rebuilt.

## f) Up to 50 things to get done next

| # | Task                                                                                                                                                                                                                                                                                                                           |
| - | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 1 | Give CI a working binary cache for the vendored server, or a budget or job matrix that fits a from-source build (1.4.0 builds in 1 h 43 min locally; the runner hit its 55-minute job timeout) → routed to TODO_LIST Blocked on the user, the "CI binary cache for the vendored server (the runner builds it from source)" row |
| 2 | Read back the first CI run that gets past the server build, step by step (the nine VM tests on the runner) → routed to TODO_LIST Blocked on the user, the "Read back CI after the next push (the tree IS pushed, CI is RED)" row                                                                                               |
| 3 | Deliver the 1.4.0 role-permission one-shot to every fleet store before the new train is deployed there (pbx-artmann's lock already names `5277613`) → routed to TODO_LIST Blocked on the user, the "Fleet delivery of the 1.2.4 role-permission one-shot, and of the 1.4.0 one" row                                            |
| 4 | Boot the 1.4.0 demo on a kept 1.2.x demo disk (in-place upgrade drill) → routed to TODO_LIST Medium Impact, the "In-place 1.x upgrade drill at every server advance" row                                                                                                                                                       |
| 5 | Add the eval assertion that a server bump leaves the webui behind → routed to TODO_LIST Low Impact, the "webui/server pairing eval assertion" row                                                                                                                                                                              |
| 6 | Compare the HELP texts and pin the telemetry inventory as a VM assertion → routed to TODO_LIST Low Impact, the "Telemetry series inventory as a VM assertion" row                                                                                                                                                              |
| 7 | Add a lint for stale version claims in living docs → routed to TODO_LIST Low Impact, the "Stale version-claim sweep for living docs" row                                                                                                                                                                                       |
| 8 | Decide whether to cut a release for the 1.4.0 train → routed to TODO_LIST Blocked on the user, the "Release decision for the 1.2.4 train and the 1.4.0 train" row                                                                                                                                                              |
| 9 | Decide whether the aarch64 build of 1.4.0 gets built and cached → routed to TODO_LIST Blocked on the user, the "aarch64 build and cache decision for the vendored server" row                                                                                                                                                  |

## g) Questions

1. **The one-shot is now live for pbx-artmann.** Their lock names
   `5277613`, the 1.4.0 train. When that host next builds and deploys,
   1.4.0 opens the store 1.2.x created and the default roles lack the
   calendar-link permissions until ONE restart with
   `STALWART_UPDATE_ROLE_PERMISSIONS=true` happens. Do you want that as a
   runbook step per host, or mechanized in the wrapper (an opt-in option
   or a oneshot unit)? The row is blocked on that answer.
2. **CI cannot finish this train.** The runner has no working binary
   cache and compiles the server from source until the job timeout ends
   it (55 minutes on this run). Do you want a cache (a FlakeHub token, or
   the GitHub Actions cache), a larger budget, or a job matrix that runs
   the VM tests in parallel? Nothing here can create that credential.
3. **Release.** `v0.5.0` is the last tag and three server lines have
   shipped unreleased since. Cut a release for 1.4.0 once CI is green, or
   keep riding Unreleased?
