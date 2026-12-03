# 2026-12-03 15:50 CET - Full session status + self-review: CI read on the pushed tree (one real red: the flood-limiter refill flake, second observation), the bind-e2e fix is CI-proven, README + AGENTS refreshed, the rest of the docs pass is open

Scope line - what this report covers: the continuation of the
pin-advance / all-latest-train session after the 11-13 report, from the
11:55 baseline to 15:50 CET. It reports only this session's own tool
outputs (values quoted as observed) and the GitHub CI log. The BuildFlow
/ dprint lane (`.buildflow.yml`, the archived corridor) belongs to the
session behind the 10-30 and 11-55 reports and was not touched.

**Created:** 2026-12-03 15:50:23 CET (`date`) - Crush session
(glm-5.4), continuing the 06-51 / 10-35 / 11-13 report chain.

State at report time, all measured: `git status --short` clean; HEAD
`0285046` (14:02:09); `git rev-list --left-right --count
origin/master...HEAD` = `0 0` (everything is on origin; the push was not
made by this session). Newest CI run `47112189601` on `0285046` =
failure (details in b).

## a) FULLY DONE

1. **Baseline re-run three times** (11:55, 13:25, 15:35): tree state,
   push state, same-day reports (five at 15:35), crush processes with
   this repo as cwd (three: 06:36:44, 06:37:05, 2026-12-02 19:47:32),
   gate processes. Finding: the pushes today (05:39, 06:36, 07:16,
   08:50, and one after 14:02) all show as `update by push` in the
   origin reflog, so they came from sessions, not from a daemon schedule.
2. **pbx-artmann consumer contract is GREEN against this tree** (12:21
   to 12:22, `--override-input nix-email /home/lars/projects/nix-email
   --no-write-lock-file`): `nix-email-contract` (built, EXIT 0),
   `nix-email-contract-flip`, `-cut`, `-retire` (EXIT 0 each). Their
   `flake.lock` md5 is identical before and after
   (`eb3c600cf538f52e0532eed770615882`) and their tree stayed clean.
   Correction to the 11-13 report: their lock already floats nix-email
   at `cacfcbb` (today 07:56), not `c1e6c06`.
3. **SystemNix consumer contract is RED - and not only against this
   tree.** With the override: EXIT 1, `attribute 'authUsername' missing`
   (13:22 to 13:31). At SystemNix's OWN lock, no override, no lock
   write: EXIT 1, same error (13:31:47). Their lock pins nix-email
   `d24a356` (06:38 today) and `git merge-base --is-ancestor cc5b520
   d24a356` is true: the relay `auth` change (`cc5b520`, 2026-12-02
   21:16) is inside their lock. So their gate is red NOW. This
   supersedes the 11-13 report's claim that their gate is "green today
   only because their lock still pins cd0673f". Their working tree
   carried foreign uncommitted edits
   (`flake/parts/checks/selftests.nix`, `modules/nixos/services/sops.nix`,
   `platforms/nixos/system/backup.nix`) and a `nix flake check
   --no-build --all-systems` process older than 16 minutes, so their
   own session is active. Not edited (their repo).
