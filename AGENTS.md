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
  the `check-set-lockstep` check which throws on drift); README owns the
  prose list - never restate it; live truth:
  `nix eval .#checks.x86_64-linux --apply builtins.attrNames`; failed
  results are CACHED (`--no-build` = fast eval-noise triage). After
  editing ONE check, build THAT check first
  (`nix build .#checks.x86_64-linux.<name> -L`). Adding/removing a check
  = TWO sites (`tests/check-expected.json` AND the README check list,
  CI-enforced anti-drift); pre-flight:
  `grep -rn '<name>' .github scripts tests README.md`. Gate-running
  doctrine (redirect never pipe, --rebuild traps, CI-log reading):
  CONTRIBUTING "The gate".
- Host binary spike = DEAD END for Stalwart; host loops are fine for
  client-side forensics only - and every VM/demo debug loop (FIFO
  console, driver dance, host sandbox probe, fixture traps) lives in
  CONTRIBUTING "VM debug loops": consult BEFORE rerunning a failed VM
  test or debugging the demo VM.
- `buildflow`'s `nix-fmt` step copies the `.nix` files into a temp dir
  and runs `nix fmt` THERE, so the wrapper must tolerate a CWD without
  `dprint.json` (it skips the dprint half with a note). Do NOT pin the
  config inside the wrapper: BuildFlow's copy carries no `dprint.json`,
  and `${../dprint.json}` resolves to a store path that does not exist
  at eval time (tried, broke the step differently).
- The archive freeze (`dprint.json` excludes) is convention-only: a tool
  running dprint through a RELOCATED config drops the excludes (BuildFlow
  did exactly that until 2026-12-03, gotcha #320, reformatted 22 frozen
  reports; fixed binary = 6f8356a6+). If frozen files show up
  reformatted: contain via `.buildflow.yml` `skip_steps`, restore from
  the commit BEFORE the reformat, then check the binary version first.
- `nix run .#vm` (x86_64) - throwaway demo VM; ports/credentials live in
  the README quickstart + login banner (single source); demo disk at
  ~/.cache/nix-email-demo/ (app pins NIX_DISK_IMAGE; no CWD pollution).
- The text gates (markdown pipes/list/anchors/drift + the VM-test lints)
  run HERMETICALLY as the `text-gates`/`vm-test-lint` flake checks; raw
  scripts for the nix-free dev loop; CONTRIBUTING "Text gates" owns the
  failure-class map and the git-INDEX trap. The VM pipe ban lives in
  `scripts/check-vm-pipe-assertions.sh` (`--self-test`; per-line
  `# vm-pipe-ok: <reason>` exemption), NOT inline in ci.yml.
- Markdown is dprint-formatted: escape a literal `|` in a cell as `\|`;
  never let a mid-sentence `-`/`+` start a line - `git diff` after every
  dprint pass over prose (CONTRIBUTING "Formatting gate" owns the
  details and the deliberate dprint excludes).
- Repo-tool traps: `rg -rln` is NOT "recursive + line-number" (`-r`
  REPLACES matches with the next arg; use `rg -l -n`); bare `nix fmt`
  forwards no paths and dies on STDIN (check-mode:
  `nix fmt -- . --check`; run before yielding on any session that
  touched `.nix`). Since 2026-11-01 flake `nix fmt` is a UNIFIED wrapper
  (alejandra + dprint), so a green run proves BOTH toolchains. Extract
  cross-file identifiers mechanically (`grep -o`, `git diff` read-back),
  never from memory.
- A red CI run is NEVER "the known one" without reading the failing STEP
  name; cache-API rate-limit noise and its remedy live in CONTRIBUTING
  "Reading a CI log". A working-tree gate red may belong to ANOTHER
  session's in-flight fix: check `git status` for files you didn't
  touch, date outputs via `nix path-info --json registrationTime`.
- HOST-SIDE PARSER DRY-RUN before any VM test feeding a fixture to a
  python service: `python3 scripts/host-parse-fixture.py <fixture>
  --check parsedmarc-e2e` (~30 s; when a fixture fails to parse, diff
  the newest upstream copy first).

## Conventions

- nixpkgs pinned to SystemNix's lock rev (compat doctrine; bump both
  together - README "Pin-advance runbook"). SystemNix's lock floats
  nixos-unstable and their flake floats this repo (`nixpkgs.follows`),
  so the contract test via follows is the operative doctrine: a trailing
  lock here breaks THEIR gate, not just ours.
- STALWART SURFACE: the wrapper VENDORS the 0.16 module
  (`modules/stalwart-module/`, nixpkgs PR #552103; `pkgs.stalwart`
  remains the 0.15.5 line); the pre-1.0 binary = the pin's
  `stalwart_0_16`. x86-64-v2 is absorbed in VMs by tests/common.nix
  `v2CpuPatches` (`-cpu max`, TCG-safe), applied at TEST level in every
  runNixOSTest; real hosts need a consumer-side check (an
  assertion-based guard is IMPOSSIBLE: reading
  `virtualisation.qemu.options` from assertions recurses via
  system.build.toplevel - proven 2026-10-28).
