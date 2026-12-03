# 2026-12-03 10:35 CET - Session status + self-review: VM battery 6 of 7 green on the 1.2.2 train, master red on ONE stale CLI-2.0 assertion, SystemNix contract break proven

Scope line - what this report covers: the resumed session of the
"make everything superbly up to date" work (started 07:03 CET on the
06:51 report's backlog, asked to keep going, then asked for this status
and to wait): the host-side parser dry-run, the VM battery on the new
vendor train, the consumer-contract check, and this session's own
failures. Everything below is measured in this session or quoted from
its logs; nothing is carried over unverified from the 06:51 report.

**Created:** 2026-12-03 10:35 CET · Crush session (glm-5.4), resumed on
the "superbly up to date" task · backlog basis: this session's tool
transcripts plus the 06:51 report it resumed from.

State at authoring time, all measured: `date` = Thu Dec 3 10:35:40 AM
CET 2026; `git status` clean, `master...origin/master` in sync; HEAD
`cacfcbb` (07:56:21, not this session); newest CI run 47061316742 on
`cacfcbb` = `failure`, failing step `nix flake check`, failing
derivation `vm-test-run-stalwart-bind-e2e`, assertion `grep -q
'upserted Certificate' /tmp/provision.log` - the same derivation hash
(`gccfvb1v…`) and the same assertion as this session's local battery.
The `readme-version-lockstep` failure is GONE from the CI log (no such
line in the failed-step output): master is red for exactly one reason.

WALL-CLOCK GAP, owned: this session's tool outputs stop at about 07:58
CET and resume at 10:30 CET, two and a half hours with no action and no
message to the user, who had to re-send the same instruction three
times. The cause is not known to me (no crash in my transcript).

## a) FULLY DONE

1. **The 06:51 status report was formatted and linted.** `nix fmt` on
   that one file EXIT 0, `check-md-table-pipes.sh` EXIT 0,
   `check-md-list-markers.sh` EXIT 0 (path passed explicitly), 455
   lines and all seven sections intact after the formatter pass. It is
   in the tree now (the daemon committed it in `d8f50ab`, 07:37:55,
   "2 changed file(s)", alongside the README status block).
2. **Host-side parser dry-run for parsedmarc 11.3.0 - GREEN on all four
   fetchurl fixtures** (AGENTS.md rule before any parsedmarc VM run):
   `scripts/host-parse-fixture.py` on the aggregate `.xml.zip`, the
   domain.de, netease and linkedin failure reports, each EXIT 0 with
   `parsedmarc_version` 11.3.0 and `report_type` aggregate / failure.
   The three `arrival_date_utc` values the VM test asserts are
   reproduced exactly: `2018-10-01 09:20:27`, `2018-09-28 08:48:42`,
   `2019-04-30 02:09:00`. Evidence:
   `~/cache/nix-email-logs/2026-12-03/host-parse-*.{json,log}`.
3. **README version lockstep verified green** on the README as it
   stands (the status block was authored by the CONCURRENT session, not
   by me - see d) 4): `check-readme-versions.py --stalwart 1.2.2
   --parsedmarc 11.3.0` EXIT 0; `nix build` of `readme-version-lockstep`
   and `readme-version-lockstep-fires` EXIT 0; `nix fmt -- . --check`
   EXIT 0; pipe, list and anchor gates EXIT 0. CI agrees (no lockstep
   line in the failed step).
4. **VM battery on the new train: 6 of 7 green.** Run on a fixed
   `git archive` snapshot of `d24a356` whose `stalwart-e2e` drvPath is
   byte-identical to the repo tree's (parity proven before launch), so
   the results are the repo's results:
   - real runs: `stalwart-e2e-v1` EXIT 0 (432 s),
     `stalwart-migrate-1x-e2e` EXIT 0 (196 s), `stalwart-migrate-e2e`
     EXIT 0 (179 s);
   - cache hits (built by someone else before 07:43, EXIT 0 in under
     10 s each): `stalwart-e2e`, `parsedmarc-e2e`, `deliverability-e2e`;
   - RED: `stalwart-bind-e2e` EXIT 1 (91 s) - see a) 5.
     Together with `stalwart-relay-e2e` (green 2026-12-02) that is 7 of
     8 VM checks green on the 1.2.2 / 11.3.0 train.
