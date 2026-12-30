# CI that finishes, a gate that runs, docs that fit a context (Pareto plan)

_Scope line._ Plan of 2026-12-29 for the findings of the two review passes
of 2026-12-28 and 2026-12-29 ("How would you make this project better",
ten plus fourteen items). Living backlog: `TODO_LIST.md`. This file is a
snapshot: when a task here is done, delete its TODO row and let the
CHANGELOG carry the fact.

**Verified here:** `date` (2026-12-29 20:00 CET at the start of the
session); HEAD `a32570f` at the start; `git rev-list --left-right --count
origin/master...HEAD` (`0 0` after the push of 20:56 CET, tip `0be7c57`);
`gh run list` (thirteen failed or cancelled runs since `0240496` of
2026-12-21; `52601495085` is the first run on the new workflow); the
logs of runs `52066829996`, `51838741271` and `52601495085` under
`~/.cache/nix-email-top10/`; `git config --get core.hooksPath` (unset);
the daemon sources named in F6. Added on 2026-12-30: the logs of runs
`52644044904`, `52664697200` and `52694993876` under
`~/.cache/nix-email-plan/`, and the Nix 2.35.6 source of the pin for the
daemon's signature rule (section 7). **Verified on 2026-12-30:** origin
CI is green (runs `52664697200` and `52694993876`; section 8); a store
the pin's 1.2.4 wrote opens in 1.4.0 in place (T20, section 8). **NOT
verified here:** anything on aarch64, a 1.2.x store opened by 1.4.0 in
place, and the wrapper question of the TODO row "Interrupted apply".

## 0. State of the world (verified 2026-12-28 and 2026-12-29)

| ID  | Finding                                                                                                                           | Evidence                                                                                                                                                                                       |
| --- | --------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| F1  | CI has had no green run since 2026-12-21: thirteen runs failed or were cancelled                                                  | `gh run list`; the "Read back CI" row counts nine                                                                                                                                              |
| F2  | The vendored packages are in no public binary cache, so every run before the package cache compiled the Rust server               | run `52066829996`: fast steps done 48 s after job start, compile from minute 3, runner shutdown at minute 36; runs `52601495085` and `52618613233` the same                                    |
| F3  | The FlakeHub half of the store cache action was off for a missing `id-token: write`; the action is gone since `0e2584d`           | the installer log of run `52601495085`; `ci.yml` grants `contents: read` only                                                                                                                  |
| F4  | The store cache action saved none of the packages: the warm-up job built them for 70 minutes and logged no upload                 | run `52601495085`, warm-up job post step: zero "Uploaded" lines; run `51838741271` had uploaded only eval-time nixpkgs paths                                                                   |
| F5  | The pre-push hook is a ghost: not installed, not wired, and it had no ruff leg                                                    | `core.hooksPath` unset, `.git/hooks` empty, no `shellHook`; `.githooks/pre-push`                                                                                                               |
| F6  | The daemon is the pusher: it commits with `--no-verify` and pushes with a plain `git push` under 30 seconds                       | `projects-management-automation`: `committer.go:123`, `operations.go:152`, `unified_git_helpers.go:57`                                                                                         |
| F7  | The living docs outweigh what a session can read: TODO 255 KB in 79 rows, FEATURES 105 KB, README 160 KB                          | `wc -c`; a `cat` of the TODO stops at the 30 KB tool limit                                                                                                                                     |
| F8  | The session of 2026-12-28 and 29 ran into its context limit twice                                                                 | the 14:04 report, line 171                                                                                                                                                                     |
| F9  | SECURITY.md names v0.5.0 as the only supported version; the fleet runs an unreleased 1.4.0                                        | `SECURITY.md` lines 7 to 12                                                                                                                                                                    |
| F10 | Version truth is gated in the README status block only; `1.2.4` still sits on 20 lines of four other living docs                  | `flake-modules/checks.nix:258`; `rg -c` on 2026-12-29: TELEMETRY 7, MONITORING 6, INBOXCLEAN 4, FEATURES 3                                                                                     |
| F11 | C44 (account passwords in the world-readable store) and C42 (parsedmarc) are open since October                                   | their TODO rows; the README ledger                                                                                                                                                             |
| F12 | 38 of 75 TODO rows are blocked on the owner; the ratification sheet is 67 days old                                                | status count of 2026-12-29; the sheet of 2026-10-23 in `docs/planning/`                                                                                                                        |
| F13 | The in-place upgrade, the path every fleet host takes, was never drilled                                                          | the 14:04 report, lines 104 and 199                                                                                                                                                            |
| F14 | No vulnerability scanning at all: vulnix is skipped, code scanning is off                                                         | `.buildflow.yml`; `gh api .../code-scanning/default-setup`                                                                                                                                     |
| F15 | Two nixpkgs issues filed here sit 104 days with zero comments                                                                     | nixpkgs #563651 and #563777                                                                                                                                                                    |
| F16 | Two server generations are carried: the vendored module is pinned to a rewritten PR head                                          | `modules/stalwart-module/default.nix:2` (`9b15e1f`); PR head `08a36c1`, open                                                                                                                   |
| F17 | `modules/mail-server.nix` is 1,712 lines against the ROADMAP's own 667-line re-check trigger                                      | `wc -l`; ROADMAP theme 6                                                                                                                                                                       |
| F18 | Git history is blind by subject: 294 of the last 300 are "chore: auto-commit"; twelve qcow2 blobs (162 MiB)                       | `git log --format=%s`; `git rev-list --objects --all`                                                                                                                                          |
| F19 | 157 of 440 tracked files are frozen snapshots and nothing narrows a repo-wide search                                              | `git ls-files`; no `.ignore`                                                                                                                                                                   |
| F20 | Two documentation gates are red and outside `nix flake check`                                                                     | the 14:04 report, lines 156 to 158 (`cadence`, `audit-all`)                                                                                                                                    |
| F21 | Repo settings: wiki on with no page, no homepage, CodeQL off                                                                      | `gh repo view`; the code-scanning API                                                                                                                                                          |
| F22 | The option reference exists only in source: three public modules, no `meta.doc`, no rendered reference                            | `rg 'meta\.' modules/*.nix` is empty; README restates the options by hand                                                                                                                      |
| F23 | A compile inside `nix flake check` kills the 4-core runner about ten minutes into the main crate; alone it finishes in 70 minutes | runs `52066829996`, `52601495085`, `52618613233`: "The runner has received a shutdown signal" while compiling `stalwart v1.4.0 (crates/main)`; the warm-up job of `52601495085` built it alone |

