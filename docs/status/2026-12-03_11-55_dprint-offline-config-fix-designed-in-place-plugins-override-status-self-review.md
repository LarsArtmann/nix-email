# 2026-12-03 11:55 CET - Full session status + self-review: the dprint exclude regression is re-derived to an exact fix (in-place `--plugins` override), probe-verified, NOT yet implemented

Scope line - what this report covers: the continuation of the same session
after a context reset at 10:56 CET (same Crush process, started 06:36:44).
It covers ONLY this session's lane: the BuildFlow dprint regression, its
nix-email fallout, and the red-master triage. The pin advance, the VM
battery and the docs passes belong to the session behind the 06-51, 10-35
and 11-13 reports and were NOT touched.

**Addendum 2026-12-03 16:35 CET:** everything below is the 11:55 snapshot.
Since then, DONE: the BuildFlow fix is implemented, lint- and audit-green,
and deployed (profile binary `6f8356a6`, in-place `--plugins` override, real
binary regression test with built-in control, gotcha #320, CHANGELOG,
DOMAIN_LANGUAGE, TODO DS2 corrected); `vendorHash` refreshed with the
flake's own updater; proof on a scratch clone (old binary reports the 22
frozen files, fixed binary leaves the tree byte-identical and still formats
real drift); `dprint-format` re-enabled in `.buildflow.yml` after a clean
`buildflow -s dprint-format --fix` on the real repo. Question g/1 was
answered by the "keep going" instruction; g/2 (fleet-wide audit) and g/3
remain open.

This report supersedes two statements of the 10:30 report
(`2026-12-03_10-30_buildflow-dprint-excludes-dead-archive-restored-status-self-review.md`):
its "verified upstream fix shape" (negated CLI patterns) is unsound as a
BuildFlow fix, and its next-steps list 5 to 9 is replaced by section f
below.

**Created:** 2026-12-03 11:55:44 CET (`date`, measured at report start) -
Crush session (glm-5.4), started 2026-12-03 06:36:44 CET.

