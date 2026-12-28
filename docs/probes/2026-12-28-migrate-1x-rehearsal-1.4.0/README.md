# Migration rehearsal on Stalwart 1.4.0 with stalwart-migrate 1.2.0 (2026-12-28)

The `stalwart-migrate-1x-e2e` check re-run on the advanced vendor train
(server **1.4.0**, vendored tool **1.2.0**, 0.16 seeding node at the
`23bf3288` pin's `stalwart_0_16` 0.16.27), with its one-shot subtest
rewritten the same day for the 1.4.0 upgrade instruction. Two green
runs: the rehearsal alone first (4 min, EXIT 0, before the rewrite, the
old assertion still true), then inside the nine-check VM battery with
the new assertions (EXIT 0, 11 subtests; `rehearsal-excerpt.log`).

## What the run proves

- **Tool -> server pairing.** The in-guest `stalwart --version` dump is
  `1.4.0` and `stalwart-migrate --version` is `stalwart-migrate 1.2.0`;
  both are asserted, so a bump that silently kept an old closure fails.
- **1.2.0 still reads a schema-6 0.16 store.** `prepare` reported
  `38 objects to write, 2 dropped, 106 warnings, 0 errors, 5 questions
  answered now` (1.1.0 on the same seed: 37 objects, 108 warnings);
  `run --final --yes` ended `run 1: ok`, `verify: 1 accounts checked,
  0 mismatches`, the run log record saying `"edition":"community"` (the
  OSS build contract). The exact-version schema gate (README ledger) is
  unchanged: 0.16.27 is the seeding version at the new pin too.
- **The cutover contract holds on 1.4.0**: the 0.16 password and the
  needle mail survive, the migrated roles are `System Administrator`,
  `Tenant Administrator`, `Group`, `User`, the orphan journal tracer is
  purged, and the declarative plan re-applies.
- **The 1.4.0 role-permission one-shot works on a migrated store, and
  adds exactly the calendar-link set.** The migrated store arrives
  with `System Administrator` 475, `Tenant Administrator` 53, `Group`
  270 and `User` 292 enabled permissions and no calendar-link
  permission anywhere. ONE restart with
  `STALWART_UPDATE_ROLE_PERMISSIONS=true` (a runtime drop-in under
  `/run/systemd/system/stalwart.service.d/`) adds to `System
  Administrator` the five `sysCalendarLink{Get,Query,Create,Update,
  Destroy}` (475 -> 480) and to `Group` and `User` those five plus
  `calendarLinkPublish` (270 -> 276, 292 -> 298); `Tenant
  Administrator` is unchanged and nothing is removed. That is the
  1.4.0 upgrade instruction to the letter. The v1.3 permissions are
  NOT added here because they are already present: the 1.2.0 tool
  writes them into the migrated default roles (`sysBrandingGet` and
  `sysBrandingUpdate` are in the BEFORE dump; on 1.1.0 they were the
  ones the one-shot had to add, 2026-12-14).

## Assertions (rewritten 2026-12-28, all transcribed from this transcript)

`grep -q sysBrandingGet` on the after-dump (kept from 2026-12-14);
`! grep -q sysCalendarLinkGet` and `! grep -q calendarLinkPublish` on
the before-dump; `grep -q sysCalendarLinkGet` and `grep -q
calendarLinkPublish` on the after-dump. All file-based, no pipes.

## Method

`nix build` of the nine VM checks with `-L`, output redirected to a
log. The role dumps come from `stalwart-cli query Role --json --fields
description,enabledPermissions` (CLI 2.0.1) before and after the
restart; the diff was parsed from the two dumps in the transcript with
jq (the JSON lines in the excerpt are cut at 240 columns; the diff
lines carry the full result).

## Files

- `rehearsal-excerpt.log` - subtest list, prepare/run summaries, the
  version dumps, the one-shot restart, both role dumps (cut), the
  permission diff