Already right and left alone: assertion messages carry what, why and
fix (`modules/mail-server.nix:938` onward); the VM tests wait on state
(4 fixed sleeps, 10 s, across nine suites); both server batteries are
one parameterized test; private vulnerability reporting is on; zero
open Dependabot alerts.

## 1. Doctrine constraints (the anti-Verschlimmbesserung contract)

1. No edit to a file another session holds open: read `git status --short`
   and the file's mtime first; hand off through a TODO row instead.
2. Edit and format in the same command. The daemon commits within
   minutes, and an unformatted intermediate state is what made run
   `52515150406` red. On a release-critical file: edit, format and commit
   in one command.
3. No new credential and no new permission in this plan: the workflow
   token stays read-only and `id-token` stays unset until the owner
   decides (section 6). The GitHub Actions cache needs neither.
4. No hook automation in the clone the daemon pushes from: its push has
   a 30-second budget and the hook runs for minutes (F6).
5. A check changes in two places: `tests/check-expected.json` and the
   README list.
6. An owner-gated row is prepared, never decided: the decision lands in
   the sitting sheet (T17).
7. A gate is proven by the defect it catches: every new lint ships with a
   planted-defect proof.
8. The fast gates run before every push: inventory, ruff floor, format
   check, text gates, statix, VM-test lint.

## 2. The Pareto cut (what moves the result)

- **The 1 percent (about half of the result): T01.** A CI that can
  finish. It unblocks the release decision, the fleet delivery of the
  role-permission one-shot, the badge on the front door, and the proof of
  every later change.
- **The 4 percent (about two thirds): plus T02, T03, T17.** The gate gets
  its missing leg, the pusher gets a name and a true constraint, and one
  sitting clears 38 blocked rows.
- **The 20 percent (about four fifths): plus T06, T08, T12, T13, T16,
  T20, T27.** Truth where it is cheap, the doc diet, the two red
  documentation gates, the one missing drill, and the backlog in step.
- **The rest of the way to 100 percent:** T04, T05, T07, T09, T10, T11,
  T14, T15, T18, T19, T21, T22, T23, T24, T25, T26.

## 3. Level-1 plan (30 to 100 minute tasks, impact-sorted)

Sorted by tier, then by impact. "Customer value" rates the task for the
consumers of this wrapper: the fleet hosts and anyone who imports the
flake. "Gate" names what must happen before the task can start.
Effort is active work; watching CI is listed apart.

