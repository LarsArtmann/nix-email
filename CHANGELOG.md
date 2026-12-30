# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/),
and this project adheres to [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added

- `stalwart-upgrade-e2e` check (2026-12-30): the in-place 1.x upgrade
  rehearsal, one VM. It boots the previous server line (the pin's
  `stalwart_1`, 1.2.4), stores a needle mail, then switches to the
  vendored train with `switch-to-configuration switch` on a
  specialisation of the booted system (the 2026-10-17 lesson: a
  foreign toplevel stops `backdoor.service` and wedges the driver).
  Proven on the first run: the 1.4.0 binary opens the store 1.2.4
  wrote (the store directory keeps its inode); the password and the
  stored mail survive over IMAP; the switch re-runs the changed plan
  (12 updated, 1 created) and a further apply stays green; without the
  role one-shot the roles keep their 1.2.4 permissions (`System
  Administrator` 437, `Group` 241, `User` 263) and ONE restart with
  `STALWART_UPDATE_ROLE_PERMISSIONS=true` brings them to 480 / 276 /
  298, the counts a migrated store ends with. The test refuses to
  evaluate once the pin's line is not the older one. The IMAP
  wait-probe it needed is one canonical copy in tests/common.nix
  since this change (`imapWait`); the migration rehearsal's
  derivation is byte-identical before and after the move.
- `services.mail-facts` gains two optional settings, and the receiver's
  invocation contract four optional names (2026-12-30). `apiKeyFile`
  loads the Query API's bearer token as the systemd credential `api-key`
  and sets `MAIL_FACTS_API_KEY_FILE` (the service's ADR 0003: `/v1` then
  requires that token; unset, the name is not set and `/v1` stays open,
  safe only on the loopback). `stalwart.enable` lets the service's
  self-checks (the counter check and the reconciler) read this server's
  management API with the admin account's Basic credentials:
  `MAIL_FACTS_STALWART_URL` (default `http://` plus
  `services.mail-server.httpBind`), `MAIL_FACTS_STALWART_USER` (default
  `services.mail-server.admin.username`) and
  `MAIL_FACTS_STALWART_PASSWORD_FILE` (credential `stalwart-password`,
  the unit's own copy of the admin password: the server's copy is
  private to the stalwart unit). Enabling it switches
  `services.mail-server.metrics.enable` on by default (the server serves
  the counters only there); Stalwart access without a password file, or
  with that option forced to `false`, is an eval error. The five
  always-set names, the hardening set and the VM stub are unchanged.
  Pinned by `tests/mail-facts-eval.nix` (the exact name count per
  configuration, both new refusals). README: "Module:
  `services.mail-facts`".
- `services.mail-server.deliveryTracking.webhook` (2026-12-23, plan
  tasks T05 and T06 of the honest e-mail tracking plan): the wrapper
  always renders the server's `WebHook` tracer beside the Journal tracer,
  as an `upsert` on `url` (never a `create`, which adds a row per apply,
  nor a `reconcile`, which would destroy a consumer's own webhook) -
  nineteen explicitly named events, level `debug`, `lossy = false`,
  posted to `http://127.0.0.1:<port>/hooks/stalwart` (default 8098) and
  signed with an HMAC key fed from `secretFile` as a systemd credential
  (the store holds only the credential path). Off by default: `enable =
  true` needs `secretFile` and a 1.x server (two wrapper assertions). The
  journal include set gains the two telemetry events;
  `telemetry.events-dropped` is version-gated, because v0.16.27 has no
  such variant and its plan validator refuses the name (the migrate tests
  caught the ungated list). Pinned by `tests/provision-plan-eval.nix`
  (posture, both server lines, a consumer's row surviving; each guard
  mutation-tested red) and by two store read-back subtests in
  `tests/stalwart-e2e.nix` (one row with a stable store id after a
  second apply; a consumer's row survives a third apply), green on
  0.16.27 and 1.2.4. The full gate is green and both consumers' contract
  checks pass against the changed plan. README ledger: "The wrapper's
  webhook tracer".
- `services.mail-facts` (2026-12-23, plan task T08 of the honest e-mail
  tracking plan): the wrapper's third NixOS module, the receiver module.
  It runs the `mail-facts` service as a system user over
  `/var/lib/mail-facts` (tmpfiles, `0700`) with the dmarc-monitor
  hardening set, under an invocation contract with one source
  (`modules/delivery-facts-contract.nix`: `mail-facts serve`, the five
  `MAIL_FACTS_*` environment names, sd_notify readiness). Enabling it
  switches the server's webhook tracer on with the same port and the
  same key file (one file, two systemd credentials); a tracer port or
  key the receiver does not serve is an eval error, and so are enabling
  without a package, without a key file, without a mail server on the
  host, or on a 0.16 server (the tracer it switches on is 1.x-only). The package has no default and this public flake holds no input
  for the private repository - the consumer supplies it. Pinned by
  `tests/mail-facts-eval.nix` and by `tests/mail-facts-e2e.nix`, a VM
  running the module against a stub receiver that verifies the HMAC
  signature: the server's signed batches reach a loopback receiver, and
  one local delivery arrives as five verified events under one queue id.
  The full gate is green and both consumers' contract checks pass
  against the changed module set. README ledger: "The receiver module".
- The tracker has its own repository since 2026-12-22 (plan task T07 of
  the honest e-mail tracking plan): `mail-facts`, private on the home
  Forgejo (`lars/mail-facts`, canonical) with a private GitHub twin,
  registered in the fleet inventory and listed in SystemNix's
  `forgejo.canonicalRepos`. It carries the stack record (`STACK.md`, the
  go-appkit preset, drift check at exit 0), the domain vocabulary (15
  stages, 6 gaps, 7 actions, the never-say column), a green package build
  on Go 1.27.5, green flake checks, a green BuildFlow gate and a green
  first Forgejo CI run. Nothing in this flake changes yet; the wrapper
  module is plan task T08. The plan report's seventh pass marks T07 done
  and reconciles its data-minimization list with decision D8: nothing is
  deleted, raw webhook bodies are kept seven days for replay.
- `docs/probes/2026-12-21-mail-facts/`: the phase 0 probes of the honest
  e-mail tracking plan, run on the demo VM against stalwart 1.2.4
  (2026-12-21). Four passes (webhook capture, queue read, submission
  replies, sender questions) settle ten ledger rows of the plan: seven
  confirmed, two refuted, one not reproduced. The facts the README
  ledger now carries ("What a message reports about itself"): one queue
  id in three spellings (hex in the reply, decimal `data.queueId` in
  every webhook event, the base32 numeral as the queue entry's registry
  `id`); signed webhook batches that mix messages; the bare
  `250 2.0.0 Message queued for delivery.` shared by the Sieve discard
  and the report-consumed path; `MtaStageAuth.mustMatchSender` refusing
  a return-path variant and a foreign sender with `501 5.5.4`; the
  queue read through JMAP `x:QueuedMessage`; retries at +120 s, then
  +300 s. The plan under `docs/planning/` gains a phase 0 section, task
  T28 (the sender allowance) and decision D9.
- `stalwart-migrate-1x-e2e` pins its own claim to the transcript and
  proves the 1.2.4 upgrade step (2026-12-14): a `versions` subtest
  asserts that the in-guest `stalwart --version` and
  `stalwart-migrate --version` dumps equal the versions the flake
  builds, and a `post-upgrade one-shot` subtest restarts the 1.x server
  ONCE with `STALWART_UPDATE_ROLE_PERMISSIONS=true` (a runtime drop-in
  under `/run/systemd/system/stalwart.service.d/`) on the store the
  tool just wrote: `System Administrator` goes from 435 to 437 enabled
  permissions - exactly `sysBrandingGet` + `sysBrandingUpdate` added,
  the other three default roles unchanged. `sysMessagingGateway*` (also
  named by the 1.2.4 instruction) is Enterprise-only in the schema, so
  it never applies to the OSS server. Dumps via
  `stalwart-cli query Role --json --fields description,enabledPermissions`
  (transcript: `docs/probes/2026-12-14-migrate-1x-rehearsal-1.2.4/`).
- `docs/probes/2026-12-14-demo-smoke-1.2.4/jmap_session_excerpt.py`: a
  one-command re-check of the InboxClean JMAP session shape against the
  demo VM (redirect chain, authenticated and anonymous session, core
  limits, `Mailbox/query` + `Email/query` shape); asserts the stable
  part, prints additive capabilities.

- `stalwart-migrate-1x-e2e` asserts the migrated roles (2026-12-04):
  the rehearsal dumps `query Role`, `query SpamFilterMaintenance` and
  the two `describe` outputs on the migrated store and requires
  `System Administrator`, `Tenant Administrator`, `Group` and `User` in
  the role dump (two green runs). `SpamFilterMaintenance` stays a dump
  without an assertion: cli 2.0.1 answers `unknown object`, and 1.2.2
  schedules the task at boot only when no `SpamRule` objects exist and
  no `spam_filter_rules_url` is set.
- Host-side DynamicUser cache proof (2026-12-03):
  `scripts/host-parsedmarc-ipdb-cache.py` reproduces the parsedmarc
  IP-database cache trap on the HOST: the vendored 11.3.0
  `_ip_db_cache_dir` runs inside `sudo systemd-run --quiet --pipe
  --wait --collect` transient units (`DynamicUser=yes`,
  `StateDirectory=parsedmarc-ipdbproof`, `CacheDirectory=parsedmarc`,
  `ProtectHome=yes`, `ProtectSystem=strict`, `PrivateTmp=yes`) in both
  directions. Without the pin the candidate is `/.cache/parsedmarc`
  (the DynamicUser synthesized passwd home is `/`) and the chosen dir
  is the temp fallback, so the IP database would re-download on every
  start; with `XDG_CACHE_HOME=/var/cache/parsedmarc` the cache dir
  resolves to `/var/cache/parsedmarc/parsedmarc` and is writable -
  the exact semantics the wrapper's
  `Environment = ["XDG_CACHE_HOME=%C/parsedmarc"]` pin buys
  (modules/dmarc-monitor.nix, eval-pinned in dmarc-eval). The parser
  closure is located with the same `nix-store -qR` walk as
  `scripts/host-parse-fixture.py`, over
  `packages.x86_64-linux.parsedmarc`. Verified live 2026-12-03 (both
  subtests PASS; transcript /tmp/ipdb-proof.log).
- All-latest train advance (2026-12-02/03): nixpkgs pin `fe132422` ->
  `c555305` (both locks move together - SystemNix's was already there).
  Vendored Stalwart moved to server **1.2.2** + webui **2.1.2** +
  spam-filter **3.0.5** and was re-based on the pin's own `stalwart_1`
  1.2.0 expression (vendored dir renamed `pkgs/stalwart_1_0` ->
  `pkgs/stalwart_1`, nixpkgs' real attr name); parsedmarc moved to
  **11.3.0** on the pin's mailsuite 2.3.7. Retired vendor copies:
  `pkgs/stalwart-cli-1_0` (the pin ships cli 2.0.1, which parses both
  schemas) and `pkgs/stalwart-migrate` (the pin ships 1.0.9, OSS
  build); `packages.stalwart-migrate` now re-exports the pin's. An
  eval-time assertion floors `services.stalwart.provision.package` at
  1.0.14 for 1.x servers (the "unknown variant `sieve`" failure class
  now fails at eval instead of at the first provision run). VM battery
  8/8 green on the new train 2026-12-03.
- `docs/DOMAIN_LANGUAGE.md`: terms "Consumer contract", "Vendor train",
  the 1.2.2 relay `auth` object, and the clock-aligned rate-limiter
  window (2026-12-03).
- Per-message delivery tracking (`services.mail-server.deliveryTracking`,
  default ON, 2026-11-10): 0.16 release builds ship NO default tracer -
  with zero provisioned `Tracer` objects the event stream drops before
  any subscriber sees it (source-proven at the pin,
  `telemetry.rs Tracers::parse`), which retro-explains the documented
  per-message journal silence (the 2026-10-17 quota probe; the 0.16.22
  and 0.16.26 level tables are identical - every lifecycle event is
  default `Info`). The wrapper now always reconciles ONE `Journal`
  Tracer (`match = "*"` - `x:Tracer` has no label property, so a
  matchOn-less reconcile is refused; scope `@type = Journal` keeps
  consumer Log/Otel tracers untouched; `enable = false` renders the
  tracer disabled in place, never stranded), include-scoped to the fate
  events at `info`: queue lifecycle (accepted / rescheduled / DSN /
  blob-not-found / overload), outbound outcomes (delivered / temp-fail /
  perm-fail classes / DSN / double-bounce), local ingest fates (inbox /
  Junk / duplicate / ingest-error). The trail is `journalctl -t
  stalwart` description lines (journald drops the tracer's mixed-case
  field names, host-proven - chronological correlation only). VM-proven
  2026-11-10: relay-e2e gained a delivery-trail subtest (queued ->
  delivered -> DSN -> completed, plus the deferral -> reschedule ->
  drain cycle) and the stalwart-e2e quota subtest re-pinned POSITIVELY -
  the over-quota fate is now journal-observable as `Message rescheduled
  for delivery`, closing the ledger gap. Eval contract
  (`provision-plan-eval`) pins the op shape and the disabled-still-
  rendered posture.
- Stalwart 1.x availability train (owner decision 2026-11-05, "all
  latest, ahead of nixpkgs"): vendored `packages.stalwart_1_0` = server
  1.0.3 + webui 2.0.5 + spam-filter 3.0.4, `packages.stalwart-cli-1_0`
  = 1.0.14 (the pin's cli 1.0.13 cannot parse the 1.x schema), and
  `packages.stalwart-migrate` = v1.0.6 - built WITHOUT its default
  `enterprise` feature, because the tool's own contract requires the
  tool edition to match the server edition and our server is the OSS
  build (round-4 rehearsal caught the default writing an
  enterprise-flavored store). The module DEFAULT stays 0.16: 1.0.0 is a
  hard store-migration boundary. The wrapper renders both dialects
  version-aware (`tlsImplicit` -> `implicitTls`,
  `MtaRouteRelay.address` -> `host`), pinned by the new
  `stalwart-e2e-v1` check (the full 20-subtest battery against the
  vendored 1.0.3) and proven a 0.16 no-op by a default-`stalwart-e2e`
  rerun. New check `stalwart-migrate-1x-e2e`: the two-node 0.16 -> 1.0
  migration REHEARSAL - a 0.16.26 node seeds a real store (provision +
  authenticated 587 needle mail), the stopped store travels as a tar,
  `prepare` runs interactively through a pty (`script -qec` +
  `yes "" | head -200`, all-recommended), `run --final --yes --owner`
  builds the v1 store offline, and the 1.0.3 server serves it with the
  0.16 password, the delivered mail, and a re-applied declarative plan
  - GREEN end to end 2026-11-06. The schema gate is the store's schema
  number (6 in both 0.16.26 and 0.16.27 - exact-match accepted), not
  the binary version; facts in the README ledger "Stalwart 1.x".
- parsedmarc 11.2.1 + mailsuite 2.3.4 vendored ahead of nixpkgs
  (2026-11-06): the wrapper default is now the vendored closure via the
  new `services.dmarc-monitor.package` option (the nixpkgs module has
  no package option and hardcodes `ExecStart = pkgs.parsedmarc`; the
  wrapper renders ExecStart with `mkForce` from its own option).
  Carries the STARTTLS-strip credential-leak fix
  (GHSA-3588-2mr7-vrcm, parsedmarc <= 11.2.0 / fixed via mailsuite
  2.3.4's plain-text auth refusal) plus the Maildir poison fix
  (GHSA-9jx3-p8wm-g8vw). REAL upstream contract change found and
  handled: mailsuite 2.3.3+'s `MaildirConnection` no longer bootstraps
  a bare maildir (`FileNotFoundError` on `cur/`), so the wrapper's
  tmpfiles now pre-create root + new/cur/tmp (four rules,
  recipient-owned 0700), eval-pinned in `dmarc-eval`. The README
  version lockstep derives the parsedmarc version from a NixOS-eval of
  the wrapper default (`deployedParsedmarc` hop, mirroring
  `deployedStalwart`), and `dmarc-eval` floors the DEPLOYED version at
  11.2 (the security-fix line). A pin advance shipping >= 11.2.1 +
  mailsuite >= 2.3.4 deletes the whole vendor tree (attr names match
  nixpkgs by design).
- README version lockstep check (`readme-version-lockstep`,
  2026-11-02): the status block's `Stalwart **x**` / `parsedmarc **y**`
  anchors are compared against the versions the flake actually builds,
  with the Stalwart value DERIVED from the wrapper module's own
  `services.stalwart.package` default (evaluated out of
  `modules/mail-server.nix`, so renaming the package attr cannot leave the
  check comparing a stale one) and `parsedmarc` from the wrapped attrs - no
  hand-written list. A pin advance that forgets the front door now fails
  `nix flake check` instead of shipping a README that advertises the
  previous pair. Scoped twice over: only the status block matters, and
  inside it only the first blockquote paragraph, so a dated verification
  note cannot smuggle a second version; every other `0.16.x` mention is
  history and a blanket textual check would fail on correct prose.
  Self-tested, ruff-clean under both the CI floor and ruff's default rules,
  and backed by `readme-version-lockstep-fires`, which plants a wrong
  version in a copy of the real README and fails if the check accepts it -
  both registered in `tests/check-expected.json` on both arches with README
  prose rows.
- Markdown anchor/Contents lint (`scripts/check-md-anchors.py`,
  2026-11-02): every in-file anchor must resolve to a heading and every
  level-2 heading must appear exactly once in a file's `## Contents`
  section. Anchors are recognised in all three markdown forms - inline
  `[x](#slug)`, reference definitions `[label]: #slug`, HTML
  `href="#slug"` - with percent-encoded destinations decoded and `## Contents`
  rows accepted as bulleted or ordered lists. Slugs follow
  the GitHub slugger including Unicode letters, marks and numbers
  (`Grüße & Maß` is `#grüße--maß`), with `-1`/`-2` duplicate suffixes; code
  fences and inline code spans ignored. Self-tested with a matrix of
  negative and positive cases (unicode in both directions, reference and
  HTML anchors, ordered-list TOCs, duplicate headings, table cells, fenced
  blocks, percent-encoding), wired
  into the CI markdown leg and the pre-push hook, because the README's TOC
  is the only navigation for a 1600-line file whose ledger stays put (C52)
  and the audit used to be an ad-hoc snippet that ran by hand. Seeded-defect
  probes on copies of the real README: a new `##` heading and a typo'd
  anchor each fail with a `file:line` offender.
- Continuous deliverability checks (`services.mail-server.deliverabilityChecks`,
  owner request 2026-10-30): a timer-driven probe unit
  (`mail-deliverability-probe.service`) running a stdlib-only Python probe -
  DNS MX/SPF/DMARC/DKIM, DNSBL listing per outbound IP (Spamhaus error
  answers classified WARNING, never "listed"), transport health on
  25/465/587/993 (STARTTLS/implicit TLS + SASL login when canary
  credentials are set), certificate expiry, and a round-trip canary that
  submits a token-unique mail on 587 and asserts IMAPS arrival within the
  SLO, distinguishing send-failure from delivery-timeout (MONITORING.md
  section 6). Emission-only by doctrine: exit code (for the consumer's
  onFailure -> push -> desktop path), `report.json` + pruned history, and
  a Prometheus textfile with per-check gauges plus the dead-man
  `mail_deliverability_probe_timestamp_seconds`. Alert ROUTING stays
  consumer-side; copy-paste wirings for Desktop/push, SigNoz, and Gatus
  live in docs/MONITORING.md section 8. The same derivation ships as the
  flake package/app `deliverability-probe` for vantage runs (the outside
  view; C29 dissolved). New check `deliverability-e2e`: full battery
  green on a real local DNS zone (MX/SPF/DMARC/DKIM + mock DNSBL) incl.
  round-trip canary and cleanup, the emission contract (textfile gauges,
  timer cadence, Persistent), and the negatives (DNSBL listing fails
  naming the zone; wrong canary credentials fail at phase=send).
- Docs-health full-corridor pass (2026-10-30): the 2026-10-23 -> 10-28
  status corridor re-read and verified against code; the eleven
  fully-resolved reports annotated inline (dated verdicts via
  annotate.go status-items; check-rows green per file before the move)
  and ARCHIVED with manifests, plus the exhausted Y-generation plan
  (Appendix R dispositions) in docs/planning/archived/; the two
  pbx-owner reports (10-19 12-17 + 10-20 14-19), the pbx-deferred
  10-23 docs-health report, and the active Z-plan stay live by design.
  Living-docs truth-up: the four DONE/STALE TODO rows deleted (v0.5.0
  released 2026-10-28, SystemNix pin premise superseded, C45 superseded,
  gh auth live again), the orphaned TODO rows folded back into their
  table, the FEATURES SystemNix row + 12-check set + CI currency
  corrected, the 2026-10-25 store-doctrine owner questions routed into
  ROADMAP (open question 9) and the exporter-hardening backlog into
  ROADMAP theme 6, and the red ruff-floor CI run (F841 x2 in the
  2026-10-29 CalDAV probe, run 40991974714) fixed (14934ac).
- Omega-execution pass (2026-10-31 -> 11-01): the do-now slice of the
  Omega-generation plan landed with both gates green - full `nix flake
  check` EXIT 0 (12-check x86_64 set, attrNames-verified against
  tests/check-expected.json) and `buildflow` EXIT 0 including the jscpd
  step UN-SKIPPED and green (jscpd honors its OWN `.jscpd.json` even
  where BuildFlow-level excludes are invisible to it:
  `ignore: ["**/docs/probes/**"]`, 11 frozen probe-transcript clones ->
  0, maintained surface still scanned). New: docs/DOMAIN_LANGUAGE.md
  (six bounded contexts, linked from README Development) and
  scripts/annotate-corridor.py (line-number verdict map -> emit-keys ->
  spec.tsv -> status-items, stream-sync asserted before zip, prose-line
  refusal, --self-test green). Exporter hardened: selftest asserts
  absolute body-link URLs, `--plain` byte-parity and exact frontmatter
  shapes, plus a `--check` drift mode verified both ways; C45's ADR
  flipped `proposed` -> `superseded` (resolved by events 2026-10-28).
  Truth-ups: README line-by-line re-verification (parsedmarc 11.0.2
  in-pin, stalwart-vandelay 1.0.12 IS in the pin - the old "not in
  nixpkgs" note was dead, C43/C45 sentences, junk-filing re-verified by
  the e2e GTUBE subtest, SSE verdict replaced with the 2026-10-26 probe
  facts, D7 dated banner), TELEMETRY.md's 0.15-era caveat RETIRED on a
  fresh 0.16.26 metrics re-verify (37-series HELP set identical to the
  0.16.22 transcription, `queue_rescheduled` lazily registered), and
  the relay/deliverability test headers now state the multi-node
  driver truth (no user-net NIC, 10.0.2.3 instantly unreachable, dig
  exit 9) with the three-run transcript in
  docs/probes/2026-10-31-dnsmasq-forward/ and a fresh 0.16.26 demo-VM
  smoke in docs/probes/2026-10-31-demo-smoke-01626/.
- Docs-health corridor pass (2026-11-01, the Omega plan's pre-committed
  E18): the 2026-10-30 -> 11-01 corridor annotated inline (233 verdicts:
  217 tool-applied via annotate-corridor.py + 16 house-grammar bullet
  strikes; check-rows green per file BEFORE and AFTER the dprint pass)
  and archived with manifests - the two 10-30 reports, the two 11-01
  reports, the exhausted Z-generation plan (closure banner + Appendix R
  dispositions), and the mailsuite STARTTLS draft (issue CLOSED
  upstream 2026-10-27 by their PR #67; C20 resolved by events in
  decision-batch). Kept live BY DESIGN: the pbx owners (12-17 + 14-19),
  the pbx-deferred 10-23 docs-health report, the sitting sheet, the
  EventCatalog publish plan, decision-batch, and the active Omega plan.
  Living docs truth-up: TODO_LIST re-dated (DONE reconcile-destroy row
  deleted; NEW rows: loaded-runner timeout audit + CI cache-throttle
  owner questions, dprint coverage gap, VM/debug tooling batch,
  deliverability probe backlog, TELEMETRY compression), AGENTS.md
  gained the rerun-triage clause (grep the whole failed log for
  non-infra errors before rerunning) and the alejandra-only `nix fmt`
  caution, CONTRIBUTING's VM-debug rules gained the test-driver
  errexit rule + the A4 shape-split truth-up, MONITORING row 2 gained
  the `queue_rescheduled` lazy-registration note, FEATURES/ROADMAP
  currency updated (CI green through run 41265954894; probe parked
  follow-ons line; open question 10 = A4 residuals; drift-alarm arm
  parked in theme 6), and the 02-29 h) addendum stamped with the final
  green CI run id.
- `deprecated-alias-lint` flake check (2026-11-01): fails when repo code
  names an attribute nixpkgs retires through `warnAlias`
  (`pkgs/top-level/aliases.nix`), because such an alias prints an
  evaluation warning on EVERY force - a bare alias in a wrapper default
  is a per-rebuild tax on every consumer while gate and deployment stay
  green. The checker (`scripts/check-deprecated-aliases.py`) parses the
  alias set from the SAME pin the build uses (`pkgs.path`), masks
  comments and string bodies while keeping `${...}` interpolations
  visible, covers dotted (`gnome2.gtkglext`) and nested
  (`intel-oneapi.base`) aliases, and self-tests both directions before
  scanning. Registered in `tests/check-expected.json` (both arches) and
  the README check list; run against the pre-fix tree it reports exactly
  `migration.nix:64` and the migrate-e2e fixture. Hardened 2026-11-02: a
  parse-yield floor (>= 150 aliases; the current pins ship 215/227) turns
  the reformat hazard - nixpkgs reindenting `aliases.nix` so the
  line-shape parser silently yields nothing - into a loud failure
  instead of a vacuous green; the floor is self-tested with a
  warnAlias-moved-to-its-own-line fixture.
- VM/debug tooling batch (2026-11-01/02): `scripts/demo-console.sh`
  mechanizes the FIFO-console recipe for the demo VM (session dir under
  /tmp, `sleep infinity` holder, hard timeout defaulting to 1800 s that
  kills the whole process group, orphan-QEMU sweep - the recipe is one
  wrong redirection away from a hung QEMU holding the demo-disk write
  lock); `scripts/demo-smoke.py` runs the 5-leg demo smoke in one
  command (anon JMAP, AUTH submission 587 STARTTLS+LOGIN, IMAPS needle
  round-trip, catch-all accept on 2525, strict 550 reject; creds/ports
  per the README quickstart); `scripts/vm-debug.sh` gained
  `--script-only` (prints the driver command line and SKIPS the GC-root
  build, which IS the VM test run) and `--check` (py_compile + the
  baked-in debug-rule lint), relocates /tmp script paths into the cache
  dir, rejects a path-like check name with a usage hint (flags before
  positionals - the arg-order faceplant class; `--self-test` pins the
  guard's classification), and generates its
  starter under `~/.cache/nix-email/vm-debug/`.
  Transcript: docs/probes/2026-11-01_demo-smoke-tooling/.
- Pre-push hook clean-tree guard (2026-11-02): every pre-push check
  verifies the WORKING TREE while `git push` ships the COMMITS - a
  daemon-swept dirty tree shipped a red master exactly that way (the
  dprint fix sat uncommitted while the raw-row commit pushed; run
  41372119515). The hook now refuses to run its suite when tracked
  files differ from HEAD (`git diff-index --quiet`), telling the
  pusher to commit/stash first.
- `.#ruff-floor` flake app (2026-11-02): the CI ruff error-floor step
  now evals straight to this flake's pinned ruff instead of
  `github:NixOS/nixpkgs/<rev>#ruff`, whose registry eval walk consumed
  the whole measured 10 s step budget (run 41265954894). Same rule
  floor (E4,E7,E9,F), identical binary to the devShell; the
  never-firing self-test fixture is kept.
- Deliverability probe battery extension (2026-11-02, the 2026-10-30
  f/6-25 residue): IPv6 in `--ips`/DNSBL/PTR (family-correct reverse
  notation - v4 octets, v6 exploded nibbles); certificate expiry on the
  25/587 STARTTLS legs (openssl `-starttls smtp`); per-check wall-clock
  budgets (`--check-timeout`, 300 s default, SIGALRM-enforced - a
  wedged check fails as a timeout instead of hanging the probe); an
  opt-in `metrics-endpoint` check (assert the `metrics.enable` URL
  serves exposition format) and `dmarc-sink-freshness` check (newest
  parsedmarc sink output younger than N hours, warning severity); the
  `canaryInbound` leg (unauthenticated :25 submission to the canary
  mailbox - the world-facing path; the recipient must EXIST first, the
  1 h directory negative-cache trap); and a distinct delivered-to-junk
  WARN verdict (INBOX searched first, Junk only on miss). The overall
  verdict now fails ONLY on CRITICAL-severity failures - the
  documented exit contract became code (a warning-severity FAIL like a
  stale DMARC sink surfaces in gauges without paging). Wrapper options:
  `deliverabilityChecks.canaryInbound/.metricsUrl/.dmarcSinkDirectory/
  .dmarcSinkMaxAgeHours`; the `enable = false` default is eval-pinned
  (module-import-eval). DIAGNOSES transcript-pinned in the e2e header:
  stalwart's own resolver (NOT the system one by default) sent
  sender-auth lookups into the test net's dead upstream for ~15 s per
  name (fixed: the node pins `DnsResolver` Custom -> its dnsmasq, which
  now has NO upstream so foreign names are refused instantly), and the
  boot Persistent-timer race double-ran the battery past upstream's
  built-in per-IP connection limiter (fixed: the test stops the timer;
  the probe's canary connects retry once on an instant disconnect -
  five rapid connections OK, the sixth closed, healthy again in 2 s).

- Text-gate fixtures, single-sourced (`scripts/selftest-docs-gates.sh`,
  2026-11-02): one script plants the defect each of the five text gates
  (table pipes, list markers, check-set drift, anchors/Contents, README
  versions) must reject and the clean input it must accept, and CI replays
  it with one `--only <gate>` selector per lint step instead of carrying
  four diverging copies of the same fixtures. 0.7 s, and it is what makes
  "the gate fires" a reproducible claim rather than a session memory.
- `docs/probes/README.md` (2026-11-02): an index of the ten probe
  directories with date, pin and verdict, because a transcript whose
  verdict lives only in a status report is one archive move away from
  being unfindable.
- CONTRIBUTING "Text gates" (2026-11-02): a table naming the failure class
  each of the seven text scripts owns, plus the python convention for new
  repo scripts, so "which lint fired" no longer needs archaeology.

### Changed

- CI runs as one job that carries its own package cache (2026-12-30,
  `.github/workflows/ci.yml`). The four vendored packages (Stalwart
  1.4.0, parsedmarc, stalwart-migrate, the deliverability probe) are in
  no public binary cache, so the job builds them ALONE first, writes
  their closures into a file binary cache inside the GitHub Actions
  cache (key: the lock, the flake wiring and the package expressions)
  and only then runs the fourteen fast steps and `nix flake check`
  (a 240-minute budget, never cancelled for a newer push). The warm
  path restores in 9 s and imports in 24 s. The import runs as root
  with `--no-check-sigs`, one package per call: the daemon refuses
  unsigned input-addressed paths from an untrusted client and drops
  that flag for it, so run `52664697200` restored the cache and still
  rebuilt for 51 minutes. Measured: a cold run compiles for 64 minutes
  (`52644044904`), a warm run finishes the whole job in 15 min 35 s
  (`52694993876`). The `warm-cache` job and the FlakeHub cache step
  are gone.
- The pre-push hook lints Python with CI's own command (2026-12-29,
  `.githooks/pre-push`): the ruff floor (`--select E4,E7,E9,F`) over
  the tracked Python files runs before a push once `core.hooksPath`
  points at `.githooks` (one owner command; this clone is still
  without it). `SECURITY.md` names the supported lines (`master` and
  v0.5.0) and the C44 secret gap, and `.ignore` keeps the three
  archived corridors out of every ripgrep-based tool.
- Pin advance and vendor-train advance (2026-12-28): the nixpkgs input
  moves `c555305` -> `23bf3288` (NixOS `27.05.20261216.23bf3288`;
  SystemNix's lock has carried that rev since 2026-12-17, so the pairing
  doctrine holds again). `packages.stalwart_1` moves from server
  **1.2.4** + webui **2.2.0** to server **1.4.0** + webui **2.3.1**
  (spam-filter **3.0.8**; the provisioning CLI stays the pin's
  `stalwart-cli` 2.0.1; parsedmarc 11.3.0 / mailsuite 2.3.7 unchanged).
  The 1.4.0 hashes were derived, not taken (nixpkgs master carried only
  1.3.2: the source via `nix flake prefetch`, `cargoHash` via a
  fake-hash build), and the server now builds on `rustPackages_1_100`
  (rustc 1.100.0, in the pin's binary cache) because v1.4.0's
  `smallvec 2.0.0` requires rustc 1.100 and cargo refuses the pin's
  default 1.99.1. `packages.stalwart-migrate` moves to **1.2.0**: it
  "writes stores for Stalwart v1.3.1, which it now requires" (the pin
  ships 1.1.0). What changes for a consumer: nothing in the rendered
  plan (`MtaRouteRelay` is identical between the v1.2.4 and v1.4.0
  tags, the registry schema only grew, and the plan validator accepted
  every wrapper plan), plus these ride-alongs: (1) every store created
  before 1.4.0 needs ONE restart with
  `STALWART_UPDATE_ROLE_PERMISSIONS=true` to add the calendar-link
  permissions - VM-proven on a store written by stalwart-migrate 1.2.0
  (`tests/stalwart-migrate-1x-e2e`: System Administrator 475 -> 480,
  Group 270 -> 276, User 292 -> 298, Tenant Administrator unchanged);
  (2) since 1.3.1 unauthenticated mail without a `From` header is
  refused at DATA (`550 5.7.1 Missing author address in From header.`)
  - `scripts/demo-smoke.py` found it (its catch-all leg sent such a
  message), now sends a valid one and asserts the refusal as a sixth
  leg; (3) since 1.3.0 the OpenID Connect `trustedProvider` and the
  calendar `httpRsvpUrl` settings are gone (consumer-layer concerns,
  never rendered here); (4) a request without credentials counts as
  `stalwart_auth_credentials_required_total` instead of
  `stalwart_auth_failed_total`, so `auth.failed` alerts may need
  re-basing (docs/MONITORING.md). Verified on the train: the eleven
  eval-only checks, the VM battery 9/9, the five consumer contracts
  (SystemNix + pbx-artmann, override input) and the demo-VM drills
  (six-leg smoke, CardDAV 17/18 baseline, 46-series metrics dump, JMAP
  session shape unchanged; transcripts under
  `docs/probes/2026-12-28-demo-smoke-1.4.0/` and
  `docs/probes/2026-12-28-migrate-1x-rehearsal-1.4.0/`). README ledger:
  "The vendored train", "1.2.4 -> 1.4.0 delta".
- Vendor-train advance (2026-12-13/14), nixpkgs pin unchanged
  (`c555305`, pairing doctrine with SystemNix's lock): `packages.stalwart_1`
  moves from server **1.2.2** + webui **2.1.2** to server **1.2.4** +
  webui **2.2.0** (nixpkgs master's own hashes; spam-filter stays
  **3.0.5**, the provisioning CLI stays the pin's `stalwart-cli` 2.0.1,
  parsedmarc 11.3.0 / mailsuite 2.3.7 and flake-parts were already at
  their latest). 1.2.4 REQUIRES webui 2.2.0. `packages.stalwart-migrate`
  is VENDORED again at **1.1.0** (`pkgs/stalwart-migrate/`, nixpkgs
  master's expression with the `passthru` self-reference dropped): 1.1.0
  "writes stores for Stalwart v1.2.3, which it now requires", and it is
  the tool that matches the server train (the pin still ships 1.0.9).
  What changes for a consumer: nothing in the rendered plan
  (`MtaRouteRelay` is identical between the v1.2.2 and v1.2.4 tags; the
  renamed properties are outside the wrapper's vocabulary), plus ONE
  post-upgrade action for every store created by an earlier version -
  restart once with `STALWART_UPDATE_ROLE_PERMISSIONS=true` so the
  default Administrator role gains `sysBrandingGet` and
  `sysBrandingUpdate` (435 -> 437 enabled permissions, VM-proven;
  `sysMessagingGateway*`, also named by the upstream instruction, is
  Enterprise-only and never applies to the OSS server - README ledger
  "1.2.2 -> 1.2.4 delta").
  Verified: this tree's eval checks, SystemNix's `nix-email-contract`
  and pbx-artmann's four `nix-email-contract*` checks green against
  this tree (override input); the VM battery 8/8 on 1.2.4 (the first
  `stalwart-relay-e2e` run timed out in `stalwart-provision` during a
  host IO-storm trip of the memory guard - guest stalls of 35-45 s
  between unit start and first log line - and was green on the re-run
  with the identical closure); demo smoke (5/5), CardDAV probe (17/18,
  baseline), telemetry inventory (41 series, no diff) and JMAP session
  shape (5/5) re-taken
  (`docs/probes/2026-12-14-demo-smoke-1.2.4/`); the 0.16 -> 1.2.4
  migration rehearsal with the vendored tool 1.1.0, including the
  role-permission one-shot
  (`docs/probes/2026-12-14-migrate-1x-rehearsal-1.2.4/`). NOT
  re-vendored: the Stalwart module (nixpkgs PR #552103 was rewritten on
  2026-11-30 with a consumer-breaking `provision.url` -> `urls` rename;
  owner decision, TODO_LIST drift row). CI: `flakehub-cache-action`
  v3.24.5 -> v3.25.0 (tag -> SHA re-verified 2026-12-13).
- Docs pass (2026-12-03/04): `AGENTS.md` trimmed from 479 to 219 lines -
  the long-form rules (wrapper-change rules, the DynamicUser/XDG trap,
  VM debug loops incl. a host sandbox probe recipe, gate mechanics,
  formatting and text-gate traps) moved to `CONTRIBUTING.md` with
  one-line pointers left behind. `docs/THREAT_MODEL.md` records the
  parsedmarc cache dir as a new writable path for the unit, and the
  README dmarc-monitor section documents `CacheDirectory` beside
  `StateDirectory`.
- CI workflow token is read-only (`permissions: contents: read` in
  ci.yml, 2026-12-03): the workflow never publishes; satisfies the fleet
  CI policy schema (BuildFlow `cue-vet`).
- Relay credentials follow the server version (2026-12-02): Stalwart
  1.2.2 replaced the flat `authUsername`/`authSecret` pair of
  `MtaRouteRelay` with a tagged `auth` object (`None`, `Basic`,
  `OAuthToken`, `OAuthClient`; source: `crates/registry/src/schema/
  structs.rs`, diffed v1.2.1 -> v1.2.2). The wrapper renders
  `auth = { "@type" = "Basic"; username; secret = { File, filePath } }`
  for >= 1.2.2 and the flat pair before it; a relay without credentials
  emits no `auth` key. Pinned by `stalwart-relay-e2e` for both branches.
  CONSUMER FALLOUT: tests that assert the flat fields break on the
  switch (SystemNix's `tests/test-nix-email.nix`; handed off).
- `.config/metadata.yaml` is dprint-excluded (2026-12-02): the fleet's
  project-meta tool rewrites it with 4-space sequence indents, which
  kept the CI "Enforce formatting" step red 2026-11-19 to 2026-12-02.
- The wrapper's default Stalwart is the vendored **1.0.3** line
  (`pkgs/stalwart_1_0`; owner decision 2026-11-15, superseding the
  "default stays 0.16" posture of the all-latest train). HARD STORE
  BOUNDARY: a 1.x binary panics on a pre-1.0 store - run the
  0.16 -> 1.0 migration (`stalwart-migrate` v1.0.6, rehearsed green by
  `stalwart-migrate-1x-e2e` on 2026-11-06) BEFORE switching a live
  host, or pin `services.stalwart.package = pkgs.stalwart_0_16`
  (0.16.26) until migrated; both migrate e2es now pin their 0.16
  seeding nodes so the flip cannot dissolve them. Bulwark pairing
  holds (Stalwart 1.0 needs Bulwark >= 1.18.0; the fleet ships
  1.20.0). Provisioning rides the vendored 1.0.14 CLI (the pin's
  1.0.13 cannot parse the 1.x schema); listeners/relay render the 1.x
  plan keys (`implicitTls`, `host`), and the metrics series names gain
  the OpenMetrics `stalwart_` prefix + `_total` suffix on 1.x. The
  0.16 -> 1.0 migration runbook gains an orphan-purge step
  (VM-transcribed 2026-11-15): the migrated Tracer row rides a new
  opaque id and 1.x enforces "Only one journal tracer is allowed" at
  reload, so provisioned Tracers are deleted via the CLI before the
  plan applies - rehearsed as the `orphan purge` subtest in
  `stalwart-migrate-1x-e2e`. The
  wrapper's delivery-trail tracer renders `level = "debug"` on 1.x:
  1.0.3's trc `level()` table dropped the explicit Info arms for
  `delivery.completed`/`delivery.dsn-success` (they default to Debug;
  0.16.26 carried both as Info - source-settled at both tags
  2026-11-15), so an info-level tracer silently skipped those two fate
  lines; `eventsPolicy = include` keeps the journal volume
  fate-focused on both lines. The relay e2e's eval asserts and metrics
  grep are dialect-aware accordingly.

- Consumer-webmail version contract re-verified against primary sources
  (2026-11-05): Bulwark (the C34 non-goal webmail on the consumer host)
  upstream is at 1.20.0 (2026-11-03) while nixpkgs ships 1.14.2 with the
  open bump PR #574920 targeting 1.19.1 and `stalwart_1_0` 1.0.0 packaged
  with NO module. The README ledger's Bulwark bullet now carries the
  pairing contract (Bulwark needs Stalwart >= 0.16.6; Stalwart 1.0 needs
  Bulwark >= 1.18.0 - so a future `stalwart_1_0` pin advance must ride a
  deployed Bulwark >= 1.18.0) and TODO_LIST gained the release-train
  watch row (BLOCKED on #574920). The deployed 1.20.0 + the ten-plugin
  re-survey themselves live in pbx-artmann's host overlay, not here.
- Documentation truth sweep (2026-11-02): SECURITY.md claimed "all changes
  are code-reviewed before merge" and "automated security scanning runs in
  CI" - neither is true here (the commit daemon lands on master with branch
  protection bypassed per C18, and `vulnix` is disabled fleet-wide), so the
  policy now describes the real posture (the gate, the pinned rev,
  Dependabot for Actions, hand-tracked upstream CVEs) and keeps its existing
  48 h / 72 h / 90 day SLA. GitHub repo metadata: About text was already
  accurate; topics gained `jmap` and `carddav`. The mechanization queue
  (`docs/planning/2026-11-02_06-55_mechanization-queue.md`) prices six
  automation proposals: three landed (the status-report scope line in the
  SKILLS repo, the SECURITY.md correction, the topic refresh), one is
  closed NO-GO (external link checker), and the remaining two carry a
  recommendation not to build. TODO_LIST gained three residue rows and no
  more: every other item from the 06-04 report was closed in-session.
- Living-docs truth pass (2026-11-02): FEATURES.md's backup row claimed
  `stalwart-vandelay` is absent from the pinned nixpkgs (it has been in
  since fe132422 at 1.0.12, eval-verified 2026-10-31 - only the live-store
  compare remains), its check-gate row restated a check count that had
  already rotted (13) and now names the checks and points at
  `tests/check-expected.json` as the single count source, and both CI rows
  now list the new anchor/Contents lint step and the latest verified green
  run. The 2026-11-02 05-44 status report's README line references were
  replaced with section names - the numbers rotted within the hour they
  were written, which is the report's own lesson applied.
- README claim hygiene (2026-11-02): the Non-goals paragraph's competitor
  judgement (Mailcow/Mailu "Docker-first, heavy") now carries its
  assessment date and says it was not re-measured, instead of reading like
  a timeless benchmark. The upstream-issue claims were re-checked live:
  NixOS/nixpkgs#563651 and #563777 are still OPEN (0 comments), #563652 is
  OPEN with its last comment 2026-09-18 (the README's "no further
  movement" holds), mjs/imapclient#662 is CLOSED and #663 MERGED - all as
  the README states. No stale number had to be dropped otherwise; the
  Stalwart memory figure the todo item expected is no longer in the file.
  Verdict on a scheduled external-link checker: NO-GO - the README carries
  16 link-shaped strings across 7 hosts, 9 of them GitHub issues already
  covered by the state re-check above, so a lychee workflow would add CI
  surface for near-zero signal (recorded in the mechanization queue).
- README verification date (2026-11-02): the top status block now states
  what was re-verified against this tree and the pin (every module option
  name, the migration marker/port/dump paths, the runbook package versions
  via `nix eval` on the lock, the demo port table against its `demo-eval`
  contract, the catalog exporter selftest, every cited `docs/probes/`
  path) and, just as explicitly, what was NOT (the Hetzner port-block
  policy, the upstream 0.16.23-0.16.26 delta details, JMAP behavior -
  still transcript-pinned to 0.16.22). The catalog paragraph's ADR count
  was wrong ("seven" for eight) and is now count-free so it cannot rot
  again.
- README front-door rework (2026-11-02): the 28-line STATUS banner became
  a five-line status block (the pin facts it carried are already in this
  file), a `## Contents` index now lists every section, and the demo VM
  section moved from a subsection of Development to
  `## Quickstart: try it in a VM` near the top - the first runnable
  command sits 19 lines in instead of ~825. The SystemNix section lost
  its stale "planned shape" label and gained a complete flake-input +
  `nixosModules.default` consumption snippet; LICENSE, Security and
  Contributing landed as footer sections; the 0.16.22 -> 0.16.26 delta
  table's split heading and the stale "`nix fmt` is alejandra only"
  claim were fixed. The verified-facts ledger STAYS in this README:
  owner decision C52 (README-as-ledger, ratified 2026-10-23) rejected
  the `docs/LEDGER.md` move, so only its discoverability changed.
- docs/TELEMETRY.md 0.15-era compression (2026-11-01): the operative
  truth now leads - the 2026-10-31 D8 re-verify of the 0.16.26 binary
  (37-series HELP set identical to the 0.16.22 transcription,
  `queue_rescheduled` lazily registered) - with the four dated
  0.15-era update notes collapsed into one History paragraph; the
  section-8 checklist item fixed (was "pinned 0.15.5") and the
  section-9 caveat resolved.
- Unified the flake formatter (2026-11-01): `nix fmt` is now a wrapper
  that runs alejandra on `.nix` and dprint on json/yaml/markdown/
  dockerfile, so `nix fmt -- . --check` - the CI and pre-push gate
  line - covers BOTH toolchains. Previously the gate was alejandra-only
  and markdown shipped un-dprint-checked unless a session remembered
  `nix develop -c dprint fmt` (nine files reflowed at the 2026-11-01
  closeout). Negative-tested: a deliberately unformatted markdown file
  fails the check and is fixed by `nix fmt`; alejandra behavior
  unchanged.

### Fixed

- Origin CI is green again (2026-12-30): runs `52664697200` and
  `52694993876` passed the `nix flake check` job. Twenty-five runs had
  failed or been cancelled since `47811508495` (2026-12-07); the run
  on `0240496` that earlier notes called the last success was
  cancelled after 55 minutes (its one green check was Dependabot).
- `tests/stalwart-e2e.nix` waits for the boot-time `stalwart-provision`
  unit before it restarts it (2026-12-30, `e657e10`). Ports 25 and
  8080 are built-in listeners and answered while the boot-time apply
  was still running; the restart killed that apply, and the apply
  after the kill converged on 2026-12-29 but failed on 2026-12-30 on
  ``Account: create failed for `user1`: Primary key violation`` (run
  `52644044904`). Transcripts and the open wrapper question:
  `docs/probes/2026-12-30-ci-interrupted-apply/`, TODO_LIST
  "Interrupted apply".
- `scripts/demo-console.sh` ends with the VM runner instead of outliving
  it (2026-12-21): the runner now reads the console FIFO directly, where
  the former `cat fifo | runner` pipeline kept running while the holder
  held the FIFO, so a `poweroff` idled to the timeout (2026-12-14) and a
  QEMU that died at start did too. Verified live: a QEMU killed by the
  host's `LD_LIBRARY_PATH` ends the session at once (rc 127), a normal
  boot takes console input and ends on `poweroff` (rc 0), and the hard
  timeout still kills the VM. The two host facts behind it (a pipewire
  JACK library in `LD_LIBRARY_PATH`, a starved host) are in CONTRIBUTING
  "VM debug loops".
- Two README ledger bullets rendered as a nested blockquote (2026-12-14):
  "The vendored train" and the parsedmarc pin-advance note each carried a
  wrapped line that began with `>=`, which dprint reads as a blockquote
  and answers by prefixing the rest of the item with `> ` (in the tree
  since before 2026-12-07). Both bullets are re-wrapped with the
  comparison inside the line, `scripts/check-md-list-markers.sh` now
  fails on an indented line that starts with `>`/`>=` (two planted
  defects in `scripts/selftest-docs-gates.sh`; it reports 11 offenders
  on the pre-fix README and 0 on the fixed one), and the prose-wrap
  rules in CONTRIBUTING and AGENTS name the `>` shape.
- `scripts/demo-console.sh` idled to its timeout after a guest
  `poweroff` (2026-12-14): QEMU and `run-demo-vm` exit, but the `cat`
  feeder stays blocked on the FIFO while the holder keeps it open, so
  the session never ended by itself - and a session that idled to its
  deadline ran the orphan sweep, whose `pkill` could kill the NEXT
  session's VM. The wait loop now drops the holder once QEMU has been
  seen and is gone (live-tested: the session ended 15 s after
  `poweroff`, rc 0).
- `tests/dmarc-eval.nix` cache pins could not fail with their own
  message (2026-12-04): the two 2026-12-03 assertions read
  `unit.Environment` and `unit.CacheDirectory` strictly, so deleting
  either line died with `attribute 'Environment' missing` before the
  assertion could speak. Both read through `or` defaults now and the
  assertions own the throw; the negative proof (remove one line in a
  scratch eval, expect the assertion message) was run for each.
- `buildflow --fix` reformatted 22 frozen reports (2026-12-03): the
  archive freeze is `dprint.json` `excludes` only, and BuildFlow's
  `dprint-format` step handed dprint a RELOCATED copy of the config
  (under `~/.cache/buildflow/`), where dprint resolves `excludes`
  against the config file's directory - they were dead (BuildFlow
  gotcha #320). Contained by skipping the step in `.buildflow.yml`, the
  22 files restored byte-identical from the commit before the reformat,
  the step re-enabled once BuildFlow `6f8356a6` ran the repository
  config IN PLACE (only the plugin list overridden; differential proof
  on a scratch clone: the old binary reports the 22 files, the fixed
  one passes with `git status` clean). The contain-first recipe lives
  in CONTRIBUTING "Formatting gate".
- `nix run .#vm` dead on every boot when the demo disk held a Stalwart
  pre-1.0 store (2026-12-04, guest-journal root cause): the 1.x server
  refuses such a store and `stalwart-provision` timed out after 3 minutes
  with nothing listening. The `vm` app now stamps the disk with the
  Stalwart major version (`stalwart-major` beside it) and moves a disk
  from another series aside instead of booting it (`demo-disk-prepare`
  app, shared by `scripts/demo-console.sh`, which also now uses the same
  cache disk as `nix run .#vm` instead of `./demo.qcow2` in the repo
  root).
- 36 buildflow ruff findings across five Python files (2026-12-04,
  commit 750611c + follow-up): executable bits on four shebang scripts
  (EXE001), percent format to f-strings (UP031), explicit `check=False`
  on `subprocess.run` (PLW1510), merged `with` blocks (SIM117),
  `startswith` tuples (PIE810) and justified `BLE001` noqa on the
  reporting-only demo smoke. The SIM115 rewrite in
  `scripts/annotate-corridor.py` was corrected to split on `\n` only
  (`splitlines` would have shifted `path:lineno` verdicts on `\x85` /
  `\u2028`). Root cause of the "sudden" findings: a buildflow
  result-cache replay hid an old finding set - recorded in
  CONTRIBUTING "Two-layer ruff policy".
- parsedmarc re-downloaded its IP database on every start (2026-12-03,
  host-reproduced under the unit's exact sandbox): a DynamicUser unit has
  no `HOME`/`XDG_CACHE_HOME`, so parsedmarc 11.3.0 picked
  `/.cache/parsedmarc`, which is read-only under `ProtectSystem=strict`,
  and fell back to a per-run temp dir with a warning. The wrapper now
  sets `CacheDirectory = parsedmarc` and
  `Environment = XDG_CACHE_HOME=%C/parsedmarc`; `dmarc-eval` pins both,
  `parsedmarc-e2e` gains a cache-dir shape subtest. Units running
  `general.offline = true` never downloaded and are unaffected.
- `stalwart-e2e` / `stalwart-e2e-v1` "wrapper rate limiter trips at
  runtime" was a wall-clock flake (root-caused 2026-12-03 from CI run
  47112189601): Stalwart's rate window is CLOCK-ALIGNED
  (`crates/store/src/dispatch/lookup.rs` `RateWindow::new` - the bucket
  key carries `now / period`), so a 3/1m bucket refills at every
  wall-clock :00. A burst that straddles a minute boundary refilled for
  the "still gated after 2 s" probe (about 4% per run; the 2026-10-19
  single-observation flake is the same class). The subtest now parks
  the VM in the first half of a minute before the burst.
- `stalwart-bind-e2e` asserted on CLI 1.x prose (2026-12-03): stalwart-cli
  2.0.1 prints `✓ Upserted Certificate (1 object)` (sentence case);
  the grep is case-insensitive now. Rule added to AGENTS.md: on a CLI
  major bump, grep every test for assertions on CLI output BEFORE the
  VM battery.
- `tests/module-import-eval.nix` trip checks were presence-only and
  could never fire (2026-12-02): `config.assertions` is the raw list
  (every assertion sits in it, passing or not). All trip checks are
  truth-based now, plus new pins: a planted cli 1.0.13 trips the floor,
  the default eval has no failing wrapper assertion, and a disabled
  stack stays lazy (throw-probe).
- 24 `stalwart is currently pinned to 0.15.5` warnings per SystemNix
  flake check (2026-12-02): the vendored module's migration assertions
  read `cfg.package.version` even with the stack disabled; gated on
  `cfg.enable &&` (local delta vs upstream PR #552103).
- `nix fmt` died outside the repository root (2026-11-02): the unified
  wrapper hands its non-`.nix` paths to dprint, which discovers
  `dprint.json` from the CWD, so BuildFlow's `nix-fmt` step - which copies
  the `.nix` files into a temp dir and calls `nix fmt` there - failed with
  "No config file found ..." and a follow-up "path ... does not exist"
  when the wrapper tried to pin the config by store path. The wrapper now
  skips the dprint half with a note when the CWD has no `dprint.json`
  (those runs are alejandra-only by construction; the repo-root gate line
  always has the config) and BuildFlow passes again.
- Stalwart migration default warned on every consumer rebuild
  (2026-11-01): `services.stalwart.migrateFrom015.package` defaulted to
  `pkgs.stalwart`, which is a `warnAlias` on 0.16-era nixpkgs, so each
  pbx-artmann `nixos-rebuild switch` printed "`stalwart` is currently
  pinned to `0.15.5`" although the deployed server was already
  `stalwart_0_16` (0.16.27 at the pbx pin) and both the gate and the
  host were healthy. The default (and the migrate-e2e fixture) now name
  the versioned `stalwart_0_15`; the migration script's derivation is
  byte-identical, verified by evaluating the pbx toplevel before and
  after.
- `stalwart-bind-e2e` guarded-node flake (2026-10-28, caught by the
  v0.5.0 tag CI): the subtest shortened `stalwart-provision`'s
  `TimeoutStartSec` to 20 s, but on a loaded CI runner a mid-boot guest
  stall can exceed that before the identity check emits its NAMED
  refusal - the unit then dies a bare systemd timeout and the subtest
  fails on a missing line (two consecutive tag-run reds while the same
  derivation ran green locally; the master run of the same commit was a
  cache hit and never executed the check). Ceiling raised to 60 s: the
  refusal still lands in 10-20 s, the driver-side wait still bounds the
  test at 120 s. Included in the re-tagged v0.5.0 (the original tag was
  moved BEFORE the release was published - never after).

- `parsedmarc-e2e` loaded-runner flake (2026-11-01, caught by CI on
  the docs-corridor closeout): the five report-arrival
  `wait_until_succeeds` waits bounded the parse pipeline at 120 s -
  healthy parses take ~9 s, but on a runner whose Magic Nix Cache was
  throttled by the GitHub cache API (ResourceExhausted -> the run
  builds its closures un-cached) the IMAPS-993 variant's report blew
  the cap. All five waits raised to 300 s with the incident recorded
  at the first site - the same class as the `stalwart-bind-e2e`
  TimeoutStartSec lesson: timeouts sized for a healthy runner are
  latent flakes.

## [0.5.0] - 2026-10-28

### Added

- `stalwart-cpu-preflight.service` (owner verdict 2026-10-28 "handle now"):
  a boot-time oneshot on x86_64 that verifies the glibc x86-64-v2 flag set
  (cx16, lahf_lm, popcnt, pni/SSE3, sse4_1, sse4_2, ssse3) BEFORE
  `stalwart.service` starts (Before= + RequiredBy=), so a pre-v2 host gets
  a named-flags refusal instead of a bare SIGILL from the 0.16.26 binary
  (the fe132422 pin advance made the v2 requirement live for every real
  host rebuild). Lives in the wrapper so ALL consumers inherit it
  (SystemNix's wrapper module, pbx's direct import, the demo); aarch64
  skips. Live-caught and fixed on the demo VM during development:
  /proc/cpuinfo names SSE3 as `pni` (the substring "sse3" only ever
  appears inside "ssse3" - a naive token check false-fires and blocks the
  stack on perfectly capable hardware).
- ARF ingest subtest in `stalwart-e2e` (2026-10-26, closes C42's LAST
  evidence gap): an RFC 5965 `message/feedback-report` carrying
  `Feedback-Type: auth-failure`, mailed from an unauthenticated session
  to a configured `inboundReportAddresses` recipient with forwarding
  off, is CONSUMED (30 s non-delivery window). The delivery CONTROL - a
  report-less message to the SAME address - IS delivered, so the absence
  is report-specific, not address-wide. Detection shape pinned from
  upstream source: ARF is MIME-typed (`message/feedback-report` + a
  recognised `Feedback-Type`), unlike the aggregate detector which keys
  on the attachment name - so a filename-shaped probe could never have
  proven ARF. Cost: +45 s script time (302 s -> 342 s), both legs
  transcript-pinned in the gate log.
- `stalwart-relay-e2e` bounce-path subtest (2026-10-26, closes W6.3
  residue): with the smarthost DOWN (TCP refusal), a non-local
  submission is ACCEPTED and held deferred - asserted via the
  `queue_rescheduled` Prometheus counter (0.16 exposes NO queue-depth
  gauge; the counter is the deferred signal, transcript value 1), never
  journal greps (0.16 journal is silent on this class). Smarthost
  recovery then drains the queue into Mailpit via the retry path
  (measured 119.5 s, 300 s bound). Also: the smtp node's 587 port wait
  went 60 s -> 180 s - 587 is a PROVISIONED listener that binds only
  after the ~70 s boot-time provision+restart chain (run-2 flake
  transcript).
- `parsedmarc-e2e` TLS-node forensic breadth subtest (2026-10-26): the
  Netease + LinkedIn failure fixtures - previously plaintext-node-only -
  are now asserted on the IMAPS node as well (reported domains, the
  +0800/+0000 UTC normalizations, csv row count); host-parse dry-runs
  re-run GREEN first.
- EventSource `ping` parameter probe transcripts (2026-10-26,
  `docs/probes/2026-10-26-es-ping/`): on 0.16.22 numeric `ping` values
  are ACCEPTED (the 0.15.5 blanket-400 quirk is GONE) but INERT - zero
  keep-alive comments at any cadence down to 100 ms; non-numeric `ping`
  still 400s. INBOXCLEAN.md updated: never rely on `ping` for liveness.
- Flood-subtest capture-first protocol (2026-10-26): the M14
  still-gated final probe now dumps the flood journal + both probe logs
  + limiter metrics into the build log BEFORE failing on a recurrence
  (the 2026-10-19 single-observation flake left no evidence); the flood
  node gained `metrics.enable` for the limiter series.
- dprint markdown plugin bumped 0.22.1 -> 0.28.2 (2026-10-26): <=0.22.1
  silently DROPPED overflow table cells on format (reproduced: a 3-cell
  row in a 2-column table loses `| c`); 0.28.2 keeps them (verified
  against both shapes before bumping). The archived corridors
  (`docs/{status,planning}/archived/**`) are now dprint-EXCLUDED
  (frozen snapshots; the pipe lint still covers them). No upstream
  filing needed - verify-before-filing proved the bug fixed in current
  releases.
- EventCatalog source export (2026-10-24, plan
  `docs/planning/2026-10-24_17-07_nix-email-eventcatalog-hub-perfect-integration.md`):
  `scripts/export-catalog.py` emits the catalog tree (service pages for
  `mail-server` + `dmarc-monitor`, seven ADRs) that eventcatalog-hub
  consumes via `sources.manual.json` - nix-email renders on
  catalog.home.lan as a fully governed source (full-severity linter
  included). Stdlib-only, byte-deterministic, `--selftest`-guarded;
  service `version` stays lockstep `1.0.0` with the hub's inventory
  renderer and deployment badges union in from the SystemNix inventory
  tree (sources never emit badges).
- `scripts/check-testscript-shell.py` (2026-10-23, closes D1): `bash -n`
  over every constant shell fragment embedded in `tests/*.nix`
  testScripts. It extracts each `testScript = ''...'';` block, parses it
  with Python's `ast` (which folds implicit string concatenation into one
  constant), and lints the constant arguments to
  `succeed`/`fail`/`execute`/`wait_until_succeeds`/`wait_until_fails`.
  Closes the 28e5dd7 unclosed-brace class that nix eval, alejandra, and
  the awk pipe lint cannot see. CI and the pre-push hook both run it, and
  `--self-test` proves the broken 28e5dd7 shape FAILS while the closed
  shape passes (a zero-fragment run is itself a failure).
- `stalwart-migrate-e2e` gained the backup-dir-FREE migration leg
  (2026-10-23, closes E5): a CLEAN live 0.15 store is dumped in place
  (the happy path), the script's own `.v015-premigrate` copy is asserted
  before the store is reset, and the poisoned `--backup-dir` legs then
  run unchanged on a pristine re-extracted store.
- Owner-sitting verdict sheet (2026-10-23, Y-plan O1):
  `docs/planning/2026-10-23_11-56_owner-sitting-ratification-verdict-sheet.md`
  packages every open owner call (C38-C53, D1/D2, the pbx blessing, the
  Resend key, the policy batch, the ratified adoptions) as one answerable
  page with recommendations, alternatives, cost of delay, and the Y-task
  each verdict unblocks. `decision-batch.md` gained a fresh-read verdict
  banner marking the expired recommendations (C40 superseded by scope;
  C42/C41 corrected in place).
- `check-set-lockstep` check + `tests/check-expected.json` canonical
  check list (2026-10-19): the declared check set must equal the JSON
  list on BOTH arches or `nix flake check` throws with both sets
  spelled out. ci.yml's lockstep/shape steps and the pre-push
  `scripts/check-inventory.sh` now read the SAME file, collapsing the
  four restated copies of the list to one machine source plus the
  README prose row (the 2026-09-23 missing-entry class now fails
  locally regardless of pre-push hook state). Negative-tested (drifted
  name throws; restore passes).
- `provision-plan-eval` check (2026-10-18, the paid-for plan-dialect bug
  classes caught at eval speed): hostname == provisioned-Domain
  coherence, match-property posture (reconcile sets MUST carry an
  explicit match; no-match sets only on the documented implicit-key
  allowlist Domain/MtaRoute/AcmeProvider; Account sets match
  `["name"]`), the fallback listener port set pin (smtp 25 / submission
  587 / submissions 465 / imaps 993 / http httpBind), a systemd Exec*
  multi-line lint (the "Unbalanced quoting" class), and the
  MtaInboundThrottle description identity. Pure eval, arch-independent
  (the aarch64 shape grew to three checks; all three guard sites
  updated in the same change).
- `stalwart-migrate-e2e` re-registered with the TWO-NODE redesign
  (2026-10-18): the 0.15.5 phase-A node seeds a real store, the store
  travels as a tar through the testers framework's writable `/tmp/shared`
  virtfs dir, and the 0.16 consumer node swaps it in, trips the store
  guard, simulates the poison + `--backup-dir` recovery, and asserts
  the 0.15 password authenticating on 0.16 - no in-VM
  switch-to-configuration ever runs (the 2026-10-17 single-node wedge).
  Six real runs debugged the harness (read-only share, virtfs chown,
  oneshot wait race, python quoting, unrealistic 0.15 listener set);
  subtests 1-6 are green. The then-open post-migration boot bug was
  fixed the next day (see Fixed below; the runs 6-10 transcript chain).
- Guard-tooling batch (2026-10-19, W11): prose-wrap list-marker lint
  (`scripts/check-md-list-markers.sh`, empirically scoped against real
  dprint behavior - the one list-adjacency shape dprint normalizes is
  flagged, stable wrapped/sibling/nested shapes are not), check-set
  drift alarm (`scripts/check-check-set-drift.sh`: numeric check-set
  claims in AGENTS/README fail - counts rot within hours), a README
  completeness step (every live check name must appear in README -
  caught `provision-plan-eval` missing on first run), argless mode +
  indented-fence coverage for the pipes lint, a `nix-health`
  contention-vs-failure bisect in the devShell, and pre-push parity
  for all of it incl. the PINNED statix (the 4x-red W20 class).
  Every new CI step self-tests on planted fixtures first (the
  never-firing-lint-is-a-false-green doctrine).
- `migrate-convert-eval` check (2026-10-19, W10.1): the vendored
  migrate_v016.py's first FUNCTIONAL test - the real `convert`
  subcommand against a minimal 0.15 dump fixture at build time,
  pinning the DataStore descriptor, the Domain/Account/SystemSettings
  plan shape (local-part names, restore-<id> account ids, #id
  references), and the `--patch-paths` rewrite the migration script
  now depends on. Arch-independent; the check set is 10 (all four
  guard sites updated in the same change).
- Test-hygiene decisions (2026-10-19, W10): the host-parse-fixture
  flake app dry-ran end-to-end (`nix run .#host-parse-fixture --
  <fixture> --check parsedmarc-e2e` - note the `--` separator); the
  apps.vm store-closure eval guard is RESOLVED-AS-REDUNDANT (a runtime
  VM smoke proves the closure by construction - boot failure); fixture
  dedup is DECIDED AGAINST (per-test fetchurl pins localize the
  upstream-samples-rot blast radius - a shared fixtures.nix couples
  every bump).
- Refactor-identity proof as a script (2026-10-19, W18.2):
  `scripts/check-refactor-identity.sh` prints outPath +
  registrationTime + narHash per attr; run before/after a refactor and
  diff - identical outPath is the bit-identity proof (the 3-command
  hand-rolled recipe mechanized).
- Demo VM runtime smoke re-verified post disk-relocation (2026-10-19,
  W10.5): HTTP 200 on the forwarded 18080 within seconds of boot, the
  disk lives at `~/.cache/nix-email-demo/demo.qcow2`, and a STALE
  pre-relocation `demo.qcow2` left in the repo root from an old boot
  was trashed (the CWD-pollution class the relocation closed).
- Upstream evidence comment filed on nixpkgs PR #552103 (2026-10-19,
  W12.2, after the verify-before-filing + github-voice gates): the
  restart-after-apply requirement and the virgin-store built-in-8080
  bootstrap fallback, both 0.16.22-VM-proven here
  (docs/drafts/552103-evidence-comment.md; the comment is
  <https://github.com/NixOS/nixpkgs/pull/552103#issuecomment-6258512488>).
- `dmarc-eval` unit-hardening pins (2026-10-19, W9): the pinned
  nixpkgs parsedmarc module's sandbox shape is now DROP-detected at
  eval (DynamicUser, SystemCallFilter, RestrictAddressFamilies -
  additions pass, drops fail loudly naming the dropped key) with a
  build-time negative self-test proving the matcher discriminates.
  IFD cleanup: the strip script and options doc are grepped at BUILD
  time instead of `builtins.readFile`/passAsFile forcing at eval.
- Demo-VM disk relocation (2026-10-18): `apps.vm` pins `NIX_DISK_IMAGE`
  to `~/.cache/nix-email-demo/demo.qcow2` (HOME-unset fallback kept) -
  the demo disk is no longer CWD-relative and can never pollute the
  working tree again (the write-lock footgun now also documented
  accurately in the quickstart).
- `apps.host-parse-fixture` (2026-10-18): the pinned-parser dry-run is
  now a flake app (interpreter supplied, nix CLI from the caller's
  PATH).
- Fail-closed Python lint in CI (2026-10-18, the ruff-red incident
  mechanized): error-class ruff findings shipped to master through three
  gate runs because daemon pushes bypass the pre-push hook and CI had
  NO Python linting at all. New ci.yml step: locked-rev nixpkgs ruff
  over tracked `.py` files, `--select E4,E7,E9,F` (version-drift-proof
  error floor; buildflow keeps owning the deeper PERF/FURB/BLE classes),
  with a negative self-test (an unused import must fail) so the step can
  never silently stop firing.
- 0.16 backup story VM-proven on the pin (2026-10-18): offline `cp -a`
  full copy, `stalwart-cli snapshot` config plans (secrets stripped by
  default; referential closure enforced, cycles via
  `--allow-unresolved`), MAIN-binary `--export/--import` (present on
  0.16.22; import needs a never-started wiped store + the
  `v016-store-migrated` marker touch), and a full restore drill
  (listeners, logins, mail counts, post-restore delivery). Vandelay is
  NOT in the pinned nixpkgs. README go-live backup step rewritten from
  the verified procedure; FEATURES backup row updated; probe
  transcripts + reproducible host scripts under
  `docs/probes/2026-10-18-demo-smoke-backup/`.
- JMAP contract re-verified on 0.16.22 (2026-10-18,
  `docs/INBOXCLEAN.md`): discovery 307→`/jmap/session` unchanged,
  auth identity = synthesized address, EventSource `StateChange` push
  works and now ACCEPTS `closeafter` (0.15.5 rejected it), accountId
  `c`, `urn:stalwart:jmap` + `emailpush` capabilities new, and the
  Junk-filing automation path (`Email/set` mailboxIds move) verified
  end-to-end.
- 0.15 -> 0.16 store migration machinery (2026-10-17, the pbx-artmann
  outage train): the 0.16 binary PANICS (exit 101,
  `migration/lib.rs:95`) on a pre-0.16 store and every attempted boot
  POISONS the settings subspace for 0.15.5 before panicking - a
  restart-looping unit destroys its own recovery path (the sanctioned
  dump runs through a live 0.15.x). Two pieces:
  - Unit guard (`modules/stalwart-module/default.nix`, 0.16 packages
    only): `ExecStartPre` fails with migration instructions when a
    non-empty store lacks `<dataDir>/v016-store-migrated`; virgin
    stores self-mark, pre-guard 0.16 stores self-mark once via the
    printed escape hatch.
  - `stalwart-migrate-from-015` (`modules/stalwart-module/migration.nix`
    + the vendored upstream `migrate_v016.py`): owner-run root script -
    poison preflight, `cp -a` backup, 0.15.x dump probe on a dedicated
    port, dump+convert, recovery-mode 0.16 on port 18080 (never the
    built-in 8080), `stalwart-cli apply` (accounts keep their 0.15 ids
    via `restore-<id>`), marker. `--backup-dir` dumps from a pre-0.16
    copy when the live store is already poisoned and still recovers it.
  - `stalwart-migrate-e2e` check: phase-A 0.15.5 VM with a real
    principal, the 0.16 switch trips the guard (journal instructions,
    zero panics), the poison refusal, the `--backup-dir` migration, and
    the 0.15 password authenticating on 0.16 + restart persistence.
    CORRECTED 2026-10-17 (same-day, before any release): the check is
    UNREGISTERED again - two full local runs proved the in-VM
    switch-to-configuration to the foreign-eval toplevel stops
    backdoor.service and wedges the test driver at the guard subtest.
    The test file stays with the diagnosis + repair shape in its header;
    TODO row "migrate-e2e repair" owns the two-node redesign. The guard,
    the script, and the registration bookkeeping (ci.yml lockstep,
    check-inventory.sh) are unaffected by the unregistration.
- `stalwart-bind-e2e` check (2026-10-17): dedicated non-default `httpBind`
  (`127.0.0.1:8082`, the pbx-artmann shape) against a virgin store - the
  bootstrap class `stalwart-e2e` cannot cover (its bind coincides with the
  built-in 8080, so the deadlock was untestable there by construction).
  Pins the full fallback path: the apply journal names the built-in
  endpoint, the plan's listener set replaces the built-ins (8080 gone,
  8082 + 25 bound), the dedicated bind serves the admin JMAP session, and
  a plain `systemctl restart` restores it without the provision unit
  re-running.
- `demo-eval` check (2026-10-06): pure-eval contract for the demo host
  (`nixosConfigurations.demo`). `nix flake check` already forces the demo
  toplevel (probe-verified), but the demo's human contract - the README
  quickstart QEMU port forwards (18080/2525/2587/2593), the provisioning
  unit's `roles:["user"]`, the fallback-admin login, the pyzor-off
  posture, the absolute-curl provisioning path - could regress while
  still evaluating clean. Negative-tested: a drifted forward port fails
  the check with a named error. x86_64-only (the demo host is); the
  aarch64 check shape is unchanged, CI's lockstep expected-list updated
  in the same change.
- JMAP seam (2026-10-05 execution session): `stalwart-e2e` gains a JMAP
  subtest (session document as a `roles:["user"]` principal, Mailbox
  query/get asserting `inbox`+`junk` roles, the delivered e2e needle
  visible via `Email/query`+`Email/get`; file-based `jq -e` assertions).
  Pin facts verified on the way: `/.well-known/jmap` answers 307 (curl
  needs `-L`), the account id must come from the session's
  `primaryAccounts`, and EventSource push works LIVE (`StateChange` ~5 s
  after a real SMTP delivery; `{closeafter}`/`{ping}` are rejected by
  0.15.5).
- `docs/INBOXCLEAN.md`, the InboxClean integration contract (pinned
  version, endpoint + auth model, capability URNs, label mapping,
  host-rewrite rules, re-verification procedure), plus six probe
  transcripts under `docs/probes/2026-10-05-jmap-demo-vm/` and the README
  JMAP quickstart.
- parsedmarc-e2e breadth: Netease + LinkedIn `.crlf` failure fixtures
  (pinned at the repaired rev `ae1e5adb`) with `arrival_date_utc`
  timezone conversions (+0200/+0800/+0000) and breadth-field assertions
  (CSV >= 4 records).
- `scripts/host-parse-fixture.py`: the host-side parser dry-run
  mechanized to one command (closure walk, pinned-minor PYTHONPATH,
  `parse_report_file(offline=True)`); verified on both pinned fixtures.
- CI hardening: `scripts/check-md-table-pipes.sh` (unescaped-pipe-in-table
  lint with four in-CI self-tests) and a lock-pinned statix CI step;
  `.githooks/pre-push` now mirrors the CI check-inventory guards via
  `scripts/check-inventory.sh`.
- `SECURITY.md` security policy (2026-10-09): supported-versions table,
  private GitHub Security Advisory reporting path, response-commitment
  timeline.
- Vendored Stalwart 0.16 NixOS module (`modules/stalwart-module/`, vendored
  from nixpkgs PR #552103 at rev `9b15e1f`, provenance header + retirement
  trigger in-file): `services.stalwart.provision` applies declarative
  JMAP-object plans via `stalwart-cli apply` with Lua schema typecheck and
  dependency-sorted ops. Two documented vendor patches: `meta.doc` removed
  (anchors need nixpkgs-side redirects.json) and the provision unit restarts
  stalwart via `ExecStartPost` (0.16 reload does not re-bind listener
  sockets - transcript-verified). Plus the wrapper's new `publicUrl` option
  (0.16 renders absolute URLs from it) and `services.stalwart.provision
  .singletons/.objects` merge points for consumer plans.

### Changed

- nixpkgs pin advance `6774f7bc` -> `fe132422` (2026-10-28, lockstep
  catch-up: SystemNix's lock moved first and its `follows` already forced
  the rev onto the wrapper's contract check - the stale wrapper's
  `provision.elasticsearch` definition could not even eval against the
  consumer pin). Ride-alongs, each per the Pin-advance runbook:
  `stalwart_0_16` 0.16.22 -> 0.16.26 (C45 superseded; x86-64-v2 absorbed
  by `tests/common.nix` `v2CpuPatches` = `-cpu max`, TCG-safe, imported
  by every 0.16 VM node + the demo host), parsedmarc 11.0.1 -> 11.0.2 on
  the default py3.14 scope (imapclient 4.1.0: the py3.13
  `parsedmarcPackage` pin and `ExecStart = mkForce` override REVERTED),
  `provision.elasticsearch` -> `provision.opensearch` port (mkRemovedOption;
  the host-less-section strip-guard re-targets `[opensearch]`, nixpkgs
  #563651 still open), stalwart-cli 1.0.13, mailpit 1.31.4. All five
  parsedmarc-e2e fixtures re-verified host-side under 11.0.2 BEFORE the
  VM run (aggregate identity fields + the three transcribed
  `arrival_date_utc` values byte-identical); `fleetNixpkgsPin` guard and
  flake.nix presence list updated.
- Planning-plans corridor closed (2026-10-23, Y-plan F1): the P/V/W/X chain
  plus the 10-16 N-generation ancestor ARCHIVED with an `## Appendix R —
  Resolution` table per file (DONE with its artifact path, or ROUTED to a
  Y task / living doc); manifest in `docs/planning/archived/README.md`.
  The Y plan's Appendix C is the coverage proof for the routed bar.
- BuildFlow per-step ceiling baked into `.buildflow.yml`
  (`default_step_timeout: 25m`, 2026-10-23): the VM E2E builds no longer
  need `--step-timeout nix-build=25m` from memory. The 2026-10-23 binary
  (3509b30) rejects a per-tool `step_timeouts:` map as an unknown key
  (verified with `buildflow config lint`), so the documented global key
  is the durable form; docs still pass `--max-time 30m`.
- Probe-script lint doctrine (2026-10-23, closes D4.2): `docs/probes/`
  scripts are ruff-clean under the CI floor with NO per-file-ignores - a
  fired rule is fixed in the script; the executable bit is the shebang's
  partner, and a single justified `# noqa: <RULE> - <why>` is allowed only
  where the finding is structurally correct (a child process's long-lived
  stdout handle). Encoded in CONTRIBUTING "Probe scripts".
- E2E runtime-budget doctrine (2026-10-23, closes W6.4/E2): the ~35 s
  unknown-recipient resolver wait and the ~75 s report-ingestion window are
  load-bearing evidence, not waste; a test-profile knob may shorten a WAIT
  but never relax a product assertion. Written into the `stalwart-e2e`
  header next to the one allowed deviation (`directoryCacheTtlNegative`).
- Docs-health full-corridor pass (2026-10-23): the whole 2026-10-17 ->
  2026-10-20 status-report corridor (13 reports) verified against code and
  annotated inline (575 verdicts via annotate.go repair + the identical
  grammar for the plain-bullet lines; check-rows green per file before AND
  after the dprint pass) - the 11 fully-resolved reports are ARCHIVED
  (manifest in `docs/status/archived/README.md`, specs preserved
  alongside); the 12-17 X-generation parent and the 10-20 closeout stay
  live owning the owner-gated pbx work. Living docs truth-up: TODO_LIST
  sweep banner re-dated + 5 new Low rows (bash -n lint, probe-lint
  doctrine, buildflow step-timeout, migrate-e2e no-backup-dir flow,
  webmail dist) + the pbx/watch/C45 rows refreshed to the runs-15/16
  verdict; FEATURES refreshed 5 stale rows (demo VM 0.16 smoke done ->
  FULLY_FUNCTIONAL, stalwart-e2e 19/19, 11-check gate + origin run
  39864876276, CI ruff step, devShell pins); ROADMAP closed the
  option-surface idea (X6) and added the DOMAIN_LANGUAGE.md idea;
  THREAT_MODEL gained the OIDC reload-validation egress bullet;
  MONITORING row 15 gained the `validationFailed` signature;
  CONTRIBUTING lost the dead `<output>/bin/nixos-test-driver` half-recipe
  and gained the fingerprint-before-theory rule; the five CardDAV probe
  scripts got their exec bit back (EXE001 class). This entry and the two
  2026-10-19 backfill entries above (devShell pins, common.nix dedup) are
  part of the same pass.
- VM-test debug loop restructured into CONTRIBUTING + devShell tool pins
  (2026-10-19): the VM debug loops and 0.16-upgrade loop rules moved from
  AGENTS.md (451 -> 220 lines across the two diet passes, at the BuildFlow
  cap) into a new CONTRIBUTING "VM debug loops" section, and
  `devShells.default` now pins dprint + lychee + ruff - buildflow resolves
  its tool runners inside the shell, so without the pins each run fell back
  to `nix run nixpkgs#<tool>` and lint/format results drifted with
  registry-latest versions.
- `tests/common.nix` shared-block dedup (2026-10-19): one canonical copy
  each for the DNS-less-VM provision patches (DnsResolver Cloudflare +
  SpamPyzor off), the `/etc/test-admin-secret` fallback-admin module, and
  the upstream DMARC aggregate fixture; `module-import-eval` gained
  `mailServerBase` + `mkEval` (bit-identical derivation, refactor-identity
  proof), and stalwart-e2e deduplicated its User objects, IMAP probes, and
  swaks submissions into helpers (~412 insertions / ~511 deletions across
  12 files; refactor-identity proofs bit-identical on six checks, full VM
  runs green).
- buildflow local-noise batch (2026-10-19): `interrogate` skipped
  with rationale (procedural probe scripts, minimal devShell is
  deliberate); the stale mypy rationale ("only Python is the
  test-driver template") replaced with the honest accepted-noise
  verdict; `BUILDFLOW_TELEMETRY_DISABLED` opt-out note added
  (verified in the binary env surface). Verified no-ops: jest
  self-skips on missing package.json (a skip_steps entry would
  restate a default), `buildflow timings --regressions` reports
  clean, the nix-hash-fix preflight WARN only fires in the
  self-heal path after a nix-build failure.
- `scripts/vm-debug.sh` - the VM debug-driver dance mechanized
  (2026-10-19): GC root, per-test driver discovery (extracted from the
  check derivation's buildCommand - the `runNixOSTest` output is an
  empty dir, so the old `<output>/bin/nixos-test-driver` recipe never
  matched), starter test-script with the capture/settle/no-manual-provision
  rules baked in. Smoke-verified through driver invocation.
- External-link sweep re-run over the living docs (2026-10-19,
  first full pass since the 0.16 rewrite): 30 unique targets,
  ZERO dead links - the single lychee red is the known private-repo
  404 false positive (`LarsArtmann/InboxClean` exists, PRIVATE).
- Match-property audit CLOSED (2026-10-19): the wrapper option-surface
  review found ZERO dead/no-op options - all 34 `services.mail-server`
  options verified consumed (plan emission, settings, credentials,
  assertions, or warnings; the wrapper is a fresh 0.16 rewrite, so no
  0.15-era carry-overs exist). The snapshot-vs-wrapper Account matchOn
  divergence line was already in the README ledger (VM-proven
  2026-10-18); the dkim-survival e2e subtest it rode on is green in the
  full gate.
- DNS-arrival race module verdict (2026-10-19, W14): the
  provision-vs-resolv.conf race is CLOSED as DOCUMENTED DOCTRINE, not a
  unit reorder - `network-online.target` is a no-op under dhcpcd
  (exactly the late-DNS case), so ordering guarantees nothing; the
  required pattern for late-DNS hosts is the DnsResolver singleton
  (README module section: probe transcript pointer + deliberate
  no-default rationale - DNS policy belongs to the consumer).
- THREAT_MODEL.md 0.16 revisit (2026-10-18): new "0.16 exposure delta"
  section (REST removal shrinks the attack surface; provision-plan
  secrets in the world-readable Nix store GROW it - C44-gated, real
  hosts must not ship passwords in plans until answered; migration
  artifacts and `--include-secrets` snapshots are secrets-on-disk;
  MemoryMax stays C39-gated), the "secrets prevented by construction"
  row split into an honest 0.16 verdict, the spam row re-scored
  ("Scored; filing varies" - filing is not a fixed INBOX rule on 0.16),
  and the catch-all row moved to `Domain.catchAllAddress`.
- AGENTS.md diet (2026-10-18): 451 -> 229 lines (-49%) - every distinct
  concept either compressed in place or pointed at its owning doc
  (README quickstart, archived-README archive policy, flake.nix
  mechanism comments); demo ports, the DNS-race fix, and
  provision-plan-eval refreshed while in there. The last 9 lines vs
  the BuildFlow 220 cap are decision C41's call.
- README status banner corrected (2026-10-18): only the CLI/REST export
  variants died in 0.16 - the MAIN-binary `--export`/`--import` exists
  and is VM-proven (the living 0.15-reference sweep found exactly one
  stale claim; everything else was already era-marked).
- Docs-truth corrections (2026-10-18): the archived 06-58 report's
  "CHANGELOG vs git-log diffed" verdict overstated a subjects-only skim -
  a theme-coverage audit of every non-daemon commit since 2026-10-05 now
  backs the `[Unreleased]` set (no missing major theme; correction
  recorded here per the append-only rule). The 19-23 plan strike-marker
  reconcile is moot (the plan is archived; no living doc restates the
  ~350-markers claim). `.config/metadata.yaml` (a local tool artifact
  the auto-commit daemon had swallowed into history, referenced nowhere)
  is untracked and gitignored.
- **BREAKING - Stalwart 0.15.5 -> 0.16.22** (2026-10-16/17 upgrade; the
  release vehicle is the pending v0.5.0 - SystemNix pins ride tags):
  the wrapper now maps its options onto the 0.16 JMAP object model and
  renders `services.stalwart.provision` plans; `services.stalwart.settings`
  is only the config.json datastore descriptor (everything else lives in
  the datastore as objects). Consumer-visible breaks: REST `/api`
  management recipes are gone (`/api/principal`, `/api/dkim`,
  `/api/reports/dmarc`) - provisioning is declarative plans and the JMAP
  session endpoint moved (`GET /jmap` is 404; `/.well-known/jmap` 307 ->
  `/jmap/session`); offline backup/restore via `--export`/`--import` is
  removed upstream (no replacement shipped yet); the admin account is a
  REQUIRED systemd-credential (`services.mail-server.admin.secretFile`);
  `hostname` now equals the provisioned Domain value and must pass 0.16
  hostname validation (`.invalid` TLDs are rejected - the demo renamed
  `mail.demo.invalid` -> `mail.demo.test`, password `demo` ->
  `demo-nixemail-2026`); durations are integer milliseconds; account
  passwords are zxcvbn-strength-enforced; the `acme.default`-era option
  shape and the throttle key `mx` are gone; firewall/port contract
  unchanged. Full fact set in the README ledger "Stalwart 0.16" section
  and the 2026-10-16/17 status reports (transcript-pinned).
  Upgrade state as of 2026-10-17 03:34: GATE GREEN - `nix flake check`
  passes all checks on the 0.16 tree (stalwart-e2e 17/17 subtests in a
  real run incl. the four never-exercised ones, relay-e2e 3/3, buildflow
  EXIT:0). The 0.15 quota journal signature is DEAD on 0.16
  (transcript-pinned JOURNAL SILENCE, `docs/probes/2026-10-17-quota-
  journal-silence/`): the subtest now asserts SMTP acceptance
  (`250 Message queued with id`), IMAP absence, and a negative journal
  assertion. Remaining: release doctrine (C43), the 0.16 backup-story
  gap, and the consumer pin advance - TODO_LIST owns the queue.

- Docs-health AUDIT pass (2026-10-17): the six 2026-10-16/17 upgrade-corridor
  reports annotated inline (332 dated verdicts via annotate.go status-items;
  check-rows green per file) and ARCHIVED with a manifest; decision-batch
  gained C42-C46 (parsedmarc retire-or-keep, vendored-release doctrine,
  account-secrets, package version, flap tolerance); TODO_LIST rebuilt
  (0.16 release path + the 03-34 harvest: backup-story research,
  MONITORING queue-metric rule, lockstep guard, flood robustness, relay
  bounce-path, e2e polish); README/AGENTS/FEATURES/ROADMAP/INBOXCLEAN/
  MONITORING/TELEMETRY swept to the 0.16 truth (provision model, JMAP
  session move, ledger "Stalwart 0.16" section + 0.15 era markers, demo
  `.test` rename, backup BROKEN status); the pass also repaired the
  dprint re-wrap damage its own first format pass inflicted on the struck
  report tables (rows rebuilt from git blobs + preserved specs; the
  AGENTS formatter rule now mandates per-cell strikes + post-format
  check-rows).
- Docs-health audit pass (2026-09-29) over every `docs/status` and
  `docs/planning` 2026-0* file: the seven unannotated reports plus both
  Pareto plans got inline strikethrough verdicts (~350 new resolution
  markers; per-item evidence cited against commits, CHANGELOG 0.4.0, and
  the living docs), the flake-parts migration report was archived (last
  open item verified pre-existing), unharvested report items were routed
  into TODO_LIST (CI pipe-table lint, pre-push lockstep mirror,
  host-parse-fixture helper, parsedmarc sample breadth, CI statix step,
  v0.4.0 tag smoke, docs freshness audits, parsedmarc unit Restart
  decision), the flake.nix split graduated from ROADMAP to TODO_LIST
  (the ~300-line trigger fired at 356 lines), the stale rateLimits/DNSBL
  ergonomics TODO row was deleted (deliverable landed), the 19-23 plan's
  two false "SystemNix pin bump v0.2.0 -> v0.3.1" claims were corrected
  inline, AGENTS.md gained the red-CI cause-attribution rule and a
  fixture-traps restructure, and FEATURES.md split the Renovate+Dependabot
  row honestly (Dependabot works; the Renovate app was never installed).
- ROADMAP records the decided InboxClean integration direction (2026-09-30:
  JMAP-first per InboxClean ADR-023, this stack is the adapter target).
- Docs-health AUDIT pass (2026-10-05): the 2026-09-30 cross-repo session
  HARVESTed (four JMAP-seam TODO rows - demo-VM probe transcript,
  EventSource/push test, contract doc, e2e subtest; decisions C35-C37
  batched with recommendations; C38 daemon-flush added), all 13 active
  docs/status reports resolved inline (~185 new verdicts plus ~80
  marker-column table rows uniformized cell-wise; 262 strikethrough lines,
  grep-derived) and ARCHIVED under the new archive policy (AGENTS.md
  Documentation map; manifest in docs/status/archived/README.md; the
  signed-tags and PROXY-protocol opens verified resolved - v0.4.0 carries a
  good ED25519 tag signature, the PROXY verdict lives in the README
  ledger), TODO_LIST defects fixed (broken header emphasis, a blank line
  splitting the Low-impact table), and decision-batch reorganized with a
  cross-repo-integration section.
- flake.nix split into `flake-modules/{lock-guards,nixos-modules,demo-vm,
  checks,devshells}.nix` flake-parts modules; flake.nix reduced to inputs
  + eager guards (`nix flake show` surface byte-identical pre/post; both
  eval guards + full `nix flake check` green).
- README runbook step 2 rewritten as a re-verify presence list (nixpkgs
  PR #566282 renames `provision.elasticsearch` to `provision.opensearch`,
  which breaks the `mkDefault` + `ExecStartPre` guard at the first pin
  past it); upstream watch updated (imapclient fix released in 4.1.0;
  mailsuite STARTTLS issue filed upstream as seanthegeek/mailsuite#65;
  the parsedmarc-Restart and Stalwart-Junk asks DROPPED at the verify
  gates with recorded verdicts).
- Docs freshness pass: TELEMETRY webhook/alert caveat binary-verified
  against the pinned 0.15.5; CONTRIBUTING fresh-clone `core.hooksPath`
  caveat + three-VM-test fix; FEATURES stalwart-e2e row; AGENTS
  format-before-archive + sub-bullet strike rules and post-split
  known-noise locations; the three early-archive files repaired to pass
  check-rows (25 cell-wise strikes, one dprint-eaten row restored).
- SystemNix consumption (cross-repo): the nix-email input hard-pinned
  `?ref=v0.4.0` (contract check green against the tag) plus a full-tree
  statix sweep.
- Docs-health AUDIT pass (2026-10-16) over every `docs/status` and
  `docs/planning` 2026-0*/2026-1* file: the four 2026-10-05 session
  reports got 207 inline verdicts (b/c/f/g resolved or routed; a/d/e
  historical by policy) and were ARCHIVED (manifest in
  `docs/status/archived/README.md`), the three planning plans got their
  stale Resolution verdicts corrected inline (C17/C17a push+pin EXECUTED
  2026-10-05, mailsuite FILED, T13 completed upstream) plus archive
  banners and were ARCHIVED (new manifest
  `docs/planning/archived/README.md`; decision-batch reference updated to
  the archived path), the harvest routed ~20 new TODO_LIST rows and
  deleted 19 done/stale ones, decision-batch gained C39 (MemoryMax
  ownership), C40 (v0.5.0 release timing) and C41 (AGENTS ~21 KB floor),
  ROADMAP closed Q6 to its source-verified residue resolution and dropped
  the executed flake-split idea, AGENTS fixed the obsolete "SystemNix
  floats ?ref=master" claim (hard-pinned v0.4.0 since 2026-10-05), gained
  the concurrent-gates rule and the arrival_date_utc fixture-trap class,
  FEATURES corrected the devShell row (actionlint + shellcheck are
  CI-parity members) and the CI row (md-table-pipe lint + statix +
  pre-push inventory mirror), README fixed the same pin-claim drift,
  marked nixpkgs PR #566282 MERGED (2026-10-13, `22579286` - the
  provision.opensearch port procedure is now mandatory at the first pin
  past it) and added the one-VM-per-qcow2 demo write-lock note, and the
  upstream watch row was re-verified (filings all still OPEN,
  #566282 MERGED).
- Upstream-watch re-verification (2026-10-19): the merged #566282 module
  rework removed `provision.elasticsearch` on nixpkgs master but the
  #563651 bug shape PERSISTS - with `provision.opensearch = false` the
  module still materializes a host-less `[opensearch]` section and
  parsedmarc still exits 255 ("hosts setting missing from the opensearch
  config section", cli.py re-verified on parsedmarc master). nixpkgs
  master now ships imapclient 4.1.0 (the #563652 py3.13-pin retirement is
  armed; our pin still 4.0.1), the #563777 module still ships no
  `Restart`, and mailsuite#65 remains unanswered (zero comments). README
  ledger bullets, the dmarc-monitor workaround comment, and the TODO
  watch row updated to the new truth.

### Fixed

- `dmarc-monitor` localMail storage contract (2026-10-28, surfaced by the
  fe132422 pin advance): under `provision.localMail` the parsedmarc
  maildir watcher mkdirs `.Archive`/`.Invalid` inside postfix's spool,
  and the wrapper's `ProtectSystem=strict` killed it with
  `OSError Errno 30`. Two stacked root causes, both transcript-diagnosed
  (three VM runs): (1) the ReadWritePaths entry carried the `-`
  ignore-missing prefix - systemd evaluates the whitelist ONCE at
  namespace setup, and the maildir (created by postfix only at FIRST
  delivery) does not exist at unit start, so the rw bind was silently
  skipped forever; (2) an ExecStartPre pre-creation is impossible by
  construction - systemd applies the mount namespace to EVERY
  ExecStartPre command (`+` exempts only user/group/credentials), so a
  privileged prepare step died at `status=226/NAMESPACE` before its
  command ran. Fix: the wrapper now pre-creates the maildir at BOOT via
  a `systemd.tmpfiles.rules` entry (mirroring the module's exact
  `settings.maildir.maildir_path` expression) and whitelists it
  UNPREFIXED, so any future regression fails the unit loudly at start
  instead of surfacing as a read-only filesystem in production. The
  whole contract is pinned at eval time: `dmarc-eval` gained a
  localMail-shape eval asserting whitelist equality with the module's
  rendered path, the no-dash doctrine, and the tmpfiles rule
  (~10 s instead of a 25-minute VM red).
- Owner-sitting sheet coverage re-proof (2026-10-26): the sheet claimed
  to hold EVERY open owner call, but C36, C37, and Q5 sat open in the
  decision batch and appeared on no sheet, and three 2026-10-26 session
  g-questions (flood posture, report rename, report cadence) plus the
  AGENTS.md line-cap lint were answered nowhere. All seven are now on
  the sheet (Batch 5 + Batch 7), so one sitting still clears the board.
  Appendix C's stale task IDs (Resend -> C8.3 not C7.4, CI lint scope ->
  D4 not D3, D1/D2 -> C8 not C7) were corrected too.
- MONITORING.md §5.5 series inventory no longer claims
  `queue_authenticated_message_queued` is the ONLY queue series (a
  same-file split brain against row 2's 2026-10-26 correction): the
  relay-e2e bounce-subtest transcript proves the second counter
  `queue_rescheduled` (HELP "Message rescheduled for delivery",
  observed 1 within seconds of a down-smarthost deferral). Inventory
  and verdict now cite both transcripts (2026-10-19 dump + 2026-10-26
  amendment); the no-depth/age-gauge verdict stands. README was checked
  and carries no queue-series claim - MONITORING.md is the sole owner.
- First full `buildflow` run on the final E/F tree (2026-10-26, D3):
  gate GREEN (exit 0, warning-threshold findings only). Residue fixed:
  the new es-ping probe was flagged EXE001 (shebang without exec bit;
  now 100755 like the older probes), RUF007 (`zip` ->
  `itertools.pairwise`), and 10 ruff-format nits - semantics-identical
  changes; `buildflow -s ruff-check` / `-s ruff-format` re-run fresh
  and clean. The older probes' RUF100 hits under a wider manual
  selection are NOT gate findings (their `noqa` directives are live
  under buildflow's ruleset) and stay untouched.
- MONITORING.md signal-inventory row 15 had been rendering
  COLUMN-SHIFTED since 2026-10-20: a raw pipe inside the code span
  `validationFailed | Network error` faked the missing cell boundary
  and fused the alert-condition and severity cells (the exact
  eaten-cells class - the pipe lint passes it because the counts
  coincide). Repaired: pipe escaped, cells split, lint green. Row 2
  corrected the same day: a SECOND queue series exists
  (`queue_rescheduled`); the no-depth-gauge verdict stands.
- Vendored stalwart module: the `webadmin.resource` default now picks
  `passthru.webui`/`webui.zip` when the package exposes it (0.16 line),
  falling back to `webadmin`/`webadmin.zip` (0.15 line). Mechanism
  correction recorded in the README ledger: the 10-23 "a 0.16 consumer
  with an http listener would hit it" claim was wrong (the whole
  webadmin block is pre-0.16-only dead code); the real landmine was
  proven by a forced-branch probe (threw `attribute 'webadmin' missing`
  pre-fix, evaluates `webui-1.0.10/webui.zip` post-fix, 0.15 line
  byte-identical). Upstream #552103 (same shape at head 9b15e1f) fix
  drafted in `docs/drafts/552103-webui-resource-comment.md`; filing
  pending `gh` auth.
- Probe-script lint residue (2026-10-23, closes D4.1): the nine warning-level
  ruff findings in `docs/probes/2026-10-19-carddav-demo-vm/` are gone -
  read-once `/proc/loadavg` and log opens became `Path.read_text()`
  (SIM115 x3), `re.I`/`re.M` became `re.IGNORECASE`/`re.MULTILINE`
  (FURB167 x2), and the inspected-returncode `subprocess.run` calls pass an
  explicit `check=False` (PLW1510 x3). The one remaining handle (a child's
  stdout) carries a named, justified `noqa`. `ruff check docs/probes
  scripts` is clean.
- Provision bootstrap applied the plan to a FOREIGN service (2026-10-23,
  pbx-artmann burn): the unit's fallback accepted any endpoint that
  answered `curl --fail` on `127.0.0.1:8080`. On a host where that
  built-in port is taken (there the webphone), the fallback won the
  probe's first tick - before the just-restarted stalwart had bound
  `cfg.url` - so the whole plan was applied to the webphone (schema
  refresh 404, `stalwart-provision.service` failed, switch exit 4).
  Both endpoints are now accepted only when their unauthenticated
  `/jmap/session` identifies Stalwart (`urn:ietf:params:jmap:core`); the
  loop keeps waiting otherwise, and names the foreign responder in the
  journal once. `stalwart-bind-e2e` gained a second node (`guarded`)
  that replays the shape and pins the refusal (no plan sent anywhere).

- stalwart-bind-e2e red class (2026-10-20): the store-cached `runCommand`
  test cert carried `-days 2` and expired 2026-10-19 (yesterday's green
  gate finished ~13 minutes before expiry); stalwart then silently fell
  back to its rcgen runtime self-signed and the imaps-cert probe failed
  on the served-vs-pinned mismatch (`CN=rcgen self signed cert` vs
  `CN=bind.test`, debug transcript). Now `-days 3650` with the
  load-bearing rationale in-file: nix never rebuilds a cached
  runCommand output, so short validity only ever detonates. vm-debug.sh
  also survives a RED check now - its GC-root build RUNS the test and
  used to abort under `set -e` before the debug script could run.

- VM-test failure-forensics gaps (W18.3/W18.4 residue, 2026-10-20):
  seventeen redirect sites across the five VM tests wrote evidence to
  VM-local files whose only consumer was a `grep -q` - a failing
  assertion lost the artifact. Every capture now dumps to the driver
  transcript on/before its failure path (shell brace-group `cat >&2`
  chains; assertion strength unchanged, no new pipes). The
  dump-on-failure claim itself is fault-injection-proven (vm-debug.sh
  debug run: a failing `stalwart-cli apply` - `unknown object:
  NoSuchObjectType`, exit 1 - still delivered the log dump;
  /tmp/x17-run.log). TODO row removed.

- CI ruff floor red since 2026-10-19 (first red run on master 2026-10-20
  08:46 UTC): F541 `carddav_diag.py:165`, F841 unused `token0` + RUF059
  unused `headers2` in `carddav_probe.py`, SIM115 x2 in the archived
  `gen-repair-spec.py`. The owning CardDAV session landed 2026-10-20
  08:40 without them, so the cross-session hold expired and the four
  floor fixes landed; every push until now failed at the ruff step and
  skipped the lockstep/shape steps downstream. TODO row removed.

- `stalwart-migrate-from-015` post-migration exit-101 panic (2026-10-19,
  migrate-e2e runs 6-10, each root cause transcript-pinned): THREE
  stacked causes. (1) convert's `config.json` DataStore path carried
  the DUMP store - the 0.15 management API serves the probe's EFFECTIVE
  settings, so the probe toml's `store.db.path` (the `--backup-dir`
  COPY) leaked into the converted plan and recovery mode migrated the
  copy while the live store stayed pre-0.16; the script now rewrites
  dump-store paths (`--patch-paths` plus a forced
  DataStore-at-live-store pass, `rewrite-datastore-path.py`). (2) The
  0.15 probe and the 0.16 recovery boot now run as the SERVICE USER
  (setpriv) with ownership normalization before the boot - root-run
  boots litter root-owned RocksDB files (MANIFEST/WAL) that block
  writes mid-apply (jmap 503 serverUnavailable, run 8). (3) Recovery
  mode's one-shot wipe only triggers on a CLEAN pre-0.16 store: a
  poisoned live store skips the wipe, the built-in Role objects are
  never re-seeded, and the apply dies on `x:Account/set` "Role not
  found" (run 9); the script now RESTORES the clean dump copy into the
  live store path before recovery (upstream doctrine - the poison
  refusal says exactly this; the freshest poisoned-live mail survives
  in the `.v015-premigrate` backup). The script also VERIFIES the end
  state before claiming it - stable `stalwart.service` boot (settle
  window + zero restarts) plus the provision apply, `[DONE]` only after
  both, and a failed verification removes the marker so the guard
  refuses further boots. `stalwart-migrate-e2e` GREEN end-to-end (9/9
  subtests, run 10).
- Statix findings in `provision-plan-eval.nix` (2026-10-19, the CI red
  on `b598703`): four assignment-instead-of-inherit warnings and one
  redundant-parentheses finding shipped via daemon pushes past the
  pre-push hook; fixed with CI's exact pinned statix locally (the
  pre-push hook now runs it too).
- Demo VM boot race: provision apply vs resolvconf (2026-10-18, found by
  the fresh host-side runtime smoke the demo contract owed): on a fresh
  boot the 0.16 reload-validation read the not-yet-written
  `/etc/resolv.conf` ("no nameservers found in config"), the apply
  failed at its trailing reload op, and the apply script aborted BEFORE
  its restart step - stalwart stayed on the built-in listener set (no
  587/465) with a failed `stalwart-provision.service`. The demo now pins
  `DnsResolver."@type" = "Cloudflare"` (the e2e pattern); after the fix
  the unit is Result=success and all five listeners bind. The demo
  banner's "unauthenticated inbound lands in Junk Mail" claim was also
  wrong for 0.16 (score-based: both INBOX and Junk landings observed) -
  now says "may land". TODO row tracks the module-level ordering
  question for real late-DNS hosts. Transcripts:
  `docs/probes/2026-10-18-demo-smoke-backup/`.
- Provision bootstrap deadlock on non-default `httpBind` (nix-email#4,
  2026-10-17): 0.16 silently ignores static `server.listener` keys, so a
  virgin store binds only the built-in set (smtp 25 + http 8080) while the
  provision unit's probe waited for the consumer's `httpBind` - a
  self-deadlock for every port other than 8080 (pbx-artmann's
  `127.0.0.1:8082` wedged a real host switch for 43 minutes; a 3-min
  bounded failure since 2026-10-17 morning). The unit now probes `cfg.url`
  and then the built-in `127.0.0.1:8080`, applies against whichever
  answered, restarts stalwart, and VERIFIES `cfg.url` came up - so
  "provisioned listeners never activate" (the apply-succeeded
  reload-validation class) fails the unit loudly instead of passing
  silently. Multi-line unit scripts moved to `writeShellScript` store
  paths: embedded newlines in `ExecStart` are rejected by systemd
  ("Unbalanced quoting ... unit will not be started" - first bind-e2e
  run).
- Docs drift sweep (2026-10-17, post-03-34-report): README's check-set list
  was missing `module-import-eval` and `demo-eval` (the flake exports six
  checks - ci.yml lockstep is the authority); the dmarc-monitor status row
  still said "eval contract-tested" though `parsedmarc-e2e` VM-tests it; the
  demo port table carried a truncated "What it" header; the devShell list
  omitted actionlint + shellcheck. AGENTS.md claimed the quota subtest
  re-pin was "open" (it is re-pinned and green - journal-silence posture)
  and said "web/API" for the 0.16 demo (REST is gone upstream); its
  documentation map gained `docs/MONITORING.md` + CONTRIBUTING.md.
- AGENTS.md accuracy fix + prune (2026-10-17): the check-set restatement
  said "three VM E2E tests" / "SIX defined" while the live set is seven
  (`stalwart-bind-e2e` landed 05:34; `nix eval` attrNames verified) - the
  set is now SINGLE-SOURCED from the ci.yml lockstep / README list instead
  of restated in AGENTS (closing the split brain the 05-37 report's f/8
  flagged); the duplicated Stalwart 0.16 plan-dialect paragraph now points
  at the README ledger; provenance narration (commit hashes, incident
  storytelling with verified homes in README/flake comments/status
  reports) was stripped to standing rules + pointers (31.5 KB -> ~28 KB);
  documentation map gained SECURITY.md and the README canonical check-set
  note. TODO_LIST's gate-noise row updated 6 -> 7 to match.
  FEATURES.md rows (native ingestion, rate limiting, provisioning, relay)
  still described pre-gate-green state and contradicted the gate row in the
  same file - all updated to the 2026-10-17 green-run truth.
- `stalwart-relay-e2e` boot starvation on 0.16: dnsmasq's black-hole
  upstream (192.0.2.1) made the SpamPyzor reload validation fail ("Invalid
  address: failed to lookup address information"), aborting the apply
  before listeners spawned - dnsmasq now forwards upstream to 10.0.2.3
  (the same resolution path as every other node).
- Master CI red x4 (2026-10-16 14:29-22:56): four statix W20 findings
  (repeated attrpath prefixes) shipped via daemon pushes and tripped the
  fail-closed statix step - collapsed into nested attrsets across three
  files (`8f8ced8`), semantic identity proven three ways (pinned-statix
  exit 0, byte-identical eval captures, content-addressed VM output
  identity). HEALED 2026-10-17: the set pushed as `7fda2c0`, runs
  38991468642 + 38994707702 green on master. Follow-up: pinned-statix in
  the pre-push hook (TODO_LIST).
- The standing EXIT:69 gate posture is RETIRED (2026-10-16): the
  home-manager buildflow profile has flipped to a build >= 15ea141d2
  (binary 83db580) and a FULL gate run verified EXIT:0 - the AGENTS
  known-noise caveat is now a history line, and the vulture finding it
  surfaced (unused `REPO` in `scripts/host-parse-fixture.py`) is fixed.
- CI red (run 37281593175): shellcheck findings (SC2016 backtick-printf,
  trap quoting) in the pipe-lint step were invisible to a
  shellcheck-less local machine - fixed via a quoted-delimiter heredoc
  fixture + explicit disable; AGENTS records the gate-parity lesson (run
  `nix run nixpkgs#actionlint` before pushing workflow edits).
- Cross-repo upstream fix: the BuildFlow nix-checker port-collision noise
  class is retired (strings/comments masked before extraction;
  privileged-port <1024 collisions downgraded to warnings, unprivileged
  stay errors - BuildFlow commit 15ea141d2). Verified against this repo
  with a locally built binary (nix-checker step EXIT:0, zero error
  findings); the standing EXIT:69 posture here ends once the
  home-manager profile buildflow flips to a build >= 15ea141d2.

## [0.4.0] - 2026-09-23

### Added

- Wrapper hardening options (M14): `services.mail-server.rateLimits`
  (opt-in sustained inbound limiter, default OFF - v0.15.5 already ships
  two conservative limiters, README ledger (i)) and
  `services.mail-server.spamFilter.dnsbl.servers` (typed DNSBL entries:
  scope enum ip|domain|email|url, zone/tag emitted as quoted expression
  constants; default `{}` = DNSBL inert - no master switch exists upstream,
  README ledger (j)). Eval-time assertions validate throttle keys and
  non-empty zones. RUNTIME EVIDENCE 2026-09-22: stalwart-e2e gains a
  `flood` node whose wrapper limiter (3/1m per remote_ip) is asserted to
  TRIP at runtime (exactly 3 banners + 7 pre-banner hangups + still gated
  after the 1s window - a tripped limiter is connection-gating, ledger
  (m)); DNSBL runtime evidence deliberately stays eval-only until the D1
  live host (verdict recorded in ledger (j)).
- `checks.module-import-eval` on both arches: `nixosSystem` import of the
  full wrapper surface (mail-server + dmarc-monitor in ONE toplevel),
  option-surface contract, M14 default-absence + rendered-shape +
  assertion-trip proofs.
- Eval guards in `flake.nix` (fleet-compat doctrine mechanized):
  nixpkgs-pin equality with the documented fleet pin,
  `flake-parts/nixpkgs-lib` follow presence, and the lock-file sanity
  checks run via `builtins.seq` at output construction.
- TLS-RPT end-to-end: the parsedmarc E2E now sends an inline RFC 8460
  report (`application/tlsrpt+json`) and asserts `smtp_tls.json`/`csv`
  land in the output dir (parser routing verified against parsedmarc
  11.0.1 source, README ledger (h)).
- Forensic/failure end-to-end: the parsedmarc E2E now mails upstream's
  repaired RFC 6591 sample (pinned at `ae1e5adb`, PR #659) and asserts
  `failure.json`/`csv` plus `samples/Subject.eml` land in the output
  dir, including the `smg-policy-action`→`policy` delivery-result
  normalization. The original upstream sample
  (`samples/forensic/subject.eml` at the aggregate fixture's rev) is
  malformed - space-only blank lines fold into headers and defeat
  pinned-11.0.1 payload-walk detection; reproduced host-side against
  the store package before any VM run (AGENTS.md lesson).
- Relay loopback assertion: `relay.address` pointing at
  localhost/127.0.0.1/::1/0.0.0.0 is rejected at eval time (Stalwart's
  SSRF guard would refuse it at first submission).
- `docs/MONITORING.md`: severity taxonomy, 14-row signal inventory,
  coverage matrix, Gatus/dead-man/failed-auth specs, queue-IR levers,
  canary design, threat-model cross-check.
- README "Try it in a VM" section + verified-facts ledger (k)-(n):
  host-side end-to-end smoke of `nix run .#vm` (API 200 via hostfwd,
  catch-all SMTP accept, AUTH submission -> INBOX, IMAPS login+fetch,
  external mail -> Junk with `X-Spam-Status: Yes`), the firewall/hangup
  + systemd-PATH root causes, limiter-trip behavior, and the demo
  spam-filter/ASN-download posture. FEATURES gains the demo-VM row and
  the conditional-firewall correction.
- `docs/planning/decision-batch.md`: every open user decision on one page
  (D1/D2, C24/C29, C18/C19/C20/C22/C34, Q4-Q6, demo-VM g1/g2, C17).
- README verified-facts ledger entries (a)-(j): metrics/tracing keys,
  queue-management API routes, auto-expunge default, absent audit stream,
  autoconfig routes, TLS-RPT consumption, upstream default rate limiters
  (boot.rs DEFAULT_SETTINGS), DNSBL config shape.

### Changed

- statix W20 (repeated keys) fixed in the VM-test node configs (2026-09-16
  session): fully-collapsed `services`/`parsedmarc` attrsets in all four
  flagged nodes - W20 recurses after each collapse, so partial collapses
  were landmines; AGENTS.md policy reversed from deliberate-non-fix to
  always-collapse (all three VM suites force-rebuilt green on fresh
  execution).
- nixpkgs pin advanced `eaad0894` -> `6774f7bc` (fleet lock rev); the
  qemu `enableSharedMemory` workaround is RETIRED - the new pin's
  `qemu-vm.nix` defaults `useVirtiofs = true`, the 9p pairing that made
  shared memory impossible is gone.
- MONITORING row 2 corrected against the transcribed metrics dump:
  0.15.5 exposes NO queue-depth/age gauge - the queue alert spec now
  uses a consumer poll of `GET /api/queue/messages` (§5.4).
- Pin-discipline docs updated to observed reality: SystemNix consumes
  this flake via `?ref=master` (verified 2026-09-22), not a tag pin -
  the runbook/decision docs now say so instead of asserting compliance.
- Docs-audit fixes (2026-09-22): ROADMAP queue-alerting bullets corrected
  to the management-API poll (0.15.5 exposes NO queue Prometheus series -
  transcript-proven), THREAT_MODEL relay-SSRF posture gains the eval-time
  loopback assertion, FEATURES gains the `module-import-eval` row + the
  parsedmarc-e2e TLS-RPT subtest note, TODO_LIST line anchors re-verified
  (`:516-518`->`:529-532`, `:528`->`:542`), the over-quota row swept by
  verdict (README documents it; no wrapper option owed), unrouted
  21-10/22-50 harvest rows routed (M14 runtime evidence, consumer
  ergonomics, failure-report coverage, v0.4.0 tag call, Dependabot
  branch), and `demo.qcow2` untracked (28 MB VM disk image the
  auto-commit daemon had committed five times; `*.qcow2` gitignored).
- Dependabot PR #2 merged (squash, 2026-09-22): flakehub-cache-action
  3.22.3 -> 3.22.5 in the actions group - bump verified against the
  upstream `v3.22.5` tag SHA, all PR checks green incl. the full
  `nix flake check`; the TODO_LIST "first Dependabot PR" row closed by
  the merge.
- dprint md-table alignment pass over the 2026-09-22/23 table edits
  (buildflow full pass). The pass exposed a destructive edge: rows whose
  cells carry literal `|` characters (journal transcripts, grep
  patterns) are re-split at those pipes and the overflow DROPPED - two
  such rows restored from git with GFM `\|` escaping; table cells that
  contain pipes must escape them (`\|`) or dprint will eat the row.

### Fixed

- CI red on master since 2026-09-22 (three runs): the lockstep guard and
  the aarch64 shape guard in ci.yml still expected the pre-M14
  four-check set - `module-import-eval` (added with M14, both arches)
  was never registered in the CI lists. Both expected lists updated and
  verified locally with the exact CI assertions (the local full gate
  does not run these CI-side guards - that is why three pushes shipped
  red unnoticed).
- The 2026-09-17 "lock evaluates outputs" mystery SOLVED: `nix flake
  lock` does NOT evaluate outputs (throw-in-checks repro), but any
  UNDEFINED VARIABLE in flake.nix fails lock as a parse-time scope
  error. Mechanism documented in the flake.nix guard comment.
- Demo-VM hostfwd/API hang (open since 2026-09-17) root-caused and fixed:
  a NON-loopback `httpBind` (`0.0.0.0:8080`) was silently firewalled -
  connections through the port-forward opened and then starved forever
  ("connects but never answers"), while in-guest loopback answered in
  ~1.5 ms and SMTP ports flowed. The module now opens the httpBind port
  exactly when the bind is non-loopback (README ledger (k)).
- Demo-VM provisioning silently no-op'd: the oneshot's bare `curl` is
  "command not found" under systemd's minimal PATH (unit scripts do not
  inherit `environment.systemPackages`), and `|| true` masked it into a
  green unit that provisioned nothing. Now absolute store paths +
  `--max-time`, and the unit FAILS when the API readiness gate exhausts
  (README ledger (l)). Demo re-smoked end-to-end from the host after both
  fixes.

## [0.3.1] - 2026-09-17

### Added

- Docs: AGENTS.md records the flake-parts decisions (floating input +
  lock-pin policy, treefmt/`systems`/git-hooks rejections, reference-first
  migration rule with immediate eval guards); the README Pin-advance
  runbook gained the `flake-parts` dedupe step for the next SystemNix
  bump and the `dovecot2.protocols` expected-noise note

### Changed

- flake.nix migrated to flake-parts (hercules-ci), following the
  nix-international-telephony / SystemNix pattern. Exported surface is
  unchanged - `nixosModules.{default,mail-server,dmarc-monitor}`, the
  four checks (CI lockstep + shape guards hold verbatim), devShells,
  alejandra `nix fmt`. One new input: `flake-parts` with
  `nixpkgs-lib.follows = "nixpkgs"`, so the compat-doctrine nixpkgs rev
  stays the only nixpkgs in the lock. Release-tag consumers are
  unaffected; on the next bump they can dedupe the new input with
  `inputs.nix-email.inputs.flake-parts.follows = "flake-parts"`.

### Fixed

- Nothing yet.

## [0.3.0] - 2026-09-17

### Added

- Local `pre-push` hook (`.githooks/pre-push`, wired via the existing
  `core.hooksPath`) running `nix fmt -- . --check` so an unformatted tree
  fails the push locally instead of going red on master; CONTRIBUTING
  gained a "Formatting gate (pre-push)" section
- `stalwart-e2e`: direct `jq -e '.data.errors | length == 0'` assertion on
  the DKIM dual-sign `/api/reload` response - a re-broken reload now fails
  on the precondition itself, not one step later via "DKIM signer not
  found" (response shape source-verified against stalwart v0.15.5)

- CI pipe-lint step (fail-closed): bans `producer | grep/tail/head`
  assertions inside `tests/*.nix` testScripts - under the test shell's
  pipefail, `grep -q`'s early exit EPIPEs the producer (observed in CI as
  curl exit 23 on a MATCHING payload) and the negated form can
  phantom-green. The gawk 5.x `\b`-is-backspace trap (a never-firing false
  green) was caught by a local negative test and fixed to a character-class
  boundary (`.github/workflows/ci.yml`)
- All remaining piped in-VM curl assertions converted to dump-to-file +
  grep-the-file (the pipe-lint found its own offenders)
- Flake `devShells.default` (alejandra + python3) for `nix develop` and
  tool runners; the `outputs` signature fixed to an open pattern (a closed
  pattern without `self` broke evaluation - Nix always passes `self`)
- `.github/dependabot.yml`: weekly grouped github-actions bumps (Renovate
  keeps the nix side, approval-gated); `.gitignore` python tooling
  artifacts; d2 edge-label rewrap so labels parse as single strings
- README: CI badge, `parsedmarc-e2e` listed in the verified-checks section
  (was missing), POP3 + FTS-offload non-goal notes, and an "External
  upstream issues" ledger block (#563651, #563652 with status)
- CI: tag-push trigger (`on.push.tags: ["v*"]` - releases now run CI) and
  branch protection on master (`nix flake check` required, linear history)
  (`.github/workflows/ci.yml`)
- `parsedmarc-e2e`: POSITIVE TLS-handshake assertion (dovecot journal
  `imap-login: Logged in: ... TLS, session=` line, transcript-derived),
  replacing absence-of-failure checking (`tests/parsedmarc-e2e.nix`)
- Upstream filings (2026-09-16): NixOS/nixpkgs#563777 (parsedmarc unit has
  no Restart policy), mjs/imapclient#662 (`starttls()` assigns read-only
  `IMAP4.file` on Python 3.14; supersedes the earlier "file it" TODOs);
  cross-link comment on nixpkgs#563652; README external-issues ledger
  extended with both
- `stalwart-e2e` DKIM dual-sign subtest: `POST /api/dkim` (Ed25519
  keygen, default id `ed25519-<domain>`), public-key readout shape
  asserted, then one submission carrying BOTH `a=rsa-sha256` and
  `a=ed25519-sha256` DKIM-Signature headers (declarative rsa block +
  API-created ed25519 key) (`tests/stalwart-e2e.nix`)
- dmarc-eval contract extensions: `settings.general.offline` passthrough
  grep and `pkgs.nixosOptionsDoc` rendering assertions
  (`dmarc-monitor`/`RETENTION`/`parsedmarc.ini` survive option-docs
  rendering) (`tests/dmarc-eval.nix`)
- CI actionlint step (`nix run nixpkgs#actionlint` after the YAML parse;
  registry pin deliberate) (`.github/workflows/ci.yml`)
- README: "Per-account semantics" section (quota = integer bytes on the
  principal, accepted-at-SMTP/retried-forever; catch-all `"@domain"`
  literal disables strict 5xx rejection and cannot coexist with it;
  negative-cache ordering) and the nixos-mailserver thin-wrapper lessons
  note; CONTRIBUTING: d2 `--layout=elk` SVG regen command
- mailsuite auto-STARTTLS opt-out issue draft, all 5
  verify-before-filing gates passed (no knob on master - `imap.py`
  byte-identical to 2.3.1; parsedmarc#534 is the same trap); filing
  user-gated (`docs/planning/mailsuite-starttls-issue-draft.md`)

### Changed

- Refreshed the committed `current` architecture SVG after a full
  label-level d2↔SVG re-diff (50/50 text nodes identical; the byte drift
  was elk-geometry only from d2 version churn)
- docs-health AUDIT (2026-09-16): all 21 `2026-0*` historical snapshots
  annotated inline (done-at hashes / verified-evidence / won't-implement
  verdicts) and archived under `docs/{status,planning,reviews}/archived/`;
  every open item re-verified against the tree and harvested into
  TODO_LIST/ROADMAP; TODO_LIST rebuilt from the harvest
- README verified-facts ledger: five new source/binary-verified traps
  (Stalwart TOML quoted-dotted-header rejection; mailpit freeform dashed
  flag names + `smtp-auth-allow-insecure` for plaintext auth;
  `eval-config.nix` vs `nixos/default.nix` import contract; swaks
  `--attach` @-prefix for real file attachments; incoming
  `/api/reports/dmarc` vs outbound `/api/queue/reports` endpoints)
- Release notes v0.1.0/v0.2.0 pinned with the exact nixpkgs lock
  `rev`/`narHash` both releases shipped with (GitHub releases, 2026-09-16)
- Renovate verdict: the app NEVER ran on this repo (no
  Dependency-Dashboard issue, zero branches/PRs); install-or-drop is a
  user decision, TODO_LIST row converted to user-blocked (2026-09-16)
- AGENTS.md: host-spike DEAD END note (replaces the stale "much faster
  than the VM" claim), swaks python-sink forensics recipe, `rg -rn`
  footgun, and the local GC-root debug recipe
  (`nix build -o /tmp/st-e2e-root .#checks...stalwart-e2e`; CI-side
  gc-roots pointless - CI keeps check paths alive for the log window)
- docs-health AUDIT, second pass (2026-09-16 evening): the seven
  2026-09-16 status reports annotated inline (per-item done /
  won't-implement / routed verdicts citing commits and evidence) and
  archived under `docs/status/archived/` - `docs/status/` now holds only
  the archive. Every open item re-verified against the tree
  (PR #1 MERGED 16:08 UTC; CI green on HEAD; `data.errors` assertion
  confirmed still absent; dmarc-eval assertions confirmed present) and
  harvested: TODO_LIST rebuilt to 17 open rows (0.3.0 release now
  UNBLOCKED, reload-precondition assertion, pre-push fmt hook,
  branch-protection policy decision, SystemNix row extended with cache
  hygiene, a 3-row Low hygiene tier), README gained a "Development"
  section (devShell, gate hierarchy, no-pipes rule) plus the #563652
  dotlambda/#663 watch note, ROADMAP pruned of shipped items (CI,
  formatter, upstream filings, aarch64 decision) and extended (reload
  -smoke ops idea, treefmt-vs-alejandra tradeoff, aarch64 `--all-systems`
  residue), FEATURES `dmarc-eval` row now carries the offline +
  option-docs assertions, and the AGENTS deadnix wording was corrected
  (report-only default; BuildFlow's auto-fix is the removal path)

### Fixed

- `stalwart-relay-e2e` green (was eval-broken, never CI-red): null-relay
  config eval now uses `nixos/lib/eval-config.nix` (the pinned nixpkgs'
  `import "${pkgs.path}/nixos"` rejects a `modules` argument), the
  eval-forcing log line targets the smtp node (two-node test has no
  `machine`), and the relay-side Mailpit gets a plaintext SMTP auth file
  with dashed freeform flags (`tests/stalwart-relay-e2e.nix`)
- `stalwart-e2e` native-ingestion subtest green: `report.analysis`
  settings nest as real attrs (dotted-string keys render a quoted TOML
  header Stalwart rejects), swaks attaches the DMARC sample with the
  @-prefix, and the store poll reads `/api/reports/dmarc` (incoming
  reports) instead of `/api/queue/reports` (the outbound queue - same
  response shape, permanently `total:0`; items are `<id>_<expires>`
  strings) (`tests/stalwart-e2e.nix`)
- `stalwart-e2e` DKIM dual-sign leg red→green: `POST /api/dkim` writes
  `signature.<id>.*` store-only (`config.set` does no broadcast/rebuild),
  and `GET /api/reload` silently no-ops without swapping the core while
  ANY config error exists - the DNS-less VM's pyzor build error pinned
  that. Fix: test-side `spam-filter.pyzor.enable = false` (pyzor was never
  functional without DNS) + explicit `/api/reload` before submission;
  journal-hygiene count 2→1 accordingly (both traps source-verified
  2026-09-16, ledgered) (`tests/stalwart-e2e.nix`)

## [0.2.0] - 2026-09-15

### Added

- `services.mail-server.relay` option: outbound smarthost relaying via
  verified `queue.route.<id>` + `queue.strategy.route` generation (v0.15.5
  source-verified key set, IfBlock indexed-key shape, eval assertions for
  IP-literal and half-configured auth), `modules/mail-server.nix`
- `stalwart-relay-e2e` two-node VM test: Stalwart + Mailpit smarthost -
  non-local submission transits the relay, local routing never leaks to it,
  relay hostname resolved via dnsmasq (Stalwart's resolver ignores
  /etc/hosts) (`tests/stalwart-relay-e2e.nix`)
- `metrics.enable` wrapper option wiring `metrics.prometheus.*`, with a
  `/metrics/prometheus` format assertion in the E2E
- `directoryCacheTtlNegative` wrapper option
  (`directory."internal".cache.ttl.negative`)
- `certificate` option tier (`self-signed | acme | manual`) with
  completeness assertions and ignore-warnings; manual mode registers the
  cert as the SNI catch-all via `certificate.<id>.default` (v0.15.5
  source-verified)
- NixOS warning when `httpBind` is non-loopback (README listener doctrine)
- `stalwart-e2e` subtests: DKIM signing (declarative `signature.<id>`,
  header asserted on the stored message), journal hygiene (exactly the 2
  known-benign config-build errors), restart persistence, offline
  backup/restore drill (`--export` → wipe → `--import`)
- `dmarc-eval`: parsedmarc >= 11 version floor guard and forced rendering of
  the real unit config (the ini generation with secret replacement is now
  actually exercised); `StateDirectory` wiring asserted
- CI: `.github/workflows/ci.yml` - fail-closed `nix flake check` with an
  expected-checks guard (asserts every check exists before the gate runs)
- `CONTRIBUTING.md` (verified-facts ledger rules), `docs/THREAT_MODEL.md`
  (loopback-guard boundaries, admin exposure policy, secret inventory),
  `renovate.json` (nix manager, approval-gated, SystemNix pairing note),
  `git-town.toml`
- `nix fmt` support: flake `formatter` output (alejandra) + one full
  formatting pass over all `.nix` files
- GitHub repo topics (mail, nixos, nixos-module, stalwart, dmarc,
  email-server, nix-flake)
- `stalwart-e2e` delivery-behavior subtests: alias (second `emails` entry)
  and catch-all delivery, over-quota message accepted at SMTP but never
  delivered, GTUBE spam detection (X-Spam-Status tagging; v0.15.5 files NO
  Junk folder by default - ledger entry), and the
  negative-cache poisoning + low-TTL recovery regression pair
  (`directoryCacheTtlNegative = 5` in the test)
- `parsedmarc-e2e` VM test fixes for the Dovecot 2.4 pin: explicit
  `dovecot_config_version`/`dovecot_storage_version` (nixpkgs localMail
  omits them), the renamed `dovecot.service` unit (was `dovecot2.service`),
  a plaintext dovecot fixture (mailsuite auto-activates advertised
  STARTTLS; no cert material in the VM - WRONG_VERSION_NUMBER), and
  corrected sample-report assertions (parsed org_name is "XYZ
  Corporation"; `jq -e` without slurp)
- `LICENSE` (MIT); `docs/THREAT_MODEL.md` extended with the attacker-scenario
  table and the out-of-scope/consumer-responsibilities list
- `stalwart-e2e` over-quota subtest asserts the queue's retry in the journal
  (`Message rescheduled for delivery`, the observed signature - the
  code-level reason `Mailbox over quota.` at `delivery.rs:225` is NOT logged
  at default verbosity; the first attempt to assert it failed the gate and
  the transcript fixed it)
- `parsedmarc-e2e` asserts the runtime ini is provably free of the inert
  `[elasticsearch]` section (parsedmarc merely starting was necessary but not
  sufficient evidence), and the aggregate-report wait tightened 300 s → 120 s
  (a healthy parse takes ~9 s)
- `dmarc-eval` asserts `ExecStartPre` ORDER - the module's ini-writing step
  plus the wrapper's strip script (>= 2 entries, strip last) - so `lib.last`
  remains a real ordering proof rather than a string's last character
- CI asserts the aarch64 check-set SHAPE (`attrNames`, genuinely
  arch-independent - forcing the outPath needs to BUILD the aarch64 strip
  script, which fails without emulation, as the first CI run proved); the
  deep aarch64 build of `dmarc-eval` was verified green locally with
  emulation, so the aarch64 posture is no longer documentation-only. CI also
  gained fail-closed action-SHA validation by fire: the workflow's pinned
  action SHAs never existed (one digit off on checkout v4.2.2) and were
  repinned from the real tag refs after the first-ever run failed at Set up
  job
- `docs/THREAT_MODEL.md` gained the catch-all enumeration-tradeoff row;
  AGENTS.md gained a working-rules section (mechanical gate pattern,
  identifier extraction, root-file existence check)
- CI enforces alejandra formatting (`nix fmt -- . --check`, fail-closed) -
  the gate previously parsed Nix but let style drift ship; a pre-existing
  `(sendEmail)` paren slip in `tests/parsedmarc-e2e.nix` was the proof it
  could. NOTE: bare `nix fmt` dies on alejandra 4.0.0 (stdin mode) - the
  invocation is `nix fmt .` (AGENTS documents it)
- Verified-facts ledger: the 0.15.5 sieve/Junk-filing architecture entry
  (settings scripts cannot `fileinto`; delivery runs only the per-account
  active script from the store) - source-verified while implementing the
  wrapper-owned Junk filing the user had chosen; the finding overturned the
  settings-based plan and the decision is re-posed in ROADMAP open question 6
- License CONFIRMED as MIT by the user (2026-09-15, after an intermediate
  rejection); `LICENSE` stands as shipped
- `parsedmarc-e2e` TLS node: the production-shaped IMAPS collection path
  (port 993, `ssl=True`, mailsuite DEFAULT certificate verification via
  `create_default_context` against a machine-trusted self-signed fixture
  CA with proper SANs - not a skip-verification shortcut); the ini shape
  (`ssl=True`, `port=993`, no `skip_certificate_verification`) is asserted
  and the report round-trips over the TLS path (`tests/parsedmarc-e2e.nix`)
- `parsedmarc-e2e` CSV sink row-count assertion (header + >= 1 data row)
  instead of bare `test -s`
- `stalwart-e2e` over-quota subtest now proves the RETRY LOOP (a SECOND
  `Message rescheduled for delivery` line, observed ~120 s after the
  first), not a one-off requeue; the two RCPT probes' resolver-timeout
  cost is measured per run (~65 s each) so the runtime budget is
  documented, not assumed
- CI: strict lockstep guard - the flake's declared check set and CI's
  expected-checks list must match EXACTLY (a vanished check AND an
  unregistered new check both fail the gate); local negative-test proof
  recorded
- `tests/fixtures/debug-template.py`: the proven VM debug-loop script
  pattern (per-listener port waits, provision-before-SMTP, file-based
  greps, journal dump) preserved in-tree
- README: "Pin-advance runbook" (both-locks-together bump procedure +
  workaround-retirement re-check checklist: imapclient py3.14 starttls,
  host-less `[elasticsearch]` emission, 0.15.5 key-set re-verification),
  cross-linked from the module comments; SystemNix wrapper pointer in the
  go-live runbook; pin-discipline rationale (hard rev vs `?ref=master`);
  capability-audit ledger entry (v0.15.5 git-tag source grep: DKIM
  rotation/automated DNS are 0.16-only; native report ingestion, OIDC,
  TOTP, encryption-at-rest, autoconfig, POP3, JMAP-WS present; PROXY
  protocol absent) with verdicts in the Pareto plan §10

### Changed

- aarch64 posture: one emulated `stalwart-e2e` run attempted (qemu
  binfmt + TCG) - the aarch64 guest builds and boots, but boot alone
  (~6 min) exceeds the test driver's shell-connect timeout and a full
  E2E would run over an hour; decision documented in the flake trap
  comment: manual-only, not CI-worthy
- parsedmarc wrapper now sets `StateDirectory` + `ReadWritePaths`: the
  nixpkgs unit runs as a DynamicUser with no writable state, so the default
  `/var/lib/parsedmarc/reports` output could never have worked (found by
  forcing the unit; parsedmarc 11.0.1 makedirs()es the output dir as the
  dynamic user) - `modules/dmarc-monitor.nix`

### Fixed

- The two diagnosed nixpkgs bugs are now filed upstream and linked from
  the README ledger entries: NixOS/nixpkgs#563651 (host-less
  `[elasticsearch]` section with `provision.elasticsearch = false`) and
  NixOS/nixpkgs#563652 (imapclient 4.0.1 `starttls()` assigns the
  read-only `imaplib.IMAP4.file` on python 3.14)
- parsedmarc dies at its first IMAP connect on this nixpkgs pin
  (imapclient 3.1.0 assigns `imaplib.IMAP4.file`, read-only since python
  3.14; AttributeError, exit 255). The wrapper pins the unit's binary to
  the same parsedmarc 11.0.1 built on python 3.13 (same rev, same
  contract); `dmarc-eval` asserts the pin (README ledger entry;
  upstream-able)
- parsedmarc unit fails to start with parsedmarc 11 ("hosts setting
  missing from the elasticsearch config section"): nixpkgs' module
  materializes a host-less `[elasticsearch]` section (cert_path + ssl
  survive the empty filter) even with `provision.elasticsearch = false`.
  The wrapper now strips that section from the rendered ini (guarded:
  only while ES is off), and `dmarc-eval` asserts the workaround
  (README ledger entry; upstream-able)
- `dmarc-eval` encoded the wrong `_secret` contract: the nixpkgs ini
  generator requires an absolute path STRING (`isString` gate) and throws on
  path values - a real host unit would have failed to build its config. The
  ledger entry was corrected accordingly (README)
- Relay E2E transcript assertion now accepts the observed `<~*` swaks marker
  (550 RCPT refusal arrives with the timeout-receive variant, not `<-` /
  `<**`); lesson recorded in the README ledger
- The over-quota citation was corrected to `delivery.rs:225` (the quoted
  reason line) in the README ledger and the test comments - the earlier
  `:223` pointed one statement short of the string it claimed

## [0.1.0] - 2026-09-14

### Added

- NixOS flake exporting `nixosModules.default/.mail-server/.dmarc-monitor`,
  nixpkgs pinned to SystemNix's lock rev (`eaad089`, NixOS 26.11)
- `services.mail-server` wrapper: RFC listener set (25/587/465/993 + loopback
  http), FQDN assertion, `certificate.self-signed = true` default so
  implicit-TLS works out of the box (`modules/mail-server.nix`)
- `services.dmarc-monitor` wrapper: parsedmarc with heavy sinks forced off,
  JSON/CSV output directory default, `_secret` password pattern
  (`modules/dmarc-monitor.nix`)
- `stalwart-e2e` VM test: real Stalwart 0.15.5 - declarative fallback-admin
  bootstrap, domain/account provisioning via the management API, unknown
  recipient 550 rejection, authenticated submission on 587 delivering into a
  real INBOX fetched over IMAPS, no-crash journal gate (`tests/stalwart-e2e.nix`)
- `dmarc-eval` eval-contract test for the dmarc-monitor wiring
  (`tests/dmarc-eval.nix`)
- README verified-facts ledger (fact + method + date; zero unverified claims)
  and go-live runbook: Hetzner port policy (ports 25/465 blocked by default,
  per account, both directions - verified against official docs), outbound
  relay recipe (`queue.route` + `queue.strategy.route`, incl. the IfBlock
  indexed-keys and DNS-hostname gotchas from the live Mailpit spike), native
  `stalwart --export`/`--import` backup, metrics endpoint, DKIM/ACME key
  names, directory negative-cache poisoning (1h TTL) and the
  provision-before-SMTP ordering rule, `roles: ["user"]` requirement for
  API-created accounts
- Repository hygiene: `.gitignore`, `dprint.json` (json/yaml/markdown/
  dockerfile), GitHub publication (public repo)
- Docs-health pass (2026-09-14): living docs `TODO_LIST.md`, `FEATURES.md`,
  `ROADMAP.md`, this changelog; historical reports annotated

### Changed

- `services.mail-server` firewall behavior: opens exactly the four public
  listener ports (25/465/587/993) via an explicit list; nixpkgs'
  `openFirewall` is now disabled by the wrapper because it would also punch
  the loopback-only admin port (8080) through the firewall on every interface
  (`modules/mail-server.nix`)
- `stalwart-e2e` check restricted to x86_64-linux (aarch64 VM test was a
  never-executed slow-TCG trap; `dmarc-eval` stays arch-independent)

### Fixed

- E2E delivery: provisioning moved before all SMTP traffic - a MAIL FROM/RCPT
  probe against a not-yet-provisioned domain poisons the directory negative
  cache and routes mail to the MX path for 1 hour
- E2E assertion bugs: `curl -f` exiting 22 on the expected 401; API-created
  accounts need `"roles": ["user"]` or submission is refused 550 5.7.1
- Hostname option example genericized from a real-looking domain to
  `mail.example.com` (recon-value hardening of the public repo)
