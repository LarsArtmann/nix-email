# 2026-12-03 16:33 CET - Full session status + self-review: CI's real red root-caused (clock-aligned rate window) and fixed, consumer contracts measured, README/AGENTS/glossary/CHANGELOG refreshed, TODO_LIST mid-edit

**Created:** 2026-12-03 16:33:20 CET (`date`) - Crush session
(glm-5.4), continuation of the upgrade lane behind the 10-35 and 11-13
reports. State at authoring time, all measured: working tree clean, HEAD
`1c0bcf1` (16:30:15), master 5 ahead / 0 behind `origin/master` (the
daemon commits, it does not push), CI's newest run `47112189601` on
`0285046` = failure.

This conversation ran as TWO instances again (the 11-13 report d/1). The
sibling instance wrote the README fact refresh (commits `ab6b3fa`,
`5a68791`, 13:33-13:36) and an uncommitted-then-committed 15-50 report
while this instance ran the consumer evals (12:21-13:31), the AGENTS.md
refresh (`0285046`) and everything after 15:35. Both wrote into
`~/cache/nix-email-logs/2026-12-03/`. Line numbers below are as of HEAD.

## a) FULLY DONE

1. **CI's real failure is found and root-caused from the transcript.**
   Run `47112189601` was red on `nix flake check`. The cache-API throttle
   (`ResourceExhausted`, HTTP 418) was present, but the grep for non-infra
   errors found a REAL red under it: `stalwart-e2e-v1`, subtest "wrapper
   rate limiter trips at runtime (M14 evidence)": burst = exactly 3
   banners + 7 HANGUPs (`stalwart_smtp_rate_limit_exceeded_total 7`), then
   the "still gated after 2 s" probe got a BANNER. Source-proven at 1.2.2
   (`crates/store/src/dispatch/lookup.rs` `RateWindow::new`): the rate
   window is CLOCK-ALIGNED (`index = now / period` is part of the bucket
   key), so a 3/1m bucket refills at every wall-clock :00. The transcript
   fits exactly: burst 13:15:59.4, probe 13:16:01.5. The 2026-10-19
   "single-observation refill flake" is the same class (about 4 % per run,
   two tests).
2. **Fix landed in `tests/stalwart-e2e.nix`** (M14 subtest): the subtest
   parks the VM in the first half of a minute before the burst
   (`s=$(date +%S); if [ "$s" -gt 25 ]; then sleep $((61 - s)); fi`), with
   the source citation and the CI evidence in the comment. Verified:
   `vm-test-lint` + `statix-lint` EXIT 0, `stalwart-e2e-v1` rebuilt EXIT 0
   (one run, so "no longer flaky" rests on the source proof, not on a
   repeat statistics).
3. **Consumer contracts measured (read-only, `--no-write-lock-file`, lock
   md5 unchanged, both trees untouched):**
   - pbx-artmann: `nix-email-contract`, `-flip`, `-cut`, `-retire` = 4/4
     EXIT 0 against this tree (their lock sits on nix-email `cacfcbb`).
   - SystemNix: `nix-email-contract` = EXIT 1 `attribute 'authUsername'
     missing` - with the override AND with their OWN lock (`d24a356`, which
     already contains the relay-auth commit `cc5b520`). CORRECTION to the
     11-13 report: their gate is red NOW, not at the next float.
4. **README.md** (sibling instance, verified by me: lockstep script EXIT
   0, pipe/list/anchor gates EXIT 0): status block no longer says "battery
   in flight"; dated "Verified 2026-12-03" paragraph with eval'd pin
   versions; ledger "Stalwart 1.x" now carries the 1.2.2 train, the relay
   `auth` object, the CLI 2.0.1 sentence-case output; parsedmarc section
   corrected (11.3.0 + 2.3.7, no postPatch); runbook, Bulwark and rule-F
   spacing refreshed. Independently re-verified by me: 13 of 14
   fully-qualified option paths in the README exist in the demo eval (the
   14th is a singleton example key, not an option), all 8 cited
   `docs/probes/` paths exist.
