# nix-email: Agent Guide

Upstream NixOS flake for the LarsArtmann mail stack. Consumed by SystemNix
(upstream-flake pattern). Architecture, runbook, and the VERIFIED-FACTS
LEDGER live in README.md - READ THE LEDGER before touching Stalwart or
parsedmarc config keys (several "obvious" keys are wrong; the 0.16 object
model broke most 0.15 intuitions - ledger "Stalwart 0.16" owns the full
transcript-pinned dialect).

## Commands

- `buildflow` - the quality gate wrapper (skips with rationale in
  `.buildflow.yml`; tools run inside the flake devShell - must stay
  resolvable). Warning-level findings do NOT fail the gate (threshold:
  error); "N tools unavailable" = expected noise for a Nix-only repo.
  Budget `--max-time` >= 30m - the per-step deadline kills VM-e2e builds.
- `nix flake check` - the full gate: eval contract checks + x86_64-only
  VM E2E. The check set is SINGLE-SOURCED = `tests/check-expected.json`
  (read by ci.yml's lockstep steps, `scripts/check-inventory.sh`, and
  the `check-set-lockstep` check); README owns the prose list - never
  restate it; live truth:
  `nix eval .#checks.x86_64-linux --apply builtins.attrNames`; failed
  results are CACHED (`--no-build` = eval-noise triage). After editing
  ONE check, build THAT first
  (`nix build .#checks.x86_64-linux.<name> -L`). Adding/removing a check
  = TWO sites (`tests/check-expected.json` AND the README list;
  pre-flight: `grep -rn '<name>' .github scripts tests README.md`).
  Gate-running doctrine (redirect never pipe, --rebuild traps, CI-log
  reading): CONTRIBUTING "The gate".
- Host binary spike = DEAD END for Stalwart; host loops are fine for
  client-side forensics only. Every VM/demo debug loop (FIFO console,
  driver dance, host sandbox probe, fixture traps) lives in CONTRIBUTING
  "VM debug loops": consult BEFORE rerunning a failed VM test.
- `buildflow`'s `nix-fmt` step runs `nix fmt` in a TEMP DIR, so the
  wrapper must tolerate a CWD without `dprint.json`; never pin the
  config inside the wrapper (details: CONTRIBUTING "Formatting gate").
- The archive freeze is convention-only: a tool running dprint through a
  RELOCATED config drops the excludes (BuildFlow gotcha, fixed
  6f8356a6+; containment: CONTRIBUTING "Formatting gate").
- `nix run .#vm` (x86_64) - throwaway demo VM; ports/credentials live in
  the README (single source); demo disk at ~/.cache/nix-email-demo/
  (app pins NIX_DISK_IMAGE).
- The text gates (markdown pipes/list/anchors/drift + the VM-test lints)
  run HERMETICALLY as the `text-gates`/`vm-test-lint` flake checks; raw
  scripts for the nix-free dev loop; CONTRIBUTING "Text gates" owns the
  failure-class map, the git-INDEX trap, and repo-tool traps (`rg -rln`,
  bare `nix fmt`). The VM pipe ban lives in
  `scripts/check-vm-pipe-assertions.sh` (per-line `# vm-pipe-ok:`
  exemption), NOT inline in ci.yml.
- Markdown is dprint-formatted: escape a literal `|` in a cell as `\|`;
  never let a mid-sentence `-`/`+` start a line; `git diff` after every
  dprint pass over prose (CONTRIBUTING "Formatting gate").
- A red CI run is NEVER "the known one" without reading the failing STEP
  name (cache-API rate-limit noise: CONTRIBUTING "Reading a CI log"). A
  working-tree gate red may belong to ANOTHER session's in-flight fix:
  check `git status` for files you didn't touch, date outputs via
  `nix path-info --json registrationTime`, never edit the foreign file.
