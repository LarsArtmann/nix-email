# A provision apply interrupted mid-flight, and the apply after it (2026-12-29 and 2026-12-30)

Two CI runs of `stalwart-e2e` restarted `stalwart-provision.service`
while the boot-time apply was still running, because the test waited
only for ports 25 and 8080 (built-in listeners, up before the apply
ends). The apply that followed the kill converged once and failed
once. Both ran the vendored Stalwart 1.4.0 with the same store path
hash (`nsln7dljdkvsa0f2jdrjw3swdyly7ifn-...` on 2026-12-29 and on the
local host, `c4p9c4gv2px6x3s80dwlj4d2cmynfzqq-...` on 2026-12-30,
built on the runner). Both excerpts end in `.txt` because the
`*.log` rule of this repository's `.gitignore` keeps a `.log` file
out of it (`TODO_LIST.md`, the row about probe transcripts).

## Occurrence 1, 2026-12-29: the second apply converged

CI run `52601495085` (commit `0be7c57`, the two-job workflow). The
excerpt is `ci-52601495085-stalwart-e2e-provision-lines.txt`: the
run's `vm-test-run-stalwart-e2e>` lines that carry a `Plan:`, `Done:`,
`error:` or `✗` line of the apply, a `Main process exited` or `Failed
with result` line of the unit, or the test's restart command, ANSI
escapes stripped, duplicates dropped. Guest clock seconds stand in
brackets, the test driver's own clock in `[NN.NNs]`.

1. The boot-time apply (pid 1236) printed its plan at guest second
   56.48.
2. The test issued the restart at driver second 63.40; the unit's
   main process was killed at 57.35 (`code=killed, status=15/TERM`,
   `Failed with result 'signal'`). No `Done:` line exists for pid
   1236.
3. The restarted apply (pid 1255) printed its plan at 58.04 and
   ended at 73.93 with `Done: 3 destroyed, 11 updated, 11 created`.
   A first apply on a virgin store ends with `12 created` (the local
   run below), so one account had been created by the killed apply
   and the second apply matched it instead of creating it again.
4. The restart returned at driver second 98.40, after the unit's
   post-apply server restart.

## Occurrence 2, 2026-12-30: the second apply failed

CI run `52644044904` (commit `0e2584d`, the one-job workflow, the
first run whose VM tests started with the packages already built).
`nix flake check` failed in `stalwart-e2e` after 42 seconds of test
time: the test's `systemctl restart stalwart-provision.service`
exited 1. Three other VM tests had started in the same window
(`mail-facts-e2e` at 01:21:43 UTC, `stalwart-migrate` at 01:21:54,
`stalwart-bind-e2e` at 01:21:55), so the guest ran under load.

The excerpt is `ci-52644044904-stalwart-e2e-0122.txt`: every
`vm-test-run-stalwart-e2e>` line of the run's log whose CI timestamp
lies between 01:22:16 and 01:22:20 UTC, ANSI escapes stripped,
otherwise unedited.

1. The test waited for `stalwart.service` (driver 18.8 s), port 25
   (39.1 s) and port 8080 (39.8 s), then issued the restart at 39.84 s.
2. The boot-time apply was still running. Its management API answered
   at guest second 36.79, the apply (pid 1257) printed `Plan: 6
   updates, 1 create, 3 upserts, 4 reconciles` at 37.39 and its last
   line is `✓ Updated SystemSettings` at 38.11. The restarted apply
   below shows the `Account` reconcile as the op after that one.
3. The restart's stop landed at 38.55: `Main process exited,
   code=killed, status=15/TERM`, then `Failed with result 'signal'`.
   No `Done:` line exists for pid 1257.
4. The restarted unit answered at 38.92 and its apply (pid 1277) ran
   the same plan from 39.05. It failed at 39.70:
   ``✗ Reconcile Account failed: Account: create failed for `user1` (operation #8): Primary key violation (primaryKeyViolation)``,
   `Property: email`, `Object: Account`, then `Done: 7 updated,
   1 failed`, `error: Account: create failed ...`, and the unit exited
   with status 1 at 39.77.
5. The sibling node `flood` was not restarted. Its apply (pid 1101)
   printed `Upserted WebHook` at 38.14; no `Done:` line of it lies
   inside the excerpt.

## Verdict

- PROVEN by these transcripts: ports 25 and 8080 answer before the
  boot-time apply has ended, and a restart in that window kills the
  apply. The apply after the kill is not guaranteed either way: it
  converged on 2026-12-29 (0.7 s after the kill, 16 s long under
  load) and failed on 2026-12-30 (0.5 s after the kill, 0.65 s long),
  on `Account` `user1`, property `email`.
- NOT proven: why the second one failed. The reading that fits both
  runs is a race: the killed client's last create still landed
  server-side after the second apply had listed the existing
  accounts. The alternative, a half-written row that every later
  apply refuses, is not excluded for the failing run: its store was
  destroyed with the VM, and no third apply ran.
- NOT a statement about the wrapper's plan: the same plan applies
  green on every unloaded host, second apply included.

## What was done about it

`tests/stalwart-e2e.nix` waits for the boot-time unit to finish before
it restarts it (commit `e657e10`), the rule AGENTS.md has carried
since 2026-12-23. The local run of that commit (`nix build
.#checks.x86_64-linux.stalwart-e2e`, green, 473 s) shows the shape the
test meant to have all along: the wait for the boot-time unit took
32.6 s of driver time after port 8080 answered, and the second apply
on the settled store ended with `Done: 21 updated, 1 created`. So the
test's restart had landed mid-apply on the fast host too; the second
apply simply converged there.

The wrapper question (does a later apply always converge?) is the
`TODO_LIST.md` row "Interrupted apply".