5. **AGENTS.md**: version facts moved to pointers (split-brain rule), pin
   line advanced to `c555305`, consumer-contract rule, four new working
   rules (`.config/metadata.yaml` exclude, `config.assertions` is the raw
   list, CLI-prose assertion trap, daemon-does-not-push), the false flake8
   E501 rule deleted (no flake8 exists in this repo). Gates EXIT 0.
6. **docs/DOMAIN_LANGUAGE.md**: pin line + eval recipe, "Consumer
   contract", "Vendor train", relay `auth` object, clock-aligned rate
   window. Gates EXIT 0.
7. **CHANGELOG.md `[Unreleased]`**: Added (train advance, retired vendor
   copies, CLI floor), Changed (relay `auth` dialect, metadata.yaml
   exclude), Fixed (flood flake root cause, bind-e2e prose, presence-only
   trip checks, warnAlias noise). Pipe + list gates EXIT 0 (the file is
   dprint-excluded by design).
8. **TODO_LIST audit facts verified**: history carries NINE `demo.qcow2`
   blobs (161.6 MB, not five); SystemNix DOES declare the sops secrets
   (`modules/nixos/services/nix-email.nix:122-131`); pbx-artmann's OIDC
   discovery stub IS in their test (committed 11-01/11-14); the catalog
   site built 2026-11-26 (publish row obsolete).
9. **Subagents on `zai/glm-5.3-flash` are unusable right now**: both
   dispatches died with "Usage limit reached for 5 hour, reset 22:23:16".
   The IP-DB cache investigation and the living-docs refresh were NOT
   done by them; all work above is mine.

## b) PARTIALLY DONE

1. ~~**TODO_LIST.md is mid-edit and currently FAILS the pipe lint** (3~~ **Superseded — docs/status/2026-12-03_20-32_flood-limiter-clock-window-fixed-parsedmarc-ipdb-cache-bug-fixed-full-gate-green-demo-smoke-and-docs-health-open.md a/6 + d/2 - fixed 18:1x the same day, lint EXIT 0.**
   ~~rows, lines 76-78). Content is right: three rows added (SystemNix~~
   ~~hand-off with the exact patch, 1.2.x post-upgrade steps for migrated~~
   ~~stores, 1.2.2 re-verification debt), three rows deleted (flood posture,~~
   ~~EventCatalog publish hand-off, DECIDED-AGAINST kinds), six rows~~
   ~~corrected, header note added. But my three new `||` rows are flagged~~
   ~~"7 unescaped pipes, header has 6" while the pre-existing `||` rows~~
   ~~pass - I did not yet understand the lint's rule for bold rows (the~~
   ~~script counts after removing `\|`; the difference to the passing rows~~
   ~~is not identified). Along the way I broke the file once (bad cell~~
   ~~splitter), the daemon COMMITTED that broken state (`0e73f51`), and I~~
   ~~repaired it forward from `aec34e5`. The `text-gates` check is red~~
   ~~until this is fixed.~~
2. ~~**The gate has NOT been run on the final tree.** No `buildflow` and no~~ **Superseded — docs/status/2026-12-03_20-32_flood-limiter-clock-window-fixed-parsedmarc-ipdb-cache-bug-fixed-full-gate-green-demo-smoke-and-docs-health-open.md a/3 - the full gate RAN on the final tree the same evening: nix flake check EXIT 0 (20 checks incl. all 8 VM tests).**
   ~~full `nix flake check` after the flood fix and the doc edits. Only~~
   ~~targeted checks ran (see a/2, a/4-7).~~
3. ~~**README carries two sentences that are now stale or wrong**: the~~ done — (2026-12-03 - both sentences corrected by the sibling pass + 20-32 a/6)
   ~~ledger says SystemNix's gate "is green only while its lock stays on~~
   ~~the old nix-email rev" (false, see a/3) and "CLI 2.0.1's syntax for~~
   ~~`query Tracer` / `delete Tracer --stdin` is not re-verified" (it IS~~
   ~~proven: the green migrate-1x rehearsal on CLI 2.0.1 uses exactly those~~
   ~~invocations, `tests/stalwart-migrate-1x-e2e.nix:315-322`). The~~
   ~~clock-aligned rate window belongs in the ledger too.~~
