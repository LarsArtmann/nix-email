> **Live remainder:** archived 2026-12-27 by the cadence ritual. This
> report has no §f heading; its "Open (routed)" list points at the
> TODO_LIST rows of the 2026-12-04 harvest and at owner decisions. It
> holds none of the 16 unharvested items `freshness --audit-all`
> lists in other live reports, and `annotate` is CLEAN; owning
> sections live in the living docs (TODO_LIST.md, ROADMAP.md).

# 2026-12-04 06:25 CET - Closeout: every 20-32 item executed, full gate GREEN (buildflow 0, flake check 0)

Scope: the released wait after the 2026-12-03 20-32 report. Executed with six
targeted `glm-5.3-flash` subagents (CI/fleet read, demo-VM evidence, nix
proofs, docs-health, docs rules, cleanup) plus parent fixes and the final
gate. Baseline: HEAD `afde00e`. Nothing was pushed by this session.

## a) FULLY DONE

1. **CI green on the pushed master.** Run `47183870003` on `84e1cc6`:
   SUCCESS, explicit `✅` lines for `stalwart-e2e`, `stalwart-e2e-v1`,
   `parsedmarc-e2e`, `dmarc-eval`. Older reds classified: 2x cache-API
   infra (`ResourceExhausted`), the rest real and fixed earlier today
   (TODO_LIST pipes, archived pipes, README versions, dprint).
2. **Demo VM evidence on 1.2.2** (`docs/probes/2026-12-03-demo-smoke-1.2.2/`):
   `demo-smoke.py` 5/5 PASS exit 0; CardDAV suite 17/18 (same single FAIL
   T04.4 as the 0.16 baseline; T04.5 proven a timing artifact); JMAP
   session excerpt + telemetry series dump archived; TELEMETRY/MONITORING
   dated notes and the README "Verified 2026-12-03" list updated. No QEMU
   survives.
3. **Final gate on the final tree:** `buildflow --max-time 30m` EXIT 0
   (warnings only: stale BuildFlow binary, 1.24 GB state DB, both in the
   BuildFlow repo lane), `nix flake check` EXIT 0, `text-gates` EXIT 0,
   `docs-gates annotate` CLEAN, `freshness --audit-all` zero unharvested.
4. **Negative proofs for the two new `dmarc-eval` assertions.** Pre-fix
   each removal died with `attribute 'Environment' missing` before the
   assertion could speak; `tests/dmarc-eval.nix` now uses `or` defaults so
   the assertions own the throw. Transcripts
   `/tmp/dmarc-eval-negative-cache{home,dir}.log`.
5. **Second forced runs green:** `stalwart-e2e` and `-v1` `--rebuild` EXIT
   0, flood subtest 3x220 + 7 HANGUP both times.
6. **Migrate-1x rehearsal asserts the four migrated roles** (`System
   Administrator`, `Tenant Administrator`, `Group`, `User`) from a
   `query Role` dump, two green runs. `SpamFilterMaintenance` is NOT
   assertable: `query`/`describe` answer `unknown object`, and 1.2.2
   schedules it only conditionally (`defaults.rs:569`). Left as a dump.
7. **Host proof script** `scripts/host-parsedmarc-ipdb-cache.py`: control
   unit reproduces the trap (`IPDB_CANDIDATE=/.cache/parsedmarc`, chosen
   `/tmp/parsedmarc-*`), pin unit resolves `/var/cache/parsedmarc/parsedmarc`
   and writable. CHANGELOG entry added.
8. **Docs-health:** 34 reports archived (all of `docs/status/`), ~1,150
   tool-applied verdicts, 21 TODO_LIST rows, 4 ROADMAP entries, 17
   historical strikes. Superseded 16-33 statements and the wrong
   SystemNix lock claims in the 11-13 and 06-51 reports annotated inline.
9. **AGENTS.md trimmed 479 to 219 lines** (BuildFlow max 220): every rule
   moved into `CONTRIBUTING.md` (wrapper-change rules, VM debug loops
   incl. a "Host sandbox probe" recipe and "Known fixture traps", gate
   mechanics, formatting/text-gate traps); audit found one dropped option
   path, restored.
10. **Docs:** THREAT_MODEL carries the new parsedmarc cache path;
    CONTRIBUTING carries the DynamicUser/XDG trap and the host sandbox
    probe recipe; README dmarc-monitor docs mention `CacheDirectory`.
11. **Cleanup:** `result*` symlinks and listed scratch files trashed; the
    flat log files merged into `~/cache/nix-email-logs/2026-12-03/`
    (8 name collisions kept as `*.root`, nothing deleted).

## b) Facts that closed open rows

- **pbx-artmann runs NO parsedmarc** (`hosts/pbx/mail.nix:253`, native
  Stalwart ingestion instead): the "IP-DB re-download on their host"
  worry is void. It tracks `master`, lock at `84e1cc6`.
- **SystemNix already fixed its mirror** (commit `c8fe7a846`, nested
  `relay.auth."@type"` shape); nothing to hand off. Residual: a comment
  citing rev `6a162b14` (their repo).
- **Stalwart unit is NOT DynamicUser** (static `stalwart` user, module
  `default.nix:448`): no env parity fix needed.
- **`packages.stalwart-migrate` is a pure re-export** of the pin's 1.0.9.
- **Bulwark** NixOS/nixpkgs#574920 still OPEN; row stays BLOCKED.
- **EventCatalog hub is stale:** `build-stamp.json` `builtAt`
  `2026-11-26T03:27:59Z`, dist tip `450fa5e`; our export has NOT been
  picked up (hub build lane, not this repo).

## c) Fucked up this session

1. The docs-health lane's "repair" of two frozen September rows COLLAPSED
   table cells and turned the hermetic `text-gates` red (first final gate:
   buildflow 69, flake check 1). Fixed by hand with correct cell counts;
   lesson: `check-rows` green does not imply the pipe lint is green, run
   `scripts/check-md-table-pipes.sh` over every archived file the tool
   touched BEFORE the gate.
2. The demo-VM lane hung 8h on `job_output` of a VM shell that never
   exits (work was complete at 23:00). Stopped by hand. Lesson: a subagent
   must never block on a shell ID that owns a long-running VM.
3. README carried two "space stripped around inline code" findings
   (`reconcile` in backticks, `|| true` with a plural s) that only `docs-gates annotate` sees; fixed.

## d) Open (routed)

- TODO_LIST rows created by the harvest (21) and ROADMAP Q11/Q12; owner
  decisions unchanged (release `v0.6.0`, CI cache policy, `renovate.json`,
  history purge, C-decisions).
- BuildFlow binary freshness + 1.24 GB state DB (BuildFlow repo).
- EventCatalog hub rebuild (their lane).
- `/tmp/ne-neg` scratch copy left; harmless.

Evidence: `~/cache/nix-email-logs/2026-12-03/` (`buildflow-close.log`,
`flake-check-close.log`, `text-gates-close.log`), `/tmp/e2e-rerun.log`,
`/tmp/e2e-v1-rerun.log`, `/tmp/migrate-1x-run{1,2}.log`, `/tmp/ipdb-proof.log`,
`docs/probes/2026-12-03-demo-smoke-1.2.2/`.
