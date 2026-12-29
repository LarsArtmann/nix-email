# Status 2026-12-29 14:04: pin and vendor train at Stalwart 1.4.0, green locally, red on the origin's CI (formatting step), two documentation gates red

_Scope line._ **Verified here:** `date` (2026-12-29 14:04 CET);
`git rev-parse --short HEAD` (`4cebdec`), `git rev-list --left-right
--count origin/master...HEAD` after `git fetch origin` (`0 6`: six
commits ahead of `origin/master` `2d556b5`, nothing behind; nothing was
pushed by this session). This report covers the session that started on
2026-12-28 at 17:30 (`3e8ac58`), ran twice into a context limit and was
resumed from summaries; it restates the work of the 13:01 report and
corrects its CI picture. Checked in this session, with logs under
`~/.cache/nix-email-vendor-1.4.0/` (a cache directory, not committed):
`nix flake check` (EXIT:0 on every run, last 13:30:09 to 13:31:41,
`full-gate-6.log`; before that 12:55, 13:11, 13:18 and 13:23; before
this report's own edits and the edits it lists under (a) item 8); the
nine-check VM battery (EXIT:0, 2026-12-28 21:47:59 to 22:00:04,
`vm-battery-run1.log`); the migration rehearsal (EXIT:0, `rehearsal-run1.log`,
`rehearsal-excerpt.log` under `docs/probes/2026-12-28-migrate-1x-rehearsal-1.4.0/`);
the four packages (`nix build`, EXIT:0 in 1 h 43 min 04 s after a 25 s
failure, `build.log`, `build-attempt1-rustc-1.99.log`); the five
consumer contracts as override runs (EXIT:0, `contracts.log`); the
demo-VM drills (smoke 6/6, CardDAV, JMAP; transcripts under
`docs/probes/2026-12-28-demo-smoke-1.4.0/`); `nix fmt -- . --check` and
the ruff floor (EXIT:0 after the last edit, 13:55); `docs-gates
freshness`, `annotate`, `routing` (EXIT:0 at 13:30), `docs-gates
cadence` (EXIT:1, pre-existing); `buildflow --build-mode fast` with
`BUILDFLOW_NO_RESULT_CACHE=1` (binary `4ce7f37`, 13:12: 35 steps
success, 0 failed, EXIT:69 on two `docs-gates` error findings,
`cadence` and `audit-all`); CI by `gh run list`, by the job and step
lists of runs `52408858921` and `52515150406`, and by the failed-step
log of `52515150406`. **NOT verified here:** the flake check in origin
CI (run `52408858921` on `5277613`: fourteen steps green, the flake
check cancelled at its 55-minute job timeout while the runner compiled
the server); the origin's current tip `2d556b5` in CI (run
`52515150406` died at the formatting step; the formatted tree exists
only locally); `buildflow` on the final tree (its last run predates the
last five edits of this session); `nix flake check` after this report
and the (a) item 8 edits (run after writing, result appended below);
a 1.2.x store opened by 1.4.0 in place (the demo disk was virgin); a
planted negative proof for the five new `grep` assertions; anything on
aarch64; whether any fleet host applied the 1.4.0 role-permission
one-shot (pbx-artmann's lock names `5277613`, SystemNix's names an
older rev); the six older red CI runs (not re-read); buildflow's full
mode.

## a) FULLY DONE

1. **The nixpkgs pin advanced** `c555305` -> `23bf3288` (`flake.nix` in
   `ceda815`, `flake.lock`, the lock guard in
   `flake-modules/lock-guards.nix`, `docs/DOMAIN_LANGUAGE.md`). SystemNix's
   lock has carried that rev since 2026-12-17, so the pairing doctrine
   holds again.
2. **The vendor train advanced** to Stalwart 1.4.0 (`503e078`, built on
   `rustPackages_1_100`), webui 2.3.1 and spam-filter 3.0.8 (both in
   `74aa150`), stalwart-migrate 1.2.0 (`74aa150`); parsedmarc 11.3.0 stays.
   Evidence: `nix build` EXIT:0, `stalwart --version` `1.4.0` on the
   built binary and in the demo guest.
