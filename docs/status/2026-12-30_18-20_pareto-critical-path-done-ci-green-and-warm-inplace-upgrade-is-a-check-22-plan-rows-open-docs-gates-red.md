# Status 2026-12-30 18:20: the Pareto plan's critical path is done, origin CI is green and warm, the in-place 1.x upgrade is a check; 22 plan rows are open and the docs battery is red

_Scope line._ **Verified here:** `date` (2026-12-30 18:20:53 CET, re-read
18:33:30); `git rev-parse --short HEAD` (`4363592`);
`git rev-list --left-right --count origin/master...HEAD` after `git fetch
origin` (`0 0`); `git status --short` (empty). CI by `gh run list` and
by the job and step tables of runs `52664697200` (`a835c95`), `52694993876`
(`2507bac`), `52757260242` (`7a5e204`), `52771552709` (`2a5da3d`),
`52779083752` (`10269d7`) and `52781777679` (`4363592`): all six
`success`; the logs of `52694993876` and `52771552709` read line by
line (copies under `~/.cache/nix-email-plan/`, not committed). Locally,
with logs in the same directory: `nix build
.#checks.x86_64-linux.stalwart-upgrade-e2e -L --no-link` (EXIT 1 in 25 s
on the first cut, the plan validator; EXIT 0 on the second, 2 min 41 s,
the VM script 147.88 s); the derivation of `stalwart-migrate-1x-e2e`
before and after the IMAP probe moved into `tests/common.nix`
(`nix eval` of `.drvPath` at `7a5e204` and at HEAD: the same
`z01af2iiz3v7qvf821avvwcwc7k09w7y` path); `nix fmt -- . --check` (EXIT 0
before every push), `nix build .#checks.x86_64-linux.text-gates` (EXIT 0
before every push), `check-set-lockstep`, `vm-test-lint`, `statix-lint`,
`readme-version-lockstep` and `-fires` (EXIT 0),
`scripts/check-inventory.sh` (EXIT 0), `scripts/check-check-set-drift.sh`
(EXIT 0), `python3 scripts/check-md-anchors.py` (EXIT 0, 187 files), the
ruff floor over the tracked Python files (EXIT 0). `docs-gates cadence .`
(EXIT 1, ARCHIVE-OVERDUE) and `docs-gates freshness . --audit-all`
(EXIT 1, 25 unharvested items). `git diff --stat 2507bac..HEAD -- modules
pkgs default.nix flake.nix` is empty. **NOT verified here:** the full
`nix flake check` was not run on this host in this stretch (the six
origin runs are the proof; the last local full gate is the one of the
2026-12-29 14:04 report); `buildflow` was not run; the five consumer
contracts were not re-run (nothing the wrapper renders changed since
`2507bac`, see the empty diff above); FEATURES.md was not checked for the
new check; the fleet hosts (SystemNix, pbx-artmann) were not read; the
demo disk was not drilled; the state of the 30 plan rows in section (c)
is read from the plan's execution log, not re-audited task by task; the
numbers in (d) item 1 are a single `--audit-all` run at 18:25, and this
report's own two TODO rows were added after it.

**The session this report covers.** The execution of the 2026-12-29
Pareto plan (`docs/planning/2026-12-29_22-17_SUPERB-ci-that-finishes-gate-that-runs-docs-that-fit-a-context-pareto-plan.md`),
from 2026-12-29 21:40 to this report, across one context compaction and
one interruption. 29 commits since 2026-12-29 21:00, one of them another
session's feature commit (`a835c95`), nine of them the auto-commit
daemon's `chore: auto-commit ... (heuristic)` subjects. Everything is
pushed: `origin/master` equals `HEAD`.

## a) FULLY DONE