5. **Root cause of the one red, identified and confirmed on CI.** The
   transcript prints the provision log line `✓ Upserted Certificate (1
   object)` - `stalwart-cli` 2.0.1 capitalises the verb and adds the
   count - while `tests/stalwart-bind-e2e.nix` asserts the 1.0.14
   spelling, `grep -q 'upserted Certificate'`. The feature works (the
   Certificate object is upserted); the assertion is stale against the
   CLI's new human-readable format. The test aborts at its first
   failure, so its LATER assertions were never reached and are
   unchecked. CI run 47061316742 fails on the identical assertion.
   The test file is unchanged between `d24a356` and HEAD.
6. **Consumer contract break proven (SystemNix).**
   `nix build .#checks.x86_64-linux.nix-email-contract --override-input
   nix-email /home/lars/projects/nix-email --no-write-lock-file` in
   SystemNix: EXIT 1, `error: attribute 'authUsername' missing` at
   `tests/test-nix-email.nix:177`. Cause is this work's relay change:
   for Stalwart >= 1.2.2 the wrapper renders `auth = { "@type" =
   "Basic"; username; secret = { File, filePath } }` and no longer the
   flat `authUsername` / `authSecret` pair (`modules/mail-server.nix`,
   the `relayAuthObject` branch), and SystemNix's contract test reads
   the flat keys. Their lock still pins nix-email `cd0673f`, so THEIR
   gate is green until they float it. SystemNix's tree was clean before
   and after my run (their `flake.lock` untouched). Evidence:
   `~/cache/nix-email-logs/systemnix-contract.log`.
7. **Transcripts rescued.** `nix log` recovered the build logs of the
   tests this session did not execute: `parsedmarc-e2e` (2276 lines),
   `stalwart-e2e` (3717), `stalwart-e2e-v1` (3652) and the failing
   `stalwart-bind-e2e` (2337), all under
   `~/cache/nix-email-logs/2026-12-03/` - nothing was left in `/tmp`.
8. **IP-DB cache hypothesis NOT confirmed.** The 06:51 report predicted
   a parsedmarc 11.3.0 warning about the IP-DB cache path under the
   unit sandbox. A grep of the `parsedmarc-e2e` transcript for
   `xdg`, `ip.?db`, `maxmind`, `cache`, `temp` finds only kernel lines
   - no parsedmarc warning. The VM has no egress, so the cache path may
     simply never be exercised there. Item c/5 of the 06:51 report is
     therefore a hypothesis without a transcript, and no VM assertion
     can be written for it yet.

## b) PARTIALLY DONE

1. ~~**Master green: not reached.** The lockstep red is fixed (by the~~ done — (2026-12-03 - pushed; CI run 47183870003 on `84e1cc6` SUCCESS)
   ~~concurrent session's README edit, verified by me), but CI is red on~~
   ~~the `stalwart-bind-e2e` assertion. The fix is a one-line assertion~~
   ~~change plus a re-run; not done.~~
2. ~~**VM battery: 7 of 8 green**, one red (a) 5).~~ done — (2026-12-03 - 11-13 a/6: bind-e2e fixed, 8/8 green locally)
3. ~~**Consumer compat (the operative doctrine): one half measured.**~~ done — (2026-12-03 - SystemNix measured RED at its own lock d24a356 (16-33 a/3, TODO row); pbx 4/4 EXIT 0)
   ~~SystemNix proven broken against this tree, fix not written, not~~
   ~~recorded in TODO_LIST. pbx-artmann not run: its lock already sits~~
   ~~at nix-email `c1e6c06` and its mail host holds 0.16 by pin (so the~~
   ~~relay branch it gets is the pre-1.2.2 one by reading), but none of~~
   ~~its four `nix-email-contract*` evals were executed by me.~~
