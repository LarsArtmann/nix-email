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

1. ~~BuildFlow working tree: my style follow-up, `vendorHash.nix`, and the~~ done — BuildFlow repo lane, their daemon commits (2026-12-03)
   ~~handoff report are written but UNCOMMITTED (daemon lag; nothing to push~~
   ~~by me). The daemon commits on its own schedule.~~
2. ~~The `vendorHash` refresh matches HEAD's `go.mod`; the posthog session's~~ done — BuildFlow repo lane, outside this repo (2026-12-03)
   ~~uncommitted `go.mod` edits will invalidate it again.~~
3. ~~The 10:30 and 11:55 reports are superseded by addenda, not rewritten;~~ done — (2026-12-03 docs-health pass - both reports carry inline annotations and are archived)
   ~~their bodies still describe the unsound "negated CLI patterns" shape and~~
   ~~the "designed, not shipped" state.~~
4. ~~CI proof of the nix-email re-enable: not observed. The run that would~~ done — 2026-12-03 - CI run 47183870003 on `84e1cc6` SUCCESS carries the re-enable
   ~~carry it has not been pushed (6 ahead).~~
5. ~~BuildFlow CI on `1a18304` (contains my commits): Lint Gate and Build~~ done — routed to the TODO_LIST "BuildFlow upstream follow-ups (their repo)" row (2026-12-03)
   ~~Gate are red. The logs are gone ("log not found"), so the cause is NOT~~
   ~~triaged. Local equivalents pass (erraudit 34/34; `go build ./cmd/~~
   ~~buildflow` and the full `nix build .` succeeded from a HEAD worktree).~~

## c) NOT STARTED

1. ~~Fleet-wide audit: every repo with dprint `excludes` + remote plugin~~ done — routed to the TODO_LIST "Fleet dprint-regression audit" row (2026-12-03)
   ~~URLs that ran `buildflow --fix` between 2026-12-01 (the regression~~
   ~~landed) and today's deploy may hold reformatted frozen files. None~~
   ~~checked.~~
2. ~~Purge of the 81 stale derived configs in~~ done — host-side cache hygiene, outside the repo backlog (2026-12-03)
   ~~`~/.cache/buildflow/dprint-config/` (harmless garbage now).~~
3. ~~Evidence archive under nix-email `docs/probes/` (the scratch-clone~~ done — routed to the TODO_LIST "dprint-incident evidence archive" row (2026-12-03)
   ~~transcripts live only in `/tmp/ne-scratch-*.log`, which are not~~
   ~~durable).~~
4. ~~nix-email CHANGELOG/FEATURES rows for the incident and the re-enable~~ done — routed to the TODO_LIST "CHANGELOG entry for the 2026-12-03 dprint incident" row (2026-12-03)
   ~~(CHANGELOG lane was handed to the pin-advance session).~~
5. ~~A mechanical guard for the archive freeze (sha256 manifest + CI gate);~~ done — routed to the TODO_LIST "Archive-freeze mechanical guard" row (2026-12-03)
   ~~today the freeze is convention-only.~~
6. ~~nix-email TODO_LIST rows for the above (that file is mid-edit by the~~ done — executed by the 2026-12-03 docs-health pass (the rows exist now)
   ~~flood-limiter session; its lines 76-78 currently fail the pipe lint).~~
7. ~~BuildFlow `nix run .#test` (full workspace gate) and~~ done — BuildFlow repo lane, outside this repo (2026-12-03)
   ~~`buildflow doctor --strict` after my change: not run (package tests,~~
   ~~audit ratchets, tools lint, erraudit, and nix build were).~~
8. ~~BuildFlow TODO row telling the posthog session to re-run~~ done — BuildFlow repo lane, outside this repo (2026-12-03)
   ~~`nix run .#update-vendor-hash`.~~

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

~~1. Fleet audit: for each `~/projects/*` with `dprint.json` + `excludes`,~~ routed 2026-12-03 to the TODO_LIST "Fleet dprint-regression audit" row (owner go-ahead)
   `git log --since=2026-12-01 --format='%h %ad %s' -- <excluded dirs>`
   and compare against the pre-reformat commit; restore where mangled.
~~2. Push nix-email's 6 commits (daemon push or owner) and confirm CI green~~ done (2026-12-03 - master pushed and CI green, run 47183870003 on `84e1cc6`)
   on a run that contains the re-enabled `dprint-format` and the archive
   byte-identity.