4. **Version facts re-measured by `nix eval` (12:56 to 13:04)**, now the
   basis of every doc claim:

   | Where                   | Fact                                                                                                                                                                                                                                                                                           |
   | ----------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
   | pin `c555305`           | `stalwart_1` 1.2.0, `stalwart_0_16` 0.16.27, `stalwart-cli` 2.0.1, `stalwart-migrate` 1.0.9, parsedmarc 11.0.4, mailsuite 2.3.7, python3 3.14.10, imapclient 4.3.0, `stalwart-vandelay` 1.0.15, imapsync 2.314, bulwark 1.14.2, `pkgs.stalwart` 0.15.5, `lib.version` `27.05.20261201.c555305` |
   | flake packages          | `stalwart_1` 1.2.2, `parsedmarc` 11.3.0, `stalwart-migrate` 1.0.9 (re-export of the pin's, `flake-modules/stalwart-1-package.nix`); outputs `deliverability-probe`, `parsedmarc`, `stalwart-migrate`, `stalwart_1`; 20 checks on x86_64; one NixOS configuration (`demo`)                      |
   | wrapper defaults (demo) | `services.stalwart.package` 1.2.2, `.webui` 2.1.2, `.spam-filter` 3.0.5, `services.dmarc-monitor.package` 11.3.0; the provision unit runs the `stalwart-provision-apply` script                                                                                                                |
   | upstream (GitHub API)   | nixpkgs PR #552103 OPEN, PR #574920 OPEN (13:14)                                                                                                                                                                                                                                               |

5. **Upstream upgrade facts read from the 1.2.2 source in the store**
   (`/nix/store/lnhqks7gqyfh0r53fbxkp9kqxjbym01g-source/CHANGELOG.md`),
   not from a summary: 1.2.2 (2026-11-30) says "update the spam filter
   rules to version 3.0.5 or later by running a `SpamFilterMaintenance`
   task with `maintenanceType` set to `updateRules`" and "SMTP relay
   routes configured with `authUsername` and `authSecret` must have
   their credentials re-entered in the new `auth` setting"; 1.2.0
   (2026-11-23) adds default-role permissions (`sysMailRule*`,
   `sysBlockedSender*`, `sysSafeSender*`, `sysCalendarSettings*`,
   admin `sysExchangeGet`/`sysExchangeUpdate`) with the one-shot
   `STALWART_UPDATE_ROLE_PERMISSIONS=true` restart, and "Upgrade the
   WebUI to version 2.1.1". Repo check: nothing under `modules/`,
   `tests/`, `flake-modules/`, README or `docs/*.md` mentions role
   permissions or `SpamFilterMaintenance`; the vendored module offers
   `environmentFile` and `credentials` but no generic `environment`
   option. So a migrated store has two undocumented, unhandled upgrade
   steps (listed in f).
6. **README.md refreshed** (26 edits, each asserted to match exactly
   once, by `~/cache/nix-email-logs/2026-12-03/readme-edit.py`, 13:32;
   dprint pass 13:35; daemon commits `ab6b3fa` 13:33:58 and `5a68791`
   13:36:17):
   - Status block: the stale "VM battery re-run is in flight" sentence
     is replaced by the measured 8/8 result; a dated "Verified
     2026-12-03" paragraph was added and the 2026-11-02 paragraph kept,
     re-anchored to the `fe132422` tree.
   - Present-tense version claims corrected to the current train: demo
     default line, architecture node, pin sentence (`c555305`, NixOS
     27.05 pre-release), the `stalwart-e2e` / `-v1` / `migrate-1x`
     descriptions, the relay paragraph, the dmarc-monitor intro, PIN
     DISCIPLINE, `stalwart-vandelay` 1.0.15, the runbook's Stalwart
     version surface, the Bulwark paragraph.
   - Ledger "Stalwart 1.x": vendored train rewritten (`stalwart_1`,
     CLI and migrate from the pin), dialect-rename and rehearsal
     entries carry both green dates (2026-11-06 and 2026-12-03), two NEW
     bullets: the >= 1.2.2 relay `auth` object (with the consumer
     fallout) and the stalwart-cli 2.0.1 sentence-case output.
   - Ledger "parsedmarc / mailsuite": 11.3.0 + 2.3.7, history line,
     pin fact 11.0.4, and the "Do NOT drop that patch" bullet corrected
     with the correction reason (11.3.0 carries no postPatch).
   - Spacing finding fixed (delivery-tracking paragraph, the
     "readable in the journal" line).
   - Verified afterwards: `check-readme-versions.py` green
     (1.2.2 / 11.3.0); pipe, list and anchor lints green; every cited
     `docs/probes/` path exists (7 of 7); of the 14 fully-qualified
     option paths the README cites, 13 exist in the demo options tree
     and the 14th (`services.stalwart.provision.singletons.DnsResolver`)
     is an example key, not an option.
7. **AGENTS.md refreshed** (6 edits, `agents-edit.py`, 14:01; daemon
   commit `0285046` 14:02:09): pin paragraph (second advance
   `fe132422` -> `c555305`, SystemNix lock state, contract red and the
   hand-off), PR #552103 still OPEN, the ALL-LATEST VENDOR TRAIN
   paragraph rewritten WITHOUT version numbers (split-brain rule kept)
   plus the eval commands and a new CONSUMER-CONTRACT RULE, the false
   "flake8 E501" rule deleted, four new Working rules (the
   `.config/metadata.yaml` dprint exclude, the `config.assertions`
   raw-list trap, the CLI-prose assertion trap, the daemon
   commits-but-does-not-push caveat). `nix fmt` + pipe, list and anchor
   lints green. The hermetic `text-gates` check was not built locally;
   CI run `47112189601` ran on exactly this tree and every check except
   the one VM test in b) passed.
