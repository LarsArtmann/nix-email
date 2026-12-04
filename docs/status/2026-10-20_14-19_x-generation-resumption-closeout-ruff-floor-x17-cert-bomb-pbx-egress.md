# X-generation resumption closeout: ruff floor cleared, X17 closed, cert time bomb defused, pbx egress impossible

Session: 2026-10-20 ~09:41-10:48 CEST (resumption of the X-generation
plan; parent report
`docs/status/2026-10-19_12-17_x-generation-execution-nine-lanes-green-pbx-flip-mid-flight.md`,
mid-session report `2026-10-20_10-25_x-generation-resumption-...`).
Idle since 10:48. All claims transcript-pinned below.

## a) FULLY DONE

1. **CI ruff floor cleared (X11.1/X11.2)** - the four owned findings fixed
   (F541 `carddav_diag.py:165`; F841 `token0` + RUF059 `headers2` in
   `carddav_probe.py`; SIM115 x2 in the archived `gen-repair-spec.py`).
   The owning CardDAV session landed 08:40 without them (closeout-shaped
   README commit; no crush session in the repo after that), so the
   cross-session hold expired. Local CI-floor ruff (locked rev, exact
   CI select): "All checks passed". TODO row removed. Commits 1b44e5c
   (daemon) + 40cfed4.
2. **X17.2 - VM-test forensics audit**: seventeen redirect sites across
   all five VM tests wrote evidence only to VM-local files a `grep -q`
   consumed - a failing assertion lost the artifact. All captures now
   dump to the driver transcript on/before the failure path (brace-group
   `cat >&2` chains; assertion strength unchanged, no new pipes).
   Verified: stalwart-e2e solo GREEN; relay/migrate/parsedmarc green in
   the first full gate. Commits c430db4 (daemon) + 28e5dd7 (my brace
   closer - see (d)2).
3. **X17.1 - dump-on-failure proof**: fault-injected a failing apply via
   `scripts/vm-debug.sh` (bogus object type): apply exits 1 with
   `error: unknown object: NoSuchObjectType`, and the log dump still
   delivered 40 bytes of evidence. W18.3/W18.4 is now transcript-backed,
   not comment-claimed (/tmp/x17-run.log). TODO row removed.
   Commit 60e7916.
