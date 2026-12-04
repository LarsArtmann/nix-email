# 2026-12-03 11:13 CET - Full session status + self-review: bind-e2e CLI-2.0 assertion fixed (VM 8 of 8 green locally, unpushed), SystemNix contract break proven and open, docs pass not started, this session ran as two instances

Scope line - what this report covers: the continuation of the
"make everything superbly up to date" work after the 06:51 report: the
host-side parser dry-run, the VM battery on the new vendor train, the
root cause and fix of the one red VM check, the CI log triage, the
SystemNix consumer-contract eval, the parsedmarc 11.3.0 IP-DB cache
source read, and this session's own failures. It SUPERSEDES
`2026-12-03_10-35_vm-battery-6of7-green-bind-e2e-cli2-assertion-red-systemnix-contract-break.md`:
that file was written by a SECOND INSTANCE of this same session (same
transcripts, same findings, stopped at 10:35); this one adds the 45
minutes after it.

**Created:** 2026-12-03 11:13 CET · Crush session (glm-5.4), resumed on
the "superbly up to date" task · backlog basis: this session's tool
transcripts and the logs under `~/cache/nix-email-logs/`.

State at authoring time, all measured: `date` = Thu Dec 3 11:13:10 AM
CET 2026; HEAD `7dd8387` (10:52:16, the daemon's commit of this
session's bind-e2e fix), `master...origin/master [ahead 3]` (unpushed
since 10:44: `39e7acb`, `668b479`, `7dd8387`); origin/master `cacfcbb`;
newest CI run `47061316742` (on `cacfcbb`) = `failure` at step "Run nix
flake check (eval contract + VM tests)", one real cause (a) 5; working
tree: one file modified by ANOTHER session
(`docs/status/2026-12-03_10-30_buildflow-dprint-excludes-dead-archive-restored-status-self-review.md`),
nothing of mine uncommitted.

## a) FULLY DONE

1. **The 06:51 report was formatted and linted.** `nix fmt` on that one
   file EXIT 0, `check-md-table-pipes.sh` EXIT 0,
   `check-md-list-markers.sh` EXIT 0 (path passed explicitly), 455 lines
   and all seven sections intact. Daemon-committed in `d8f50ab`.
2. **Host-side parser dry-run, parsedmarc 11.3.0: GREEN on all four
   fetchurl fixtures** (the AGENTS.md rule before any parsedmarc VM
   run): aggregate `.xml.zip` plus the domain.de, netease and linkedin
   failure reports, each EXIT 0, `parsedmarc_version` 11.3.0. The three
   `arrival_date_utc` values the VM test asserts are reproduced exactly
   (`2018-10-01 09:20:27`, `2018-09-28 08:48:42`, `2019-04-30
   02:09:00`). Logs: `~/cache/nix-email-logs/2026-12-03/host-parse-*`.
3. **README version lockstep is green.** The status block was authored
   by the concurrent BuildFlow session (not by me, see d) 5); I
   verified it: `check-readme-versions.py --stalwart 1.2.2
   --parsedmarc 11.3.0` EXIT 0, both flake checks
   (`readme-version-lockstep`, `-fires`) EXIT 0, `nix fmt -- . --check`
   EXIT 0, pipe, list and anchor gates EXIT 0. CI agrees: no lockstep
   line in the failed step of run 47061316742.
4. **VM battery on the 1.2.2 / 11.3.0 train, measured twice with
   identical verdicts** (a repo-tree driver from 07:43:46 and a
   snapshot driver from 07:44:55; the `git archive` snapshot of
   `d24a356` has the byte-identical `stalwart-e2e` drvPath as the repo
   tree). GREEN: `stalwart-e2e`, `stalwart-e2e-v1` (432 s),
   `stalwart-migrate-1x-e2e` (196 s), `parsedmarc-e2e`,
   `stalwart-migrate-e2e` (179 s), `deliverability-e2e`; with
   `stalwart-relay-e2e` (green 2026-12-02) that is 7 of 8. RED at
   07:55: `stalwart-bind-e2e` (91 s). `stalwart-e2e`,
   `parsedmarc-e2e` and `deliverability-e2e` were cache hits for BOTH
   drivers (built before 07:43 by a process this session did not
   start).
