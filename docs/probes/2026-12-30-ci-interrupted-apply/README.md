# A provision apply interrupted mid-flight, and the apply after it (2026-12-30)

CI run `52644044904` (commit `0e2584d`, the one-job workflow, GitHub
hosted runner, vendored Stalwart 1.4.0) was the first run in which the
VM tests started with the packages already built. `nix flake check`
then failed in `stalwart-e2e` after 42 seconds of test time: the
test's own `systemctl restart stalwart-provision.service` exited 1.
Five VM tests had started within twenty seconds of each other
(log lines 01:21:36 to 01:21:55 UTC), so the guest ran under load.

## What happened, in the guest's own words

The transcript is `ci-52644044904-stalwart-e2e-0122.log`: every
`vm-test-run-stalwart-e2e>` line of the run's log whose CI timestamp
lies between 01:22:16 and 01:22:20 UTC, ANSI escapes stripped,
otherwise unedited. Guest clock seconds stand in brackets, the test
driver's own clock in `[NN.NNs]`.

1. The test waited for `stalwart.service` (18.8 s), port 25 (39.1 s)
   and port 8080 (39.8 s), then issued the restart at 39.84 s.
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
5. The sibling node `flood` was not restarted and its apply (pid
   1101) completed its four reconciles.

## Verdict

- PROVEN by this transcript: ports 25 and 8080 are built-in listeners
  and answer before the boot-time apply has ended; a restart in that
  window kills the apply; and the apply started 0.4 s after the kill
  failed instead of converging, on `Account` `user1`, property
  `email`.
- NOT proven: why. Two candidate mechanisms are not separated here.
  Either the killed client's last request still landed server-side
  after the second apply had listed the existing accounts (a race, and
  a LATER apply would converge), or the interrupted create left a
  half-written row (a store every later apply refuses). One
  occurrence, one server version, no read-back of the store.
- NOT a statement about the wrapper's plan: the same plan applies
  green on every unloaded runner and host, second apply included.

## What was done about it

`tests/stalwart-e2e.nix` waits for the boot-time unit to finish before
it restarts it (commit `e657e10`), the rule AGENTS.md has carried
since 2026-12-23. The wrapper question (does a later apply converge?)
is the `TODO_LIST.md` row "Interrupted apply".
