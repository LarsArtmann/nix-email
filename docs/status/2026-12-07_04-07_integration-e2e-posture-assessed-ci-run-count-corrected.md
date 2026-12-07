# Status 2026-12-07 04:07: integration and E2E test posture assessed, one count corrected, nothing built

_Scope line._ **Verified here:** `date` (2026-12-07 04:07); `ls tests`
and `wc -l tests/*.nix` (15 files, 4,946 lines); `cat
tests/check-expected.json`; `rg` over TODO_LIST.md and FEATURES.md for
test-related rows; `gh run list --limit 8` on LarsArtmann/nix-email
(9 rows returned); `gh run view --json jobs` on runs 47526052635 and
47357844939 (failed step names only); `gh run view --json headSha` on
run 47545391050; `git rev-list --left-right --count
origin/master...HEAD` (`0 0`); `git status --short` (clean before this
file); `pgrep -af crush` (94 matching lines, so other sessions are
alive on this host). Commit at report time: `15bc489`. **NOT verified
here:** `nix flake check` and every individual test (nothing was
built or run locally; all green claims are CI's and belong to commit
`15bc489`); `nix eval .#checks.x86_64-linux --apply
builtins.attrNames` (the check set was read from the JSON file, not
from eval); the logs of the two cancelled runs and of failure
47357844939; any test file's contents (no `.nix` file under `tests/`
was opened); the subtest counts, which are FEATURES.md's wording and
not a fresh count. Session scope was one question ("How are we on
integration and E2E tests?") plus this report; nothing else was
researched.

## a) FULLY DONE

1. **Test inventory answered.** Read the test tree and the canonical
   check list and reported the layers. Evidence: the commands in the
   scope line; no file changed by the session before this report.
2. **CI state read back.** Run 47545391050, conclusion `success`, one
   job (`nix flake check`), on `headSha` `15bc489`, which is HEAD and
   equals `origin/master`. So the full gate is green on the exact
   commit this report describes.
3. **Both CI failure classes named.** Runs 47526052635 (2026-12-05
   13:37Z) and 47357844939 (2026-12-04 14:48Z) each failed in step
   "Enforce formatting: alejandra (.nix) + dprint (fail-closed)" and
   in no other step. Neither is a test failure.

## b) PARTIALLY DONE

1. **The answer I gave had one wrong number and two soft numbers.**
   - Works: the layers, the suite list, the blocked items.
   - Open: corrected below in (d) item 1. The corrections are stated
     in this report only; the chat answer cannot be amended.
   - Blocker: none. Effort: S (already done by writing this).

## c) NOT STARTED

1. **A local `nix flake check` or any single-check build.** Not
   attempted: the question was a status question, and the CI run on
   the pinned commit already covers it. Still wanted only if the
   owner distrusts CI.
2. **Opening a test file.** No `tests/*.nix` content was read, so I
   cannot say what any subtest asserts beyond FEATURES.md's prose.
   Priority: medium, needed before any edit to a test.
3. **`docs/status/README.md`.** This repo has no live-reports index
   (`rg` for the previous report's filename finds no referrer), so a
   new report is registered nowhere. See (e) item 4.

## d) TOTALLY FUCKED UP

1. **My chat answer miscounted the CI runs.** I wrote "7 of the last 10
   runs are green". The list I had in hand held 9 rows: 5 success, 2
   failure, 2 cancelled. The correct statement is 5 of 9. Severity:
   low for the repo, real for trust in the answer. Root cause: I
   wrote the summary from impression instead of counting the rows.
   Mitigation: this report; the per-run ids in (a) item 3 and the
   scope line are the evidence to trust.
2. **I said "7 suites" for the VM layer.** `tests/check-expected.json`
   lists 8 VM E2E checks on x86_64: deliverability-e2e,
   parsedmarc-e2e, stalwart-bind-e2e, stalwart-e2e, stalwart-e2e-v1,
   stalwart-migrate-1x-e2e, stalwart-migrate-e2e, stalwart-relay-e2e.
   Seven distinct files, eight checks. Low severity.
3. **I attributed the two cancellations to "superseded runs" without
   reading their logs.** The step detail I quoted (cancelled at step
   15 of 31) came from the 2026-12-05 16:11 report, not from a
   command in this session. The cause is probably right and is
   unverified here.
4. **Pre-existing, not caused by this session:** SystemNix's
   `tests/test-nix-email.nix` is red at its own lock (TODO_LIST.md
   line 93, measured 2026-12-03: `attribute 'authUsername' missing`).
   Severity high for the consumer, none for this repo. Root cause is
   known and the fix text is written in that row; it needs their
   session or your nod. Not re-measured today.

## e) WHAT WE SHOULD IMPROVE

1. **Count from the output, never from the impression.** A run list
   is 9 rows; `gh run list --json conclusion --jq 'group_by'` would
   have printed the true tally in one call. Impact: a wrong number in
   the first answer costs the reader a re-check of everything after
   it. Fix: use the JSON tally whenever a summary says "N of M".
2. **Read the check set through eval, not through the file.** AGENTS.md
   already says the attrNames eval is the live truth and
   `check-expected.json` is the pin. I read the pin only. Impact: a
   lockstep drift would have been invisible. Fix: one
   `nix eval .#checks.x86_64-linux --apply builtins.attrNames` call in
   any test-posture answer.
3. **Quote subtest counts with their provenance.** "19/19" is
   FEATURES.md's claim dated 2026-10-19. I did say so in one clause
   and it should be on every count. Fix: pair each count with its
   source and date, or drop it.
4. **This repo has no `docs/status/README.md`.** crush-config keeps a
   "Live reports" table; here 5 live reports and an `archived/` dir
   exist with nothing pointing at the live ones. Impact: a new
   session must `ls` and guess which report is current. Fix: add the
   index (low effort) or record in AGENTS.md's "Documentation map"
   that no index is wanted.
5. **Subtest counts drift inside FEATURES.md prose.** Feature rows
   carry test outcomes ("GREEN 5/5 subtests 2026-10-17") that age with
   every rewrite of the test file. Fix: keep the date and commit next
   to each count, which the rows mostly do, and avoid copying those
   counts into chat without the date.

## f) Up to 50 things to get done next

Harvest note: rows 1 to 3 already exist in TODO_LIST.md (line numbers
given); they are restated here for ranking, not as new work.

| #  | Task                                                                                                                                                                                                                       | Impact   | Effort | Category      |
| -- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- | ------ | ------------- |
| 1  | Fix SystemNix `tests/test-nix-email.nix` to assert the 1.2.2 relay `auth` object (TODO_LIST.md line 93)                                                                                                                    | Critical | S      | Bug           |
| 2  | Write the 1.2.x post-upgrade steps for migrated stores into the runbook and hand off to pbx-artmann (TODO_LIST.md line 94)                                                                                                 | High     | M      | Documentation |
| 3  | Run the 0.16 to 1.x migration on pbx-artmann before its next switch onto master (TODO_LIST.md line 92)                                                                                                                     | High     | M      | Bug           |
| 4  | Rebuild `stalwart-e2e` and `stalwart-e2e-v1` on a later day so the flood subtest has two green runs each (TODO_LIST.md line 135)                                                                                           | Low      | S      | Quality       |
| 5  | Prove the dmarc-eval assertions can fail by removing the `Environment` line in a scratch eval (TODO_LIST.md line 126)                                                                                                      | Low      | S      | Quality       |
| 6  | Decide C42: retire or keep `services.dmarc-monitor` (TODO_LIST.md line 85)                                                                                                                                                 | High     | S      | Documentation |
| 7  | Add a `docs/status/README.md` live-reports table, or record that none is wanted                                                                                                                                            | Low      | S      | Documentation |
| 8  | Run `nix eval .#checks.x86_64-linux --apply builtins.attrNames` once and diff it against `tests/check-expected.json`                                                                                                       | Medium   | S      | Quality       |
| 9  | Read the logs of cancelled runs 47531402979 and 47532155118 and confirm the superseded-push cause                                                                                                                          | Low      | S      | Quality       |
| 10 | Read the log of failure 47357844939 (2m18s, 2026-12-04) and confirm it is the same formatting class                                                                                                                        | Low      | S      | Quality       |
| 11 | Make the formatting step run before the VM steps in ci.yml, so a dprint red costs 2 minutes, not 8 to 12                                                                                                                   | Medium   | S      | Quality       |
| 12 | Run the SystemNix contract read-only against this tree after any change to what the wrapper renders (the consumer-contract rule in DOMAIN_LANGUAGE)                                                                        | High     | S      | Quality       |
| 13 | Same for pbx-artmann's four contract checks (`nix-email-contract`, `-flip`, `-cut`, `-retire`)                                                                                                                             | High     | S      | Quality       |
| 14 | Verify pbx-artmann's `stalwart-host-wiring` check is green on their master, then delete TODO_LIST.md line 96                                                                                                               | Low      | S      | Cleanup       |
| 15 | Run dmarc-monitor once against a real IMAP mailbox (blocked on the D1 rua mailbox decision, TODO_LIST.md line 87)                                                                                                          | High     | S      | Quality       |
| 16 | Run one real Resend smoke with `relay.secretFile` (blocked on an API key, TODO_LIST.md line 159)                                                                                                                           | High     | S      | Quality       |
| 17 | Close the bandit and vulture scope question and decide whether buildflow's PERF, FURB and BLE rules move into CI (TODO_LIST.md line 97)                                                                                    | Low      | S      | Quality       |
| 18 | Confirm catalog.home.lan renders the vendored versions (TODO_LIST.md line 129)                                                                                                                                             | Low      | S      | Documentation |
| 19 | Add a negative proof for each eval-contract check the way row 5 does for dmarc-eval: one deliberate break, one expected throw                                                                                              | Medium   | M      | Quality       |
| 20 | Add a `--no-build` eval smoke of all checks to the CI job ahead of the VM builds, so an eval break fails fast                                                                                                              | Medium   | S      | Quality       |
| 21 | State the subtest count per VM suite from a driver log in a dated transcript under `docs/probes/`, and point the FEATURES rows at it                                                                                       | Low      | M      | Documentation |
| 22 | Add an aarch64 job that evals the full check set without building, as a standing guard on the arch split                                                                                                                   | Low      | S      | Quality       |
| 23 | Check whether a store written by stalwart-migrate 1.0.9 gets 1.2.x-complete default roles and an update task on first start, by querying Role and SpamFilterMaintenance in the migrate-1x rehearsal (TODO_LIST.md line 94) | High     | M      | Quality       |
| 24 | Decide wrapper or consumer ownership for the 1.2.x post-upgrade steps (TODO_LIST.md line 94)                                                                                                                               | High     | S      | Documentation |
| 25 | Re-measure the SystemNix contract at their lock after their fix lands and record the green log under `~/cache/nix-email-logs/`                                                                                             | Medium   | S      | Quality       |
| 26 | Wire the SystemNix half of deliverability alerts (TODO_LIST.md line 89)                                                                                                                                                    | High     | S      | Feature       |
| 27 | Add the trail-based log alert rules in SystemNix (TODO_LIST.md line 91)                                                                                                                                                    | Low      | S      | Feature       |
| 28 | Annotate the five live reports under `docs/status/` against today's tree, or archive the resolved ones                                                                                                                     | Low      | M      | Cleanup       |
| 29 | Keep the live-report count at or under the cadence limit when this report makes six                                                                                                                                        | Low      | S      | Cleanup       |
| 30 | Check that the text gates allow the wide tables in TODO_LIST.md, which render with thousand-character cells                                                                                                                | Low      | S      | Quality       |

Items beyond 30 would be invention: nothing in this session supports
them. Rows 8 to 12 and 19 to 22 are my own proposals and have no
TODO_LIST row yet.

## g) Questions

1. **C42, keep or retire `services.dmarc-monitor`?** Stalwart now
   ingests DMARC and ARF reports natively and TODO_LIST.md line 85
   says no evidence gap is left. I cannot pick a posture for you. It
   decides whether row 15 is still worth doing.
2. **May this repo edit SystemNix's `tests/test-nix-email.nix`
   (one conditional branch), or does it wait for a SystemNix
   session?** DOMAIN_LANGUAGE forbids editing a consumer's tree from
   here, TODO_LIST.md line 93 asks for the same nod, and their gate
   is red today.
3. **Do you want a `docs/status/README.md` index here?** crush-config
   has one and this repo does not. I can build it, but it is a
   documentation-map decision, and AGENTS.md's map names no such file.