State at authoring time, all measured: `git status --short` clean; HEAD
`9d5851a` (11:30:49), master AHEAD of `origin/master` by 5 commits (the
daemon pushes roughly hourly, so none of them has CI evidence yet);
newest CI run is still `47061316742` on `cacfcbb` = failure
(`stalwart-bind-e2e` plus the cache throttle flake). BuildFlow repo: HEAD
`8f005510d` (10:37), foreign UNCOMMITTED work in five
`.github/workflows/*.yml` files (another session's lane); this session has
edited nothing there.

## a) FULLY DONE

1. **Carried over from the 10:30 report and still true:** the writer is
   stopped (`.buildflow.yml` skips `dprint-format`), the archive is
   restored byte-identically (`cacfcbb`), and red master is triaged.
2. **The handed-off `stalwart-bind-e2e` red is fixed by its owner.** The
   pin-advance session changed the grep to case-insensitive in `7dd8387`
   (stalwart-cli 2.0.1 prints `✓ Upserted Certificate (1 object)`), and
   its 11-13 report claims VM battery 8/8 green locally. The commit is
   unpushed, so it is unproven in CI.
3. **The 10:30 report is committed and formatter-clean.** The daemon
   committed it with one wrongly indented continuation line (`39e7acb`);
   `nix fmt -- <file>` changed exactly that one line (`0dedfe8`). Measured
   after the fix: `nix fmt -- <file> --check` exit 0; the pipe, list and
   anchor gates exit 0; 0 em dashes.
4. **Baseline ritual re-run at 10:56** (tree clean, three foreign daemon
   commits read, corridor dirs scanned): no file of this session was
   touched by another session, and vice versa.
5. **The REAL invocation shape is read from BuildFlow source, not
   inferred.** `dprintOfflineConfigArgs` (`tools/providers/dprint_offline_config.go`)
   returns `--config ~/.cache/buildflow/dprint-config/<hash>.json`;
   `resolveFormatterArgs` (`tools/providers/formatter_args.go`) prepends
   the dynamic flags BEFORE the subcommand and appends ABSOLUTE file paths
   from BuildFlow's own discovery, so the command is
   `dprint --config <derived> check --allow-no-files /abs/f1 ...`;
   `--config` is accepted before the subcommand (probe G2);
   `tools/providers/repair_dryrun_audit_test.go` allowlists
   `storeDprintOfflineConfig` as a write site.
6. **The bug is reproduced in isolation** with real dprint 0.64.3 (fixture
   repo, relocated copy of its config, explicit absolute file list): every
   excluded file is formatted (probes S1 and R1). A second silent hole is
   found: a config `includes` list ALSO dies after relocation, and then
   silently UNDER-formats (files that the repo config formats are skipped,
   probe X3: baseline 2 files, relocated 1 file).
7. **Four candidate fixes are measured against the baseline** with a
   differential harness (about 70 probe runs, same files, repo config
   versus relocated config plus compensation):

   | Candidate                                                         | Mechanism           | Measured verdict                                                                                                                                                                                                             |
   | ----------------------------------------------------------------- | ------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
   | `!` negated CLI patterns in the dynamic flags                     | positionals         | Restores `excludes` (S2), but positionals must follow the subcommand, so they cannot ride in the hook, and `includes` stays dead (X3 DIFF).                                                                                  |
   | Trailing `--excludes` / `--includes-override` after the file list | documented flags    | Restores both (S3, X3c), but both are multi-value flags: they swallow the files when placed before them (S3b) and are rejected before the subcommand (G1). Needs a new trailing-args hook in the generic formatter provider. |
   | Rewrite the patterns in the derived config with a `..` prefix     | config content only | Exact for 12 of 14 pattern classes (W1-W5, B1-B12), WRONG for trailing-slash directory patterns (B13 DIFF); it encodes dprint's anchoring rules in Go (a second implementation).                                             |
   | In-place `--plugins` override                                     | documented flag     | Exact by construction: the repository config stays where it is, so `excludes`, `includes`, `lockfile` and plugin paths keep their native meaning (P1, P2, P4). No file is written. No rule is re-implemented.                |

8. **The fix is chosen and its exact argv is probe-verified** (dprint
   0.64.3, the version on this host):
   `dprint --plugins <bundle file> [pass-through entries] --config <repo dprint.json> check --allow-no-files <files>`.
   Measured facts behind it:
   - `--plugins` is accepted BEFORE the subcommand and "overrides what is
     specified in the config file" (P1, P2).
   - It CANNOT be repeated (`cannot be used multiple times`, exit 10, L2),
     and a bare `--plugins a b` swallows every following token (P3), so the
     list must be ONE occurrence terminated by the `--config` flag.
   - The override never contacts the config's own remote URL: a listener
     on the URL the config named saw 0 connections during the run, while
     the unoverridden run failed with "Connection refused" (P0).
   - `lockfile: true` with every remote plugin covered runs without a
     lockfile (L1a).
   - Excludes stay native: the override run reports the same file set as
     the plain repo config (P1 equals the baseline).
9. **Every BuildFlow touchpoint of the old mechanism is enumerated:** the
   call site `tools/providers/dprint_provider.go:158`, the dry-run audit
   allowlist entry (`repair_dryrun_audit_test.go:47`), the test file
   `dprint_offline_config_test.go` (its `derivedPluginsWithExcludes`
   asserts `Excludes == ["docs/**"]` "carried unchanged", which pinned the
   bug), `AGENTS.md:161`, `CHANGELOG.md:22`, `TODO_LIST.md:767` (row DS2),
   and the gotcha register (next free number is 320).
10. **The binary install path is identified:** the deployed binary is
    `67b7f5dcbad613079a05882b2819f9f72a3e6bb1-dirty` in the nix profile
    (generation 278, 2026-12-03), so a fix reaches the session-start hook
    only after `nix build .` plus `nix run .#reinstall` (or an equivalent
    profile install).

## b) PARTIALLY DONE

1. ~~**The root-cause fix: design 100 percent, implementation 0 percent.**~~ done — (2026-12-03 - implemented + deployed, the 16-58 report)
   ~~The design, its argv, its exactness limits (`extends` stays a bail-out;~~
   ~~a truthy `lockfile` plus an uncovered remote pass-through is a new~~
   ~~bail-out because the override may bypass the lockfile; JSONC comments~~
   ~~stay unparseable, as before) and its test plan are settled. No line of~~
   ~~BuildFlow code, test or doc is written yet.~~
2. ~~**The hand-off to the owner is written but already partly stale.** The~~ done — resolved 2026-12-03 - superseded by the 16-58 report
   ~~10:30 report asks the owner whether to file or fix; this report answers~~
   ~~the technical half (fix, in-place override) and leaves only the~~
   ~~deployment and scope questions (section g).~~
3. ~~**The todo list reflects reality** (12 items: 6 done, the BuildFlow fix~~ done — (2026-12-03 docs-health pass - the TODO rows exist)
   ~~and everything after it open).~~
4. ~~**Process loading is done for the next step:** the `buildflow` and~~ done — (2026-12-03 - 16-58 a/7)
   ~~`how-to-golang` skills are loaded, BuildFlow's `AGENTS.md` (the~~
   ~~authority for developing BuildFlow) is read through line 216: max 350~~
   ~~lines per Go file, no `errors.New`/`fmt.Errorf`/`panic`, gomega only,~~
   ~~every regression test mutation-verified, `git add` before `nix build`.~~