3. **The 1.4.0 role-permission one-shot is proven on a migrated store**
   and asserted (`tests/stalwart-migrate-1x-e2e.nix` in `d931faf`): ONE
   restart with `STALWART_UPDATE_ROLE_PERMISSIONS=true` takes System
   Administrator 475 -> 480, Group 270 -> 276, User 292 -> 298, nothing
   removed. Evidence: the rehearsal transcript and the VM battery.
4. **A server behaviour change was caught and pinned** (`0d349f4`):
   since 1.3.1 unauthenticated mail without a `From` header is refused
   (`550 5.7.1 Missing author address in From header.`). The demo smoke
   sent exactly that; it now sends a valid message and asserts the
   refusal as a sixth leg. Evidence: smoke run 2, six of six, exit 0.
5. **Everything local is green**: eleven eval checks, the VM battery 9/9
   (22, 22, 7, 5, 10, 11, 9, 7 and 6 subtests), five consumer contracts,
   the demo drills, the text gates, the README version lockstep, the
   formatter, the ruff floor, the anchors, `docs-gates freshness`,
   `annotate` and `routing`, and `nix flake check` on every run.
6. **The documentation follows the train**: README (status block, the
   "Verified 2026-12-28" paragraph, quickstart, diagram, check
   descriptions, the ledger's train entry, webui pairing, the new
   "1.2.4 -> 1.4.0 delta" entry), CHANGELOG [Unreleased], FEATURES,
   TODO_LIST (the fleet-action, post-upgrade, vendor-train-watch and
   CI read-back rows rewritten, four rows added), ROADMAP, AGENTS,
   CONTRIBUTING (nine VM tests, `de39f3a`), docs/DOMAIN_LANGUAGE.md,
   TELEMETRY, MONITORING, INBOXCLEAN, THREAT_MODEL and the catalog
   exporter (selftest PASS).
7. **Two inherited claims became verified ones**: the demo VM exposes no
   Prometheus endpoint (eval: `services.stalwart.settings` of
   `nixosConfigurations.demo` has no `metrics` key), and neither
   consumer sets a setting that Stalwart removed since 1.3.0 (`git grep`
   for `trustedProvider` and `httpRsvpUrl` in SystemNix and pbx-artmann:
   no hits).
8. **The CI picture in the living docs was corrected** (this report's
   own edits, 13:55): README, FEATURES and the CI read-back row now name
   the eleventh run; three TODO rows were added from this report's (f)
   list and three rows extended.

## b) PARTIALLY DONE

1. **The 1.2.4 -> 1.4.0 delta entry.** Works: ten points, each cited to
   the server source at v1.4.0, the changelog, or a transcript of this
   session. Open: only the wrapper's own surface; two removed settings
   were checked by `git grep` in the consumer trees, not on a consumer
   host. No blocker. Effort: S (one consumer-host check, consumer side).
2. **The telemetry inventory.** Works: 46 series names in the 1.4.0 dump
   compared with the 41-name 1.2.4 file; one metric type added in the
   catalog. Open: the HELP texts were not compared and nothing is pinned
   as a VM assertion. No blocker. Effort: S.
3. **The demo drills.** Works: smoke, CardDAV and JMAP on a virgin
   store. Open: no in-place upgrade of a 1.2.x store was drilled (no
   such disk existed). Blocker: a kept disk of the outgoing train.
   Effort: M.
4. **The verification-dependent text of the README.** Works: every
   claim carries its date and train. Open: the "Verified 2026-12-28"
   paragraph lists four items as NOT re-verified and is as long as the
   2026-12-14 paragraph the shrink row targets. Effort: S per item.
5. **The CI read-back.** Works: runs ten and eleven are read step by
   step. Open: the first run that gets past the server build has not
   happened. Blocker: a binary cache or a bigger budget. Effort: S once
   it runs.

## c) NOT STARTED

1. **The missing-`From` refusal as a VM assertion** in `stalwart-e2e`
   and `stalwart-e2e-v1`. Planned (new TODO row); not started because
   the session ended on the demo smoke leg, which pins it today.
   Priority: high, it is a real refusal the stack now emits.
2. **A planted negative proof for the five new `grep` assertions** of
   the one-shot subtest (new TODO row). Priority: medium.
3. **Distinct log prefixes per VM test** (new TODO row): the prefix
   collision cost one rebuilt transcript excerpt. Priority: medium.