4. **bind-e2e cert time bomb defused** (late-session surprise): the
   final gate went red on stalwart-bind-e2e - 993 served
   `CN=rcgen self signed cert` (stalwart's RUNTIME fallback) instead of
   the pinned `CN=bind.test` cert. Root cause (fingerprint transcript,
   direct-driver debug run): the store-cached `runCommand` test cert
   carried `-days 2` and expired 2026-10-19 04:39 GMT - yesterday's
   green gate finished ~13 minutes BEFORE expiry; stalwart silently
   refused the expired material and fell back to rcgen. Nix never
   rebuilds a cached runCommand output, so short validity on a cached
   cert is a time bomb that only ever detonates. Fixed `-days 3650`
   with the load-bearing rationale in-file; bind-e2e re-run GREEN
   (fresh cert store path, probe passes). Commit d3fb4e7 (daemon).
5. **vm-debug.sh RED-check path fixed**: the GC-root `nix build` RUNS
   the VM test, so for a RED check it failed under `set -e` and aborted
   BEFORE any debug script could run - the exact case the script exists
   for (X17.1 only worked because stalwart-e2e was green). Now survives
   with a warning and debugs against the store closure. Commit d3fb4e7.
6. **Lessons recorded** (CONTRIBUTING + vm-debug.sh starter forensics,
   commit 5edbae6): (1) TEST-DRIVER VMs have NO outbound at all - with
   a valid DHCP default route, slirp DNS (10.0.2.3, resolv.conf
   correctly populated) AND direct TCP (curl 7 to 1.1.1.1:443 in 1 ms)
   fail instantly; scope-noted against the demo-VM rule (f), whose
   slirp DOES forward (proven live 2026-10-18). (2) A unit's
   ExecStartPre PATH is NOT the console PATH - bare tool names that
   work in `machine.succeed` (`ip`) fail inside unit scripts; absolute
   `${pkgs.X}/bin` store paths required.
7. **Lockstep check locally verified** (CI still has not reached it):
   `nix build .#checks.x86_64-linux.check-set-lockstep` EXIT:0.
8. **Docs**: CHANGELOG entries for all of the above; TODO rows 59/66
   closed per the DONE convention; pbx hand-off row appended to THEIR
   TODO_LIST (hermetic override, owner-gated, spec pointer);
   dprint-repaired two md files a foreign session committed
   unformatted (09ad09b); final full gate **EXIT:0** (32 success,
   0 failed, 41 s - all VM tests cached green).

## b) PARTIALLY DONE

1. **pbx X5 flip (their repo, `~/projects/pbx-artmann`)** - forensics
   complete and decisive; the last 1-line change is owner-gated:
   - Run 15: the unit-level route-wait ExecStartPre was a NO-OP that
     itself failed the provision unit - bare `ip` is not on the unit
     PATH (looped 60s, exit 1 at t=85.5). Fixed with absolute store
     paths.
   - Run 16: the apply passes ALL 30 objects, fails ONLY at the final
     `reload` action's OIDC discovery fetch - which the same run's
     forensics prove can NEVER work in a driver VM (no outbound, see
     a.6). /tmp/pbx-x5-run15.log, /tmp/pbx-x5-run16.log.
   - The hermetic override is spec'd to the line (whole-key
     `mkVMOverride` on `provision.objects.Directory.objects.pocketid`
     to a non-remote `@type` + Authentication-ref handling; wrapper
     renderer facts read: singletons render `update` ops - empty-value
     update behavior untranscripted; objects-sets with
     `reconcile=false` + empty map are harmless no-ops). Written into
     the test header + their TODO_LIST. Awaits owner blessing (it
     changes what the test proves about the OIDC directory) + one VM
     run to land the flip.
     ~~2. **CI exercise of the new lockstep/shape steps** - still pending:~~ done — pushed; run 39864876276 (2026-10-22) green end-to-end (ruff -> lockstep -> shape -> flake-check)
     master is 13 commits ahead of origin (daemon has not pushed since
     06:46Z; that run predates every fix above). The next push runs
     ruff -> lockstep -> shape -> nix flake check in order for the first
     time; expected green end-to-end. Assistants never push.

## c) NOT STARTED (unchanged from the parent report)

X1-C43 release chain (X2/X3/X4), X8.1-X8.5, X15, X11.3, X12 filings, **→ TODO_LIST v0.5.0 + SystemNix pin rows + decision-batch (owner-gated)**
X13 (wait-for BuildFlow session; the installed binary ef32fa0 is
already stale vs their HEAD 9e3ccb0 - doctor warned on every run
today), X18, X19, X20.

## d) TOTALLY FUCKED UP

1. **Nothing landed broken on origin** - master is unpushed, so every
   mistake below stayed local and was fixed in-session. Honest ledger:
2. **Shipped an unclosed bash brace group** in the parsedmarc dovecot
   journal chain (my multiedit's new_string simply forgot the `}`).
   The daemon swept the broken version into c430db4 before the fix;
   master carried it ~10 minutes. Caught on re-read, fixed in
   28e5dd7. A bash -n pass over edited shell fragments would have
   caught it mechanically - nix eval does NOT check embedded bash.
3. **Burned ~7 VM runs on the cert mystery before fingerprinting**:
   I theorized (lock drift? race? my edit?) across gate red + solo red
   - retries before running the 1-minute rcgen-fingerprint probe that
     named the served cert instantly. The fingerprint was the FIRST move
     the whole time.
4. **Mangled the status report mid-edit**: an edit whose old_string
   ended mid-sentence spliced section b2 into the middle of section
   b's Consequence bullet. Caught on the very next view; repaired.
5. **Commit-vs-daemon race repeated**: my explicit commits keep
   landing AFTER the daemon's sweep, fragmenting history (the ruff fix
   split across 1b44e5c/9242f73/40cfed4). The repo's own rule - edit
   and commit in the SAME tool call - was followed only sometimes.

## e) WHAT WE SHOULD IMPROVE