4. ~~**Concurrency: survived, not managed.** A concurrent crush session~~ done — resolved 2026-12-03 - ownership settled by events; both lanes archived by the docs-health pass
   ~~is active in this repo (two crush processes with this cwd, started~~
   ~~06:36:44 and 06:37:05; at 10:35 it ran `nix flake check --no-build`~~
   ~~and a `docsFreshness` build that I did not start). It authored~~
   ~~`d24a356`, `d8f50ab` and `cacfcbb`. No edit of mine collided with~~
   ~~it, but only because I re-read before every edit and abandoned my~~
   ~~planned README edit when I saw it was already done - there is no~~
   ~~agreement on who owns which file.~~

## c) NOT STARTED

1. ~~The `stalwart-bind-e2e` fix itself and the sweep for the same~~ done — (2026-12-03 - `7dd8387` + the 11-13 a/7 sweep)
   ~~assertion class in the other tests (CLI 2.0.1 output lines).~~
2. ~~A TODO_LIST row for the SystemNix break (cross-repo, `repo:~~ done — (2026-12-03 - the TODO_LIST (repo: SystemNix) row)
   ~~SystemNix`).~~
3. ~~README beyond the status block: the dated "Verified 2026-12-03"~~ done — (2026-12-03 - README reworked, 16-33 a/4 + 20-32 a/6)
   ~~paragraph, the "Stalwart 1.x" and parsedmarc ledger sections, the~~
   ~~runbook's executed entries, the two rule-F spacing findings.~~
4. ~~CHANGELOG `[Unreleased]`, AGENTS.md, `docs/DOMAIN_LANGUAGE.md`.~~ done — (2026-12-03 - 16-33 a/5-a/7; FEATURES/ROADMAP/TELEMETRY/MONITORING by 20-32 a/6)
5. ~~TODO_LIST audit (the 06:51 report's LANDED / STALE claims are still~~ done — (2026-12-03 - 16-33 a/8 + the TODO header notes)
   ~~unverified) and the harvest of both reports' next-lists.~~
6. ~~`buildflow` and the full `nix flake check` (only the per-check~~ done — (2026-12-03 - 20-32 a/3)
   ~~battery ran).~~
7. ~~Transcripts for `deliverability-e2e` and `stalwart-relay-e2e` (both~~ done — resolved 2026-12-03 - not needed; the green CI runs are the evidence of record
   ~~cache hits, no log kept) and archival of evidence under~~
   ~~`docs/probes/`.~~
8. ~~Everything else on the 06:51 report's list that the concurrent~~ done — resolved 2026-12-03 - the 06-51 list is fully verdicted in that report's archive
   ~~session did not touch (unknown which - `cacfcbb`'s content was read~~
   ~~as a stat only).~~

## d) TOTALLY FUCKED UP (owned)

1. **The SystemNix contract break.** The relay `auth` dialect change
   went to master on 2026-12-02 without the consumer-contract eval,
   although the 06:51 report's own first method lesson was "verify the
   consumer contract before the daemon can push". This session proved
   the break in about a minute; it had not been run before the push.
2. **Two and a half hours of silence** (see the gap note above).
3. **I listed the check that would have caught the red, then skipped
   it.** "Check whether any test greps CLI 2.0 output lines" was item
   f/12 of the 06:51 report; I launched the VM battery first. A
   one-minute grep of the tests for CLI-output assertions would have
   predicted `stalwart-bind-e2e` before the README went green and
   before CI burned a run.
4. **I kept executing the same checklist as the concurrent session.**
   I detected it at about 07:45 and still worked the list top-down
   (README, battery), the same order it works. No damage, but the
   README status block, the un-red of the lockstep, was done by it,
   not by me, and the battery ran twice on a machine at load 80-120.
5. **Two VM batteries by accident.** I started one driver from the
   repo tree (07:43) and a second from the snapshot (07:44) and let
   both run to the end; their logs land in two different directories
   (`~/cache/nix-email-logs/` and `.../2026-12-03/`).
