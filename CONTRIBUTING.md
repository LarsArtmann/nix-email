# Contributing to nix-email

This repository has ONE core discipline that every change must respect:

## The verified-facts ledger

`README.md` ends in a **verified-facts ledger**. It exists so no future
session ever has to re-derive a Stalwart/parsedmarc config key from memory
(or worse, from a tutorial). Several "obvious" keys are wrong
(`certificate.self-signed` has no `.default` level; parsedmarc 11 reads the
IMAP connection from `[imap]`, not `[mailbox]`).

### Adding a ledger bullet

Every bullet MUST carry evidence in one of exactly two forms:

1. **Source citation** - you read the pinned version's source and can name
   the file/line (e.g. `crates/common/src/config/server/tls.rs`,
   `parse_certificates`). State the tag you read (`v0.15.5`).
2. **Live observation** - you ran the real binary (locally or in the VM) and
   observed the behavior. State the observation date and, briefly, how
   (e.g. "live spike 2026-09-14, local binary + Mailpit").

Anything else - docs read but not pinned, tutorials, "it should work",
"the webadmin does this" - is NOT evidence. Do not add the bullet.

### When a bullet turns out to be wrong

Do not silently rewrite it: correct the entry and note the correction date,
so future readers know the fact changed (see the parsedmarc `_secret` entry
for the pattern).

### Known fixture traps (before you write a VM test)

Moved here from `AGENTS.md` (2026-12-03) so the fixture doctrine has one
home:

- Dovecot settings values must NOT use the `<path` prefix: dovecot's
  read-from-file syntax inlines the file CONTENTS into dovecot.conf (the
  NixOS generator renders them literally).
- The parsedmarc ini generator renders booleans Python-style (`ssl=True`,
  not `ssl=true`).
- `arrival_date_utc` assertions are timezone-normalization proofs: keep
  fixtures in >=1 non-UTC offset.

The first two cost one failed VM run each (2026-09-15).

## Editing the README: it is a front door, not a note pile

`README.md` is the first thing a stranger reads and 39% of it is the
verified-facts ledger. Owner decision **C52** ratified the ledger staying
there (`docs/planning/decision-batch.md`): do NOT move or split it - the
pointer web (this file, `AGENTS.md`, `scripts/export-catalog.py`, module and
test comments) is load-bearing. Discoverability instead rests on the
`## Contents` table at the top, so that table is part of the contract:

- **Adding or removing an `##` heading means editing `## Contents` in the
  same commit.** One row per level-2 heading, exactly once.
- Run `python3 scripts/check-md-anchors.py` before pushing. It fails on
  (a) any in-file anchor that resolves to no heading - inline `[x](#slug)`,
  reference `[label]: #slug` and HTML `href="#slug"` forms alike - and
  (b) any level-2 heading missing from (or duplicated in) `## Contents`.
  `--self-test` runs the whole negative/positive matrix; CI and the
  pre-push hook run both.
- Anchors are GitHub slugs: lowercase, everything but Unicode
  letters/marks/numbers, space, hyphen and underscore stripped, each space
  to a hyphen (`Module: services.mail-server` becomes
  `#module-servicesmail-server`; `Grüße & Maß` becomes `#grüße--maß`).
- Keep the two clocks honest: the top of the README is a front door (what
  this is, why, how to start in one command); dated pin facts live in the
  status block and `CHANGELOG.md`, not as a diary at the top.

## Changes to the wrapper modules

- All wrapper defaults are `mkDefault`; consumers override through
  `services.stalwart.settings` / `services.parsedmarc.settings`. Exceptions
  (e.g. the firewall port list) carry a comment explaining why.
- Never name an unversioned package attribute in a default or fixture:
  deprecated nixpkgs attrs ride `warnAlias` and print an evaluation
  warning on EVERY force (a per-rebuild tax on every consumer while the
  gate stays green). Write `pkgs.stalwart_0_16`, not `pkgs.stalwart`.
  `deprecated-alias-lint` catches `pkgs.<name>` selections; to run it by
  hand: `nix build .#checks.x86_64-linux.deprecated-alias-lint -L` (the
  check itself self-tests first), or
  `python3 scripts/check-deprecated-aliases.py --aliases "$(nix eval
  --impure --raw --expr 'let f = builtins.getFlake (toString ./.); in
  f.inputs.nixpkgs.outPath')/pkgs/top-level/aliases.nix" .`
- Every config key emitted by the wrapper needs either a ledger bullet or a
  source comment naming the verified origin. No guessed keys.
- Behavior changes need test coverage: VM E2E for behavior
  (`tests/stalwart-e2e.nix`), eval contract for wiring
  (`tests/dmarc-eval.nix`). Never weaken module defaults to make a test
  deterministic - fix the test.