5. **Root cause of the red, confirmed on CI.** The provision log prints
   `✓ Upserted Certificate (1 object)`: `stalwart-cli` 2.0.1 (the
   `c555305` pin) capitalises the verb and adds the count, while
   `tests/stalwart-bind-e2e.nix` asserted the 1.0.x spelling
   `grep -q 'upserted Certificate'`. The Certificate upsert itself
   works. CI run 47061316742 fails on the same derivation
   (`gccfvb1v…`) and the same assertion. That CI log ALSO carries the
   known infra noise (`GitHub API error ... ResourceExhausted ... rate
   limit exceeded`, `substituter ... is disabled`, HTTP 418) stacked on
   top - two causes in one run, the AGENTS.md trap.
6. **The red is FIXED and verified locally.** The assertion is now
   dialect-tolerant (`grep -qi 'upserted Certificate'`, covering the
   1.0.x and the 2.0.x spelling) with a comment that cites the
   transcript. Rebuild EXIT 0 (95.6 s), all 7 subtests finished, 0
   failures - the four subtests the old run never reached (management
   API on the dedicated bind, restart without re-provision, journal
   config errors, foreign-responder guard) are green on 1.2.2.
   Daemon-committed: `7dd8387` (`tests/stalwart-bind-e2e.nix`, +6/-2).
   So the local state is VM 8 of 8 green on the new train.
7. **CLI-output assertion sweep across the suite.** Exactly ONE grep in
   13 test files depends on the CLI's human-readable output (the one
   fixed in item 6). No test greps `Updated`, `Reconciled`, `Created`,
   `Removed` or `Done:` from an apply log; the neighbouring
   `answering at http://127.0.0.1:8080` line is the wrapper's own
   `stalwart-provision` message, not CLI output.
8. **Lints after the fix:** `vm-test-lint`, `statix-lint`, `text-gates`
   and `readme-version-lockstep` all EXIT 0 on the edited tree.
9. **Transcripts rescued with `nix log`** (nothing left in `/tmp`):
   `parsedmarc-e2e` 2276 lines, `stalwart-e2e` 3717, `stalwart-e2e-v1`
   3652, the red `stalwart-bind-e2e` 2337, plus the green bind rerun
   log. All under `~/cache/nix-email-logs/`.
10. **SystemNix consumer-contract break PROVEN.** In SystemNix:
    `nix build .#checks.x86_64-linux.nix-email-contract --override-input
    nix-email /home/lars/projects/nix-email --no-write-lock-file` =
    EXIT 1, `error: attribute 'authUsername' missing` at
    `tests/test-nix-email.nix:177`. Cause: for Stalwart >= 1.2.2 the
    wrapper renders the tagged `auth` object and no longer the flat
    `authUsername` / `authSecret` pair (`modules/mail-server.nix`,
    `relayAuthObject`), and their test reads the flat keys.
    ~~Their lock still pins nix-email `cd0673f`, so THEIR gate is green
    until they float it.~~ WRONG (corrected 2026-12-03 16:33, 16-33 report
    a/3): their lock sits on nix-email `d24a356` - the pre-advance tree,
    which ALREADY contains the relay-auth commit `cc5b520` - and their
    `nix-email-contract` is RED AT THAT LOCK with the same
    `attribute 'authUsername' missing` (measured with `--no-write-lock-file`,
    `~/cache/nix-email-logs/2026-12-03/systemnix-contract-at-own-lock.log`).
    SystemNix floats this repo's master; the pin moves only at their NEXT
    lock update, but the break does not wait for it. Their tree was clean
    before and after (read-only run).
    Log: `~/cache/nix-email-logs/systemnix-contract.log`.