- ALL-LATEST VENDOR TRAIN (owner decision 2026-11-05, standing):
  parsedmarc is VENDORED-AHEAD via `services.dmarc-monitor.package`
  (single-source `pkgs/parsedmarc/`; the nixpkgs module has NO package
  option, the wrapper renders ExecStart with mkForce); Stalwart 1.x
  server + webui + spam-filter are vendored in `pkgs/stalwart_1/` (the
  retired `stalwart_1_0`/`stalwart-cli-1_0` names must not come back);
  the provisioning CLI is the pin's `stalwart-cli` (floor-asserted),
  `packages.stalwart-migrate` re-exports the pin's and MUST build
  WITHOUT its default `enterprise` feature. The module DEFAULT is the
  1.x line since 2026-11-15; 1.0.0 is a hard store boundary: a pre-1.0
  store runs the migration (`stalwart-migrate-1x-e2e` rehearses it)
  BEFORE switching, or pins `stalwart_0_16`; the migrate e2es pin their
  0.16 seeding nodes explicitly. Render-surface changes = consumer
  builds first: CONTRIBUTING "Changes to the wrapper modules".
- Version truth (split-brain rule): CURRENT version numbers live in the
  README status blockquote + ledger ONLY - eval them
  (`.services.stalwart.package.version` / `.package.webui.version` /
  `.services.dmarc-monitor.package.version` under
  `nixosConfigurations.demo.config`; pin attrs via
  `(builtins.getFlake "github:NixOS/nixpkgs/<rev>")`), never from
  memory.
- flake-parts: FLOATING input (lock-pinned only); `nixpkgs-lib.follows =
  "nixpkgs"` is NOT optional (a dropped follow smuggles a second nixpkgs
  into every consumer lock). Rejected without new evidence: treefmt-nix
  (breaks the alejandra CI contract), the `systems` input, git-hooks-nix
  (BuildFlow owns pre-commit).
- Wrapper options: `services.mail-server` / `services.dmarc-monitor`
  (NOT `services.stalwart-mail` - nixpkgs rename-alias collision).
  Defaults are `mkDefault`; consumers override via
  `services.stalwart.settings` / `services.parsedmarc.settings`;
  EXCEPTION: `networking.firewall.allowedTCPPorts` in mail-server.nix is
  a plain definition (base nixpkgs ships unconditional `[]` defs at
  priority 100). Hardening defaults OFF by design (`rateLimits`,
  `spamFilter.dnsbl`) - do NOT "fix" to ON; the DNSBL plan section
  ALWAYS carries the reconcile set. Limiter identity:
  `MtaInboundThrottle` matches on `description`; key vocabulary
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
  fallback-admin file; the upstream DMARC aggregate fixture) - import,
  never restate. Keep python inside `writers''` strings at the
  surrounding width; compile a touched script with `python3 -m
  py_compile` (no python linter runs in this gate).
- SystemNix layers (sops, ports, Gatus, onFailure, backup-coordination)
  belong to the CONSUMER wrapper, not here.

## Working rules (learned the hard way)

- NEVER move the verified-facts ledger out of README.md (C52): the
  pointer web (AGENTS, CONTRIBUTING, scripts/export-catalog.py, ~20
  module and test comments) is load-bearing; the 2026-11-02 move attempt
  was reverted byte-identically. Sweep decision records BEFORE any
  structural README edit; mitigate the size with the `## Contents`
  table, never a split.
- README top = FRONT DOOR, not a diary (heading change = `## Contents`
  row in the same commit; anchor lint): CONTRIBUTING "Editing the
  README".
- systemd namespace semantics (three VM runs, 2026-10-28): ReadWritePaths
  with the `-` prefix is evaluated ONCE at namespace setup - a path that
  appears LATER never gets the rw bind and ProtectSystem=strict keeps it
  read-only forever (silent Errno 30). EVERY ExecStartPre command is
  namespaced - `+` exempts only user/group/credentials, NOT mounts.
  Pre-create via systemd.tmpfiles and whitelist UNPREFIXED (the dmarc
  localMail contract is eval-pinned in dmarc-eval).
- DynamicUser/XDG_CACHE_HOME trap + the /proc environ-assertion rule:
  CONTRIBUTING "Changes to the wrapper modules"; assertion mechanized in
  tests/parsedmarc-e2e.nix.