- DynamicUser/XDG trap (host-proven 2026-12-03 with `sudo systemd-run
  --pipe -p DynamicUser=yes`): a DynamicUser unit has NO `HOME` and NO
  `XDG_CACHE_HOME`, even with `CacheDirectory=` set - its synthesized
  passwd home is `/`, so a program that caches under `~/.cache` or
  `$XDG_CACHE_HOME` silently falls back to a temp dir (read-only under
  `ProtectSystem=strict`). The fix shape is `CacheDirectory = <name>`
  PLUS an `Environment` line pointing `XDG_CACHE_HOME` at `%C/<name>`
  (`modules/dmarc-monitor.nix` carries both). Assert on the RUNNING
  process's `/proc/<MainPID>/environ`, never `systemctl show -p
  Environment` (it expands the `%C` specifier); the assertion lives in
  the "IP database cache dir" subtest of `tests/parsedmarc-e2e.nix`.
- Consumer-contract rule: a change to what the wrapper RENDERS (e.g. the
  1.2.2+ relay `auth` object) is checked against the consumers FIRST,
  read-only, about a minute:
  `nix build .#checks.x86_64-linux.<name> --override-input nix-email
  /home/lars/projects/nix-email --no-write-lock-file` in SystemNix
  (`nix-email-contract`) and pbx-artmann (`nix-email-contract`, `-flip`,
  `-cut`, `-retire`). A break there is a TODO_LIST row tagged
  `(repo: <name>)`, not an edit in their tree.
- STALWART SURFACE: the wrapper VENDORS the 0.16 module
  (`modules/stalwart-module/`, nixpkgs PR #552103; `pkgs.stalwart`
  remains the 0.15.5 line) pinned to the PR's ORIGINAL head `9b15e1f`
  (still reachable on `0x57e11a/nixpkgs`); the PR was REWRITTEN on
  2026-11-30 (head `08a36c1`: `provision.url` -> `provision.urls`, a
  rewritten validator and provision unit) and a re-vendor is a
  deliberate merge with a consumer-breaking rename - the TODO_LIST
  drift row owns it, never re-vendor as a side effect of a bump; the
  pre-1.0 binary = the pin's
  `stalwart_0_16`. x86-64-v2 is absorbed in VMs by tests/common.nix
  `v2CpuPatches` (`-cpu max`, TCG-safe), applied at TEST level via
  `defaults = common.v2CpuPatches;` in every runNixOSTest so a node
  cannot forget it; real hosts need a consumer-side v2 CPU check (an
  assertion-based guard is IMPOSSIBLE: reading
  `virtualisation.qemu.options` from assertions recurses via
  system.build.toplevel, and options-existence cannot discriminate VM
  evals - proven 2026-10-28).
- ALL-LATEST VENDOR TRAIN (owner decision 2026-11-05, standing):
  parsedmarc is VENDORED-AHEAD via `services.dmarc-monitor.package`
  (single-source `pkgs/parsedmarc/`; the nixpkgs module has NO package
  option, the wrapper renders ExecStart with mkForce); Stalwart 1.x
  server + webui + spam-filter are vendored in `pkgs/stalwart_1/` (the
  retired `stalwart_1_0`/`stalwart-cli-1_0` names must not come back);
  the provisioning CLI is the pin's `stalwart-cli` (floor-asserted),
  `packages.stalwart-migrate` is the VENDORED `pkgs/stalwart-migrate/`
  (v1.1.0, re-vendored 2026-12-13 while the pin still ships 1.0.9 - the
  tool must match the deployed server line; it rode the pin only while
  the pin was ahead) and MUST build
  WITHOUT its default `enterprise` feature. The module DEFAULT is the
  1.x line since the owner flip of 2026-11-15; 1.0.0 is a hard store
  boundary: a pre-1.0 store runs the migration
  (`stalwart-migrate-1x-e2e` is the rehearsal) BEFORE switching, or
  pins `stalwart_0_16`; the migrate e2es pin their 0.16 seeding nodes
  explicitly.
- Version truth (split-brain rule): CURRENT version numbers live in the
  README status blockquote + ledger ONLY - eval them
  (`nix eval .#nixosConfigurations.demo.config.services.stalwart.package.version`,
  `.services.stalwart.package.webui.version`,
  `.services.dmarc-monitor.package.version`; pin attrs via
  `(builtins.getFlake "github:NixOS/nixpkgs/<rev>")
  .legacyPackages.x86_64-linux`), never from memory.