## c) NOT STARTED

1. ~~BuildFlow code: replace `dprint_offline_config.go` with an in-place~~ done — (2026-12-03 - the 16-58 report a/4)
   ~~override (`dprintOfflinePluginArgs`: parse the repo config, swap~~
   ~~covered remote URLs for bundle files, pass the rest through, emit~~
   ~~`--plugins ... --config <repo config>`); delete the cache writer.~~
2. ~~BuildFlow tests: rewrite `dprint_offline_config_test.go`; add a~~ done — (2026-12-03 - the 16-58 report a/5)
   ~~real-dprint regression test with a built-in control (a relocated config~~
   ~~MUST report the excluded file, the provider args MUST NOT).~~
3. ~~Remove the stale dry-run audit allowlist entry.~~ done — (2026-12-03 - the 16-58 report a/6)
4. ~~BuildFlow docs: `AGENTS.md:161`, `CHANGELOG.md` entry, gotcha 320 with~~ done — (2026-12-03 - the 16-58 report a/8)
   ~~its topic-index rows, a note on `TODO_LIST.md` row DS2.~~
5. ~~BuildFlow gates on the change: package tests, golangci-lint,~~ done — (2026-12-03 - the 16-58 report a/7)
   ~~`go test ./audit/` ratchets.~~
6. ~~`nix build .` and reinstall of the system binary.~~ done — (2026-12-03 - the 16-58 report a/9)
7. ~~Proof in a scratch clone of nix-email: old binary reformats the 22~~ done — (2026-12-03 - the 16-58 report a/10)
   ~~files (control), new binary leaves them byte-identical.~~
8. ~~nix-email `.buildflow.yml`: update the skip's rationale to the new fix~~ done — (2026-12-03 - the 16-58 report a/11)
   ~~shape and its drop condition.~~
9. ~~Evidence archive under `docs/probes/` (probe logs are still only in~~ done — routed 2026-12-03 to the TODO_LIST dprint-incident evidence archive row
   ~~`~/.cache/nix-email-session-20261203/` and `/tmp/dpx.lO1Rak`).~~
10. ~~The nix-email `AGENTS.md` lesson (blocked on the lane question, g/3).~~ done — (2026-12-03 - 16-58 a/12)
11. ~~CI confirmation: 5 unpushed commits, no run since `cacfcbb`.~~ done — (2026-12-03 - CI run 47183870003 SUCCESS)
12. ~~Scratch clean-up with `trash` (`/tmp/dpx.lO1Rak`, six `/tmp/ne-*.log`~~ done — routed 2026-12-03 to the TODO_LIST dprint-incident evidence archive row
    ~~files; the 81 stale derived configs under~~
    ~~`~/.cache/buildflow/dprint-config/` are harmless garbage after the~~
    ~~fix).~~

## d) TOTALLY FUCKED UP

