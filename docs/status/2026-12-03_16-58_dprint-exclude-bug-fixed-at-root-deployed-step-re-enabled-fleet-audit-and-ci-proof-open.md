# 2026-12-03 16:58 CET - Full session status + self-review: BuildFlow's dprint exclude bug fixed at the root and deployed; nix-email step re-enabled; fleet audit and CI proof open

Scope line - what this report covers: the dprint incident lane only (the
BuildFlow regression that reformatted 22 frozen reports, its containment,
restore, root-cause fix, deployment, and the nix-email side). The pin
advance, the vendor train, the flood limiter, and the README/CHANGELOG/TODO
passes belong to the other sessions and were not touched beyond what is
listed under d).

**Created:** 2026-12-03 16:58:42 CET (`date`) - Crush session (glm-5.4),
started 2026-12-03 06:36:44 CET. Supersedes the 11:55 report (which found
the fix DESIGN; this one reports it shipped).

State at authoring, all measured:

- nix-email: tree clean, `master` 6 commits ahead of `origin/master`, HEAD
  `6a162b1`. Newest CI run `47112189601` (on `0285046`) is `failure`; its
  failing assertion is the rate-limiter VM test
  (`grep -q HANGUP /tmp/flood2.log`), which is the flood-limiter session's
  lane. The archive is byte-identical to the commit before the reformat
  (`git diff d24a356^ HEAD --stat -- 'docs/status/archived'
  'docs/planning/archived'` is empty).
- BuildFlow: HEAD `6f8356a65`; tree carries the posthog session's
  uncommitted work (`telemetry/*`, three `go.mod`/`go.sum` pairs,
  `docs/GOTCHAS.md`) PLUS three of my files not yet committed
  (`tools/providers/dprint_offline_config.go` style-only follow-up,
  `vendorHash.nix`, my 16:45 handoff report). Profile binary:
  `buildflow --version` = `6f8356a6...-dirty`.

## a) FULLY DONE

1. Containment: `.buildflow.yml` skipped `dprint-format` (07:56, `cacfcbb`).
2. Restore: the 22 archived files back to pre-reformat bytes; re-verified
   empty diff against `d24a356^` at 16:58.
3. Root cause proven against source and real argv: BuildFlow's
   `dprintOfflineConfigArgs` handed dprint `--config <copy under
   ~/.cache/buildflow/dprint-config/>`; dprint resolves `excludes` against
   the config file's directory, so they were dead.
4. Fix implemented in BuildFlow (`tools/providers/dprint_offline_config.go`):
   the repository config runs IN PLACE, only the plugin list is overridden:
   `dprint --plugins <bundle files and pass-through entries> --config
   <repo dprint.json>`. No cache write; dry-run shows the real flags.
   Fallbacks (nil = repo config as is): no bundle, nothing covered,
   unreadable config, `extends`, enabled `lockfile` with an uncovered
   remote plugin.
5. Tests rewritten (`dprint_offline_config_test.go`): exact argv shape;
   table of eight fallback cases; dry-run shows real flags;
   `TestDprintPluginOverride_KeepsRepositoryExcludes` runs the REAL binary
   with a built-in control (a relocated copy must report the excluded
   file, the in-place override must not, and the override must still load
   the plugin: exit 20 on a non-excluded drifted file).
6. Dead code removed: `storeDprintOfflineConfig`, the cache subdir
   constant; its dry-run audit allowlist entry dropped.
7. Gates measured green in BuildFlow: `go test ./tools/providers/` (full
   package, 90 s), `go test ./audit/`, `buildflow -s "golangci-lint
   [tools]"` exit 0 with zero findings in my files, workspace erraudit 34/34.
8. BuildFlow docs: gotcha #320 (+ topic index), AGENTS Critical Rules
   bullet ("never relocate a tool's config file"), CHANGELOG session entry,
   DOMAIN_LANGUAGE "Offline plugin" corrected, TODO row DS2 corrected.