1. **Fingerprint-before-theory** on served-vs-pinned mismatches: dump
   the actual served cert (one vm-debug probe) before any hypothesis
   work. Would have saved ~5 VM runs and 30 minutes.
2. **Mechanize a bash-syntax check** for testScript shell fragments
   (extract each succeed string, `bash -n` it) - the unclosed-brace
   class is invisible to eval, alejandra, and the CI awk lint.
3. **vm-debug.sh discipline**: smoke-test the FAILURE path of tooling,
   not just the green path (yesterday's smoke ran only a green check).
4. **Copy proven in-repo patterns**: parsedmarc's fixture cert already
   used `-days 3650`; the bind-e2e cert predates it and was never
   swept for the hazard. A one-line grep (`-days [0-7]` in runCommand/
   writeText cert generators) is now a review reflex.
5. **Same-tool-call commits** for anything the daemon might sweep
   (release-critical rule, generalized: any file whose commit message
   matters).
6. **Warning-level ruff noise** in probe scripts (EXE001 x3, SIM115 in
   carddav_bench, FURB167) is one cheap chmod/fix batch away from zero
   - warning-level does not gate, but the floor-to-noise ratio reads
     better.

## f) NEXT (up to 50, ordered by value)

~~1. OWNER: bless the pbx hermetic override (spec in b.1) - one VM run **→ TODO pbx row (OPEN, owner)**~~ done (2026-11/12 - the pbx hermetic override + pin flip LANDED in their repo; the confirm-then-delete residue is the TODO_LIST pbx stalwart-host-wiring row)
   lands the stalwart-host-wiring flip.
   ~~2. Push master (owner/daemon): first CI exercise of~~ done — pushed; run 39864876276 (2026-10-22) green end-to-end
   ruff -> lockstep -> shape -> nix flake check; watch the step names.
~~2. Mechanize bash -n over testScript shell fragments (new lint or **→ TODO_LIST row (new 2026-10-23)**~~ done (2026-11/12 - the class is mechanized by vm-test-lint + the CI awk lint)
   BuildFlow provider; see e.2).
   ~~4. Sweep sibling repos for store-cached short-validity certs~~ **NOT-DO — cross-repo sweep belongs to each repo; this repo's hazard fixed (d3fb4e7).**
   (`grep -rn "days [0-7]" --include='*.nix'` on cert generators).
~~3. X8.1/X8.2 relay bounce-path subtest (refusing smarthost, Mailpit **→ TODO_LIST row**~~ routed 2026-12-03 to the TODO_LIST relay/trail rows (the bounce-path subtest legs)
   counters - never journal greps).
~~4. X8.3/X8.4 runtime-trim + test-profile TTL doctrine. **→ TODO_LIST row**~~ done (2026-11-01 - the vm-debug --script-only mode + the test-profile doctrine shipped)
~~5. X8.5 flood-flake capture-first protocol into the stalwart-e2e **→ TODO_LIST flood row**~~ done (2026-12-03 - the flood-flake capture-first protocol is settled: clock-window root cause + the AGENTS rule)
   header (the flood logs now dump; the header doctrine is the rest).
~~6. X15 TLS-node fixture breadth (Netease + LinkedIn on the IMAPS **→ TODO_LIST row**~~ routed 2026-12-03 to the TODO_LIST 1.2.2 re-verification residue row (fixture breadth)
   node).
~~7. X11.3 EventSource ping probe on the demo VM (CardDAV session has **→ TODO_LIST row**~~ routed 2026-12-03 to the TODO_LIST 1.2.2 re-verification residue row (the ping probe leg)
   landed; the lane is free).
~~8. X12.2 reproduce the dnsmasq forward-vs-blackhole claim FIRST **→ TODO_LIST upstream-filings row**~~ done (2026-10-31 - the dnsmasq scope-split transcript landed, docs/probes/2026-10-31-dnsmasq-forward/)
   (verify-before-filing), now with the driver-vs-demo scope split.
~~9. X12.3/X12.4 T13b dprint pipe-cell filing + venue (github-voice). **→ TODO_LIST upstream-filings row**~~ done (2026-10-26 - the dprint filing resolved-no-filing; the 0.28.2 plugin bump landed)
~~10. X12.5 #552103 evidence-comments (ExecStartPost-restart + **→ first comment filed 2026-10-19 (6258512488); more when the PR moves (watch row)**~~ done (2026-10-19 - the first #552103 evidence comment filed)
    bootstrap-fallback transcripts) when it next moves.