1. **The regression itself** (BuildFlow, landed 2026-12-01, triggered by
   THIS session's own session-start hook): 22 frozen reports reformatted
   and auto-committed as `d24a356`. Restored, but the writer is only
   contained in nix-email; every other covered repo is still exposed.
2. **The 10:30 report's "verified upstream fix shape" was unsound.** I
   trusted a probe that did not match BuildFlow's real argv. Checked against
   it, negated CLI patterns cannot ride in the dynamic-flags hook and do
   nothing for `includes`. Found only because the context reset forced a
   from-source re-derivation.
3. **Priority inversion in the first half** (carried over): 75 minutes of
   autopsy before the 2-minute containment and restore.
4. **Three hook-blocked commands in the first half** (carried over):
   `rm -rf`, `ip route`, `git restore --worktree`.
5. **Sloppy probe harnesses in this continuation:** one batch had broken
   quoting (`\"` inside single quotes) and produced invalid JSON, which I
   first read as "dprint errors on bare directory names" (exit 11); three
   results (N4b, N4d, N6b) were wrong until re-run as B1 to B14. I also hit
   the documented `PIPESTATUS` trap a second time and bound a privileged
   port (9) before using 18099. About six wasted tool calls, no wrong
   conclusion survived.
6. **The 10:30 report was committed UNFORMATTED** (one line, `39e7acb`).
   It would have failed CI's "Enforce formatting" step had it been pushed
   before the fix.
7. **Context budget:** roughly 35 tool calls went into the probe matrices
   in this continuation, and both skills had to be re-loaded after the
   reset.

## e) WHAT WE SHOULD IMPROVE

1. **BuildFlow: a config rewrite needs a behavioral proof, not a unit
   test on the rewritten bytes.** The old test asserted that `excludes`
   were "carried unchanged" and so pinned the bug. Every lane that touches
   a tool's config should carry a real-tool differential test (repo config
   versus derived invocation, same files, same verdict).
2. **BuildFlow: never relocate a tool's config file.** Relative keys
   (`excludes`, `includes`, `lockfile`, plugin paths, exec cwd) resolve
   against the config FILE's directory. A command-line override keeps the
   config in place and deletes the whole hazard class.
3. **nix-email: make the archive freeze mechanical.** The corpus under
   `docs/status/archived/` and `docs/planning/archived/` is "frozen" by
   convention only. A committed sha256 manifest plus a cheap CI text gate
   would turn the next formatter escape into a red push within minutes
   instead of a silent commit.
4. **The session-start hook should not mutate the tree.** It runs
   `buildflow --fix --build-mode=full` BEFORE the session's baseline, so a
   session cannot tell its own edits from the hook's. A check-mode report
   (or a post-hook change list printed into the session) would fix that.
5. **Probe hygiene:** write a small throwaway script file per experiment
   instead of long bash one-liners with nested quoting, and assert the
   fixture is valid before reading results.
6. **Format a report in the same step as writing it** (the 10:30 report
   needed a second pass).

## f) Up to 50 next things (ranked; owner in brackets)

~~1. Implement the in-place `--plugins` override in BuildFlow, replacing~~ done (2026-12-03 - implemented + deployed, the 16-58 report a/4 + a/9)
   `dprint_offline_config.go` and its cache writer (this session).
~~2. Rewrite the unit tests: swap list, pass-through entries, `extends`~~ done (2026-12-03 - the 16-58 report a/5)
   bail-out, `lockfile` guard, explicit bundle wins, args returned under
   dry-run (this session).
~~3. Add the real-dprint regression test with its built-in relocated-config~~ done (2026-12-03 - the 16-58 report a/5)
   control; mutation-verify it per BuildFlow's rule (this session).
~~4. Remove the stale dry-run audit allowlist entry (this session).~~ done (2026-12-03 - the 16-58 report a/6)
~~5. Run the BuildFlow gate ladder on the change: package tests,~~ done (2026-12-03 - the 16-58 report a/7)
   golangci-lint, `go test ./audit/` (this session).