- HOST-SIDE PARSER DRY-RUN before any VM test feeding a fixture to a
  python service: `python3 scripts/host-parse-fixture.py <fixture>
  --check parsedmarc-e2e` (~30 s; when a fixture fails to parse, diff
  the newest upstream copy first).

## Conventions

- nixpkgs pinned to SystemNix's lock rev (compat doctrine; bump both
  together - README "Pin-advance runbook"). SystemNix's lock floats
  nixos-unstable and their flake floats this repo (`nixpkgs.follows`),
  so a trailing lock here breaks THEIR gate, not just ours.
- Wrapper doctrine (moved to CONTRIBUTING "Changes to the wrapper
  modules", 2026-12-03): the STALWART SURFACE (vendored 0.16 module,
  `stalwart_0_16`, tests/common.nix `v2CpuPatches`), the ALL-LATEST
  VENDOR TRAIN (vendored parsedmarc + Stalwart 1.x, 1.0.0 store
  boundary), version truth (split-brain: README + ledger only - eval,
  never memorize), and the consumer-contract rule.
- flake-parts: FLOATING input (lock-pinned only); `nixpkgs-lib.follows =
  "nixpkgs"` is NOT optional (a dropped follow smuggles a second nixpkgs
  into every consumer lock). Rejected without new evidence: treefmt-nix
  (breaks the alejandra CI contract), the `systems` input, git-hooks-nix
  (BuildFlow owns pre-commit).
- Wrapper options: `services.mail-server` / `services.dmarc-monitor`
  (NOT `services.stalwart-mail` - rename-alias collision). Defaults are
  `mkDefault`; consumers override via `services.stalwart.settings` /
  `services.parsedmarc.settings`; EXCEPTION: the firewall port list is a
  plain definition (base nixpkgs ships unconditional `[]` defs at
  priority 100). Hardening defaults OFF by design (`rateLimits`,
  `spamFilter.dnsbl`) - do NOT "fix" to ON; the DNSBL plan section
  ALWAYS carries the reconcile set. Limiter identity:
  `MtaInboundThrottle` matches on `description`; vocabulary
  `authenticated_as`; dnsbl zone/tag are QUOTED expression constants.
- STALWART 0.16 DOCTRINE: the wrapper renders `services.stalwart.provision`
  plans; `services.stalwart.settings` is ONLY the config.json datastore
  descriptor; the admin is a REQUIRED systemd credential. The FULL
  dialect lives in the README ledger (do NOT restate - split-brain);
  `provision-plan-eval` + the e2e checks pin the load-bearing ones.
- Tests: VM E2E for behavior, eval contract for wiring; never weaken
  defaults for determinism - CONTRIBUTING "Changes to the wrapper
  modules".
- Shared VM-test/demo blocks have ONE canonical copy in tests/common.nix
  (DNS-less-VM provision patches - nodes with a REAL resolver, e.g.
  relay-e2e's dnsmasq, must NOT import it; the /etc/test-admin-secret
  file; the upstream DMARC fixture) - import, never restate. Keep python
  inside `writers''` strings at the surrounding width; compile a touched
  script with `python3 -m py_compile`.
- SystemNix layers (sops, ports, Gatus, onFailure, backup-coordination)
  belong to the CONSUMER wrapper, not here.

## Working rules (learned the hard way)

- NEVER move the verified-facts ledger out of README.md (C52): the
  pointer web is load-bearing; the 2026-11-02 move attempt was reverted
  byte-identically. Sweep decision records BEFORE structural README
  edits; mitigate the size with the `## Contents` table, never a split.
- README top = FRONT DOOR, not a diary (heading change = `## Contents`
  row in the same commit; anchor lint): CONTRIBUTING "Editing the
  README".
- systemd namespace traps (`-`-prefixed ReadWritePaths is evaluated once
  at namespace setup and silently skipped if missing; every ExecStartPre
  is namespaced, `+` exempts only identity): CONTRIBUTING "Changes to
  the wrapper modules".
