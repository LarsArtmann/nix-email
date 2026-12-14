# Migration rehearsal on Stalwart 1.2.4 with stalwart-migrate 1.1.0 (2026-12-14)

The `stalwart-migrate-1x-e2e` check re-run on the advanced vendor train
(server **1.2.4**, vendored tool **1.1.0**, 0.16 seeding node at the
`c555305` pin's `stalwart_0_16` 0.16.27), after two subtests were added
to it the same day: a transcript version pin and a proof of the 1.2.4
role-permission one-shot on a MIGRATED store. Exit 0, 11 subtests
(`rehearsal-excerpt.log`).

## What the run proves

- **Tool -> server pairing.** The in-guest `stalwart --version` dump is
  `1.2.4` and `stalwart-migrate --version` is `stalwart-migrate 1.1.0`;
  both are asserted, so a bump that silently kept an old closure fails.
- **1.1.0 still reads a schema-6 0.16 store.** `prepare` reported
  `37 objects to write, 2 dropped, 108 warnings, 0 errors, 5 questions
  answered now`; `run --final --yes` ended `run 1: ok`, `verify: 1
  accounts checked, 0 mismatches`, with the run log record saying
  `"edition":"community"` (the OSS build contract).
- **The cutover contract holds on 1.2.4**: the 0.16 password and the
  needle mail survive, the migrated roles are `System Administrator`,
  `Tenant Administrator`, `Group`, `User`, the orphan journal tracer is
  purged, and the declarative plan re-applies.
- **The 1.2.4 role-permission one-shot works on a migrated store.** The
  migrated `System Administrator` role arrives with 435 enabled
  permissions and no `sysBrandingGet`. ONE restart with
  `STALWART_UPDATE_ROLE_PERMISSIONS=true` (a runtime drop-in under
  `/run/systemd/system/stalwart.service.d/`) raises it to 437: exactly
  `sysBrandingGet` and `sysBrandingUpdate` are added, nothing is
  removed, and `Tenant Administrator` (47), `User` (263) and `Group`
  (241) are unchanged. Two readings follow: the tool-written store
  already carries every other post-1.0.0 default permission, and the
  `sysMessagingGateway*` part of the 1.2.4 upgrade instruction does not
  apply to the OSS server - those permissions exist only under
  `#[cfg(feature = "enterprise")]`
  (`crates/registry/src/schema/enums.rs` at v1.2.4).

## Method

`nix build .#checks.x86_64-linux.stalwart-migrate-1x-e2e --no-link -L`,
output redirected to a log. The role dumps come from
`stalwart-cli query Role --json --fields description,enabledPermissions`
(CLI 2.0.1) before and after the restart; the diff was parsed from the
two dumps in the transcript (the JSON lines in the excerpt are cut at
240 columns; the diff lines carry the full result). The first run of the
day (before the two subtests existed) was green as well.

## Files

- `rehearsal-excerpt.log` - subtest list, prepare/run summaries, the
  version dumps, the one-shot restart, both role dumps (cut), the
  permission diff
