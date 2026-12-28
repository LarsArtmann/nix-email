<!-- ROADMAP.md - LONG-TERM DIRECTION and raw ideas.
     No bounded tasks (those live in TODO_LIST.md), no status indicators. -->

# Roadmap

> Long-term direction and raw ideas. Items here are NOT actionable tasks.
> When an idea is refined into bounded work, it moves to TODO_LIST.md.
> Most of this is gated on the two big user decisions below - nothing here is
> commitment, it is the de-risked plan that unlocks once they land.

## Themes

### 1. Production mail delivery (gated on D1/D2)

Self-hosted inbound on a Hetzner VPS (residential evo-x2 can never be an MX),
outbound relayed through Resend. The research-as-code foundation is done and
verified; the build-out is deliberately parked until the decisions land.

Raw ideas:

- VPS host: NixOS via the domains-repo cloud-init path, rDNS/PTR, firewall
  review, log retention, disk/quota policy
- Hetzner port-25/465 limit request the day the 1-month + first-invoice gate
  clears (verified policy, README ledger - calendar it)
- Real ACME TLS replacing the self-signed default (DNS-01 or HTTP-01)
- Unattended admin bootstrap: SUPERSEDED 2026-10-17 - declarative
  provisioning SHIPPED with the 0.16 upgrade (the wrapper renders
  `services.stalwart.provision` plans; no management-API recipe needed)
- DKIM keygen automation: 0.15's `POST /api/dkim` recipe is DEAD (REST
  removed on 0.16); the 0.16 path is declarative `DkimSignature` objects
  (the server derives public keys - e2e-verified); selector rotation into
  sops stays an open idea
- Backup/DR: ANSWERED 2026-10-17 (stalw.art docs + UPGRADING/v0_16.md,
  0.16.26-era): full-data backup = offline stop + `cp -a` snapshot;
  MAIN-binary `stalwart --export/--import <dir>` (server STOPPED,
  `EXPORT_TYPES` families) is documented upstream - the 2026-10-16
  "removed with no replacement" transcript tested a different build and
  needs reconciling in the VM proof on OUR pin (TODO row: 0.16.22 vs
  0.16.26 docs is exactly the C45 delta class); config-only =
  `stalwart-cli snapshot` (NDJSON plan) + `stalwart-cli apply`.
  0.15-era record: `stalwart --export` timer + offsite pull + recovery age
  key in the sops key group + MONTHLY restore drill
- Queue-depth/queue-age alerting: the `GET /api/queue/messages` lever was
  0.15.5-verified (transcript-proven 2026-09-22, MONITORING.md row 2 +
  §5.4); 0.16 removed the REST family and the poll idea is dead
  permanently - the per-message fate surface SHIPPED 2026-11-10 as the
  wrapper's deliveryTracking Journal tracer (per-message trail,
  description lines only), a queue-depth/age GAUGE still does not exist
  upstream, so the counter-divergence spec (MONITORING row 2) remains
  the backlog alert and the canary (row 10) remains the delivery SLO

### 2. DNS estate (gated on D1)

Terraform is the right home for mail DNS truth (the domains repo already owns
every zone).

Raw ideas:

- `stalwart-mail` Terraform module: MX, SPF (`v=spf1 mx -all`), DKIM TXT,
  DMARC with `rua`, MTA-STS, `_smtp._tls` TLS-RPT, plus TLSA records if
  DANE inbound is wanted (source-verified present on 0.15.5)
- ONE DNS owner rule: Terraform is sole DNS truth; if a 0.16+ migration
  ever brings Stalwart's automated DNS management, leave Stalwart's
  updater unconfigured (split-brain guard, master plan §10 26e)
- Canary-domain-first rollout; TTL lowering + dual-MX window + rollback steps
  before touching the other domains
- rDNS automation via the Hetzner API (or a documented manual step)

### 3. Migration and cutover (gated on D1)