| ID   | Task                                                                                                                                                                                     | Tier  | Impact   | Customer value | Effort  | Depends on | Gate                                   |
| ---- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----- | -------- | -------------- | ------- | ---------- | -------------------------------------- |
| T01  | CI that can finish: one job; an explicit package cache (load or build, then save); the compile alone before the checks; 240-minute budget; no cancel-in-progress; watch a run to its end | 1 pc  | Critical | High           | 120 min | none       | none                                   |
| T02  | Pre-push gate: the ruff leg; hook header and CONTRIBUTING state the daemon constraint; the install stays one owner command                                                               | 4 pc  | High     | Medium         | 45 min  | none       | none                                   |
| T17  | Sitting sheet: D1, D2, C42, C44, release, branch protection, the one-shot, the all-latest cadence, T10, T11, the blobs                                                                   | 4 pc  | Critical | High           | 60 min  | none       | owner answers (30 min)                 |
| T03  | Named pusher: hand-off row for the daemon (run the fast gate before push, or format before commit)                                                                                       | 4 pc  | High     | Medium         | 30 min  | T02        | owner: budget or feature               |
| T12  | TODO diet: rows of at most 400 characters with report links; blocked rows to the decision batch; header diary to git                                                                     | 20 pc | High     | Medium         | 100 min | none       | no other session on TODO_LIST.md       |
| T20a | In-place upgrade VM test, part 1: boot on the toplevel of train N-1, store mail, switch to N in the same VM                                                                              | 20 pc | High     | Critical       | 60 min  | none       | none                                   |
| T20b | In-place upgrade VM test, part 2: the assertions (account and mail survive, provision re-applies, the one-shot applies) and the registration                                             | 20 pc | High     | Critical       | 70 min  | T20a       | none                                   |
| T27  | Backlog sync: TODO rows for the new tasks, errata applied                                                                                                                                | 20 pc | Medium   | Low            | 30 min  | none       | no other session on TODO_LIST.md       |
| T16  | docs-gates: clear `cadence` and `audit-all` by the archive ritual, then add the battery as a fail-open pre-push leg                                                                      | 20 pc | Medium   | Low            | 90 min  | T02        | no other session on docs/status        |
| T13  | Text gate: a TODO table cell longer than 400 characters fails, with a planted long row                                                                                                   | 20 pc | Medium   | Low            | 45 min  | T12        | none                                   |
| T06  | SECURITY.md: supported is `master` (what the fleet runs) and the latest release                                                                                                          | 20 pc | Medium   | Medium         | 15 min  | none       | none                                   |
| T08  | `.ignore` for the three frozen snapshot corridors                                                                                                                                        | 20 pc | Low      | Low            | 15 min  | none       | none                                   |
| T19  | C42 verdict executed: retire (delete module, package, tests, docs) or keep (close the row)                                                                                               | tail  | High     | Medium         | 100 min | T17        | owner: C42                             |
| T18  | C44 design and prototype: credential-file accounts on the webhook-key pattern                                                                                                            | tail  | High     | Critical       | 100 min | T17        | owner: C44                             |
| T07  | Version anchors in TELEMETRY, MONITORING, INBOXCLEAN and FEATURES; the check reads four docs; planted drift fails                                                                        | tail  | Medium   | Medium         | 75 min  | none       | README free (the check list)           |
| T09  | README trims: fold closed "Verified" items into the ledger; open-only upstream list; one pin-doctrine sentence                                                                           | tail  | Medium   | Medium         | 45 min  | none       | README not in flight                   |
| T21  | CVE scan: scheduled osv-scanner over the vendored `Cargo.lock`; one issue on findings                                                                                                    | tail  | Medium   | High           | 60 min  | none       | none                                   |
| T04  | CI matrix after the first green run: a lint and eval lane, VM lanes of about three tests                                                                                                 | tail  | Medium   | Medium         | 60 min  | T01 green  | none                                   |
| T23a | Split `modules/mail-server.nix`, part 1: the options move into `modules/mail-server/options.nix`                                                                                         | tail  | Medium   | Medium         | 90 min  | none       | owner nod (ROADMAP trigger)            |
| T23b | Split, part 2: plan rendering, assertions and config move into their own files; eval checks and contracts green                                                                          | tail  | Medium   | Medium         | 100 min | T23a       | owner nod (ROADMAP trigger)            |
| T24  | Generated option reference (`nixosOptionsDoc`) with a lockstep check                                                                                                                     | tail  | Medium   | High           | 100 min | none       | README free (the check list)           |
| T25a | One server generation, part 1: re-vendor the module onto PR #552103's head `08a36c1` and re-apply the local patches                                                                      | tail  | Medium   | Medium         | 100 min | none       | consumer contracts first               |
| T25b | One server generation, part 2: drop the 0.16 gates and tests                                                                                                                             | tail  | Medium   | Medium         | 60 min  | T25a       | owner: the last 0.16 store is migrated |
| T14  | CHANGELOG: releases older than two move to `docs/changelog/`; anchors green                                                                                                              | tail  | Medium   | Medium         | 60 min  | none       | none                                   |
| T22  | Upstream PRs for nixpkgs #563777 and #563651 (only while C42 is keep)                                                                                                                    | tail  | Low      | Low            | 100 min | T19        | owner: file upstream                   |
| T05  | Dead-man alert for a red master (repo: host-config): the timer sketch and a hand-off row                                                                                                 | tail  | Medium   | Medium         | 30 min  | none       | other repo                             |
| T15  | FEATURES diet: one line per row plus a link to the README section that proves it                                                                                                         | tail  | Low      | Low            | 45 min  | none       | FEATURES not in flight                 |
| T26  | Git history: daemon subjects from the changed paths (hand-off); purge or accept the twelve blobs                                                                                         | tail  | Low      | Low            | 30 min  | none       | owner: the purge                       |
| T11  | Drop `renovate.json` (C19) or install the app; the stale note goes either way                                                                                                            | tail  | Low      | Low            | 5 min   | none       | owner: C19                             |
| T10  | Repo settings: wiki off, a homepage, CodeQL default setup                                                                                                                                | tail  | Low      | Low            | 5 min   | none       | owner: his repo settings               |