4. ~~**The 1.2.x post-upgrade facts are documented, not decided.** Role~~ done — routed 2026-12-03 to the TODO_LIST 1.2.x post-upgrade steps row
   ~~permissions, spam-filter rules maintenance and relay re-entry come from~~
   ~~the upstream changelog (read in the store source); whether a migrated~~
   ~~store gets them automatically is unchecked. Row exists, no code.~~

## c) NOT STARTED

1. ~~Living docs: `CONTRIBUTING.md` ("three VM tests" -> eight, the~~ done — (2026-12-03 - 20-32 a/6; the SECURITY.md:57 item was the securitymd date stamp, not a version fact)
   ~~`--self-test` claim), `SECURITY.md:57`, `FEATURES.md`, `ROADMAP.md`,~~
   ~~`docs/TELEMETRY.md`, `docs/MONITORING.md` version lines.~~
2. ~~parsedmarc 11.3.0 IP-DB cache reproduction under the unit environment~~ **Superseded — docs/status/2026-12-03_20-32_flood-limiter-clock-window-fixed-parsedmarc-ipdb-cache-bug-fixed-full-gate-green-demo-smoke-and-docs-health-open.md a/2 - reproduced host-side under the exact unit sandbox and FIXED the same evening in modules/dmarc-monitor.nix (CacheDirectory + XDG_CACHE_HOME), dmarc-eval + parsedmarc-e2e assertions green.**
   ~~(source-read hypothesis only).~~
3. ~~Archive of trimmed transcripts under `docs/probes/2026-12-03/`;~~ done — (2026-12-03 - docs/probes/2026-12-03/ + the trash verified)
   ~~trash `~/cache/nix-email-snap-2026-12-03` and the dead~~
   ~~`host-parse-all.sh`.~~
4. ~~Demo smoke on 1.2.2, CardDAV probe re-run, aarch64 proof,~~ done — (2026-12-03 - demo smoke + CardDAV via docs/probes/2026-12-03-demo-smoke-1.2.2/, aarch64 20-32 a/4, export-catalog 20-32 a/6, CI run 47183870003 SUCCESS; the warnAlias re-measure is the TODO_LIST hardening row)
   ~~`export-catalog.py` refresh, deprecated-alias re-measure, CI rerun of~~
   ~~`47112189601`.~~
5. ~~Docs corridor ritual (overdue reports, archiving the four superseded~~ done — (2026-12-03 docs-health pass)
   ~~12-03 reports).~~

## d) TOTALLY FUCKED UP

1. **Two instances again.** Both ran the SystemNix contract check, both
   planned the same doc passes; the README was written twice in parallel
   (mine as `readme-edit.py` was pre-empted by the sibling's commit; only
   the formatting pass of mine landed). I only detected the sibling at
   13:46 by reading `git log`.
2. **I broke TODO_LIST.md and a daemon commit captured the broken state**
   (b/1). The same edit was then retried twice more before the cell
   splitter was right; the pipe lint is still red.
3. **~90 minutes lost** (14:02 -> 15:34) to the provider usage limit,
   which also killed both subagents.