6. **A broken helper, twice.** `host-parse-all.sh` failed on `nix eval
   --raw` over a list (EXIT 3); my patch of it failed too. I got the
   result through direct per-fixture calls instead and left the dead
   script and its failed log in `~/cache`.
7. **No TODO row, no chat status for two new findings** (the SystemNix
   break, the CLI-2.0 assertion class) until this report.
8. **Leftovers outside the repo:** the snapshot directory
   `~/cache/nix-email-snap-2026-12-03`, three helper scripts, four
   fixture store paths realised without a GC root. The repo tree is
   clean; nothing leaked into it.

Nothing destructive happened: no file of another session was edited,
no commit was made by me, SystemNix's and pbx-artmann's trees are
untouched.

## e) WHAT WE SHOULD IMPROVE (method)

1. **Consumer contract first.** After any change to what the wrapper
   RENDERS, run the SystemNix and pbx-artmann contract evals with
   `--override-input nix-email <tree> --no-write-lock-file` before
   anything else. It costs about a minute and it is the operative
   compat doctrine of this flake.
2. **Grep before the battery.** When a CLI's major version moves, grep
   every test for assertions on its human-readable output and align
   them to the new transcript BEFORE running the VM tests.
3. **On detecting a concurrent session: switch to disjoint work at
   once** (tests and consumer contracts here; docs corridor there) and
   say so in chat. Two agents on one checklist is the worst split.
4. **One battery, one driver, one log directory.** Snapshot the tree
   with `git archive`, prove drvPath parity, run once.
5. **Never go silent.** On any resume after an unexplained gap, the
   first action is a one-line status to the user, then work.
6. **A hypothesis from release notes is not a bug** until a transcript
   or a host-side reproduction shows it (the IP-DB cache item).
7. **Record a finding the minute it is proven** (TODO row + one chat
   line), not in the next report.

## f) Next (ranked, bounded; 1-6 are this session's direct debt)

~~1. Fix `tests/stalwart-bind-e2e.nix`: assert the CLI 2.0.1 line the~~ done (2026-12-03 - `7dd8387`)
   transcript prints (`Upserted Certificate`), walk the REST of that
   test for the same class, rebuild the check
   (`nix build .#checks.x86_64-linux.stalwart-bind-e2e -L`), then
   confirm master green (`gh run list`). It is the only red.
~~2. Sweep all tests for CLI-output assertions (`upserted`, `Updated`,~~ done (2026-12-03 - 11-13 a/7: exactly one CLI-output grep)
   `Reconciled`, `Created`, `Removed`, `Done:`) against the recovered
   transcripts of the six green tests, so the next CLI bump cannot
   repeat item 1.
~~3. Record the SystemNix break as a cross-repo TODO_LIST row (`repo:~~ done (2026-12-03 - the TODO_LIST (repo: SystemNix) row exists)
   SystemNix`): `tests/test-nix-email.nix` must mirror the `auth`
   object for Stalwart >= 1.2.2, same precedent as its `host` /
   `address` mirror.
~~4. Run pbx-artmann's four `nix-email-contract*` evals against this~~ done (2026-12-03 - 16-33 a/3: pbx 4/4 EXIT 0)
   tree (override input, no lock write).
~~5. Replace the README sentence "the VM battery re-run is in flight"~~ done (2026-12-03 - the README Verified-2026-12-03 paragraph, 16-33 a/4)
   with the measured result once item 1 is green; then write the dated
   "Verified 2026-12-03" paragraph from real evals.
~~6. Trash the leftovers of d) 8; merge the two log directories.~~ done (verified 2026-12-03 - the snap dir + dead helper are gone; the log-dir merge is host-side housekeeping)
~~7. README ledger "Stalwart 1.x": `stalwart_1` rename, relay `auth`~~ done (2026-12-03 - README ledger, 16-33 a/4 + 20-32 a/6)
   object, CLI / migrate from the pin, the CLI 2.0 output-format
   change; correct the parsedmarc "Do NOT drop that patch" bullet.