| #  | What                                                                                                                                                                                                                                                                                                                                                                         | Evidence                                                                                                                                                                          | Scope                                                                                                         |
| -- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------- |
| 1  | T01: CI is one job that carries its own package cache; the vendored packages are compiled alone before the checks, saved into a file binary cache in the GitHub Actions cache, and restored and imported on the next run                                                                                                                                                     | commits `f04f7ba`, `0e2584d`; cold build 64 min 16 s in run `52644044904`; warm run `52694993876`: restore 9 s, import 24 s (115 paths, nothing compiled), job 15 min 35 s        | `.github/workflows/ci.yml`                                                                                    |
| 2  | T29 (unplanned): the cache import runs as root with `--no-check-sigs`, one package per call - the runner is an untrusted client of the daemon, which refuses unsigned paths and drops the flag for it (Nix 2.35.6, `src/libstore/daemon.cc`, reproduced locally)                                                                                                             | commit `2507bac`; run `52664697200` restored in 2 s and rebuilt for 51 min before it; run `52694993876` after it imports in 24 s                                                  | `ci.yml`                                                                                                      |
| 3  | T28 (unplanned): `tests/stalwart-e2e.nix` waits for the boot-time provision to finish before it restarts it; the interrupted apply is recorded with both transcripts                                                                                                                                                                                                         | commit `e657e10`; `docs/probes/2026-12-30-ci-interrupted-apply/` (`0a2d8a8` plus the daemon's `421e7a5`, `21547a1`, `fe7abcc`, `570b328`); green in every run since `52664697200` | `tests/stalwart-e2e.nix`, AGENTS rule (d), two TODO rows                                                      |
| 4  | Origin CI is green: six runs in a row, the first since `47811508495` of 2026-12-07; 25 runs had failed or been cancelled in between                                                                                                                                                                                                                                          | runs `52664697200` (62 min 38 s), `52694993876` (15 min 35 s), `52757260242` (10 min 42 s), `52771552709` (14 min 06 s), `52779083752` (12 min 10 s), `52781777679` (13 min 28 s) | `gh run list`, read back at 18:35                                                                             |
| 5  | T20a and T20b: `stalwart-upgrade-e2e`, the in-place 1.x upgrade rehearsal - one VM boots the pin's 1.2.4, stores a mail, switches to the vendored 1.4.0 through a specialisation of the booted system, and the new binary opens the same store; registered at both sites                                                                                                     | commits `582b9f6` (first cut), `118551c` (credential shape), `2a5da3d` (proven); green on the first VM run locally (147.88 s) and on the runner (186.69 s, run `52771552709`)     | `tests/stalwart-upgrade-e2e.nix`, `tests/check-expected.json`, `flake-modules/checks.nix`, `tests/common.nix` |
| 6  | What the rehearsal proves is in the README ledger ("Stalwart 1.x", item f) and the CHANGELOG: a 1.2.4 store opens in 1.4.0 in place; password and mail survive; the switch re-runs the changed plan (12 updated, 1 created); without the one-shot the roles keep 437 / 241 / 263 permissions, one restart with `STALWART_UPDATE_ROLE_PERMISSIONS=true` gives 480 / 276 / 298 | transcript `docs/probes/2026-12-30-inplace-upgrade-1.2.4-to-1.4.0/` (`76a8485`): the driver lines, and the three roles before and after as JSON lines                             | README, CHANGELOG, `docs/DOMAIN_LANGUAGE.md`, AGENTS trap (f)                                                 |
| 7  | The IMAP wait-probe is one canonical copy (`tests/common.nix`, `imapWait`); the migration rehearsal uses it with a byte-identical derivation                                                                                                                                                                                                                                 | `582b9f6`; `.drvPath` `z01af2ii...` identical before and after                                                                                                                    | `tests/common.nix`, `tests/stalwart-migrate-1x-e2e.nix`                                                       |
| 8  | T06: `SECURITY.md` names what is supported (`master` and the latest release) and the C44 secret gap                                                                                                                                                                                                                                                                          | commit `4f21901`                                                                                                                                                                  | `SECURITY.md`                                                                                                 |
| 9  | T08: `.ignore` keeps the three archived corridors out of ripgrep-based tools                                                                                                                                                                                                                                                                                                 | commit `bf20424`                                                                                                                                                                  | `.ignore`                                                                                                     |
| 10 | T27 (first half): the plan's new tasks have TODO rows, five wrong claims in the TODO were corrected                                                                                                                                                                                                                                                                          | commit `d03056e`                                                                                                                                                                  | `TODO_LIST.md`                                                                                                |
| 11 | The plan file with its execution graph, the 100-minute and the 12-minute tables, the errata, and an execution log that now closes T01, T20a, T20b, T28, T29, T30 and the CI line                                                                                                                                                                                             | commits `2dace83`, `29d5e66`, `a7f7676`, `23e5eba`, `7a5e204`, `2a5da3d`, `d576fd5`                                                                                               | `docs/planning/2026-12-29_22-17_...md`                                                                        |
| 12 | The docs say what is true: README status block (three dated paragraphs of 2026-12-30), the check list's new bullet, the "last green run" count corrected to `47811508495`; TODO lost its two CI rows; CHANGELOG carries the CI, the race fix and the new check; AGENTS carries the import rule and trap (f)                                                                  | commits `7a5e204`, `2a5da3d`, `10269d7`, `4363592`; CI green on each                                                                                                              | README, TODO_LIST, CHANGELOG, AGENTS                                                                          |
| 13 | T04's measurement: the per-test durations of the first two green runs are in the TODO row (9 tests, 30 min serial, 10 min 43 s wall on the shared runner)                                                                                                                                                                                                                    | run `52664697200` driver clock, read back on 2026-12-30                                                                                                                           | `TODO_LIST.md`, the "CI matrix lanes" row                                                                     |
| 14 | T02's code: the pre-push hook lints Python with CI's own command; the hook header and CONTRIBUTING state that the daemon cannot be gated by a git hook                                                                                                                                                                                                                       | commits `0be7c57`, `b920974`                                                                                                                                                      | `.githooks/pre-push`, CONTRIBUTING                                                                            |

## b) PARTIALLY DONE

| # | What works now                                                                                                                     | What remains open                                                                                                                                                                                      | Blocker                                                             | Effort                      |
| - | ---------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------- | --------------------------- |
| 1 | The plan: 6 of 30 task rows fully done (T01, T06, T08, T20a, T20b, T27), 3 unplanned done (T28, T29, T30), 2 measurable (T02, T04) | 22 rows not started (section c)                                                                                                                                                                        | most are owner decisions or doc restructurings with in-flight gates | see (c)                     |
| 2 | T02: the hook and its ruff leg exist                                                                                               | `core.hooksPath` is not set in this clone; the daemon commits with `--no-verify` and pushes under a 30 s budget, so nothing gates ITS pushes (T03)                                                     | owner: one `git config` command, and the daemon repo                | S here, M in the other repo |
| 3 | T04: the durations are measured; lanes would save an estimated 5 min of 15                                                         | the decision (keep one job is the reading of 2026-12-30)                                                                                                                                               | owner taste                                                         | S                           |
| 4 | The in-place upgrade is proven on the wrapper's minimal store                                                                      | the demo disk across trains, the webadmin blob, JMAP and CalDAV data; a 1.3.x origin; where `previousPackage` comes from at the next advance                                                           | a kept 1.2.4 demo disk; nothing for the rest                        | M                           |
| 5 | The package cache works warm and cold                                                                                              | the cache key hashes `flake-modules/**`, so every `checks.nix` edit mints a new entry of about 230 MB; the prefix fallback covers it (proven by run `52771552709`); the cold path was proven once only | nothing                                                             | S to decide                 |
| 6 | The interrupted apply is documented and no longer reachable in the test                                                            | why the apply after the kill failed once (a half-written row, or a retry that is not idempotent) is NOT known                                                                                          | a server-side question                                              | M                           |
| 7 | README and TODO are true                                                                                                           | README is 164,493 bytes in 2,615 lines with five dated status paragraphs; TODO is 260,636 bytes with cells far over 400 characters and a header that is a diary again (T09, T12, T13)                  | nothing                                                             | M each                      |
| 8 | The reports of 2026-12-25 and 2026-12-29 describe work that is now done                                                            | nine of their routed items lost their TODO rows today and read as unharvested (section d, item 1)                                                                                                      | the annotation half of the ritual                                   | S                           |
| 9 | T27: the plan's tasks have rows                                                                                                    | T12 to T15 and T17 had no row until this report harvested them; the plan's Level-1 table has no per-task state, the execution log is the only status                                                   | nothing                                                             | S                           |

## c) NOT STARTED

| Task       | What is planned                                                                                       | Why it has not started                                         | Still wanted?                                |
| ---------- | ----------------------------------------------------------------------------------------------------- | -------------------------------------------------------------- | -------------------------------------------- |
| T03        | Named pusher: a hand-off row so the daemon's pusher runs the fast gate                                | other repo (`projects-management-automation`), owner budget    | yes, it is the only gate the daemon can feel |
| T05        | Dead-man alert for a red `master`                                                                     | other repo (host-config)                                       | yes; today it would have stayed silent       |
| T07        | Version anchors in TELEMETRY, MONITORING, INBOXCLEAN and FEATURES; the lockstep check reads four docs | deferred behind the critical path                              | yes                                          |
| T09        | README trims: closed "Verified" items into the ledger, open-only upstream list                        | deferred; README was in flight all day                         | yes                                          |
| T10        | Repo settings: wiki off, a homepage, CodeQL                                                           | owner: his repo settings                                       | owner                                        |
| T11        | Renovate: install the app or drop `renovate.json`                                                     | owner decision C19                                             | owner                                        |
| T12        | TODO diet: rows of at most 400 characters, the header diary to git                                    | deferred; gate "no other session on TODO_LIST"                 | yes                                          |
| T13        | Text gate: a TODO cell longer than 400 characters fails                                               | after T12                                                      | yes                                          |
| T14        | CHANGELOG: releases older than two move to `docs/changelog/`                                          | deferred (CHANGELOG is 137,905 bytes)                          | yes                                          |
| T15        | FEATURES diet: one line per row plus a link                                                           | deferred                                                       | yes                                          |
| T16        | docs-gates: clear `cadence` and `audit-all` by the archive ritual, then a fail-open pre-push leg      | not started; the ritual is overdue (section d)                 | yes, top of the list                         |
| T17        | Sitting sheet for D1, D2, C42, C44, release, branch protection, the one-shot, the cadence             | owner answers needed                                           | owner                                        |
| T18        | C44: credential-file accounts on the webhook-key pattern                                              | after T17                                                      | owner (C44)                                  |
| T19        | C42 verdict executed: retire or keep `services.dmarc-monitor`                                         | after T17                                                      | owner (C42)                                  |
| T21        | CVE scan: scheduled osv-scanner over the vendored `Cargo.lock`, one issue on findings                 | needs `issues: write` on a workflow, a policy call             | owner's word                                 |
| T22        | Upstream PRs for nixpkgs #563777 and #563651                                                          | owner files upstream                                           | owner                                        |
| T23a, T23b | Split `modules/mail-server.nix` into options, plan rendering, assertions                              | owner nod (ROADMAP trigger)                                    | owner                                        |
| T24        | Generated option reference with a lockstep check                                                      | deferred (adds a check: two sites)                             | yes                                          |
| T25a, T25b | Re-vendor the module onto PR #552103's head `08a36c1`; drop the 0.16 gates and tests                  | consumer contracts first; the last 0.16 store must be migrated | owner                                        |
| T26        | Daemon commit subjects from the changed paths; purge or accept the `demo.qcow2` blobs                 | other repo; history rewrite                                    | owner                                        |

## d) TOTALLY FUCKED UP

1. **The docs battery is red, and this session made one gate redder.**
   `docs-gates freshness . --audit-all`: EXIT 1, 123 reports replayed, 25
   unharvested open items. Nine of them are this session's doing: the
   TODO rows "CI binary cache for the vendored server", "Read back CI
   after the next push" were deleted and "In-place 1.x upgrade drill at
   every server advance" was renamed, without annotating the reports
   whose routed arrows name them - the 2026-12-25 10:37 report (items 1
   and 2), the 2026-12-29 13:01 report (items 1, 2, 4) and the 2026-12-29
   14:04 report (items 1, 2, 3, 6). All nine items are DONE in reality.
   `docs-gates cadence .`: EXIT 1, ARCHIVE-OVERDUE - 8 live reports, the
   oldest 26 days old against a 21-day bar; this report makes 9.
   Severity: BuildFlow's gate cannot go green; `nix flake check` and CI
   are not affected. Root cause: a TODO row edit without its second half
   (the lesson is written in the TODO's own "Fast gate" row: two renamed
   titles broke the 2026-12-25 report's arrows before), and no archive
   ritual since 2026-12-13. Mitigation: annotate the nine items as done
   with today's run and commit ids (non-destructive), then the ritual
   (plan T16). Not done here: the instruction was to report and wait.
2. **Nine of the session's 29 commits carry no subject a reader can
   search.** `chore: auto-commit N changed file(s) (heuristic)` hides a
   test fix (`118551c`, the credential shape), two citation commits
   (`d576fd5`, `10269d7`) and five earlier ones. Severity: history
   readability only. Root cause: the daemon sweeps within three minutes;
   twice a new file sat uncommitted while its message was still being
   written. Not repairable without rewriting pushed history (forbidden).
   Prevention: T03, T26, and the AGENTS rule added today.
3. **One commit was made before the formatter ran.** `76a8485`: a shell
   chain short-circuited on the failing patch script, and the
   `echo "exit=$?"` that followed reported the script's status as the
   formatter's. The files happened to be dprint-clean (`nix fmt -- .
   --check` EXIT 0 afterwards) and the citations landed in the daemon's
   commits. No damage; the chain shape is the trap.
4. **The first cut of the new test was wrong.** A Password credential's
   `secret` was written as a one-element list, copied from a misread
   redacted line of a neighbouring test. The plan validator refused it
   in 25 s, before any VM (`118551c` fixes it). A guess where a re-read
   was due.
5. **One build was started with `&` inside a tool command**, against the
   tool's rule; it survived and had to be polled by hand.
6. **A stale pointer inside TODO_LIST**: the "README Verified
   2026-12-14 shrink" row named "the in-place 1.x upgrade drill row",
   renamed today. Repaired with this report's harvest.
7. **This repository has no status index.** `docs/status/README.md` does
   not exist and neither does `scripts/docs-index-check.sh`; the
   status-report skill prescribes both (a row per report, exactly one
   "Latest snapshot"). Reports are found by `ls` and by the archive
   manifest only. Process gap, no breakage.
8. **Unchanged and pre-existing**: pushes to `master` bypass the required
   check; the daemon pushes ungated; `master` can be red for minutes
   (the rows exist, the decision is the owner's).

## e) WHAT WE SHOULD IMPROVE

### What I forgot

- The second half of a TODO row edit: `docs-gates freshness .
  --audit-all` after any rename or deletion, and the annotation of the
  reports whose arrows break (section d, item 1).
- The HARVEST during the session: plan tasks T12 to T15 and T17 lived in
  the plan file only until this report.
- FEATURES.md and CONTRIBUTING: the first does not name the new check
  (not judged), the second does not carry the specialisation idiom
  (AGENTS has it as trap (f)).
- The formatter as its own statement before `git add`, once.
- The plan's Level-1 table has no state; a reader must cross-reference
  section 8.

### What was done better than before

- Every claim in the docs names its artifact: run ids, step tables,
  commit ids, transcript paths; the three role counts can be recounted
  from the filed JSON lines.
- The build-time plan validator was used as the fast signal (25 s) and
  the first cut never reached a VM.
- A pure refactor was proven pure by derivation identity, not by
  re-running.
- Gate results were read on the exact tree before every push; six
  pushes, six green runs.

### What could still be improved

| #  | What is suboptimal                                                                                   | Impact                                                                  | Fix                                                                                                         |
| -- | ---------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------- |
| 1  | A TODO row edit can silently un-route old reports                                                    | the docs battery reddens without anyone noticing                        | run `docs-gates freshness . --audit-all` in the same command as the row edit; a pre-push leg once T16 lands |
| 2  | New files sit uncommitted until their message exists                                                 | heuristic subjects in pushed history                                    | create the file inside the same shell command that commits it (heredoc, `git add`, `git commit -F`)         |
| 3  | Shell chains that report the wrong exit code                                                         | a skipped formatter read as run                                         | capture each status right after its command (`rc=$?`), never after an `&&` chain                            |
| 4  | Patch scripts keyed by a line prefix that another table shares                                       | a script stops after half its files are written (atomic write saved it) | key on prefix plus status column; a dry-run mode                                                            |
| 5  | One 20-hour session, one report at the end                                                           | state travelled through a compaction and an interruption                | a short report at each green boundary (07:45, 15:50)                                                        |
| 6  | The CI cache key hashes `flake-modules/**`                                                           | about 230 MB per `checks.nix` edit; harmless so far                     | narrow to lock, `pkgs/**`, `default.nix`, or accept                                                         |
| 7  | One apply op dominates the apply: `Created Action (1 object)` took 15 s of a 15 s apply on 1.4.0     | every apply, every host                                                 | find out what that op waits for (TODO row, follow-ups (e))                                                  |
| 8  | `stalwart-e2e` keeps its own 72-line IMAP probe beside the canonical one                             | two variants to maintain                                                | unify, or document the difference                                                                           |
| 9  | The same CI poll loop was written five times                                                         | minutes and typos                                                       | a `scripts/ci-watch.sh` helper (shellcheck-clean, registered)                                               |
| 10 | The README status block grows a paragraph per event; the TODO header is a diary                      | 164 KB and 260 KB living docs                                           | plan T09 and T12                                                                                            |
| 11 | Reports have no index in this repository                                                             | findability                                                             | a `docs/status/README.md` live-reports table, or an AGENTS note that this repo has none                     |
| 12 | VM tests share one log prefix (`vm-test-run-stalwart-e2e>` for two tests, the migrate pair likewise) | CI-log reading costs a filter step                                      | the existing "Distinct log prefix per VM test" row                                                          |
| 13 | The battery is 10 VM tests, about 32 min serial, 10 to 13 min wall                                   | every push                                                              | keep one job until a loaded-runner timeout appears; then lanes                                              |

## f) Up to 50 things we should get done next

| #  | Task                                                                                                                                                                                                                                                                                              | Impact   | Effort | Category      |
| -- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- | ------ | ------------- |
| 1  | Annotate the nine report items whose TODO rows were deleted or renamed today as DONE with the run and commit ids (2026-12-25 10:37 items 1 and 2; 2026-12-29 13:01 items 1, 2, 4; 2026-12-29 14:04 items 1, 2, 3, 6) → routed to TODO_LIST Low Impact (hygiene), the "docs-gates battery red" row | High     | S      | Documentation |
| 2  | Run the archive ritual for `docs/status` (9 live reports, the oldest 26 days): verify every remaining item, `> **Live remainder:**` banner, manifest row, then one `buildflow` run to green → routed to TODO_LIST Low Impact (hygiene), the "docs-gates battery red" row                          | High     | M      | Documentation |
| 3  | Set `core.hooksPath` to `.githooks` in this clone so the pre-push hook's legs run for a human push → routed to TODO_LIST Blocked on the user, the "Fast gate before every push of master" row                                                                                                     | High     | S      | Quality       |
| 4  | T03: a hand-off row so the daemon's pusher runs the fast gate before it pushes (repo: projects-management-automation) → routed to TODO_LIST Blocked on the user, the "Named pusher for `master`" row                                                                                              | High     | S      | Quality       |
| 5  | Decide the CI lanes (the reading of 2026-12-30: keep the one job) → routed to TODO_LIST Medium Impact, the "CI matrix lanes: measured, a decision more than a task" row                                                                                                                           | Medium   | S      | Quality       |
| 6  | T05: a dead-man alert for a red `master` (repo: host-config) → routed to TODO_LIST Blocked on the user, the "Dead-man alert for a red `master`" row                                                                                                                                               | High     | S      | Feature       |
| 7  | Decide the branch-protection policy now that a run is 13 to 15 minutes → routed to TODO_LIST Blocked on the user, the "Branch-protection policy" row                                                                                                                                              | High     | S      | Quality       |
| 8  | T26: the daemon writes its subjects from the changed paths (repo: projects-management-automation) → routed to TODO_LIST Blocked on the user, the "Commit subjects of the auto-commit daemon" row                                                                                                  | Medium   | S      | Cleanup       |
| 9  | Boot the 1.4.0 demo on a kept 1.2.x demo disk: smoke plus the one-shot → routed to TODO_LIST Medium Impact, the "In-place upgrade on the demo disk (the manual remainder)" row                                                                                                                    | Medium   | M      | Quality       |
| 10 | Follow-ups (a) to (d) of the in-place rehearsal: the previous train at the next advance, the webadmin blob after an upgrade, a 1.3.x origin and a downgrade, the recovery-admin posture → routed to TODO_LIST Medium Impact, the "Follow-ups of the in-place upgrade rehearsal" row               | Medium   | M      | Quality       |
| 11 | Follow-up (e): what the 15 s `Created Action` op waits for → routed to TODO_LIST Medium Impact, the "Follow-ups of the in-place upgrade rehearsal" row                                                                                                                                            | Low      | M      | Bug           |
| 12 | The interrupted apply: why the apply after the kill failed once → routed to TODO_LIST Medium Impact, the "Interrupted apply, and the apply right after it" row                                                                                                                                    | Medium   | M      | Bug           |
| 13 | File the probe transcripts that two `.gitignore` rules keep out → routed to TODO_LIST Medium Impact, the "Probe transcripts that two `.gitignore` rules keep out of the repository" row                                                                                                           | Medium   | S      | Documentation |
| 14 | Deliver the 1.4.0 one-shot to every fleet store; since today the recipe for a 1.2.4 host is the switch plus ONE restart → routed to TODO_LIST Blocked on the user, the "Fleet delivery of the 1.2.4 role-permission one-shot, and of the 1.4.0 one" row                                           | Critical | M      | Feature       |
| 15 | Release decision for the 1.2.4 and 1.4.0 trains → routed to TODO_LIST Blocked on the user, the "Release decision for the 1.2.4 train and the 1.4.0 train" row                                                                                                                                     | High     | S      | Documentation |
| 16 | T07: version anchors in TELEMETRY, MONITORING, INBOXCLEAN and FEATURES; the check reads four docs; planted drift fails → routed to TODO_LIST Low Impact (hygiene), the "Stale version-claim sweep for living docs" row                                                                            | Medium   | M      | Quality       |
| 17 | T09: fold the closed "Verified" items into the ledger; open-only upstream list → routed to TODO_LIST Low Impact (hygiene), the "Verified 2026-12-14" shrink row                                                                                                                                   | Medium   | M      | Documentation |
| 18 | T12: TODO diet, rows of at most 400 characters, header diary to git → routed to TODO_LIST Low Impact (hygiene), the "Doc diets, the owner decision sheet and the status index from the 2026-12-29 Pareto plan" row                                                                                | High     | M      | Documentation |
| 19 | T13: a text gate that fails a TODO cell longer than 400 characters, with a planted long row → routed to TODO_LIST Low Impact (hygiene), the "Doc diets, the owner decision sheet and the status index from the 2026-12-29 Pareto plan" row                                                        | Medium   | M      | Quality       |
| 20 | T14: releases older than two move to `docs/changelog/`, anchors green → routed to TODO_LIST Low Impact (hygiene), the "Doc diets, the owner decision sheet and the status index from the 2026-12-29 Pareto plan" row                                                                              | Medium   | M      | Documentation |
| 21 | T15: FEATURES diet, one line per row plus a proving link → routed to TODO_LIST Low Impact (hygiene), the "Doc diets, the owner decision sheet and the status index from the 2026-12-29 Pareto plan" row                                                                                           | Low      | M      | Documentation |
| 22 | T17: one sitting sheet for the open owner decisions → routed to TODO_LIST Low Impact (hygiene), the "Doc diets, the owner decision sheet and the status index from the 2026-12-29 Pareto plan" row                                                                                                | High     | S      | Documentation |
| 23 | A `docs/status/README.md` live-reports index, or an AGENTS note that this repo has none → routed to TODO_LIST Low Impact (hygiene), the "Doc diets, the owner decision sheet and the status index from the 2026-12-29 Pareto plan" row                                                            | Low      | S      | Documentation |
| 24 | T16: `docs-gates` battery green, then a fail-open pre-push leg → routed to TODO_LIST Low Impact (hygiene), the "docs-gates battery red" row                                                                                                                                                       | High     | M      | Quality       |
| 25 | T18: C44, credential-file accounts on the webhook-key pattern → routed to TODO_LIST Medium Impact, the "C44 - real-host account-secrets doctrine" row                                                                                                                                             | High     | L      | Feature       |
| 26 | T19: C42, retire or keep `services.dmarc-monitor` → routed to TODO_LIST Medium Impact, the "C42 - `services.dmarc-monitor` retire-or-keep" row                                                                                                                                                    | High     | L      | Cleanup       |
| 27 | T21: scheduled osv-scanner over the vendored `Cargo.lock` (needs one word on `issues: write`) → routed to TODO_LIST Low Impact (hygiene), the "E8.1 vulnix replacement" row                                                                                                                       | High     | M      | Feature       |
| 28 | T22: upstream PRs for nixpkgs #563777 and #563651 (owner files) → routed to TODO_LIST Low Impact (hygiene), the "Upstream watch: nixpkgs #563651" row                                                                                                                                             | Low      | L      | Cleanup       |
| 29 | T23a, T23b: split `modules/mail-server.nix` into options, plan rendering, assertions → routed to ROADMAP, the "Split `modules/mail-server.nix` options" line                                                                                                                                      | Medium   | L      | Cleanup       |
| 30 | T24: a generated option reference with a lockstep check → routed to TODO_LIST Low Impact (hygiene), the "Generated option reference" row                                                                                                                                                          | Medium   | M      | Documentation |
| 31 | T25a, T25b: re-vendor the module onto PR #552103's head `08a36c1`, then drop the 0.16 gates → routed to TODO_LIST Medium Impact, the "Vendored-module drift - nixpkgs PR #552103 was REWRITTEN" row                                                                                               | Medium   | L      | Cleanup       |
| 32 | T10: repo settings (wiki off, homepage, code scanning) → routed to TODO_LIST Blocked on the user, the "Repo settings: wiki, homepage, code scanning" row                                                                                                                                          | Low      | S      | Cleanup       |
| 33 | T11: install the Renovate app or drop `renovate.json` → routed to TODO_LIST Blocked on the user, the "Renovate: install the GitHub app or drop" row                                                                                                                                               | Low      | S      | Cleanup       |
| 34 | Purge or accept the twelve `demo.qcow2` blobs → routed to TODO_LIST Blocked on the user, the "Purge the `demo.qcow2` blobs" row                                                                                                                                                                   | Low      | M      | Cleanup       |
| 35 | A distinct log prefix per VM test → routed to TODO_LIST Medium Impact, the "Distinct log prefix per VM test" row                                                                                                                                                                                  | Medium   | S      | Quality       |
| 36 | Re-audit the loaded-runner timeouts now that the battery has a tenth test → routed to TODO_LIST Medium Impact, the "Loaded-runner timeout audit across all e2e tests" row                                                                                                                         | Medium   | S      | Quality       |
| 37 | Decide whether `flake-modules/**` stays in the package-cache key → routed to TODO_LIST Medium Impact, the "CI cache-throttle policy" row                                                                                                                                                          | Low      | S      | Quality       |
| 38 | Negative proof for the one-shot assertions, now in two tests → routed to TODO_LIST Low Impact (hygiene), the "Negative proof for the one-shot assertions" row                                                                                                                                     | Low      | S      | Quality       |
| 39 | The missing-`From` refusal as a VM assertion in both `stalwart-e2e` tests → routed to TODO_LIST Low Impact (hygiene), the "Missing-From refusal as a VM assertion" row                                                                                                                            | Medium   | S      | Quality       |
| 40 | aarch64 build and cache decision for the vendored server → routed to TODO_LIST Blocked on the user, the "aarch64 build and cache decision for the vendored server" row                                                                                                                            | Low      | M      | Quality       |
| 41 | The Resend SASL shape verification and one real smoke → routed to TODO_LIST Blocked on the user, the "Resend SASL shape verification" row                                                                                                                                                         | High     | S      | Quality       |
| 42 | Ratify or override the agent-executed `[rec]` adoptions → routed to TODO_LIST Blocked on the user, the "Ratify or override the agent-executed" row                                                                                                                                                | High     | S      | Documentation |
| 43 | Build-host IO saturation (repo: host-config) → routed to TODO_LIST Blocked on the user, the "Build-host IO saturation" row                                                                                                                                                                        | Medium   | S      | Quality       |
| 44 | BuildFlow binary freshness (repo: host-config) → routed to TODO_LIST Blocked on the user, the "BuildFlow binary freshness" row                                                                                                                                                                    | Low      | S      | Quality       |
| 45 | Honest e-mail tracking, consumer wiring (repo: SystemNix) → routed to TODO_LIST Blocked on the user, the "Honest e-mail tracking, consumer wiring (repo: SystemNix)" row                                                                                                                          | Medium   | S      | Feature       |
| 46 | State the recovery-admin posture for a real host in the ledger (the journal warns at every start) → routed to TODO_LIST Medium Impact, the "Follow-ups of the in-place upgrade rehearsal" row                                                                                                     | Medium   | S      | Documentation |

Items 1 to 46 are the harvest input. Items 10, 18 to 23 and 46 rest on
the two rows this report's own commit added to `TODO_LIST.md`; the other
arrows name rows that existed before.

## g) Questions

1. **The pre-push hook needs one command I must not run.** `git config
   core.hooksPath .githooks` is yours (my rule forbids git config). Until
   it runs, the hook's legs are dead in this clone and the daemon's
   pushes stay ungated either way (T03). Do you run it here, or should
   the gate move into the daemon's pusher so that no clone needs setup?
2. **May I run the archive ritual on `docs/status` on my own?** The
   corridor is over the bar (9 live reports, the oldest 26 days) and nine
   items of three reports lost their rows today. The ritual moves files
   and writes verdicts on items I did not all execute; the alternative is
   that you sit on the live remainders first.
3. **The one-shot, again, now with the proof.** A 1.2.4 host that takes
   the 1.4.0 input needs the switch and then ONE restart with
   `STALWART_UPDATE_ROLE_PERMISSIONS=true`; without it the server runs
   with 43, 35 and 35 permissions missing in its three default roles. Do
   you want that as a runbook step per host, or mechanized in the wrapper
   (an opt-in option or a oneshot unit)? The choice changes the consumer
   contract, so I did not build either.

## Appendix: gates on the tree with this report

Run after the report and its two TODO rows were written, on the tree this
commit holds:

- `nix fmt -- .` then `nix fmt -- . --check`: EXIT 0.
- `nix build .#checks.x86_64-linux.text-gates --no-link -L`: EXIT 0.
- `python3 scripts/check-md-anchors.py`: EXIT 0.
- `docs-gates freshness .` (this report is the newest): EXIT 0.
- `docs-gates freshness . --audit-all`: EXIT 1, 124 reports replayed,
  25 unharvested items, the nine of section (d) item 1 among them; this
  report and its two rows add none (read on a `git archive HEAD` copy
  with the three files of this commit laid over it).
- `docs-gates cadence .`: EXIT 1, ARCHIVE-OVERDUE, 9 live reports.
- `docs-gates rows TODO_LIST.md docs/status/<this report>`: EXIT 0,
  2 files clean.
- `docs-gates routing .` (report-only): EXIT 0, 0 unrouted open rows.

The report's own commit is pushed right after it is written (the
standing instruction of this task); its CI run is the first one after
`52781777679` and is docs-only.