- systemd namespace traps (three VM runs, 2026-10-28): ReadWritePaths
  with the `-` prefix is evaluated ONCE at namespace setup - a path that
  appears LATER (e.g. postfix's localMail maildir at first delivery)
  never gets the rw bind and ProtectSystem=strict keeps it read-only
  forever (silent Errno 30). EVERY ExecStartPre command is namespaced -
  the `+` prefix exempts only user/group/credentials, NOT mounts, so a
  pre-creation step dies at `226/NAMESPACE` before its command runs.
  Pre-create such paths via systemd.tmpfiles (boot time) and whitelist
  UNPREFIXED so regressions fail the unit loudly; the dmarc localMail
  contract is eval-pinned in dmarc-eval's localMail-shape eval.

## The gate

`nix flake check` is the full gate: eval contracts + nine NixOS VM tests
(`tests/check-expected.json` owns the list: the `*-e2e` entries; ~2-8 min
each; the SMTP subtests intentionally wait out ~60 s of resolver
timeouts in the DNS-less VM). Failed check results are CACHED - a rerun
without an input change replays the old verdict.

Gate commands never wear pipes: a pipe reports the FILTER's exit code, so
`cmd | tail` can print PASSED on a failing run. Redirect and echo the exit
code into the log instead, then read the log:

```sh
nix flake check > /tmp/gate.log 2>&1; echo "EXIT:$?" >> /tmp/gate.log
```

Never run `buildflow` and `nix flake check` CONCURRENTLY. An EMPTY `nix
build` log means CACHE HIT - force with `--rebuild` when execution is
the claim. `--rebuild` trap (hit twice, 2026-10-30): on a derivation
that was NEVER built it errors with "some outputs are not valid, so
checking is not possible" (it implies --check against a prior build) -
drop it for first builds, they execute anyway.

Known lint noise - deliberate non-fixes, do NOT "repair": the
parsedmarc-e2e fetchurl sha256 fixture pin (nix-checker hardcoded-hash
findings are wrong about fixtures); ruff F821 in
tests/fixtures/debug-template.py (silenced in-file - the driver injects
names at runtime); `{ ... }` vs `{...}` in tests/*.nix coexist
intentionally; nix-checker port-collision findings are cross-context
false positives (root-fixed in the checker - keep the step); bandit
B404/B603/B108 on host-parse-fixture.py and vulture `auth` on
migrate_v016.py are accepted noise / false positive.

Two-layer ruff policy (checked 2026-12-04). CI runs only the error floor
`ruff check --select E4,E7,E9,F` (`.github/workflows/ci.yml`, binary via the
`.#ruff-floor` app in `flake-modules/devshells.nix`) fail-closed over every
tracked `.py`; the repo has no `ruff.toml` or `pyproject.toml`. buildflow
runs a much wider rule set on the same files (families seen: EXE, UP, PLW,
SIM, RUF, PIE, BLE) and it is a REQUIRED gate for Python under `scripts/`
and `modules/`: every finding is fixed in the script. A
`# noqa: <RULE> - <reason>` is allowed only where the rule cannot be met
without a behavior change, and must sit on the exact line ruff flags
(otherwise RUF100 fires). No per-file-ignores.

Why 36 ruff findings appeared "suddenly" on 2026-12-04 (EXE001, UP031,
PLW1510, SIM, RUF, PIE810, BLE001 in five files; fixed in 750611c at
15:03): the findings were not new. `buildflow history` shows
`ruff-check-fix` failing with the same EXE001 on
modules/deliverability-probe.py on 2026-11-18 (run 20261118-124829) and
2026-12-02 (run 20261202-094804), and four of the five files were last
touched before 2026-12-03 19:00. The 06:21 closeout run
(20261204-052152, HEAD c369b05) passed with `ruff-check` in 2 ms and
`ruff-check-fix:detect` in 3 ms, inside a run that logged "result cache:
29 hits, 5 misses", while the 12:26 run that failed (20261204-122640,
"Result cache: 0 entries written", 306 files hashed) took 212 ms. A fresh
`ruff check` on this tree needs tens of milliseconds, so the morning step
was a result-cache replay, not a scan (candidate: result cache). The
binary did not change in between (`buildflow timings` shows version
478945b for every run; the profile installed it on 2026-12-03, version
284). Not proven: buildflow does not expose a per-step cache hit flag, so
the replay is inferred from timing plus the hit counter. Note that the
closeout log already listed "ruff-check 269 findings reported" at warning
severity, so "buildflow zero" there meant zero gate failures, not zero
ruff findings.

buildflow reports must state the binary sha they ran against
(`buildflow version`, for example 478945b). The installed binary can lag
its source repo: `buildflow doctor` warned on 2026-12-04 that HEAD was
a8bb5df in the BuildFlow repo, so commits after the build were not in the
binary. Quote the summary's findings section, not only the exit code. A
"gate green" claim must also say whether it could be a replay: buildflow
does not expose a per-step cache-hit flag, so run
`BUILDFLOW_NO_RESULT_CACHE=1 buildflow ...` whenever a step's verdict
matters (the 2026-12-04 ruff regression above rode a replayed pass).

Workflow edits need a LOCAL actionlint WITH shellcheck (devShell or the
pre-push `nix shell` fallback - bare `nix run nixpkgs#actionlint` is
blind); heredocs with quoted delimiters dissolve the SC2016/2064/1012
quoting crab-walk. statix W20 is FIXED, not tolerated: collapse
`services = { stalwart = { ... }; }` blocks ALL the way down in VM-test
node configs. vulnix crashes fleet-wide (NVD retired the legacy feeds),
skipped in .buildflow.yml (BuildFlow's "unscannable store path" hint is
a misdiagnosis of that crash).

`config.assertions` is the RAW list: every assertion sits in it whether
it passes or fails, so a test that checks an assertion's PRESENCE can
never fire (two "trips" checks were exactly that until 2026-12-02). Trip
checks are truth-based (`!a.assertion && a.message == ...`), and asserts
bound in a `let` are dead unless forced; `tests/module-import-eval.nix`
is the pattern.

Reading a CI log: `gh run view <id> --log-failed` stamps every line with
its FLUSH time and output arrives in batches, so a batch that did not
stream in real time cannot be mapped onto the wall clock - anchor on a
line whose stamp is trustworthy (a VM's `[0.01s] ... starting vm`) and
check that the batch's stamp delta matches its driver-time delta before
quoting a clock time. A `cancelled` run was superseded by a newer push
(the workflow's `concurrency` block cancels in progress), not broken: a
harness banner that calls the latest run "failing" can point at one, so
name the newest run first (`gh run list --limit 3`; 2026-12-05 and
2026-12-07). `vm-test-run-stalwart-e2e>` prefixes BOTH
`stalwart-e2e` and `stalwart-e2e-v1`; the two interleave under one prefix
(`docs/probes/2026-12-03/README.md`). Known infra noise: GitHub cache-API
`ResourceExhausted ... rate limit exceeded` kills `nix flake check` mid
store-path copy ("substituter ... is disabled"; every lint/eval step
green) - the remedy is `gh run rerun --failed`, but grep the WHOLE failed
log for non-infra errors BEFORE rerunning: a real parsedmarc-e2e timeout
hid under two throttle reds once (2026-11-01; cache signatures mask test
failures).

Test assertions are transcribed from observed transcripts, not from expected
output: grep the line you want to assert out of an existing test log or a
debug VM run first. Reading it in upstream source is NOT evidence of what the
journal/log prints (the `Mailbox over quota.` vs `Message rescheduled for
delivery` lesson, 2026-09-15).

In-VM assertions are file-based, never `producer | grep -q`: the test shell
runs pipefail, so grep -q's early exit can EPIPE the producer (observed as
curl exit 23 on a matching payload, 2026-09-15) - and `! producer | grep -q`
can phantom-green. Dump the producer to a file, then grep the file.

The canonical force-assert pattern wraps both rules plus one more: a
forced command (systemctl start, a manual probe run) must land its
output in a file, and the ASSERTION message must carry a context-free
tail of that file - so a red test explains itself in the driver log
instead of pointing at a file the CI sweeper already deleted:

```python
machine.succeed(
    "systemctl start mail-deliverability-probe.service"
    " > /tmp/probe-run.log 2>&1"
)
result = machine.succeed(
    "systemctl show -p Result --value mail-deliverability-probe.service"
).strip()
assert result == "success", (
    f"probe unit Result={result}, journal tail:"
    f" {machine.succeed('journalctl -u mail-deliverability-probe -b 0 --no-pager -n 40')}"
)
```

Force (start it), capture (> file), assert (on the unit Result), explain
(the tail rides the assertion message). The deliverability-e2e battery
subtest is the reference; copy it rather than re-deriving the dance.

Shell fragments inside a `testScript` are string literals, so none of the
above catches a bash syntax error. `scripts/check-testscript-shell.py`
closes that hole: it extracts every `testScript = ''...'';` block, folds
implicit string concatenation with Python's `ast`, and runs `bash -n` over
each constant argument to `succeed`/`fail`/`execute`/`wait_until_succeeds`/
`wait_until_fails`. CI and the pre-push hook both run it (with `--self-test`,
which asserts the 28e5dd7 unclosed-brace shape fails and the closed shape
passes). Run it before rerunning an expensive VM test:

```sh
python3 scripts/check-testscript-shell.py
```

Any repo tool that carries a `--self-test` gets that self-test re-run in
the SAME session that mutates the tool: a mutated checker that is never
re-verified silently changes semantics on its next consumer (the
2026-11-01 annotate-driver reformat rode unverified; caught by review,
not by the tool).

## Text gates: which lint owns which failure class

Eight scripts guard the text side of the tree. Knowing which one fired is
the difference between a one-line fix and an afternoon. Since 2026-11-18
the markdown four and the two VM-test lints also run HERMETICALLY as the
`text-gates` and `vm-test-lint` flake checks (pinned gawk/python3/bash,
over the flake source, self-tests first) - CI builds those checks as its
fail-fast lane instead of running the runner's ambient shell tools; the
raw scripts remain the nix-free dev loop.

| Script                                | Owns            | Fails on                                                                                                                                       |
| ------------------------------------- | --------------- | ---------------------------------------------------------------------------------------------------------------------------------------------- |
| `scripts/check-md-table-pipes.sh`     | table integrity | an unescaped pipe character inside a cell (GFM splits the row and silently drops columns)                                                      |
| `scripts/check-md-list-markers.sh`    | list integrity  | a `-`/`*` marker that starts a line because a prose line wrapped; an indented line that starts with `>`/`>=` (dprint reads it as a blockquote) |
| `scripts/check-check-set-drift.sh`    | count rot       | a numeric check-set claim ("the 7 checks") in `README.md`/`AGENTS.md`                                                                          |
| `scripts/check-md-anchors.py`         | front door      | an in-file anchor with no heading; a level-2 heading missing from or duplicated in `## Contents`                                               |
| `scripts/check-readme-versions.py`    | version truth   | the README status block naming a Stalwart/parsedmarc version the flake does not build (a flake check, not a CI step)                           |
| `scripts/check-testscript-shell.py`   | test scripts    | a bash syntax error inside a `testScript` string literal                                                                                       |
| `scripts/check-vm-pipe-assertions.sh` | test assertions | a piped `grep`/`tail`/`head` assertion in `tests/*.nix` (exit-23 class); per-line `# vm-pipe-ok: <reason>` exempts in-VM plumbing              |
| `scripts/check-deprecated-aliases.py` | eval noise      | a `warnAlias` nixpkgs attribute named in a default or fixture (a per-switch warning for every consumer)                                        |

Not every script carries a `--self-test` flag: `check-md-anchors.py`,
`check-readme-versions.py`, `check-testscript-shell.py`,
`check-vm-pipe-assertions.sh` and `check-deprecated-aliases.py` do; the
two markdown scripts and the drift check are proven by
`scripts/selftest-docs-gates.sh` (both directions: planted defect must
fail, clean input must pass). Run the matching proof in the session that
mutates a tool (see "The gate"). The anchor lint is the
one to reach for first when a heading edit "looks fine" but CI disagrees,
and `sh scripts/selftest-docs-gates.sh` proves all five text gates at once
(0.7 s; POSIX-octal fixtures - bash-only printf escapes once red CI for
four days on the runner's shell) - the `text-gates` flake check replays
the FULL matrix hermetically, so the fixtures live in that ONE file.

The markdown lints and the drift alarm read the git INDEX, not the
working tree (`git ls-files` supplies the file list), so an uncommitted
add/delete makes them scan a different set than the tree you are looking
at - stage first, or pass the paths explicitly.

Repo-tool traps: `rg -rln` is NOT "recursive + line-number" (`-r`
REPLACES matches with the next arg and corrupts output; use `rg -l -n`);
bare `nix fmt` forwards no paths and dies on STDIN (check-mode:
`nix fmt -- . --check`; run before yielding on any session that touched
`.nix` - the daemon pushes mid-session). Since 2026-11-01 the flake
`nix fmt` is a UNIFIED wrapper (alejandra for `.nix`, dprint for
json/yaml/markdown/dockerfile), so a green `nix fmt` proves BOTH
toolchains. Extract cross-file identifiers mechanically (`grep -o`,
`git diff` read-back), never from memory.

Convention for new repo python: `#!/usr/bin/env python3`, `from __future__
import annotations`, typed signatures on the helpers, `check=False` where
the return code is inspected rather than raised, and a `--self-test` that
proves both directions. The lint scripts follow it; the older scripts
predate it and are not retrofitted mid-change (ruff's `E4,E7,E9,F` floor is
the hard rule for all of them).

## VM debug loops

Distilled from the FIFO-console and 0.16-upgrade sessions (2026-10).
AGENTS.md keeps only pointers to this section.

Demo VM (`nix run .#vm`): debug via a FIFO console - MECHANIZED as
`scripts/demo-console.sh [timeout-seconds]` (session dir with FIFO +
console log, `sleep infinity` holder, hard timeout, orphan-QEMU sweep;
the manual recipe - `mkfifo in && cat in |
<vm-closure>/bin/run-demo-vm > log` - is one wrong redirection away from
a hung orphan QEMU holding the demo-disk write lock). A one-command
post-bump smoke against the forwarded ports ships as
`python3 scripts/demo-smoke.py` (5 legs, transcript
`docs/probes/2026-11-01_demo-smoke-tooling/`). Probe LAYERED: guest
service -> guest loopback -> HOST port; "connects but never answers"
behind a port forward is a FIREWALL signature (ledger (k)).

A QEMU that dies at start (2026-12-21): a shell that exports
`LD_LIBRARY_PATH` with a pipewire `-jack` lib makes the pinned QEMU 11.1.2
load the host's `libjack.so.0`, which wants a newer libpipewire:
`symbol lookup error: ...pipewire-1.6.12-jack/lib/libjack.so.0: undefined
symbol: pw_thread_loop_set_thread_utils`, printed once on the serial
console. Boot with `env -u LD_LIBRARY_PATH bash scripts/demo-console.sh`
(verified: the forwarded ports answered about seven minutes later under
load 100). When a boot prints nothing on the forwarded ports, grep the
console log for `symbol lookup error` FIRST. Since the same day
`demo-console.sh` hands the runner the FIFO as stdin directly (no
`cat fifo | runner`), so a session lasts exactly as long as the runner: a
QEMU that dies at start ends it at once (rc 127, verified live) instead of
idling to the timeout, and so does a `poweroff` (rc 0).

Host-side loops are fine for client-side forensics only - a host binary
spike is a DEAD END for Stalwart (listeners never bind on the host):
swaks + a python SMTP sink works, and swaks attachments take `@path`,
not `<path>` (that sends the path STRING).

VM-test debug loop rules (the driver dance itself is MECHANIZED below):
driver python runs on the HOST - VM-port work must be packaged scripts or
`machine.succeed`, never host socket code.

The dance is MECHANIZED: `scripts/vm-debug.sh [--script-only] [--check]
[check] [test-script]` builds the GC root, extracts the per-test driver
from the check derivation's buildCommand (the check output itself is an
EMPTY dir; `runNixOSTest` puts no bin/ there), generates a starter
script with the rules below baked in (under
`~/.cache/nix-email/vm-debug/`, never `/tmp` - user scripts from `/tmp`
are copied there first; a sweeper broke a run mid-session once), lints
(`--check`: py_compile + rules (b)/(f) + host-socket detection), and
runs the driver (`--test-script ... -o ...`); `--script-only` prints
the driver command line instead of executing. Verified 2026-10-19
through driver invocation (smoke script, no boot); `--check` +
`--script-only` verified 2026-11-01 (transcript
`docs/probes/2026-11-01_demo-smoke-tooling/`). Unit-script PATH trap
(pbx run 15, 2026-10-20): a unit's `ExecStartPre` PATH is NOT the console
PATH - bare tool names that work in `machine.succeed` (`ip`) fail inside
unit scripts (`command not found`, looping into the start timeout and
failing the unit itself); use absolute `${pkgs.X}/bin/tool` store paths in
any unit script a test defines.

Rules:

(a) long `machine.execute` payloads die silently (status -1/28) - capture via
`succeed("... > /tmp/f.log 2>&1")` and `cat` the file.

(b) NEVER `systemctl start stalwart-provision.service` manually mid-test - a
manual RE-run's try-restart races the probe (535 on VALID creds). Wait for
`stalwart.service` + `wait_for_open_port`.

(c) journal greps must quote concrete phrases (bare `over` matches every
"Consumed ... over Ns" line).

(d) BrokenPipeError driver death = rerun. (e) FINGERPRINT BEFORE THEORY on
served-vs-pinned mismatches: dump the actual served cert/state with one
vm-debug probe before any hypothesis work - the bind-e2e cert time bomb
burned ~7 runs before a 1-minute fingerprint named the rcgen fallback.
(f) test-driver scripts run with ERREXIT - `cmd; echo RC:$?` NEVER
captures cmd's failure (the compound aborts at cmd; the failure surfaces
as the compound's own exit code - the A4 v1/v2 lesson, 2026-10-31):
capture via `> file 2>&1` + cat, or `|| true` wrappers around the
command whose code you want. (g) never awk `$1`/`$2` inside a driver
command string (the fields arrive empty, 2026-12-03); use
`find -user`/`-perm` or grep file dumps.

0.16-upgrade loop: (a) PROBE BEFORE RERUN - boot the FIFO console before
rerunning a failed VM test; (b) NEVER trust a sibling report's "green" - read
the stored log / `nix path-info --json registrationTime`; (c) NO SCHEMA CLAIM
without an apply transcript (Rust doc comments lied once: `User.name`); (d)
let provisioning settle before probing (port-open != server-ready; the
ExecStartPost restart window eats connections); (e) logged artifacts dump on
failure by default; (f) VM nets split by SHAPE (A4 scope split, settled
2026-10-31, transcript `docs/probes/2026-10-31-dnsmasq-forward/`):
MULTI-NODE test-driver nets have NO user-net NIC at all (no default
route - 10.0.2.3 is INSTANTLY unreachable, dig exit 9 in ~60 ms; dnsmasq
REFUSES non-local forwards), so external-name deps in
`nix flake check` VMs need a dnsmasq LOCAL zone - hermetic shapes only
there; the SINGLE-VM demo DOES have live slirp DNS (10.0.2.3 answers,
getent exit 0; the demo's 2026-10-18 boot race was the 0.16 reload
validation resolving via the system resolver - the demo pins
DnsResolver = Cloudflare); (g)
serialize heavy VM builds ACROSS repos (concurrent builds OOM-killed a run
once); (h) a demo VM on a STARVED host is slow, not broken (2026-12-21):
at load 150 to 195 on 32 cores QEMU got 3.6 % of one core, the guest clock
lost most of an hour, `stalwart-provision` did not finish in 10 to 25
minutes (no stop at all, or a stop that never completed) and a console
command answered minutes late; the same disk booted in about two minutes
at load 50. Read `uptime` before diagnosing a stalled demo boot.

Host sandbox probe: a unit's systemd sandbox can be reproduced on the
HOST in seconds, without a VM, by running the binary under the same
restrictions:

```sh
sudo systemd-run --quiet --pipe --wait --collect \
  -p DynamicUser=yes -p StateDirectory=<x> -p ProtectHome=yes \
  -p ProtectSystem=strict -p PrivateTmp=yes \
  [-p CacheDirectory=<name> -E XDG_CACHE_HOME=/var/cache/<name>] \
  <binary> -c '...'
```

The rule: this proves the SANDBOX SHAPE (env, writable paths, namespace
refusals - the DynamicUser/XDG trap above was pinned this way) and
nothing else. It never exercises the VM listener/network path, so a
green probe never retires a VM run.

Reload-action egress dependence (2026-10-30, proven from this tree + the
pbx-artmann VM): the provision plan's trailing reload action makes
stalwart RE-VALIDATE its settings, and an Oidc Directory in the plan
turns that validation into a NETWORK operation - the discovery document
AND the jwks_uri are GETed over HTTPS via the system resolver and the
SYSTEM trust store (rustls-platform-verifier; the issuer field must
byte-equal the plan's issuerUrl). Inside a nix build sandbox the VM has
no egress at all, so ANY test that provisions an Oidc directory dies at
the reload's fetch (validationFailed, "Discovery fetch failed"). The
working stub pattern lives in pbx-artmann's
tests/stalwart-host-wiring.nix: /etc/hosts pin + loopback HTTPS server
serving the real discovery doc + security.pki.certificateFiles CA.

## Release procedure

Distilled from the v0.3.0/v0.3.1 cuts (2026-09-17). The auto-commit daemon
races explicit commits - for release-critical files (CHANGELOG above all),
commit in the SAME tool call that edits them, before drafting anything else.

1. Assess: `git log <last-tag>..HEAD --oneline` - is [Unreleased] carrying a
   release-worthy payload?
2. Cut the CHANGELOG: rename `## [Unreleased]` -> `## [X.Y.Z] - <date>`,
   merge any duplicate `### Added/Changed/Fixed` blocks into single sections
   (sessions append in parallel - check for doubles), leave a fresh empty
   `## [Unreleased]` with the three headers. Commit immediately.
3. Verify the claim surface BEFORE writing notes: `git diff <last>..HEAD --
   modules/` (a "docs-only / no breaking changes" claim needs this diff).
4. Gates: `buildflow` (wrapper) AND the full `nix flake check` (the VM
   suites - buildflow's flake-check step is eval-only). Both redirect to
   logs, read the logs, EXIT:0 required.
5. Annotated tag: `git tag -a vX.Y.Z -m "<key changes one-liner>"`, then
   verify the tagged tree: `git show vX.Y.Z:CHANGELOG.md | grep '<X.Y.Z>'`.
6. Push master + tag (the pre-push formatting hook runs).
7. Verify tag CI goes green (`gh run list`, the tag push runs the full
   `nix flake check`).
8. `gh release create vX.Y.Z --latest --title ... --notes-file ...` with a
   nixpkgs-pin evidence footer (rev + "narHash unchanged since vX.Y.Z-1"
   from flake.lock), then `gh release view vX.Y.Z` (not draft, Latest).
9. Note the release in TODO_LIST/decision docs if a consumer pin decision
   (C17-class) was waiting on the tag.

## Formatting gate (pre-push)

CI fail-closes on `nix fmt -- . --check`: the flake formatter is a
UNIFIED wrapper (since 2026-11-01) - alejandra checks `.nix`, dprint
checks json/yaml/markdown/dockerfile (dprint.json; archived corridors
excluded). A local `pre-push`
hook in `.githooks/` runs the same check before every push, plus the
ruff floor (CI's exact command over the tracked Python files, since
2026-12-29), the
check-inventory lockstep (`scripts/check-inventory.sh` - the flake's
declared checks must match CI's expected lists) and the four text lints
below, so an unformatted tree, a Python lint finding, a drifted check
inventory or a rotted
`## Contents` row fails locally instead of going red on master
(which happened twice on 2026-09-16 for formatting, and three unnoticed
times on 2026-09-23 for inventory drift). Bypassing with
`git push --no-verify` is discouraged - CI still enforces everything. If
the hook fires, run `nix fmt -- .` and re-push. Fresh clones must re-set
`git config core.hooksPath .githooks` - hooksPath is repo-LOCAL config and
the hook directory dangles silently without it (CI is the real gate;
this clone has sat in that state since 2026-11-02 and was found still
uninstalled on 2026-12-29, after thirteen red runs). Do NOT install it
by automation (no devShell `shellHook`): the
auto-commit daemon pushes from this clone with a plain `git push` under a
30-second command budget (`projects-management-automation`,
`unified_git_helpers.go`), so a hook that runs for minutes would turn
every daemon push into a timeout.

What this hook does NOT cover: the auto-commit daemon on this workstation
pushes WITHOUT running git hooks, and branch protection does not block it
(decision C18). A green `pre-push` therefore says nothing about what the
daemon already shipped - `ci.yml` is the only guarantee, and a red run is
never dismissed as "the known one" without reading the failing step name.

Markdown writing rules (dprint-formatted; plugin pinned 0.28.2 after
<=0.22.1 silently DROPPED overflow table cells): escape a literal `|` in
a table cell as `\|` (GFM splits on raw pipes anyway - the pipe lint
catches it), and never let a mid-sentence `-`/`+`/`>` start a line (a
wrap that opens with `>=` becomes a blockquote under dprint - the list
lint catches both shapes) - run
`git diff` after every dprint pass over prose. Two excludes are
deliberate, do NOT remove: `docs/{status,planning}/archived/**` (frozen
snapshots; the pipe lint still covers them) and `.config/metadata.yaml`
(the fleet's project-meta tool rewrites it with 4-space sequence
indents, so formatting it re-breaks at the next `meta touch`; that was
the red "Enforce formatting" CI step 2026-11-19 to 2026-12-02). When
touching hook config, `core.hooksPath` can dangle silently: `git config
core.hooksPath && ls "$(git config core.hooksPath)"`.

Buildflow's `nix-fmt` step copies the `.nix` files into a temp dir and
runs `nix fmt` THERE, so the unified wrapper must tolerate a CWD without
`dprint.json` (it skips the dprint half with a note since 2026-11-02).
Do NOT "fix" that by pinning the config inside the wrapper: BuildFlow's
copy does not carry `dprint.json`, and `${../dprint.json}` resolves to a
store path that does not exist at eval time (tried, broke the step
differently). The archive freeze (`dprint.json` excludes) is
convention-only: a tool that runs dprint through a RELOCATED config
drops the excludes (dprint resolves them against the config file's
directory). BuildFlow did exactly that until 2026-12-03 (gotcha #320)
and `buildflow --fix` reformatted 22 frozen reports; fixed binary =
`buildflow --version` 6f8356a6 or newer. If frozen files ever show up
reformatted, CONTAIN FIRST - within minutes, before any root-causing
(the 2026-12-03 session spent about 75 minutes on the autopsy while the
archive stayed exposed): skip the step via `.buildflow.yml` `skip_steps`,
restore from the commit BEFORE the reformat, THEN check the binary
version.

## Probe scripts (docs/probes)

Probe/bench/forensic scripts are first-class Python and stay **ruff-clean
under the CI floor select** (`E4,E7,E9,F`), the same floor the rest of the
repo answers to. Doctrine (decided 2026-10-23, closes the recurring
SIM115/FURB167/PLW1510 debate):

- **No per-file-ignores for `docs/probes/`.** A rule that fires is fixed in
  the script, not suppressed for the whole directory - a growing ignore block
  would silently stop linting future probes.
- **Executable bit instead of a dropped shebang**: probe scripts keep
  `#!/usr/bin/env python3` and are `chmod +x` (EXE001 class).
- **One justified `# noqa: <RULE> - <why>` is allowed** where the finding is
  structurally correct (e.g. SIM115 on a long-lived file handle handed to a
  child process). Name the rule, state the reason, keep it single-line.
- Anything else (`SIM115` read-once opens, `FURB167` regex aliases,
  `PLW1510` subprocess `check=`) is a fix: use `Path.read_text()`,
  `re.IGNORECASE`/`re.MULTILINE`, and explicit `check=False` where the
  return code is inspected instead of raised.

## Architecture diagrams

The D2 sources and rendered SVGs live in
`docs/architecture-understanding/`. After editing a `.d2` file, regenerate
its SVG (elk layout is what the committed renders use):

```sh
nix run nixpkgs#d2 -- --layout=elk docs/architecture-understanding/<file>.d2 \
  docs/architecture-understanding/<file>.svg
```

Commit the `.d2` and the `.svg` together - the SVG is the artifact readers
open, the D2 is the source of truth.

## Docs map

- `README.md` - architecture, module docs, go-live runbook, ledger.
- `FEATURES.md` - honest feature inventory by status.
- `TODO_LIST.md` - open bounded work (delete done items; CHANGELOG records them).
- `ROADMAP.md` - long-term themes and open user decisions.
- `CHANGELOG.md` - what changed.
- `docs/{status,planning,reviews}/` - point-in-time session snapshots
  (historical; annotated as work resolves). Annotation mechanics: the
  docs-health skill's `annotate` toolkit driven end-to-end by
  `scripts/annotate-corridor.py` (verdict map by line number ->
  emit-keys -> spec -> `--verify` -> apply -> check-rows; refuses prose
  lines with the manual house-grammar recipe; `--self-test` built in).