8. **CI run `47112189601` read in full** (log saved as
   `~/cache/nix-email-logs/ci-47112189601-failed.log`, 4.87 MB, every
   error line filtered for non-infra classes):
   - The `stalwart-bind-e2e` fix (`7dd8387`) is CI-PROVEN: the run
     prints `✓ Upserted Certificate (1 object)` and the case-insensitive
     grep passes; 7 of 7 subtests finish between 84 s and 105 s.
   - Exactly one derivation failed: `vm-test-run-stalwart-e2e.drv`.
   - The infra flake class is present again (13:07:46Z: `HTTP error
     418`, `Twirp ... ResourceExhausted: rate limit exceeded`,
     `substituter 'http://127.0.0.1:37515' is disabled`, then "no
     substituter that can build it"), non-fatal this time.
9. **CLI 2.0.1 syntax claim verified** (13:58): the green rehearsal
   `tests/stalwart-migrate-1x-e2e.nix:313-321` runs exactly
   `stalwart-cli --url ... query Tracer` and `printf ids | ... delete
   Tracer --stdin` against the pin's CLI 2.0.1, and `stalwart-cli
   --help` on this host lists `query` and `delete` under the 2.0.1
   banner. (The README still says "not re-verified", see d) 5.)

## b) PARTIALLY DONE

1. ~~**Master is red on origin, for a new reason.** Subtest "wrapper~~ done — (2026-12-03 - root-caused + fixed + CI green: 20-32 a/1, run 47183870003)
   ~~rate limiter trips at runtime (M14 evidence)" of `stalwart-e2e`:~~
   ~~`grep -q HANGUP /tmp/flood2.log` failed (exit 1) at test clock~~
   ~~411.97 s. The capture-first dump (built into the test since~~
   ~~2026-10-19) shows: 3 banners + 7 hangups (the burst counts are~~
   ~~exact), the loop itself took 0.06 s, then `sleep 2`, and the fresh~~
   ~~connection got a `220` banner within 0.02 s. Metrics:~~
   ~~`stalwart_smtp_connection_start_total 12`,~~
   ~~`stalwart_smtp_rate_limit_exceeded_total 7`. The flood node's~~
   ~~journal holds systemd lines and the recovery-admin warning only.~~
   ~~This is the "single-observation refill flake" the test comment~~
   ~~describes: second observation, first on CI, first WITH the dump.~~
   ~~Nothing changed in the repo for it yet.~~
2. ~~**A CI-log reading trap found, not documented yet:** the log~~ done — (2026-12-03 - documented in AGENTS.md + docs/probes/2026-12-03/, 20-32 a/1 + a/6)
   ~~interleaves two runs under the SAME prefix `vm-test-run-stalwart-e2e>`~~
   ~~(test clocks 365 s and 409 s, overlapping wall clock). In this run~~
   ~~one of them passed the subtest in 2.29 s and the other failed it.~~
   ~~`stalwart-e2e` and `stalwart-e2e-v1` run the same test file, so the~~
   ~~build-log name is evidently shared; "which run failed" is readable~~
   ~~only from the clock, never from the prefix.~~
3. ~~**Local gate on the final tree:** only the nix-free lints were run~~ done — (2026-12-03 - 20-32 a/3)
   ~~this session (README, AGENTS). `buildflow --max-time 30m` and a local~~
   ~~full `nix flake check` were not run; CI on the identical tree stands~~
   ~~in for 19 of 20 checks.~~

## c) NOT STARTED (carried from the 11-13 report, unchanged)

1. ~~`CHANGELOG.md` `[Unreleased]` for everything since `v0.5.0`.~~ done — (2026-12-03 - 16-33 a/7)
2. ~~`docs/DOMAIN_LANGUAGE.md` (stale spots located: line 22 "0.16 mail~~ done — (2026-12-03 - 16-33 a/6)
   ~~stack", line 36 `fe132422`, line 39 the `stalwart_0_16` eval hint,~~
   ~~lines 110 to 112 the MtaRoute wording).~~
3. ~~`TODO_LIST.md`: the `(repo: SystemNix)` hand-off row, the audit of~~ done — (2026-12-03 - 16-33 a/8 + header notes)
   ~~the claimed LANDED / STALE rows, the harvest of the 06-51, 10-35,~~
   ~~11-13 and 11-55 reports.~~
4. ~~Living docs: `CONTRIBUTING.md` (line 90 "three VM tests", line 179~~ done — (2026-12-03 - 20-32 a/6)
   ~~the `--self-test` claim), `SECURITY.md` line 57, `FEATURES.md`~~
   ~~lines 28, 29, 79, `ROADMAP.md` lines 92, 141, 198, 342 to 345,~~
   ~~`docs/TELEMETRY.md` and `docs/MONITORING.md` version lines.~~
5. ~~parsedmarc 11.3.0 IP-DB cache: the host-side reproduction under the~~ done — (2026-12-03 - 20-32 a/2)
   ~~unit's environment (the read-only subagent failed before its first~~
   ~~tool call). Still source-read only, never reproduced.~~
6. ~~Flood-limiter refill flake: analysis of the saved dump, a decision~~ done — (2026-12-03 - 20-32 a/1)
   ~~on the test, possibly an upstream issue.~~
7. ~~The two README corrections listed in d) 5.~~ done — (2026-12-03 - the sibling pass + 20-32 a/6)
8. ~~Cache clean-up and transcript archive under `docs/probes/`.~~ done — (2026-12-03 - docs/probes/2026-12-03/ + the trash verified)
9. ~~Demo VM smoke on 1.2.2, aarch64 build proof,~~ done — (2026-12-03 - docs/probes/2026-12-03-demo-smoke-1.2.2/ + 20-32 a/4)
   ~~`scripts/export-catalog.py` refresh + selftest,~~
   ~~`scripts/check-deprecated-aliases.py` re-measure at `c555305`.~~

## d) TOTALLY FUCKED UP (owned)

1. **92 minutes of silence** (14:02 to 15:34): the session was
   interrupted right after the AGENTS commit, and the execute
   instruction had to be sent again.
2. **Both subagents produced nothing.** The IP-DB investigation failed
   on its first call ("Usage limit reached for 5 hour. Your limit will
   reset at 2026-12-03 22:23:16"), the living-docs writer was
   interrupted after 12 tool calls (all reads, zero edits, verified by
   the clean tree). I had delegated two whole lanes to the cheap model
   without a fallback, so both lanes lost the time.
3. **I suspected a duplicate instance of this conversation and was
   wrong.** The README line shift and the "foreign" README commit
   (`ab6b3fa`) were my own daemon-committed edits (my script
   `readme-edit.py` is dated 13:32, the commit 13:33:58); the
   `systemnix-contract-1322.log` is also mine. I spent attention and a
   baseline round on a ghost. The push after 14:02 is the only event
   without an author.
4. **A wrong first theory on the CI red, caught before it was
   written down:** I derived a "70 s loop exhausts the 1 m window"
   explanation from the 10 s read timeout, then the transcript showed
   the loop took 0.06 s. Lesson in e) 2.
5. **Two statements I pushed on origin in `5a68791` are now known to
   be wrong, and I did not fix them when I learned it:**
   - README ledger, relay `auth` bullet: SystemNix's gate "is green only
     while its lock stays on the old nix-email rev". Wrong since 13:31:
     their lock is on `d24a356`, which contains the change; their gate
     is red at their own lock.
   - README ledger, tracer bullet: the CLI 2.0.1 `query` / `delete
     --stdin` syntax is "not re-verified". Verified at 13:58 (a) 9).
   - The "Verified 2026-12-03" paragraph also says the option-name
     sweep was not re-done; it was (13 of 13 option paths, a) 6).
6. **The README verified paragraph names `pkgs.stalwart` "still the
   0.15.5 line (PR #552103 OPEN)" and "NixOS 27.05 pre-release" from
   `lib.version`**, both measured, but I did not re-run the hermetic
   `text-gates` build after the README and AGENTS edits; CI on the same
   tree is the only proof.
7. **Leftovers outside the repo grew instead of shrinking:** the
   snapshot directory `~/cache/nix-email-snap-2026-12-03` (5.2 MB), the
   dead `host-parse-all.sh`, two log directories, and now two scratch
   scripts (`readme-edit.py`, `agents-edit.py`) plus `readme-verify/`
   under `~/cache/nix-email-logs/2026-12-03/`.
8. **Master is red on origin for the fifth run in a row today**
   (`47036841687`, `47043834224`, `47048852253`, `47061316742`,
   `47112189601`; the last success is still `46858371395` from
   2026-12-02), and the newest red has a real non-infra cause that I
   only read 80 minutes after the run ended (14:16 CET).

## e) WHAT WE SHOULD IMPROVE (method)

1. **A cheap-model subagent gets a one-call probe first.** Dispatch a
   one-line canary; on a usage-limit error fall back to doing the lane
   in the main session immediately. Never park two lanes on an
   unverified provider.
2. **Read the timestamps before the theory.** For any VM red: print the
   start and end clock of the failing command FIRST, then reason. The
   70 s theory would have died on the first `awk`.
3. **Name the run in the CI log by clock, not by prefix.** Two checks
   share `vm-test-run-stalwart-e2e>`; a triage note (CONTRIBUTING
   "Text gates" or the CI section) must say so, or the next reader
   attributes a pass to the failed run.
4. **A fact learned at time T gets its doc fix at time T.** Two README
   statements were falsified at 13:31 and 13:58 and are still on
   origin. The rule already exists ("record a finding the minute it is
   proven") and I broke it twice.
5. **Before suspecting a duplicate instance, check the artifact
   timestamps against my own actions.** One `ls -la` of the evidence
   directory settles it.
6. **Report CI state at every baseline.** `gh run list --limit 3` is
   one second; the red at 14:16 CET went unread for 80 minutes.
7. **Hand-off rows first.** The SystemNix break was proven at 07:56
   (override) and at 13:31 (own lock) and still has no TODO_LIST row.
   The row costs one minute; their gate is red now.

## f) Next (ranked, bounded)

~~1. Fix the three README statements from d) 5 (SystemNix own-lock red,~~ done (2026-12-03 - the sibling pass + 20-32 a/6)
   CLI syntax verified, option sweep re-done); re-run
   `check-readme-versions.py` + the three md lints.
~~2. TODO_LIST `(repo: SystemNix)` row with the exact patch: in~~ done (2026-12-03 - the TODO_LIST (repo: SystemNix) row)
   `tests/test-nix-email.nix:164-182`, branch on
   `lib.versionAtLeast relayCfg.services.stalwart.package.version
   "1.2.2"`: new arm asserts `relay.auth."@type" == "Basic"`,
   `relay.auth.username == "resend"`,
   `relay.auth.secret."@type" == "File"`, `relay.auth.secret.filePath == "/run/credentials/stalwart.service/mail-server-relay"`; old arm
   keeps `authUsername` / `authSecret`. Forward-compatible with their
   current lock because the branch reads the package version.
~~3. Flood-limiter flake: root-cause from the saved dump (bucket~~ done (2026-12-03 - 20-32 a/1)
   semantics of `MtaInboundThrottle` 3/1m in the 1.2.2 source), then
   decide the test shape with the owner (g) 3).
~~4. Rerun CI for the infra part only AFTER 3 is decided; a blind rerun~~ done (2026-12-03 - CI run 47183870003 on `84e1cc6` SUCCESS)
   proves nothing about the flake.
~~5. Document the shared CI-log prefix in CONTRIBUTING's CI triage~~ done (2026-12-03 - 20-32 a/6 new CI-log reading rule)
   section.
~~6. `buildflow --max-time 30m` (report mode, no `--fix`) and a local~~ done (2026-12-03 - 20-32 a/3)
   full `nix flake check` on the final tree, sequential, logs
   redirected.
~~7. `CHANGELOG.md` `[Unreleased]`: pin advance `c555305`, vendor train~~ done (2026-12-03 - 16-33 a/7)
   to 1.2.2 / webui 2.1.2 / spam-filter 3.0.5 / parsedmarc 11.3.0,
   retired `stalwart_1_0` + `stalwart-cli-1_0` + migrate vendor copy,
   relay `auth` dialect, CLI floor assertion, warnAlias fix, eval
   truth fix, metadata.yaml dprint exclude, bind-e2e assertion fix,
   README / AGENTS refresh, the flood flake (open).
~~8. `docs/DOMAIN_LANGUAGE.md`: pin rev, "0.16 mail stack" wording,~~ done (2026-12-03 - 16-33 a/6)
   eval hint, MtaRoute `auth` wording; add "Consumer contract" and
   "Vendor train".
~~9. Migrated-store upgrade steps for the 1.2.x line (role permissions~~ routed 2026-12-03 to the TODO_LIST 1.2.x post-upgrade steps row
   via the one-shot env var, spam-filter rules via a
   `SpamFilterMaintenance` task): decide whether the wrapper provisions
   them or documents them; today neither exists. Owner decision, and
   it rides pbx-artmann's open 1.x migration row.
~~10. TODO_LIST audit: verify the claimed LANDED rows (pbx host-wiring~~ done (2026-12-03 - 16-33 a/8)
    stub, EventCatalog pipeline, the DONE row) and STALE rows against
    code and the consumer repos before touching them.
~~11. Harvest the 06-51, 10-35, 11-13 and 11-55 reports into TODO_LIST.~~ done (2026-12-03 docs-health pass)
~~12. Living-docs findings (c) 4), each checked against the tree first.~~ done (2026-12-03 - 20-32 a/6)
~~13. IP-DB cache reproduction in the main session: run the deployed~~ done (2026-12-03 - 20-32 a/2)
    parsedmarc 11.3.0 under `env -i` with the deployed python env and
    log the chosen cache dir + any warning; fix (`CacheDirectory` +
    `XDG_CACHE_HOME`, eval pin, VM assertion) only if reproduced.
~~14. Archive the flood dump and the bind-e2e fix transcript (trimmed)~~ done (2026-12-03 - docs/probes/2026-12-03/)
    under `docs/probes/2026-12-03/`.
~~15. Trash `~/cache/nix-email-snap-2026-12-03` and the dead~~ done (verified 2026-12-03 - both gone; the log-dir merge is host-side housekeeping)
    `host-parse-all.sh`; merge the two log directories.
~~16. Demo VM smoke on 1.2.2 (`scripts/demo-console.sh` +~~ done (2026-12-03 - docs/probes/2026-12-03-demo-smoke-1.2.2/)
    `scripts/demo-smoke.py`); re-check `docs/INBOXCLEAN.md` only if it
    shows changes.
~~17. aarch64 proof for `packages.aarch64-linux.stalwart_1` (eval the~~ done (2026-12-03 - 20-32 a/4)
    output path, query cache.nixos.org; build only if absent).
~~18. `scripts/export-catalog.py`: version refresh, selftest, re-export.~~ done (2026-12-03 - 20-32 a/6)
~~19. `scripts/check-deprecated-aliases.py`: re-measure the warnAlias~~ routed 2026-12-03 to the TODO_LIST deprecated-alias-lint hardening backlog row
    count at `c555305`.
~~20. `docs/TELEMETRY.md` and `docs/MONITORING.md`: version-line refresh~~ done (2026-12-03 - 20-32 a/6 dated version notes; the series diff is the TODO_LIST residue row)
    only (series names stay).
~~21. CardDAV contacts probe re-run on 1.2.2 (baseline 17/18).~~ done (2026-12-03 - docs/probes/2026-12-03-demo-smoke-1.2.2/: 17/18)
~~22. Release decision `v0.6.0` (owner).~~ routed 2026-12-03 to ROADMAP open question 11
~~23. Owner-parked decisions unchanged (C39, C42, C44, C54, C18, C19,~~ routed 2026-12-03 to the TODO_LIST ratification-sitting row
    C22, history purge, ratification).
~~24. Bulwark row re-check (PR #574920 still OPEN, pin's bulwark 1.14.2).~~ routed 2026-12-03 to the TODO_LIST Webmail release-train watch (Bulwark) row
~~25. Upstream nixpkgs PR #552103: the migration-assertion gating patch~~ routed 2026-12-03 to the TODO_LIST Upstream PR #552103 migration-assertion patch row
    (owner review).
~~26. pbx-artmann: tell them the 1.x rehearsal target is 1.2.2 and that~~ routed 2026-12-03 to the TODO_LIST 1.2.x post-upgrade steps row (pbx-artmann hand-off)
    CLI 2.0 output changed (their row, their repo).

## g) Questions for the owner (cannot be self-answered)

1. ~~**Pushing:** may this session `git push` master itself when a~~ done — resolved 2026-12-03 - answered by events: pushed the same day, CI green
   ~~red-fix commit waits (today the bind-e2e fix sat unpushed from~~
   ~~10:52 to about 14:03 and the push was someone else's), or must CI~~
   ~~always wait for another session's push?~~
2. ~~**SystemNix:** their gate is red at their own lock right now~~ done — routed 2026-12-03 to the TODO_LIST (repo: SystemNix) row
   ~~(`authUsername` missing). May I apply the 9-line version-aware~~
   ~~mirror in their `tests/test-nix-email.nix` myself (their session~~
   ~~is active in other files), or do they own it?~~
3. ~~**The flood-limiter subtest:** the final still-gated probe hit the~~ done — (2026-12-03 - 20-32 a/1: the clock-window root cause answers it; the park fix landed)
   ~~refill race a second time. Should the test stay a hard failure~~
   ~~until the race is root-caused upstream, or may it assert the~~
   ~~contract differently (for example on~~
   ~~`stalwart_smtp_rate_limit_exceeded_total` plus one retried probe)?~~

---

Evidence paths: `~/cache/nix-email-logs/ci-47112189601-failed.log`
(CI run on `0285046`); `~/cache/nix-email-logs/2026-12-03/`
(`pbx-contract-summary.txt`, `pbx-nix-email-contract*.log`,
`systemnix-contract-1322.log`,
`systemnix-contract-at-own-lock.log`, `systemnix-lock-before.md5`,
`readme-edit.py`, `readme-verify/`, `fmt-readme.log`,
`agents-edit.py`). Key code: `tests/stalwart-e2e.nix:1038-1088` (the
flood subtest and its capture-first protocol),
`tests/stalwart-migrate-1x-e2e.nix:313-321` (CLI 2.0.1 spellings),
`tests/stalwart-bind-e2e.nix:255-264` (the fixed grep),
`modules/mail-server.nix:856-863` and `1449-1468` (`relayAuthObject`),
SystemNix `tests/test-nix-email.nix:164-182` (the red assertion).