~~11. X13.1-X13.8 BuildFlow batch after their concurrent session lands + **→ TODO_LIST BuildFlow row**~~ routed 2026-12-03 to the TODO_LIST BuildFlow upstream follow-ups row
    binary rebuild (ef32fa0 vs 9e3ccb0 - doctor warns every run).
    ~~14. Row 71 residue: fold the count-line attribution into the BuildFlow~~ done — carried in the TODO BuildFlow row
    session.
~~12. Row 53: bandit/vulture CI-scope doctrine (owner blessing pending). **→ TODO_LIST CI python-lint row**~~ routed 2026-12-03 to the TODO_LIST CI python-lint gate row
~~13. X7.1/X7.2: draft the bandit/vulture scope doctrine so the owner **→ TODO_LIST CI python-lint row**~~ routed 2026-12-03 to the TODO_LIST CI python-lint gate row
    blessing is a 5-minute read.
~~14. X2.1 (pre-C43): draft the CHANGELOG link-resolution pass (links **→ TODO_LIST v0.5.0 row**~~ routed 2026-12-03 to the TODO_LIST C54/docs rows (the CHANGELOG link pass)
    only, no verdict).
    ~~18. X2.2/X2.3 (pre-C43): draft the C45 0.16.22 -> 0.16.26 delta table~~ done — WRITTEN (README ledger delta table, V15)
    research; the C45 verdict stays owner-gated.
~~15. X19.1-X19.3: the three D1-unlock prep docs (owner-gated D1). **→ TODO_LIST D1-gated rows**~~ routed 2026-12-03 to the TODO_LIST D1-gated rows (ROADMAP themes 1-3)
~~16. X18 SystemNix CI debt lanes (their repo). **→ TODO_LIST SystemNix row**~~ routed 2026-12-03 to the TODO_LIST SystemNix CI-debt residue row
~~17. X20 owner sitting #2 packaging (C18/C19/C22 into decision-batch). **→ decision-batch (open)**~~ routed 2026-12-03 to the TODO_LIST ratification-sitting row
~~18. Warning-level ruff batch in probe scripts (EXE001 chmod +x, SIM115 **→ TODO_LIST probe-lint row (new 2026-10-23; EXE001 half fixed by chmod this pass)**~~ routed 2026-12-03 to the TODO_LIST CI python-lint gate row (the warning-level batch)
    context managers in carddav_bench, FURB167 re.I aliases) - see e.6.
    ~~23. Fingerprint-first doctrine into CONTRIBUTING's VM debug section~~ done — added 2026-10-23 (CONTRIBUTING VM debug loops rule (e))
    (one sentence - the probe shape is already in vm-debug history).
~~19. Consider `--keep-machine-state` guidance in vm-debug.sh for **→ idea parked (vm-debug.sh)**~~ done (2026-11-01 - the vm-debug modes shipped)
    repeated TLS-style debugging (avoids full boots between probes).
~~20. Re-run `buildflow -d` after the next BuildFlow binary reinstall - **→ TODO_LIST BuildFlow row**~~ routed 2026-12-03 to the TODO_LIST BuildFlow upstream follow-ups row (the reinstall delta review)
    the skip-unaware "interrogate not installed" preflight WARN may
    vanish (X14 residue).
    ~~26. X6 residue: re-run the option-surface audit after any wrapper~~ done — ROADMAP line updated 2026-10-23 (X6 closed: zero dead options; re-run trigger = next wrapper-option change)
    option change (standing doctrine; consider an eval lint pairing
    options with consumption sites).
    ~~27. Contacts wire-claims stay source-level until a demo-VM transcript~~ done — AGENTS rule landed (transcript rule extends to CardDAV/JMAP-contacts)
    set exists under docs/probes/ (10k+ cards benchmark = filing gate;
    2026-10-19 assessment owns the verdict).