9. Deployment: `nix build` was red on HEAD (stale `vendorHash` after the
   07:56 dependency commits, not mine); refreshed with the flake's own
   updater `nix run .#update-vendor-hash`; built from a CLEAN HEAD worktree
   plus my two files (not the live tree, which held the posthog session's
   half-finished edits); installed with `nix run .#reinstall`; profile
   verified at `6f8356a6`.
10. Differential proof on a scratch clone of nix-email (skip removed): old
    binary reports "Found 22 not formatted files" (the archive); fixed
    binary passes with `git status` unchanged and still rewrites an
    injected non-excluded drift file (`drift-probe.json`).
11. nix-email step re-enabled: `dprint-format` back in the pipeline with a
    rewritten rationale (what happened, the fixed version, the containment
    recipe); `buildflow -s dprint-format --fix` on the real repo: passed,
    tree clean.
12. nix-email records: AGENTS.md gotcha bullet (archive freeze is
    convention-only; recovery recipe); addendum lines in the 10:30 and
    11:55 reports; the 11:55 report formatter-fixed (table alignment only).
13. BuildFlow handoff report written:
    `docs/status/2026-12-03_16-45_dprint-in-place-plugin-override-deployed-vendorhash-handoff.md`.
14. Cleanup: scratch clone, scratch state/cache dirs, probe dirs, the
    `go build` binary, and the git worktree trashed/removed.

## b) PARTIALLY DONE

1. BuildFlow working tree: my style follow-up, `vendorHash.nix`, and the
   handoff report are written but UNCOMMITTED (daemon lag; nothing to push
   by me). The daemon commits on its own schedule.
2. The `vendorHash` refresh matches HEAD's `go.mod`; the posthog session's
   uncommitted `go.mod` edits will invalidate it again.
3. The 10:30 and 11:55 reports are superseded by addenda, not rewritten;
   their bodies still describe the unsound "negated CLI patterns" shape and
   the "designed, not shipped" state.
4. CI proof of the nix-email re-enable: not observed. The run that would
   carry it has not been pushed (6 ahead).
5. BuildFlow CI on `1a18304` (contains my commits): Lint Gate and Build
   Gate are red. The logs are gone ("log not found"), so the cause is NOT
   triaged. Local equivalents pass (erraudit 34/34; `go build ./cmd/
   buildflow` and the full `nix build .` succeeded from a HEAD worktree).

## c) NOT STARTED

1. Fleet-wide audit: every repo with dprint `excludes` + remote plugin
   URLs that ran `buildflow --fix` between 2026-12-01 (the regression
   landed) and today's deploy may hold reformatted frozen files. None
   checked.
2. Purge of the 81 stale derived configs in
   `~/.cache/buildflow/dprint-config/` (harmless garbage now).
3. Evidence archive under nix-email `docs/probes/` (the scratch-clone
   transcripts live only in `/tmp/ne-scratch-*.log`, which are not
   durable).
4. nix-email CHANGELOG/FEATURES rows for the incident and the re-enable
   (CHANGELOG lane was handed to the pin-advance session).
5. A mechanical guard for the archive freeze (sha256 manifest + CI gate);
   today the freeze is convention-only.
6. nix-email TODO_LIST rows for the above (that file is mid-edit by the
   flood-limiter session; its lines 76-78 currently fail the pipe lint).
7. BuildFlow `nix run .#test` (full workspace gate) and
   `buildflow doctor --strict` after my change: not run (package tests,
   audit ratchets, tools lint, erraudit, and nix build were).
8. BuildFlow TODO row telling the posthog session to re-run
   `nix run .#update-vendor-hash`.

## d) TOTALLY FUCKED UP

1. Priority inversion at 06:36-07:56: about 75 minutes of autopsy before a
   two-minute containment; the archive stayed exposed the whole time.
2. Reported a "verified upstream fix shape" (negated CLI patterns) at 10:30
   that was unsound against BuildFlow's real argv. It never reached code,
   but it was in a committed report for 85 minutes.
3. Wrote the 10:30 report unformatted (one continuation-line indentation);
   the daemon committed it; fixed in `0dedfe8`.