- Stalwart limiter windows are CLOCK-ALIGNED (refill at every wall-clock
  :00): park limiter bursts in the first half of a minute, never
  blind-rerun a red limiter subtest - mechanized in the
  tests/stalwart-e2e.nix header; clock-vs-log mapping: CONTRIBUTING
  "Reading a CI log".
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
- Flake structure (mechanism comments live in flake.nix and
  flake-modules/checks.nix): keep the outputs-lambda ELLIPSIS (dropping
  it once killed the whole flake); outputs live in
  `flake-modules/*.nix`; in perSystem use the built-in `pkgs`
  (redefining `_module.args.pkgs` leaves pkgs UNBOUND - proven) and
  `pkgs.lib`, never bare `lib`. Reference-first for structural
  migrations (sibling repo's verbatim shape, verify green, THEN deviate
  one step at a time); run the two `nix eval` guards (check attrNames +
  aarch64 shape) IMMEDIATELY after every flake-structure write.
- Known lint noise - deliberate non-fixes, do NOT "repair": the
  parsedmarc-e2e fetchurl sha256 fixture pin; ruff F821 in
  tests/fixtures/debug-template.py (driver injects names at runtime);
  `{ ... }` vs `{...}` in tests/*.nix; nix-checker port-collision
  findings (root-fixed in the checker - keep the step); bandit
  B404/B603/B108 on host-parse-fixture.py; vulture `auth` on
  migrate_v016.py.
- Workflow edits need a LOCAL actionlint WITH shellcheck (bare
  `nix run nixpkgs#actionlint` is blind); heredocs with quoted
  delimiters dissolve the SC2016/2064/1012 quoting crab-walk. statix W20
  is FIXED, not tolerated: collapse `services = { stalwart = ...; }`
  blocks ALL the way down in VM-test node configs. vulnix crashes
  fleet-wide (NVD retired the legacy feeds), skipped in .buildflow.yml.
- Release procedure: CONTRIBUTING owns the checklist. The daemon races
  explicit commits on release-critical files - edit and commit in the
  SAME tool call.
- Test-assertion doctrine (transcript-first, file-based dumps, pipe
  ban): CONTRIBUTING "The gate"; the gawk word-boundary quirk is
  mechanized in scripts/check-vm-pipe-assertions.sh.
- The gate log's "running N flake checks" count line can disagree with
  the defined set - trust the attrNames eval. Before creating a
  repo-root file, `ls` the WHOLE repo incl. `docs/` first.
- Never name an unversioned nixpkgs attr in a default (per-rebuild
  warning tax): CONTRIBUTING "Changes to the wrapper modules";
  mechanized by `deprecated-alias-lint`.
- `config.assertions` is the RAW list: a test that checks an assertion's
  PRESENCE can never fire (two "trips" checks were exactly that until
  2026-12-02). Trip checks are truth-based (`!a.assertion && a.message
  == ...`); asserts bound in a `let` are dead unless forced;
  tests/module-import-eval.nix is the pattern.
- Never assert on human-readable CLI prose case-sensitively
  (stalwart-cli 2.0.1 vs 1.x wording changed): on a CLI major bump,
  grep every test for CLI-output assertions BEFORE the VM battery
  (stalwart-bind-e2e, 2026-12-03).
- The auto-commit daemon COMMITS within minutes but does NOT push on a
  schedule: a red-fix commit is "unpushed, no CI evidence" until
  `git rev-list --left-right --count origin/master...HEAD` reads `0 0`;
  state it that way in reports and ask for the push.
- Session-start baseline ritual: `git status --short`, `pgrep -af crush`,
  scan EVERY corridor dir (`docs/status`, `docs/planning`,
  `docs/reviews`) for same-day reports BEFORE the first edit; never edit
  a file another session is mid-iterating on - hand off via TODO_LIST
  rows. Register reads with `view` (bash does NOT arm the
  modified-since-read guard). Annotated status reports are
  formatter-fragile: strike rows in per-cell canonical form, run
  `annotate.go check-rows` after every formatter pass.
- Stalwart source-assessment discipline: ground every "pinned version"
  claim in flake.lock (parse rev, then `nix eval
  github:NixOS/nixpkgs/<rev>#<pkg>.version`) - bare
  `nix eval nixpkgs#...` answers the REGISTRY, not this deployment.
  Wire-claims stay source-level until a demo-VM transcript exists under
  docs/probes/.
- Reload-action egress dependence (2026-10-30): the provision plan's
  trailing reload action makes stalwart RE-VALIDATE settings, and an
  Oidc Directory turns that into a NETWORK fetch (discovery doc +
  jwks_uri over HTTPS, system resolver + SYSTEM trust store,
  rustls-platform-verifier). ANY test provisioning an Oidc directory
  dies in the nix build sandbox; the working stub pattern (/etc/hosts
  pin + loopback HTTPS serving the real discovery doc + security.pki CA)
  lives in pbx-artmann's tests/stalwart-host-wiring.nix.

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