4. **The dev-loop helper scripts** (the serial VM battery runner and the
   demo phase script) still live only in `~/.cache/` (the existing
   "Dev-loop helpers" row). Priority: low.
5. **A lint for stale version claims** (existing row): this session
   repeated the manual sweep over twelve files for the third train in a
   row. Priority: medium.
6. **The webui/server pairing eval assertion** (existing row). Priority:
   medium.
7. **CI cache, the release decision, the aarch64 cache**: owner
   decisions, rows exist, nothing started.

## d) TOTALLY FUCKED UP

1. **The origin's CI is red at the formatting step because of me.** Run
   `52515150406` on `2d556b5` (created 11:55Z, 9 min): steps 1 to 7
   green, step 8 failed. dprint's diff in the run log is exactly the
   TODO row I added at 12:39 ("In-place 1.x upgrade drill"); the daemon
   committed it before my formatter ran, someone pushed it, and CI
   refused it. Severity: blocks a green CI, no user impact. Root cause: I
   edited and formatted in two separate tool calls; AGENTS.md says to
   run `nix fmt` before the daemon can commit anything. Mitigation: the
   formatted tree is committed locally (`3af7380` and later); it clears
   with the next push.
2. **The origin's CI cannot finish this train.** Run `52408858921` on
   `5277613`: fourteen steps green, the flake check cancelled at its
   55-minute job timeout while the cache-less runner compiled 1.4.0
   (1 h 43 min locally on 8 cores). Severity: no VM test of the 1.2.4 or
   1.4.0 train has ever passed in CI. Root cause: no binary cache for the
   vendored server. Mitigation: none; local gates only.
