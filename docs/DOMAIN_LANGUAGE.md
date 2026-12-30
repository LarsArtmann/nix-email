# Domain Language

First draft 2026-10-31 (Ω-plan task E6; the "terms stabilize post-v0.5.0"
precondition is met - v0.5.0 shipped 2026-10-28). This file holds the
LANGUAGE of the mail stack: what each term MEANS and which document owns
the FACTS. The README "Verified-facts ledger" remains the single source
of truth for behavior; entries here point at it and never restate
transcript detail.

Bounded contexts: the wrapper and its fleet (consumption), the Stalwart
provisioning plan dialect (the core model), outbound delivery, inbound
protection, DMARC monitoring, delivery facts, and the store lifecycle.

Scope: this is the MAIL domain's vocabulary. Repo-meta terms ("front
door", "text gate", "lockstep check", "Contents") deliberately live in
CONTRIBUTING's gate sections instead, so a reader of the mail model never
has to wade through linting jargon.

## The wrapper and the fleet

- **Wrapper** - this flake's three NixOS modules, `services.mail-server`
  (the Stalwart 1.x mail stack, wrapper-owned version policy; see
  "Vendor train"), `services.dmarc-monitor`
  (parsedmarc) and `services.mail-facts` (the receiver module; see
  "Delivery facts"). Defaults are `mkDefault`; consumers override through
  `services.stalwart.settings` / `services.parsedmarc.settings`. The
  name `services.stalwart-mail` is FORBIDDEN (nixpkgs rename-alias
  collision - see AGENTS.md Conventions).
- **Consumer** - a flake that imports this one. The only production
  consumer is SystemNix (the fleet host). Consumers layer their own
  sops secrets, ports, Gatus checks, and backups; those belong to the
  consumer, never here (AGENTS.md "SystemNix layers").
- **Consumer contract** - the eval-only check a consumer repo runs
  against this wrapper (SystemNix `nix-email-contract`, pbx-artmann
  `nix-email-contract` + `-flip`/`-cut`/`-retire`). A change to what
  the wrapper RENDERS is checked against them first, read-only
  (`--override-input nix-email <tree> --no-write-lock-file`); a break
  is handed off as a TODO_LIST row tagged `(repo: <name>)`, never by
  editing the consumer's tree.
- **Vendor train** - the packages this repo vendors AHEAD of the pin
  under the all-latest doctrine (`pkgs/stalwart_1`,
  `pkgs/parsedmarc`, and `pkgs/stalwart-migrate` while the pin's
  migration tool lags the deployed server line): the wrapper DEFAULTS,
  newer than the pin's own attrs with the same names. Current numbers
  live in the README status blockquote and ledger only.
- **Re-vendor** - the deliberate merge of an upstream module copy
  (the vendored module, a vendored package expression) onto a newer
  upstream head. It is never a side effect of a version bump: the
  local deltas (`VENDOR PATCH` / `LOCAL DELTA` in-file) are re-applied
  one by one and the consumer contract runs first.
- **Upstream-flake pattern** - SystemNix floats this repo's `master`
  input (`nixpkgs.follows`), so a commit here reaches the fleet at
  THEIR next build; the operative compat contract is the follow, not a
  hard pin.
- **Pin / lock rev** - the `nixpkgs` input rev in `flake.lock`
  (currently `23bf3288`, 2026-12-16; advanced from `fe132422` on
  2026-12-02 and from `c555305` on 2026-12-28), which decides which stalwart and
  parsedmarc versions the pin ships (the wrapper defaults are the
  VENDORED-AHEAD packages and can be newer). Every "pinned version"
  claim must be grounded in the lock, never the registry: read the rev
  from `flake.lock`, then `nix eval --impure --json --expr 'let p =
  (builtins.getFlake "github:NixOS/nixpkgs/<rev>").legacyPackages.x86_64-linux;
  in p.<attr>.version'` (top-level flake outputs do not expose
  `python3Packages`; wrap `getFlake` in parentheses).
- **Vendored module** - `modules/stalwart-module/`, the nixpkgs
  Stalwart 0.16 provisioning module copied in-tree while upstream PR
  #552103 is open, pinned to the PR's ORIGINAL head `9b15e1f`. The PR
  was rewritten on 2026-11-30 (new head `08a36c1`, consumer-breaking
  `provision.url` -> `provision.urls`), so moving to it is a re-vendor,
  not a bump. Retires (with a checklist in its header) when the PR
  merges into the pinned rev.
