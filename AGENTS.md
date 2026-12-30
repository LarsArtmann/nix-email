# nix-email: Agent Guide

Upstream NixOS flake for the LarsArtmann mail stack, consumed by SystemNix
(upstream-flake pattern). Architecture, runbook, and the VERIFIED-FACTS
LEDGER live in README.md - READ THE LEDGER before touching Stalwart or
parsedmarc config keys: several "obvious" keys are wrong, and ledger
"Stalwart 0.16" owns the full transcript-pinned dialect.

## Commands

- `buildflow` - the quality gate wrapper (skips with rationale in
  `.buildflow.yml`; tools run inside the flake devShell - must stay
  resolvable). Warning-level findings do NOT fail the gate; "N tools
  unavailable" = expected noise. Budget `--max-time` >= 30m - the
  per-step deadline kills VM-e2e builds. Its `nix-fmt` step runs
  `nix fmt` in a TEMP DIR, so the wrapper must tolerate a CWD without
  `dprint.json`; never pin the config inside the wrapper; the archive
  freeze is convention-only (RELOCATED configs drop excludes; fixed
  6f8356a6+; CONTRIBUTING "Formatting gate").
- `nix flake check` - the full gate: eval contract checks + x86_64-only
  VM E2E. The check set is SINGLE-SOURCED = `tests/check-expected.json`
  (lockstep-checked by ci.yml + `scripts/check-inventory.sh`); README
  owns the prose list; live truth: `nix eval .#checks.x86_64-linux
  --apply builtins.attrNames`; failed results are CACHED (`--no-build`
  = eval-noise triage). After editing ONE check, build THAT first
  (`nix build .#checks.x86_64-linux.<name> -L`). Adding/removing a check
  = TWO sites (`tests/check-expected.json` AND the README list;
  pre-flight: `grep -rn '<name>' .github scripts tests README.md`).
  Gate-running doctrine (redirect never pipe, --rebuild traps, CI-log
  reading): CONTRIBUTING "The gate".
- Host binary spike = DEAD END for Stalwart; host loops are fine for
  client-side forensics only. All VM/demo debug loops: CONTRIBUTING
  "VM debug loops" - consult BEFORE rerunning a failed VM test.
- `nix run .#vm` (x86_64) - throwaway demo VM; ports/credentials live in
  the README (single source); demo disk at ~/.cache/nix-email-demo/
  (app pins NIX_DISK_IMAGE). The disk is stamped with the Stalwart MAJOR
  version (`stalwart-major` beside it): a disk from another series is
  moved aside at the next boot, because a 1.x server refuses a pre-1.0
  store and `stalwart-provision` then times out in SILENCE (2026-12-04;
  the "boot anomaly" in the 2026-12-03 probe README was this). Any
  script that execs `run-demo-vm` directly MUST first run
  `nix run .#demo-disk-prepare` (prints the disk path).
- The text gates (markdown pipes/list/anchors/drift + the VM-test lints)
  run HERMETICALLY as the `text-gates`/`vm-test-lint` flake checks; raw
  scripts for the dev loop; CONTRIBUTING "Text gates" owns the
  failure-class map, the git-INDEX trap, and repo-tool traps (`rg -rln`,
  bare `nix fmt`). The VM pipe ban lives in
  `scripts/check-vm-pipe-assertions.sh` (`# vm-pipe-ok:` exemptions),
  NOT inline in ci.yml.
- Markdown is dprint-formatted: escape a literal `|` in a cell as `\|`;
  never let a mid-sentence `-`/`+`/`>` start a line; `git diff` after every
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
- Wrapper doctrine moved to CONTRIBUTING wrapper rules (2026-12-03):
  STALWART SURFACE, ALL-LATEST VENDOR TRAIN, version truth (split-brain:
  README + ledger only - eval, never memorize), consumer-contract rule.
- flake-parts: FLOATING input (lock-pinned only); `nixpkgs-lib.follows =
  "nixpkgs"` is NOT optional (a dropped follow smuggles a second nixpkgs
  into every consumer lock). Rejected without new evidence: treefmt-nix
  (breaks the alejandra CI contract), the `systems` input, git-hooks-nix
  (BuildFlow owns pre-commit).