## 4. Level-2 plan (micro-tasks, at most 12 minutes of active work each)

"12 x4" is four passes of 12 minutes each.

| ID     | Step                                                                                                                    | min   |
| ------ | ----------------------------------------------------------------------------------------------------------------------- | ----- |
| T01.1  | Re-read `ci.yml`: job budget, concurrency group, cache action                                                           | 5     |
| T01.2  | Restore and save steps (`actions/cache`, pinned by commit) around one load-or-build step that keeps a file binary cache | 12    |
| T01.3  | One job again: the compile alone before the checks; budget 240 minutes                                                  | 5     |
| T01.4  | Workflow concurrency: `cancel-in-progress: false` with the why comment                                                  | 3     |
| T01.5  | actionlint with shellcheck; format check; commit with the detailed message                                              | 10    |
| T01.6  | Fast gates on the pushed tree: inventory, ruff floor, text gates, statix, VM-test lint                                  | 10    |
| T01.7  | Push; note the run id                                                                                                   | 5     |
| T01.8  | Watch the package step: a cache hit loads in a minute, a miss builds for about 70; read the save step's size line       | 12    |
| T01.9  | Watch the flake check; on red, read the failing step name before judging                                                | 12    |
| T02.1  | Read the hook; list its legs against CI's fast steps (ruff was missing)                                                 | 5     |
| T02.2  | Add the ruff leg: CI's exact command over the tracked Python files                                                      | 10    |
| T02.3  | Renumber the legs; header entry for the new leg                                                                         | 5     |
| T02.4  | Read the daemon's commit and push paths; write the 30-second constraint down                                            | 10    |
| T02.5  | Drop the devShell `shellHook` idea; state the reason in the hook header and in CONTRIBUTING                             | 5     |
| T02.6  | `shellcheck` and `sh -n` on the hook; format check on CONTRIBUTING; commit                                              | 10    |
| T03.1  | Hand-off row for the daemon: run the repo's fast gate before push, or format before commit; cite the sources            | 10    |
| T03.2  | Owner decides: a longer push budget plus an installed hook, or the daemon feature                                       | 5     |
| T03.3  | After the decision: one observed daemon push with the hook installed; read its duration                                 | 10    |
| T04.1  | Measure the green run: per-check durations from the CI log                                                              | 12    |
| T04.2  | Design the lanes: lint and eval lane; VM lanes of about three tests                                                     | 12    |
| T04.3  | Write the matrix; lockstep and README-name steps stay in one lane                                                       | 12    |
| T04.4  | actionlint; push; compare wall time with the serial run                                                                 | 12    |
| T05.1  | Timer sketch: newest run per owned repo red for more than N hours, then notify                                          | 12    |
| T05.2  | Hand-off row (repo: host-config) with the sketch and the thirteen-run evidence                                          | 5     |
| T06.1  | Supported-versions table: `master` and the latest release; replace the false sentence                                   | 5     |
| T06.2  | Format; read the diff; commit                                                                                           | 5     |
| T07.1  | Read the top notes of the four docs; pick one anchor line per doc                                                       | 12    |
| T07.2  | Write the anchor lines (Stalwart and parsedmarc versions) in the four docs                                              | 12    |
| T07.3  | Generalize `scripts/check-readme-versions.py`: one doc path per argument, one anchor rule                               | 12    |
| T07.4  | Add the four docs to the check in `flake-modules/checks.nix`                                                            | 12    |
| T07.5  | Planted-defect proof: a wrong version in each doc must fail                                                             | 12    |
| T07.6  | Build both checks; register in `tests/check-expected.json` and the README list; commit                                  | 10    |
| T08.1  | Audit: no gate script and no workflow step calls `rg`                                                                   | 10    |
| T08.2  | Write `.ignore`: the three archived corridors and the escape-hatch note                                                 | 5     |
| T08.3  | Prove it: result counts before and after; an explicit path still searches                                               | 5     |
| T09.1  | Fold the closed items of the "Verified" paragraphs into the ledger; keep the open ones                                  | 12    |
| T09.2  | Upstream list: keep the two open entries with their retirement conditions; move the closed ones                         | 10    |
| T09.3  | Pin-doctrine sentence: the contract test is the doctrine; the lock follows on advances                                  | 5     |
| T09.4  | Version lockstep, text gates, anchors; format; commit                                                                   | 10    |
| T10.1  | Owner decides wiki, homepage, CodeQL; apply with `gh api`                                                               | 5     |
| T11.1  | Owner decides C19; delete the file or install the app                                                                   | 5     |
| T12.1  | Freeze: no other session on `TODO_LIST.md`; list the row titles that reports pin                                        | 12    |
| T12.2  | Move the 38 blocked rows to `docs/planning/decision-batch.md`, one line each, titles kept                               | 12    |
| T12.3  | Rewrite the open rows to at most 400 characters with a link to their report                                             | 12 x4 |
| T12.4  | Header: keep the sweep date; the diary paragraphs go to git history (the commit message lists them)                     | 12    |
| T12.5  | Format; docs-gates freshness, annotate and routing green; commit                                                        | 12    |
| T13.1  | Script: a TODO table cell longer than 400 characters fails; self-test with a planted long row                           | 12    |
| T13.2  | Wire it into text-gates and the hook; commit                                                                            | 12    |
| T14.1  | `docs/changelog/0.1-to-0.4.md` with the old sections; a pointer line under Unreleased                                   | 12    |
| T14.2  | Fix anchors and links; the anchors gate green; commit                                                                   | 12    |
| T15.1  | Rows to one line plus a link to the proving README section                                                              | 12 x3 |
| T15.2  | Format; text gates; commit                                                                                              | 10    |
| T16.1  | Read the findings of the two red gates                                                                                  | 12    |
| T16.2  | Archive the reports older than 21 days by the ritual: banner, manifest row, README table                                | 12    |
| T16.3  | Annotate or route the unharvested items of the old reports                                                              | 12    |
| T16.4  | `buildflow --build-mode fast`: exit 0 on the docs-gates steps                                                           | 12    |
| T16.5  | Add docs-gates as a fail-open leg to the pre-push hook; commit                                                          | 10    |
| T17.1  | One sheet with the eleven decisions of section 6                                                                        | 12    |
| T17.2  | Each row: recommendation, cost of delay, the smallest yes                                                               | 12    |
| T17.3  | Owner answers, first pass: D1 and D2, C42, C44                                                                          | 12    |
| T17.4  | Owner answers, second pass: release, the one-shot, the all-latest cadence, branch protection                            | 12    |
| T17.5  | Owner answers, third pass: repo settings, renovate.json, the blobs, the hook install                                    | 12    |
| T18.1  | Design note: credential-file accounts; the webhook signing key is the pattern                                           | 12    |
| T18.2  | Option `credentials.<name>.secretFile`: type, description, assertion                                                    | 12    |
| T18.3  | The provision step reads the credential at apply time; the plan carries the path                                        | 12 x3 |
| T18.4  | Eval contract with a negative proof: no password value in the rendered plan                                             | 12    |
| T18.5  | VM subtest: an account from a credential file logs in                                                                   | 12    |
| T18.6  | README module section, ledger row; commit                                                                               | 10    |
| T19.1  | Owner verdict: retire or keep                                                                                           | 12    |
| T19.2  | If retire: delete the module, the package, the two tests, the docs rows                                                 | 12 x4 |
| T19.3  | If retire: `tests/check-expected.json` and the README row                                                               | 12    |
| T19.4  | If retire: `nix flake check`, the consumer contract run; commit                                                         | 12    |
| T19.5  | If keep: close the row with the verdict and the date to re-decide                                                       | 5     |
| T20a.1 | Design: one VM, the toplevel of train N-1, mail stored, then the switch to N                                            | 12    |
| T20a.2 | `tests/stalwart-upgrade-e2e.nix`: the two configs and the switch                                                        | 12    |
| T20a.3 | Boot on N-1; provision finishes; store one message through SMTP                                                         | 12    |
| T20a.4 | Switch the VM to N; wait for the boot-time provision to finish (never restart it)                                       | 12    |
| T20a.5 | Commit the skeleton with the boot and the switch working                                                                | 12    |
| T20b.1 | Assert: the account still logs in over IMAP; the stored message is there                                                | 12    |
| T20b.2 | Assert: the boot-time provision re-applied without error                                                                | 12    |
| T20b.3 | Assert: the role-permission one-shot of the new train applied                                                           | 12    |
| T20b.4 | Register: `tests/check-expected.json` and the README row                                                                | 12    |
| T20b.5 | Run it locally; commit                                                                                                  | 12    |
| T21.1  | Workflow: schedule and dispatch; osv-scanner over the vendored `Cargo.lock`                                             | 12    |
| T21.2  | Fail-soft shape: open or update one issue on findings; never a red gate                                                 | 12    |
| T21.3  | actionlint; one manual run; commit                                                                                      | 10    |
| T22.1  | Reproduce #563777 on the pinned module (verify before filing)                                                           | 12    |
| T22.2  | Fork, branch, the `Restart` line; `nix eval` the module                                                                 | 12    |
| T22.3  | PR text in the owner's voice; file; link the issue                                                                      | 12    |
| T22.4  | The same for #563651 while C42 is keep                                                                                  | 12    |
| T23a.1 | Outline: which option groups move, in which order of four passes                                                        | 12    |
| T23a.2 | Move the option groups into `modules/mail-server/options.nix`, one pass each                                            | 12 x4 |
| T23a.3 | Eval checks after each pass; the consumer contracts at the end                                                          | 12    |
| T23b.1 | Move the plan rendering into its own file, one block per pass                                                           | 12 x3 |
| T23b.2 | Move the assertions and the config into their files                                                                     | 12 x2 |
| T23b.3 | Eval checks and the consumer contracts after each file                                                                  | 12    |
| T23b.4 | Full flake check; commit                                                                                                | 12    |
| T24.1  | `nixosOptionsDoc` over the three modules in `flake-modules/checks.nix`                                                  | 12    |
| T24.2  | Render `docs/OPTIONS.md`; commit the generated file                                                                     | 12    |
| T24.3  | Lockstep check: regenerate and diff; planted drift must fail                                                            | 12    |
| T24.4  | Register the check; README row; commit                                                                                  | 12    |
| T25a.1 | Diff the vendored module against PR #552103's head `08a36c1`                                                            | 12    |
| T25a.2 | Re-vendor onto that head; re-apply the local patches one by one                                                         | 12 x3 |
| T25a.3 | Consumer contracts against the tree (override input)                                                                    | 12    |
| T25a.4 | Full battery; commit                                                                                                    | 12 x2 |
| T25b.1 | List the 0.16 gates (`since1_0`), the 0.16 tests and the vendored 0.16 package                                          | 12    |
| T25b.2 | Remove them; the migrate tests run on 1.x only                                                                          | 12 x2 |
| T25b.3 | Full battery; commit                                                                                                    | 12    |
| T26.1  | Hand-off row for the daemon: commit subject from the changed paths                                                      | 12    |
| T26.2  | Owner verdict on the twelve blobs: purge or accept                                                                      | 5     |
| T26.3  | If purge: filter-repo in a daemon pause, `--force-with-lease`, verify the size                                          | 12    |
| T27.1  | TODO rows for T03, T04, T05, T10, T24, T26; errata on the rows of section 7                                             | 12    |
| T27.2  | Format; freshness gate; commit                                                                                          | 12    |

