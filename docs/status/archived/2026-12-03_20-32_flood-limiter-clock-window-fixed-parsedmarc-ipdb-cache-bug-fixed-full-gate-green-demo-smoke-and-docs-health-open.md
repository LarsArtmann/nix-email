# 2026-12-03 20:32 CET - Full status + self-review: flood-limiter CI red root-caused and fixed, parsedmarc IP-DB cache bug found and fixed, full local gate GREEN, master pushed

**Created:** 2026-12-03 20:32:21 CET (`date`) - Crush session
(glm-5.4), continuation of the 11-13, 15-50 and 16-33 reports. State at
authoring time, all measured: working tree CLEAN, HEAD `84e1cc6`
(19:24:02), master 0 ahead / 0 behind `origin/master` (someone pushed
in the meantime - I never ran `git push`), `nix flake check` EXIT 0.

This conversation runs as TWO instances writing the same tree (the
sibling wrote the 15-50 and 16-58 reports, the first README/AGENTS
refresh, the TODO_LIST rows, the DOMAIN_LANGUAGE and CHANGELOG entries).
Everything after 16:35 marked below is this instance's work unless
stated. Line numbers are as of HEAD.

## a) FULLY DONE

1. **CI's real red is root-caused, fixed and proven.** Under the
   cache-throttle noise of run `47112189601`, `stalwart-e2e`'s
   rate-limiter subtest got a banner 2 s after the burst. Stalwart's
   rate window is CLOCK-ALIGNED (1.2.2 source,
   `crates/store/src/dispatch/lookup.rs` `RateWindow::new`: `index =
   now / period` is part of the bucket key), so a 3/1m bucket refills at
   every wall-clock :00. From the CI log itself: driver t0 = 13:09:09.68,
   burst finished at `[409.48s]` = 13:15:59.16, probe at `[411.66s]` =
   13:16:01.34. Fix in `tests/stalwart-e2e.nix`: the subtest parks the
   VM in the first half of a minute before the burst. Proven:
   `stalwart-e2e-v1` EXIT 0 (park slept 15 s; 3 banners + 7 HANGUPs;
   probe HANGUP) and `stalwart-e2e` EXIT 0. One run each - the "no
   longer flaky" claim rests on the source proof, not on statistics.
   Evidence archived: `docs/probes/2026-12-03/` (failing CI transcript
   trimmed, both local excerpts, a README that explains the CI-log clock
   mapping and the shared `vm-test-run-stalwart-e2e>` prefix).
2. **A real production bug found and fixed: parsedmarc re-downloaded
   its IP database on every start.** Host reproduction under the unit's
   exact sandbox (`sudo systemd-run --pipe -p DynamicUser=yes -p
   StateDirectory=... -p ProtectHome=yes -p ProtectSystem=strict`):
   `HOME` and `XDG_CACHE_HOME` are unset, the passwd home is `/`, so
   parsedmarc 11.3.0 picks `/.cache/parsedmarc`, cannot create it
   (read-only FS), warns and uses a per-run temp dir. `CacheDirectory=`
   alone does NOT export the XDG variable (probed). Fix in
   `modules/dmarc-monitor.nix`: `CacheDirectory = parsedmarc` +
   `Environment = XDG_CACHE_HOME=%C/parsedmarc`. Proven: the same probe
   then chooses `/var/cache/<dir>/parsedmarc`, mode 0700, writable;
   `dmarc-eval` green with two new assertions (Environment line,
   CacheDirectory); `parsedmarc-e2e` green with a new subtest that reads
   the RUNNING process's `/proc/<MainPID>/environ`
   (`XDG_CACHE_HOME=/var/cache/parsedmarc`) and checks owner/permissions
   with `find`. Why nobody saw it: all VM suites run
   `general.offline = true`, and offline never downloads.
   README ledger (parsedmarc section) + CHANGELOG + AGENTS.md rule.
3. **Full local gate GREEN on the final tree:** `nix flake check` EXIT
   0 (20 x86_64 checks incl. all 8 VM tests; log
   `flake-check-final.log`). `buildflow --max-time 30m` ran (EXIT 69,
   see b/3).