11. **parsedmarc 11.3.0 IP-DB cache logic read at source level**
    (`parsedmarc/utils.py:731-975`): the candidate is
    `$XDG_CACHE_HOME/parsedmarc` (only when absolute) else
    `~/.cache/parsedmarc`; it is refused unless it is an absolute path,
    a real directory (not a symlink), owned by the effective uid, not
    group- or world-writable, and writable; on refusal parsedmarc uses
    `tempfile.mkdtemp` for the run and logs a WARNING ("Not using ...
    for the IP database cache ... downloaded again on every run").

## b) PARTIALLY DONE

1. ~~**Master green: fix in hand, NOT confirmed.** The bind-e2e fix is~~ done — (2026-12-03 - pushed; CI run 47183870003 SUCCESS; the full gate ran, 20-32 a/3)
   ~~committed locally (`7dd8387`) but unpushed (the daemon has not~~
   ~~pushed since about 08:50) and no CI run exists for it. The full~~
   ~~`nix flake check` and `buildflow` have not run on the fixed tree.~~
2. ~~**Consumer compat (the operative doctrine): one half measured.**~~ done — (2026-12-03 - SystemNix measured RED at its own lock (16-33 a/3) + TODO row; pbx 4/4 EXIT 0)
   ~~SystemNix proven broken against this tree (a) 10); the fix lives in~~
   ~~THEIR repo (a version-aware mirror, same precedent as their `host` /~~
   ~~`address` branch) and is neither written nor recorded as a TODO row.~~
   ~~pbx-artmann's four `nix-email-contract*` evals were not run (its~~
   ~~lock sits at nix-email `c1e6c06`, its mail host holds 0.16 by pin,~~
   ~~so by reading it gets the pre-1.2.2 relay branch).~~
3. ~~**IP-DB cache: source facts yes, reproduction no.** The~~ done — (2026-12-03 - 20-32 a/2)
   ~~`parsedmarc-e2e` journal shows only systemd's two start lines for~~
   ~~the unit - no parsedmarc output at all, so neither the predicted~~
   ~~cache warning nor a download-failure warning is on record. The 06:51~~
   ~~item "cache unusable under the sandbox" stays a hypothesis.~~
4. ~~**Concurrency: survived, not managed.** No edit of mine collided~~ done — resolved 2026-12-03 - the lanes stayed separate all day; archived by the docs-health pass
   ~~with the other sessions (I re-read before every edit and dropped my~~
   ~~planned README status-block edit when it appeared from the other~~
   ~~side), but there is no ownership agreement.~~

## c) NOT STARTED

1. ~~TODO_LIST row for the SystemNix break (cross-repo, `repo:~~ done — (2026-12-03 - the TODO_LIST (repo: SystemNix) row with the exact patch)
   ~~SystemNix`) with the exact mirror patch.~~
2. ~~README beyond the status block: the sentence "the VM battery re-run~~ done — (2026-12-03 - README reworked, 16-33 a/4 + 20-32 a/6)
   ~~is in flight" is now stale; the dated "Verified 2026-12-03"~~
   ~~paragraph, the "Stalwart 1.x" and parsedmarc ledger sections, the~~
   ~~runbook's executed entries, the SystemNix pin mention, the two~~
   ~~rule-F spacing findings (README.md:709, :1828).~~
3. ~~CHANGELOG `[Unreleased]`, AGENTS.md, `docs/DOMAIN_LANGUAGE.md`,~~ done — (2026-12-03 - 16-33 a/5-a/7 + 20-32 a/6; the SECURITY.md:57 item was the securitymd date stamp, not a version fact)
   ~~FEATURES.md, ROADMAP.md, CONTRIBUTING.md, SECURITY.md findings.~~
4. ~~TODO_LIST audit (the 06-51 report's LANDED / STALE claims are still~~ done — (2026-12-03 - 16-33 a/8 + header notes; the harvest is this pass)
   ~~unverified) and the harvest of the 06-51, 10-35 and this report's~~
   ~~next-lists.~~
5. ~~`buildflow --max-time 30m` and the full `nix flake check` on the~~ done — (2026-12-03 - 20-32 a/3)
   ~~fixed tree; CI green confirmation.~~