4. Wrote the 11:55 report unformatted (table alignment); same class; fixed.
5. Test-file sloppiness in BuildFlow: I wrote the real-binary test file
   TWICE with an unfinished, non-compiling tail, then spent about seven
   debug cycles hunting a "nil" result whose cause was a `\"` inside a
   backquoted Go string in MY fixture. The daemon committed each
   intermediate, plus a `zz_dbg_test.go` (since deleted).
6. Harness quoting broke three probe results earlier in the session (each
   caught and re-run); `PIPESTATUS` used twice in a shell that lacks it.
7. Hook-blocked commands attempted three times (`rm -rf`, `ip route`,
   `git restore --worktree`, `curl`/`wget`) although the rule says
   `trash`/fetch tool.
8. About 35 tool calls on the dprint probe matrix where the in-place
   override could have been found in a handful.
9. Left nix-email `TODO_LIST.md` lint-red? No: that is the
   flood-limiter session's uncommitted edit; listed here only so nobody
   attributes it to this lane.

## e) WHAT WE SHOULD IMPROVE

1. Contain first, always: any unexpected mass reformat gets the skip (or
   equivalent) within minutes, then the autopsy.
2. Never validate a fix shape against a tool's CLI in isolation: read the
   exact argv the caller builds (flag position relative to the
   subcommand) BEFORE probing.