## 5. Execution graph

```mermaid
flowchart TD
    T01["T01 CI package cache, one job"] --> T01w["T01 watch a run to its end"]
    T01w --> T04["T04 CI matrix lanes"]
    T01w --> R1["Release decision has evidence"]
    T02["T02 Pre-push ruff leg"] --> T03["T03 Named pusher, daemon hand-off"]
    T03 --> T16["T16 docs-gates into the push path"]
    T06["T06 SECURITY.md truth"]
    T08["T08 .ignore for frozen snapshots"]
    T07["T07 Version anchors in four docs"]
    T14["T14 CHANGELOG archive"]
    T15["T15 FEATURES diet"]
    T20["T20 In-place upgrade VM test"]
    T21["T21 CVE scan workflow"]
    T24["T24 Generated option reference"]
    T12["T12 TODO diet"] --> T13["T13 Row-length cap gate"]
    T27["T27 Backlog sync"]
    O["T17 Owner sitting"] --> T18["T18 C44 accounts"]
    O --> T19["T19 C42 verdict"]
    T19 --> T22["T22 Upstream PRs, only if keep"]
    O --> T10["T10 Repo settings"]
    O --> T11["T11 renovate.json"]
    O --> T23["T23 Split mail-server.nix"]
    O --> T25["T25 One server generation"]
    O --> T26["T26 Git history"]
    O --> R1
```

