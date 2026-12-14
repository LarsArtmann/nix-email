# Status 2026-12-14 07:38: vendor train advanced to Stalwart 1.2.4, gate green locally, nothing pushed, BuildFlow red on old docs drift

_Scope line._ **Verified here:** `date` (2026-12-14 07:38 CET);
`git rev-parse --short HEAD` (`7c960e4`), `git rev-list --left-right
--count origin/master...HEAD` (`0 22`, nothing pushed), `git status
--short` (clean before this file); `nix flake check` on the final tree
(`all checks passed!`, EXIT:0, 06:03 to 06:04, log
`gate-final2.log`); `buildflow --max-time 60m` on the final tree (40
steps success, 0 failed, EXIT:69 from the findings gate only, log
`buildflow-final2.log`); the five consumer contracts
(`contracts-final2.log`, five times EXIT:0); the eight VM battery logs
under `~/.cache/nix-email-upgrade-2026-12-13/vm/` (each ends EXIT:0);
the demo sessions (`demo/SUMMARY.txt`, `demo3/SUMMARY.txt`) and the
console self-exit test (`demo-console-selfexit-test.log`);
`docs-gates freshness .` with and without `--audit-all`, run on this
tree and on a `git archive 5d6a911` copy of the pre-upgrade tree. The
pin facts (nixpkgs versions at `c555305`) were evaluated by `nix eval`
earlier in this same session and not again after the interruption.
**NOT verified here:** CI (the 22 commits are unpushed, so no run
exists); the six VM tests that the final gate took from the store (they
are the battery runs of this tree, not re-executed inside the gate); a
fresh negative proof of the consumer contracts (positive runs only); four
claims inherited from the earlier, compacted part of this session (the
dprint plugin versions, the "identical to nixpkgs master apart from
comments and hashes" provenance of the three vendored expressions, the
CI action pins, and "the demo VM does not expose the metrics
endpoint"); the enterprise build path of the vendored migration tool;
any aarch64 build; the migration-path sweep of 2026-11-02 and the Hetzner
port-block policy of 2026-09-14; only six of the 41 metrics HELP texts
were compared, the other 35 by name only; nothing in the consumer repos
was edited or opened beyond their contract checks.

## a) FULLY DONE

1. **Vendor train advanced.** `packages.stalwart_1` builds server
   **1.2.4** and webui **2.2.0** (required by 1.2.4); the built outputs
   answered `stalwart --version` with `1.2.4` and carried `webui.zip`
   2.2.0; the demo config evaluates the wrapper default to server 1.2.4,
   webui 2.2.0, spam-filter 3.0.5, parsedmarc 11.3.0. The nixpkgs pin did
   NOT move (`c555305`, pairing doctrine with SystemNix's lock).
2. **Migration tool re-vendored.** `pkgs/stalwart-migrate/package.nix`
   builds 1.1.0 without the enterprise feature; it is exposed as
   `packages.stalwart-migrate` and is what `stalwart-migrate-1x-e2e`
   runs. The pin still ships 1.0.9.
3. **Rehearsal pins the claim to the transcript.** Two new subtests in
   `tests/stalwart-migrate-1x-e2e.nix`: `versions` (the in-guest dumps
   must equal the flake's versions) and `post-upgrade one-shot` (one
   restart with `STALWART_UPDATE_ROLE_PERMISSIONS=true` takes the
   migrated Administrator role from 435 to 437 permissions, exactly the
   two branding permissions; the other three default roles unchanged).
   Green, 11 subtests; excerpt under
   `docs/probes/2026-12-14-migrate-1x-rehearsal-1.2.4/`.
4. **VM battery 8/8 on 1.2.4.** Subtest counts from the logs:
   `stalwart-e2e` 20, `stalwart-e2e-v1` 20, `stalwart-bind-e2e` 7,
   `stalwart-migrate-e2e` 10, `stalwart-migrate-1x-e2e` 11,
   `stalwart-relay-e2e` 5, `parsedmarc-e2e` 9, `deliverability-e2e` 7.
   `stalwart-relay-e2e` went red once (`stalwart-provision.service:
   start operation timed out` after 180 s) during a memory-guard trip
   with IO pressure near 90 percent and was green on the re-run with the
   identical closure (257 s); the red log is kept as
   `vm/run1/stalwart-relay-e2e-red-run1.log`.
5. **Full gate green on the final tree.** `nix flake check` printed
   `all checks passed!`. In that run both `stalwart-e2e` variants
   executed fresh (20 subtests each, read back with `nix log` from the
   two derivations).
6. **BuildFlow steps green.** 40 success, 0 failed, including
   `nix-build` and `nix-flake-check`. The exit code 69 is the findings
   gate and is item 2 of section (d).
7. **Consumer contracts 5/5.** SystemNix `nix-email-contract` and
   pbx-artmann `nix-email-contract`, `-flip`, `-cut`, `-retire`, each
   run read-only with an override of the `nix-email` input, five times
   EXIT:0 at `7c960e4`:

   ```sh
   nix build .#checks.x86_64-linux.<check> \
     --override-input nix-email git+file:///home/lars/projects/nix-email \
     --no-write-lock-file --no-link -L
   ```

8. **Demo VM re-verified on 1.2.4.** In-guest `stalwart --version`
   `1.2.4`, both units active; smoke 5/5 (exit 0); CardDAV 17 of 18
   twice (the one FAIL is the known T04.4 server fact); 41 metrics
   series with names identical to the 1.2.2 dump; JMAP session shape
   5 of 5 shape checks. Transcripts and README under
   `docs/probes/2026-12-14-demo-smoke-1.2.4/`, plus the re-check script
   `jmap_session_excerpt.py`.
9. **Docs brought to the new train.** README status block (lockstep
   lint: Stalwart 1.2.4, parsedmarc 11.3.0) and a new "Verified
   2026-12-14" paragraph; ledger bullets for the train, the 1.2.2 to
   1.2.4 delta, the rehearsal and the relay re-diff; CHANGELOG entries;
   TODO_LIST rows; notes in FEATURES, ROADMAP, CONTRIBUTING,
   DOMAIN_LANGUAGE, INBOXCLEAN, MONITORING and TELEMETRY; the catalog
   exporter text (selftest PASS).
10. **Three defects fixed that were not the upgrade's.**
    `scripts/demo-console.sh` now ends its session after a guest
    `poweroff` (live-tested: 15 s, rc 0) where it idled to its timeout
    and could kill the next session's VM. Two README ledger bullets that
    had rendered as a nested blockquote since before 2026-12-07 are
    re-wrapped. `scripts/check-md-list-markers.sh` now fails on an
    indented line that starts with a greater-than sign (two planted
    defects in the self-test; 11 offenders on the pre-fix README, 0 on
    the fixed one).

## b) PARTIALLY DONE

1. **The upgrade exists locally only.** Works: everything in (a).
   Open: the push and the CI read-back (the ruff floor over the new
   probe script, the format step, the VM battery on the runner).
   Blocker: pushing is the owner's. Effort: S.
2. **The BuildFlow quality gate is still red.** Works: every step.
   Open: the findings gate fails on `docs-gates` (2 findings). Effort:
   M for one annotation pass. Blocker: the items sit in other sessions'
   reports, and the docs-health skill says to ask before annotating
   those. Detail in (d) item 2.
3. **The metrics comparison is by name.** Works: 41 names identical,
   six HELP texts identical. Open: 35 HELP texts were not compared.
   Effort: S.
4. **Consumer contracts have positive evidence only.** Works: five green
   runs at the final commit. Open: the last proof that these checks can
   go red is the 2026-12-03 incident; today's runs built nothing (the
   derivations were cached), so the evidence that evaluation ran is the
   `trace` lines in the log. Effort: S for one deliberate break in a
   scratch copy.
5. **CardDAV stays at 17 of 18.** Works: baseline reproduced twice on
   1.2.4. Open: T04.4 (a garbage non-vCard PUT is accepted with 201) is
   a server fact nobody has fixed or filed from this repo; the T04.5
   single hit is the async-ingestion race. Effort: unknown, upstream.
6. **Re-verification debt named in the README is still open.** The
   2026-11-02 migration-path sweep and the Hetzner port-block policy
   (2026-09-14) were not re-run. Effort: M.

## c) NOT STARTED

1. **Delivering the 1.2.4 one-shot to the fleet.** Nothing in the
   wrapper applies `STALWART_UPDATE_ROLE_PERMISSIONS=true`, and the
   consumer-flip runbook does not carry the step. Not started because
   the wrapper-versus-consumer ownership is an open TODO row. Priority:
   highest, it gates the push (see (d) item 1).
2. **A VM assertion for the JMAP session shape.** The probe script
   exists; no test runs it. Priority: medium.
3. **An eval assertion for the webui/server pairing.** 1.2.4 requires
   webui 2.2.0; nothing fails at eval if a future server bump leaves
   the webui behind. Priority: medium.
4. **A lint for stale version claims in living docs.** Found and fixed
   by hand today in three docs; nothing prevents the next one. Priority:
   medium.
5. **Release cut for this train.** `v0.5.0` is the last tag; the
   CHANGELOG carries the train under Unreleased. Owner decision.
6. **Re-vendor of the Stalwart module to the rewritten PR #552103.**
   Owner decision; the rewritten head renames `provision.url` to `urls`
   and breaks consumers.
7. **pbx-artmann's migration to 1.x.** Their repo; tracked in the
   fleet-action row.
8. **An aarch64 build of the vendored server.** 1.2.4 evaluates there
   and is not in cache.nixos.org; no aarch64 build was attempted.

## d) TOTALLY FUCKED UP

1. **Pushing master as it stands flips the fleet's mail server without
   the 1.2.4 one-shot.** SystemNix floats this repo's `master`; its next
   build would run 1.2.4 on the store that 1.2.2 created, and no unit
   or runbook step applies the role-permission update. Result: the
   Administrator role keeps 435 permissions and lacks
   `sysBrandingGet` and `sysBrandingUpdate` until someone runs the
   one-shot by hand. No data loss, but a silent admin regression.
   Severity: high. Root cause: upstream moved the step into an operator
   instruction; the wrapper never mechanized post-upgrade steps.
   Mitigation: run the one-shot on each host right after the switch, or
   mechanize it before the push. Nothing is pushed, so nothing is broken
   today.
2. **Two quality gates disagree.** `nix flake check` and every BuildFlow
   step are green; `buildflow` exits 69 because `docs-gates` reports
   `freshness` red (3 unharvested items in the 2026-12-07 report) and
   `audit-all` red (15 historical items whose loose routes fail the
   arrow check that docs-gates landed on 2026-12-11). This is older
   than the upgrade: the pre-upgrade tree `5d6a911` shows the same
   findings (4 and 16). The battery read zero on 2026-12-05. CI's step
   list in FEATURES.md names no docs-gates step, so CI can be green
   while BuildFlow is red. Severity: medium (it masks new drift).
   Mitigation: a TODO row owns it.
3. **The dev host is saturated.** Load 100 to 140, the memory-emergency
   guard at trip 16246, IO pressure near 90 percent with
   `llama-chat.service` reading 202 MB/s. One VM test timed out purely
   from that starvation, and every gate run on this host is exposed to
   the same. Severity: high for velocity. Root cause: outside this repo.
4. **A chat answer of mine overclaimed.** I wrote the JMAP session shape
   was "line-identical to 1.2.2". The capability, account and URL lines
   are; the core-limits line also prints `collationAlgorithms`, which
   the 1.2.2 excerpt did not record. The probe README states it
   correctly. Severity: low.
5. **My docs-gates TODO row produced a coincidental harvest.** The row
   quotes the words of the 2026-12-07 items it describes, so the gate
   now counts one of them (the dmarc-monitor live IMAP run) as
   harvested: 3 instead of 4. That is the false-harvest class the
   docs-health skill warns about. Severity: low. Fix: route that item
   with a quoted row title in the annotation pass.
6. **Two junk commits in history.** A failed debug command (an awk
   program with a nested quote) left an empty file in the repo root; the
   auto-commit daemon committed it (`3a6797b`) and then its deletion.
   Cosmetic. History is not rewritten here by rule.
7. **A stale clause under a row I rewrote today.** The re-verification
   TODO row still said the MONITORING series diff and the INBOXCLEAN
   JMAP URNs remained to be transcribed, although both landed on
   2026-12-03 and 2026-12-04. Resolved in this pass: the row is removed
   and its fact lives in the CHANGELOG and the two docs.

## e) WHAT WE SHOULD IMPROVE

What I forgot or did worse than I should, this session:

1. **I dropped three comment lines without noticing.** An earlier edit
   to `pkgs/stalwart_1/package.nix` removed the "Local deltas ONLY"
   sentence; I found it hours later by accident. Fix: `git diff` the
   file right after any edit that touches a comment block.
2. **I renamed a TODO row title without the pointer sweep** the
   docs-health skill prescribes (routes quote row titles). Done late;
   no open arrow cited the old title. Fix: sweep in the same change.
3. **I built patch anchors from memory of the file**, not from a fresh
   read: two failed cycles (a line break and table padding). Fix: copy
   anchors from the file, never from recall.
4. **I wrote README prose before the one-second raw lints** and the
   count-drift lint caught a date followed by the word "check". Fix:
   run the raw scripts before the hermetic gate, every time.
5. **I drafted an awk program inline with nested quotes** in the tool
   shell; the broken quoting became an output redirection and a stray
   file. Fix: no inline awk with nested quotes; `git status` after any
   failed command.
6. **I inherited four claims from my own compacted summary** and did
   not re-verify them (listed in the scope line). Fix: a hand-off
   summary should label each claim "verified this session" or
   "inherited".
7. **I found the README blockquote mangle only in a final read-through**
   after the first full gate, which cost two more gate runs. Fix: check
   how a rewritten paragraph renders (an indented line starting with a
   greater-than sign) as part of editing it.
8. **I passed a 240 minute budget to buildflow** without checking the
   binary's cap of one hour. One wasted invocation.
9. **I restated "the demo VM does not expose the metrics endpoint"**
   from the 2026-12-03 probe without proving it.

What the repo should change (not bugs):

10. **One source for version facts.** The current server version is
    hand-written in about fifteen places (README, CHANGELOG, TODO,
    three docs notes, package headers, module and test comments). Three
    living docs still said "server 1.2.2" this morning. Fix: a lint
    that flags a stale "server x.y.z" or "vendored x.y.z" claim outside
    dated history, or fewer places that name versions at all.
11. **Manual probes should become VM assertions.** The JMAP shape and
    the telemetry inventory are re-taken by hand at every bump; the
    scripts exist and no gate runs them.
12. **TODO_LIST header is a changelog in disguise.** Four "Last row
    changes" paragraphs restate git history.
13. **CI and BuildFlow do not gate the same things.** docs-gates runs
    only in BuildFlow, so a green CI says nothing about docs drift.
14. **VM test budgets assume a healthy host.** `stalwart-provision`
    gets 180 s; on this host that failed once with 35 to 45 s guest
    stalls. The timeout-audit row is blocked on an owner question.
15. **Scratch helpers live in a cache directory.** The serial VM battery
    runner and the demo phase script (HTTP wait, console capture) were
    essential today and are not committed.
16. **Provenance of vendored expressions is hand-copied** into five
    places. One recorded nixpkgs commit per expression plus a diff
    recipe would make "identical apart from comments and hashes" a
    command instead of a claim.

## f) Up to 50 things to get done next

| #   | Task                                                                                                                                                                                                                                                                                          | Impact   | Effort | Category      |
| --- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- | ------ | ------------- |
| 1   | Deliver the 1.2.4 role-permission one-shot to every fleet store before or at the push (manual runbook or wrapper mechanization) → routed to TODO_LIST Blocked on the user, the "Fleet delivery of the 1.2.4 role-permission one-shot" row                                                     | Critical | S to M  | Feature       |
| 2   | Push the 22 commits and read back the CI run (ruff floor over the new probe script, format step, VM battery on the runner) → routed to TODO_LIST Blocked on the user, the "Push the 2026-12-13/14 vendor-train advance and read back CI" row                                                   | Critical | S      | Quality       |
| 3   | Hand the 1.2.4 train and its one-shot to pbx-artmann (their migration row) → routed to TODO_LIST Medium Impact, the "Fleet action from the 2026-11-15 1.x default flip" row                                                                                                                   | High     | S      | Documentation |
| 4   | Annotate the 2026-12-07 report and the 15 historical items so the docs-gates battery reads zero → routed to TODO_LIST Low Impact, the "docs-gates battery red (pre-existing, NOT from the 2026-12-13/14 upgrade)" row                                                                           | Medium   | M      | Documentation |
| 5   | Decide on re-vendoring the Stalwart module to PR #552103 head `08a36c1` (consumer-breaking `provision.url` to `urls`) → routed to TODO_LIST Medium Impact, the "Vendored-module drift - nixpkgs PR #552103 was REWRITTEN (2026-11-30)" row                                                        | Medium   | S      | Feature       |
| 6   | Turn the five JMAP session shape checks of `jmap_session_excerpt.py` into a VM subtest → routed to TODO_LIST Medium Impact, the "JMAP session shape as a VM assertion" row                                                                                                                     | Medium   | M      | Quality       |
| 7   | Assert at eval that the webui version satisfies the server's requirement (1.2.4 needs 2.2.0) → routed to TODO_LIST Low Impact, the "webui/server pairing eval assertion" row                                                                                                                  | Medium   | S      | Quality       |
| 8   | Add a lint for stale version claims in living docs → routed to TODO_LIST Low Impact, the "Stale version-claim sweep for living docs" row                                                                                                                                                      | Medium   | M      | Quality       |
| 9   | Re-verify the four inherited claims (dprint plugin versions, vendored expressions versus nixpkgs master, CI action pins, demo metrics exposure) → routed to TODO_LIST Low Impact, the "Inherited-claims re-verification batch (2026-12-14 advance)" row                                       | Medium   | S      | Documentation |
| 10  | Compare the remaining 35 metrics HELP texts between the 1.2.2 and 1.2.4 dumps → routed to TODO_LIST Low Impact, the "Telemetry series inventory as a VM assertion" row                                                                                                                                 | Low      | S      | Documentation |
| 11  | Feed today's relay-e2e starvation timeout into the timeout-audit decision → routed to TODO_LIST Medium Impact, the "Loaded-runner timeout audit across all e2e tests" row                                                                                                                     | Medium   | S      | Quality       |
| 12  | Throttle or schedule `llama-chat.service` IO on the build host (repo: host-config) → routed to TODO_LIST Blocked on the user, the "Build-host IO saturation (repo: host-config)" row                                                                                                          | Medium   | S      | Feature       |
| 13  | Prove the consumer contracts can still go red: one deliberate break in a scratch copy, expect SystemNix's check to fail → routed to TODO_LIST Low Impact, the "Inherited-claims re-verification batch (2026-12-14 advance)" row                                                             | Medium   | S      | Quality       |
| 14  | Decide whether to cut a release for this train → routed to TODO_LIST Blocked on the user, the "Release decision for the 1.2.4 train" row                                                                                                                                                      | Medium   | S      | Documentation |
| 15  | Confirm catalog.home.lan renders 1.2.4 and 11.3.0 → routed to TODO_LIST Low Impact, the "EventCatalog version check" row                                                                                                                                                                      | Low      | S      | Documentation |
| 16  | Shrink the README "Verified 2026-12-14" paragraph by re-running the two items it lists as not re-verified → routed to TODO_LIST Low Impact, the "Verified 2026-12-14" shrink row                                                                                                              | Low      | M      | Documentation |
| 17  | Decide whether an aarch64 build of the vendored server should be built and cached → routed to TODO_LIST Blocked on the user, the "aarch64 build and cache decision for the vendored server" row                                                                                                | Low      | M      | Feature       |
| 18  | Commit the VM battery runner and the demo phase script under `scripts/`, or drop them → routed to TODO_LIST Low Impact, the "Dev-loop helpers from the 2026-12-14 advance" row                                                                                                                 | Low      | S      | Quality       |
| 19  | Add a docs-gates run to CI so CI and BuildFlow gate the same docs → routed to TODO_LIST Low Impact, the "docs-gates battery red (pre-existing, NOT from the 2026-12-13/14 upgrade)" row                                                                                                        | Low      | S      | Quality       |
| 20  | Move the TODO_LIST header diary (four "Last row changes" paragraphs) into git history → routed to TODO_LIST Low Impact, the "C54 docs-structure pack (owner nod)" row                                                                                                                         | Low      | S      | Documentation |
| 21  | Offer upstream a wording fix: the 1.2.4 upgrade instruction names `sysMessagingGateway*`, which the OSS build cannot have → routed to TODO_LIST Low Impact, the "Upstream filings remainder" row                                                                                                | Low      | S      | Quality       |

Harvest: every item above names a living TODO_LIST row by quoted title.
The rows that did not exist were added in the same pass as this report
(the TODO_LIST header carries a 2026-12-14 note).

## g) Questions

1. **The one-shot.** When you push, SystemNix's next build runs 1.2.4 on
   the store that 1.2.2 created, and nothing applies
   `STALWART_UPDATE_ROLE_PERMISSIONS=true`. Do you want the wrapper to
   mechanize it (an opt-in option or a oneshot unit) before the push, or
   will you run it by hand on each host? I built neither, because the
   wrapper-versus-consumer ownership is your open TODO question.
2. **The docs-gates annotation pass.** The battery is red on items in
   other sessions' reports (3 in the 2026-12-07 report, 15 historical).
   May I run the docs-health ANNOTATE pass over them now, deciding
   done-or-open verdicts on those items, or do they stay with their
   authors? I only added a TODO row.
3. **PR #552103.** Re-vendor the Stalwart module to the rewritten head
   `08a36c1` now (consumer-breaking `provision.url` to `urls`, so
   SystemNix and pbx-artmann change first), or keep the old head until
   the PR merges into a future pin?
