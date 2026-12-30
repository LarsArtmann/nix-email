# The in-place 1.x upgrade, 1.2.4 to 1.4.0 (2026-12-30)

The first transcript of `tests/stalwart-upgrade-e2e.nix` on the origin
runner: CI run `52771552709` on `2a5da3d`, in the job's `nix flake
check` step, 186.69 s on the test's own clock (the 4-core runner; the
first local run took 147.88 s). It is the evidence behind README ledger
"Stalwart 1.x" item (f), the in-place half: until this run the one-shot
was proven on a MIGRATED store only, and "a 1.2.x store opened by 1.4.0
in place" was unverified.

## What the VM did

1. Booted on the PREVIOUS server line, the pin's `stalwart_1` 1.2.4.
   `readlink /proc/<pid>/exe` named
   `/nix/store/1ais5nxg5gqryzar3g0iq4rix3m1snkw-stalwart-1.2.4/bin/stalwart`
   as the running binary and `stalwart --version` printed `1.2.4`. The
   boot-time apply finished; a needle mail was stored for `user1`
   through authenticated submission on 587 and seen over IMAP.
2. Ran `/run/current-system/specialisation/next-train/bin/switch-to-configuration
   switch`, a specialisation of the booted system in which only the
   server package differs. The switch stopped and started both units
   (`stopping the following units: stalwart-provision.service,
   stalwart.service`). The vendored 1.4.0 opened the same store: the
   running binary was
   `/nix/store/yzfrm75ix9qxzjxjbk8837d3dcdp0mph-stalwart-1.4.0/bin/stalwart`,
   the store directory's inode was 182 before and after, and a marker
   file placed before the switch was still there. The provision unit
   changed with the plan (a new apply script), so the switch re-ran it
   on the upgraded store: `Plan: 3 updates, 1 create, 2 upserts, 4
   reconciles (10 objects)`, `Done: 12 updated, 1 created`.
3. `user1` logged in over IMAP with the 1.2.4 password and found the
   needle mail.
4. Role dumps before the one-shot (`role-permissions-before.jsonl`):
   `System Administrator` 437, `Group` 241 and `User` 263 enabled
   permissions, no calendar-link permission in any of them. ONE restart
   with `STALWART_UPDATE_ROLE_PERMISSIONS=true` (a runtime drop-in
   under `/run`, removed afterwards) gave 480 / 276 / 298
   (`role-permissions-after.jsonl`) - the counts the migrated store of
   `../2026-12-28-migrate-1x-rehearsal-1.4.0/` ends with.
5. A further apply of the plan: `Done: 12 updated, 1 created`, the
   unit's result `success`, and the needle mail still there.

## Verdict

- A store written by 1.2.4 opens in 1.4.0 in place: no migration tool,
  no store copy.
- Without the one-shot the upgraded server runs with 1.2.4-era default
  permissions: 43, 35 and 35 permissions short of the 1.4.0 set (the
  calendar-link set and the permissions added between the two lines).
  One restart with the variable converges them.
- Upgrading a 1.2.4 host in place therefore takes the deploy (the
  switch) and then ONE restart with
  `STALWART_UPDATE_ROLE_PERMISSIONS=true`.

## NOT proven here

- The demo disk (`demo.qcow2`) across trains, the webadmin blob stored
  on first boot, JMAP and CalDAV data (the test store holds one account
  and one mail): TODO_LIST "In-place upgrade on the demo disk".
- Any 0.x origin: a 0.16 store still needs stalwart-migrate
  (`../2026-12-28-migrate-1x-rehearsal-1.4.0/`).
- A downgrade, and a 1.3.x store as the origin.

## Files

- `ci-52771552709-stalwart-upgrade-e2e.txt`: the driver lines and the
  guest lines about Stalwart and the switch, kernel boot noise and port
  probes dropped. `.txt`: the `*.log` rule of this repository's
  `.gitignore`.
- `role-permissions-before.jsonl`, `role-permissions-after.jsonl`: the
  three default roles with their enabled permissions, one JSON object
  per line, keys sorted. To recount: the number of keys of
  `enabledPermissions` per line.