6. ~~Host-side reproduction of the IP-DB cache behaviour under the~~ done — (2026-12-03 - 20-32 a/2)
   ~~unit's environment; a fix only if it reproduces.~~
7. ~~Archival of the rescued transcripts under `docs/probes/`.~~ done — (2026-12-03 - docs/probes/2026-12-03/)
8. ~~Everything the concurrent BuildFlow session owns (the archived~~ done — resolved 2026-12-03 - the BuildFlow lane archived its own 16-58 report; untouched by this lane as agreed
   ~~corridor, `.buildflow.yml`) - untouched by me.~~

## d) TOTALLY FUCKED UP (owned)

1. **This session ran as two instances of the same conversation.** Both
   executed the 06-51 backlog top-down from 07:03 (the 10-35 report
   carries this session's own transcripts and findings), both stalled
   07:58 to 10:30, and the user received two reports for one run. The
   cause is outside my view; the effect is duplicated work and two
   batteries on a machine at load 80-120.
2. **Two VM batteries by accident.** I started one driver from the repo
   tree (07:43:46) and a second from the snapshot (07:44:55) and let
   both finish; logs land in two directories
   (`~/cache/nix-email-logs/` and `.../2026-12-03/`).
3. **I listed the check that would have caught the red, then skipped
   it.** "Check whether any test greps CLI 2.0 output lines" was item
   f/12 of the 06-51 report; I launched the battery first. A one-minute
   grep (item a) 7) would have predicted the bind red before CI burned
   a run.
4. **The SystemNix break is proven for 45 minutes and still has no
   TODO row and no owner hand-off** beyond this text.
5. **Two and a half hours of silence** (07:58 to 10:30), during which
   the user re-sent the same instruction three times.
6. **A wrong assumption about the daemon.** I counted on "commit, then
   push within minutes" (the 05:39 / 06:36 / 07:16 pushes); the fix
   has sat unpushed since 10:52, so CI cannot confirm master green.
7. **A broken helper left behind.** `~/cache/nix-email-logs/host-parse-all.sh`
   failed twice (`nix eval --raw` over a list, EXIT 3); I got the
   result through direct per-fixture calls and left the dead script.
8. **Leftovers outside the repo:** the snapshot directory
   `~/cache/nix-email-snap-2026-12-03` (5.2 MB), 5.7 MB of logs, three
   helper scripts, four fixture store paths realised without a GC
   root. The repo tree carries nothing of mine uncommitted.
9. **The 06:51 report's clock caveat is unverified and probably wrong**
   (found, not corrected): `~/.local/share/crush/projects.json` and
   `hyper.json` were written at 07:09:35 CET, the same minute and
   second as the message stamp that report reads as "Singapore time =
   23:09 CET the day before". A crush-side write at that machine time
   fits a CET stamp far better than an 8-hour offset, but I could not
   reconcile it with that report's `date` 06:51; treat "the machine
   clock is 7.5 h later" as unproven until someone re-checks it.

Nothing destructive happened: no file of another session was edited, no
commit or push by me, SystemNix and pbx-artmann trees untouched, the
only repo change of this session is the 6-line test fix.

## e) WHAT WE SHOULD IMPROVE (method)

1. **One conversation, one instance.** On resume after a gap, check for
   a sibling report or sibling commits before acting; the first
   action is a one-line status to the user.
2. **Grep before the battery.** When a CLI major version moves, grep
   every test for assertions on its human-readable output and align
   them to the new transcript BEFORE the VM tests.
3. **Consumer contract first.** After any change to what the wrapper
   RENDERS, run the SystemNix and pbx-artmann contract evals
   (`--override-input nix-email <tree> --no-write-lock-file`) before
   anything else; it costs about a minute.
4. **One battery, one driver, one log directory:** snapshot with `git
   archive`, prove drvPath parity, run once.
5. **Never rely on daemon timing for a red fix:** state "unpushed"
   until `git rev-list origin/master...HEAD` is `0 0`, and ask for a
   push when a fix waits.