- Migration tooling decision (stalwart-vandelay vs imapsync 2.314) on scratch
  mailboxes - R6, the last unexecuted research task (2026-10-31: vandelay
  1.0.12 IS in the fe132422 pin, so no source build is needed; only the
  behavior compare remains)
- Full mailbox migration BEFORE the MX switch; Workspace alive ~2 weeks as
  rollback
- Post-cutover checks: SPF/DKIM/DMARC alignment, mail-tester, parity per
  account

### 4. Monitoring, DMARC, and downstream consumers

Reorganized 2026-09-22 into the detect → alert → respond → verify arc;
the verified-source work (what the wrapper OWNS) is done or specified in
`docs/MONITORING.md`, the alerting itself is consumer-layer.

**Detect** (wrapper-owned, sources):

- dmarc-monitor live on evo-x2 against the `dmarc@` mailbox; DMARC ladder
  (`none → quarantine → reject`) driven by parsedmarc data
- Stalwart telemetry: keys SOURCE-VERIFIED in the pinned 0.15.5
  (metrics.prometheus.enable, tracing.level._, tracing.history._ - README
  ledger 2026-09-22); 0.16 CAVEAT (2026-10-17): re-verify against the
  0.16.22 binary before wiring (TODO_LIST row); TLS-RPT reports ride the
  parsedmarc rua poll (e2e-asserted 2026-09-22) - 0.16 also ingests TLS
  aggregates natively (C42 watch)
- Gatus external-view checks (starttls :25, tls :993, cert expiry) and
  Prometheus scrape of `/metrics/prometheus` via reverse proxy or tunnel
  (endpoint + rule copy-paste set: MONITORING.md section 8, since the
  deliverability probe shipped 2026-10-30)
- Blacklist (RBL) monitoring for the VPS IP (SHIPPED as probe source
  2026-10-30 - `deliverabilityChecks.dnsblZones`; consumer wiring remains)