~~6. Update BuildFlow `AGENTS.md:161`, add gotcha 320 plus its topic-index~~ done (2026-12-03 - the 16-58 report a/8)
   rows, add the `CHANGELOG.md` entry, note `TODO_LIST.md` row DS2 (this
   session).
~~7. `nix build .` in BuildFlow, then reinstall the binary (needs g/1).~~ done (2026-12-03 - the 16-58 report a/9)
~~8. Prove it in a scratch clone of nix-email: old binary versus new binary~~ done (2026-12-03 - the 16-58 report a/10)
   on the real `dprint.json`, archive byte-identical after (this session).
~~9. Update the nix-email `.buildflow.yml` skip rationale: name the fix and~~ done (2026-12-03 - 16-58 a/11: rationale rewritten, step re-enabled)
   the drop condition (this session).
~~10. Archive the probe evidence under `docs/probes/2026-12-03-buildflow-dprint-offline-config/`~~ routed 2026-12-03 to the TODO_LIST dprint-incident evidence archive row
    (this session).
~~11. Write the nix-email `AGENTS.md` lesson: a session-start hook is part of~~ done (2026-12-03 - 16-58 a/12)
    the session; contain first; relocated dprint configs drop excludes
    (needs g/3).
~~12. Add the archive freeze gate of e/3: manifest plus CI text gate, and~~ routed 2026-12-03 to the TODO_LIST Archive-freeze mechanical guard row
    its row in `tests/check-expected.json` plus the README check list
    (two sites, AGENTS.md rule).
~~13. Push or wait for the daemon, then read the CI run on the 5 local~~ done (2026-12-03 - pushed; CI run 47183870003 SUCCESS)
    commits STEP BY STEP (`gh run view --log-failed`), never "the known
    one".
~~14. Re-run `47061316742` only if the stack shows the throttle flake alone~~ resolved 2026-12-03 - superseded: the real red was the flood subtest (20-32 a/1); the blind rerun is moot
    after the bind-e2e fix landed.
~~15. Add an addendum to the 10:30 report pointing at this one (one line).~~ done (2026-12-03 - the 16-58 a/12 addenda; both reports archived by this pass)
~~16. Ask BuildFlow's owner lane for a fleet exposure count: which repos'~~ routed 2026-12-03 to the TODO_LIST Fleet dprint-regression audit row
    `dprint.json` carry `excludes` AND remote plugin URLs (this session
    can grep `~/projects/*` in one command, needs g/2).
~~17. For each exposed repo, check `git log --since=2026-12-01` for commits~~ routed 2026-12-03 to the TODO_LIST Fleet dprint-regression audit row
    that touch excluded paths, and restore from the parent commit (needs
    g/2).
~~18. File or fix the hook's `--fix` at session start (e/4) in the~~ routed 2026-12-03 to ROADMAP open question 12
    crush-config repo (owner decision).
~~19. Trash the scratch: `/tmp/dpx.lO1Rak`, six `/tmp/ne-*.log` files.~~ routed 2026-12-03 to the TODO_LIST dprint-incident evidence archive row (trash rides with it)
~~20. Leave the 81 stale derived configs in place until the fixed binary is~~ resolved 2026-12-03 - the fixed binary is deployed (16-58 a/9); the cache purge is host-side housekeeping
    deployed, then trash `~/.cache/buildflow/dprint-config/`.
~~21. BuildFlow: decide whether the `dprint-remote-plugins` doctor check~~ resolved 2026-12-03 - `buildflow doctor` EXIT 0 on this repo 2026-12-03 (dprint-remote-plugins OK); the BuildFlow-side posture is their lane
    should mention the in-place override in its OK text (cosmetic).
~~22. BuildFlow: JSONC `dprint.jsonc` with comments is still unparsable by~~ resolved 2026-12-03 - BuildFlow repo lane, outside this repo's backlog
    the lane (falls back to the network); a comment stripper would close
    it (small, optional).
~~23. BuildFlow: document the unexplained dprint negation subtlety (a~~ resolved 2026-12-03 - BuildFlow repo lane, outside this repo's backlog
    negated exclude re-included a file in probes N1 and B7 but not behind
    an anchored directory glob in X1 and W4b) before anyone relies on it.