4. **aarch64:** `packages.aarch64-linux.stalwart_1` evaluates to 1.2.2
   and its output path is in cache.nixos.org; five aarch64 eval checks
   built (dmarc-eval, module-import-eval, provision-plan-eval,
   migrate-convert-eval, deprecated-alias-lint), EXIT 0.
5. **Consumer contracts measured read-only:** pbx-artmann 4/4 green
   against this tree; SystemNix `nix-email-contract` EXIT 1
   `attribute 'authUsername' missing` with their OWN lock `d24a356`.
6. **Docs:** README - three falsified statements corrected (SystemNix
   red at own lock; CLI 2.0 `query`/`delete --stdin` IS proven by the
   green migrate-1x rehearsal, `tests/stalwart-migrate-1x-e2e.nix:313`;
   option sweep done 13/13), new ledger bullets (clock-aligned rate
   window; parsedmarc cache), aarch64 sentence. `AGENTS.md`: two new
   working rules (DynamicUser env trap + environ-based assertion; clock
   window + CI-log clock mapping). `CONTRIBUTING.md`: "three VM tests"
   -> eight, the false "every script carries --self-test" claim replaced
   by the real split, new CI-log reading rule. `FEATURES.md` (0.16-only
   wording, stale line refs), `ROADMAP.md` (GTUBE verified on both
   lines), `docs/TELEMETRY.md` + `docs/MONITORING.md` (dated version
   notes). `TODO_LIST.md`: three pipe-lint offenders fixed (the sibling's
   rows had an empty leading cell), stale claims corrected by the
   sibling (blob count 9/162 MB, sops secrets ARE declared, EventCatalog
   site built 2026-11-26). `scripts/export-catalog.py`: service name and
   summaries to the 1.x train + 11.3.0, dated body notes; selftest
   PASS, export idempotent (2 runs into one dir).
7. **CI policy finding fixed:** ci.yml now sets `permissions: contents:
   read` (fleet CI schema, BuildFlow `cue-vet` was red on it); actionlint
   clean, cue-vet green, CHANGELOG entry.
8. **Cleanup:** trash `~/cache/nix-email-snap-2026-12-03` and the dead
   `host-parse-all.sh`; host probe dirs under /var/lib, /var/cache
   removed (verified absent).

## b) PARTIALLY DONE

1. ~~**Demo VM smoke on 1.2.2 and the CardDAV probe re-run are NOT done.**~~ done (2026-12-03, after this report: docs/probes/2026-12-03-demo-smoke-1.2.2/ - smoke 5/5, CardDAV 17/18, telemetry + JMAP shape)
   ~~I read `scripts/demo-console.sh` and the probe entry points and then~~
   ~~stopped for this report. Nothing was booted.~~
2. ~~**1.2.x post-upgrade steps for MIGRATED stores** (role permissions~~ done — routed to the TODO_LIST "1.2.x post-upgrade steps for MIGRATED stores" row (2026-12-03)
   ~~via `STALWART_UPDATE_ROLE_PERMISSIONS`, `SpamFilterMaintenance`~~
   ~~`updateRules`, relay re-entry): documented in a TODO_LIST row by the~~
   ~~sibling, no code, no VM check, ownership (wrapper vs consumer)~~
   ~~undecided.~~
3. **`buildflow` exits 69 with 4 docs-gates errors** (`annotate`,
   `audit-all`, `cadence`, `freshness`): 33 unarchived reports in
   `docs/status/` (threshold 15), 119 annotate findings mostly in
   archived corridors, ~30 historical unharvested items from September
   and October, plus 6 open items in the sibling's live 16-58 report.
   This is the docs-health corpus lane, not touched by me (AGENTS: the
   foreign BuildFlow/dprint lane owns the archived corridor; the 16-58
   report belongs to the sibling). done - the docs-health pass cleared all four lanes the same evening (annotate corpus, audit-all zero, cadence via the archive, freshness). Everything else in that run was at or
   below warning; the timing "regressions" are cold builds.
4. ~~**Upstream items still unverified by CI:** the flood fix and the~~ done — 2026-12-03, CI run 47183870003 on `84e1cc6` SUCCESS
   ~~cache fix have no CI run yet (master was pushed at 19:24+; I did not~~
   ~~read the new run).~~