~~3. Triage BuildFlow CI `47120603407` / `47120603366` (logs missing):~~ routed 2026-12-03 to the TODO_LIST "BuildFlow upstream follow-ups (their repo)" row (triage the Build/Lint Gate reds)
   re-run the failed jobs, read the step names, confirm whether my commits
   or the posthog mid-state caused them.
~~4. BuildFlow: commit my three uncommitted files (daemon) and verify~~ resolved 2026-12-03 - BuildFlow repo lane, their daemon commits; outside this repo's backlog
   `git status` shows only the posthog session's work afterwards.
~~5. Posthog migration lands: re-run `nix run .#update-vendor-hash`; add the~~ resolved 2026-12-03 - BuildFlow repo lane (their vendor-hash + TODO row), outside this repo's backlog
   TODO row now.
~~6. Run `nix run .#test` (BuildFlow workspace gate) and `buildflow doctor~~ resolved 2026-12-03 - BuildFlow repo lane, outside this repo's backlog
   --strict` once the tree is quiescent.
~~7. Archive the scratch-clone transcripts under nix-email~~ routed 2026-12-03 to the TODO_LIST "dprint-incident evidence archive" row
   `docs/probes/2026-12-03-buildflow-dprint-offline-config/` before
   `/tmp` is cleaned.
~~8. Trash `~/.cache/buildflow/dprint-config/` (81 stale derived configs).~~ resolved 2026-12-03 - host-side cache hygiene, outside the repo backlog
~~9. nix-email CHANGELOG entry: incident, containment, re-enable, fixed~~ routed 2026-12-03 to the TODO_LIST "CHANGELOG entry for the 2026-12-03 dprint incident" row
   BuildFlow version (coordinate with the CHANGELOG lane owner).
~~10. nix-email FEATURES/TODO: "archive freeze is mechanical" task.~~ routed 2026-12-03 to the TODO_LIST "Archive-freeze mechanical guard" row
~~11. Implement the archive manifest gate (script + check + README list~~ routed 2026-12-03 to the TODO_LIST "Archive-freeze mechanical guard" row
    entry + `tests/check-expected.json`; two-site rule).
~~12. Fix `TODO_LIST.md:76-78` pipe overflow once the flood-limiter session~~ done (2026-12-03 18:1x - the 20-32 report a/6: three offending rows rebuilt, lint EXIT 0)
    is done (not this lane).
~~13. Confirm the flood-limiter VM test (`grep -q HANGUP`) is that session's~~ done (2026-12-03 - root-caused: clock-aligned rate window, fixed in tests/stalwart-e2e.nix, CI green)
    known red; do not touch.
~~14. BuildFlow: lane-level regression test (fixture repo with excludes run~~ resolved 2026-12-03 - BuildFlow repo lane, outside this repo's backlog
    through the dprint provider end to end).
~~15. BuildFlow: decide whether the "lockfile + uncovered remote" fallback is~~ resolved 2026-12-03 - BuildFlow repo lane, outside this repo's backlog
    the right posture or whether dprint should be trusted there (probe
    what `--plugins` does to a `dprint.lock`).
~~16. BuildFlow: JSONC configs with comments still fall back to the network~~ resolved 2026-12-03 - BuildFlow repo lane, outside this repo's backlog
    path (Go `json.Unmarshal` parity with the old code); evaluate a
    comment-stripping read so they get the override too.
~~17. BuildFlow: delete the historical 2026-12-01 status report's design~~ resolved 2026-12-03 - decided-against in the item itself: leave history, the CHANGELOG carries the correction
    description? No: leave history, the CHANGELOG has the correction.