- **Datastore descriptor** - `services.stalwart.settings`, the rendered
  `config.json`: ONLY the store backend descriptor on 0.16. It is NOT a
  general config surface - listener/provisioning intent goes through
  the wrapper options and the plan, and static `server.listener` keys
  are silently ignored by the 0.16 binary (README ledger).

## Provisioning and the plan dialect

The core model: the desired state of Stalwart's store is a LIST of
JSON operations applied sequentially by `stalwart-cli apply`.

- **Plan** - that op list. The wrapper renders it from
  `services.stalwart.provision` (merged wrapper + consumer sets);
  `provision-plan-eval` pins its shape.
- **Operation (op)** - one plan entry. Verbs: `update` (patch an
  existing object), `upsert` (patch-or-create), `reconcile` (make the
  set EXACTLY the listed objects - deletes unlisted rows). Ops apply
  SEQUENTIALLY.
- **Singleton** - an entry under `provision.singletons`: one object per
  class, applied as an `update` op (e.g. `MtaOutboundStrategy`,
  `Metrics`). Has no set semantics of its own.
- **Reconcile set** - an entry under `provision.objects` with
  `reconcile = true` (wrapper-owned today: `NetworkListener`,
  `SpamDnsblServer`, plus the idempotence postures an opt into). Only a
  reconciled declarative set converges when upstream adds default rows
  (the 0.16.22 broken-DNSBL lesson; 0.16.24 made upstream rule updates
  insert-only for existing installs).
- **Match property (`matchOn`)** - the fields an upsert matches an
  existing row by. An upsert patching an existing object MUST carry its
  match property (`name` for Domain; Account match keys must be
  explicit because value-matching breaks once secrets are hashed). The
  one exception class: `MtaInboundThrottle` has no `name` - its match
  key is `description`.
- **Scope** - an optional partial object value restricting which rows a
  reconcile may DELETE. The guarded form of any destructive retirement
  (see "reconcile-destroy pattern").
- **Object id / `#id` reference** - set entries are keyed by id; other
  plan positions reference them as `#id`. References resolve ONLY
  against EARLIER ops in the SAME plan.
- **Provision-before-probe** - ordering doctrine: any SMTP probe
  against a domain that is not yet provisioned poisons the directory
  negative cache and routes that domain to MX instead of local
  (`directoryCacheTtlNegative` is the TTL knob). Catch-alls must land
  AFTER unknown-recipient probes (they make every local part
  deliverable and silently disable 5xx rejection for the domain).
- **Catch-all** - `Domain.catchAllAddress` pointing at an ACCOUNT's
  email address (the 0.16 object model; the 0.15 `"@<domain>"`
  principal shape is dead).
- **Quota** - `quotas.maxDiskQuota` (bytes) on the User object. Per-
  account data, deliberately not a wrapper option. Over-quota mail is
  SMTP-ACCEPTED but never delivered.
- **Synthesized address** - the wrapper builds account email addresses
  from local part + the provisioned domain; IMAP/JMAP login keys on the
  SYNTHESIZED address, not the principal name (0.16 schema).
- **Journal silence** - the 0.16 default-verbosity behavior where the
  journal prints nothing per-message (quota/retry/reschedule lines from
  0.15 are gone). Consequences: delivery-absence assertions are
  IMAP-absence + journal-silence, never SMTP refusal or journal grep.

## Outbound delivery

- **Direct-to-MX** - the default outbound posture (`relay = null`):
  Stalwart delivers via DNS MX itself.
- **Smarthost / relay** - an authenticated submission target
  (Resend in the fleet design) that takes every non-local message.
  Wrapper shape: `services.mail-server.relay`.
- **MtaRoute** - the store row describing a relay target (Relay
  variant: host, port, TLS mode, and since Stalwart 1.2.2 a tagged
  `auth` object - `None`, `Basic`, `OAuthToken`, `OAuthClient` - that
  replaced the flat `authUsername`/`authSecret` pair; the wrapper
  renders both dialects version-aware).
- **Route expression / MtaOutboundStrategy** - the singleton deciding
  per-message routing: `is_local_domain -> 'local'`, else the relay's
  route id (or `'mx'` when direct-to-MX). The 0.16 replacement of the
  0.15 `queue.route`/`queue.strategy.route` TOML pair.