~~8. CHANGELOG `[Unreleased]` for everything since `v0.5.0`.~~ done (2026-12-03 - 16-33 a/7)
~~9. AGENTS.md: ALL-LATEST version facts, the pin line, the~~ done (2026-12-03 - 16-33 a/5)
   `.config/metadata.yaml` gotcha, the false flake8 rule, the two nix
   traps (`config.assertions` is the raw list; `let`-bound asserts are
   dead unless forced), the CLI-output trap.
~~10. `docs/DOMAIN_LANGUAGE.md`: pin rev, "0.16 mail stack" wording,~~ done (2026-12-03 - 16-33 a/6)
    relay auth wording.
~~11. TODO_LIST audit: verify the claimed LANDED rows (L64, L82, L84)~~ done (2026-12-03 - 16-33 a/8 + the TODO header notes)
    and STALE rows before touching them; re-date the header.
~~12. Harvest both reports' next-lists into TODO_LIST.~~ done (2026-12-03 docs-health pass)
~~13. Living-docs audit findings (CONTRIBUTING.md:90 and :179, ROADMAP,~~ done (2026-12-03 - 20-32 a/6)
    FEATURES, SECURITY.md:57) - each checked against the tree first.
~~14. IP-DB cache: reproduce parsedmarc 11.3.0's cache-path behaviour~~ done (2026-12-03 - 20-32 a/2)
    host-side under the unit's sandbox; fix only if it reproduces.
~~15. `buildflow --max-time 30m`, then the full `nix flake check`~~ done (2026-12-03 - 20-32 a/3)
    (never concurrent), then CI green.
~~16. Read what `cacfcbb` did to `.buildflow.yml` (+14 lines) and to the~~ done (2026-12-03 - read by the later passes; the dprint-format re-enable is 16-58 a/11)
    22 archived-corridor files before touching BuildFlow config or the
    corridor.
~~17. Agree ownership with the concurrent session (docs corridor versus~~ resolved 2026-12-03 - ownership settled by events; this corridor is archived by the docs-health pass
    tests / consumer contracts).
~~18. Archive the evidence under `docs/probes/` (the recovered~~ done (2026-12-03 - docs/probes/2026-12-03/ + the flood CI transcript, 20-32 a/1)
    transcripts).
~~19. Re-run `deliverability-e2e` and `stalwart-relay-e2e` with~~ resolved 2026-12-03 - not needed; the green CI runs are the evidence of record
    `--rebuild` only if their transcripts are needed.
~~20. Verify the `stalwart-cli` 2.0.1 syntax the ledger quotes~~ done (2026-12-03 - 20-32 a/6: proven by the green migrate-1x rehearsal)
    (`query Tracer`, `delete Tracer --stdin`).
~~21. Demo VM smoke on 1.2.2 (`scripts/demo-smoke.py`).~~ done (2026-12-03 - docs/probes/2026-12-03-demo-smoke-1.2.2/: five legs PASS)
~~22. CardDAV contacts probe re-run on 1.2.2.~~ done (2026-12-03 - docs/probes/2026-12-03-demo-smoke-1.2.2/carddav-probe-1.2.2-trimmed.log: 17/18)
~~23. `scripts/check-deprecated-aliases.py` floor re-measure at~~ routed 2026-12-03 to the TODO_LIST deprecated-alias-lint hardening backlog row
    `c555305`; `scripts/export-catalog.py` version refresh + selftest.
~~24. SystemNix: float the `nix-email` lock and run their zero-warning~~ routed 2026-12-03 to the TODO_LIST (repo: SystemNix) hand-off row
    verification (their repo, owner nod).
~~25. Docs corridor ritual: 25 overdue reports, 123 historical open~~ done (2026-12-03 docs-health pass)
    items.
~~26. Release decision `v0.6.0` (owner).~~ routed 2026-12-03 to ROADMAP open question 11
~~27. dprint plugin freshness (json, markdown, dockerfile) and the~~ routed 2026-12-03 to the TODO_LIST markdown plugin offline story row
    GitHub Actions pin audit.