~~18. BuildFlow: AGENTS.md size (nix-email's doctor warns at >220 lines;~~ resolved 2026-12-03 - BuildFlow repo lane, outside this repo's backlog
    check whether BuildFlow's own gate tolerates the one bullet I added).
~~19. nix-email AGENTS.md is 452 lines against a 220 doctor max (pre-~~ routed 2026-12-03 to the TODO_LIST "AGENTS.md size trim" row
    existing warn, surfaced by my run): a docs-health split is overdue.
~~20. Re-verify after the next BuildFlow release tag that `nix run .#vm`,~~ routed 2026-12-03 to the TODO_LIST "dprint entry-point parity re-verify" row
    the flake `nix fmt` wrapper, and CI's "Enforce formatting" step still
    agree with `buildflow -s dprint-format` on this repo (three dprint
    entry points, one truth).
~~21. Check that no OTHER BuildFlow formatter path relocates a config the~~ resolved 2026-12-03 - BuildFlow repo lane, outside this repo's backlog
    same way (prettier `--config`, oxfmt, ruff, shfmt: grep for a derived
    config file passed by path).
~~22. Record the "contain first" rule where the next session reads it first~~ routed 2026-12-03 to the TODO_LIST "CONTRIBUTING additions" row
    (nix-email CONTRIBUTING or the resume ritual in AGENTS).
~~23. Owner: decide whether session-start `buildflow --fix` hooks should~~ routed 2026-12-03 to ROADMAP open question 12
    become detect-only fleet-wide.
~~24. Owner: decide whether BuildFlow should refuse to run a formatter~~ routed 2026-12-03 to ROADMAP open question 12
    `--fix` when its FileContract would touch files outside the repo's
    declared excludes (defense in depth for #6 above).
~~25. Add the date-stamped probe facts (dprint 0.64.3 exit codes 10/11/12/~~ resolved 2026-12-03 - BuildFlow repo lane (gotcha #320 exists), outside this repo's backlog
    20, `--plugins` is single-occurrence multi-value) to the BuildFlow
    gotcha register as a reference entry or fold into #320.
~~26. Verify the installed binary survives the posthog session's own~~ resolved 2026-12-03 - BuildFlow host-side lane, outside this repo's backlog
    `nix run .#reinstall` (it will overwrite mine; confirm it carries the
    fix because their tree is a superset of mine).
~~27. Run `buildflow doctor` on nix-email after the re-enable to confirm the~~ done (2026-12-03 - `buildflow doctor` EXIT 0 on this repo; the dprint-remote-plugins check reads OK, all 4 remote plugins served locally)
    `dprint-remote-plugins` check is OK (markdown 0.28.2 is remote-only in
    nix-email: pass-through, needs dprint's cache or network).
~~28. nix-email: decide the markdown plugin version story (bundle pins~~ routed 2026-12-03 to the TODO_LIST "markdown plugin offline story" row
    0.22.1, repo pins 0.28.2) so the markdown plugin also becomes offline.
~~29. BuildFlow bundle: consider adding markdown 0.28.2 to~~ resolved 2026-12-03 - BuildFlow repo lane, outside this repo's backlog
    `nix/dprint-plugins.nix` (see 27/28).
~~30. Re-run the full nix-email gate (`nix flake check`, redirect not pipe)~~ done (2026-12-03 - the 20-32 report a/3: full local gate GREEN)
    only after the flood-limiter lane lands; today it is red for their
    assertion.
~~31. Owner question follow-up: if fleet audit (1) finds victims, write a~~ routed 2026-12-03 to the TODO_LIST "Fleet dprint-regression audit" row (rides with it)
    per-repo restore note in each repo's status dir.
~~32. Make the scratch-clone differential a reusable script in BuildFlow~~ resolved 2026-12-03 - BuildFlow repo lane, outside this repo's backlog
    (`scripts/` or a test fixture): old argv vs new argv on a fixture with
    excludes.
~~33. Keep `/tmp/ne-*.log`, `/tmp/bf-*.log` until the evidence archive (7)~~ routed 2026-12-03 to the TODO_LIST "dprint-incident evidence archive" row (trash rides with it)
    is done, then trash them.
~~34. Update the 11:55 report's "next things" list status or archive it per~~ done (2026-12-03 docs-health pass - the 11:55 report is annotated and archived)
    the archive policy once this report is harvested.

## g) QUESTIONS I CAN NOT ANSWER MYSELF

1. ~~May I run the fleet-wide audit (f/1) across all `~/projects/*` repos,~~ done — routed to the TODO_LIST "Fleet dprint-regression audit" row (owner go-ahead preserved there, 2026-12-03)
   ~~including restoring mangled files in repos other sessions may be~~
   ~~working in, or should that be a separate, owner-announced pass?~~
2. ~~Is the session-start `buildflow --fix --build-mode=full` hook supposed~~ done — routed to ROADMAP open question 12 (2026-12-03)
   ~~to stay in fix mode fleet-wide (f/23), given it applied a formatter~~
   ~~regression to frozen evidence within minutes of landing?~~
3. ~~Should BuildFlow's install be considered "mine to update" in future~~ done — routed to ROADMAP open question 12 (2026-12-03)
   ~~sessions when a fix is proven (I did it this time after the "keep~~
   ~~going" instruction), or does every profile reinstall need explicit~~
   ~~approval?~~