6. **A release-notes hypothesis is not a bug** until a transcript or a
   host-side reproduction shows it (the IP-DB cache item).
7. **Record a finding the minute it is proven** (TODO row + one chat
   line), not in the next report.

## f) Next (ranked, bounded; 1-4 are this session's direct debt)

~~1. Get `7dd8387` onto origin (daemon push, or an owner-authorized~~ done (2026-12-03 - pushed; CI run 47183870003 on `84e1cc6` SUCCESS)
   `git push`) and read the CI run for it; if any VM check is red,
   fix it. Until then master is red on `stalwart-bind-e2e`.
~~2. On the fixed tree: `buildflow --max-time 30m`, then the full~~ done (2026-12-03 - 20-32 a/3: buildflow ran, full `nix flake check` EXIT 0)
   `nix flake check` (never concurrent), logs to `~/cache`, redirect
   never pipe. Read `.buildflow.yml` first (the BuildFlow session added
   14 lines in `cacfcbb`).
~~3. TODO_LIST cross-repo row (`repo: SystemNix`): `tests/test-nix-email.nix`~~ done (2026-12-03 - the TODO_LIST (repo: SystemNix) row exists, exact patch included)
   must mirror the `auth` object for Stalwart >= 1.2.2 (the
   `relay.auth.username` / `relay.auth.secret.filePath` form), same
   precedent as its `host` / `address` branch.
~~4. pbx-artmann: run its four `nix-email-contract*` evals against this~~ done (2026-12-03 - 16-33 a/3: 4/4 EXIT 0)
   tree (override input, no lock write) and record the verdict.
~~5. README: replace "the VM battery re-run is in flight" with the~~ done (2026-12-03 - the README Verified-2026-12-03 paragraph, 16-33 a/4)
   measured result; write the dated "Verified 2026-12-03" paragraph
   from real evals (package versions at `c555305`, option names,
   migration marker/port/dump paths, demo port table, every cited
   `docs/probes/` path).
~~6. README ledger "Stalwart 1.x": `stalwart_1` rename, the relay `auth`~~ done (2026-12-03 - README ledger, 16-33 a/4 + 20-32 a/6)
   object (source citation + relay-e2e date), CLI and migrate from
   the pin, the CLI 2.0 output format (`✓ Upserted Certificate (1
   object)`), role-permission env var, spam-filter rules maintenance;
   parsedmarc section: correct "Do NOT drop that patch" (11.3.0 needs
   no postPatch); runbook executed entries; rule-F spacing at :709 and
   :1828.
~~7. CHANGELOG `[Unreleased]` for everything since `v0.5.0` (pin advance,~~ done (2026-12-03 - 16-33 a/7)
   vendor train, retired vendor copies, relay `auth` dialect, CLI floor
   assertion, migration-assertion gating, module-import-eval truth
   fix, dprint exclude, bind-e2e assertion).
~~8. AGENTS.md: ALL-LATEST version facts, the pin line, the~~ done (2026-12-03 - 16-33 a/5)
   `.config/metadata.yaml` gotcha, the false flake8 E501 rule at :196,
   the nix traps (`config.assertions` is the raw list; `let`-bound
   asserts are dead unless forced), the CLI-output trap, the daemon
   push-cadence caveat.
~~9. `docs/DOMAIN_LANGUAGE.md`: pin rev, "0.16 mail stack" wording,~~ done (2026-12-03 - 16-33 a/6)
   relay auth wording.
~~10. TODO_LIST audit: verify the claimed LANDED rows (L64, L82, L84) and~~ done (2026-12-03 - 16-33 a/8 + the TODO header notes)
    STALE rows (L61, L87, L100, L111) against code and the consumer
    repos before touching them; re-date the header.
~~11. Harvest the 06-51, 10-35 and this report's next-lists into~~ done (2026-12-03 docs-health pass)
    TODO_LIST (harvest-first rule).
~~12. Living-docs audit findings (CONTRIBUTING.md:90 and :179, ROADMAP,~~ done (2026-12-03 - 20-32 a/6)
    FEATURES, SECURITY.md:57) - each checked against the tree first.