- DynamicUser/XDG_CACHE_HOME trap + /proc environ-assertion rule:
  CONTRIBUTING "Changes to the wrapper modules"; mechanized in
  tests/parsedmarc-e2e.nix.
- Stalwart limiter windows are CLOCK-ALIGNED (refill at every wall-clock
  :00): park bursts in the first half of a minute, never blind-rerun a
  red limiter subtest - mechanized in the tests/stalwart-e2e.nix header;
  clock-vs-log mapping: CONTRIBUTING "Reading a CI log".
- RESUME RITUAL (2026-11-06, nearly lost a session): `git town sync` can
  STASH uncommitted work and reset the tree - the daemon then commits
  the RESET state. On any resume where expected work is missing, check
  `git stash list` FIRST and `git stash apply` (never pop until green).
- The 0.15 -> 0.16 store boundary is a POISON class (pbx outage
  2026-10-17): the 0.16 binary PANICS (exit 101) on a pre-0.16 store AND
  poisons the settings subspace for 0.15.5 BEFORE panicking. The unit
  guard (default.nix) is the hard boundary; the dump runs from a
  pre-0.16 copy (--backup-dir) while recovery mode fixes the LIVE store
  (port = STALWART_RECOVERY_MODE_PORT - never assume 8080).
- Flake structure (mechanism comments in flake.nix,
  flake-modules/checks.nix): keep the outputs-lambda ELLIPSIS (dropping
  it once killed the whole flake); outputs live in
  `flake-modules/*.nix`; in perSystem use the built-in `pkgs`
  (`_module.args.pkgs` redefinition leaves pkgs UNBOUND) and
  `pkgs.lib`, never bare `lib`. Reference-first migrations (sibling
  repo's shape, verify green, then deviate one step at a time); run the
  two `nix eval` guards (attrNames + aarch64 shape) right after every
  flake-structure write.
- Known lint noise (fetchurl fixture pin, debug-template F821,
  `{ ... }` vs `{...}`, nix-checker port findings, bandit/vulture
  findings) is deliberate, do NOT "repair": CONTRIBUTING "The gate".
- Workflow edits need LOCAL actionlint WITH shellcheck; statix W20 is
  FIXED (collapse nested `services` blocks in VM node configs); vulnix
  is skipped fleet-wide: CONTRIBUTING "The gate".
- Release checklist: CONTRIBUTING. The daemon races explicit commits on
  release-critical files - edit and commit in the SAME tool call.
- Test-assertion doctrine (transcript-first, file-based dumps, pipe ban,
  raw-`config.assertions` traps): CONTRIBUTING "The gate"; the gawk
  word-boundary quirk is mechanized in
  scripts/check-vm-pipe-assertions.sh.
- The gate log's check-count line can lie - trust the attrNames eval.
  Before creating a repo-root file, `ls` the WHOLE repo incl. `docs/`.
- Never name an unversioned nixpkgs attr in a default (per-rebuild
  warning tax): CONTRIBUTING "Changes to the wrapper modules";
  mechanized by `deprecated-alias-lint`.
- Never assert on human-readable CLI prose case-sensitively
  (stalwart-cli 2.0.1 vs 1.x wording changed): on a CLI major bump,
  grep every test for CLI-output assertions BEFORE the VM battery
  (stalwart-bind-e2e, 2026-12-03).
- The auto-commit daemon COMMITS within minutes but does NOT push on a
  schedule: a red-fix commit is "unpushed, no CI evidence" until
  `git rev-list --left-right --count origin/master...HEAD` reads `0 0`;
  state it that way in reports and ask for the push.
- Session-start baseline ritual: `git status --short`, `pgrep -af crush`,
  scan EVERY corridor dir for same-day reports BEFORE the first edit;
  never edit a file another session is mid-iterating on - hand off via
  TODO_LIST rows. Register reads with `view` (bash does NOT arm the
  modified-since-read guard). Annotated reports are formatter-fragile:
  per-cell canonical strikes, `annotate.go check-rows` after every
  formatter pass.
- Source-assessment discipline: ground "pinned version" claims in
  flake.lock (`nix eval github:NixOS/nixpkgs/<rev>#<pkg>.version`) -
  bare `nix eval nixpkgs#...` answers the REGISTRY, not this deployment.
  Wire-claims stay source-level until a demo-VM transcript exists under
  docs/probes/.
- Reload-action egress: an Oidc Directory in a provision plan turns the
  trailing reload into a NETWORK fetch - no Oidc objects in nix-sandbox
  VM tests (stub pattern: CONTRIBUTING "VM debug loops").

## EventCatalog integration (catalog.home.lan)

- Hub publish chain (verified 2026-11-02): the hub repo is CANONICAL on
  the evo-x2 Forgejo (`origin` = forgejo@evo-x2.home.lan; the GitHub
  twin is a no-push downstream mirror); build.yml fires on master push
  and publishes dist/ to the SEPARATE repo `lars/eventcatalog-hub-dist`
  (branch `dist`), served at catalog.home.lan by SystemNix's
  architecture-catalog-sync unit. Watch from a session: `git ls-remote
  forgejo@evo-x2.home.lan:lars/eventcatalog-hub-dist.git` +
  `https://catalog.home.lan/build-stamp.json` (builtAt); the Forgejo
  UI/API is closed to anonymous. Content reaches the site only via the
  Forgejo mirror of the GitHub repo (<=6 h pull) -> next build; a source
  push is NOT live until that whole chain lands.
- `scripts/export-catalog.py` is the ONLY content source; edit its data
  dicts, never a generated tree. Adoption lives in the HUB's
  `sources.manual.json` (depgraph discovers Go modules only - a
  `.eventcatalog-hub.json` convention file here would be dead weight).
  After hub-side edits: `scripts/generate-sources.sh` regenerates
  `sources.json` (never hand-edit), commit both together.
- Hard contract pins (selftest-enforced): service `version` LOCKSTEP
  `1.0.0` with the hub's `render-inventory.py`; NO `badges`; NO
  `catalog.index.json` manifest; all `appliesTo` pointers and the
  `owners` reference (`users/lars.mdx`, shipped in-tree) must resolve
  inside the exported tree - the hub's per-source linter checks each
  source IN ISOLATION.
- Export invocation is ALWAYS `python3 scripts/export-catalog.py -o ...`
  (CI clone dirs are NOEXEC); re-export must stay idempotent (the hub
  RETRIES export jobs; the outdir guard only refuses dirs that are not a
  previous export of ours).
- ADR statuses are honest: `parsedmarc-keep-or-retire` (C42) and
  `stalwart-pin-vs-overlay` (C45) ship `proposed`; flip them in the
  exporter data when the owner decides.

## Documentation map

- `README.md` - architecture, module docs, go-live runbook, VERIFIED-FACTS
  LEDGER, canonical check-set list, quickstart (incl. demo ports/creds).
- `FEATURES.md` - feature inventory by status; `TODO_LIST.md` - open
  bounded work; `ROADMAP.md` - themes + gating decisions; `CHANGELOG.md`.
- `docs/{status,planning,reviews}/` - snapshots; `archived/` holds
  resolved ones (archive policy + strike form:
  `docs/status/archived/README.md`; dprint BEFORE the `git mv`).
- `docs/TELEMETRY.md` (series names only from MONITORING §5.5 or a live
  dump); `docs/THREAT_MODEL.md`; `SECURITY.md`; `CONTRIBUTING.md`
  (ledger rules, wrapper-change rules, the gate + text gates, VM debug
  loops, release procedure, formatting gate, docs map).
- `docs/INBOXCLEAN.md` - InboxClean JMAP contract; transcripts under
  `docs/probes/<date>/` (docs-health sweep targets). `docs/MONITORING.md`
  - wrapper sources here, routing/Gatus/scrape on the CONSUMER host;
  alerts never ride the stack they watch; every checker is
  dead-man-monitored.