4. **I trusted the summary's claim** "SystemNix is green because its lock
   pins `cd0673f`" for hours and wrote it into AGENTS.md; the lock had
   moved to `d24a356` hours earlier. AGENTS.md now says the opposite of
   the README ledger on this point (AGENTS: "their gate is green on OLD
   code" - that sentence is wrong for `nix-email-contract`).
5. **Reported "pipes:0" twice** while the lint was failing: I printed the
   exit code of `cut`, not of the lint. A piped exit code is not the
   gate's verdict - the repo's own rule, broken in my own shell loop.

## e) WHAT WE SHOULD IMPROVE

1. One lane, one instance: on resume, FIRST read `git log` since the last
   own commit and the sibling's newest report before any edit.
2. Table edits only through a cell-aware helper that is tested against
   the pipe lint BEFORE the daemon can commit (stage the edit and run
   `bash scripts/check-md-table-pipes.sh <file>` unpiped, reading `$?`).
3. Read a red CI log for the non-infra error class first; the throttle
   noise buries real reds (two for two today).
4. Source-read the limiter before calling a test flaky: one `RateWindow`
   struct ended a five-week-old "single observation".
5. Never write a consumer-lock claim from memory: read the lock node.

## f) Next (ranked, bounded)

~~1. Fix the three TODO_LIST rows so `check-md-table-pipes.sh TODO_LIST.md`~~ done (2026-12-03 18:1x - the 20-32 report a/6: three offending rows rebuilt, lint EXIT 0)
   exits 0 (read the lint's bold-row rule, then rebuild those rows in the
   passing shape). 10m.
~~2. Correct the two README ledger sentences (b/3) and the AGENTS.md~~ done (2026-12-03 - the sibling README pass + 20-32 a/6)
   SystemNix sentence (d/4); add the clock-aligned window to the ledger.
   15m.
~~3. `buildflow --max-time 30m` (report mode, no `--fix`), then the full~~ done (2026-12-03 - 20-32 a/3 + CI run 47183870003 on `84e1cc6` SUCCESS)
   `nix flake check`, sequential, redirected logs. Then `gh run rerun
   --failed 47112189601` once the fix is pushed. 45m.
~~4. Get the flood fix + docs pushed (owner, question g/2) and read the CI~~ done (2026-12-03 - pushed; CI run 47183870003 SUCCESS)
   run. 10m.
~~5. SystemNix `tests/test-nix-email.nix`: apply the version-aware `auth`~~ routed 2026-12-03 to the TODO_LIST (repo: SystemNix) hand-off row
   mirror (their session, or owner nod - question g/1). 15m.
~~6. Decide wrapper vs consumer ownership of the 1.2.x post-upgrade steps;~~ routed 2026-12-03 to the TODO_LIST 1.2.x post-upgrade steps row
   VM-check roles and `SpamFilterMaintenance` in the migrate-1x rehearsal.
   1h.
~~7. Living-docs findings (c/1). 30m.~~ done (2026-12-03 - 20-32 a/6)
8. ~~IP-DB cache reproduction; fix (`CacheDirectory` + `XDG_CACHE_HOME`)~~ **Superseded — docs/status/2026-12-03_20-32_flood-limiter-clock-window-fixed-parsedmarc-ipdb-cache-bug-fixed-full-gate-green-demo-smoke-and-docs-health-open.md a/2 - done the same evening (fix landed + proven).**
   ~~only if the warning reproduces. 30m.~~
~~9. Archive transcripts under `docs/probes/2026-12-03/`; trash cache~~ done (2026-12-03 - docs/probes/2026-12-03/ + the trash verified)
   leftovers. 20m.
~~10. Demo smoke on 1.2.2. 30m.~~ done (2026-12-03 - docs/probes/2026-12-03-demo-smoke-1.2.2/: five legs PASS)
~~11. CardDAV probe re-run on 1.2.2 (row re-armed). 30m.~~ done (2026-12-03 - docs/probes/2026-12-03-demo-smoke-1.2.2/carddav-probe-1.2.2-trimmed.log: 17/18)
~~12. aarch64 eval + cache-substitutability proof for `stalwart_1` 1.2.2.~~ done (2026-12-03 - 20-32 a/4)
~~13. `scripts/export-catalog.py` version refresh + selftest + re-export.~~ done (2026-12-03 - 20-32 a/6)
~~14. `scripts/check-deprecated-aliases.py` warnAlias count at `c555305`.~~ routed 2026-12-03 to the TODO_LIST deprecated-alias-lint hardening backlog row
~~15. `docs/TELEMETRY.md` series re-dump on 1.2.2.~~ done (2026-12-03 - docs/probes/2026-12-03-demo-smoke-1.2.2/telemetry-1.2.2-series.txt; the MONITORING 5.5 transcription is the TODO_LIST 1.2.2 re-verification residue row)
~~16. `docs/INBOXCLEAN.md` re-verification after the demo smoke.~~ done (2026-12-03 - JMAP shape UNCHANGED per the demo-smoke probe dir)
~~17. Archive the four superseded 12-03 reports (06-51, 10-35, 11-13,~~ done (2026-12-03 docs-health pass - this pass archives all six superseded 12-03 reports)
    15-50) once their open items are harvested.
~~18. Upstream PR #552103: carry the migration-assertion gating as a patch~~ routed 2026-12-03 to the TODO_LIST Upstream PR #552103 migration-assertion patch row
    for owner review.
~~19. Tell pbx-artmann the rehearsal target moved to 1.2.2 + CLI 2.0~~ routed 2026-12-03 to the TODO_LIST 1.2.x post-upgrade steps row (pbx-artmann hand-off)
    output changed (their `nixemail-stalwart-1x-migration` row).
~~20. Keep-or-drop `packages.stalwart-migrate` (equals the pin's now).~~ routed 2026-12-03 to the TODO_LIST packages.stalwart-migrate keep-or-drop row
~~21. Bulwark row re-check (#574920 still OPEN).~~ routed 2026-12-03 to the TODO_LIST Webmail release-train watch (Bulwark) row
~~22. Stale `result*` symlinks in the repo root.~~ routed 2026-12-03 to the TODO_LIST Stale result* symlinks row
~~23. `renovate.json` drop-or-install (owner).~~ routed 2026-12-03 to the TODO_LIST Renovate install-or-drop row (C19)
~~24. CI cache-throttle policy row (owner taste).~~ routed 2026-12-03 to the TODO_LIST CI cache-throttle policy row
~~25. Release decision `v0.6.0` (owner).~~ routed 2026-12-03 to ROADMAP open question 11
~~26. Owner decisions parked: C39, C42, C44, C54, C18, C19, C22, history~~ routed 2026-12-03 to the TODO_LIST ratification-sitting row
    purge, the ratification sitting.
~~27. Flush check: confirm `packages.aarch64-linux.stalwart_1` still~~ done (2026-12-03 - 20-32 a/4: five aarch64 eval checks EXIT 0)
    evaluates after the re-base.
~~28. Retire the dead `host-parse-all.sh` helper from the cache dir.~~ done (verified 2026-12-03 - the dead helper is gone from ~/cache)
~~29. Re-run `nix fmt -- . --check` over the whole tree before the gate.~~ done (2026-12-03 - the later passes plus this pass's fmt)
~~30. Correct the 11-13 and 06-51 report statements about SystemNix's lock~~ done (2026-12-03 docs-health pass - inline corrections in both reports)
    (annotate, do not rewrite history).

## g) Questions for the owner

1. ~~**Push:** the flood-limiter fix and the doc refresh sit 5 commits~~ done — resolved 2026-12-03 - answered by events: master was pushed the same day and CI is green
   ~~ahead, unpushed, so CI cannot confirm them. May I `git push` master~~
   ~~when a red-fix waits, or does every fix wait for your push?~~
2. ~~**SystemNix:** their `nix-email-contract` check is red at their current~~ done — routed 2026-12-03 to the TODO_LIST (repo: SystemNix) hand-off row
   ~~lock. May I edit `tests/test-nix-email.nix` there (the patch is in~~
   ~~TODO_LIST), or does their own session take it?~~
3. ~~**Instances:** this conversation runs as two instances writing the~~ done — resolved 2026-12-03 - the instances are gone; this pass ran single-instance
   ~~same files. Should I stay the sole owner of this lane, and will you~~
   ~~stop the other one - or should I stop?~~

---

Evidence: `~/cache/nix-email-logs/ci-47112189601-failed.log` (the
flood subtest dump at lines 25944-26103), `2026-12-03/lint-and-e2ev1-fix.log`,
`2026-12-03/systemnix-contract-at-own-lock.log`, `2026-12-03/pbx-*`,
`2026-12-03/readme-verify/`, and the edit scripts
`readme-edit.py`, `agents-edit.py`, `changelog-edit.py`, `todo-edit.py`.
Key files: `tests/stalwart-e2e.nix` (M14 subtest), `README.md`,
`AGENTS.md`, `CHANGELOG.md`, `docs/DOMAIN_LANGUAGE.md`, `TODO_LIST.md`.