~~13. IP-DB cache: run the deployed parsedmarc 11.3.0 host-side with the~~ done (2026-12-03 - 20-32 a/2)
    unit's environment (no `HOME`, no `XDG_CACHE_HOME`, DynamicUser-like
    uid) and see whether the WARNING fires; if yes, add
    `CacheDirectory` + `XDG_CACHE_HOME` with an eval pin and a VM
    assertion from that transcript.
~~14. Verify the `stalwart-cli` 2.0.1 syntax the ledger quotes (`query~~ done (2026-12-03 - 20-32 a/6)
    Tracer`, `delete Tracer --stdin`).
~~15. Archive trimmed transcripts under `docs/probes/2026-12-03/`.~~ done (2026-12-03 - docs/probes/2026-12-03/)
~~16. Trash the `~/cache` leftovers (snapshot dir, dead helper script);~~ done (verified 2026-12-03 - snap dir + dead helper gone; log-dir merge host-side)
    merge the two log directories.
~~17. `scripts/check-deprecated-aliases.py`: re-measure the warnAlias~~ done (2026-12-03 - the export-catalog half: 20-32 a/6; the warnAlias re-measure is the TODO_LIST deprecated-alias-lint hardening backlog row)
    count at `c555305`; `scripts/export-catalog.py`: version refresh +
    selftest + re-export.
~~18. Demo VM smoke on 1.2.2 (`scripts/demo-smoke.py`); aarch64 build~~ done (2026-12-03 - docs/probes/2026-12-03-demo-smoke-1.2.2/ + 20-32 a/4 aarch64)
    proof for `packages.aarch64-linux.stalwart_1`.
~~19. `docs/TELEMETRY.md` and `docs/MONITORING.md` version lines on~~ done (2026-12-03 - 20-32 a/6 dated version notes; the residue is the TODO_LIST 1.2.2 re-verification residue row)
    1.2.2; CardDAV contacts probe re-run (row L81 re-arms).
~~20. Re-run `deliverability-e2e` and `stalwart-relay-e2e` with~~ resolved 2026-12-03 - not needed; the green CI runs are the evidence of record
    `--rebuild` only if their transcripts are needed.
~~21. Annotate the 06-51 report's clock caveat once d) 9 is confirmed.~~ resolved 2026-12-03 - NOT-DO: the d/9 confirmation never landed, so the annotation condition never fired
~~22. SystemNix: float the `nix-email` lock and run their zero-warning~~ routed 2026-12-03 to the TODO_LIST (repo: SystemNix) hand-off row
    verification (their repo, owner nod, question g/1).
~~23. Upstream nixpkgs PR #552103: the migration-assertion gating patch~~ routed 2026-12-03 to the TODO_LIST Upstream PR #552103 migration-assertion patch row
    (owner review).
~~24. pbx-artmann: tell them the 1.x migration rehearsal target moved to~~ routed 2026-12-03 to the TODO_LIST 1.2.x post-upgrade steps row (pbx-artmann hand-off)
    1.2.2 and that CLI 2.0 output changed.