- Gatus freshness check over the parsedmarc `aggregate.json` sink (verify it
  does not duplicate the consumer registry's `backup.maxAgeHours` coverage)
- All-latest-train tooling raw ideas (2026-11-05/06 harvest, recurring
  and unbuilt): a store-survey mechanization (script + gate step), an
  upstream release-watch mechanization (releases.atom vs overlay), a
  webmail boot-smoke script for app bumps, a read-only webmail-health
  leg for scripts/stalwart-review.sh, a locale-callback coupling gate
  in the pbx contract, and an IFD-free locale->callback count gate
- Delivery-trail raw ideas (2026-11-10 harvest; DESIGNED 2026-12-19;
  first piece built 2026-12-23): InboxClean surfacing the per-message
  delivery trail
  (JMAP/journal view), and a webhook-tracer SIEM fan-out (emission-only
  doctrine applies). The design is the honest tracking plan
  (`docs/planning/2026-12-19_16-40_SUPERB-honest-email-tracking-design-and-pareto-plan.html`):
  a still-unbuilt `services.mail-facts` module (plan task T08; the service
  lives in its own repository, mail-facts, since 2026-12-22) built on a
  fact ladder
  (server-observed facts kept apart from inferred engagement hits), with
  four independent gap detectors and a 28-task Pareto plan; its phase 0,
  the demo-VM probes, is done since 2026-12-21
  (`docs/probes/2026-12-21-mail-facts/`), the wrapper renders the webhook
  tracer since 2026-12-23 (`services.mail-server.deliveryTracking.webhook`,
  plan tasks T05 and T06: an upsert on `url`, off by default) and the
  probes refuted the server's
  acceptance of a variable return path, which added the sender-allowance
  task T28 and decision D9; transport
  facts need no consent; engagement tracking is allowed by the owner
  decision of 2026-12-20 (D1 of that plan) but has no public host on
  either consumer yet (TODO_LIST rows)
- Deliverability-probe parked follow-ons (2026-10-30 report f/36-50, raw
  ideas - revisit on demand): MTA-STS / TLS-RPT DNS record checks, a
  DNSSEC-posture option for the dig lookups, rate-limit documentation for
  tiny hosts, digesting the parsedmarc sinks into the report as INFO
  checks, an opt-in `--notify` webhook (BREAKS emission-only doctrine -
  only on owner demand), a pushgateway/tiny-httpd textfile alternative
  where node_exporter is absent, WARN-vs-CRITICAL routing trees and
  duration-trend dashboards (consumer art), List-Id/Precedence headers on
  the canary mail, a stable `CHECK name status detail` journald prefix,
  and property tests for the dig parsers against multi-string TXT
  chunking (the timer-actually-firing VM test is a known low-value gap)

**Alert** (consumer-owned routing, `docs/MONITORING.md` taxonomy):

- Queue-depth/queue-age alerting via the consumer poll of
  `GET /api/queue/messages` (0.15.5 ships NO queue-depth/age Prometheus
  series - transcript-proven 2026-09-22; MONITORING.md row 2 + §5.4;
  any series that IS used must transcribe from the stalwart-e2e metrics
  dump, never be guessed). 0.16: the REST family is GONE - re-verify the
  queue surface before building this
- Failed-auth burst alerts from the tracing/journal surface; rate limits
  (`queue.limiter.inbound`) as the mechanized response
- The non-mail-channel rule: alerts never ride the mail stack (C24)

**Respond** (runbooks):

- Queue IR levers via the management API - pause/inspect/hold/drop, all
  SOURCE-VERIFIED in the pinned 0.15.5 queue.rs (MONITORING.md §5.4);
  0.16 re-verification owed (REST removed)
- Reload-smoke ops step for the live host: 0.15-verified
  (`/api/reload` silently no-ops while ANY config error exists,
  source-verified 2026-09-16, README ledger); on 0.16 the vendored unit
  RESTARTS stalwart after every apply (listeners never re-bind on
  reload - upstream #352), which changes the ops shape; flap tolerance is
  decision C46
- Spam/Junk policy productization: 0.15.5 only TAGS spam (`X-Spam-Status`)
  and hard-coded INBOX-targeted spam to Junk (no setting name -
  ingest.rs:344); 0.16's filing behavior is UNVERIFIED (the GTUBE subtest
  rides the quota fix) - open question 6 re-opens only if 0.16 changed it

**Verify** (prove the probes themselves):

- Tiny DMARC viewer over the JSON/CSV output (the monitoring report's gap #3)
  - DEFERRED (2026-09-15 verdict, master plan §10 06b): Stalwart 0.15.5
    already stores analyzed reports natively with a CLI readout; build
    nothing until the live webadmin is inspected (D1) AND parsedmarc JSON
    proves insufficient
- Optional PostgreSQL sink for parsedmarc (psycopg override experiment)
- Round-trip canary: SHIPPED 2026-10-30 (`deliverabilityChecks.canary` +
  the vantage `deliverability-probe` package; MONITORING.md section 8) -
  remaining work is consumer-side wiring only
- Paperless mail accounts off Gmail app passwords onto own IMAP; smartd
  remote-alert path decoupled from the mail relay (circular-dependency risk);
  InboxClean JMAP adapter post-migration - DECIDED 2026-09-30 (InboxClean
  ADR-023: JMAP-first provider abstraction, this stack is the target; IMAP
  only on a real legacy-provider need); the bounded seam work (demo-VM
  probe, push test, contract doc, e2e subtest) EXECUTED 2026-10-05
  (probe transcripts, push-vs-poll verdict, `docs/INBOXCLEAN.md`, e2e
  subtest); production enablement stays D1-gated, topology by C36

### 5. Contacts mirror (CardDAV, fed from Kith CRM)

Owner decision 2026-10-19: Kith CRM is the CONTACTS SOURCE OF TRUTH;
Stalwart's built-in CardDAV becomes the MIRROR phone/IMAP clients read.
Direction matters: nothing writes contacts into Kith from Stalwart (a
mirror target is a read-only source at best); the bridge work lives in
the crm repo (TODO_LIST "Stalwart CardDAV mirror"). Stalwart-side raw
ideas, all D1-gated:

- Enable the CardDAV surface on the go-live host (0.16 ships it in the
  all-in-one binary; address books need no extra service)
- Provision a dedicated CardDAV account for the bridge (stalwart-cli
  apply plan; credentials ride the sops flow like the other secrets)
- Collect-wide contacts share ONE address book; per-device write scopes
  stay OUT unless a client genuinely needs them (keep the mirror
  read-mostly)

### 6. Repo excellence

- Docs structure pack (priced 2026-11-02, decision C54): a
  `docs/status/` corridor index (add vs document the intentional absence
  of one) and moving the verified-facts ledger BELOW the footer sections
  (order only - C52 keeps its home in the README). Both are ~30-40 min
  each and currently [rec] "do the cheap one" (document the absence,
  reorder the ledger) pending an owner nod.
- Stalwart OIDC (Pocket ID) for the admin UI - verified
  present in the 0.15.5 source (`common/src/auth/oauth/{openid,oidc}.rs`,
  master plan §10 06c); re-verify on the 0.16 source before wiring;
  settings-passthrough wiring when the D1 host exists
- Post-cutover: retire-or-keep decision documentation for the Resend-only path
- Retire the in-repo workarounds once upstream fixes land - re-check on
  every nixpkgs bump; module comments carry the revert conditions:
  (a) the two parsedmarc workarounds - TRIGGER EXECUTED 2026-10-28 at
  the fe132422 advance (PR #566282 in-pin): the imapclient py3.13 pin
  and the `ExecStart = mkForce` override are RETIRED (pin ships
  imapclient 4.1.0); the host-less-section strip-guard is PORTED to
  `[opensearch]` (nixpkgs #563651 still open - it retires only when the
  module stops emitting the section); (b) 2026-10-17:
  the VENDORED stalwart module (`modules/stalwart-module/`, PR #552103 @
  `9b15e1f`) - retires when that PR merges into the pinned rev (restore
  `meta.doc` + `partOf`, drop the ExecStartPost patch; checklist in the
  module header); (c) RESOLVED BY EVENTS 2026-10-28: C45 superseded -
  the pin itself ships `stalwart_0_16` 0.16.26 (x86-64-v2 absorbed via
  `tests/common.nix` `v2CpuPatches`)
- 0.16-born raw ideas (2026-10-17 harvest): declarative catch-all wrapper
  option (today: runtime-plan only; product-shape call documented in the
  README); a typed `credentials.<user>.secretFile` wrapper option
  (post-C44); queue-depth observability as a first-class metric + dashboard
  row (the journal is silent on 0.16); parsedmarc end-to-end against a REAL
  0.16 deployment (SystemNix wiring: report destinations, IMAP polling)
  - (the wrapper option-surface review idea CLOSED 2026-10-19: X6 traced
    all 34 options to consumption, zero dead/no-op options)
- DOMAIN_LANGUAGE.md authoring: a DDD glossary for the mail/DMARC/
  provisioning vocabulary - **DONE 2026-10-31 (E6)**:
  `docs/DOMAIN_LANGUAGE.md` drafted (plan dialect, wrapper/fleet,
  outbound, inbound, DMARC, store lifecycle; linked from README
  Development); the README ledger stays the fact source, the glossary
  owns the language
- Arch-diagram content-freshness audit - **DONE 2026-10-31 (E7)**: both
  `.d2` sources re-baselined to the 0.16.26 surface (provision node,
  dual declarative DKIM, MtaRoute/MtaOutboundStrategy vocabulary in the
  improved/target diagram, the 2026-10-30 deliverability probe, the
  opt-in rate limiter, the metrics singleton) and both SVGs re-rendered
  with the pinned `--layout=elk` command; the v2-CPU requirement is a
  TEST-level concern (v2CpuPatches), correctly absent from the runtime
  diagrams
- Split `modules/mail-server.nix` options into a `mail-server/options.nix`
  ONLY if the file keeps growing (verdict 2026-10-05: acceptable at ~667
  documented lines; re-check on the next option addition)
- Replace the vulnix CVE scan once BuildFlow ships a working scanner
  (NVD retired the legacy JSON feeds that crashed vulnix 1.12.5
  fleet-wide; `.buildflow.yml` carries the skip rationale)
- Formatter stack decision: treefmt-nix standard stack vs the current
  minimal-alejandra flake formatter. Narrowed 2026-09-17: the flake-parts
  migration REJECTED adding treefmt-nix to this repo (it would swap
  alejandra for nixfmt, reformat everything, and break the
  `nix fmt -- . --check` CI contract - recorded in AGENTS.md Conventions);
  what remains open is only whether the fleet ever standardizes on it
- aarch64: VM tests stay x86_64-gated (emulated run attempted 2026-09-15:
  guest builds+boots but boot alone exceeds the driver timeout -
  documented-manual, not CI-worthy); residue is an occasional local
  `nix flake check --all-systems` to keep the eval posture honest
- EventCatalog exporter hardening backlog - **DONE 2026-10-31 (E3)**:
  selftest now asserts absolute body-link URLs (the REPO_BASE class),
  `--plain` byte-parity between lint and publish views, and EXACT
  frontmatter line shapes (not just key presence); `--check` drift mode
  shipped (byte-compare vs a target tree, exit 1 with per-file drift);
  ADR cross-links resolve in-tree. Remaining from the original list: the
  ADR-id vs ROADMAP-decision-id SYNC check (needs a decision-id source
  of truth outside the exporter) - parked
- CI/devtool parked ideas (2026-10-31 E16 session): (a) ruff-floor CI
  cost - DONE 2026-11-01: measured 10 s fresh-runner (CI run
  41265954894, the whole step budget was the `github:...#ruff` eval
  walk); the floor moved to the `.#ruff-floor` app (lock-resolved, no
  GitHub-ref eval walk) with the never-firing self-test kept; (b)
  `scripts/vm-debug.sh` convenience modes - DONE 2026-11-01:
  `--script-only` (prints the driver command line, skips the GC-root
  build which IS the VM test run) and `--check` (py_compile + baked-in
  debug-rule lint) both shipped
- A drift-alarm arm for the TODO sweep-banner date (routed 2026-10-23
  f/27, re-routed 2026-10-30, still unbuilt - parked until a stale sweep
  banner actually costs a session)

## Non-goals

Things deliberately NOT pursued (see README "Non-goals" for the full rationale):

- **Mailcow/Mailu:** Docker-first and heavy (6-8 GiB) - rejected for a CX22-class
  target; Stalwart is one Rust binary.
- **Piler archiving:** maildir snapshots + paperless cover personal use already.
- **Elasticsearch/OpenSearch for parsedmarc:** a search stack to read 16
  domains' DMARC mail; JSON/CSV files are the zero-dependency output.
- **A mailpit wrapper:** `services.mailpit.instances` is a single option;
  wrapping adds nothing.
- **POP3 in the wrapper's listener contract:** compiled into Stalwart 0.15.5
  but deliberately excluded (25/465/587/993 only); consumers can add it via
  `services.stalwart.settings` if a legacy client appears.
- **FTS offload (Meilisearch etc.):** same doctrine as the Elasticsearch
  rejection - the built-in Community full-text search already serves a
  single-user deployment.
- **Direct-to-MX outbound from the VPS:** fresh-IP reputation trap; Resend
  relay is the design.

## Open questions (user decisions)

These gate large parts of the themes above. None of them is answerable from
any repo; they are Lars's calls. Recommendations + cost-of-delay per decision
are batched in `docs/planning/decision-batch.md` (2026-09-22) - answer there.

1. **D1 - Google Workspace fork:** retire Workspace mailboxes for a Stalwart
   VPS, or keep Workspace and run only the parsedmarc/monitoring half? Gates
   the VPS, Terraform, and migration themes entirely.
2. **D2 - VPS placement and budget:** which Hetzner project/location, size
   ceiling (CX22-class?), backup target (evo-x2 btrfs pool vs Hetzner
   StorageBox)?
3. **License choice:** ~~repo is public (D3 visibility decided 2026-09-14) but
   has no LICENSE.~~ RESOLVED 2026-09-15 (confirmed by the user after an
   intermediate rejection): MIT, as shipped in `LICENSE`
   (`Copyright (c) 2026 Lars Artmann`). AGPL Stalwart is only wrapped, not
   relicensed.
4. **README ops-detail level:** the public README carries go-live runbook
   detail (migration window, DR design) with recon value. Keep as-is, trim to
   outline, or move detail into a private consumer doc?
   PRICED 2026-11-02 (decision C54 in `docs/planning/decision-batch.md`):
   keep = 0 min; trim-to-outline ~45 min but the detail must still live
   somewhere; move to `docs/RUNBOOKS.md` + README summary ~2 h including the
   pointer web. [rec] keep until D1 lands, then decide with the runbook
   exercised.
5. **Declarative provisioning philosophy:** should `services.mail-server` grow
   `domains`/`accounts` options (idempotent systemd oneshot against the
   management API), or does account state stay imperative/webadmin per
   Stalwart doctrine? Arguable either way (declarative drift vs operational
   simplicity).
   OVERTAKEN BY EVENTS 2026-10-17: declarative provisioning SHIPPED with
   the 0.16 upgrade (the wrapper renders `services.stalwart.provision`
   plans; the demo + e2e provision declaratively) - the [rec] "add the
   options" direction is reality. The only open residue is how much MORE
   option surface to grow (see the 0.16-born ideas in theme 5).
6. **Spam/Junk ownership:** 0.15.5 tags spam (`X-Spam-Status`) but never files
   it to Junk. The 2026-09-15 answer "wrapper-owned" hit a source-verified
   wall: settings-defined sieve scripts CANNOT fileinto in 0.15.5 (trusted
   runtime drops FileInto; delivery runs only the per-account active script
   from the store - README ledger). Revised options: (a) per-account JMAP
   provisioning automation in the wrapper (heavy, couples to account
   lifecycle - adjacent to open question 5), (b) user/webmail-managed sieve
   per account (zero wrapper code, manual per account), (c) tag-only as the
   documented end state, (d) upstream feature request for declarative
   server-side filing and revisit on 0.16+. ~~Recommendation: (c) now + (d)
   as the path to (a) later; awaiting the final call.~~ RESIDUE RESOLVED
   2026-10-05 (source-verified, commit `099ba9d`): there IS no 0.15.5
   setting name - the auto-move is HARD-CODED in
   `crates/email/src/message/ingest.rs:344` (INBOX-targeted deliveries of
   spam-verdict messages go to `JUNK_ID` + the `$Junk` keyword, gated only
   by `spam-filter.enable` + score thresholds). (d) is MOOT (the feature
   exists upstream since 0.5.0); a wrapper `junkFiling` option is NOT
   implementable as a Stalwart setting; (c) tag-only stands as the
   documented end state and (a)'s JMAP automation is the only declarative
   path (TODO_LIST Low row). Owner ratification pending (decision-batch
   Agent-execution adoptions, Q6). 0.16 UPDATE 2026-10-17: 0.16.22 landed
   in-tree; its Junk-filing behavior is UNVERIFIED (the GTUBE subtest rides
   the quota re-pin) - this question re-opens only if 0.16 changed the
   hard-coded move. 1.x UPDATE 2026-12-03: the e2e GTUBE subtest runs on
   BOTH lines (`stalwart-e2e` on 0.16.27, `stalwart-e2e-v1` on 1.2.2,
   green): a GTUBE message gets `X-Spam-Status` and is NOT auto-filed to
   Junk on either. Re-confirmed 2026-12-14 on the 1.2.4 train: the
   wrapper default is the 1.x line now, so `stalwart-e2e` and
   `stalwart-e2e-v1` both ran on 1.2.4 and both stayed green; again
   on the 1.4.0 train, 2026-12-28.
7. ~~**Demo VM boundary (2026-09-17 flake-parts session):** a runnable
   throwaway mail VM in THIS repo (`nix run .#vm`, telephony's `apps.vm`
   pattern), or does "boot the stack" belong to the consumer layer
   (SystemNix) with this repo staying tests-only? AGENTS.md assigns
   SystemNix layers to the consumer, but a demo VM is arguably
   product-side - the line is Lars's call.~~ RESOLVED 2026-09-17: user
   answered "add the demo VM to THIS repo"; `nixosConfigurations.demo` +
   `apps.vm` shipped same day. RESOLVED FULLY 2026-09-22: the hostfwd/API
   hang root-caused (guest firewall never opened the non-loopback
   `httpBind` port; module fixed conditionally) plus the provisioning
   no-op (systemd-PATH `curl`) fixed; end-to-end host smoke green with
   transcripts (README "Try it in a VM", ledger (k)/(l)).
8. ~~**Next release tag cadence:** the flake-parts migration sits in
   CHANGELOG [Unreleased] - cut a fast `v0.3.1` so SystemNix can bump
   and dedupe early, or batch it into the next feature release? Gates
   the SystemNix pin advance (TODO_LIST).~~ RESOLVED 2026-09-17: `v0.3.1`
   cut (git tag exists; CHANGELOG updated). The SystemNix pin advance is
   now unblocked - actionable work item in TODO_LIST.
9. **Store-doctrine trio (2026-10-25 advisory, unanswered):** (a) cluster
   horizon - is multi-node Stalwart ever planned, or is single-host the
   permanent shape (decides tracked cluster-store decision vs a one-line
   doctrine note); (b) backup-doctrine ownership - do the store-backup
   mechanics (subvolume layout, CoW flag, snapshot + restore-drill
   procedure) belong in THIS flake's runbook or exclusively in SystemNix
   consumer docs; (c) durability - should the advisory's store/cluster/
   snapshot claims be verified against upstream docs and pinned (ledger
   rows), or stay one-off Q&A? Full reasoning: the 2026-10-25 advisory
   report (archived corridor).
10. **A4 residuals (2026-10-31 dnsmasq scope-split transcript, owner
    taste):** (a) both test headers now call `server = ["10.0.2.3"]` a
    dead end - REMOVE the lines entirely (config change + full e2e
    re-run to prove dnsmasq behaves with zero upstreams) or keep them
    labelled (current state)? (b) keep the framework datum local-only
    (current call) or prepare a minimal upstream repro (stock two-node
    nixpkgs VM test querying 10.0.2.3) for a nixpkgs/discourse note?
    Transcript: `docs/probes/2026-10-31-dnsmasq-forward/`.
11. **Release `v0.6.0` (owner):** CHANGELOG cut, annotated tag, GitHub
    release - parked by the whole 2026-12-03 corridor (06-51 g/1, 11-13
    f/33, 15-50 f/22, 16-33 f/25, 20-32 f/24). Inputs: the docs-gates
    corpus green (2026-12-03 docs-health pass), the pushed-master CI
    green (run 47183870003 on `84e1cc6`), and the timing call vs the
    pbx-artmann 0.16 -> 1.x migration.
12. **BuildFlow fleet posture (owner, from the 2026-12-03 dprint
    incident):** (a) should session-start `buildflow --fix` hooks go
    detect-only fleet-wide or require a green previous run; (b) should
    BuildFlow REFUSE a formatter `--fix` whose FileContract would touch
    files outside the repo's declared excludes; (c) may a proven fix
    reinstall the profile without explicit approval?
    (16-58 report f/23-f/24 + g/2-g/3.)