- Wrapper options: `services.mail-server` / `services.dmarc-monitor`
  (NOT `services.stalwart-mail` - rename-alias collision). Defaults are
  `mkDefault`; consumers override via `services.stalwart.settings` /
  `services.parsedmarc.settings`; EXCEPTION: the firewall port list
  (`networking.firewall.allowedTCPPorts`) is a
  plain definition (base nixpkgs ships unconditional `[]` defs there).
  Hardening defaults OFF by design (`rateLimits`, `spamFilter.dnsbl`) -
  do NOT "fix" to ON; the DNSBL plan section ALWAYS carries the
  reconcile set; `MtaInboundThrottle` matches on `description`,
  vocabulary `authenticated_as`, dnsbl zone/tag QUOTED constants.
- STALWART 0.16 DOCTRINE: the wrapper renders `services.stalwart.provision`
  plans; `services.stalwart.settings` is ONLY the config.json datastore
  descriptor; the admin is a REQUIRED systemd credential. The FULL
  dialect lives in the README ledger (split-brain; `provision-plan-eval`
  and the e2e checks pin the load-bearing ones).
- Tests: VM E2E for behavior, eval contract for wiring; never weaken
  defaults for determinism - CONTRIBUTING "Changes to the wrapper
  modules".
- Shared VM-test/demo blocks have ONE canonical copy in tests/common.nix
  (DNS-less-VM provision patches - nodes with a REAL resolver must NOT
  import it; the /etc/test-admin-secret file; the /etc/test-webhook-key
  file; the upstream DMARC fixture) - import, never restate. Keep python inside `writers''`
  strings at the surrounding width; compile touched scripts with
  `python3 -m py_compile`.
- SystemNix layers (sops, ports, Gatus, onFailure, backup-coordination)
  belong to the CONSUMER wrapper, not here.