## 6. Owner decisions (one sitting, T17)

| Decision                   | Recommendation                                                                               | Cost of delay                                                  |
| -------------------------- | -------------------------------------------------------------------------------------------- | -------------------------------------------------------------- |
| D1 and D2                  | Decide before any further pre-production work                                                | three ROADMAP themes wait on D1 and D2                         |
| C42 parsedmarc             | Retire once one live season shows Stalwart's import is enough; keep only for file sinks      | 1,430 lines of tests and module, a 315 MB closure in every run |
| C44 account secrets        | A credential-file secret type on the webhook-key pattern                                     | no real account can be provisioned safely                      |
| Release v0.6.0             | Cut on the first green run of the new workflow                                               | SECURITY.md and the release page describe a train nobody runs  |
| Role-permission one-shot   | A runbook step per host now; a wrapper option later                                          | the next fleet build runs 1.4.0 on a 1.2.2 store without it    |
| All-latest cadence         | Security fixes at once; minor releases after seven days                                      | one release cost a 23-hour session and two context limits      |
| Wiki, homepage, CodeQL     | Wiki off; CodeQL default setup on                                                            | none                                                           |
| renovate.json (C19)        | Delete it                                                                                    | a live config whose note calls the module 0.15.5               |
| The twelve blobs           | Accept the weight; a history rewrite races the daemon                                        | 162 MiB raw in every clone                                     |
| id-token for FlakeHub      | Not needed while the GitHub half works; revisit if the 10 GB cap bites                       | none                                                           |
| Hook install in this clone | One command by the owner: `git config core.hooksPath .githooks`; it guards human pushes only | every human push skips the ruff, format and text legs          |
| Branch protection          | Keep the bypass while the daemon pushes without a gate                                       | every daemon push can ship a red master                        |

## 7. Errata (backlog claims corrected by this plan)

- "Read back CI after the next push": the row narrates eleven runs and
  skips `52066829996` of 2026-12-27 (a failure: a runner shutdown signal
  at minute 36 while the server compiled); thirteen runs failed or were
  cancelled before any workflow could cache; `52601495085` (the first
  attempt, a warm-up job) and `52618613233` then failed on F4 and F23;
  `52644044904` is the first run on the one-job workflow.