3. Config-affecting changes need a real-tool behavioral test with a
   control; a unit test on rewritten bytes can pin the bug it meant to
   prevent (now BuildFlow gotcha #320 and an AGENTS rule).
4. Write new Go test files complete in one `write`, compile immediately
   (`go vet`), and never leave a half file for the daemon to commit.
5. Format reports with `nix fmt -- <file>` BEFORE the daemon sees them
   (it commits within minutes); then run the four text gates.
6. The archive freeze should be mechanical (sha256 manifest over the two
   archived dirs + a CI text gate), not convention.
7. BuildFlow should carry an end-to-end guard of its own: a provider test
   that runs a dprint lane against a fixture repo with `excludes` (the
   real-binary test now covers the args path; a lane-level test would
   cover the plumbing above it).
8. Session-start hooks that run `--fix` fleet-wide are a blast-radius
   amplifier; a fix-mode hook should run detect-only or require a green
   previous run.
9. Fleet repos should be able to ask "did the old dprint path touch me?"
   mechanically (a BuildFlow doctor check or a one-line git query), rather
   than per-repo archaeology.

## f) NEXT THINGS (ranked)

1. Fleet audit: for each `~/projects/*` with `dprint.json` + `excludes`,
   `git log --since=2026-12-01 --format='%h %ad %s' -- <excluded dirs>`
   and compare against the pre-reformat commit; restore where mangled.
2. Push nix-email's 6 commits (daemon push or owner) and confirm CI green
   on a run that contains the re-enabled `dprint-format` and the archive
   byte-identity.
3. Triage BuildFlow CI `47120603407` / `47120603366` (logs missing):
   re-run the failed jobs, read the step names, confirm whether my commits
   or the posthog mid-state caused them.
4. BuildFlow: commit my three uncommitted files (daemon) and verify
   `git status` shows only the posthog session's work afterwards.
5. Posthog migration lands: re-run `nix run .#update-vendor-hash`; add the
   TODO row now.
6. Run `nix run .#test` (BuildFlow workspace gate) and `buildflow doctor
   --strict` once the tree is quiescent.
7. Archive the scratch-clone transcripts under nix-email
   `docs/probes/2026-12-03-buildflow-dprint-offline-config/` before
   `/tmp` is cleaned.
8. Trash `~/.cache/buildflow/dprint-config/` (81 stale derived configs).
9. nix-email CHANGELOG entry: incident, containment, re-enable, fixed
   BuildFlow version (coordinate with the CHANGELOG lane owner).
10. nix-email FEATURES/TODO: "archive freeze is mechanical" task.
11. Implement the archive manifest gate (script + check + README list
    entry + `tests/check-expected.json`; two-site rule).
12. Fix `TODO_LIST.md:76-78` pipe overflow once the flood-limiter session
    is done (not this lane).
13. Confirm the flood-limiter VM test (`grep -q HANGUP`) is that session's
    known red; do not touch.
14. BuildFlow: lane-level regression test (fixture repo with excludes run
    through the dprint provider end to end).
15. BuildFlow: decide whether the "lockfile + uncovered remote" fallback is
    the right posture or whether dprint should be trusted there (probe
    what `--plugins` does to a `dprint.lock`).
16. BuildFlow: JSONC configs with comments still fall back to the network
    path (Go `json.Unmarshal` parity with the old code); evaluate a
    comment-stripping read so they get the override too.
17. BuildFlow: delete the historical 2026-12-01 status report's design
    description? No: leave history, the CHANGELOG has the correction.
18. BuildFlow: AGENTS.md size (nix-email's doctor warns at >220 lines;
    check whether BuildFlow's own gate tolerates the one bullet I added).
19. nix-email AGENTS.md is 452 lines against a 220 doctor max (pre-
    existing warn, surfaced by my run): a docs-health split is overdue.
20. Re-verify after the next BuildFlow release tag that `nix run .#vm`,
    the flake `nix fmt` wrapper, and CI's "Enforce formatting" step still
    agree with `buildflow -s dprint-format` on this repo (three dprint
    entry points, one truth).
21. Check that no OTHER BuildFlow formatter path relocates a config the
    same way (prettier `--config`, oxfmt, ruff, shfmt: grep for a derived
    config file passed by path).
22. Record the "contain first" rule where the next session reads it first
    (nix-email CONTRIBUTING or the resume ritual in AGENTS).
23. Owner: decide whether session-start `buildflow --fix` hooks should
    become detect-only fleet-wide.
24. Owner: decide whether BuildFlow should refuse to run a formatter
    `--fix` when its FileContract would touch files outside the repo's
    declared excludes (defense in depth for #6 above).
25. Add the date-stamped probe facts (dprint 0.64.3 exit codes 10/11/12/
    20, `--plugins` is single-occurrence multi-value) to the BuildFlow
    gotcha register as a reference entry or fold into #320.
26. Verify the installed binary survives the posthog session's own
    `nix run .#reinstall` (it will overwrite mine; confirm it carries the
    fix because their tree is a superset of mine).
27. Run `buildflow doctor` on nix-email after the re-enable to confirm the
    `dprint-remote-plugins` check is OK (markdown 0.28.2 is remote-only in
    nix-email: pass-through, needs dprint's cache or network).
28. nix-email: decide the markdown plugin version story (bundle pins
    0.22.1, repo pins 0.28.2) so the markdown plugin also becomes offline.
29. BuildFlow bundle: consider adding markdown 0.28.2 to
    `nix/dprint-plugins.nix` (see 27/28).
30. Re-run the full nix-email gate (`nix flake check`, redirect not pipe)
    only after the flood-limiter lane lands; today it is red for their
    assertion.
31. Owner question follow-up: if fleet audit (1) finds victims, write a
    per-repo restore note in each repo's status dir.
32. Make the scratch-clone differential a reusable script in BuildFlow
    (`scripts/` or a test fixture): old argv vs new argv on a fixture with
    excludes.
33. Keep `/tmp/ne-*.log`, `/tmp/bf-*.log` until the evidence archive (7)
    is done, then trash them.
34. Update the 11:55 report's "next things" list status or archive it per
    the archive policy once this report is harvested.

## g) QUESTIONS I CAN NOT ANSWER MYSELF

1. May I run the fleet-wide audit (f/1) across all `~/projects/*` repos,
   including restoring mangled files in repos other sessions may be
   working in, or should that be a separate, owner-announced pass?
2. Is the session-start `buildflow --fix --build-mode=full` hook supposed
   to stay in fix mode fleet-wide (f/23), given it applied a formatter
   regression to frozen evidence within minutes of landing?
3. Should BuildFlow's install be considered "mine to update" in future
   sessions when a fix is proven (I did it this time after the "keep
   going" instruction), or does every profile reinstall need explicit
   approval?