3. **Two documentation gates are red and older than this session**:
   `docs-gates cadence` (the oldest live report is 25 days old against a
   21-day threshold; its open items need the owner's answer) and
   `docs-gates audit-all` (old reports' unharvested items). BuildFlow
   exits 69 on them. Mitigation: tracked by the "docs-gates battery red"
   row; not fixed.
4. **The demo smoke had sent an invalid message since 2026-11-01.** Its
   catch-all leg carried no `From` header; the server change exposed the
   tool. Fixed in `0d349f4`.
5. **The first server build failed in 25 s** on the pin's default rustc
   1.99.1. Root cause: I did not scan `Cargo.lock` for the toolchain
   floor before building. Fixed by the 1.100 platform.
6. **The `freshness` gate was red for about 50 minutes** (23:59 to
   00:50): I renamed two TODO row titles that the 2026-12-25 report's
   routed arrows pin by quoted title. Found only through BuildFlow's
   findings gate. Fixed by restoring both titles as the leading words.
7. **The session ran into its context limit twice.** The work resumed
   from summaries; one transcript excerpt taken by line window mixed
   foreign lines (two tests share one log prefix) and was rebuilt; the
   first status report of the work came 14 hours after it.

## e) WHAT WE SHOULD IMPROVE

1. **What I forgot: the formatter belongs in the same command as the
   edit.** Impact: one red CI run on the origin, the eleventh in a row.
   Fix: never a bare `edit` on a markdown or nix file without `nix fmt`
   in the very next command; the pre-push gate row now says so.
2. **What I forgot: the documentation gates are not in `nix flake
   check`.** Impact: a red gate sat unnoticed for 50 minutes. Fix: run
   `docs-gates freshness` right after renaming a TODO row, and add the
   battery to the fast pre-push gate.
3. **What I forgot: re-read the CI run list before claiming the latest
   state.** My closing summary named the cancelled run as the newest; a
   newer failed run existed. Fix: `gh run list` is the last command of
   any session, after `git fetch`.
4. **Read the toolchain floor before the first build.** Impact: one
   failed build cycle (25 s, cheap this time). Fix: a `rust-version` scan
   of the vendored `Cargo.lock` is now step (f) of the vendor-train-watch
   row.
5. **Map a server release's stricter notes onto the probes before the
   demo drill.** Impact: the missing-`From` refusal was found by a red
   leg, not by reading the changelog I had. Fix: the bump procedure
   reads the changelog first.
6. **Keep a demo disk of the outgoing train** at every server advance.
   Impact: the in-place upgrade, the one path every fleet host takes, is
   the one path never drilled. Fix: the new "In-place 1.x upgrade drill"
   row.
7. **Give each VM test its own log prefix.** Impact: transcript excerpts
   by line window are wrong; every excerpt must be filtered. Fix: the new
   "Distinct log prefix per VM test" row.
8. **Spend context on files, not on logs.** Impact: two session
   interruptions. Fix: write excerpts to files and `grep` them; hand
   long log reads to a subagent.
9. **The README grows a "Verified <date>" paragraph per train.** Impact:
   the front door gets heavier each advance. Fix: fold the re-verified
   items into the ledger and keep only the open ones (the shrink row,
   extended to the 2026-12-28 paragraph).

## f) Up to 50 things we should get done next

| #  | Task                                                                                                                                                                                                                                                                                                | Impact   | Effort | Category      |
| -- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- | ------ | ------------- |
| 1  | Give CI a working binary cache for the vendored server, or a job budget or matrix that fits a from-source build (1.4.0: 1 h 43 min locally against a 55-minute job) → routed to TODO_LIST Blocked on the user, the "CI binary cache for the vendored server (the runner builds it from source)" row | Critical | M      | Infra         |
| 2  | Ship the formatted tree (six commits ahead) so the origin's formatting step is green again → routed to TODO_LIST Blocked on the user, the "Read back CI after the next push (the tree IS pushed, CI is RED)" row                                                                                    | Critical | S      | Infra         |
| 3  | Read back that run step by step (the nine VM tests on the runner) → routed to TODO_LIST Blocked on the user, the "Read back CI after the next push (the tree IS pushed, CI is RED)" row                                                                                                             | Critical | S      | Quality       |
| 4  | Deliver the 1.4.0 role-permission one-shot to every fleet store before the new train is deployed there (pbx-artmann's lock already names `5277613`) → routed to TODO_LIST Blocked on the user, the "Fleet delivery of the 1.2.4 role-permission one-shot, and of the 1.4.0 one" row                 | Critical | S      | Operations    |
| 5  | Add the missing-`From` refusal as a `must fail` subtest in both `stalwart-e2e` tests, plus a leg that authenticated submission is not refused → routed to TODO_LIST Low Impact, the "Missing-From refusal as a VM assertion" row                                                                    | High     | S      | Quality       |
| 6  | Boot the 1.4.0 demo on a kept 1.2.x demo disk and run smoke plus the one-shot (in-place upgrade drill) → routed to TODO_LIST Medium Impact, the "In-place 1.x upgrade drill at every server advance" row                                                                                            | High     | M      | Quality       |
| 7  | Wire the fast pre-push gate (ruff floor, format check, text gates, `docs-gates freshness`) on the pusher's side → routed to TODO_LIST Blocked on the user, the "Fast gate before every push of master (ruff floor, format check, text gates)" row                                                   | High     | S      | Infra         |
| 8  | Plant one mutation against the new one-shot assertions in a scratch copy and read the red → routed to TODO_LIST Low Impact, the "Negative proof for the one-shot assertions" row                                                                                                                    | Medium   | S      | Quality       |
| 9  | Give each VM test its own log prefix or log file → routed to TODO_LIST Medium Impact, the "Distinct log prefix per VM test" row                                                                                                                                                                     | Medium   | S      | Quality       |
| 10 | Compare the HELP texts and pin the telemetry inventory as a VM assertion → routed to TODO_LIST Low Impact, the "Telemetry series inventory as a VM assertion" row                                                                                                                                   | Medium   | S      | Quality       |
| 11 | Add the eval assertion that a server bump leaves the webui behind → routed to TODO_LIST Low Impact, the "webui/server pairing eval assertion" row                                                                                                                                                   | Medium   | S      | Quality       |
| 12 | Add a lint for stale version claims in living docs → routed to TODO_LIST Low Impact, the "Stale version-claim sweep for living docs" row                                                                                                                                                            | Medium   | M      | Quality       |
| 13 | Answer the open items of the 2026-12-04 report and archive it, then drain `audit-all` → routed to TODO_LIST Low Impact, the "docs-gates battery red (pre-existing, NOT from the 2026-12-13/14 upgrade)" row                                                                                         | Medium   | M      | Documentation |
| 14 | Decide whether to cut a release for the 1.4.0 train → routed to TODO_LIST Blocked on the user, the "Release decision for the 1.2.4 train and the 1.4.0 train" row                                                                                                                                   | Medium   | S      | Release       |
| 15 | Move SystemNix's `nix-email` lock to the new train and run its contract (consumer side) → routed to TODO_LIST Medium Impact, the "Fleet action from the 2026-11-15 1.x default flip" row                                                                                                            | Medium   | S      | Operations    |
| 16 | Commit the serial VM battery runner and the demo phase script under `scripts/` → routed to TODO_LIST Low Impact, the "Dev-loop helpers from the 2026-12-14 advance" row                                                                                                                             | Low      | M      | Cleanup       |
| 17 | Fold the two long "Verified" paragraphs of the README into the ledger → routed to TODO_LIST Low Impact, the "README \"Verified 2026-12-14\" shrink" row                                                                                                                                             | Low      | S      | Documentation |
| 18 | Decide whether the aarch64 build of 1.4.0 gets built and cached → routed to TODO_LIST Blocked on the user, the "aarch64 build and cache decision for the vendored server" row                                                                                                                       | Low      | M      | Infra         |
| 19 | Scan the vendored `Cargo.lock` for the rustc floor before the next server build → routed to TODO_LIST Medium Impact, the "All-latest vendor-train watch" row                                                                                                                                        | Low      | S      | Quality       |
| 20 | Finish the inherited-claims batch: the dprint plugin pins, the CI action pins, a fresh negative proof of the consumer contracts → routed to TODO_LIST Low Impact, the "Inherited-claims re-verification batch (2026-12-14 advance)" row                                                             | Low      | S      | Quality       |
| 21 | Decide on the rewritten nixpkgs module PR (#552103) → routed to TODO_LIST Medium Impact, the "Vendored-module drift - nixpkgs PR #552103 was REWRITTEN (2026-11-30)" row                                                                                                                            | Low      | L      | Decision      |

## g) Questions

1. **CI cannot finish this train.** The runner has no binary cache for
   the vendored server and compiles it until the job timeout (55 minutes
   on the last complete attempt). I cannot create a cache credential.
   Which do you want: a FlakeHub token, the GitHub Actions cache, a
   larger job budget, or a job matrix that runs the VM tests in
   parallel?
2. **The one-shot is live for pbx-artmann** (its lock names `5277613`).
   After 1.4.0 opens a store written by 1.2.x, the default roles lack
   the calendar-link permissions until ONE restart with
   `STALWART_UPDATE_ROLE_PERMISSIONS=true`. Do you want that as a runbook
   step per host, or mechanized in the wrapper (an opt-in option or a
   oneshot unit)? I can build either; the choice changes the consumer
   contract.
3. **May I push `master` now?** The origin is red at the formatting step
   and the fix is committed locally (eight commits ahead at 14:20); my
   standing rule forbids pushing without your word.

## Appendix: gates on the tree with this report (14:04 to 14:20)

- `nix fmt -- . --check`: EXIT:0 (twice, 13:55 and 14:19).
- `docs-gates freshness`: EXIT:0 (this report, 0 unharvested open §f
  items); `annotate`: EXIT:0; `routing`: EXIT:0; `cadence`: EXIT:1 (8
  unarchived reports, the oldest 25 days old: the pre-existing red of (d)
  item 3).
- `python3 scripts/check-md-anchors.py`: 184 files clean.
- Text gates, README version lockstep and its negative proof: EXIT:0
  (twice, 14:14 and 14:19).
- `nix flake check`: EXIT:0 at 14:14:27 to 14:16:09 (`full-gate-7.log`)
  and again at 14:19:10 to 14:20:14 (`full-gate-8.log`), the tree at
  `a32570f`.
- `buildflow --build-mode fast --max-time 30m` (binary `4ce7f37`,
  `BUILDFLOW_NO_RESULT_CACHE=1`): 35 steps success, 0 failed, EXIT:69 on
  the two error findings `audit-all` and `cadence` (`buildflow-fast-3.log`).
- This appendix and question 3 were written after those runs; the
  formatter, the anchors, `docs-gates freshness`, the text gates and
  `nix flake check` ran once more on the final text (`full-gate-9.log`,
  same cache directory).

Every log named here is under `~/.cache/nix-email-vendor-1.4.0/`.