~~25. Keep-or-drop `packages.stalwart-migrate` (equals the pin's).~~ routed 2026-12-03 to the TODO_LIST packages.stalwart-migrate keep-or-drop row
~~26. Docs corridor ritual: 25 overdue reports, 123 historical open~~ done (2026-12-03 docs-health pass)
    items, 7 unharvested items of the 2026-11-18 13-32 report (owned by
    the BuildFlow session - coordinate).
~~27. dprint plugin freshness (json, markdown, dockerfile) and the~~ routed 2026-12-03 to the TODO_LIST markdown plugin offline story row
    GitHub Actions pin audit.
~~28. Bulwark row L80 re-check (nixpkgs#574920, upstream 1.21.x).~~ routed 2026-12-03 to the TODO_LIST Webmail release-train watch (Bulwark) row
~~29. Clean the repo root of stale `result*` symlinks.~~ routed 2026-12-03 to the TODO_LIST Stale result* symlinks row
~~30. Tell project-meta its 4-space `yaml.Marshal` conflicts with dprint~~ resolved 2026-12-03 - project-meta repo lane, outside this repo's backlog
    in formatting-enforced repos.
~~31. A flake check that builds the wrapper toplevel with the stack~~ resolved 2026-12-03 - the throw-probe lives in module-import-eval; the SystemNix-side variant is their lane
    disabled (SystemNix-side variant of the throw-probe).
~~32. `docs/INBOXCLEAN.md` re-verify if the demo smoke shows changes.~~ done (2026-12-03 - JMAP shape UNCHANGED per docs/probes/2026-12-03-demo-smoke-1.2.2/)
~~33. Release decision `v0.6.0` (CHANGELOG cut, tag, GitHub release) -~~ routed 2026-12-03 to ROADMAP open question 11
    owner, question g/3.
~~34. `renovate.json`: dead config, drop or install (owner).~~ routed 2026-12-03 to the TODO_LIST Renovate install-or-drop row (C19)
~~35. Owner decisions parked: C39, C42, C44, C54, C18, C19, C22, the~~ routed 2026-12-03 to the TODO_LIST ratification-sitting row
    demo.qcow2 history purge, the ratification sitting.
~~36. SystemNix catalog description sync for the wrapper (their repo).~~ routed 2026-12-03 to the TODO_LIST SystemNix description-sync cadence row

## g) Questions for the owner (cannot be self-answered)

1. ~~**SystemNix:** may I edit `tests/test-nix-email.nix` there (the
   version-aware `auth` mirror, forward-compatible with their current
   lock) and float their `nix-email` lock, or does SystemNix stay with
   its own session? Their gate is green today only because their lock
   still pins `cd0673f`.~~ done (2026-12-03 docs-health pass - routed to
   the TODO_LIST SystemNix hand-off row). WRONG (corrected 2026-12-03 16:33, 16-33
   report a/3): their lock is nix-email `d24a356` and their
   `nix-email-contract` is RED at that lock (`attribute 'authUsername'
   missing`) - the hand-off row sits in TODO_LIST (`repo: SystemNix`).
   done (2026-12-03 - routed to the TODO_LIST (repo: SystemNix) hand-off
   row; the green-at-cd0673f claim is the inline correction above).
2. ~~**Pushing:** the bind-e2e fix is committed but unpushed since~~ done — answered by events - master was pushed the same day (the 20-32 header) and CI is green (2026-12-03)
   ~~10:52. May I `git push` master myself when a red-fix commit waits on~~
   ~~the daemon, or must CI wait for the daemon every time?~~
3. ~~**Sessions:** this conversation ran as two instances, and a third~~ done — the instances are gone; this docs-health pass ran single-instance and owns the corridor (2026-12-03)
   ~~session (started 06:36:44) owns the BuildFlow / archived-corridor~~
   ~~lane. Which instance do you see, should I stay the owner of the~~
   ~~upgrade lane (tests, consumer contracts, README / CHANGELOG /~~
   ~~AGENTS / TODO passes), and will you close the duplicate?~~

---

Evidence paths: CI run 47061316742 (`gh run view --log-failed`, saved
as `~/cache/nix-email-logs/ci-47061316742-failed.log`); logs and
transcripts under `~/cache/nix-email-logs/` and
`~/cache/nix-email-logs/2026-12-03/` (`battery-status.txt`,
`vm-battery-summary.log`, `vm-stalwart-bind-e2e-fix.log`,
`lints-after-bind-fix.log`, `transcript-*.log`, `host-parse-*`,
`systemnix-contract.log`, `lockstep.log`). Key files:
`tests/stalwart-bind-e2e.nix` (the fixed assertion, line 262),
`modules/mail-server.nix` (`relayAuthObject` branch, lines 856-863 and
1449-1468), SystemNix `tests/test-nix-email.nix:177`, parsedmarc
11.3.0 `parsedmarc/utils.py:731-975`.