5. ~~**The 16-33 report** (mine) is superseded in parts: TODO_LIST pipe~~ done — the 2026-12-03 docs-health pass annotated the superseded statements inline
   ~~lint is fixed now, gates have run, IP-DB row closed. It is unarchived.~~

## c) NOT STARTED

1. ~~SystemNix test mirror (their repo, their session).~~ done — routed to the TODO_LIST SystemNix hand-off row (their repo, 2026-12-03)
2. ~~Docs-health archive ritual (33 reports) and the historical harvest.~~ done — executed by the 2026-12-03 docs-health pass (this archive)
3. ~~`docs/INBOXCLEAN.md` re-verification, telemetry series re-dump on~~ done — routed to the TODO_LIST "1.2.2 re-verification debt" row (2026-12-03)
   ~~1.2.2 (TODO_LIST row "1.2.2 re-verification debt").~~
4. ~~Upstream: #552103 comment / migration-assertion patch (owner review),~~ done — routed to the TODO_LIST #552103-patch + pbx-artmann rows (2026-12-03)
   ~~pbx-artmann heads-up (their row).~~
5. ~~Release decision `v0.6.0` (owner).~~ done — routed to ROADMAP open question 11 (2026-12-03)
6. ~~An ONLINE parsedmarc VM subtest (the new subtest is shape-only; the~~ done — routed to the TODO_LIST "Online parsedmarc IP-DB leg" row (2026-12-03)
   ~~VM runs offline).~~

## d) TOTALLY FUCKED UP

1. **Two new VM-test assertions were written without a transcript
   first** - the repo's own number-one rule. Both failed on their first
   VM run: (a) `systemctl show -p Environment` expands `%C`, so the
   literal never matches; (b) an awk `$1`/`$2` expression inside a
   driver command string saw empty fields and exited 1. Cost: two
   ~10-minute VM rebuilds. Fixed by asserting on the real process
   environ and by `find -user`/`-perm` on a dumped file.