- Honest e-mail tracking lives in TWO repos (plan task T07, 2026-12-22):
  this flake owns the plan (`docs/planning/`), the phase-0 transcripts
  (`docs/probes/2026-12-21-mail-facts/`), the webhook tracer it renders
  since 2026-12-23 (`services.mail-server.deliveryTracking.webhook`, plan
  tasks T05/T06: an `upsert` on `url`, off by default, `enable` needs a
  key file and a 1.x server) and, since 2026-12-23 (plan task T08), the
  `services.mail-facts` module - the receiver module, which runs the
  service under the invocation contract in
  `modules/delivery-facts-contract.nix` (the service must adopt those
  five `MAIL_FACTS_*` environment names; its template names `APP_*` are
  wrong under this module); the SERVICE is the private repo
  `mail-facts` (`~/projects/mail-facts`: Forgejo canonical, private GitHub
  twin, `STACK.md` and `docs/DOMAIN_LANGUAGE.md` are its law). This flake
  is public and never fetches the private repo: the module takes a
  consumer-supplied `package`. Its first two CI runs and its push mirror
  are proven; CI outcomes are read from the runner journal
  (`journalctl -u "forgejo-runner*"`, attribute by the `task N repo is`
  line: other repos' jobs share the `[ci/quality]` label).

## Working rules (learned the hard way)

- NEVER move the verified-facts ledger out of README.md (C52): the
  pointer web is load-bearing; the 2026-11-02 move attempt was reverted
  byte-identically. Sweep decision records BEFORE structural README
  edits; mitigate the size with the `## Contents` table, never a split.
- README top = FRONT DOOR, not a diary: CONTRIBUTING "Editing the
  README" (heading change = `## Contents` row in the same commit).
- systemd namespace traps (`-`-prefixed ReadWritePaths is evaluated once
  at namespace setup, silently skipped if missing; ExecStartPre is
  namespaced, `+` exempts only identity): CONTRIBUTING wrapper rules.
- DynamicUser/XDG_CACHE_HOME trap + /proc environ-assertion rule:
  CONTRIBUTING wrapper rules; mechanized in tests/parsedmarc-e2e.nix.
- Stalwart limiter windows are CLOCK-ALIGNED (refill at every wall-clock
  :00): park bursts in the first half of a minute, never blind-rerun a
  red limiter subtest (mechanized in the tests/stalwart-e2e.nix header;
  clock-vs-log mapping: CONTRIBUTING "Reading a CI log").
- RESUME RITUAL (2026-11-06): `git town sync` can STASH uncommitted work
  and reset the tree (the daemon then commits the RESET state) - check
  `git stash list` FIRST, `git stash apply` (never pop until green).
- The PLAN VALIDATOR is the fast signal for plan dialect (2026-12-23):
  the build-time Lua sorter checks every plan against the SERVER's own
  `resources/schema/schema.json.gz` (each `stalwart-provision.ndjson`
  build), so `nix build .#checks.x86_64-linux.stalwart-bind-e2e` turns
  red in about 12 s without booting a VM. It refuses shapes the
  server-side apply accepts from a hand-written plan (an `@type` key in
  a `WebHook` body; an `events` map - set-typed fields must be unique
  ARRAYS) and every event name the SERVER VERSION lacks: gate
  version-dependent names on `since1_0` (`telemetry.events-dropped` is
  absent at v0.16.27, present from v1.0.0), because the migrate tests
  evaluate `pkgs.stalwart_0_16`. A full-gate red names the failing plan
  by its hostname in the `stalwart-provision.ndjson>` lines. Store
  read-back in VM tests: `stalwart-cli query <Class> --fields id,url
  --json` prints one JSON object per row, `stalwart-cli get <Class> <id>
  --json` the full object (the webhook subtests in tests/stalwart-e2e.nix).
  Mutations are planted in a SCRATCH copy (`git archive HEAD`, then
  `nix build ./copy#checks...`), never in the tree the daemon commits.
- The 0.15 -> 0.16 store boundary is a POISON class (pbx outage
  2026-10-17): the 0.16 binary PANICS (exit 101) on a pre-0.16 store AND
  poisons the settings subspace for 0.15.5 BEFORE panicking. The unit
  guard (default.nix) is the hard boundary; the dump runs from a
  pre-0.16 copy (--backup-dir); recovery mode fixes the LIVE store
  (port = STALWART_RECOVERY_MODE_PORT - never assume 8080).
- Flake structure (mechanism comments in flake.nix,
  flake-modules/checks.nix): keep the outputs-lambda ELLIPSIS (dropping
  it once killed the whole flake); outputs live in
  `flake-modules/*.nix`; in perSystem use the built-in `pkgs`
  (`_module.args.pkgs` redefinition leaves pkgs UNBOUND) and `pkgs.lib`,
  never bare `lib`. Reference-first migrations (sibling repo's shape,
  verify green, then deviate one step at a time); run the two `nix eval`
  guards (attrNames + aarch64 shape) right after every flake-structure
  write.
- Known lint noise (fetchurl fixture pin, debug-template F821,
  `{ ... }` vs `{...}`, nix-checker port findings, bandit/vulture
  findings) is deliberate, do NOT "repair": CONTRIBUTING "The gate".
- Workflow edits need LOCAL actionlint WITH shellcheck; statix W20 is
  FIXED (collapse nested `services` blocks in VM node configs); vulnix
  is skipped fleet-wide: CONTRIBUTING "The gate".
- Release checklist: CONTRIBUTING. The daemon races explicit commits on
  release-critical files - edit and commit in the SAME tool call.
- Server-train advance traps (2026-12-28, Stalwart 1.4.0): (a) a TODO
  row written with `edit` and formatted in the NEXT tool call was
  committed unformatted by the daemon in between, pushed, and failed CI
  at the formatting step (run 52515150406): `nix fmt -- .` belongs in
  the SAME command as the edit; (b) renaming a TODO row title breaks
  every routed arrow that pins it by quoted title (`docs-gates
  freshness` red for 50 minutes; that gate is in the buildflow battery,
  not in `nix flake check`): keep old titles as leading words or
  re-point the arrows, then run `docs-gates freshness`; (c) scan the
  vendored `Cargo.lock` for a `rust-version` above the pin's default
  rustc BEFORE the first build of a new server version (1.4.0 needs
  1.100; the pin's 1.99.1 failed in 25 s), and read the server
  changelog's stricter notes before the demo drill (the missing-`From`
  refusal of 1.3.1 surfaced through a red smoke leg, not through the
  changelog); (d) keep a demo disk of the outgoing train before
  advancing, so the in-place upgrade of a 1.x store can be drilled.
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
  grep CLI-output assertions BEFORE the VM battery (bind-e2e,
  2026-12-03).
- The auto-commit daemon COMMITS within minutes but does NOT push on a
  schedule: a red-fix commit is "unpushed, no CI evidence" until
  `git rev-list --left-right --count origin/master...HEAD` reads `0 0`;
  state it that way in reports and ask for the push.
- Session-start baseline ritual: `git status --short`, `pgrep -af crush`,
  `gh run list --limit 3` (a red origin is part of the baseline: two days
  of red went unnoticed, 2026-12-21 to 24), scan EVERY corridor dir for same-day reports BEFORE the first edit;
  never edit a file another session is mid-iterating on - hand off via
  TODO_LIST rows. Register reads with `view` (bash does NOT arm the
  modified-since-read guard). Annotated reports are formatter-fragile:
  per-cell canonical strikes, `annotate.go check-rows` after each
  formatter pass.
- Source-assessment discipline: ground "pinned version" claims in
  flake.lock (`nix eval github:NixOS/nixpkgs/<rev>#<pkg>.version`, not
  bare `nix eval nixpkgs#...` = the REGISTRY); wire-claims stay
  source-level until a demo-VM transcript exists under docs/probes/. The
  vendored crate tree (its store hash is per build, never copy a path
  from an older report): `nix-store -q "/nix/store/$(nix derivation show
  /nix/store/*-stalwart-<version>.drv | jq -r
  '.derivations[].inputs.drvs | keys[]' | grep -m1 -- '-source.drv')"`.
  Re-print cited lines and re-fetch quoted web pages before writing a
  claim down (a search summary stays `[UNVERIFIED]`).
- CI's ruff floor is NOT part of `nix flake check`: it lints every
  TRACKED `*.py`, `docs/probes/` helpers included (`--select E4,E7,E9,F`).
  A phase-0 helper with E401/E702 kept the origin's CI red for six pushes
  (2026-12-21 to 2026-12-23) while the local gate was green and the docs
  said so. Before any "green" report: `nix run .#ruff-floor -- check
  --select E4,E7,E9,F --output-format concise $(git ls-files '*.py')`
  and `nix fmt -- . --check` (the two CI steps that run before the flake
  check and stop it), plus `nix build .#checks.x86_64-linux.text-gates`:
  and read `gh run list` - "unpushed" and "CI green" are different claims.
  Whoever pushes master ships the daemon's commits: a red state can live
  for three minutes and still reach the origin (2026-12-24, a README
  claim the text gates reject), so fix forward at once and never leave a
  known-red tree. A cancelled or failed step 15 is not always a test: the
  vendored server is in no public binary cache. Since 2026-12-29 it
  travels in the package cache (ci.yml: a file binary cache in the GitHub
  Actions cache); a cold cache compiles it ALONE before the checks (64
  minutes, run 52644044904), while a compile INSIDE `nix flake check`
  shut the 4-core runner down about ten minutes into the main crate
  three times (runs 52066829996, 52601495085, 52618613233). The import
  runs as root with `--no-check-sigs`, one package per call: the
  runner is an untrusted client, and the daemon refuses unsigned
  input-addressed paths from one and drops that flag for it (Nix 2.35.6,
  `src/libstore/daemon.cc`; run 52664697200 restored the cache in 2 s
  and rebuilt for 51 minutes). A warm run is 15 min 35 s (run
  52694993876: restore 9 s, import 24 s, flake check 14 min). The last
  green run before 52664697200 was 47811508495 of 2026-12-07, not
  `0240496`: that run was cancelled (its one green check was
  Dependabot). And one unformatted file stops the run at the formatting
  step (run 51838741271, a status report): run `nix fmt -- .` before
  the daemon can commit anything. A NEW file as much as an edit: within
  three minutes of its creation the daemon committed a new test file
  on its own, twice (`aaed5b3`, `118551c`, 2026-12-30). Write the
  commit message first, then create the file and commit it in the very
  next call (or create it inside the same shell command).
- Eval-check and VM-test traps met on 2026-12-23 (the receiver module):
  (a) `attrs ? name` with a VARIABLE tests the literal attribute called
  `name` - a dynamic key needs `builtins.hasAttr name attrs` (a whole
  hardening readout read as drift); (b) a check that receives the
  `nixpkgs` INPUT takes `nixosSystem` from the input's `lib`, never from
  `legacyPackages.<system>.lib`; (c) `pkgs.writers.writePython3Bin` is
  ruff-linted at build (an unused variable, F841, fails the derivation),
  so a stub-script edit must stay lint-clean; (d) wait for the boot-time
  `stalwart-provision.service` to FINISH (`wait_for_unit`), never
  restart it - a restart TERMs the apply in flight, and ports 25/8080
  answering prove nothing (built-in listeners, up before the apply
  ends): CI hit it twice, the apply after the kill converged once and
  failed once (`docs/probes/2026-12-30-ci-interrupted-apply/`, the
  open TODO row "Interrupted apply"); (e) on 1.2.4 and on
  1.4.0 (VM battery 2026-12-28) the
  queued reply is `250 2.0.0 Message queued with id <hex>.` with NO
  brackets around the id (the ledger's `<hex>` is a placeholder), and
  the number it spells equals the webhook event's `data.queueId`
  (VM-pinned in `tests/mail-facts-e2e.nix`); (f) an in-VM generation
  switch works through a SPECIALISATION of the booted system
  (`specialisation.<name>.configuration`, then
  `/run/current-system/specialisation/<name>/bin/switch-to-configuration
  switch`): it inherits the test instrumentation and only units whose
  definition changed restart; a foreign eval-config toplevel stops
  `backdoor.service` and wedges the driver (2026-10-17).
  `tests/stalwart-upgrade-e2e.nix` is the working shape (the in-place
  1.x upgrade drill). Its first cut was refused by the plan validator
  in 25 s without a VM: a Password credential's `secret` is a string,
  never a list.
- Reload-action egress: an Oidc Directory in a provision plan turns the
  trailing reload into a NETWORK fetch - no Oidc objects in nix-sandbox
  VM tests (stub pattern: CONTRIBUTING "VM debug loops").

## EventCatalog integration (catalog.home.lan)

- Hub publish chain (verified 2026-11-02): the hub repo is CANONICAL on
  the evo-x2 Forgejo (`origin` = forgejo@evo-x2.home.lan; the GitHub
  twin is a no-push downstream mirror); build.yml fires on master push
  and publishes dist/ to the SEPARATE repo `lars/eventcatalog-hub-dist`
  (branch `dist`), served at catalog.home.lan by SystemNix's
  architecture-catalog-sync unit. Watch: `git ls-remote
  forgejo@evo-x2.home.lan:lars/eventcatalog-hub-dist.git` +
  `https://catalog.home.lan/build-stamp.json` (builtAt); the Forgejo
  UI/API is closed to anonymous. Content reaches the site only via the
  Forgejo mirror of the GitHub repo (<=6 h pull) -> next build; a push
  is NOT live until that chain lands.
- `scripts/export-catalog.py` is the ONLY content source; edit its data
  dicts, never a generated tree. Adoption lives in the HUB's
  `sources.manual.json` (depgraph discovers Go modules only; a
  `.eventcatalog-hub.json` convention file here would be dead weight).
  After hub-side edits, `scripts/generate-sources.sh` regenerates
  `sources.json` (never hand-edit), commit both together.
- Hard contract pins (selftest-enforced): service `version` LOCKSTEP
  `1.0.0` with the hub's `render-inventory.py`; NO `badges`; NO
  `catalog.index.json` manifest; all `appliesTo` pointers and the
  `owners` reference (`users/lars.mdx`, shipped in-tree) must resolve
  inside the exported tree - each source is linted IN ISOLATION.
- Export invocation is ALWAYS `python3 scripts/export-catalog.py -o ...`
  (CI clone dirs are NOEXEC); re-export must stay idempotent (the hub
  RETRIES export jobs).
- ADR statuses are honest: `parsedmarc-keep-or-retire` (C42) and
  `stalwart-pin-vs-overlay` (C45) ship `proposed`; flip them in the
  exporter data when the owner decides.

## Documentation map

- `README.md` - architecture, module docs, go-live runbook, VERIFIED-FACTS
  LEDGER, canonical check-set list, quickstart (incl. demo ports/creds).
- `FEATURES.md` - feature inventory by status; `TODO_LIST.md` - open
  bounded work; `ROADMAP.md` - themes + gating decisions; `CHANGELOG.md`.
- `docs/{status,planning,reviews}/` - snapshots; `archived/` holds
  resolved ones (archive policy + strike form: docs/status/archived/
  README.md; dprint BEFORE the `git mv`).
- `docs/TELEMETRY.md` (series names only from MONITORING §5.5 or a live
  dump); `docs/THREAT_MODEL.md`; `SECURITY.md`; `CONTRIBUTING.md`
  (wrapper rules, the gate + text gates, VM debug loops, release).
- `docs/INBOXCLEAN.md` - InboxClean JMAP contract (transcripts under
  `docs/probes/<date>/`, docs-health sweep targets); `docs/MONITORING.md`
  covers wrapper sources here, routing/Gatus/scrape on the CONSUMER
  host; alerts never ride the stack they watch; checkers are
  dead-man-monitored.