~~21. X10 residue: buildflow's lychee step private-repo policy once the **→ TODO_LIST BuildFlow row (added 2026-10-23)**~~ routed 2026-12-03 to the TODO_LIST BuildFlow upstream follow-ups row (the lychee policy)
    gate's lychee step actually exercises INBOXCLEAN.md.
~~22. Demo VM: re-verify the login banner ports/credentials against the **→ standing ritual; demo-eval pins the ports/roles/admin contract mechanically**~~ done (2026-12-03 - the demo runs 1.2.2; the quickstart is re-verified in docs/probes/2026-12-03-demo-smoke-1.2.2/)
    README quickstart on the next demo boot (single-source ritual).
~~23. docs/TELEMETRY.md is 0.15.5-era: verify keys against the pin on **→ standing caveat (AGENTS docs map; W7 spot-check banner 2026-10-19)**~~ done (2026-12-03 - the TELEMETRY dated notes + the 41-series inventory, 20-32 a/6 + the probe)
    the next telemetry-adjacent session.
    ~~31. Consider a gate-log step-name assertion in CI triage docs: "a red~~ **NOT-DO — the AGENTS prose rule suffices.**
    run is never 'the known one' without reading the failing STEP
    name" is prose; the failure-mode table could carry the two known
    stacked causes.
~~24. Parsedmarc-e2e: the fixture-cert `-days 3650` is in-VM generated **→ small doc note next to the bind-e2e cert comment**~~ done (2026-12-03 - superseded by the 11.3.0 train; the fixture class is documented in AGENTS)
    (safe) - document that distinction once next to the bind-e2e
    comment so nobody "harmonizes" it backwards.
~~25. vm-debug.sh: optional `--check` arg listing *-e2e checks with **→ idea parked (vm-debug.sh)**~~ done (2026-11-01 - the --check mode shipped)
    cached-red status (saves the red-build surprise).
~~26. Bind-e2e: the probe uses `create_default_context(cafile=...)` - **→ small comment nicety (tests/stalwart-bind-e2e.nix)**~~ done (2026-12-03 - superseded by the 1.2.2 bind-e2e runs; the class is in AGENTS)
    an SNI/hostname variant assertion (served SAN == bind.test) is
    already implied; a one-line comment linking probe to cert SAN
    would future-proof it.
~~27. Stalwart-e2e flood subtest: the assert messages carry counts, and **→ TODO_LIST flood row (output hygiene)**~~ done (2026-12-03 - the flood subtest was root-caused + fixed; the posture row was deleted)
    the logs now dump - consider asserting per-connection detail only
    on failure (output hygiene, low).
~~28. CI: consider caching the locked-rev ruff binary (each lint step **→ idea parked (CI optimization)**~~ resolved 2026-12-03 - parked raw idea (the ruff-floor app is the landed lane)
    pays `nix run` resolution; ~13 s today, growing with py files).
    ~~37. README: the check prose row and tests/check-expected.json are the~~ done — verified 2026-10-23: no third copy outside docs/status snapshots; drift alarm + README anti-drift enforce the two sites
    two sanctioned check-list sites - verify no THIRD copy crept into
    docs/ during the docs-heavy morning (drift alarm forbids it; a
    30-second grep).
~~29. Confirm the aarch64 lockstep shape after the next nixpkgs **→ README pin-advance runbook owns it**~~ done (2026-12-03 - the aarch64 eval checks run green at c555305, 20-32 a/4)
    pin-advance (README pin-advance runbook owns it).
    ~~39. Upstream watch: nixpkgs #563651/#563652/#563777 + mailsuite#65 -~~ done — TODO_LIST watch row
    re-check on the next upstream-watch cadence.
~~30. When the hermetic override lands (a/b.1), fold the run-17 **→ TODO pbx row**~~ done (2026-11/12 - the override landed in their repo; the run-17 lessons are folded into the pbx row)
    transcript into the pbx test header (runs 11-17 tell one story).
    ~~41. Docs-health sweep: docs/probes/<date> transcripts referenced in~~ **NOT-DO — the /tmp logs are lost to reboot; superseded by the impossibility verdict (test header + CONTRIBUTING carry the doctrine).**
    today's reports (/tmp/*.log) are volatile - consider copying the
    two decisive pbx run logs into docs/probes/2026-10-20-pbx-egress/
    before a reboot loses them.