- "CI binary cache for the vendored server": the row asks for a token, the
  GitHub cache, a larger budget or a matrix. The GitHub Actions cache
  needs no token; T01 takes that option, in an explicit file cache
  (`0e2584d`), after the store cache action carried nothing (F4).
- "Purge the nine demo.qcow2 blobs": twelve blobs, 161.7 MiB raw (counted
  2026-12-28).
- "Fast gate before every push of master": the row asks where the gate
  lives. Not in a git hook for daemon pushes (F6); T03 carries the
  hand-off.
- CONTRIBUTING "Formatting gate" said the daemon "pushes WITHOUT running
  git hooks": corrected in T02 to the plain `git push` under a 30-second
  budget.
- The hook header said daemon pushes "bypass this hook entirely":
  corrected in T02.
- The status report of 2026-12-29 14:04, section d, item 1, says "someone
  pushed it": the pusher is the daemon (`operations.go:152`).
- CONTRIBUTING and the hook header said the clone was without
  `core.hooksPath` "from 2026-11-02 to 2026-12-29": it still is. The later
  date is the day the gap was found, not the day it closed (corrected in
  this session; the install is one owner command, section 6).
- The daemon committed the T02 edits of this session in seven heuristic
  commits (`559f904` to `0be7c57`) before a message could be written, and
  the push of 20:56 CET shipped them together with another session's
  status report (its own appendix records its gates). The fast gates ran
  on that exact tree first: all exit 0.
- F1 and the "Read back CI" row counted from `0240496` (2026-12-21)
  as the last success. `gh run view 50728753332` says that run was
  cancelled, its `nix flake check` job too; its one green check was
  Dependabot. The last success before `52664697200` was `47811508495`
  on `5d6a911` (2026-12-07); twenty-five CI runs failed or were
  cancelled in between.
- T01's import command was wrong for the runner (found 2026-12-30).
  `nix copy --from file://...` as the untrusted `runner` user is
  refused by the daemon ("lacks a signature by a trusted key"), and
  `--no-check-sigs` is dropped for untrusted clients (Nix 2.35.6,
  `src/libstore/daemon.cc`, reproduced locally). Run `52664697200`
  restored the cache in 2 s and rebuilt for 51 minutes. Fixed in
  `2507bac` (root, `--no-check-sigs`, one package per call); run
  `52694993876` imports in 24 s and builds nothing.
- The first run of the one-job workflow (`52644044904`) failed on a
  test race this plan did not know: `tests/stalwart-e2e.nix`
  restarted the provision unit while the boot-time apply ran. Fixed
  in `e657e10`; the transcript is `docs/probes/2026-12-30-ci-
  interrupted-apply/`, the open wrapper question a TODO row.
- The auto-commit daemon committed the docs of that transcript in
  four heuristic commits (`421e7a5`, `21547a1`, `fe7abcc`,
  `570b328`), and another session's feature commit (`a835c95`)
  shipped them with the first green run.

## 8. Execution log (this session)

Appended as tasks complete; the CI result is the last entry.

| Task | State            | Evidence                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| ---- | ---------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| T01  | done             | commits `f04f7ba` and `0e2584d`; run `52644044904` (cold: the packages built alone in 64 min, the cache saved, 231 MB); run `52664697200` (green, but the import was refused and it rebuilt for 51 min); `2507bac` fixes the import; run `52694993876`: restore 9 s, import 24 s, nothing compiled, the job 15 min 35 s                                                                                                                                                                  |
| T02  | done             | the ruff leg in `.githooks/pre-push` (`0be7c57`); header and CONTRIBUTING corrected again in `b920974`; the devShell `shellHook` rejected with F6; shellcheck 0.11.0 exit 0                                                                                                                                                                                                                                                                                                              |
| T06  | done             | `8f14ba0` (the content, swept up by the daemon) and `4f21901` (the message and the table alignment)                                                                                                                                                                                                                                                                                                                                                                                      |
| T08  | done             | `bf20424`; a repo-wide search for "stalwart" lists 147 files by default and 298 with `--no-ignore`; an explicit corridor path still searches it                                                                                                                                                                                                                                                                                                                                          |
| T27  | done             | `d03056e`: six rows added, five rows corrected, one header paragraph; the three markdown gates exit 0                                                                                                                                                                                                                                                                                                                                                                                    |
| CI   | done             | green twice: `52664697200` on `a835c95` (62 min) and `52694993876` on `2507bac` (15 min 35 s); twenty-five runs failed or were cancelled since `47811508495` (2026-12-07)                                                                                                                                                                                                                                                                                                                |
| T28  | done (unplanned) | `e657e10`: `tests/stalwart-e2e.nix` waits for the boot-time provision before it restarts it; green locally (473 s) and in both green runs. Found by run `52644044904`; transcript under `docs/probes/2026-12-30-ci-interrupted-apply/`                                                                                                                                                                                                                                                   |
| T29  | done (unplanned) | `2507bac`: the cache import runs as root with `--no-check-sigs`, one package per call (the runner is an untrusted client of the daemon). Proven by run `52694993876`                                                                                                                                                                                                                                                                                                                     |
| T30  | done (unplanned) | TODO rows: "Interrupted apply" and "Probe transcripts that two `.gitignore` rules keep out of the repository" added; the two CI rows deleted; the matrix-lanes row measured; README, CHANGELOG and AGENTS carry the facts                                                                                                                                                                                                                                                                |
| T20a | done             | `582b9f6` (first cut) and `118551c` (credential shape): `tests/stalwart-upgrade-e2e.nix`, one VM on the pin's 1.2.4, a needle mail, the switch to the vendored 1.4.0 through a specialisation of the booted system. The plan validator refused the first cut in 25 s, before any VM                                                                                                                                                                                                      |
| T20b | done             | assertions and registration in the first commit; GREEN on the first VM run (148 s locally) and on origin CI (run `52771552709`, 187 s on the runner): same store inode, password and mail survive, the switch re-ran the changed plan (12 updated, 1 created), the one-shot takes the roles 437/241/263 -> 480/276/298. Transcript `docs/probes/2026-12-30-inplace-upgrade-1.2.4-to-1.4.0/`; README, ledger item f, TODO, CHANGELOG, DOMAIN_LANGUAGE and AGENTS trap (f) carry the facts |