- **Reconcile-destroy pattern** - retiring a wrapper option (e.g.
  `relay = null`) stops EMITTING its derived objects but does NOT
  retire the store rows (the plan is upsert-only per set). Remedy: a
  one-shot, scope-pinned empty reconciled set on the affected class
  (documented beside the `relay` option, mail-server.nix header).
  Blanket reconcile on a consumer-extensible class is forbidden - it
  would destroy consumer-declared rows.

## Inbound protection

- **DNSBL** - DNS blocklist checks on the inbound SMTP connection.
  OFF by default in the wrapper (posture, not omission);
  `spamFilter.dnsbl` reconciles the (empty-by-default) server set.
- **Rate limiter / MtaInboundThrottle** - a Stalwart throttle row; the
  wrapper's `rateLimits` renders one with key vocabulary like
  `authenticated_as` and matches on `description` (it has no `name`).
  Its window is CLOCK-ALIGNED (`now / period` is part of the bucket
  key), so "3 per 1m" means 3 per wall-clock minute, refilling at
  every :00 - not 60 s after the first hit.
  Hardening defaults stay OFF by design.
- **Deliverability probe** - the wrapper's continuous self-check
  (`deliverabilityChecks` + the bundled probe binary): transport/TLS
  health on 25/465/587/993, DNS posture, DNSBL listing - textfile
  metrics for the consumer's scrape.

## DMARC monitoring

- **Aggregate report / ARF** - the feedback-report format mailbox
  providers send describing DMARC outcomes for a domain; parsedmarc
  ingests them.
- **parsedmarc / dmarc-monitor** - the report processor; the wrapper's
  second module (`services.dmarc-monitor`) runs it against the local
  IMAP mailbox that collects reports (localMail).
- **localMail** - the postfix maildir the monitor watches; the wrapper
  pre-creates it at BOOT via tmpfiles (a systemd `ReadWritePaths` `-`
  prefix is evaluated once at namespace setup and a later-created path
  never becomes writable - AGENTS.md Working rules).

## Delivery facts

The vocabulary of telling an application what happened to a message it
handed over. Two probes read the same server event stream: the journal
trail (every host, on by default) and the webhook tracer (only where a
consumer runs the receiver). The receiving service is a repository of its
own (`mail-facts`), so this flake owns the tracer and the MODULE that
runs the service on a host - never the service's code.

- **Fate** - what happened to one message over its life, told as Stalwart
  events: queued, delivered, deferred, DSN emitted, permanently rejected,
  or ingested locally (inbox, Junk, duplicate, ingest error). One message
  has ONE fate and MANY events; folding events into a fate is the
  receiver's job, never the wrapper's.
- **Journal trail** - the journald `Tracer` the wrapper always provisions
  (`deliveryTracking`, on by default). Description lines only: journald
  drops the tracer's field names, so a human reads it and an application
  cannot correlate it per message.
- **Webhook tracer** - the server's `WebHook` tracer, rendered by the
  wrapper ALWAYS (`deliveryTracking.webhook`) and off by default. It
  posts signed batches of events to a loopback receiver. The wrapper owns
  ONE row in the class and a consumer may add their own rows beside it.
- **Signed batch** - one HTTP POST body (`{"events":[...]}`) with an
  `X-Signature` header, an HMAC-SHA256 over the raw body keyed with the
  signing key. The receiver refuses an unsigned or mis-signed batch.
- **Signing key** - the HMAC secret. A systemd credential read from
  `deliveryTracking.webhook.secretFile`; the store holds only its
  credential PATH (a `File` secret), never the key.
- **Receiver** - the service listening on the loopback port
  (`http://127.0.0.1:<port>/hooks/stalwart`): the `mail-facts` service.
  Until a consumer enables the receiver module, the tracer stays off.
- **mail-facts** - the service and repository (its own repo since
  2026-12-22) that verifies batches, folds events into fates and hands
  out the per-message handle. Not part of this flake beyond the tracer
  it talks to and the module that runs it.
- **Receiver module** - `services.mail-facts`, the wrapper's third NixOS
  module. It runs the service binary under the invocation contract,
  switches the tracer on with the same port and the same key file, and
  provides the service user, the state directory and the hardening. It
  holds no code of the service: the package comes from the consumer,
  because the repository is private and this flake is public.