~~24. nix-email: keep the markdown plugin at 0.28.2 (pinned 2026-10-26, the~~ done (2026-12-03 - the pin stands; the offline story is the TODO_LIST markdown plugin offline story row)
    overflow-cell lesson) and note that the BuildFlow bundle serves only
    0.22.1, so markdown stays a remote plugin in this repo.
~~25. nix-email: confirm the 11-13 report's "8/8 green locally" once CI~~ done (2026-12-03 - CI run 47183870003 on `84e1cc6` SUCCESS)
    runs on the pushed head.
~~26. nix-email: watch for the cache throttle flake on the next run; remedy~~ routed 2026-12-03 to the TODO_LIST CI cache-throttle policy row
    is `gh run rerun --failed` after grepping the whole failed log.
~~27. Keep hands off the pin-advance session's lanes (README, CHANGELOG,~~ done (2026-12-03 - honored; those lanes landed and are archived)
    AGENTS, TODO_LIST, tests/modules) until it closes (g/3).
~~28. Keep hands off the BuildFlow workflows lane (five uncommitted~~ resolved 2026-12-03 - BuildFlow repo lane
    `.github/workflows/*.yml` files belong to another session).
~~29. Re-run `annotate.go check-rows` after any formatter pass over the~~ done (2026-12-03 docs-health pass - the ritual ran on both sides of the format pass)
    archived corpus (68 lines is the baseline).
~~30. next-queue: two external-human items in OTHER repos sit unclaimed~~ resolved 2026-12-03 - other repos' items, outside this repo's backlog
    (`emeet-pixyd#26`, `typespec-asyncapi#295`); claim only on the
    owner's word.
~~31. Run `nix fmt -- . --check` once more before yielding (the daemon~~ done (2026-12-03 docs-health pass)
    commits mid-session).
~~32. Re-read this report and the 11-13 report before the next edit; the~~ done (2026-12-03 docs-health pass - this pass re-read the corridor)
    corridor moved three times during this continuation.
~~33. After the fix lands: drop `dprint-format` from nix-email's~~ done (2026-12-03 - 16-58 a/11)
    `skip_steps` ONLY once every binary that runs against this repo carries
    the fix, then verify with a real `buildflow -s dprint-format --fix`
    on a clean tree.
~~34. Record the "relocated config" lesson in the BuildFlow `AGENTS.md`~~ resolved 2026-12-03 - BuildFlow repo lane (their AGENTS Critical Rules bullet, 16-58 a/8)
    Critical Rules (not only the gotcha register), so a future lane
    author reads it before writing a config derivation.

## g) Questions I can NOT answer myself

1. ~~**Deploy the fixed binary myself?** The fix only protects this machine~~ done — resolved 2026-12-03 - answered: deployed (16-58 a/9)
   ~~once `nix run .#reinstall` replaces the binary in your global nix~~
   ~~profile, which every repo's hooks and sessions use. May this session do~~
   ~~the reinstall once the BuildFlow gates are green, or should it stop at~~
   ~~the committed fix and leave the reinstall to you?~~
2. ~~**Fleet-wide exposure: audit and restore, or hand off?** Since~~ done — routed 2026-12-03 to the TODO_LIST Fleet dprint-regression audit row
   ~~2026-12-01 every `buildflow --fix` in any repo whose `dprint.json`~~
   ~~carries `excludes` plus remote plugin URLs reformats the excluded paths,~~
   ~~and the daemon commits it. I can grep `~/projects/*` and their git logs~~
   ~~for such commits in one pass. Is that this session's job, a separate~~
   ~~lane, or not wanted?~~
3. ~~**The docs lanes in nix-email.** The pin-advance session (PID 3819636,~~ done — resolved 2026-12-03 - the lanes landed and are archived by this pass
   ~~live since 2026-12-02 19:47) announced passes over README, AGENTS,~~
   ~~CHANGELOG and TODO_LIST and is still writing reports (newest 11:13).~~
   ~~Should this session keep handing lessons over by status report only, or~~
   ~~may it write `AGENTS.md` and `TODO_LIST.md` rows directly now?~~