~~28. Bulwark row L80 re-check.~~ routed 2026-12-03 to the TODO_LIST Webmail release-train watch (Bulwark) row
~~29. `docs/TELEMETRY.md` and `docs/MONITORING.md` version lines on~~ done (2026-12-03 - 20-32 a/6 dated version notes; the series diff is the TODO_LIST 1.2.2 re-verification residue row)
    1.2.2.
~~30. Upstream nixpkgs PR #552103: the migration-assertion gating patch~~ routed 2026-12-03 to the TODO_LIST Upstream PR #552103 migration-assertion patch row
    (owner review).
~~31. pbx-artmann: tell them the 1.x migration rehearsal target moved to~~ routed 2026-12-03 to the TODO_LIST 1.2.x post-upgrade steps row (pbx-artmann hand-off)
    1.2.2.
~~32. Keep-or-drop `packages.stalwart-migrate` (equals the pin's).~~ routed 2026-12-03 to the TODO_LIST packages.stalwart-migrate keep-or-drop row
~~33. Clean the repo root of stale `result*` symlinks.~~ routed 2026-12-03 to the TODO_LIST Stale result* symlinks row
~~34. aarch64 build proof for `packages.aarch64-linux.stalwart_1`.~~ done (2026-12-03 - 20-32 a/4)
~~35. `docs/INBOXCLEAN.md` re-verify if the demo smoke shows changes.~~ done (2026-12-03 - JMAP shape UNCHANGED per docs/probes/2026-12-03-demo-smoke-1.2.2/)
~~36. SystemNix catalog description sync for the wrapper (their repo).~~ routed 2026-12-03 to the TODO_LIST SystemNix description-sync cadence row
~~37. Tell project-meta its 4-space `yaml.Marshal` conflicts with dprint.~~ resolved 2026-12-03 - project-meta repo lane, outside this repo's backlog
~~38. `renovate.json`: dead config, drop or install (owner).~~ routed 2026-12-03 to the TODO_LIST Renovate install-or-drop row (C19)
~~39. Owner decisions parked: C39, C42, C44, C54, C18, C19, C22, the~~ routed 2026-12-03 to the TODO_LIST ratification-sitting row
    demo.qcow2 history purge, the ratification sitting.
~~40. A flake check that builds the wrapper toplevel with the stack~~ resolved 2026-12-03 - the throw-probe lives in module-import-eval; the SystemNix-side variant is their lane
    disabled (SystemNix-side variant of the throw-probe).

## g) Questions for the owner (cannot be self-answered)

1. ~~**SystemNix:** may I edit `tests/test-nix-email.nix` (the~~ done — routed 2026-12-03 to the TODO_LIST (repo: SystemNix) hand-off row
   ~~version-aware `auth` mirror) and float their `nix-email` lock, or~~
   ~~does SystemNix stay with its own session? Their gate is green today~~
   ~~only because their lock still pins `cd0673f`.~~
2. ~~**The concurrent session in this repo** (the two crush processes~~ done — resolved 2026-12-03 - the lanes stayed separate; both archived by the docs-health pass
   ~~started 06:36 / 06:37, author of `d24a356`, `d8f50ab`, `cacfcbb`):~~
   ~~is it yours, and who owns README, CHANGELOG and TODO_LIST - should I~~
   ~~stay on tests and consumer contracts only?~~
3. ~~**Release:** cut `v0.6.0` as soon as master is green, or hold until~~ done — routed 2026-12-03 to ROADMAP open question 11
   ~~pbx-artmann's 0.16 to 1.x migration is done?~~

---

Evidence paths: CI run 47061316742 (`gh run view --log-failed`), local
logs and transcripts under `~/cache/nix-email-logs/` and
`~/cache/nix-email-logs/2026-12-03/` (`battery-status.txt`,
`vm-battery-summary.log`, `transcript-*.log`, `host-parse-*`,
`systemnix-contract.log`, `lockstep.log`, `fmt-check.log`). Key files:
`tests/stalwart-bind-e2e.nix` (stale assertion),
`modules/mail-server.nix` (`relayAuthObject` branch),
SystemNix `tests/test-nix-email.nix:177`.