- **Invocation contract** - how the receiver module starts the service
  and passes its settings: the verb `serve`, five environment names
  (`MAIL_FACTS_ADDR`, `MAIL_FACTS_HOOK_PATH`, `MAIL_FACTS_SIGNING_KEY_FILE`,
  `MAIL_FACTS_STATE_DIR`, `MAIL_FACTS_LOG_LEVEL`) and readiness through
  sd_notify. One file is the source
  (`modules/delivery-facts-contract.nix`); the tracer's URL is built
  from it as well, so the server and the receiver cannot drift apart by
  spelling.
- **Stub receiver** - the test double that stands in for the private
  service in the VM test: the same invocation contract, a signature
  check against the same key file, two append-only files. It is never a
  package default.

## Store lifecycle

- **Store object** - a row in Stalwart's embedded store, as opposed to
  a **plan object** (a JSON entry in an apply op). Plans shape store
  objects; stopping the shaping never deletes them (hence the
  reconcile-destroy pattern).
- **Store boundary / poison class** - the 0.15 -> 0.16 store format
  break: a 0.16 binary PANICS on a pre-0.16 store AND poisons the
  settings subspace for 0.15.5 before dying. The unit guard
  (default.nix) and the migration script's preflight are the hard
  boundary; recovery mode runs on
  `STALWART_RECOVERY_MODE_PORT` (never assume 8080).
- **Snapshot-derived plan** - `stalwart-cli snapshot` output: id-keyed
  upserts WITHOUT Account matchOn. A known, accepted divergence from
  the wrapper's `match = ["name"]` plans (both work; do not "fix"
  either toward the other - README ledger).
- **In-place upgrade** - the next server train opening the previous
  train's store directly, with no migration tool (a 1.x-to-1.x move;
  0.15 -> 0.16 and 0.16 -> 1.x are migrations). Proven per server
  advance by the **upgrade rehearsal**, `stalwart-upgrade-e2e`: one VM
  boots the previous line, then switches to the next through a
  specialisation of its own system, the way a host deploys. A store
  created before 1.4.0 needs the one-shot restart afterwards (the
  README ledger).

## Anti-Language (words this repo deliberately does NOT use)