2. **I wrote "pipes:0"/"lint:0" several times while a lint was red**
   (the `echo $?` after a pipe reports `cut`'s status). Caught each time
   by reading the offender lines, but the TODO_LIST sat lint-red through
   three daemon commits (`0e73f51` to `1c0bcf1`) plus the sibling's
   empty-cell rows until 18:1x.
3. **I broke TODO_LIST.md once with a naive cell splitter** and the
   daemon committed the broken state; repaired forward.
4. **A `rm -rf` and an `rm -f` were blocked by the session guard** (I
   used them out of habit for a temp dir and a probe file). Replaced by
   `mktemp -d` and plain `rm <file>`; nothing was lost.
5. **A report sentence in `docs/probes/2026-12-03/`'s first draft was
   garbled** (a meaningless header line) - rewritten before commit.
6. **Two instances on one lane persisted the whole day.** I worked
   around it by re-reading `git status`/`git log` before every edit; no
   lost edit that I know of, but the 16-33 and 16-58 reports describe
   the same hour from two sides.

## e) WHAT WE SHOULD IMPROVE

1. Transcript before assertion, even for "shape" checks: dump the file
   to stderr FIRST, assert in the next run. The repo rule exists; I
   skipped it twice today.
2. Print a gate's exit code from the gate, never after a pipe:
   `lint > out; echo $?`, then read `out`.
3. Table edits via a cell-aware helper that is linted BEFORE the daemon
   can commit (edit, `nix fmt`, pipe lint, all in one command).
4. Treat `buildflow`'s docs-gates as a standing lane with an owner; it
   has been red for structural reasons (33 reports) for weeks and hides
   new per-report drift.
5. Host-side `systemd-run --pipe` reproduction of a unit's sandbox is
   cheap (seconds) and found a real bug the offline VM suites cannot
   see; add an ONLINE parsedmarc leg to the e2e or a host proof script.
6. One lane, one instance.

## f) Next (ranked, bounded)

~~1. Read the CI run for the pushed master (flood fix + cache fix): confirm~~ done (2026-12-03, CI run 47183870003 on `84e1cc6` SUCCESS - flood + cache fixes CI-proven)
`stalwart-e2e`, `stalwart-e2e-v1`, `parsedmarc-e2e`, `dmarc-eval`
green; if the cache throttle bites, `gh run rerun --failed` after
grepping the failed log. 15m.
~~2. Demo VM smoke on 1.2.2: `scripts/demo-console.sh 1500` + `python3~~ done (2026-12-03 - docs/probes/2026-12-03-demo-smoke-1.2.2/: all five legs PASS, exit 0)
scripts/demo-smoke.py`; archive the transcript. 30m.
~~3. CardDAV probe re-run on 1.2.2 against the same demo VM~~ done (2026-12-03 - docs/probes/2026-12-03-demo-smoke-1.2.2/carddav-probe-1.2.2-trimmed.log: 17/18, the same single T04.4 FAIL as the 0.16 baseline; T04.5 proven an async-ingestion timing artifact)
(`docs/probes/2026-10-19-carddav-demo-vm/carddav_probe.py`, baseline
17/18); diff the README "Contacts surface" dialect notes. 45m.
~~4. `docs/INBOXCLEAN.md` JMAP re-verification after 2 (only if changed).~~ done (2026-12-03 - docs/probes/2026-12-03-demo-smoke-1.2.2/jmap-session-1.2.2-excerpt.txt: JMAP session shape UNCHANGED, additive capability URNs only)
~~5. Telemetry series re-dump on 1.2.2; MONITORING 5.5 re-transcription.~~ done (2026-12-03 - docs/probes/2026-12-03-demo-smoke-1.2.2/telemetry-1.2.2-series.txt: 41-series inventory + the MONITORING 5.5 diff)
1h.
~~6. 1.2.x post-upgrade steps: VM-check roles + `SpamFilterMaintenance` in~~ routed 2026-12-03 to the TODO_LIST "1.2.x post-upgrade steps for MIGRATED stores" row
the migrate-1x rehearsal; decide wrapper vs consumer. 1h.
~~7. Online parsedmarc leg: a VM node with egress or a host proof script~~ routed 2026-12-03 to the TODO_LIST "Online parsedmarc IP-DB leg" row (added by this pass)
that asserts the IP-DB file lands in `/var/cache/parsedmarc`. 45m.
~~8. SystemNix `tests/test-nix-email.nix` version-aware `auth` mirror~~ routed 2026-12-03 to the TODO_LIST "(repo: SystemNix) tests/test-nix-email.nix" hand-off row
(their repo; patch is in TODO_LIST). 15m.
~~9. Docs-health archive ritual: 33 unarchived reports (start with the~~ done (2026-12-03 docs-health pass - this pass)
five 12-03 reports after harvesting). 2h.
~~10. Historical harvest: ~30 unharvested September/October items~~ done (2026-12-03 docs-health pass - this pass)
(annotate, route to TODO_LIST/ROADMAP, or WONT-DO). 2h.
~~11. Harvest the sibling's 16-58 report (6 open items) - sibling.~~ done (2026-12-03 docs-health pass)
~~12. Correct the 16-33 report's superseded statements by an inline~~ done (2026-12-03 docs-health pass - inline Superseded markers in the 16-33 report)
annotation (TODO_LIST lint, gates, IP-DB row). 10m.
~~13. Negative proof for the two new `dmarc-eval` assertions (remove the~~ routed 2026-12-03 to the TODO_LIST "dmarc-eval negative proof" row
Environment line in a scratch eval, expect the throw). 15m.
~~14. `docs/THREAT_MODEL.md`: the cache dir is a new writable path for the~~ routed 2026-12-03 to the TODO_LIST "THREAT_MODEL note" row
parsedmarc unit; note it. 10m.
~~15. EventCatalog: re-export + hub adoption check once the mirror pulls~~ routed 2026-12-03 to the TODO_LIST "EventCatalog version check" row
(<=6 h); verify `catalog.home.lan` shows 1.2.2/11.3.0. 15m.
~~16. SystemNix description-sync row: catalog descriptions mention the~~ routed 2026-12-03 to the TODO_LIST "SystemNix description-sync cadence" row
1.x default (their repo).
~~17. Tell pbx-artmann the rehearsal target is 1.2.2 and CLI 2.0 output~~ routed 2026-12-03 to the TODO_LIST "1.2.x post-upgrade steps for MIGRATED stores" row (pbx-artmann hand-off half)
changed (their row).
~~18. Upstream PR #552103: migration-assertion gating patch (owner review).~~ routed 2026-12-03 to the TODO_LIST "Upstream PR #552103 migration-assertion patch" row
~~19. Bulwark row re-check (#574920 status, pin's bulwark 1.14.2).~~ routed 2026-12-03 to the TODO_LIST "Webmail release-train watch (Bulwark)" row
~~20. `packages.stalwart-migrate` keep-or-drop (re-exports the pin's).~~ routed 2026-12-03 to the TODO_LIST "packages.stalwart-migrate keep-or-drop" row
~~21. Loaded-runner timeout audit across all e2e suites (owner question).~~ routed 2026-12-03 to the TODO_LIST "Loaded-runner timeout audit" row
~~22. CI cache-throttle policy (owner taste).~~ routed 2026-12-03 to the TODO_LIST "CI cache-throttle policy" row
~~23. `renovate.json` install-or-drop (owner).~~ routed 2026-12-03 to the TODO_LIST Renovate install-or-drop row (C19)
~~24. Release decision `v0.6.0` (owner).~~ routed 2026-12-03 to ROADMAP open question 11
~~25. Owner-parked decisions unchanged: C39, C42, C44, C54, C18, C19, C22,~~ routed 2026-12-03 to the TODO_LIST ratification-sitting row (C39/C42/C44/C54/C18/C19/C22 + history purge)
history purge (now 9 blobs / 162 MB), ratification sitting.
~~26. deprecated-alias-lint hardening backlog row (unchanged).~~ routed 2026-12-03 to the TODO_LIST "deprecated-alias-lint hardening backlog" row
~~27. Deliverability probe trivia tail + connection hygiene rows~~ routed 2026-12-03 to the TODO_LIST deliverability trivia-tail + connection-hygiene rows
(unchanged).
~~28. E5.1 ARF event assert (unchanged, blocked on tracing shape).~~ routed 2026-12-03 to the TODO_LIST "E5.1 traced-verbosity ARF event assert" row
~~29. E8.1 vulnix replacement (blocked on BuildFlow).~~ routed 2026-12-03 to the TODO_LIST "E8.1 vulnix replacement" row
~~30. Re-run `buildflow` after the docs-health lane; target: exit 0.~~ resolved 2026-12-03 by the docs-health pass re-run: the four docs-gates errors this item names (annotate, audit-all, cadence, freshness) are cleared by the pass (zero unharvested items, the corpus archived); the residual exit 69 rides the two README F/spacing findings, which the README session owns
~~31. AGENTS.md is 480 lines (BuildFlow warns, max 220): move rules that~~ routed 2026-12-03 to the TODO_LIST "AGENTS.md size trim" row
are now mechanized (rate-window park, environ assertion) into the
test headers and keep pointers. 30m.
~~32. Merge the two log dirs under `~/cache/nix-email-logs/` (2026-12-03~~ resolved 2026-12-03 - the trash half verified gone (snap dir + dead host-parse-all.sh absent); the log-dir merge is host-side housekeeping outside the repo backlog
and the flat files) and trash the stale CI logs after the archive.
~~33. Stale `result*` symlinks in the repo root (check + trash).~~ routed 2026-12-03 to the TODO_LIST "Stale result* symlinks" row
~~34. Annotate the 11-13 and 06-51 reports' wrong SystemNix lock claims.~~ done (2026-12-03 docs-health pass - inline corrections in both reports)
~~35. CONTRIBUTING: add the DynamicUser/XDG trap to the wrapper-change~~ routed 2026-12-03 to the TODO_LIST "CONTRIBUTING additions" row
rules (AGENTS has it; CONTRIBUTING is the contributor door).
~~36. Add a "host sandbox probe" recipe (systemd-run shape) to~~ routed 2026-12-03 to the TODO_LIST "CONTRIBUTING additions" row
CONTRIBUTING "VM debug loops". 15m.
~~37. parsedmarc `services.dmarc-monitor` docs in README module section:~~ routed 2026-12-03 to the TODO_LIST "README module docs" row
mention `CacheDirectory` next to `StateDirectory`. 10m.
~~38. Consider `RuntimeDirectory`/logs parity check for stalwart unit env~~ routed 2026-12-03 to the TODO_LIST "Stalwart unit env parity check" row
(same DynamicUser class, if it runs as one). 15m.
~~39. Pin `buildflow` binary freshness (it warns: built at 6f8356a, HEAD~~ routed 2026-12-03 to the TODO_LIST "BuildFlow upstream follow-ups (their repo)" row
2eb8576) - BuildFlow repo lane.
~~40. Re-verify the README "Verified 2026-12-03" paragraph's "NOT~~ routed 2026-12-03 to the TODO_LIST "README Verified 2026-12-03 shrink" row
re-verified" list after items 2, 3, 5 land and shrink it.
~~41. Second-run statistics for the flood subtest: build `stalwart-e2e`~~ routed 2026-12-03 to the TODO_LIST "Flood subtest second-run statistics" row
and `-v1` once more on a later day (cheap when cached inputs change)
to add a second green each.
~~42. Check whether `pbx-artmann` runs parsedmarc offline or online (if~~ routed 2026-12-03 to the TODO_LIST "pbx-artmann parsedmarc online check" row
online, their host was re-downloading the IP DB on every restart -
tell them the fix rides with the next float).
~~43. TODO_LIST: replace `🟡 READY` style ad-hoc statuses if any crept in~~ resolved 2026-12-03 - checked: the legend carries exactly the four statuses and no ad-hoc status is present
(legend has four).
~~44. Trash `/tmp/ft`, `/tmp/ec-out-*`, `/tmp/ipdb-pythonpath.txt`,~~ resolved 2026-12-03 - host-side scratch: /tmp/ft + the ipdb/flood trim files verified gone; the rest is ephemeral host state outside the repo backlog
`/tmp/flood-trim.txt`, `/tmp/*-edit.py` scratch files.
~~45. Archive this report and the 16-33 report once harvested.~~ done (2026-12-03 docs-health pass - both reports archived with verdicts)

## g) Questions for the owner

1. ~~**Instances:** this conversation runs as two Crush instances on one~~ done — answered by events - the instance split ended; this pass ran single-instance (2026-12-03)
   ~~tree. Should I keep working around it, or will you stop one of them?~~
2. ~~**Consumer repos:** SystemNix's `nix-email-contract` is red at its~~ done — the hand-offs sit in the TODO_LIST SystemNix + pbx-artmann rows; their sessions own their trees (2026-12-03)
   ~~own lock and pbx-artmann may be re-downloading the parsedmarc IP DB~~
   ~~on every restart (if they run online). May I make those edits/hand-~~
   ~~offs in their trees, or do their sessions/you take them?~~
3. ~~**Docs-health lane:** the archive ritual (33 reports) and the~~ done — this docs-health pass IS the lane (2026-12-03)
   ~~historical harvest are a multi-hour lane owned today by "the foreign~~
   ~~BuildFlow lane" per AGENTS.md. Is that still true - may I run it?~~

---

Evidence: `~/cache/nix-email-logs/2026-12-03/` (`vm-stalwart-e2e-floodfix.log`,
`lint-and-e2ev1-fix.log`, `dmarc-eval-cachefix.log`,
`vm-parsedmarc-e2e-cachefix.log`, `buildflow-final.log`,
`flake-check-final.log`, `aarch64-eval-checks.log`),
`~/cache/nix-email-logs/ci-47112189601-failed.log`,
`docs/probes/2026-12-03/`. Key files: `tests/stalwart-e2e.nix`,
`modules/dmarc-monitor.nix`, `tests/dmarc-eval.nix`,
`tests/parsedmarc-e2e.nix`, `.github/workflows/ci.yml`, `README.md`,
`AGENTS.md`, `CONTRIBUTING.md`, `CHANGELOG.md`, `TODO_LIST.md`,
`scripts/export-catalog.py`.