## Appendix A: coverage proof (every open TODO row)

Rows are named by the leading words of their title.

| Rows                                                                                                                                                                                                                                                                                                                                                                                                                                                                          | Covered by                       |
| ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------- |
| CI binary cache; Read back CI after the next push; Fast gate before every push (the first two were deleted on 2026-12-30, done)                                                                                                                                                                                                                                                                                                                                               | T01, T02, T03                    |
| Stale version-claim sweep; webui/server pairing (version half)                                                                                                                                                                                                                                                                                                                                                                                                                | T07                              |
| docs-gates battery red                                                                                                                                                                                                                                                                                                                                                                                                                                                        | T16                              |
| C54 docs-structure pack (the TODO header diary)                                                                                                                                                                                                                                                                                                                                                                                                                               | T12                              |
| In-place 1.x upgrade drill at every server advance                                                                                                                                                                                                                                                                                                                                                                                                                            | T20                              |
| E8.1 vulnix replacement                                                                                                                                                                                                                                                                                                                                                                                                                                                       | T21                              |
| README "Verified" shrink                                                                                                                                                                                                                                                                                                                                                                                                                                                      | T09                              |
| C42; dmarc-monitor live validation; E5.1 ARF assert (all retire with the module if the verdict is retire)                                                                                                                                                                                                                                                                                                                                                                     | T19                              |
| C44                                                                                                                                                                                                                                                                                                                                                                                                                                                                           | T18                              |
| Release decision; Fleet delivery of the role-permission one-shot; Branch-protection policy; Renovate; GitHub Discussions; Purge the blobs; Ratify the `[rec]` adoptions; aarch64 cache decision; Build-host IO saturation; BuildFlow binary freshness                                                                                                                                                                                                                         | T17 (the sheet)                  |
| Vendored-module drift; Upstream PR #552103 patch; Watch the nixpkgs stalwart rename; Vendored module package default                                                                                                                                                                                                                                                                                                                                                          | T25                              |
| Upstream watch nixpkgs #563651 and #563777                                                                                                                                                                                                                                                                                                                                                                                                                                    | T22                              |
| Mechanization queue P1/P3                                                                                                                                                                                                                                                                                                                                                                                                                                                     | T13 (the cap only)               |
| Fleet action from the 1.x default flip; Post-upgrade steps for migrated stores                                                                                                                                                                                                                                                                                                                                                                                                | T17, then their rows             |
| Not in this plan, by design: the four tracking phases, the SystemNix and BuildFlow rows (their repos), the vendor-train and webmail watches, the loaded-runner timeout audit, the CI cache-throttle policy, the parsedmarc IP-DB leg, the archive-freeze guard, the signing-key, JMAP, telemetry, Missing-From and one-shot test rows, the dev-loop helpers, the EventCatalog check, the dprint and BuildFlow residue rows, the mutation-test recipe, the T08 date correction | left in `TODO_LIST.md` unchanged |

## Appendix B: new rows this plan harvests into TODO_LIST (added 2026-12-29)

- T03 named pusher and the daemon hand-off (repo: projects-management-automation).
- T04 CI matrix lanes after the first green run.
- T05 dead-man alert for a red master (repo: host-config).
- T10 repo settings: wiki, homepage, CodeQL.
- T24 generated option reference.
- T26 daemon commit subjects (repo: projects-management-automation).
- T21 extends the E8.1 row instead of adding one.
- Interrupted apply, and the apply right after it (added 2026-12-30
  by the first run of the new workflow; not in this plan).
- Probe transcripts that two `.gitignore` rules keep out of the
  repository (found 2026-12-30 while filing the first one's
  transcript; not in this plan).