Mail-domain vocabulary only, like the rest of this file (repo-meta terms
live in CONTRIBUTING's gate sections - see the scope note at the top).
One row per term; a trailing `(context)` narrows a ban to that context.
Behavior facts stay in the README "Verified-facts ledger" - each Why cell
quotes this glossary and points at the code that pins the row.

| Banned                                                                          | Say instead                                                   | Why                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| ------------------------------------------------------------------------------- | ------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `services.stalwart-mail` (module option)                                        | `services.mail-server`                                        | Glossary ("The wrapper and the fleet"): "The name `services.stalwart-mail` is FORBIDDEN (nixpkgs rename-alias collision - see AGENTS.md Conventions)". AGENTS.md Conventions repeat it: "Wrapper options: `services.mail-server` / `services.dmarc-monitor` (NOT `services.stalwart-mail` - nixpkgs rename-alias collision)". The vendored module imports a rename alias for exactly that path - `lib.mkRenamedOptionModule ["services" "stalwart-mail"] ["services" "stalwart"]` (`modules/stalwart-module/default.nix`). Narrowed to the option: bare `stalwart-mail` remains the systemd unit name below stateVersion 26.05 (`modules/mail-server.nix`). |
| `auth_as`                                                                       | `authenticated_as`                                            | AGENTS.md Conventions: "key vocabulary `authenticated_as` (NOT auth_as)"; the README ledger's rate-limiting entry says the same. `authenticated_as` is the real key in the wrapper's `throttleKeyMap` (`modules/mail-server.nix`); in the code, `auth_as` appears only as the plausible-but-wrong spelling the eval contract requires to trip the assertion (`tests/module-import-eval.nix`).                                                                                                                                                                                                                                                               |
| `queue.route`/`queue.strategy.route` (0.15 TOML)                                | MtaOutboundStrategy route expression                          | Glossary ("Route expression / MtaOutboundStrategy"): "The 0.16 replacement of the 0.15 `queue.route`/`queue.strategy.route` TOML pair." The wrapper option behind it is `services.mail-server.relay`. The pair survives in the repo only as history in comments and option descriptions (`modules/mail-server.nix` header and `relay` description; `tests/stalwart-relay-e2e.nix`).                                                                                                                                                                                                                                                                         |
| `"@<domain>"` (catch-all principal)                                             | `Domain.catchAllAddress`                                      | Glossary ("Catch-all"): "`Domain.catchAllAddress` pointing at an ACCOUNT's email address (the 0.16 object model; the 0.15 `"@<domain>"` principal shape is dead)". The demo agrees - the pre-0.16 "@domain literal email" trick is gone (`flake-modules/demo-vm.nix`). What remains is 0.15 migration INPUT only: a store fixture carries `"@migrate.test"` (`tests/migrate-convert-eval.nix`) and the converter reads such addresses without ever rendering one (`modules/stalwart-module/migrate_v016.py`).                                                                                                                                               |
| blanket reconcile                                                               | scope-pinned empty reconciled set (reconcile-destroy pattern) | Glossary ("Reconcile-destroy pattern"): "Blanket reconcile on a consumer-extensible class is forbidden - it would destroy consumer-declared rows." The guarded form is documented beside `relay`: an empty reconciled set with its scope "pinned to the wrapper's routeId: reconcile deletes only rows matching the scope" (`modules/mail-server.nix` header). The phrase appears nowhere under modules, tests or flake-modules.                                                                                                                                                                                                                            |
| `create` (the wrapper's WebHook op)                                             | `upsert` on `url`                                             | Glossary ("Webhook tracer"): "The wrapper owns ONE row in the class". README ledger ("The wrapper's webhook tracer"): a `create` adds one row per apply, because the server assigns a new store id each time, while the `upsert` patched the same row through three applies on both server lines. Pinned by the op posture in `tests/provision-plan-eval.nix` and the store read-back in `tests/stalwart-e2e.nix`.                                                                                                                                                                                                                                          |
| `reconcile` (the WebHook class)                                                 | `upsert` on `url`, no scope                                   | Glossary ("Webhook tracer"): "a consumer may add their own rows beside it"; ("Reconcile-destroy pattern"): "Blanket reconcile on a consumer-extensible class is forbidden". The eval contract pins `reconcile = false` and no scope, and requires a consumer's own object to survive beside the wrapper's (`tests/provision-plan-eval.nix`); the VM test applies the wrapper plan after a consumer `create` and reads both rows back (`tests/stalwart-e2e.nix`).                                                                                                                                                                                            |
| inline signing key (`signatureKey` as a `Value` secret)                         | a `File` secret under a systemd credential                    | Glossary ("Signing key"): "the store holds only its credential PATH (a `File` secret), never the key". The contract requires `filePath` under `/run/credentials/` and no `secret` key on the wrapper's object (`tests/provision-plan-eval.nix`); the VM test reads the stored row back and refuses a `secret` anywhere in it (`tests/stalwart-e2e.nix`).                                                                                                                                                                                                                                                                                                    |
| `telemetry.events-dropped` (a 0.16 plan)                                        | the version-gated journal include set                         | Glossary ("Journal trail"): "the journald `Tracer` the wrapper always provisions". README ledger ("The wrapper's webhook tracer"): "v0.16.27 has no `EventsDropped` variant, v1.0.0 has it", and a 0.16 plan validator refuses the name. The wrapper adds the event only when `services.stalwart.package` is 1.x, pinned for both lines in `tests/provision-plan-eval.nix`.                                                                                                                                                                                                                                                                                 |
| `@type` in a `WebHook` body, an `events` map (a wrapper plan)                   | no `@type`, a unique array                                    | Glossary ("Webhook tracer"): "the server's `WebHook` tracer, rendered by the wrapper ALWAYS". README ledger ("The wrapper's webhook tracer"): the plan validator refuses both - "`WebHook` has unknown key `@type`" and "expected `set<enum<EventType>>` to be a unique array of `enum<EventType>` (got `object`)". The contract requires no `@type` key and reads the set as a list (`tests/provision-plan-eval.nix`).                                                                                                                                                                                                                                     |
| a default for `services.mail-facts.package`, a `mail-facts` input in this flake | the consumer supplies the package from its own input          | Glossary ("Receiver module"): "the package comes from the consumer, because the repository is private and this flake is public". `tests/mail-facts-eval.nix` pins both: the unset-package assertion fires, and a line that wires the repository as an input is named an offender.                                                                                                                                                                                                                                                                                                                                                                           |
| flags or template names for the receiver's settings (`--port`, `APP_ADDR`)      | the invocation contract's environment names                   | Glossary ("Invocation contract"): "five environment names ... One file is the source (`modules/delivery-facts-contract.nix`)". `tests/mail-facts-eval.nix` reads exactly those five names off the unit. A flag or a template name would be a second spelling of the same setting.                                                                                                                                                                                                                                                                                                                                                                           |