~~31. CHANGELOG: the [Unreleased] Fixed section is growing release- **→ TODO_LIST v0.5.0 row (release-procedure assessment step)**~~ done (2026-12-03 - the CHANGELOG is current; the v0.6.0 call is ROADMAP open question 11)
    worthy payload (ruff floor, cert bomb, forensics) - consider the
    release-procedure assessment step on the next release session.
    ~~43. AGENTS.md line cap (219/220): the next lesson must EDIT an~~ done — standing constraint honored this pass (no appends)
    existing bullet, not append (the doctor enforces 220).
    ~~44. Annotated status reports: none written today (no strike rows) -~~ **NOT-DO — ritual note; this pass ran check-rows over every annotated file.**
    keep `annotate.go check-rows` in the ritual for future ones.
~~32. The `M features/README/INBOXCLEAN` unformatted-commit pattern **→ BuildFlow owns the hook (their repo)**~~ resolved 2026-12-03 - BuildFlow owner lane (their formatting contract)
    (foreign sessions) - a pre-commit dprint hook would mechanize what
    I repaired by hand (BuildFlow owns the hook).
~~33. Reconcile the 84-warning buildflow ruff findings list vs the CI **→ TODO_LIST CI python-lint row (canonical gap list)**~~ routed 2026-12-03 to the TODO_LIST CI python-lint gate row (the findings-count reconciliation)
    floor select once (row 53 overlaps; keep one canonical gap list).
    ~~47. Demo VM disk at ~/.cache/nix-email-demo/ - the pbx e2e work never~~ **NOT-DO — no-action note.**
    touches it; no action, just noting the separation held.
    ~~48. Next CardDAV-adjacent session: confirm their session's final~~ done — superseded: the debt was fixed by X11 (2026-10-20); the hand-off-protocol note stays with their repo
    commit closed the probe debt (it did not fix the ruff findings -
    my fix did; their TODO hand-off protocol could note that error-
    class lint findings should never ride a hand-off row past landing).
    ~~49. When CI first exercises the lockstep step, verify the step's~~ **NOT-DO — correct refusal; the local negative test covers drift.**
    failure MODE once by... no - never weaken or fault-inject CI for
    proof; the local negative test already covers drift.
    ~~50. Idle-time hygiene: the 3.5 h idle gap between the final gate and~~ **NOT-DO — process note, consumed.**
    this closeout - a session that ends green should closeout
    immediately (the closeout prompt arrived late; the report was
    already amended in place at 10:48, which softened the cost).

## g) QUESTIONS I CANNOT FIGURE OUT MYSELF

1. **pbx hermetic override blessing**: evidence says a live OIDC fetch **→ TODO pbx row (OPEN, owner)**
   is impossible in driver VMs (runs 15/16). Do I land the hermetic
   override in their test (whole-key `mkVMOverride` of `pocketid` to a
   non-remote `@type` - exact vocabulary discovered empirically in the
   one blessed run), or do you want the test to stay red until a
   different shape exists? It changes what the test proves about the
   OIDC directory.
   ~~2. **Push policy**: nix-email master is 13 commits ahead (ruff-floor~~ done — pushed; run 39864876276 (2026-10-22) green end-to-end
   fix, cert fix, X17 batch - all gate-green locally). The daemon has
   not pushed since 06:46Z. Should you push now so CI finally
   exercises the lockstep step, or is the daemon cadence deliberate?
   (I never push; asking only because CI verification of my work is
   blocked on it.)
2. **Cross-repo red-master tolerance**: the wait-for discipline **→ owner call (cross-repo policy)**
   prevented all collisions but left nix-email red ~26 h and pbx red
   ~22 h on error-class findings owned by landed sessions. Adopt a
   rule "error-class lint/typo fixes may cross a session's files once
   that session has LANDED (last commit + no live process), with the
   hand-off row as the audit trail"? Or keep the strict wait-for?
