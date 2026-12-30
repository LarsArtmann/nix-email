# nix-email

[![CI](https://github.com/LarsArtmann/nix-email/actions/workflows/ci.yml/badge.svg)](https://github.com/LarsArtmann/nix-email/actions/workflows/ci.yml)

Declarative mail stack for LarsArtmann hosts: an opinionated
[Stalwart](https://stalw.art) mail-server wrapper + a light parsedmarc
DMARC/TLS-RPT monitor, packaged as a NixOS flake for consumption by
[SystemNix](../SystemNix) (upstream-flake pattern, like InboxClean/DiscordSync).

Self-hosted **inbound** mail on a Hetzner VPS (the residential evo-x2 can
never be an MX), **outbound** relayed through Resend for clean-IP
deliverability, DMARC/TLS-RPT reports polled and parsed on evo-x2. Heavy
docker-first and search-backed stacks are deliberately rejected (see
[Non-goals](#non-goals)): Stalwart is one Rust binary with spam filter,
DKIM, JMAP, CalDAV/CardDAV and web admin built in.

**Try it:** `nix run github:LarsArtmann/nix-email#vm` boots the whole
stack in a throwaway VM (x86_64-linux) - accounts, ports and API probes
in [Quickstart](#quickstart-try-it-in-a-vm). Consuming it from a NixOS
host: [SystemNix integration](#systemnix-integration).

> **Status (2026-12-28, all-latest train on the `23bf3288` pin):**
> Stalwart **1.4.0** + webui **2.3.1** (vendored ahead of nixpkgs - the
> pin ships 1.2.4 + 2.2.0 - and IS the wrapper default since the
> 2026-11-15 flip, see [pkgs/stalwart_1](pkgs/stalwart_1/); built on
> rustc 1.100, which 1.4.0 requires; a 0.16 store must run the
> migration runbook BEFORE switching, with the vendored
> stalwart-migrate 1.2.0), parsedmarc **11.3.0** (vendored ahead of
> nixpkgs - the pin ships 11.0.4 - on the pin's mailsuite 2.3.7,
> carrying the 11.2.x/11.3.0 security fixes incl. GHSA-3588-2mr7-vrcm -
> see [pkgs/parsedmarc](pkgs/parsedmarc/)). `v0.5.0` is tagged and
> released on the 1.0.3 line; this train is unreleased. The nixpkgs pin
> moved with the train, `c555305` -> `23bf3288` (pairing doctrine;
> SystemNix's lock has carried it since 2026-12-17). Verified on the
> new train 2026-12-28: `nix flake check`, the five consumer contracts
> and the demo-VM drills. Two ride-alongs: every store created before
> 1.4.0 needs ONE post-upgrade restart with
> `STALWART_UPDATE_ROLE_PERMISSIONS=true` (ledger "Stalwart 1.x", the
> 1.2.4 -> 1.4.0 delta), and since 1.3.1 unauthenticated mail without a
> `From` header is refused at DATA (same entry). The previous advance's
> ride-alongs (the 1.2.4 one-shot, 0.16.26
> x86-64-v2 CPUs, the localMail storage contract, the
> `provision.opensearch` port) are recorded in
> [CHANGELOG.md](CHANGELOG.md); live work in
> [TODO_LIST.md](TODO_LIST.md); the transcript-pinned fact set in the
> [ledger](#verified-facts-ledger-do-not-re-derive-from-memory).
>
> **Verified 2026-12-30** on `a835c95` and `2507bac`: CI on the origin
> is green again - run `52664697200` on `a835c95` (62 min: the one-job
> workflow compiled the four vendored packages alone for 51 min, then
> fourteen fast steps and `nix flake check` in 10 min 43 s) and run
> `52694993876` on `2507bac` (15 min 35 s: the package cache restored
> in 9 s and imported in 24 s, nothing compiled, `nix flake check` in
> 14 min 18 s). The 2026-12-24 paragraph below is the record of the
> runs that failed before; its count starts too late: the last success
> before these two was `47811508495` on `5d6a911` (2026-12-07),
> twenty-five runs failed or were cancelled in between, and the
> `0240496` run was cancelled like the others (its one green check
> was Dependabot). Two defects were found on the way and are fixed:
> `tests/stalwart-e2e.nix` restarted the provision while the
> boot-time apply was still running (`e657e10`,
> `docs/probes/2026-12-30-ci-interrupted-apply/`), and the daemon
> refused the restored package cache as unsigned (`2507bac`;
> CHANGELOG "Changed").
>
> **Verified 2026-12-30, in place:** a store written by the pin's 1.2.4
> opens in 1.4.0 without a migration tool. `stalwart-upgrade-e2e` boots
> one VM on the previous line and switches it to the vendored one
> (`switch-to-configuration switch` on a specialisation of the booted
> system); the password, a stored mail, a fresh plan apply and the
> role-permission one-shot are proven on the same store (ledger "Stalwart
> 1.x", item f). Green on its first VM run, locally and on origin CI
> (run `52771552709`).
>
> **Verified 2026-12-28** on the new train and the new pin
> (`23bf3288`): by `nix eval` the pin ships `stalwart_1` **1.2.4** +
> webui **2.2.0** + spam-filter **3.0.5** (no NixOS module),
> `stalwart_0_16` **0.16.27**, `stalwart-cli` **2.0.1**,
> `stalwart-migrate` **1.1.0**, parsedmarc **11.0.4**, mailsuite
> **2.3.7**, python3 **3.14.10**, imapclient **4.3.0**,
> `stalwart-vandelay` **2.0.1** (1.0.15 at `c555305`), imapsync
> **2.314**, bulwark **1.14.2**, and `pkgs.stalwart` is still the
> **0.15.5** line (PR #552103 OPEN as of 2026-12-28; head `08a36c1` -
> TODO_LIST). The wrapper defaults render server **1.4.0** + webui
> **2.3.1** + spam-filter **3.0.8** + parsedmarc **11.3.0**
> (demo-config eval), the demo port table is contract-pinned by
> `demo-eval`, and `packages.aarch64-linux.stalwart_1` evaluates to
> 1.4.0 (not in cache.nixos.org at the 2026-12-28 lookup, so an
> aarch64 host builds it locally). `nix flake check` is green on the
> train: the eleven eval-only checks, the VM battery 9/9 (a tenth VM
> test, `stalwart-upgrade-e2e`, joined on 2026-12-30;
> `stalwart-e2e` and `stalwart-e2e-v1` 22 subtests each,
> `stalwart-bind-e2e` 7, `stalwart-relay-e2e` 5, `stalwart-migrate-e2e`
> 10, `stalwart-migrate-1x-e2e` 11, `parsedmarc-e2e` 9,
> `deliverability-e2e` 7, `mail-facts-e2e` 6) and the text gates. The
> five consumer contracts pass against this tree (override input):
> SystemNix's `nix-email-contract` and pbx-artmann's four
> `nix-email-contract*` checks. Runtime re-verified on the demo VM
> (stalwart 1.4.0, a virgin store): the smoke is green with its new
> sixth leg (unauthenticated mail without a `From` header is refused
> `550 5.7.1 Missing author address in From header.` - the first run
> of the day was RED on that leg and found the change), the CardDAV
> suite reproduces its baseline in three runs (the single FAIL is the
> known T04.4; T04.5 returns 1 hit at query time and 3 after a pause),
> the metrics dump has 46 series with one new catalog entry
> (`stalwart_auth_credentials_required_total`), and the JMAP session
> shape is line-identical to the 1.2.4 excerpt -
> `docs/probes/2026-12-28-demo-smoke-1.4.0/`. The 0.16 -> 1.4.0
> migration rehearsal is green with the vendored tool 1.2.0, including
> the 1.4.0 role-permission one-shot -
> `docs/probes/2026-12-28-migrate-1x-rehearsal-1.4.0/`. NOT
> re-verified: a 1.2.x store opened by 1.4.0 in place (no such store
> exists on this host; the demo disk was virgin - proven in a VM on
> 2026-12-30, `stalwart-upgrade-e2e`, the paragraph above), the
> migration-path sweep of 2026-11-02, the Hetzner port-block policy
> (2026-09-14), and
> the flake check in origin CI (the paragraph below: run `52408858921`
> on `5277613` did not finish it), and the origin's formatting step
> (run `52515150406` on `2d556b5`, red on one unformatted TODO row; the
> formatted tree is local).

> **Verified 2026-12-24** on the train and pin of that day (1.2.4,
> `c555305`), after the honest
> tracking work landed (the webhook tracer and the receiver module
> [`services.mail-facts`](#module-servicesmail-facts), both 2026-12-23):
> `nix flake check` is green (the canonical set is
> `tests/check-expected.json`; its VM battery gained `mail-facts-e2e`) and the five consumer
> contracts pass against this tree (override input): SystemNix's
> `nix-email-contract` and pbx-artmann's four `nix-email-contract*`
> checks. CI on the origin is another matter: no run has succeeded since
> `47811508495` (2026-12-07; the `0240496` run of 2026-12-21 was
> cancelled too) - six early failures on a probe helper (one of
> the six read: the ruff step; fixed 2026-12-24), one at the text gates
> on a README claim of the same kind, one cancelled in the flake check
> while the runner compiled the vendored server from source (it has no
> binary cache for it), and one at the formatting step on a status
> report. So the next push alone will not turn CI green: the cache or
> the job budget comes first (both landed; the paragraph of 2026-12-30
> at the top of this block has the two green runs, and the two TODO
> rows are gone). It did not:
> the 1.4.0 train was pushed on 2026-12-29 (run `52408858921` on
> `5277613`), fourteen steps green and the flake check cancelled at
> its 55-minute job timeout while the runner compiled the server. An
> eleventh run (`52515150406` on `2d556b5`) died at the formatting step
> on a TODO row the daemon committed before the formatter ran (the fix
> is in the tree since `3af7380`). NOT
> re-verified: the demo-VM drills of the paragraph below (their dates
> stand).

> **Verified 2026-12-14** against the tree and pin of that day
> (`c555305`) by `nix eval`: the pin ships `stalwart_1` **1.2.0** (no
> NixOS module), `stalwart_0_16` **0.16.27**, `stalwart-cli` **2.0.1**,
> `stalwart-migrate` **1.0.9**, parsedmarc **11.0.4**, mailsuite
> **2.3.7**, python3 **3.14.10**, imapclient **4.3.0**,
> `stalwart-vandelay` **1.0.15**, imapsync **2.314**, bulwark **1.14.2**,
> and `pkgs.stalwart` is still the **0.15.5** line (PR #552103 OPEN as
> of 2026-12-13; head `08a36c1` - TODO_LIST). The wrapper
> defaults render server **1.2.4** + webui **2.2.0** + spam-filter
> **3.0.5** + parsedmarc **11.3.0** (demo-config eval), the demo port
> table is contract-pinned by `demo-eval`, and
> `packages.aarch64-linux.stalwart_1` evaluates to 1.2.4 (not in
> cache.nixos.org at the 2026-12-14 lookup, so an aarch64 host builds
> it locally). The VM battery is green 8/8 on that train
> (`stalwart-relay-e2e` on its re-run: the first run hit a host IO-storm
> timeout in `stalwart-provision`, diagnosed as environmental), and the
> five consumer contracts are green against this tree (override
> input): SystemNix's `nix-email-contract` and pbx-artmann's four
> `nix-email-contract*` checks. The option-name sweep was re-done
> (every `services.*` option path this README cites exists on the demo
> eval), and every `docs/probes/` path this README cites is present.
> Runtime re-verified on the demo VM (stalwart 1.2.4): the five-leg
> smoke is green (exit 0), the CardDAV probe reproduces its 17/18
> baseline twice (dialect unchanged), the metrics inventory is 41
> series with no diff vs 1.2.2, and the JMAP session shape is unchanged
>
> - `docs/probes/2026-12-14-demo-smoke-1.2.4/`. The 0.16 -> 1.2.4
>   migration rehearsal is green with the vendored tool 1.1.0, including
>   the 1.2.4 role-permission one-shot -
>   `docs/probes/2026-12-14-migrate-1x-rehearsal-1.2.4/`. NOT
>   re-verified: the migration-path sweep of 2026-11-02,
>   the Hetzner port-block policy (2026-09-14). SystemNix's contract has
>   been green since 2026-12-07 (it asserts the nested `relay.auth."@type"`
>   shape since their commit `c8fe7a846`; ledger "Stalwart 1.x",
>   relay-auth bullet).

> **Verified 2026-11-02** against that tree and the `fe132422` pin: every
> option name in the module sections, the migration script's
> marker/port/dump paths, the runbooks' package claims (`imapsync` 2.314,
> `stalwart-vandelay` 1.0.12, `parsedmarc` 11.0.2, `stalwart_0_16`
> 0.16.26 via `nix eval`), the demo port table (contract-pinned by
> `demo-eval`), the catalog exporter (selftest green) and every
> `docs/probes/` path this README cited (all present). GAPS, on their
> original dates: the Hetzner port-block policy (2026-09-14) and
> the upstream 0.16.23-0.16.26 delta details (2026-10-18) were not
> re-fetched, and JMAP behavior remains transcript-pinned to 0.16.22
> per the ledger's ride-along note.

## Contents

- [Quickstart: try it in a VM](#quickstart-try-it-in-a-vm)
- [Architecture](#architecture)
- [What is built and verified](#what-is-built-and-verified)
- [Module: `services.mail-server`](#module-servicesmail-server)
- [Migrating from 0.15 (the store guard + `stalwart-migrate-from-015`)](#migrating-from-015-the-store-guard--stalwart-migrate-from-015)
- [Module: `services.dmarc-monitor`](#module-servicesdmarc-monitor)
- [Module: `services.mail-facts`](#module-servicesmail-facts)
- [SystemNix integration](#systemnix-integration)
- [EventCatalog (catalog.home.lan)](#eventcatalog-cataloghomelan)
- [Go-live runbook (outline)](#go-live-runbook-outline)
- [Pin-advance runbook (consumer pin + workaround re-check)](#pin-advance-runbook-consumer-pin--workaround-re-check)
- [Development](#development)
- [Platform support](#platform-support)
- [Verified-facts ledger](#verified-facts-ledger-do-not-re-derive-from-memory)
- [Non-goals](#non-goals)
- [External upstream issues](#external-upstream-issues)
- [License](#license)
- [Security](#security)
- [Contributing](#contributing)

## Quickstart: try it in a VM

A reworked-for-0.16 demo stack with a runtime smoke behind it.
`nix run .#vm` (or `nix run github:LarsArtmann/nix-email#vm` from
anywhere; x86_64-linux) boots a throwaway QEMU VM with the full
mail-server stack, a declaratively provisioned `demo@mail.demo.test`
account, and a catch-all. All state dies with the process. Host-side
endpoints (bound to 127.0.0.1 only):

| Host port | Guest | Purpose                                                                                      |
| --------- | ----- | -------------------------------------------------------------------------------------------- |
| 18080     | 8080  | web admin (`/admin` bundle) / JMAP - admin login `admin` / `demo-admin` (systemd credential) |
| 2525      | 25    | SMTP (unauthenticated inbound; catch-all accepts ANY local part)                             |
| 2587      | 587   | submission, STARTTLS + AUTH (`demo@mail.demo.test` / `demo-nixemail-2026`)                   |
| 2593      | 993   | IMAPS (`demo@mail.demo.test` / `demo-nixemail-2026`)                                         |

0.16 notes: there is NO REST API (the 0.15-era `GET /api/principal` probe
is dead) - provisioning is the declarative plan applied by
`stalwart-provision` at boot, and the account password is
`demo-nixemail-2026` (0.16 enforces zxcvbn strength; `demo` is rejected).
The domain is `mail.demo.test`, not `mail.demo.invalid` - 0.16 hostname
validation rejects the special-use `.invalid` TLD. The demo boots the
wrapper DEFAULT - the Stalwart 1.x line (1.4.0 on the 2026-12-28 train;
1.2.4 on 2026-12-14; 1.2.2 on 2026-12-03;
the 2026-11-15 flip made it the default; a virgin demo store, no
migration needed). **Fresh 0.16.26 smoke:
DONE 2026-10-31** (anon JMAP session shape, AUTH submission -> IMAPS
round-trip, catch-all SMTP-accept + strict rejection outside the
provisioned domain; transcript
`docs/probes/2026-10-31-demo-smoke-01626/`); one-command re-smoke since
2026-11-01: `scripts/demo-console.sh` boots + `scripts/demo-smoke.py`
probes the legs (five then, a sixth since 2026-12-28 for the 1.3.1+
refusal of unauthenticated mail without a `From` header; transcript
`docs/probes/2026-11-01_demo-smoke-tooling/`).

The demo VM runs with `deliverabilityChecks` OFF on purpose: the probe
needs real DNS (MX/SPF/DMARC/DKIM + DNSBL zones) and a provisioned
canary account to be meaningful, and the slirp NAT demo has neither -
the battery would run all-WARN/FAIL noise, not signal. The probe's own
behavior is VM-e2e'd by `deliverability-e2e` against a real local DNS
zone instead (that test node is the reference posture for a real
host).

Known cosmetic startup noise in the demo journal: `Spam classifier model
not found` and `Resource error` lines (the spam-filter resource's ASN/GeoIP
CSV downloads from cdn.jsdelivr.net fail in the slirp NAT - non-fatal, the
lookups just miss).

One VM at a time per user: the demo disk lives at
`~/.cache/nix-email-demo/demo.qcow2` (2026-10-18: the app wrapper pins
`NIX_DISK_IMAGE` there - it is no longer CWD-relative, so boots never
pollute the working directory) and QEMU takes a write lock on it, so a
second concurrent `nix run .#vm` by the same user dies on the lock
(observed during the InboxClean spike, 2026-10-05). Serialize, or set
`NIX_DISK_IMAGE` yourself before `nix run .#vm`.

The disk is stamped with the Stalwart major version that wrote it
(`stalwart-major` beside it). When the wrapper's server moves to another
major version, the next `nix run .#vm` moves the old disk aside as
`demo.stalwart-<old>-<timestamp>.qcow2` and boots a fresh one (2026-12-04:
a 0.16-era store had left the demo dead on every boot since the 1.x
default flip, with `stalwart-provision` timing out in silence). Nothing is
deleted; trash the moved-aside disk when you no longer want it.

### JMAP quickstart (0.16 shape; transcript-pinned on the demo VM 2026-10-16/17)

The session document MOVED in 0.16: `GET /jmap` is 404 for everyone; the
entry point is `/.well-known/jmap` (307 -> `location: /jmap/session`).
Anonymous session requests return 200 with `primaryAccounts: {}` (the real
enforcement point is the API POST, which 401s unauthenticated). Basic-auth
username is the FULL synthesized address (`name@<hostname>`), and every URL
in the session is absolute - rewrite it to `127.0.0.1:18080` before use
(or read `apiUrl` from the session doc and strip scheme+authority):

```sh
# session document (capabilities, accounts, URL templates)
curl -fsSL -u demo@mail.demo.test:demo-nixemail-2026 http://127.0.0.1:18080/.well-known/jmap

# mailboxes: take apiUrl from the session doc (ends in /jmap/), then
curl -fsS -u demo@mail.demo.test:demo-nixemail-2026 http://127.0.0.1:18080/jmap/ \
  -H 'Content-Type: application/json' -d '{
    "using": ["urn:ietf:params:jmap:core", "urn:ietf:params:jmap:mail"],
    "methodCalls": [["Mailbox/query", {"accountId": "<from primaryAccounts>"}, "a"]]}'
```

Push is SSE (`/jmap/eventsource/?types=Email`); the 0.15-era
`{closeafter}`/`{ping}` rejection verdict is RETIRED - 0.16 re-verified
2026-10-26 (probe `docs/probes/2026-10-26-es-ping/`: `closeafter=no`
accepted, the 0.15.5 `400 Invalid parameters` quirk gone; numeric `ping`
accepted but inert, non-numeric rejected). The InboxClean contract
(`docs/INBOXCLEAN.md`) is the 0.16-verified authority; transcripts in
`docs/probes/2026-10-05-jmap-demo-vm/` are 0.15-historical.

### Contacts quickstart (CardDAV + JMAP contacts; probe-pinned 2026-10-19/20)

The same HTTP listener serves the contacts surface. CardDAV discovery
starts at `/.well-known/carddav`; addressbooks are MKCOL-able collections
under `/dav/card/<address>/<book>/`; JMAP contacts speak
`urn:ietf:params:jmap:contacts` at the session's `apiUrl`. The full
chain (discovery, CRUD, conditional PUT, multiget, addressbook-query,
sync-collection) is probe-verified on the deployed 0.16.26 pin
(re-baselined 2026-10-28 after the fe132422 advance: 17/18 PASS, the
0.16.22 baseline reproduced unchanged — transcripts
`docs/probes/2026-10-28-carddav-01626/`; the original run and the
server-dialect notes that bit the first mirror (`If-Match` REQUIRED on
overwrite, `no-uid-conflict`, async ingestion, sync-level 1) live in
`docs/probes/2026-10-19-carddav-demo-vm/README.md`).
No webmail frontend ships in the package (verified-facts ledger below) -
the contacts story is the API surface; the Kith CRM out-mirror consumes
exactly this.

## Architecture

Current runtime shape (d2 source; rendered SVGs in
`docs/architecture-understanding/`):

```d2
direction: down

internet: Internet {
  mx_senders: Remote MX senders {shape: cloud}
  clients: Mail clients (IMAPS 993, JMAP, submission 587/465) {shape: person}
  verifiers: DMARC verifiers (rua reports) {shape: cloud}
}

proxy: Reverse proxy (Caddy on consumer host, TLS)

stalwart: Stalwart 1.4.0 (services.mail-server wrapper) {
  smtp_in: SMTP listeners (25 MX, 587 submission, 465 submissions)
  imaps: IMAPS listener (993, implicit TLS)
  http: HTTP listener (127.0.0.1:8080, loopback only)
  queue: Queue + routing strategy (is_local_domain -> local, else -> relay)
  spam: Spam filter (GTUBE, rules)
  provision: declarative plans via stalwart-cli apply (accounts, Domain, DKIM, routes)
  dkim: DKIM signer (declarative DkimSignature: rsa + ed25519)
  flood: Inbound rate limiter (opt-in, MtaInboundThrottle)
  probe: Deliverability probe timer (DNS/DNSBL/transport/canary)
  directory: Internal directory (negative-cache TTL option)
  acme: ACME client (self-signed | acme | manual tiers)
  metrics: Metrics singleton (/metrics/prometheus)
  store: RocksDB mail store {shape: cylinder}
}

relay: Smarthost relay (optional; e.g. smtp.resend.com, SASL) {shape: cloud}
dns: DNS resolver (SPF, DNSBL, MX, DKIM keys) {shape: cloud}
letsencrypt: Let's Encrypt (ACME) {shape: cloud}

parsedmarc: parsedmarc 11 (services.dmarc-monitor wrapper) {
  poller: IMAP poller (watch) on rua mailbox
  output: Report sink (JSON + CSV files) {shape: cylinder}
}

viewer: Report viewer over the JSON/CSV sink {style.stroke-dash: 4}

secrets: Consumer secrets (sops templates, SystemNix)
prometheus: Prometheus scraper {shape: person}

internet.mx_senders -> stalwart.smtp_in: delivers mail on 25
internet.clients -> stalwart.smtp_in: AUTH + STARTTLS/TLS
internet.clients -> stalwart.imaps: fetches mail
internet.clients -> proxy: JMAP / webadmin
proxy -> stalwart.http: forwards (loopback bind)
internet.verifiers -> stalwart.smtp_in: aggregate reports to rua address
stalwart.queue -> internet.mx_senders: direct-to-MX when relay = null
stalwart.queue -> relay: non-local mail when services.mail-server.relay set
stalwart.smtp_in -> stalwart.store: local delivery
stalwart.directory -> stalwart.store: principal/domain lookups
stalwart.spam -> stalwart.store: tags X-Spam-Status (GTUBE/rules); no auto-Junk filing - 0.16 re-verified by the e2e GTUBE subtest (INBOX-select probe green on 0.16.22 2026-10-17 and 0.16.26 2026-10-28; filing would be consumer sieve territory)
stalwart.provision -> stalwart.store: declarative Domain/Account/DkimSignature/MtaRoute objects
stalwart.dkim -> stalwart.queue: signs outbound (dual rsa+ed25519)
stalwart.probe -> stalwart.smtp_in: transport health + round-trip canary
stalwart.probe -> dns: MX/SPF/DMARC/DKIM/DNSBL battery
stalwart.acme -> letsencrypt: issues certificates
stalwart.smtp_in -> dns: SPF/DNSBL/DKIM lookups
stalwart.queue -> dns: MX resolution
parsedmarc.poller -> stalwart.imaps: polls rua mailbox (IMAP 993)
parsedmarc.poller -> parsedmarc.output: save_output (fixed filenames)
parsedmarc.output -> viewer: JSON/CSV files (future read path)
secrets -> stalwart.http: "systemd LoadCredential + %{file:/run/credentials/...}% macros"
prometheus -> proxy: GET /metrics/prometheus
```

Not drawn, because it is off by default and its service is private: the
delivery-facts receiver ([Module: `services.mail-facts`](#module-servicesmail-facts)).
When a consumer enables it, the server's `WebHook` tracer posts signed
event batches to it on the loopback.

The target deployment shape (SystemNix layering: sops, Caddy, Gatus,
onFailure alerting, backups) is
`docs/architecture-understanding/2026-09-15_09_23-nix-email-improved.svg`;
the rendered current-state SVG sits next to it.

## What is built and verified

| Piece                                          | State                                                                                                                                                       |
| ---------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `modules/mail-server.nix`                      | Done. VM-tested E2E (see below)                                                                                                                             |
| `modules/dmarc-monitor.nix`                    | Done. VM-tested E2E (parsedmarc-e2e); a live production mailbox remains for go-live                                                                         |
| `modules/mail-facts.nix`                       | Module done 2026-12-23; VM-tested against a stub receiver (mail-facts-e2e). The real service has not run under it yet (plan task T09 in its own repository) |
| Mailpit for dev/CI                             | Use nixpkgs `services.mailpit.instances` directly - no wrapper adds value                                                                                   |
| VPS host, DNS cutover, migration, Gatus wiring | Planned - see "Go-live runbook" and ROADMAP.md (gated on the D1/D2 decisions)                                                                               |

Open work lives in [TODO_LIST.md](TODO_LIST.md); the honest feature
inventory in [FEATURES.md](FEATURES.md); long-term direction and the gating
user decisions in [ROADMAP.md](ROADMAP.md).

Doctrine note (nixos-mailserver lessons, from a deep study of
simple-nixos-mailserver at the pinned era, 2026-09-14 - the study
transcript is
`docs/status/archived/2026-09-14_19-39_stalwart-e2e-full-path-and-source-verification.md`):
that project
historically SHIPPED backup and monitoring options and later REMOVED
them - upstream mail software already has native/complementary answers
(Stalwart: `--export`/`--import`, `/metrics/prometheus`), and wrapper
options for them rot into a second implementation to maintain. That
removal independently validates this repo's thin-wrapper doctrine:
wrap only what needs NixOS wiring (listeners, certs, firewall, systemd
units), pass everything else through the provision model. (Correction
2026-10-18, VM-proven on the pin: 0.16 did NOT remove the main binary's
`--export`/`--import` - only the `stalwart-cli --export` + REST
variants; see the go-live backup step and
`docs/probes/2026-10-18-demo-smoke-backup/`.)

`nix flake check` runs the full check set against the SAME nixpkgs pin as
SystemNix (`23bf3288`, NixOS 27.05 pre-release; the consumer's lock moves
in the same change - "Pin-advance runbook"). The canonical machine list is
`tests/check-expected.json` - one file read by ci.yml's lockstep steps,
`scripts/check-inventory.sh` (pre-push), and the `check-set-lockstep`
check itself; a check add/remove edits that list plus the prose row here,
and nothing else:

- `check-set-lockstep`: pure-eval guard asserting the declared check set
  equals the JSON canonical list on BOTH arches - drift throws from
  `nix flake check` with both sets spelled out (eval-time, so it fails
  before any VM build). Makes the 2026-09-23 missing-entry class fail
  locally regardless of pre-push hook state.
- `deprecated-alias-lint`: pure-build guard (python, no VM) that parses
  every `warnAlias` name out of the pinned `pkgs/top-level/aliases.nix`
  and rejects code references to them, with comments and string bodies
  masked (`${...}` interpolations stay visible). A `warnAlias` attribute
  warns on every force, so a default naming one - `package =
  pkgs.stalwart` in the 0.15 migration leg - printed on every consumer
  rebuild while the gate and the deployment stayed green (2026-11-01
  pbx-artmann switch noise); the fix is always the versioned attribute
  (`stalwart_0_15`). Self-tests both directions before scanning, and a
  parse-yield floor (>= 150 aliases) fails loudly if nixpkgs ever
  reformats `aliases.nix` instead of scanning vacuously. Known blind
  spots (deliberate, see the checker docstring): only `pkgs.<name>`
  selections are matched - `with pkgs;`-scoped bare names, quoted
  selections (`pkgs."name"`), and programmatic construction
  (`mkPackageOption pkgs "name"`, `pkgs.${name}`) are invisible to it.
- `readme-version-lockstep`: pure-build guard (python, no VM) asserting
  that the status block at the top of this README names the versions the
  flake actually builds. The Stalwart value is DERIVED from the wrapper
  module's own default (`services.stalwart.package` in
  `modules/mail-server.nix`, evaluated with `services.mail-server` on),
  never retyped into the check, so a pin that renames the package attr
  cannot leave the guard comparing a stale one; `parsedmarc` is the attr
  the dmarc module wraps. The block used to be hand-maintained prose, so a
  pin advance could move `flake.lock` and the module defaults while the
  front door kept advertising the old pair. Deliberately scoped to the
  status block's first paragraph: other `0.16.x` mentions are history
  ("0.16.22 until the 2026-10-28 advance", the delta table) and stay
  prose. Self-tested both directions (a drifted literal fails, a correct
  one passes, missing anchors fail closed), and its sibling
  `readme-version-lockstep-fires` plants a wrong version in a copy of this
  README and fails if the guard accepts it - the drift class is proven
  caught, not assumed.
- `statix-lint`: pure-build guard running statix over the flake source
  with the SAME nixpkgs pin the build uses - findings are reproducible
  locally (`nix build .#checks.x86_64-linux.statix-lint -L`) without the
  per-run registry eval walk the old CI step
  (`nix run github:NixOS/nixpkgs/<rev>#statix`) paid. MEASURED on this
  statix build: errors exit nonzero, warnings exit zero, so the gated
  contract is "no statix errors" (W20-class warnings are fixed by hand,
  never gated); because a silently-broken statix would then be a false
  green, the check first proves statix still exits nonzero on a planted
  syntax error before scanning the tree.
- `text-gates`: pure-build guard running the markdown text lints
  hermetically - the table-pipe, list-marker, anchor/Contents, and
  check-set count-drift scripts over the flake source with the PINNED
  gawk/python3, with the full selftest matrix replayed first so every
  gate is proven able to fire before the tree pass. These lints used to
  be CI-only steps on the runner's ambient toolchain (a runner image
  update could change the awk flavor under the gate); CI now builds this
  check as its fail-fast lane, and the scripts stay nix-free for the
  dev loop (`sh scripts/selftest-docs-gates.sh`). The readme-version
  tree pass is deliberately not repeated here:
  `readme-version-lockstep` owns it against the real deployed values.
- `vm-test-lint`: pure-build guard running the two VM-test lints
  hermetically - the piped `grep`/`tail`/`head` assertion ban (the
  exit-23 EPIPE lesson; the awk program moved out of ci.yml into
  `scripts/check-vm-pipe-assertions.sh`, where `--self-test` plants a
  piped assertion instead of relying on a one-off 2026-09-16 manual
  test) and the testScript bash-fragments lint (`bash -n` over every
  string constant). In-VM shell plumbing (pty feeders, extraction
  pumps) is exempted per line with a `# vm-pipe-ok: <reason>` marker -
  the raw-line heuristic cannot tell it from driver-side assertion
  pipes, and that class had the ambient CI step red since 2026-11-06
  hidden behind the runner-shell anchors red.
- `stalwart-e2e`: real Stalwart in a VM - the wrapper DEFAULT
  (1.4.0 on the 2026-12-28 train; 1.2.4 on 2026-12-14; 1.2.2 on
  2026-12-03; 1.0.3 at the
  2026-11-15 flip; 0.16.26
  until it, 0.16.22 before the fe132422 advance) - declarative provisioning
  plan applied clean (accounts incl. quota + alias, dual declarative DKIM
  rsa+ed25519, listeners, singletons; idempotent second apply),
  unknown-recipient 550 rejection, implicit-TLS IMAPS greeting, JMAP
  session at `/.well-known/jmap` -> `/jmap/session`, fallback admin via a
  systemd credential, authenticated submission on 587 delivering into a
  real INBOX fetched back over IMAPS, dual DKIM signatures asserted,
  Prometheus metrics endpoint, journal hygiene, alias delivery, the
  runtime catch-all via a second `stalwart-cli apply` (in-plan `#id`
  ordering + match-property dialect), and the over-quota contract
  (SMTP-accept `250 Message queued with id`, IMAP absence, 0.16 journal
  silence). GREEN end-to-end on 0.16.22 as of 2026-10-17 AND on 0.16.26
  as of 2026-10-28 (fe132422 advance, `-cpu max` v2CpuPatches) - all 17
  subtests incl. GTUBE, native DMARC ingestion, and the flood limiter;
  green again on 1.2.2 (2026-12-03), on 1.2.4 (2026-12-14, all 20
  subtests) and on **1.4.0** (2026-12-28, all 22 subtests).
- `stalwart-e2e-v1`: the SAME battery (same test file, `package`
  parameter) against the vendored Stalwart **1.4.0** package
  (`pkgs/stalwart_1/`, ahead of nixpkgs - the `23bf3288` pin carries
  `stalwart_1` 1.2.4 with NO NixOS module; 1.0.3 under the retired
  `stalwart_1_0` name until 2026-12-02; owner decision 2026-11-05 "all
  my tech latest"). Green on 1.2.2 (2026-12-03), on 1.2.4
  (2026-12-14) and on 1.4.0 (2026-12-28).
  Ran ahead of the 2026-11-15 default flip (the wrapper default IS this
  package now) and keeps proving the 1.x dialect explicitly: the
  0.16 -> 1.0 store boundary requires `stalwartlabs/stalwart-migrate`
  (1.0.0 redesigned the database layout and renumbered every id space -
  raw store copies are unsafe), so a consumer whose store is still 0.16
  must migrate BEFORE switching to the flipped default.
- `stalwart-bind-e2e`: dedicated non-default `httpBind` (`127.0.0.1:8082`,
  the pbx-artmann consumer shape) on a virgin store - the bootstrap class
  `stalwart-e2e` cannot cover (its bind coincides with the built-in 8080,
  so the deadlock was untestable there by construction): the provision
  unit falls back to the built-in `127.0.0.1:8080`, applies against it,
  restarts stalwart, and the plan's listener set replaces the built-ins
  (8080 gone; 8082 + 25 bound; admin JMAP session served on the dedicated
  port; plain-restart persistence). Both endpoints must identify as
  Stalwart by their unauthenticated JMAP session, and a SECOND node
  (`guarded`) pins the refusal: a foreign HTTP service on the built-in
  8080 (the 2026-10-23 pbx shape - the webphone) never receives the plan,
  the unit names it in the journal and fails at its start timeout. GREEN
  2026-10-23 (nix-email#4 + the identity fix).
- `stalwart-relay-e2e`: TWO-node VM - Stalwart with `relay` (SASL
  credentials) -> Mailpit smarthost node enforcing AUTH. Non-local
  submission lands in Mailpit through the generated 0.16 MtaRoute relay
  objects, local domains still deliver locally (and never leak to the
  relay), relay hostname resolved via dnsmasq forwarding upstream to the
  QEMU resolver (0.16's reload validation resolves SpamPyzor via the
  system resolver - a black-hole upstream starves the whole boot).
- `parsedmarc-e2e`: TWO-node VM - a Dovecot fixture mailbox seeded with the
  upstream sample DMARC aggregate report, polled by the real parsedmarc 11
  unit; JSON/CSV output asserted (row counts, org metadata), the runtime ini
  asserted free of the inert `[elasticsearch]` section, and a second node
  exercising the production-shaped IMAPS 993 path with DEFAULT certificate
  verification (machine-trusted fixture CA, `ssl=True`, no
  skip-verification).
- `deliverability-e2e`: the continuous deliverability checks
  (`services.mail-server.deliverabilityChecks`): one VM running the real
  stack + a real local DNS zone (dnsmasq: MX/SPF/DMARC/DKIM records, a PTR,
  and a mock DNSBL with one listed + one clean IP). The probe unit runs the
  full battery green (DNS records, 25/465/587/993 transport TLS, cert
  expiry, self-signed tier = tls-verification WARN under opportunistic
  mode), the round-trip canary delivers + cleans up within the SLO, the
  emission contract holds (report.json, Prometheus textfile gauges incl.
  the dead-man timestamp, timer enabled with `OnCalendar *:0/15` +
  Persistent), and the negative paths fire: a DNSBL-listed IP fails the
  run naming the zone, wrong canary credentials fail at phase=send (the
  send-vs-delivery distinction MONITORING.md section 6 demands). The eval
  half pins the unit shape: LoadCredential for the canary password, no
  wrapper-side OnFailure (alert routing is consumer doctrine).
- `dmarc-eval`: eval-time contract - enables parsedmarc, heavy sinks off,
  `general.output` lands, `_secret` password survives the option types AND
  the real ini generation (the unit's config render is forced, so a wrong
  `_secret` shape fails here, not on a host).
- `migrate-convert-eval`: the vendored upstream `migrate_v016.py`'s first
  functional test - the real `convert` subcommand runs at build time
  against a minimal 0.15 dump fixture, pinning the DataStore descriptor,
  the Domain/Account/SystemSettings plan shape (local-part names,
  restore-<id> account ids, `#id` references), and the `--patch-paths`
  rewrite the migration script depends on. Arch-independent.
- `module-import-eval`: pure eval on BOTH arches - the full wrapper toplevel
  (mail-server + dmarc-monitor merged in ONE nixosSystem), pinning the
  export surface and the default-OFF hardening posture (`rateLimits` unset,
  DNSBL reconcile set empty).
- `demo-eval`: pure eval pinning the demo VM's human contract (quickstart
  port pairs, provisioned account role + catch-all, fallback admin
  credential, pyzor off) - the demo toplevel itself is already forced by
  the gate.
- `provision-plan-eval`: pure-eval contract over the rendered provision
  plan - the provisioned Domain name equals `services.mail-server.hostname`
  (the auth-535 / MAIL-FROM-501 class), every `reconcile` set carries an
  explicit `match` property, object sets outside the implicit-key
  allowlist are match-pinned, the fallback port posture, a multi-line
  `Exec*` lint, and the `MtaInboundThrottle` identity (description match
  key, `authenticated_as` vocabulary). Arch-independent.
- `mail-facts-eval`: pure-eval contract for the receiver module
  (`services.mail-facts`): inert by default (no unit, no user, no
  tmpfiles rule, the tracer off); enabled with a consumer-supplied
  package, the unit runs `mail-facts serve` with the contract's five
  always-set environment names and no optional one, loads the key as a
  systemd credential, runs as its own system user over a tmpfiles state
  directory, under the dmarc-monitor hardening set (a dropped attribute
  is named); the optional names join only when configured (the API key
  file adds a sixth name and its credential; Stalwart access adds the
  last three, the password credential and the metrics listener, which
  stays off without it); the server's webhook tracer follows (same port,
  same key, in the options and in the rendered WebHook object); seven
  refusals fire at eval (no package, no key file, no mail server, a
  split port, a 0.16 server, Stalwart access without a password file or
  with the metrics listener forced off); and nothing in this flake
  fetches the private repository (no input, no URL, in the files that
  wire one; nothing in `flake.lock`). Arch-independent.
- `mail-facts-e2e`: VM - the receiver module against a STUB receiver on
  the wrapper default server (the real service is private; the stub
  mirrors the invocation contract and verifies the HMAC signature): the
  unit reaches READY under the hardened unit as its service user over the
  tmpfiles state directory, the stored WebHook row points at it, an
  authenticated submission reaches the LOOPBACK receiver as a
  signature-verified batch (queued and ingested under one queue id, then
  exactly five events in a pinned order), an unsigned POST is refused
  with 401 and recorded, and the journal carries no "Webhook collector
  error" and no "Telemetry events dropped".
- `stalwart-migrate-e2e`: TWO-node VM - a phase-A 0.15.5 node seeds a real
  store (domain + principal through the management API), the store travels
  to the consumer node, which proves the unit GUARD refusal (the binary
  never runs on a 0.15 store), the poison simulation + script refusal, the
  full `--backup-dir` migration (0.15.5 probe dump, convert with paths
  rewritten to the LIVE store, clean-copy restore, recovery-mode wipe +
  apply, marker), the VERIFIED end-state boot (stable unit + provision
  apply), the 0.15 password authenticating on 0.16, and restart
  persistence.
- `stalwart-migrate-1x-e2e`: TWO-node VM - the 0.16 -> 1.0 migration
  REHEARSAL (the gold-standard gate that gated the 2026-11-15 default
  flip): a 0.16 node (the pin's `stalwart_0_16` - 0.16.27 at `23bf3288`
  and at `c555305` before -
  PINNED since the flip - the wrapper default is
  the 1.x line; schema 6, accepted by the tool's exact-match gate)
  receives a
  needle mail over IMAP, the stopped store travels to the vendored-1.x
  consumer node (1.4.0), the vendored `stalwart-migrate` v1.2.0 `prepare` (pty,
  recommended answers) + `run --final --yes` builds the fresh v1 store
  offline, and the 1.4.0 server then serves it - the 0.16 password and the delivered
  mail both survive the 1.0 id-space renumbering, and the declarative
  plan still applies post-cutover. Since 2026-12-14 the rehearsal also
  names both binaries' versions in the transcript; it proved the 1.2.4
  role-permission one-shot on the migrated store that day and proves
  the 1.4.0 calendar-link one-shot since 2026-12-28 (ledger "Stalwart
  1.x").
- `stalwart-upgrade-e2e`: ONE-node VM - the IN-PLACE 1.x upgrade
  rehearsal (added 2026-12-30): the VM boots the PREVIOUS server line
  (the pin's `stalwart_1`, 1.2.4 at `23bf3288`), stores a needle mail,
  then switches to the vendored train (1.4.0) with
  `switch-to-configuration switch` on a SPECIALISATION of the booted
  system (the idiom of nixos/tests/activation; a foreign-toplevel
  switch wedges the driver, the 2026-10-17 lesson), and the new binary
  opens the SAME store. Proven: the running binary is 1.2.4 before and
  1.4.0 after (`/proc/<pid>/exe` dumps), the store directory keeps its
  inode, the password and the stored mail survive over IMAP, the
  switch re-runs the changed plan on the upgraded store (12 updated, 1
  created) and a further apply stays green. The one-shot is proven on
  an in-place-upgraded store: without it the roles keep their 1.2.4
  permissions (`System Administrator` 437, `Group` 241, `User` 263, no
  calendar-link permission); ONE restart with
  `STALWART_UPDATE_ROLE_PERMISSIONS=true` brings them to 480 / 276 /
  298, the counts a migrated store ends with. The test refuses to
  evaluate once the pin's line is not the older one (name the previous
  train explicitly then). GREEN on its first VM run, locally (148 s of
  test time) and on origin CI (run `52771552709`, 187 s; transcript
  `docs/probes/2026-12-30-inplace-upgrade-1.2.4-to-1.4.0/`).

## Module: `services.mail-server`

Enables the vendored Stalwart 0.16 module (`modules/stalwart-module/`, from
nixpkgs PR #552103) with one RFC-compliant listener set:

| Port                                | Listener    | Notes                                                 |
| ----------------------------------- | ----------- | ----------------------------------------------------- |
| 25                                  | smtp        | inbound MX, STARTTLS advertised                       |
| 587                                 | submission  | client auth + STARTTLS                                |
| 465                                 | submissions | implicit TLS                                          |
| 993                                 | imaps       | implicit TLS                                          |
| httpBind (default `127.0.0.1:8080`) | http        | web admin / JMAP - reverse-proxy it, never expose raw |

Options: `enable`, `hostname` (FQDN with a dot; on 0.16 it ALSO becomes the
provisioned Domain value, so account addresses synthesize as
`name@<hostname>` - it must pass 0.16 hostname validation, e.g. `.invalid`
TLDs are rejected), `httpBind` (loopback default; a NixOS warning fires on
non-loopback binds; a non-8080 port bootstraps provisioning through the
built-in 8080 endpoint and replaces it at apply), `publicUrl` (0.16 renders absolute URLs from it;
defaults to `https://hostname`), `admin.username`/`admin.secretFile`
(the 0.16 fallback admin is a REQUIRED systemd credential - it is the
provisioning CLI's only auth path, so the wrapper refuses to eval without
the secret), `stateVersion`, `relay` (outbound smarthost, see below),
`metrics.enable` (`/metrics/prometheus` on the HTTP listener),
`directoryCacheTtlNegative`, `certificate` (`self-signed | acme | manual`
tier with completeness assertions), `deliverabilityChecks` (continuous
deliverability probes - see the next section), and the hardening options
`rateLimits` (opt-in sustained inbound damper - see the sizing note below)
and `spamFilter.dnsbl.servers` (typed DNS blocklist entries, default `{}`;
the plan ALWAYS carries an empty-by-default reconcile set - the
"DNSBL off by default" posture, mechanized; see the delta table below
for the 0.16.22-era broken-defaults history).

`services.stalwart.settings` is now ONLY the config.json datastore
descriptor - everything else (domains, accounts, DKIM, routes, catch-all)
lives in the datastore as JMAP objects and is provisioned declaratively via
`services.stalwart.provision.singletons/.objects` (consumer plans MERGE into
the wrapper's; replacing a wrapper-owned object id needs `mkForce`).
Durations on 0.16 are integer milliseconds (the wrapper options stay in
seconds and convert). Account passwords are zxcvbn-strength-enforced by the
server. Firewall: the wrapper opens exactly 25/465/587/993, plus the
`httpBind` port when the bind is non-loopback (nixpkgs' `openFirewall` is
off - it would also open the loopback admin port on every interface);
consumer port lists merge additively.

### Stalwart 0.16.22 -> 0.16.26 delta (evidence for C45)

Fetched 2026-10-18 from the upstream CHANGELOG/releases.

| Version | Headline changes relevant to THIS wrapper                                                                                                                                                                                                                                                                                                                                                 |
| ------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 0.16.23 | ADDS the `bit_and` expression function - the exact function 0.16.22's 18 shipped default DNSBL rows reference (and the .22 parser rejects; the wrapper's empty-reconcile workaround predates this fix). Mailing-list-of-lists, DMARC aggregate `spf`/`version`, DSN fixes.                                                                                                                |
| 0.16.24 | Spam-rule UPDATES are insert-only in .22-.23 ("upstream changes to existing rules, DNSBL servers, HTTP lookups ... never reach an existing installation") - a second argument for the wrapper's declarative reconcile posture. JMAP push VAPID `aud` signing fix (security-adjacent). PowerDNS provider added.                                                                            |
| 0.16.25 | DNSBL multi-return-code scoring (Spamhaus ZEN SBL+PBL) + negative-TTL caching fixes; three DKIM ROTATION bugs (we are declarative/Manual, unaffected); the GLOBAL queue quota created on first start is never enforced on .22-.24.                                                                                                                                                        |
| 0.16.26 | **BREAKING: x86_64 builds (except musl) require x86-64-v2 CPUs and REFUSE to start otherwise** (QEMU default CPU models affected - a 0.16.26 overlay must set VM `host` cpu; real hosts need a v2 CPU check first). Adds `sd_notify` support (relevant to the vendored module's "stalwart does not notify systemd" comment); RocksDB blob-GC rewrite fix; OIDC email-claim account build. |

No CVEs in the window (CVE-2026-81036 affects through 0.16.19 only; the
pin's 0.16.22 is past it). C45 (stay on the pin's 0.16.22 vs overlay a
newer 0.16.x) stayed owner-gated until **2026-10-28: SUPERSEDED - the
consumer-driven pin advance to fe132422 landed `stalwart_0_16` 0.16.26
via the PIN** (SystemNix's lock moved first; their `follows` already
forced that rev onto the wrapper's contract check). The overlay arm is
moot; the delta table above is now the landed-change record. The VM
cpu-type requirement is absorbed by `tests/common.nix` `v2CpuPatches`
(`-cpu max`, TCG-safe); REAL hosts need an x86-64-v2 CPU check on the
consumer side before deploying the advanced pin (their follows already
carries it).

### Rate-limit sizing (`rateLimits`)

The wrapper's `rateLimits` adds ONE inbound limiter NEXT to the two
upstream defaults (per remote_ip 5/1s + per sender_domain+rcpt 25/1h -
every matching limiter must allow a message, so yours only binds on
sustained volume). Sizing for a small fleet: set `rate` to ~2-3x your
legitimate peak per bucket (the `600/1h` default fits a ~10-user host;
newsletters or burst senders want their own keyed limiter instead of
raising the global one). `keys` picks the bucket: `remote_ip` (per-source
damper), `sender_domain` (per-tenant), `authenticated_as` (per-account
submission damper). Verify a trip by CONNECTION counts, never SMTP codes -
a tripped limiter is a pre-SMTP hangup (ledger (m); the e2e flood subtest
asserts exactly this shape). CONDITIONAL limiters (IfBlock `match`
expressions, e.g. only for unauthenticated sessions) are passthrough-only:
write `queue.limiter.inbound.<id>.match` via `services.stalwart.settings` -
same for conditional DNSBL zones (`spam-filter.dnsbl.server.<id>.zone`
IfBlocks).

### Per-account semantics (declarative provision objects, VM-verified 0.16 2026-10-16/17)

- **Quota** is `quotas.maxDiskQuota` (bytes) on the User object; there is
  no wrapper option because it is per-account data, not host config. An
  over-quota message is ACCEPTED at SMTP (0.16.22 exact acceptance:
  `250 2.0.0 Message queued with id <id>`) but never delivered. 0.16
  JOURNAL SILENCE (debug-driver transcript, 2026-10-17): 0.15's `Message
  rescheduled for delivery` is GONE - across 200 s of post-accept
  polling the journal carries no quota/retry/reschedule/4xx line and
  never re-mentions the queue id (default verbosity logs nothing
  per-message). ROOT CAUSE (source-proven 2026-11-10,
  telemetry.rs `Tracers::parse`): 0.16 release builds ship NO default
  tracer - with zero provisioned `Tracer` objects the event interests
  stay empty and the whole event stream drops before any subscriber sees
  it. The wrapper's `deliveryTracking` Journal tracer (always
  provisioned since 2026-11-10) re-enables the stream: the over-quota
  fate IS now journal-observable as `Message rescheduled for delivery`
  (ingest fails, the queue retries; VM transcript stalwart-e2e
  2026-11-10, quota subtest re-pinned positively). The trail is
  description-lines only - journald DROPS the tracer's mixed-case field
  names (`queueId` et al., host-proven 2026-11-10), so per-message
  correlation stays chronological. Asserting the behavior means
  asserting delivery-absence over IMAP + the reschedule trail line,
  never SMTP refusal.
- **Catch-all** is `Domain.catchAllAddress` pointing at an ACCOUNT's email
  address (0.16 object model; the 0.15 `"@<domain>"` principal shape is
  dead). It makes EVERY local part deliverable, which silently disables
  unknown-recipient 5xx rejection for that domain - catch-all and strict
  rejection cannot coexist on one domain. ORDERING FOOTGUN (re-learned
  live on 0.16): create the catch-all AFTER any unknown-recipient-rejection
  probe, and note the runtime plan dialect: ops apply SEQUENTIALLY, `#id`
  references resolve only against EARLIER ops in the same plan, an upsert
  patching an existing object must carry its match property (`name` for
  Domain), and `credentials` must be the indexed-map form. Provisioning
  order also matters more broadly: any SMTP probe touching a domain before
  it is provisioned poisons the directory negative cache and routes it to
  MX instead of local (0.15-verified mechanism; TTL knob:
  `directoryCacheTtlNegative`).

### Outbound relay (`services.mail-server.relay`)

null (default) = direct-to-MX. When set, non-local mail transits the
smarthost - the wrapper renders the 0.16 MtaRoute relay object (with the
outbound strategy expression); the shape is exercised by the two-node VM
test `stalwart-relay-e2e` (green on 0.16.22 and, after the 2026-10-28
fe132422 advance, 0.16.26; the 0.15-era
`queue.route` IfBlock rendering is retired with the upgrade):

```nix
services.mail-server.relay = {
  address = "smtp.resend.com"; # hostname REQUIRED - IP literals are refused
  port = 587;                  # 587 = STARTTLS, 465 = implicit (tlsImplicit)
  username = "resend";
  secretFile = "/run/secrets/resend-smtp-password"; # LoadCredential + %{file:...}% macro
};
```

Local-domain delivery is untouched (local routing stays on the local
queue). Relaying to loopback targets is refused by Stalwart (SSRF guard);
the auth-less form (`username = null`) is valid for trusted internal
smarthosts. The relay secret rides systemd `LoadCredential` and is
referenced through the `%{file:/run/credentials/...}%` macro mechanism.

Outbound smarthost relaying (Stalwart -> Resend) needs nothing beyond the
`relay` option on 0.16 - the object rendering is wrapper-owned (verified
in the two-node VM test, not guessed).

### Continuous deliverability checks (`services.mail-server.deliverabilityChecks`)

A systemd timer (default `OnCalendar *:0/15`, `Persistent`) runs the probe
unit `mail-deliverability-probe.service` - DNS (MX/SPF/DMARC/DKIM
selectors), DNSBL listing per outbound IP (IPv4 and IPv6,
family-correct reverse notation), transport health on 25/465/587/993
(STARTTLS/implicit TLS, SASL login when canary credentials are set),
certificate expiry (implicit-TLS 993/465 legs AND the 25/587 STARTTLS
legs via `openssl -starttls smtp`), and the round-trip canary (submit a
token-unique mail as the canary account on 587, assert IMAPS arrival
within `sloSeconds`, delete it - send-failure and delivery-timeout are
distinguished in the report, per MONITORING.md section 6; arrival in
Junk instead of INBOX is its own delivered-to-junk WARN verdict). Every
check runs under a wall-clock budget (`--check-timeout`, 300 s default)
so one wedged check fails as a timeout instead of hanging the probe.
Optional legs: `canaryInbound` (submit UNAUTHENTICATED via :25 to the
canary mailbox - the world-facing inbound path; the recipient must
EXIST before the first run, the 1 h directory negative-cache trap),
`metricsUrl` (assert the `metrics.enable` endpoint serves Prometheus
exposition format), and `dmarcSinkDirectory` (parsedmarc output
freshness, warning severity). VM-e2e'd by `deliverability-e2e` (green
battery + the negative paths).

```nix
services.mail-server.deliverabilityChecks = {
  enable = true;
  dkimSelectors = ["rs" "ed"];
  dnsblZones = ["zen.spamhaus.org"]; # only where the host resolves recursively itself
  canary = {
    address = "canary@example.com";   # an EXISTING account (provision it yourself - C44 doctrine)
    secretFile = "/run/secrets/mail-canary-password";
  };
  canaryInbound = true;               # also probe the unauthenticated :25 inbound path
  metricsUrl = "http://127.0.0.1:8080/metrics/prometheus";  # with metrics.enable
  dmarcSinkDirectory = "/var/lib/dmarc-monitor/reports";    # freshness check
};
```

EMISSION ONLY, by doctrine (docs/MONITORING.md owns the wiring specs):

- **exit code** - any CRITICAL failure fails the unit: SystemNix's
  `onFailure` layer alerts on the unit NAME
  `mail-deliverability-probe.service` (Discord/ntfy push -> desktop);
  the wrapper itself never sets OnFailure.
- **`/var/lib/mail-deliverability-probe/report.json`** (+ pruned
  `history/`) - the structured last-run report (jq-friendly).
- **`/var/lib/mail-deliverability-probe/metrics.prom`** - Prometheus
  textfile (`mail_deliverability_probe_success`, per-check
  `mail_deliverability_check_success{check=...}` / `..._warn`,
  `mail_deliverability_dnsbl_listed{zone=...,ip=...}`, and the dead-man
  gauge `mail_deliverability_probe_timestamp_seconds` - scrape it and
  alert on staleness; SigNoz consumes it like any Prometheus source).
- **vantage runs** - the SAME probe is exported as the flake package/app
  `deliverability-probe`, so evo-x2/SystemNix can run the outside-view
  battery (plus Gatus's own TCP/TLS/DNS checks) without redeploying the
  mail host:

```console
$ nix run github:LarsArtmann/nix-email#deliverability-probe -- \
    --host mail.example.com --domains example.com \
    --dnsbl-zones zen.spamhaus.org \
    --canary-address canary@example.com \
    --canary-password-file /run/secrets/mail-canary-password \
    --prom-out /var/lib/mail-canary/metrics.prom
```

Self-signed-tier note: `tlsVerification = "opportunistic"` (default) WARNs
on untrusted certificates instead of failing - switch to `"required"`
together with `certificate.mode = "acme"`/`"manual"` on production hosts.

### Delivery tracking (`services.mail-server.deliveryTracking`, on by default)

While the canary tracks SYNTHETIC round-trips, the delivery trail tracks
REAL mail: one journald `Tracer` (include-scoped to the fate events;
INFO level on 0.16, DEBUG on 1.x - 1.0.3 dropped the explicit Info arms
for `delivery.completed`/`delivery.dsn-success` in its trc `level()`
table, so they default to Debug there; `eventsPolicy = include` keeps
the volume fate-focused on both lines) is always provisioned, so every
message's fate is readable in the journal - accepted into the queue,
delivered, deferred (`Message rescheduled for delivery`), DSN emitted,
permanently rejected, or ingested locally (`Message ingested`, Junk
filing, duplicate, ingest-error).

```console
$ journalctl -t stalwart -o short-full | grep -E 'Queued message|Message delivered|Message rescheduled|DSN|Message ingested'
```

Why this needs provisioning at all: 0.16 release builds ship NO default
tracer - with zero `Tracer` objects the event stream is dropped before
any subscriber sees it (source-proven at the pin,
`telemetry.rs Tracers::parse`), which is why 0.16 looked per-message
silent. The tracer is managed by `reconcile` with an `@type = Journal` scope, so
the wrapper owns the Journal slot (only one is allowed server-side) while
consumer-added Log/Otel tracers survive; `deliveryTracking.enable =
false` renders it disabled rather than stranded. The trail is
description-lines only - journald drops the tracer's mixed-case field
names (`queueId` et al.), so correlation is chronological. Metrics still
own the backlog view (no queue-depth gauge exists; MONITORING.md row 2),
and the canary owns the delivery SLO.

**The webhook tracer (`deliveryTracking.webhook`, off by default).** The
journal trail is description lines only, so the same option group carries
the tracer an application needs for per-message facts (a handle to hand
back, a fate to read later). The wrapper always provisions the server's
`WebHook` tracer: nineteen events (the queue, delivery and ingest fates;
the five overload events and the two telemetry events stay out), level
`debug`, `lossy = false`, batches posted to
`http://127.0.0.1:<port>/hooks/stalwart` (default port 8098) and signed
with HMAC-SHA256 (`X-Signature`, base64, over the raw body). Three
postures are deliberate:

- **Rendered even when off.** `enable = false` (the default) leaves the
  object in the store disabled, and the server skips a disabled webhook
  before reading its key, so the credential is not needed until the
  tracer is turned on (one line, no store surprise).
- **`enable = true` needs `secretFile` and a 1.x server.** The key is a
  systemd credential (a `File` secret under `/run/credentials/`, never a
  store value). The receiver refuses an unsigned batch, and the
  signed-batch contract is probed on 1.x only
  (`docs/probes/2026-12-21-mail-facts/`).
- **An `upsert` on `url`, never a `reconcile`.** Re-applying the plan
  patches the same row (same store id), and a consumer's own webhook in
  the class survives (VM transcripts on both server lines).

Per-message facts are read by the `mail-facts` service, a repository of
its own since 2026-12-22; [Module: `services.mail-facts`](#module-servicesmail-facts)
runs it on a host. The design and plan are in
`docs/planning/2026-12-19_16-40_SUPERB-honest-email-tracking-design-and-pareto-plan.html`,
and the demo-VM evidence they stand on in
`docs/probes/2026-12-21-mail-facts/` (a `WebHook` tracer carries the
fields journald drops, among them `queueId`; the ledger's "What a message
reports about itself" entry holds the facts).

## Migrating from 0.15 (the store guard + `stalwart-migrate-from-015`)

The 0.16 binary REFUSES to boot against a 0.15-era store (exit 101, panic
in `crates/migration/src/lib.rs:95`), and every attempted boot POISONS the
settings subspace for 0.15.5 before panicking - a crash-looping unit
destroys its own recovery path, because the sanctioned migration dumps the
old settings/principals through a running 0.15.x (upstream
`UPGRADING/v0_16.md`, vendored here as `migrate_v016.py`). Both halves are
covered:

- **Unit guard** (0.16 packages only): `ExecStartPre` fails the unit with
  migration instructions when a non-empty store exists without
  `<dataDir>/v016-store-migrated`. Virgin stores self-mark, so fresh
  installs never trip it; a store migrated before the guard shipped
  self-marks once via the printed escape hatch.
- **`stalwart-migrate-from-015`** (add
  `config.services.stalwart.migrateFrom015.script` to
  `environment.systemPackages`, run as root): poison preflight ->
  `cp -a` backup -> 0.15.x dump probe on a dedicated loopback port ->
  vendored `migrate_v016.py` dump+convert (dump-store paths rewritten to
  the LIVE store - the dump serves the probe's EFFECTIVE settings, so an
  unrewritten DataStore path made recovery migrate the `--backup-dir`
  COPY while the live store stayed pre-0.16 and the first normal boot
  panicked with the multi-step message; migrate-e2e runs 6-7,
  2026-10-18/19) -> when `--backup-dir` is used, the clean copy is
  RESTORED into the live store path first (recovery mode's one-shot wipe
  only triggers on a CLEAN pre-0.16 store; poisoned settings skip the
  detection, the built-in Role objects are never re-seeded, and the apply
  dies on `x:Account/set` "Role not found" - run 9; the freshest
  poisoned-live mail survives in the `.v015-premigrate` backup) ->
  recovery-mode 0.16 as the SERVICE USER on `migrateFrom015.recoveryPort`
  (default 18080, NEVER the built-in 8080 - real hosts own that port) ->
  `stalwart-cli apply` (accounts keep their 0.15 ids via the
  `restore-<id>` mechanism, so mail linkage survives) -> marker -> a
  VERIFIED end state: the script boots `stalwart.service` itself,
  requires stable-active with zero restarts, runs the provision apply,
  and only then prints `[DONE]` (a failed verification removes the
  marker so the guard refuses further boots). When the live store is
  already poisoned, `--backup-dir PATH` dumps from an unpacked pre-0.16
  copy instead and still recovers the live store.

Listeners, rate limits, and report settings do NOT ride the migration
(0.16 objects) - the provision plan recreates them at the next start.
CAVEAT (migrate-e2e run-5 lesson, 2026-10-18): the converted store DOES
carry the 0.15 listener objects, and the provision unit's probe only
looks for `cfg.url` and the built-in `127.0.0.1:8080` - a 0.15 host
whose ONLY http listener was on a NON-standard port leaves the migrated
server unreachable by provision (apply times out). Standard installs
(webadmin on 8080) are fine; exotic binds need a one-time manual
`STALWART_URL=http://127.0.0.1:<port> stalwart-cli apply --file <plan>`
after migration. Quota counters are reset by upstream's recovery mode;
recalculate them from the webadmin's task panel afterwards. The
migration path is exercised by `tests/stalwart-migrate-e2e.nix` as a
TWO-NODE VM test (phase-A 0.15.5 node seeds the store, the 0.16 consumer
node boots with it via the shared test directory): guard refusal, poison
refusal, `--backup-dir` recovery, 0.15 password authenticating on 0.16,
provision re-apply, restart persistence.

**Module verdict: DNS-arrival race (decided 2026-10-19).** On hosts
whose resolver config arrives LATE (DHCP-written `/etc/resolv.conf`,
the demo's resolvconf ordering), 0.16's reload validation reads an
empty resolver config during the provision apply, the apply fails at
the reload op BEFORE its restart step, and stalwart keeps the built-in
listener set with a failed provision unit (probe transcript
`docs/probes/2026-10-18-demo-smoke-backup/`). The fix is NOT unit
ordering: `network-online.target` is a no-op under dhcpcd - precisely
the late-DNS case - so ordering after it guarantees nothing. The
required pattern for late-DNS hosts is the resolver singleton the e2e
nodes and the demo all pin:

```nix
services.stalwart.provision.singletons.DnsResolver."@type" = "Cloudflare";
```

Static-DNS hosts (the consumer VPS shape) never see the race. The
wrapper deliberately does NOT default the singleton: DNS policy
(all lookups via Cloudflare) belongs to the consumer.

## Module: `services.dmarc-monitor`

Enables nixpkgs `services.parsedmarc` (the wrapper default is the vendored parsedmarc 11.3.0; the pin's own is 11.0.4 at `c555305` and `23bf3288`) with the heavy sinks OFF:
parsedmarc polls the `rua` mailboxes over IMAP and writes JSON+CSV reports to
`outputDirectory` (default `/var/lib/parsedmarc/reports`). The wrapper also
sets `StateDirectory = parsedmarc` (writable state for the DynamicUser) and
`CacheDirectory = parsedmarc` with `XDG_CACHE_HOME` pointed there (added
2026-12-03), so parsedmarc 11.3.0 keeps its downloaded IP-DB cache across
restarts instead of re-downloading on every start. Options: `enable`,
`outputDirectory`, `settings` (passthrough). Closes domains-repo findings
H1/H2 (rua reports go nowhere today).

0.16 CAVEAT (updated 2026-10-17, stalw.art/docs/mta/reports): Stalwart 0.16
natively imports and ANALYZES inbound DMARC and TLS AGGREGATE reports
(DMARCbis, 0.16.12+) AND inbound authentication-failure reports (DKIM/SPF/
DMARC, ARF), so parsedmarc's parsing monopoly is gone - it still uniquely
owns file-sink outputs and arbitrary-mailbox IMAP polling. Retire-or-keep
is decision C42 (decision-batch, evidence recorded 2026-10-17); the module
stands until that call.

## Module: `services.mail-facts`

Runs the `mail-facts` service: the receiver for the server's signed
webhook batches and the home of per-message delivery facts (design and
plan:
`docs/planning/2026-12-19_16-40_SUPERB-honest-email-tracking-design-and-pareto-plan.html`).
The service lives in the private repository `mail-facts`, so this public
flake never fetches it: the CONSUMER supplies the package, and the module
does nothing until `enable` is set together with one.

```nix
services.mail-facts = {
  enable = true;
  package = mail-facts.packages.${pkgs.stdenv.hostPlatform.system}.default;
  secretFile = "/run/secrets/mail-server-webhook-signing-key";
};
```

Options: `enable` (default `false`), `package` (default `null`; enabling
without it fails at eval and the message says why), `port` (default
`8098`), `secretFile` (the HMAC key file, required when enabled - the
same file the server signs with), `logLevel` (`debug`, `info`, `warn`,
`error`; default `info`), `apiKeyFile` (default `null`: the Query API's
bearer-token file) and `stalwart` (default off: the self-checks' access
to this server, with `url`, `user` and the required `passwordFile`).

What enabling does:

- **Switches the server's webhook tracer on.**
  `services.mail-server.deliveryTracking.webhook` gets `enable = true`,
  the same `port` and the same `secretFile` (each a `mkDefault`, so the
  tracer stays tunable), and the plan's `WebHook` row then posts to
  `http://127.0.0.1:<port>/hooks/stalwart`. The two must agree: a tracer
  port or key the receiver does not serve is an eval error.
- **One key file, two systemd credentials.** The stalwart unit loads it
  as `mail-server-webhook-signing-key`, the receiver as `signing-key`
  (`/run/credentials/mail-facts.service/signing-key`); the key is never
  a store value. Two more credentials join only when configured:
  `api-key` and `stalwart-password`.
- **A service user and one state directory.** `mail-facts.service` runs
  as the system user `mail-facts` over `/var/lib/mail-facts` - fixed,
  not an option (mount a volume there); tmpfiles creates it at boot with
  mode `0700`.
- **An invocation contract, not flags.** The unit runs `mail-facts
  serve` and passes every setting through the environment. The names
  have one source, `modules/delivery-facts-contract.nix`, which the
  server's tracer URL is built from as well. Always set: `MAIL_FACTS_ADDR`
  (`127.0.0.1:<port>`), `MAIL_FACTS_HOOK_PATH` (`/hooks/stalwart`),
  `MAIL_FACTS_SIGNING_KEY_FILE`, `MAIL_FACTS_STATE_DIR`,
  `MAIL_FACTS_LOG_LEVEL`. Set only when configured:
  `MAIL_FACTS_API_KEY_FILE` (when `apiKeyFile` is set), and
  `MAIL_FACTS_STALWART_URL`, `MAIL_FACTS_STALWART_USER` and
  `MAIL_FACTS_STALWART_PASSWORD_FILE` (when `stalwart.enable` is true).
  Readiness is sd_notify (`Type = notify`).
- **Two optional settings.** `apiKeyFile` loads the Query API's bearer
  token as the credential `api-key`; `/v1` then requires that token,
  while an unset file leaves `/v1` open (safe on the loopback only).
  `stalwart.enable` lets the service's self-checks read this server's
  management API with the admin account's Basic credentials (the counter
  check and the reconciler); it switches
  `services.mail-server.metrics.enable` on by default (the server serves
  the counters only there) and needs `stalwart.passwordFile`, the
  receiver's own copy of the admin password (the server's copy is private
  to the stalwart unit).
- **The dmarc-monitor hardening set.** No capabilities, private devices,
  mounts, users and tmp, `ProtectSystem = strict` with the state
  directory as the only write path, system-call and address-family
  filters.

Needs `services.mail-server.enable` on the same host and, through the
tracer, a 1.x server. Pinned by `mail-facts-eval` (the unit, the
refusals, the no-fetch rule) and `mail-facts-e2e` (a VM running the
module against a stub receiver that verifies the signature the way the
service will; ledger "The receiver module").

## SystemNix integration

```nix
# flake.nix
inputs.nix-email.url = "github:LarsArtmann/nix-email";

# host module
{ inputs, ... }: {
  imports = [ inputs.nix-email.nixosModules.default ];

  services.mail-server = {
    enable = true;
    hostname = "mail.example.com";             # FQDN; also the provisioned Domain
    admin.secretFile = "/run/secrets/admin";   # REQUIRED credential: the CLI's only auth path
  };
}
```

The repo (and the input above) is public - `git+ssh` works too. The
consumer wrapper (DiscordSync pattern) layers the rest: sops templates for
the IMAP / fallback-admin / relay passwords, port registration
(`lib/ports.nix`), hardening overrides, onFailure -> Discord (including
the `mail-deliverability-probe.service` unit), Gatus checks, and
backup-coordination for `outputDirectory`.

The consumer wrapper already exists as
`SystemNix/modules/nixos/services/nix-email.nix` (sops secrets for the IMAP
password / fallback-admin / relay password, onFailure alert routing, the
integration-registry backup-freshness entry) and is eval-contract-tested in
`SystemNix/tests/test-nix-email.nix` - enabling dmarc-monitor on evo-x2 is a
consumer-config flip plus filling the real
`platforms/nixos/secrets/nix-email.yaml` secret, not new wiring.

PIN DISCIPLINE: consumers of this flake SHOULD pin it by a hard rev/tag
(not `?ref=master`): the wrapper is verified against a SPECIFIC Stalwart
version (1.4.0 via `pkgs/stalwart_1`, the 1.x line being the default since the
2026-11-15 flip; the pin's `stalwart_0_16` 0.16.26 served until then) at a specific
nixpkgs rev, and both repos deliberately pin the SAME nixpkgs rev (compat
doctrine - bump both together; Renovate PRs are approval-gated so a nixpkgs
move never lands unreviewed). STATUS 2026-10-28: SystemNix currently
FLOATS `github:LarsArtmann/nix-email` (master; lock at our HEAD -
verified) instead of the earlier `?ref=v0.4.0` tag pin (C17a): their
stated mitigation is upstream master's own CI + the E2E suites and the
`nixpkgs.follows`-forced contract check (`checks.nix-email-contract`),
which is why the lockstep catch-up here was urgent - a trailing wrapper
lock breaks THEIR gate. The v0.5.0 tag SHIPPED 2026-10-28 (C43
answered CUT); the pin-point remains available for consumers wanting a
hard rev, while SystemNix stays on the float by their own choice.
InboxClean's `?ref=master` is fine there because it has no
nixpkgs-version-sensitive contract; this repo does.

Gatus checks for the VPS (on evo-x2, external viewpoint):

```yaml
- name: smtp-mx
  url: "starttls://mail.<domain>:25"
  conditions: ["[CONNECTED] == true", "[CERTIFICATE_EXPIRATION] > 720h"]
- name: imaps
  url: "tls://mail.<domain>:993"
  conditions: ["[CONNECTED] == true", "[CERTIFICATE_EXPIRATION] > 720h"]
```

## EventCatalog (catalog.home.lan)

nix-email is a fully governed EventCatalog source:
`scripts/export-catalog.py` emits the catalog tree (authored service
pages for `mail-server` and `dmarc-monitor` plus the decision records) and
the eventcatalog-hub consumes it via its `sources.manual.json` - a MANUAL
source, because the hub's depgraph only discovers Go modules.
Composition rule: our tree provides the service BODIES, deployment
badges union in from the SystemNix inventory tree (first-wins body,
badges union through - merge.py contract). The exporter is stdlib-only,
byte-deterministic, and `--selftest`-guarded (version lockstep 1.0.0
with the hub's inventory renderer, appliesTo resolution, no badges, no
catalog.index.json manifest). ADR statuses are honest: C42
(parsedmarc keep-or-retire) ships `proposed` until the owner decides;
C45 (stalwart pin vs overlay) flipped to `superseded` 2026-10-31 - it
was resolved by events (the pin advance shipped 0.16.26), not by an
owner call. Content edits happen in the
exporter's data dicts, never in generated trees; details in AGENTS.md
"EventCatalog integration".

## Go-live runbook (outline)

1. Provision Hetzner VPS (CX22-class); NixOS via the existing
   domains-repo cloud-init path. Set rDNS/PTR to the mail hostname.
   VERIFIED against Hetzner's official docs (docs.hetzner.com/cloud/servers/faq,
   2026-09-14): Hetzner Cloud blocks ports **25 and 465 by default on all
   cloud servers, enforced per account, both directions** - so inbound MX
   traffic on :25 is blocked too for a new account. After 1 month + first
   paid invoice, file a limit request (Hetzner Console > Limits) to unblock,
   case-by-case approval. Port 587 is never blocked (Resend relay
   unaffected). Plan the go-live AFTER the unblock is granted.
2. Stalwart admin bootstrap (0.16): set `services.mail-server.admin.username`
   - `admin.secretFile` (REQUIRED - the 0.16 fallback admin is a systemd
     credential and the provisioning CLI's only auth path; the wrapper's eval
     assertion refuses to build without it). Domain/account/DKIM provisioning
     is DECLARATIVE on 0.16 (`services.stalwart.provision.singletons/.objects`
     merged into the wrapper's plan - see "Per-account semantics" above); the
     web admin moved to `/admin` (a downloadable Application bundle served by
     stalwart - reverse-proxy the loopback httpBind). On the VPS the secret
     comes from a credential file (sops on the consumer side). Remote admin
     access plan (2026-09-30): the
     NetBird VPN on the pbx box replaces ad-hoc SSH tunnels as the standard
     path (SystemNix
     `docs/brainstorming/2026-09-30_netbird-larsartmann-cloud-selfhosted-vpn.md`
     Phase 3); SSH tunnels stay the break-glass fallback.

3. Terraform (`domains` repo): new `stalwart-mail` module - MX, SPF
   (`v=spf1 mx -all`), DKIM txt, DMARC with `rua=mailto:dmarc@<domain>`,
   MTA-STS + `_smtp._tls` TLS-RPT records; point `rua` mailboxes at the VPS.
   Outbound relay through Resend - the wrapper's `relay` option renders the
   0.16 MtaRoute objects (no hand-written settings).
4. Migrate mailboxes BEFORE the MX switch (imapsync 2.314 is in nixpkgs);
   lower MX TTL first, keep Workspace alive ~2 weeks as rollback.
5. evo-x2: enable `dmarc-monitor` against the `dmarc@` IMAP mailbox; drive
   the DMARC ladder (`none -> quarantine -> reject`) from the report data.
   Enablement goes through the SystemNix consumer wrapper
   (`modules/nixos/services/nix-email.nix`): flip `services.dmarc-monitor.enable`
   in the host config and fill the real IMAP-password secret - the sops
   wiring, onFailure alerting, and backup-freshness check are already layered
   and eval-tested there (see "SystemNix integration" above).
6. Backups (0.16, VM-VERIFIED 2026-10-18 on the pin - full transcripts:
   `docs/probes/2026-10-18-demo-smoke-backup/`):
   - **Full store**: stop stalwart, `stalwart --config <cfg> --export
     <dir>` (offline; 20 `subspace_*` files), restart. Restore = wipe
     `/var/lib/stalwart`, recreate `db/`, `--import <dir>` BEFORE the
     first start (the binary refuses a store that was ever started:
     "already contains data in the key ranges"), then `touch
     /var/lib/stalwart/v016-store-migrated` or the wrapper's store
     guard refuses the boot - verified end-to-end incl. listeners,
     logins, mail counts, and post-restore delivery.
   - **Config-only**: `stalwart-cli snapshot Domain Account Directory
     DnsServer DnsResolver AcmeProvider Tenant --allow-unresolved
     PublicKey,Role > plan.ndjson` (env `STALWART_URL/_USER/_PASSWORD`);
     secrets stripped by default (`--include-secrets` to include);
     restore via `stalwart-cli apply`. Snapshot enforces referential
     closure and rejects cycles without `--allow-unresolved`.
   - **Hot copy**: stop + `cp -a /var/lib/stalwart` + start is a valid
     full backup (verified: mail intact after restart); schedule as a
     stop/copy/start unit or accept btrfs-snapshot fallback; pull
     results to the evo-x2 pool via backup-coordination.

- **Per-account mail**: `stalwart-vandelay` (Stalwart's own export
  tool) IS in the pin (2.0.1 at `23bf3288`, eval-verified 2026-12-28;
  1.0.15 at `c555305` and 1.0.12 at fe132422 before - the older "not in
  nixpkgs" note is dead),
  but it is
  UNVERIFIED against a live store here; per-account export rides
  imapsync (2.314 in the pin) until the migration-tooling compare
  (ROADMAP, plan E13) runs on scratch mailboxes.
  The wrapper wires none of this (thin-wrapper doctrine); SystemNix
  owns the scheduling + backup-coordination layer (their repo).

7. DR: sops secrets for the VPS must also encrypt to a repo-level recovery
   age key, not only the VPS host key - a rebuilt VPS gets a new host key
   and would otherwise lose every secret (chicken-and-egg).

## Pin-advance runbook (consumer pin + workaround re-check)

Run this whenever nixpkgs moves (Renovate is approval-gated; python deps
inside nixpkgs are invisible to it, so the checks below are manual):

1. **Bump both locks together** (compat doctrine): `nixpkgs` input in THIS
   flake and in SystemNix's - same rev, same commit. Never land one without
   the other.
2. **Re-check the shipped workarounds - the presence list** (module comments
   carry the code side; this is the procedure side; every bullet is a fact
   the module depends on, re-verify each against the new pin):
   - `[elasticsearch]`/`[opensearch]` emission: rerun `nix build
     .#checks.x86_64-linux.dmarc-eval`
     and the `parsedmarc-e2e` VM test. **EXECUTED 2026-10-28 at the
     fe132422 advance**: nixpkgs PR #566282 (merged 2026-10-13) is IN the
     pin - the wrapper ports to `provision.opensearch` (mkRemovedOption
     on the elasticsearch name). The strip-guard STAYS (same shape,
     renamed `[opensearch]`; nixpkgs #563651 still open).
   - DIFF the parsedmarc module source at every advance, not just the
     known workaround keys (lesson 2026-10-28: the #566282 dovecot
     removal was discoverable in the fetched module in seconds, but was
     only found via a 25-minute VM red): fetch
     `nixos/modules/services/monitoring/parsedmarc.nix` at the new rev
     and grep for REMOVED wiring (`dovecot`, `localMail` shape, unit
     hardening changes) before building any VM check. **EXECUTED
     2026-10-28**: localMail no longer wires dovecot at all (postfix +
     a `[maildir]` watch only), which surfaced a REAL wrapper gap - the
     ProtectSystem=strict sandbox vs parsedmarc's `.Archive` mkdirs in
     postfix's spool. Fixed by the wrapper's storage contract (boot-time
     `tmpfiles` pre-creation of the maildir + an UNPREFIXED
     ReadWritePaths entry; a `-` prefix is silently evaluated-once at
     namespace setup and an ExecStartPre pre-creation dies at
     `226/NAMESPACE` - systemd namespaces EVERY ExecStartPre command);
     the whole contract is eval-pinned in `dmarc-eval`'s localMail-shape
     eval (three transcript-diagnosed VM runs, all evidence in
     CHANGELOG [Unreleased]/Fixed).
   - imapclient/python pin: check the NixOS python scope's `imapclient`
     version. Revert `parsedmarcPackage` in `modules/dmarc-monitor.nix` (and
     the `dmarc-eval` pin assertion) when the pin ships imapclient >= 4.1.0
     (mjs/imapclient#663). **EXECUTED 2026-10-28**: fe132422 ships 4.1.0
     (`nix eval`) + parsedmarc 11.0.2 on the py3.14 default scope - the
     py3.13 pin and the `ExecStart = mkForce` override are REVERTED; all
     five e2e fixtures re-verified host-side first
     (`scripts/host-parse-fixture.py`, incl. the three transcribed
     `arrival_date_utc` values and the aggregate identity fields).

- Stalwart version surface (updated 2026-12-28): the wrapper vendors
  the 0.16 module (`modules/stalwart-module/`, nixpkgs PR #552103 -
  still OPEN, `pkgs.stalwart` is still the 0.15.5 line at
  `23bf3288`, so the vendored dir stays) and the DEFAULT binary is the
  vendored `pkgs/stalwart_1` **1.4.0** (re-based 2026-12-02 on the
  pin's own `stalwart_1` 1.2.0 expression, advanced 2026-12-13 and,
  with the pin, 2026-12-28, on rustc 1.100 since then; 1.0.3 under the retired
  `stalwart_1_0` name since the owner default flip of 2026-11-15; the
  pin's `stalwart_0_16` **0.16.26**, now 0.16.27, served before it -
  still the migration-line pin: a
  pre-1.0 store migrates via stalwart-migrate BEFORE switching, or
  pins `stalwart_0_16`). The re-verification surface at a bump: (a) when PR
  #552103 merges into the pinned rev, retire the vendored dir
  (checklist in the module header); (b) re-verify the wrapper's 0.16
  object shapes if `stalwart_0_16` moves (schema.json diff via the
  provision check + the plan typecheck; DONE 2026-10-28 -
  provision-plan-eval green, stalwart-e2e green on 0.16.26);
  (c) 0.16.26's x86-64-v2 requirement is LIVE since the advance:
  every VM node running the 0.16 binary sets `-cpu max`
  (tests/common.nix `v2CpuPatches`, TCG-safe - `host` is invalid
  without KVM); REAL hosts need a v2-capable CPU check on the
  consumer side. The 0.16.26-overlay question (C45) is superseded -
  the pin itself now ships 0.16.26.

3. **Update the front door in the same commit**: the status blockquote's
   `Stalwart **x.y.z**` / `parsedmarc **x.y.z**` pair must name what the new
   pin builds - `readme-version-lockstep` fails the gate otherwise, and its
   `-fires` sibling proves that failure really fires. Re-run the dated
   verification pass while you are there (the FD4 surface: every module
   option name, the migration marker/port/dump paths, the runbook package
   claims, the demo port table, every cited `docs/probes/` path), rewrite
   the `**Verified <date>**` paragraph with what you re-checked and what
   you did NOT, and advance the pin rev named in the status line.
4. **Advance the SystemNix consumer pin**: update the `nix-email` input rev
   (hard rev or release tag - see PIN DISCIPLINE above), `nix flake update
   nix-email`, restore any option-gated test cases the old pin forced out
   (the relay-credential assertions were the first instance), delete dead
   option-existence guards, then `nix flake check` in BOTH repos. Gate
   commands never wear pipes. Since the 2026-09-17 flake-parts migration,
   the bump also decides what happens to nix-email's `flake-parts` input:
   dedupe it (`inputs.nix-email.inputs.flake-parts.follows =
   "flake-parts"` in SystemNix - the fleet already carries one
   flake-parts node) or accept a second lock node; nix-email floats
   flake-parts (lock-pinned), so `nix flake update flake-parts` moves it
   independently of nixpkgs.
5. Tag a release here when the modules changed; SystemNix's pin should
   reference it (the consumer contract is versioned by the tag, the exact
   rev stays locked in flake.lock).

## Development

Language note: the project vocabulary (plan, reconcile set, match
property, singleton, datastore descriptor, ...) is defined in
[docs/DOMAIN_LANGUAGE.md](docs/DOMAIN_LANGUAGE.md) - read it before the
module docs if the provisioning terms are new.

The devShell carries the tooling (`nix develop`): alejandra, actionlint +
shellcheck (actionlint without shellcheck on PATH is blind to shell
findings), python3 for the scripts. The quality gates, in order of
authority:

- `nix flake check` - the full gate: eval contract + the VM E2E tests.
- `nix fmt -- . --check` - what CI enforces. The flake's `nix fmt` is a
  unified wrapper: alejandra (`.nix`) + dprint (json/yaml/markdown), so a
  green check proves both toolchains. Always pass `.` (a bare `nix fmt`
  forwards no paths and dies on stdin).
- `buildflow` - the fmt/lint/repair wrapper around both (see
  `.buildflow.yml` for deliberate skips; AGENTS.md documents known lint
  noise).

Gate commands never wear pipes (`cmd \| tail` can print PASSED on a failing
run) - redirect to a file and read it. See
[CONTRIBUTING.md](CONTRIBUTING.md) for the verified-facts ledger rules and
the architecture-diagram regen command.

## Platform support

The VM tests gate `stalwart-e2e`/`stalwart-relay-e2e` to **x86_64-linux
ONLY**. Nobody has ever executed them under qemu-aarch64 (slow-TCO trap
noted in the flake); `dmarc-eval` is arch-independent and runs everywhere.
ARM users: the modules themselves are arch-neutral Nix - only the VM test
gate is missing - but treat aarch64 as untested until someone runs it.

## Verified-facts ledger (do not re-derive from memory)

### Stalwart 1.x (vendored ahead of nixpkgs; continuously VM-tested, the DEFAULT since 2026-11-15)

- **The vendored train** (owner decision 2026-11-05, "all latest, ahead of
  nixpkgs"): `packages.stalwart_1` = server **1.4.0** + webui **2.3.1** +
  spam-filter **3.0.8** ([pkgs/stalwart_1](pkgs/stalwart_1/), re-based
  2026-12-02 on the pin's own `stalwart_1` 1.2.0 expression, advanced
  2026-12-13 to nixpkgs master's 1.2.4 expression and on 2026-12-28,
  with the pin, onto the pin's own 1.2.4 expression; comment-stripped
  diffs against the pin (2026-12-28) show only version, hashes, the
  rustc 1.100 toolchain argument of the server (delta (d) below) and
  the wrapper's usual omissions (update scripts, maintainers); the
  `stalwart_1_0` and `stalwart-cli-1_0` vendor copies are retired), the
  provisioning CLI is the pin's `stalwart-cli` **2.0.1** (floor-asserted
  at >= 1.0.14: older CLIs cannot parse the 1.x schema - the "unknown
  variant `sieve`" apply failure class), and `packages.stalwart-migrate`
  is the vendored **1.2.0** ([pkgs/stalwart-migrate](pkgs/stalwart-migrate/),
  vendored since 2026-12-13 and at 1.2.0 since 2026-12-28: 1.2.0 writes
  stores for Stalwart v1.3.1 and requires a 1.3.1+ target server, while
  the pin still ships 1.1.0; 1.1.0 served the 1.2.x trains and the pin's
  **1.0.9** the trains before 2026-12-13). The module default IS `pkgs/stalwart_1` since the owner
  flip of 2026-11-15: 1.0.0 is a HARD store-migration boundary (new DB
  layout, renumbered ids) - a 1.x binary on a pre-1.0 store is the same
  poison class as 0.16-on-0.15, so a pre-1.0 store migrates BEFORE
  switching (or pins `stalwart_0_16`; the migrate e2es pin their 0.16
  seeding nodes).
- **1.0 dialect renames (VM-proven by `stalwart-e2e-v1`, the full battery
  on 1.0.3, again on 1.2.2 in 2026-12-03 and on 1.2.4 in 2026-12-14)**: listener/relay plan key `tlsImplicit` -> `implicitTls`
  (three render sites in `modules/mail-server.nix` + the
  `provision.nix` example), and `MtaRouteRelay` `address` -> `host` -
  both cross-checked against stalwart-migrate's `SCHEMA_CHANGES.md`.
  The wrapper renders both dialects version-aware
  (`lib.versionAtLeast (lib.getVersion cfg.package) "1.0"` branches).
- **The migration tool's schema gate is EXACT-VERSION on the store's
  schema number, not the binary version** (source-settled 2026-11-06):
  `source-v016` adapter matches `StoreSchema::V016(SCHEMA_VERSION)`
  exactly, and `DATABASE_SCHEMA_VERSION = 6` in BOTH v0.16.26 and
  v0.16.27 (both tags' `crates/common/src/lib.rs`) - so the pin's
  0.16 store (0.16.26 then, 0.16.27 at `c555305` and `23bf3288`) IS
  accepted by the tool, by 1.0.9 and again by 1.1.0 (rehearsal 2026-12-14)
  and by 1.2.0 (rehearsal 2026-12-28); the tool
  README's "run 0.16.27 first" is prose conservatism, not a gate.
- **Migration rehearsal**: `tests/stalwart-migrate-1x-e2e` (two-node VM)
  seeds a real 0.16 store (0.16.27 at the `23bf3288` pin, `c555305`
  before; wrapper
  provision + authenticated 587 needle mail), hands the stopped store
  over as a tar, and drives stalwart-migrate `prepare` (interactive,
  through a pty - `script -qec` + `yes "" | head -200`;
  `--non-interactive` only VALIDATES an existing answers.toml) and
  `run --final --yes --owner <uid:gid>`; the 1.x server then serves the
  migrated store with the 0.16 password and needle mail intact, and the
  declarative plan re-applies. **GREEN end to end 2026-11-06 (server
  1.0.3, migrate v1.0.6), 2026-12-03 (server 1.2.2, migrate 1.0.9) and
  2026-12-14 (server 1.2.4, migrate 1.1.0: `prepare` reported `37
  objects to write, 2 dropped, 108 warnings, 0 errors, 5 questions
  answered now`, `run --final` ended `status: ok` with the run log
  saying `"edition":"community"`)** - the gate that gated the
  2026-11-15 default flip, and it passed all three times. Since
  2026-12-14 a `versions` subtest pins the claim to the transcript: the
  in-guest `stalwart --version` / `stalwart-migrate --version` dumps
  must equal the versions the flake builds.
- **Migrated tracers are orphans, and 1.x caps journal tracers at ONE**
  (round-gate transcript 2026-11-15): stalwart-migrate carries the
  0.16-era Tracer row into the v1 store under a NEW opaque id, and the
  wrapper's Tracer reconcile (`match = "*"`; `x:Tracer` has no label
  property) can never destroy it - so the cutover plan apply fails at
  reload with `Only one journal tracer is allowed`. RUNBOOK STEP before
  the plan applies: with the 1.x server serving the migrated store,
  `stalwart-cli query Tracer`, filter the `Journal` rows, and delete
  their ids via `stalwart-cli delete Tracer --stdin` (ids on stdin; the
  wrapper re-provisions its own; the store also carries a migrated
  `Log` tracer - fine, the 1.x cap is journal-only).
  Rehearsal-pinned as the `orphan purge` subtest; the rehearsal runs
  exactly these two spellings against CLI 2.0.1 on 1.2.2 (green
  2026-12-03) and on 1.2.4 (green 2026-12-14), and `stalwart-cli --help`
  lists both verbs.
- **Relay credentials are a tagged `auth` object from 1.2.2** (source:
  `crates/registry/src/schema/structs.rs` `MtaRouteRelay` +
  `MtaRelayAuth`, diffed v1.2.1 -> v1.2.2: 1.2.1 still carries the flat
  `authUsername`/`authSecret` pair, 1.2.2 drops it; re-diffed v1.2.2 ->
  v1.2.4: the struct is identical). The wrapper
  branches on the server version (`relayAuthObject`,
  `modules/mail-server.nix`): >= 1.2.2 renders `auth = { "@type" =
  "Basic"; username; secret."@type" = "File"; secret.filePath = ... }`,
  older lines keep the flat pair, and a relay without `username` emits
  no `auth` key at all (server default = None). VM-proven on 1.2.2, on
  1.2.4 (2026-12-14, all five subtests incl. the bounce path: a
  refusing smarthost defers, then drains on recovery) and on 1.4.0
  (2026-12-28, same five) by
  `stalwart-relay-e2e`. CONSUMER FALLOUT: any consumer test that
  asserts `relay.authUsername` / `relay.authSecret` breaks on the
  switch - SystemNix's `tests/test-nix-email.nix` did; since their
  commit `c8fe7a846` it carries the version-aware mirror
  (`relay.auth."@type" == "Basic"`, like its `host`/`address` branch)
  and its `nix-email-contract` is green against this tree again
  (2026-12-07, `--override-input nix-email`, all eval assertions
  passed).
- **stalwart-cli 2.0.1 prints sentence-case result lines** (VM
  transcript 2026-12-03): `✓ Upserted|Updated|Reconciled|Created|Removed
  <Type> (N object[s])` and a `Done: 3 destroyed, 7 updated, 6 created`
  summary - CLI 1.x printed `upserted Certificate`. A test that greps
  the apply log must match case-insensitively or on an object field;
  `stalwart-bind-e2e` was red on this for one CI run (`7dd8387`).
  `answering at http://127.0.0.1:8080 (configured: ...)` is the
  WRAPPER's own `stalwart-provision` line, not CLI output.
- **Rate limiter windows are CLOCK-ALIGNED** (source: 1.2.2
  `crates/store/src/dispatch/lookup.rs` `RateWindow::new`, unchanged in
  1.2.4 - `index =
  now / period` and `expires_in = period - now % period` both derive
  from the wall clock, and `index` is part of the bucket key): a `3/1m`
  bucket refills at every wall-clock :00, NOT 60 s after its first
  hit. A burst at :59 followed by a probe at :01 sees a fresh bucket.
  This is the root cause of two "refill flakes" in the e2e flood
  subtest (2026-10-19 single observation; CI run `47112189601`,
  2026-12-03: burst 13:15:59.2, probe 13:16:01.3, 3 banners + 7
  hangups in the burst, then a banner). The subtest now parks the VM
  in the first half of a minute before the burst (`tests/stalwart-e2e.nix`; transcript set under
  `docs/probes/2026-12-03/`);
  any new limiter probe must do the same or stay well inside one
  window. Sizing consequence: a limiter can admit up to 2x its rate
  across a boundary (the tail of one window plus the head of the next).
- **stalwart-migrate's Cargo defaults include `enterprise`** (its
  `default = ["rocks", "enterprise"]`, unchanged at v1.1.0): a default
  build writes an enterprise-flavored target store, and the tool's own
  contract is "the edition of the v1 server that will open the target
  must match the edition of this tool". The wrapper's vendored package
  (nixpkgs' own expression, `withEnterprise ? false`) builds with
  `buildNoDefaultFeatures` + the store-backend features (`rocks`,
  `sqlite`, `postgres`, `mysql`, `s3`, `azure`, `redis`) and no
  `enterprise`, to match the OSS `stalwart_1` (VM-proven: round 4's run
  log said `"edition":"enterprise"`, round 5's `"community"` with a
  clean cutover; the 1.1.0 rehearsal's run log repeats `"community"`).
- **The 0.16 store guard is a format-blind heuristic** (non-empty db
  without the marker = refuse): it CANNOT distinguish a
  migrate-written 1.0 store from a pre-0.16 store. A wiped-dataDir
  rehearsal must re-mark via its own escape hatch (`touch
  <dataDir>/v016-store-migrated`); a live pbx flip does NOT need this
  (the marker survives from the 0.16 era). The consumer-flip runbook
  owns guard semantics for the 1.x line.
- **The 1.x binary needs x86-64-v2**: VM tests get it structurally via
  `tests/common.nix` `v2CpuPatches` (`-cpu max`, TCG-safe, applied at
  test level in every `runNixOSTest`); a real host needs a consumer-side
  CPU check before flipping.
- **webui pairing**: the 1.x line pairs with webui **2.3.1** on 1.4.0
  (REQUIRED >= **2.3.0** since 1.3.0 "to manage booking pages, polls
  and video providers"; **2.2.0** on 1.2.4, REQUIRED by 1.2.4 for the
  branding settings; **2.1.2** on 1.2.2,
  **2.0.5** on 1.0.3; vendored in `pkgs/stalwart_1/webui.nix`); the `webui-1.0.10` fact below is the
  0.16/`stalwart_0_16` line and stays true for it.
- **1.2.2 -> 1.2.4 delta (advanced 2026-12-13; source-level diff of the
  v1.2.2/v1.2.4 tags + both CHANGELOG sections, then the full battery on
  1.2.4)**: nothing the wrapper renders changed shape. (a)
  `MtaRouteRelay` is identical in both tags of
  `crates/registry/src/schema/structs.rs` (host, port, protocol, auth,
  allowInvalidCerts, implicitTls, tlsSettings, name, description), so
  the `>= 1.2.2` relay-auth branch below stays valid. (b) The renamed
  and removed properties are outside the wrapper's plan vocabulary:
  `emailAlert` -> `channel` (1.2.4), `archiveDeletedItemsFor` ->
  `archiveDeletedEmailsFor` (1.2.3; stored settings are kept, only JSON
  plans must switch), the calendar `emailTemplate`, alarm `template`
  and `httpRsvpTemplate` overrides (removed), and `logo` (moved from
  tenant/domain settings into branding, migrated on first start) - no
  wrapper plan, test, consumer plan or consumer test names any of them
  (grep 2026-12-13); the only hit is the 0.15 -> 0.16 converter
  `modules/stalwart-module/migrate_v016.py`, which emits the 0.16 `logo`
  key into a 0.16 TARGET store and stays correct (the rename concerns
  stores served by 1.2.4). (c) 1.2.4 tightens the
  relay-target SSRF guard the wrapper already mechanizes at eval time
  (the `relay.address` loopback assertion in `modules/mail-server.nix`):
  the live delivery test no longer connects to loopback addresses, and
  it and the queue also refuse IPv4-mapped loopback and unspecified
  addresses. (d) 1.2.3 bounds inbound DMARC/TLS/ARF report analysis
  (`maxInboundReportEntries`, default 100,000) - the crafted-report
  memory-exhaustion fix that makes the advance security-relevant. (e)
  Additive plan dialect: `#creation-id` references are now also
  accepted in `blobEncryptionKey`, `backupEncryptionKey` and
  `delegateIds`. **ONE-SHOT POST-UPGRADE STEP for every store created
  by an earlier version** (1.2.4 upgrade instructions): the default
  Administrator role lacks `sysBrandingGet` and `sysBrandingUpdate`
  (the instruction also names `sysMessagingGateway*`, which only the
  Enterprise build has - see the rehearsal result below); restart the
  server ONCE with
  `STALWART_UPDATE_ROLE_PERMISSIONS=true`
  (`crates/store/src/registry/local.rs` reads the variable, `"1"` or
  `"true"`, case-insensitive; `crates/common/src/manager/defaults.rs`
  then adds every default permission newer than
  `V1_0_0_LAST_PERMISSION` that a default role neither enables nor
  disables), then remove it - or add the permissions by hand as
  recovery administrator. The vendored module's only static unit-env
  surface is `services.stalwart.environmentFile`, so the one-shot is a
  CONSUMER action; the migration rehearsal proves it on a migrated
  store (its `post-upgrade one-shot` subtest, 2026-12-14:
  `System Administrator` goes from 435 to 437 enabled permissions -
  exactly `sysBrandingGet` + `sysBrandingUpdate` added, the other three
  default roles unchanged - so the `sysMessagingGateway*` part of the
  instruction does not apply to the OSS server: those permissions exist
  only under `#[cfg(feature = "enterprise")]`
  (`crates/registry/src/schema/enums.rs`); transcript
  `docs/probes/2026-12-14-migrate-1x-rehearsal-1.2.4/`).
- **1.2.4 -> 1.4.0 delta (advanced 2026-12-28; source-level diff of the
  v1.2.4/v1.4.0 tags - the CHANGELOG at v1.4.0 carries [1.3.0],
  [1.3.1], [1.3.2] and [1.4.0]; the 1.3.0 and 1.3.1 releases are
  withdrawn upstream, 1.3.2 is the surviving 1.3 - then the full
  battery and the demo drills on 1.4.0)**: nothing the wrapper renders
  changed shape. (a) `MtaRouteRelay` is byte-identical in both tags'
  `crates/registry/src/schema/structs.rs`, so the `>= 1.2.2` relay-auth
  branch below stays valid (`stalwart-relay-e2e` green on 1.4.0). (b)
  The registry schema only GREW: 1204 -> 1488 property names in
  `crates/registry/src/schema/properties_impl.rs`, none removed or
  renamed; the event catalog grew 682 -> 696 and the metric catalog
  402 -> 403 (`crates/trc/src/event/enums.rs`), so every event name
  the wrapper's tracers include still exists (the plan validator,
  which reads the server's own `schema.json.gz`, accepted every
  wrapper plan in `stalwart-bind-e2e`). (c) Two SETTINGS are gone for
  consumers since 1.3.0, neither rendered by the wrapper: the OpenID
  Connect directory's `trustedProvider` (list the issuer in
  `tenantTrustedDestinations` instead) and the calendar `httpRsvpUrl`
  (the URL is derived, `<public-url>/rsvp`, `crates/common/src/config/
  groupware.rs` at v1.4.0); both survive as registry PROPERTY names,
  so a plan carrying them still applies and is silently not honoured -
  a consumer with an Oidc directory must switch (consumer-layer
  concern, AGENTS.md "SystemNix layers"). Neither consumer sets it
  (read-only `git grep` of SystemNix and pbx-artmann, 2026-12-28;
  pbx-artmann's `pocketid` Oidc directory carries `issuerUrl` and
  `usernameDomain` only), so there is no hand-off row. (d) TOOLCHAIN:
  v1.4.0's
  `Cargo.lock` carries `smallvec 2.0.0` with `rust-version = "1.100"`
  and cargo refuses the pin's default platform ("rustc 1.99.1 is not
  supported by the following package: smallvec@2.0.0 requires rustc
  1.100", build log 2026-12-28); the vendored package builds on
  `rustPackages_1_100.rustPlatform` (rustc 1.100.0, in the pin's binary
  cache: no rustc is built from source). Of the 817 vendored crates it
  is the only one above 1.99 (next: mail-parser, 1.98). (e) The
  `foundationdb-c` build feature is gone (the wrapper's `foundationdb`
  survives); `librocksdb-sys` stays at `0.19.0+11.8.1`, so `rocksdb_11_8`
  stays. (f) **ONE-SHOT POST-UPGRADE STEP for every store created
  before 1.4.0** (1.4.0 upgrade instructions): restart the server ONCE
  with `STALWART_UPDATE_ROLE_PERMISSIONS=true` to add the
  calendar-link permissions. Proven on a MIGRATED store
  (`tests/stalwart-migrate-1x-e2e`, 2026-12-28, store written by
  stalwart-migrate 1.2.0): the tool already carries the v1.3
  permissions into the migrated default roles (`sysBrandingGet` is in
  the BEFORE dump), so the one-shot adds exactly the 1.4.0 set and
  nothing else - `System Administrator` 475 -> 480 (the five
  `sysCalendarLink{Get,Query,Create,Update,Destroy}`), `Group` 270 ->
  276 and `User` 292 -> 298 (those five and `calendarLinkPublish`),
  `Tenant Administrator` 53 unchanged, nothing removed; transcript
  `docs/probes/2026-12-28-migrate-1x-rehearsal-1.4.0/`). Proven as well
  on a store opened IN PLACE (2026-12-30, `tests/stalwart-upgrade-e2e`:
  the pin's 1.2.4 writes the store, the vendored 1.4.0 opens it after a
  `switch-to-configuration switch`): without the one-shot the roles keep
  their 1.2.4 permissions - `System Administrator` 437, `Group` 241,
  `User` 263, none of the calendar-link set - and ONE restart with the
  variable set brings them to 480 / 276 / 298, the counts the migrated
  store ends with; the password, a stored mail and a fresh plan apply
  survive the switch; transcript
  `docs/probes/2026-12-30-inplace-upgrade-1.2.4-to-1.4.0/`). (g) **Since
  1.3.1 unauthenticated mail without a `From` header and without a
  DMARC author domain is refused at DATA**: `550 5.7.1 Missing author
  address in From header.` (`crates/smtp/src/inbound/data.rs` at
  v1.4.0, the guard `parsed_message.all_from().next().is_none()`; the
  string does not exist at v1.2.4). The demo smoke's catch-all leg sent
  such a message and went RED on it; it now sends a valid message and
  asserts the refusal as its sixth leg (transcript
  `docs/probes/2026-12-28-demo-smoke-1.4.0/`). Authenticated submission
  is not affected. (h) **Telemetry**: a request without credentials
  is the event `auth.credentials-required`, counted by
  `stalwart_auth_credentials_required_total`, instead of
  `auth.failed` ([1.4.0] CHANGELOG) - `auth.failed` counts drop on an
  upgraded host (docs/MONITORING.md, the "Failed auth burst" alert).
  It is the only metric type added between the tags; the 1.4.0
  `stalwart-e2e-v1` dump lists 46 HELP series
  (`docs/probes/2026-12-28-demo-smoke-1.4.0/telemetry-1.4.0-series.txt`).
  (i) On a listener bound to all addresses an inbound throttle keyed
  on `local_ip` now counts each local address separately ([1.4.0]
  CHANGELOG, "Network"); the wrapper's `local_ip` key name
  (`throttleKeyMap`) is unchanged and its own limiter test stays green.
  (j) `stalwart-cli` 2.0.1 pairing and the queued reply
  `250 2.0.0 Message queued with id <hex>.` are unchanged on 1.4.0 (VM
  battery 2026-12-28).
- **What a message reports about itself (demo-VM probes 2026-12-21, the
  `mail-facts` phase 0; transcript
  `docs/probes/2026-12-21-mail-facts/`)**: (a) ONE queue id, three
  spellings: hex in the reply (`250 2.0.0 Message queued with id <hex>.`,
  where `<hex>` is a placeholder and the real id has no brackets),
  the decimal JSON integer `data.queueId` in every webhook event, and the
  registry `id` of the queue entry, which is the base32 numeral of the
  same number in the alphabet `abcdefghijklmnopqrstuvwxyz792013`
  (encodify 1.0.3 `src/base32/alphabet.rs`; `Id` is `crates/types/src/id.rs`,
  `QueueId` a `u64`); verified on two reply-and-entry pairs, helper
  `scripts/queue-id-spellings.py` in the probe directory. The queue entry
  has no field that names the number: its `id` is the number, spelled. (b)
  The bare `250 2.0.0 Message queued for delivery.` is shared by the Sieve
  `discard` path and the report-consumed path, and names no id; the
  report path needs the address in `ReportSettings.inboundReportAddresses`
  AND `inboundReportForwarding=false` (with forwarding on, the demo
  default, the report is still stored in `DmarcExternalReport` and
  answered with an id). The spam-filter discard reply was not reproduced:
  GTUBE is classified and delivered. (c) `MtaStageAuth.mustMatchSender`
  (demo default `{"match":{},"else":"true"}`) refuses, at MAIL FROM, every
  envelope sender that is neither the authenticated account nor one of its
  associated addresses, with `501 5.5.4 You are not allowed to send from
  this address.` (seen for `bounce+tag@<own domain>` and for a foreign
  domain) and prints no journal line at the default level. `ENVID` and
  `ORCPT` survive as `envId` and the recipient's `orcpt` on the queue
  entry. (d) A `WebHook` tracer (level `debug`, `eventsPolicy: include`)
  posts `{"events":[...]}` batches with a lowercase `x-signature`
  (HMAC-SHA256, base64, over the raw body). Every event is
  `id, createdAt, type, data`; `data` always has `spanId`, `queueId`,
  `from`, `to`, `size`. A batch mixes messages (20 events from several at
  `throttle` 1000). Per-recipient events (`delivery.delivered`,
  `delivery.rcpt-to-rejected`, `delivery.dsn-*`) carry `to` as a string,
  message-level ones as an array; one submission with two local
  recipients is ONE queue id. A rejection is `delivery.rcpt-to-rejected`,
  `delivery.dsn-perm-fail` and `queue.dsn-queued`, and the bounce re-enters
  as a NEW queue id and a local `message-ingest.ham` from the null sender.
  A deferral is `queue.rescheduled` with the next retry. A local delivery
  through the catch-all shows the catch-all account in `data.to`, not the
  original recipient; local delivery drains the queue at once. (e) The
  queue is read only through JMAP (`POST /jmap/`, `x:QueuedMessage/query`
  then `/get`, `/set` destroys; permissions
  `sysQueuedMessage{Query,Get,Update,Destroy}`; a plain user gets a JMAP
  `forbidden`; `stalwart-cli query QueuedMessage` prints a projection,
  `get` the full object). A 451 at RCPT retries at +120 s, then +300 s;
  `nextNotify` is +24 h, the time to live 3 days. `GET /api/live/delivery/`
  is a standalone diagnostic of a domain or address (a queue id gets 400)
  that resolves DNS and ignores `MtaRoute`.
- **The wrapper's webhook tracer (`deliveryTracking.webhook`; plan tasks
  T05/T06, 2026-12-23)**: (a) The wrapper renders its `WebHook` tracer as
  an `upsert` on `url` with no scope. `tests/stalwart-e2e` applies the
  wrapper plan three times against one store (boot, a unit restart, and
  another restart after a consumer adds a row of their own with a
  `create` op): the wrapper's row stays ONE row with the SAME store id,
  and the consumer's row survives the third apply (class read back: two
  rows) - on 0.16.27 and on 1.x (1.2.4 on 2026-12-23, 1.4.0 on
  2026-12-28; `stalwart-e2e` and `stalwart-e2e-v1`).
  So `create` is the wrong verb (one row per apply, a server-assigned id
  each time - demo VM 2026-12-21) and `reconcile` would destroy consumer
  rows. (b) The plan
  validator (the build-time Lua sorter over the server's own
  `resources/schema/schema.json.gz`) refuses two shapes the server-side
  apply accepts from a hand-written plan: an `@type` key in a `WebHook`
  body ("`WebHook` has unknown key `@type`") and an `events` map ("expected
  `set<enum<EventType>>` to be a unique array of `enum<EventType>` (got
  `object`)"). The wrapper renders no `@type` and a unique array; the
  store hands the set back as a nineteen-key map. (c) The stored row
  carries the signing key as its credential path only:
  `"signatureKey":{"filePath":"/run/credentials/stalwart.service/mail-server-webhook-signing-key","@type":"File"}`,
  and no `secret` appears anywhere in the row (both server lines). (d)
  `telemetry.events-dropped` is a 1.x event: v0.16.27 has no
  `EventsDropped` variant, v1.0.0 has it (upstream
  `crates/trc/src/event/enums.rs` at both tags), and a 0.16 plan validator
  refuses the name ("does not have variant") - which is how the migrate
  tests caught an ungated journal include set. The wrapper gates the
  event on the server version; `telemetry.webhook-error` exists on both
  lines. (e) Source, both lines (`crates/common/src/config/telemetry.rs`,
  `if !hook.enable { continue; }`, line 466 at v0.16.27 and line 599 at
  v1.2.4): a disabled webhook is skipped before its headers, client or
  key are read - both VM lines provision and run with `enable = false`
  while the credential path does not exist. An ENABLED webhook whose key
  cannot be read is not a provisioning failure: the server logs the
  configuration build error "Unable to retrieve signature key: ..." and
  falls back to an EMPTY key (v1.2.4, lines 629-638; source-level, not
  transcript-proven). (f) Read-back: `stalwart-cli query WebHook --fields
  id,url,enable,level --json` prints one JSON object per row;
  `stalwart-cli get WebHook <id> --json` prints the full object,
  `eventsPolicy` included.
- **The receiver module (`services.mail-facts`; plan task T08,
  2026-12-23)**: (a) The webhook client is a plain HTTP client: on 1.2.4
  and on 1.4.0 (2026-12-28)
  it posts to a LOOPBACK receiver (`http://127.0.0.1:8098/hooks/stalwart`)
  - the SMTP loopback refusal does not apply (`tests/mail-facts-e2e`,
    a stub receiver). (b) The signature: `X-Signature` equals base64 of
    HMAC-SHA256 over the raw request body, keyed with the bytes of the key
    FILE - a stub holding the same file (no trailing newline) verified
    every batch; the same stub with a wrong key saw the server log
    `Webhook collector error` (once in the two minutes that followed: one
    batch, no retry inside that window) and land nothing. (c) ONE
    authenticated submission to a local recipient reaches the receiver as
    FIVE events, in this order: `queue.authenticated-message-queued`,
    `delivery.attempt-start`, `message-ingest.ham`, `delivery.dsn-success`,
    `delivery.completed` - all with the same `data.queueId` (a JSON number)
    and an `id` string, within about three seconds of the 250 on an idle
    host. The reply carries that id in hex WITHOUT brackets (`250 2.0.0
    Message queued with id 4d3373056800000.`) and the number it spells
    equals `data.queueId`; the VM test derives the one from the other.
    (d) The unit: `Type = notify` (the service signals READY), a system
    user, a tmpfiles state directory (`0700`), and the dmarc-monitor
    hardening set - a Python stub runs under it unchanged.

### parsedmarc / mailsuite (vendored 11.3.0 + 2.3.7 ahead of nixpkgs, 2026-11-06; advanced 2026-12-02)

- **The wrapper default IS the vendored closure**: parsedmarc **11.3.0**
  (latest; the line carries the GHSA-3588-2mr7-vrcm fix - the
  STARTTLS-strip credential leak affecting <= 11.2.0) with mailsuite
  **2.3.7** (the pin's own package, fixes GHSA-2x4j-7g3q-wr6f and the
  Maildir poison GHSA GHSA-9jx3-p8wm-g8vw), via
  `services.dmarc-monitor.package` (default `import ../pkgs/parsedmarc`).
  History: vendored 2026-11-06 at 11.2.1 + 2.3.4, advanced to 11.3.0 +
  2.3.7 on 2026-12-02 (`parsedmarc-e2e` green). The pin's `pkgs.parsedmarc`
  is 11.0.4 at `23bf3288` (same at `c555305`; 11.0.2 at fe132422) as a PIN FACT - the nixpkgs
  module has NO package option and hardcodes
  `ExecStart = ${lib.getExe pkgs.parsedmarc}`, so the wrapper renders
  ExecStart with `mkForce` from its own option. A pin advance that ships
  parsedmarc >= 11.3.0 deletes the whole vendor tree wholesale (attr
  names match nixpkgs by design).
- **mailsuite 2.3.3+ no longer bootstraps a bare Maildir** (VM-proven,
  parsedmarc-e2e round 1): `MaildirConnection.__init__` stats `cur/` and
  dies `FileNotFoundError` on a bare root dir - the wrapper's tmpfiles
  now pre-create root + `new/cur/tmp` (FOUR rules, recipient-owned
  0700), eval-pinned by `tests/dmarc-eval.nix`
  (`localMailTmpfilesRules`).
- **parsedmarc 11.2.x moved every heavy sink to EXTRAS** (upstream issue
  #883): the base dep set is dnspython[doh], expiringdict, httpx, lxml,
  mailsuite>=2.3.4, maxminddb, publicsuffixlist, python-dateutil, tqdm,
  xmltodict, pyyaml - dateparser/requests/elasticsearch/kafka/azure are
  GONE from base (11.2.1's own pyproject.toml; the 11.3.0 expression
  rides the pin's dependency wiring instead).
- **11.2.1 parked `requires_python` inside `[build-system]`** - an
  invalid build-system property; hatchling REFUSED the build ("Unknown
  properties: requires_python"), so the 11.2.1 vendored package carried
  a postPatch that stripped it. 11.3.0 removed the line upstream, and
  the vendored package carries NO postPatch (`pkgs/parsedmarc/package.nix`;
  python 3.14.10 satisfies `>= 3.11`). Diff that stanza at every bump:
  re-adding the patch on a version that no longer has the line fails its
  own replace.
- **Lockstep follows the wrapper**: `readme-version-lockstep` derives the
  parsedmarc version from a NixOS-eval of the wrapper default
  (`deployedParsedmarc` hop in `flake-modules/checks.nix`, mirroring
  `deployedStalwart`), and `tests/dmarc-eval.nix` floors the DEPLOYED
  version at 11.2 (the security-fix line).

### Stalwart 0.16 (transcript-pinned during the 2026-10-16/17 upgrade)

> **PIN RIDE-ALONG 2026-10-28**: the fe132422 advance moved the binary
> 0.16.22 -> 0.16.26 (delta table above). Re-verified on 0.16.26:
> provision-plan-eval (object shapes/typecheck), the stalwart-e2e VM run,
> the full parsedmarc-e2e suite, and the CardDAV probe baseline (17/18
> PASS reproduced unchanged; `docs/probes/2026-10-28-carddav-01626/`).
> The remaining transcript-pinned facts below date to 0.16.22 unless
> re-marked (a JMAP-specific probe re-run is NOT done - only the CardDAV
> surface was re-proven; re-run at the next bump that touches JMAP).

- **JMAP session endpoint moved**: `GET /jmap` -> 404 for everyone; session = `/.well-known/jmap` -> 307 (`location: /jmap/session`) -> 200 authed.
  ANONYMOUS session requests return 200 with `primaryAccounts: {}` (NOT
  401 - the enforcement point is the API POST, which 401s). `apiUrl` is an
  absolute `https://<host>/jmap/` URL (unusable in a DNS-less VM; tests
  strip scheme+authority). Demo-VM transcripts, 2026-10-16/17.
- **Account/User object schema (apply-transcript-pinned)**: `User.name` is
  the LOCAL PART (a full address fails apply: "Invalid email local part");
  there is NO `emailAddress` field (silently dropped); the synthesized
  `name@<Domain.name>` address is the unique `email` index and the auth
  identity (IMAP LOGIN and MAIL FROM both key on it); MAIL FROM outside
  the address set = 501. `EmailAlias.name` also takes the local part only.
- **Provision-plan dialect (`stalwart-cli apply`)**: ops apply SEQUENTIALLY;
  `#id` references resolve ONLY against earlier ops in the SAME plan;
  an upsert patching an existing object MUST carry its match property
  (`name` for Domain - "match property `name` is missing from the object
  body" otherwise); `credentials` must be the indexed-map form
  `{"0":{...}}`, not a JSON array; `MtaInboundThrottle` has no `name` -
  its implicit match key is `description` (wrapper emits
  `match = ["description"]`); DkimSignature needs NO `publicKey` (server
  derives it); Account match keys must be explicit (`match = ["name"]`) -
  value-matching breaks once the server hashes stored secrets.
  DIVERGENCE (VM-proven 2026-10-18, backup-transcript probes):
  `stalwart-cli snapshot` generates plans with NO Account matchOn
  (id-keyed upserts) - both shapes work; the wrapper deliberately sets
  `match = ["name"]` for e2e/demo idempotence (pinned by
  `provision-plan-eval`), so do not "fix" snapshot-derived plans to match
  the wrapper or vice versa.
- **Static `server.listener` config keys are SILENTLY IGNORED** on 0.16
  (binary-proven 2026-10-17): listeners live exclusively in the datastore,
  and a VIRGIN store binds only the built-in default set (smtp 25 + http
  8080). A non-8080 `httpBind` therefore bootstraps through the built-in
  endpoint: the provision unit probes `cfg.url`, falls back to
  `127.0.0.1:8080`, applies against whichever answered, restarts stalwart,
  then verifies `cfg.url`. An endpoint is accepted ONLY when its
  unauthenticated `/jmap/session` carries
  `urn:ietf:params:jmap:core` - a bare HTTP answer on the built-in port is
  not identity (post-fix, 2026-10-23: the built-in port is Stalwart's only
  on a host that leaves it free; on pbx-artmann the webphone owned :8080
  and a blind `curl --fail` fallback handed it the WHOLE plan - schema
  refresh 404, red switch; the unit now keeps waiting and names the
  foreign responder in the journal). A wedge, a foreign responder, or a
  never-activated listener set fails the unit at its 3-min bound instead
  of hanging forever (the pbx-artmann 43-min burn, nix-email#4;
  `stalwart-bind-e2e` pins both the bootstrap and the refusal).
- **Reload does NOT re-bind listeners on 0.16.22** (upstream #352, open
  since 2024): the vendored unit's `ExecStartPost` stalwart restart is the
  workaround; plan-changing deploys bounce the mail ports for seconds
  (tolerance question = C46).
- **0.16.22 ships broken default DNSBL rows**: 18 default
  SpamDnsblServer rows carry `bit_and` tag expressions the 0.16.22 parser
  rejects ("Invalid variable or constant"), failing EVERY reload validation
  and silently preventing provisioned config from activating. Fixed
  upstream in 0.16.23 (commit `87de8601`); the wrapper ALWAYS reconciles
  the DNSBL set (empty by default), destroying the broken rows at apply.
- **Reload validation resolves configured addresses through the system
  resolver**: a DNS-less VM (or a black-hole dnsmasq upstream) fails the
  SpamPyzor#singleton validation ("Invalid address: failed to lookup
  address information") and the apply aborts before listeners spawn. VM
  nodes provision `DnsResolver."@type" = "Cloudflare"` (same patch as the
  upstream 0.16 NixOS test) and dnsmasq forwards upstream to 10.0.2.3.
- **Misc 0.16 facts**: durations are integer milliseconds; account
  passwords are zxcvbn-enforced; `.invalid` hostnames are REJECTED
  ("Invalid hostname or IP address ... defaultHostname" - the demo renamed
  to `.test`); `hostname` becomes the provisioned Domain value (accounts
  synthesize `name@<hostname>`; keep them equal or addresses land outside
  the local namespace: auth 535, MAIL FROM 501); `--export`/`--import` are
  GONE (backup answer TBD); the web admin moved to `/admin` (downloadable
  Application bundle; the bare `/` root is 4xx); the fallback admin is a
  REQUIRED systemd credential (the provisioning CLI's only auth path);
  `stalwart-cli` >= 1.0.2 required (pin ships 1.0.12).
- **0.16 report features (upstream CHANGELOG-verified 2026-10-16; docs
  fetched 2026-10-17)**: DMARCbis - RFC 9989/9990/9991 - landed in 0.16.12
  (2026-07-06); 0.16.x natively imports inbound DMARC AND TLS aggregate
  reports; `inboundReportMaxSize` bounds them. RESOLVED 2026-10-17
  (stalw.art/docs/mta/reports + /analysis): 0.16 also RECEIVES AND PARSES
  inbound authentication-failure reports (DKIM/SPF/DMARC ARF) - governed by
  `inboundReportAddresses` / `inboundReportForwarding` /
  `holdMtaReportsFor`. C42 evidence base complete: parsedmarc's remaining
  unique value = file sinks + arbitrary-mailbox polling. RUNTIME-VERIFIED
  2026-10-26 on the pin (stalwart-e2e subtest 16b, transcript in the gate
  log): an RFC 5965 `message/feedback-report` with `Feedback-Type:
  auth-failure` sent to the configured report recipient is CONSUMED (never
  in the INBOX), while a report-LESS message to the SAME address IS
  delivered - so the detector is report-specific, not address-wide.
  Detection for ARF is MIME-typed, not filename-based (upstream
  `crates/smtp-report/src/arf/parse.rs` requires a
  `message/feedback-report` part carrying a recognised `Feedback-Type`;
  the aggregate detector instead keys on the attachment NAME - the
  asymmetry is why a single filename-shaped probe proves nothing about
  ARF). At default tracing verbosity 0.16 logs nothing per message, so
  the runtime evidence is the delivery outcome, not a journal event.
- **Contacts surface (CardDAV + JMAP contacts, probe-pinned on the
  deployed pin 2026-10-19/20; transcripts
  `docs/probes/2026-10-19-carddav-demo-vm/`)**: the HTTP listener serves
  full CardDAV (discovery chain, MKCOL books, conditional PUT, multiget,
  addressbook-query, sync-collection) and JMAP contacts
  (`urn:ietf:params:jmap:contacts` at `/jmap/`, trailing slash required;
  card ids server-assigned, UID preserved). Dialect notes that bit the
  CRM mirror: PUT onto an EXISTING card requires `If-Match`
  (unconditional -> 412); a PUT whose vCard UID differs from the stored
  card's -> 412 `no-uid-conflict` even with the correct etag; card
  ingestion is ASYNC (address-data renders partial, then normalized -
  KIND upper-cased, TEL leading `+` stripped - once the import settles,
  etag stable); sync-collection REQUIRES `<D:sync-level>1</D:sync-level>`
  in the body (silent-empty otherwise; the HTTP Depth header is ignored
  for that report); DAV result sets cap at `WebDav.maxResults` 2000.
- **AddressBook knobs (source-verified 2026-10-19, defaults healthy -
  document, do not expose)**: `AddressBook.maxVCardSize` 512 KiB (enforced
  on JMAP set + DAV address-data), `vCardVersion` V4, `maxAddressBooks`
  250, `maxContacts` unlimited. Exposure path if ever needed: registry
  `AddressBook` object via the provision pattern.
- **Spam x contacts: ZERO coupling** (checked 2026-10-19 for the CRM
  out-mirror): no contact/addressbook reference anywhere in spam-filter
  or SMTP delivery crates; the addressbook does not influence
  classification (consistent with the 10-18 "may land in Junk Mail"
  finding).
- **No webmail/frontend assets ship in the package** (nixpkgs
  `stalwart_0_16` 0.16.22 store path inspected 2026-10-20): only
  `bin/stalwart` + `bin/migrate_v0_16`; zero webmail references in the
  source tree. The webmail/admin UIs are separate runtime-fetched
  frontend bundles (the admin is the downloadable Application bundle at
  `/admin`) - the module's contacts story is API-surface only.
- **The 0.16 admin bundle is a SEPARATE package output, and its spelling
  changed** (re-verified 2026-10-26 against the pin): `stalwart_0_16`
  exposes `passthru.webui` = `webui-1.0.10` containing `webui.zip` (the
  admin Application bundle). The 0.15 alias `pkgs.stalwart` (0.15.5)
  exposes `passthru.webadmin` instead, containing `webadmin.zip`. The
  module's `webadmin.resource` default used to spell a bare
  `cfg.package.webadmin`. 2026-10-26 probe correction of the earlier
  "a 0.16 consumer with an http listener would hit it" claim: that
  consumer CANNOT - the whole webadmin block lives in the module's
  PRE-0.16 settings branch, so on 0.16 `settings.webadmin` does not
  exist at all (three-shape eval probes). The real landmine is the
  else-branch expression against a webui-only package (forced-branch
  repro: `stalwart_0_16.overrideAttrs (_: { version = "0.15.99"; })` +
  an http settings listener threw `attribute 'webadmin' missing`
  pre-fix, eval transcripts 2026-10-26). The vendored copy now carries
  the version-aware default (`? webui` -> webui.zip, else
  webadmin.zip; zero behavioral delta proven: 0.15 line identical, 0.16
  line dormant both sides); upstream #552103 (identical shape at head
  9b15e1f) has the fix drafted in
  `docs/drafts/552103-webui-resource-comment.md` - owner-review-gated
  (gh auth LIVE since 2026-10-30). User webmail remains a non-goal (C34):
  Bulwark on the consumer host is the JMAP-native client (version
  contract re-verified 2026-11-05: Bulwark needs Stalwart >= 0.16.6 and
  Stalwart 1.0 needs Bulwark >= 1.18.0, so a `stalwart_1` pin advance
  must ride a deployed Bulwark >= 1.18.0; nixpkgs shipped `stalwart_1`
  1.2.0 with NO module and bulwark 1.14.2 (eval at `c555305`,
  2026-12-03; at `23bf3288`, 2026-12-28: `stalwart_1` 1.2.4, still NO
  module, bulwark still 1.14.2), the open bump PR is #574920 (-> 1.19.1
  when recorded 2026-12-03, -> 1.26.1 on 2026-12-28; still OPEN), and the
  consumer stays ahead via a
  host overlay).

### Stalwart 0.15.5 era (historical facts; several are superseded above)

- nixpkgs `services.stalwart` ran **0.15.5**; `stalwart_0_16` existed but
  was module-incompatible - THIS FLAKE NOW VENDORS the 0.16 module (PR
  #552103) and runs `stalwart_0_16`; the bullets below describe the 0.15.5
  world unless marked otherwise.
- TLS cert key is `certificate.self-signed` (NO `.default` level) - verified
  against the binary and a live handshake. Without any cert, implicit-TLS
  listeners log "No TLS certificates available" and serve nothing.
- parsedmarc 11: connection settings MUST be in the `[imap]` ini section
  (missing host/user/password raises ConfigurationError); `[mailbox]` is
  behavior flags only. nixpkgs' typed `_secret` support exists only on
  `settings.imap.*`. There is NO SQLite sink; JSON/CSV files are the
  zero-dependency output. A `[postgresql]` sink exists but needs the
  `psycopg` extra (not in the nixpkgs package; psycopg 3.3.4 is available
  for an override).
- parsedmarc `_secret` values must be absolute path STRINGS
  (`password._secret = "/run/secrets/dmarc-imap-password";`) - the nixpkgs
  ini generator gates on `isString v._secret` and THROWS on path values
  ("unsupported type path"), and path literals are forbidden in flake source
  anyway (pure eval). Corrected 2026-09-15: an earlier phrasing here said
  "PATHS, not strings", which read as "path values" - it always meant
  "a path pointing at the secret file, given as a string".
- swaks marks SMTP error-response lines with `<**`, success with `<-`, AND
  (observed 2026-09-15, relay VM) a 550 RCPT refusal can arrive with the
  `<~*` marker (its timeout-receive variant) - assert the marker set you
  OBSERVED in the transcript, never the one you expected; tests need
  `--timeout 120` because RCPT policy checks (SPF/DNSBL) stall ~30 s per
  lookup in a DNS-less VM. Also (host-verified 2026-09-16, swaks
  20240103.0): `--attach <path>` attaches the path STRING as literal data
  with NO filename= header - reading a file requires the @-prefix
  (`--attach @/path/file.zip`), which also sets filename= from the
  basename. A silently-literal attach is why the native-ingestion subtest
  first ran empty: Stalwart's report detector matches '!' / '.xml' in the
  attachment NAME, and a nameless string part matches nothing - no error
  anywhere, the message is just consumed and dropped.
- Two "Configuration build error" journal lines at startup in the DNS-less
  VM are BENIGN (details only visible via `journalctl -o verbose`):
  `resolver.type: no nameservers found in config` (nixpkgs module default
  `resolver.type = "system"` + empty resolv.conf) and
  `spam-filter.pyzor.host` lookup failure. A host with a resolver hits
  neither.
- The self-signed cert (`certificate.self-signed`, generated by rcgen) is
  created ASYNCHRONOUSLY at first start and can take >80 s in the
  entropy-poor DNS-less VM - implicit-TLS checks must POLL, not single-shot
  (this is what made the pre-account E2E test flaky).
- Stalwart downloads ASN/Geo IP data from cdn.jsdelivr.net at first start -
  offline environments log "Resource error" lines (benign) and need egress.
- Hetzner Cloud port policy (VERIFIED against docs.hetzner.com/cloud/servers/faq,
  "Why can I not send any mails from my server?", 2026-09-14): ports 25 and
  465 are blocked BY DEFAULT on all cloud servers, enforced per account,
  both directions. Unblock via a limit request after 1 month + first paid
  invoice (case-by-case). Port 587 is never blocked. Consequence: the
  hybrid design is safe on outbound (relay via 587), but INBOUND MX on :25
  requires the unblock before go-live - the community guides claiming
  "Hetzner port 25 open by default" are outdated.
- Metrics (VERIFIED against v0.15.5 source): `metrics.prometheus.enable =
  true`, optional `metrics.prometheus.auth.username`/`auth.secret` (HTTP
  basic auth). Endpoint is `/metrics/prometheus` ON THE HTTP LISTENER - with
  the loopback default that means a reverse-proxy route or ssh tunnel for
  Prometheus; do not expose the whole admin port for it.
- Outbound relay (VERIFIED against v0.15.5 source, closes the old "do not
  guess" item): since 0.13 routing is expression-based. A smarthost is
  `[queue.route."<id>"]` with `type = "relay"`, `address`, `port`,
  `protocol = "smtp"`, `auth.username`, `auth.secret`, optional
  `tls.implicit`. Select it with `queue.strategy.route` (an expression;
  default routes local domains to `'local'`, everything else to `'mx'`).
  The nixpkgs module ASSERTS against the pre-0.13 `queue.*.next-hop`.
  LIVE SPIKE 2026-09-14 (local binary + Mailpit): (a) an IfBlock route
  needs INDEXED keys - `queue.strategy.route.1.if` / `.1.then` /
  `.2.else`; a bare `if`/`then`/`else` fails to parse, and `else` must
  sort AFTER `if` (else-before-if is a parse error); (b) the relay
  address is resolved via DNS A lookup - a bare IP literal fails with
  "record not found for MX", so use a resolvable hostname
  (e.g. `smtp.resend.com`); (c) Stalwart REFUSES to relay to loopback
  addresses ("host resolves loopback address") - a good SSRF guard, and
  the reason the VM E2E cannot exercise the smarthost path.
- Bootstrap admin (VERIFIED): `authentication.fallback-admin.user`/`.secret`
  work with an empty internal directory. This is how the E2E test gets an
  admin declaratively (the upstream reference config ships exactly this).
- Account provisioning API (VERIFIED against webadmin source + live VM):
  `POST /api/principal` (basic auth as admin) with `{"type": "individual",
  "name": ..., "emails": [...], "secrets": ["<sha512-crypt $6$ hash>"]}` -
  passwords are hashed CLIENT-side (pwhash sha512_crypt format).
  `{"type": "domain", "name": ...}` makes a domain local (returns
  `{"data": <id>}`). DKIM keygen via `POST /api/dkim`. GOTCHA: individuals
  need `"roles": ["user"]` - without it auth succeeds but submission is
  refused with 550 5.7.1 "not authorized to use this service" (the webadmin
  adds the role silently).
- Local-domain routing (VERIFIED in VM + source read, 2026-09-14): the
  default queue route is `is_local_domain('*', rcpt_domain) -> 'local'`,
  else MX. The directory NEGATIVELY caches `is_local_domain` misses for
  1 HOUR (`directory.<id>.cache.ttl.negative`, default 3600s, e.g.
  `directory."internal".cache.ttl.negative`;
  crates/directory/src/core/cache.rs - positive cache is 24h). Consequence:
  ANY SMTP traffic (even a MAIL FROM probe) touching a domain before it is
  provisioned poisons the cache and routes that domain's mail to the MX
  path - in the VM that means DNS timeouts, never local delivery. Provision
  domains before first traffic, or lower the negative TTL on dev/test hosts.
- DKIM signing (VERIFIED): keys live under `signature.<id>` with
  `algorithm` (`rsa-sha256`/`ed25519-sha256`), `private-key` (inline PEM,
  supports `%{file:...}%` macros), `domain`, `selector`. `auth.dkim.sign`
  is an expression defaulting to sign local-domain mail with ids
  `['rsa-' + sender_domain, 'ed25519-' + sender_domain]` - exactly the ids
  the webadmin generates via `POST /api/dkim`.
- TLS/ACME (VERIFIED key names): manual certs are `certificate.<id>.cert`
  - `certificate.<id>.private-key`; built-in ACME is `acme.<id>.directory`,
    `.contact`, `.challenge`, `.renew-before` (default 30d), DNS-challenge
    extras `.origin`, `.polling-interval`, `.propagation-timeout`.
- nixpkgs module secret injection: `services.stalwart.credentials` (attrsOf
  path) becomes systemd LoadCredential files, referenced in settings as
  `%{file:/run/credentials/stalwart.service/<key>%}` - the sops-compatible
  way to feed the relay and admin secrets.
- Inbound auth defaults need NO config: SPF/DMARC/iprev verification only
  runs on port 25 (`local_port == 25` conditions), disabled on submission
  ports; DKIM verify is `relaxed` everywhere.
- Stalwart's system resolver reads ONLY /etc/resolv.conf - it IGNORES
  /etc/hosts (observed 2026-09-15, relay VM: dnsmasq on 127.0.0.1 bridging
  /etc/hosts made `relay` resolvable; the NixOS test driver's /etc/hosts
  injection alone did not). Same mechanism any VM test needs for hostname
  relay targets.
- Stalwart's OWN resolver is NOT the system resolver by default (VERIFIED
  2026-11-02, deliverability-e2e take-4 transcript): inbound sender-auth
  (SPF/iprev) post-DATA lookups ignored the node's local dnsmasq
  (`/etc/resolv.conf` pointed at it) and went to an external resolver the
  driver network black-holes - EHLO/MAIL/RCPT/DATA-354 all 0.0 s, post-DATA
  reply > 25 s, inbound canary dead at socket timeout. Pointing stalwart at
  a local resolver is the `DnsResolver` provision singleton in the 0.16
  object dialect, discovered through the Lua typecheck ladder (`unknown key
  resolver` -> `expected object DnsCustomResolver` -> `unknown key @type` on
  the array element -> accepted): `DnsResolver."@type" = "Custom";
  DnsResolver.servers = [{address = "127.0.0.1";}]` - array elements carry
  NO `@type`. Contrast the DNS-less-VM `Cloudflare` singleton (module
  verdict above): same singleton id, different `@type` payload.
- The nixpkgs parsedmarc unit runs as a DynamicUser and prepares NO writable
  state; parsedmarc 11.0.1 os.makedirs()es its output directory on first
  write, which fails on root-owned /var/lib without `StateDirectory`
  (verified 2026-09-15 against parsedmarc.nix + parsedmarc/**init**.py:3478;
  the wrapper now sets StateDirectory).
- `mkDefault` lists on `networking.firewall.allowedTCPPorts` are silently
  dropped (ROOT-CAUSED 2026-09-15, closing the 2026-09-14 symptom-only
  entry): `lib/modules.nix filterOverrides'` keeps only numerically-lowest
  priority definitions - lists concat WITHIN a tier, never across - and base
  nixpkgs ships unconditional `[]` defs at priority 100 on that option from
  modules whose services are DISABLED: podman `network-socket.nix:95`
  (`lib.optional (enable && openFirewall) port`) and `udp-over-tcp.nix:276`
  (`getFirewallPorts`). Verified via
  `options.<name>.definitionsWithLocations` (the debugging tool for any
  "where did my definition go" mystery) plus a priority bisect (100
  survives, 101 drops). The `lib.optional`-instead-of-`mkIf` shape is the
  upstream anti-pattern: `mkIf false` contributes NO definition, an
  evaluated `[]` still wins its priority tier. `services.openssh.ports` has
  no such base def, which is why mkDefault works fine there.
- Dovecot 2.4 (this nixpkgs pin) ASSERTS on explicit
  `dovecot_config_version`/`dovecot_storage_version` - and nixpkgs'
  parsedmarc `provision.localMail` enables dovecot2 WITHOUT them (also
  still uses the renamed `services.dovecot2.protocols`, warning-only).
  Any localMail consumer must pin both versions itself
  (`tests/parsedmarc-e2e.nix` does; found 2026-09-15). Same migration also
  renamed the UNIT: `systemd.services.dovecot` (was `dovecot2.service`) -
  `wait_for_unit "dovecot2.service"` fails with "inactive, no pending jobs"
  even though dovecot is running (observed in parsedmarc-e2e, 2026-09-15).
  SUPERSEDED SURFACE 2026-10-28 (fe132422, PR #566282): localMail no
  longer wires dovecot AT ALL (postfix + a `[maildir]` watch only), so
  this trap now bites only test-owned dovecot stacks - the e2e's `tls`
  node pins both versions for exactly that reason; historical evidence
  below stays.
- Per-account storage QUOTA (VERIFIED in VM, 2026-09-15; 0.16.22 delta
  2026-10-17): the `quota` principal field is an integer byte count on
  any individual. An over-quota message is ACCEPTED at SMTP but never
  delivered - there is no 5xx rejection at SMTP time (0.16.22 exact
  acceptance line: `250 2.0.0 Message queued with id <id>`). Assert
  delivery-absence (IMAP), not SMTP refusal. JOURNAL GOTCHA (0.15,
  VM-observed 2026-09-15): the reason string "Mailbox over quota." was
  never logged at default verbosity - the retry's journal signature was
  `Message rescheduled for delivery`. 0.16.22 SUPERSEDES both facts: the
  journal is SILENT on over-quota mail (no quota/retry/reschedule/4xx
  line, the queue id is never re-mentioned, 200 s observation across
  three debug-driver boots, 2026-10-17) - do not grep for EITHER string
  on 0.16; assert journal silence instead (the e2e does).
- CATCH-ALL vs unknown-recipient rejection is a TEST-ORDERING trap
  (observed 2026-09-15): a principal with the literal `"@<domain>"` address
  (AddressMapping retries the lookup with `@<domain>`) makes EVERY local
  part deliverable - `RCPT TO:<nobody@example.test>` then answers
  `250 2.1.5 OK` and any "unknown recipient rejected 5xx" assertion fails.
  Create the catch-all principal AFTER the rejection probe (the E2E does).
- Spam filter DEFAULTS (GTUBE, VM 2026-09-15): the built-in rule filter
  scans authenticated submission on 587 too, adds `X-Spam-Status` (GTUBE
  in the BODY triggers; subject-only text does not match the rule).
  CORRECTED 2026-09-22 (do not trust the old absolute): "no server-side
  auto-filing into Junk" no longer holds universally - on the demo VM
  (live slirp DNS, same 0.15.5 + spam-filter-2.0.5 resource) an
  unauthenticated external no-SPF message WAS auto-filed to Junk Mail
  (`X-Spam-Status: Yes`, score 13.50), while GTUBE-tagged submission
  stayed in INBOX in the DNS-less E2E on the same pin (re-run green
  2026-09-22). Filing fires under a condition these two experiments do
  not isolate - the exact threshold/mechanism is UNVERIFIED; assert
  neither behavior as universal. Journal noise to expect: "Spam
  classifier model not found" (the statistical classifier has no trained
  model; the rule engine works without it). IMAP LOGIN resolves by
  principal NAME, not by the principal's email addresses: a principal
  named `catchall` with email `catchall@example.test` cannot log in as
  the email address, only as `catchall` (accounts whose name IS their
  address never trip this).
- NIXPKGS BUG (workaround shipped 2026-09-15; filed upstream as
  NixOS/nixpkgs#563651): with
  `provision.elasticsearch = false`, the parsedmarc module's settings
  submodule still MATERIALIZES `elasticsearch.cert_path` (types.path,
  defaults to the CA bundle) and `.ssl` (types.bool, defaults false).
  Both survive the module's null/[]/{} config filter, so the rendered ini
  carries `[elasticsearch]` with no `hosts` - and parsedmarc 11 raises
  "hosts setting missing from the elasticsearch config section"
  (ConfigurationError, exit 255) at start. Neither key can be nulled
  through its option type, so `modules/dmarc-monitor.nix` strips the
  section from the RENDERED ini via a guarded `ExecStartPre` (only while
  ES is off); `tests/dmarc-eval.nix` asserts the workaround stays wired.
  Upstream-able: the module should not emit the section when ES is not
  provisioned. Re-checked against nixpkgs MASTER 2026-09-15: still present
  (`elasticsearch.ssl`/`.cert_path` defaults pass the same
  `lib.filterAttrsRecursive` null/[]/{} filter), so the issue is still live
  upstream, not stale. **PORTED 2026-10-28 at the fe132422 pin advance**
  (PR #566282 in-pin): the option is now `provision.opensearch`
  (`mkRemovedOptionModule` on the elasticsearch name) and the host-less
  section materializes as `[opensearch]` - same guarded strip, renamed
  script, asserted by `tests/dmarc-eval.nix` (green) and the
  parsedmarc-e2e ini assertion.
- NIXPKGS BUG (workaround shipped 2026-09-15; filed upstream as
  NixOS/nixpkgs#563652): on this rev the NixOS
  python scope resolves imapclient 3.1.0 for parsedmarc, and 3.1.0 is
  incompatible with python 3.14 (the VM's interpreter): its
  `IMAP4WithTimeout.open()` assigns `self.file`, a read-only property
  since 3.14 - parsedmarc dies at the first IMAP connect with
  AttributeError (exit 255) before any polling happens. The SAME rev
  ships parsedmarc 11.0.1 on python 3.13, where 3.1.0 still works, so
  the wrapper pins the unit's ExecStart to the python3.13 build (same
  version, same CLI, same ini contract). `dmarc-eval` asserts the pin.
  Revert when nixpkgs ships an imapclient compatible with 3.14's
  imaplib. Upstream status 2026-09-15: imapclient 4.0.1 (the version on
  nixpkgs master) DROPPED the `imap4.py` `open()` override entirely, so
  the common connect path is fixed - but `imapclient.py` `starttls()`
  still assigns `self._imap.file`, so 4.x on python 3.14 still breaks the
  STARTTLS-upgrade path (`lib/python3.14/imaplib.py:337` is the read-only
  property). Cite both halves when filing. **PIN REVERTED 2026-10-28**:
  the fe132422 pin ships imapclient 4.1.0 (`nix eval` 2026-10-28) and
  parsedmarc 11.0.2 on the DEFAULT py3.14 scope, so the wrapper dropped
  the py3.13 `parsedmarcPackage` pin and the `ExecStart = mkForce`
  override; `tests/dmarc-eval.nix` now asserts the module's own
  `python3.14-parsedmarc` ExecStart.
- mailsuite (parsedmarc's IMAP layer) AUTO-ACTIVATES STARTTLS whenever the
  server advertises the capability (mailsuite/imap.py:284: `if not ssl and
  b"STARTTLS" in self.capabilities()`). A dovecot that advertises STARTTLS
  without usable certificate material therefore breaks plaintext-IMAP
  consumers with `SSL: WRONG_VERSION_NUMBER` at connect - the VM's
  localMail dovecot needed `ssl = "no"` (plaintext fixture, no cert
  material; production rua mailboxes use real TLS). Found while bringing
  `tests/parsedmarc-e2e.nix` green, 2026-09-15.
- The upstream sample DMARC report (estadocuenta1...2940.xml.zip) parses
  with org_name "XYZ Corporation" even though the FILENAME says
  infonacot.gob.mx - parsedmarc reads the XML body, so assertions must use
  the body's metadata. (This bit nobody once, exactly once - 2026-09-15.)
- IMAP/IMAPS LOGIN resolves by principal NAME (VM-verified 2026-09-15 via
  curl-imaps probe): a principal named `catchall` with email
  `catchall@example.test` CANNOT log in as the email address, only as
  `catchall`. Accounts created by the webadmin never trip this because
  their name IS their address - a scripting/API-created account with a
  non-address name must be probed by name.
- CAPABILITY AUDIT vs 0.15.5 (2026-09-15; method: grep of the v0.15.5 git
  tag source tarball + vendor compare page + v0.16.0 release notes - a
  source-tag audit, NOT live-binary proof; presence claims below still need
  runtime confirmation before wiring): automated DKIM rotation and automated
  DNS management are **0.16.0 features** (not on this pin - the manual
  `POST /api/dkim` recipe and Terraform-as-DNS-truth stand); native
  DMARC/TLS-RPT/ARF ingestion IS on 0.15.5 (`smtp/src/reporting/`, report
  store family, CLI/management readout) and is kept as a free complement to
  parsedmarc, not a replacement; OIDC, TOTP, encryption-at-rest, autoconfig,
  POP3, JMAP-WS, MTA-STS/DANE, Zenoh clustering are present in the 0.15.5
  source; PROXY protocol is NOT (0.16+). Verdicts live in
  `docs/planning/archived/2026-09-15_19-23_nix-email-pareto-master-plan.md` §10.
- SIEVE/JUNK-FILING architecture in 0.15.5 (source-verified 2026-09-15
  against the pinned store source, while implementing wrapper-owned Junk
  filing - it is NOT implementable via settings):
  - Settings keys exist (`sieve.trusted.scripts.<id>.contents`,
    `sieve.untrusted.scripts.<id>.contents`; crates/common/src/config/
    scripts.rs `Scripting::parse`) - but the TRUSTED runtime is built with
    `.without_capabilities([FileInto, Mailbox, ...])` (same file), so a
    settings script can NEVER file a message anywhere.
  - Delivery-time sieve runs ONLY the recipient account's ACTIVE script
    fetched from the STORE (crates/email/src/message/delivery.rs:
    `sieve_script_get_active(account_id)`; `None` -> plain INBOX ingest -
    which is why GTUBE mail lands in INBOX).
  - Settings-defined UNTRUSTED scripts are include-libraries for user
    scripts (crates/email/src/sieve/ingest.rs:187), not entry points.
  - `X-Spam-Status` is added at ingest from the SMTP-session spam verdict
    (crates/email/src/message/ingest.rs:319).
  - Q6 RESIDUE RESOLVED (2026-10-05, source-verified against upstream ref
    v0.15.5): the "auto-move-to-Junk" has NO setting name - it is
    HARD-CODED in crates/email/src/message/ingest.rs:344 (`if is_spam &&
    params.mailbox_ids == [INBOX_ID] { params.mailbox_ids[0] = JUNK_ID;
    params.keywords.push(Keyword::Junk); }`), inside the
    `self.core.spam.enabled` block of the Smtp ingest arm; classification
    itself only runs for UNAUTHENTICATED sessions (crates/smtp/src/inbound/
    spam.rs: `if !self.is_authenticated()`). The only knobs are
    `spam-filter.enable`, the score thresholds
    (`spam-filter.score.spam`/`.reject`/`.discard`), and the
    card-is-ham/trusted-reply overrides. Upstream CHANGELOG 0.5.0 (2023):
    "Messages marked as spam by the spam filter can now be automatically
    moved to the account's Junk Mail folder" - the behavior ships
    unconditionally, no key ever existed (which is why the 2026-09-23
    binary-strings sweep found none). Consequence for Q6: a wrapper
    `junkFiling` option CANNOT exist as a Stalwart setting; the (c)
    tag-only posture stands.
  - No OSS management-API endpoint sets an account's active sieve script
    (JMAP per-account, or the enterprise webadmin) - the OSS CLI has no
    sieve subcommand either.
    Consequence: Junk filing on this pin is per-account (webmail-managed
    sieve or per-account JMAP automation), not declarable from the wrapper.
    Revisit if 0.16+ grows server-side filing.
- Stalwart's TOML parser (BINARY-VERIFIED 2026-09-16, pinned 0.15.5, a/b
  probe with the local binary) REJECTS a fully-quoted dotted table header:
  `["report.analysis"]` fails with "Invalid configuration file: Unexpected
  end of line" at exactly the header's line. Bare-dotted (`[report.
  analysis]`) and mixed (`[signature."rsa-example.test"]`) headers parse
  fine. Consequence for settings style: nest via real attr structure
  (`settings.report.analysis = {...}`), never a dotted-string attr key
  holding a table (`settings."report.analysis" = {...}` renders the broken
  quoted header; scalar dotted-string keys like `"server.hostname"` are
  fine).
- nixpkgs mailpit module freeform keys (BINARY-VERIFIED 2026-09-16, mailpit
  1.31.0 usage dump + startup probes): `services.mailpit.instances.<id>`
  freeform attrs go through `lib.cli.toCommandLineGNU` VERBATIM - there is
  no camelCase/underscore mangling, so flag names must be written as
  DASHED, QUOTED attr keys (`"smtp-auth-file" = "/etc/...";`). A camelCase
  key (`smtpAuthFile`) renders the literal `--smtpAuthFile`, an unknown
  flag, and mailpit exits 1 at start. Also: with a PLAIN `user:pass` auth
  file and no TLS on the SMTP listener, mailpit REFUSES TO START
  ("authentication requires STARTTLS or TLS encryption") unless
  `"smtp-auth-allow-insecure" = true;` is set - the flag pair for
  plaintext test hops.
- Import-and-eval inside `{pkgs}` tests (bit dependabot PR #1's CI
  2026-09-16): `import "${pkgs.path}/nixos"` accepts ONLY
  `{configuration, system, specialArgs}` on the pinned nixpkgs - a
  `modules` argument throws "function called with unexpected argument".
  Use `import "${pkgs.path}/nixos/lib/eval-config.nix" { system = ...;
  modules = [...]; }` (what `lib.nixosSystem` bottoms out in; the green
  dmarc-eval pattern).
- INCOMING vs QUEUED report endpoints (SOURCE-VERIFIED 2026-09-16 against
  v0.15.5 + its bundled openapi.yml, closing the "store stays empty"
  mystery): native ingestion writes to the report value store
  (`ValueClass::Report(ReportClass::Dmarc)`, gated on
  `report.analysis.store`, default "30d" - the write happens with NO
  explicit setting) and the readout is `GET /api/reports/dmarc`
  (management/report.rs, `IncomingReportList`). `GET /api/queue/reports`
  is a DIFFERENT thing entirely: the OUTBOUND report queue
  (management/queue.rs, `OutgoingReportList` - reports Stalwart itself
  will send), permanently `total:0` on a host that schedules no outgoing
  reports. Both return the same `{"data":{"items":[...],"total":N}}`
  shape, so polling the wrong one looks like a write-side bug but is not.
  EXTRA shape trap: `/api/reports/dmarc` list items are `"<id>_<expires>"`
  STRINGS (not objects) - the detail URL is `/api/reports/dmarc/<item>`
  verbatim. (The 0.15.5 CLI `report list` command itself GETs
  `/api/queue/reports` - do not copy it as an incoming-reports recipe.)
- DKIM API keygen needs an explicit reload, and the reload can SILENTLY
  NO-OP (SOURCE-VERIFIED 2026-09-16 against v0.15.5 + VM transcript):
  `POST /api/dkim` writes `signature.<id>.*` via `config.set(...)`, which
  is store-only - no broadcast, no core rebuild (manager/config.rs) - and
  the SMTP signing path resolves signers from the startup-built
  `signatures` map (core.rs `resolve_signature`), so submissions keep
  logging "DKIM signer not found" until `GET /api/reload` swaps in a
  rebuilt core. Second trap on top: the reload handler only matches
  `Method::GET` for the plain reload, and `reload()` returns WITHOUT a
  new core while ANY config error exists (manager/reload.rs
  `if !config.errors.is_empty() { return }` before new_core) - the
  response is still HTTP 200 with an `errors` dict. In the DNS-less test
  VM the default pyzor host lookup (`spam-filter.pyzor.host` ->
  public.pyzor.org) fails at build time and pins EVERY full reload; the
  test disables `spam-filter.pyzor.enable` so reloads actually apply.
  Operational read for live hosts: if a settings reload "did nothing",
  check the response body's `errors` first.

- Monitoring/observability config keys (SOURCE-VERIFIED 2026-09-22 against
  the pinned v0.15.5 tarball, store-path grep - do not re-derive):
  (a) METRICS: `metrics.prometheus.enable` (default false; telemetry.rs:626)
  with optional `metrics.prometheus.auth.username`/`auth.secret`; endpoint
  `/metrics/prometheus` on the HTTP listener; series names are trc-driven
  (prometheus.rs renders Collector counters/gauges/histograms). (b)
  TELEMETRY: `tracing.level.<event>` per-event levels (telemetry.rs:167)
  and `tracing.history.enable` + `tracing.history.store` (telemetry.rs:529)
  for store-backed event history. (c) RATE LIMITS:
  `queue.limiter.inbound.<id>` / `queue.limiter.outbound.<id>`
  (queue.rs:563,612) with sub-keys `enable` (default true), `key` (one or
  more of rcpt, rcpt_domain, sender, sender_domain, remote_ip, auth_as,
  helo_domain, listener, local_ip - throttle.rs:87), optional `match`
  expression, and REQUIRED `rate` ("requests/period" Rate; throttle.rs:80).
  (d) SPAM-FILTER DNSBL: `spam-filter.dnsbl.server.<id>.{enable,scope,...}`
  - `spam-filter.dnsbl.max-check.{ip,domain,email,url}`
    (spamfilter.rs:268-304) - this is CONTENT-analysis DNSBL inside the spam
    filter, NOT a connection-level client-IP blocklist (no such static key in
    0.15.5). (e) AUTO-EXPUNGE: `email.auto-expunge` (default 30d) and
    `email-submission.auto-expunge` (default 3d) purge destroyed/expired JMAP
    emails (jmap/settings.rs:282-286) - already active by default; there is
    NO per-mailbox (Junk-only) expunge knob. (f) AUDIT: NO audit-log config
    surface exists in 0.15.5 (zero `audit` strings in the crates) - the audit
    trail is `tracing.level.*` verbosity + journald/history-store retention.
    (g) AUTOCONFIG: the HTTP crate serves Thunderbird autoconfig XML
    (`crates/http/src/autoconfig/mod.rs`, routes in request.rs:321-331/475
    incl. `.well-known` + `config-v1.1.xml`) on the existing HTTP listener -
    no server wiring needed; client discovery is DNS-side (autoconfig./SRV).
    (h) TLS-RPT CONSUMPTION: parsedmarc 11.0.1 (the nixpkgs pin this flake
    ships) parses RFC 8460 reports - `parse_smtp_tls_report_json`
    (`parsedmarc/__init__.py:737` in the built package) - and the shared
    mailbox poll routes them (`report_type == "smtp_tls"`,
    `__init__.py:2124`), writing `smtp_tls.json/csv` next to the aggregate
    output. TLS-RPT rides the SAME rua mailbox as DMARC: point the
    `_smtp._tls` TXT `rua` mailto at the same mailbox - no new polling exists
    or is needed.
    (i) RATE LIMITING (2026-09-22, pinned source): v0.15.5 SHIPS two
    conservative inbound limiters via `DEFAULT_SETTINGS` (boot.rs:85-94) -
    `queue.limiter.inbound.ip`: key `remote_ip`, rate `5/1s` (burst) and
    `queue.limiter.inbound.sender`: keys `[sender_domain, rcpt]`, rate
    `25/1h`. Limiter schema (throttle.rs:53-87, queue.rs:563-641):
    `queue.limiter.inbound.<id>.{enable,key,match,rate}`, `key` is a string
    OR list from exactly: rcpt, rcpt_domain, sender, sender_domain,
    `authenticated_as` (NOT "auth_as"), listener, mx, remote_ip, local_ip,
    helo_domain; `rate` = `<digits>/<digits><ms|s|m|h|d>`
    (utils/config/utils.rs:594-620) and "false"/"none"/"unlimited" silently
    DISABLE the limiter (zero-request rate filtered, throttle.rs:56-58).
    Multiple limiters stack: every matching one must allow. Enforcement is
    connection-gating (`session.is_allowed()`, inbound/spawn.rs:45), so a
    tripped limiter is a pre-SMTP hangup, not a 4xx code. The wrapper's
    `services.mail-server.rateLimits` is therefore OPT-IN (default OFF):
    enabling stacks a sustained-volume damper NEXT to the upstream pair.
    (j) DNSBL (2026-09-22, pinned source): v0.15.5 has NO master switch -
    `spam-filter.dnsbl.server.<id>` entries ARE the switch (none shipped by
    default). Per-server: `scope` REQUIRED, exactly one of
    ip|domain|email|url (spamfilter.rs:268-320 + Element parse 579-592;
    header/body/any are unreachable in check_dnsbl, dnsbl.rs:37-45),
    `zone`/`tag` are IfBlocks that accept a single value, which MUST be a
    QUOTED expression constant (`zone = "'zen.spamhaus.org'"`) - unquoted
    strings die in the tokenizer with "Invalid variable or constant"
    (tokenizer.rs:342); `enable` per server defaults true (spamfilter.rs:297).
    Lookups happen in CONTENT ANALYSIS only (matches add spam tags; nothing
    is rejected at connection time, dnsbl.rs:19-57) and need working resolver
    DNS - hence the wrapper's `spamFilter.dnsbl.servers` defaults to `{}`.
    Caps: `spam-filter.dnsbl.max-check.{ip,domain,email,url}` (default "50"
    parsed, spamfilter.rs:276-286). RUNTIME-EVIDENCE PATH DECIDED 2026-09-22:
    documented eval-only (same doctrine as pyzor) - the wrapper's risk
    surface is the emitted config shape (quoted constants, scope enum),
    which `module-import-eval` already asserts; runtime lookup behavior is
    upstream's code against external zones, and the E2E VM is deliberately
    DNS-less (~60 s resolver-stall doctrine). First live-host run under D1
    provides the runtime evidence for free. (k) Demo-VM hostfwd "connects but never
    answers" (root-caused 2026-09-22, live-VM transcripts): the wrapper's
    firewall list opened only the four mail ports - a NON-loopback `httpBind`
    ("0.0.0.0:8080") was silently dropped by the guest firewall, so
    hostfwd/proxy connections opened (the proxy side had already accepted
    host-side) and then starved: in-guest loopback answered in 1.5 ms while
    host->18080 hung forever and SMTP ports flowed. Fix: the module opens
    the httpBind port exactly when the bind is non-loopback (the
    the raw-exposure warning already covers the tradeoff). Lesson:
    "connects, never answers" behind a port-forward is a FIREWALL
    signature, not a transport bug.
    (l) systemd unit scripts do NOT inherit
    `environment.systemPackages` (demo provisioning transcript 2026-09-22):
    the oneshot's bare `curl` was "command not found" 120x, the `|| true` guards
    masked it, and the unit exited SUCCESS having provisioned NOTHING. Fix:
    absolute store paths + `--max-time` in unit scripts, and fail loudly
    when a readiness gate exhausts. (m) A tripped inbound limiter is a
    pre-SMTP hangup, observed live 2026-09-22 on the default 5/1s
    per-remote_ip limiter (demo-VM flood: 12 rapid connections -> exactly 5
    SMTP banners + 7 empty/pre-banner hangups; matches (i)'s source cite).
    Assert hangups, never 4xx codes, when probing limiters. (n) Demo
    spam-filter behavior (transcripts 2026-09-22): unauthenticated external
    mail (no-SPF sender via slirp) files to Junk Mail (`X-Spam-Status: Yes`,
    score 13.50); authenticated :587 submission delivers to INBOX
    (`X-Spam-Status: No`). The spam-filter resource's ASN/GeoIP CSV
    downloads (cdn.jsdelivr.net, `[asn.urls]` in spam-filter-2.0.5) fail in
    the slirp NAT -> `Resource error` x3 + `Spam classifier model not
    found` at boot; non-fatal (lookups just miss).
- Management API `POST /api/reload` returns `{"data": <Config>}` and the
  serialized Config ALWAYS carries an `errors` array (only `keys` is
  skipped); the core swap is SKIPPED when errors is non-empty
  (source-verified v0.15.5: `http/src/management/reload.rs`,
  `utils/src/config/mod.rs`, `common/src/manager/reload.rs`). The e2e
  reload subtest asserts `.data.errors | length == 0` as a precondition -
  any config error silently no-ops a reload (the pyzor-disable note in the
  e2e is the same trap).

## Non-goals

Re-confirmed 2026-10-31 against the 0.16.26 wrapper (E15 pass): every entry
below still stands, nothing overtaken by events - the listener contract is
25/465/587/993 (POP3 provable absent, `modules/mail-server.nix` listener
set), the relay stays the opt-in smarthost path, and no search-stack or
archiving dependency has entered the tree.

Piler (archiving - maildir snapshots + paperless cover personal use),
Mailcow/Mailu (Docker-first and heavy: container-per-service stacks, judged
from their own published compose layouts at the 2026-09-14 assessment and
not re-measured since - a lifetime-footprint benchmark is deliberately not
made here), Elasticsearch for parsedmarc (a search
stack to read 16 domains' DMARC mail), a wrapper around
`services.mailpit.instances` (single option, nothing to layer), direct-to-MX
outbound (fresh-IP reputation; the Resend relay is the design). POP3 is
deliberately NOT in the wrapper's listener contract (25/465/587/993 only) -
a consumer can add it via `services.stalwart.settings` if a legacy client
ever needs it. Offloading
Stalwart's internal full-text search to Meilisearch or friends: same
doctrine as the Elasticsearch rejection (the built-in Community FTS already
serves a single-user deployment).

## External upstream issues

Diagnosed here, filed upstream, watched on every nixpkgs bump (retirement
conditions in the module comments and the Pin-advance runbook):

- [NixOS/nixpkgs#563651](https://github.com/NixOS/nixpkgs/issues/563651) -
  parsedmarc module materializes a host-less `[elasticsearch]` ini section
  with `provision.elasticsearch = false` (parsedmarc 11 exits 255). Wrapper
  workaround: guarded `ExecStartPre` strip. UPSTREAM REWORK MERGED
  2026-10-13 (nixpkgs PR #566282): master dropped `provision.elasticsearch`
  (`mkRemovedOptionModule` - the filed repro no longer evals) in favor of
  `provision.opensearch` (default TRUE), but the bug SHAPE PERSISTS: with
  `provision.opensearch = false` the module still materializes a host-less
  `[opensearch]` section (unconditional `ssl`/`cert_path` defaults survive
  the null filter) and parsedmarc still exits 255 ("hosts setting missing
  from the opensearch config section", cli.py re-verified on parsedmarc
  master 2026-10-19). Issue still OPEN, zero maintainer response; the
  wrapper port landed 2026-10-28 at the fe132422 pin (guard + tests on
  the `[opensearch]` shape; see the `NIXPKGS BUG` ledger entry).
- [NixOS/nixpkgs#563652](https://github.com/NixOS/nixpkgs/issues/563652) -
  imapclient `starttls()` assigns the read-only `imaplib.IMAP4.file` on
  python 3.14. Wrapper workaround: unit pinned to the py3.13 build. UPSTREAM
  FIX LANDED: [mjs/imapclient#663](https://github.com/mjs/imapclient/pull/663)
  MERGED 2026-09-18 and released in imapclient 4.1.0 (maintainer comment on
  the nixpkgs issue; no further movement - the 2026-10-01 touch was only a
  title rename); the 2026-10-28 fe132422 pin ships 4.1.0 (`nix eval`),
  so the py3.13 pin is RETIRED (workaround reverted 2026-10-28; the
  module's own py3.14 ExecStart is back). [mjs/imapclient#662](https://github.com/mjs/imapclient/issues/662)
  (the upstream crash report) is CLOSED as fixed.
- [NixOS/nixpkgs#563777](https://github.com/NixOS/nixpkgs/issues/563777) -
  parsedmarc module ships no systemd `Restart` policy: the poller exits 255
  on a transient boot race (observed in the TLS IMAPS VM variant) and stays
  failed. Fixture adds `Restart = on-failure` to stay deterministic; filed
  2026-09-16 asking for `Restart = lib.mkDefault "on-failure"`. Re-checked
  2026-10-19: still OPEN, zero comments, and the reworked master module
  still contains no `Restart` (grep-verified).
- [mjs/imapclient#662](https://github.com/mjs/imapclient/issues/662) -
  the upstream crash report for the py3.14 `starttls()` bug (same root
  cause as nixpkgs#563652). CLOSED as fixed via the #663 merge (see the
  nixpkgs#563652 entry above for the retirement condition).
- [seanthegeek/mailsuite#65](https://github.com/seanthegeek/mailsuite/issues/65) -
  mailsuite auto-STARTTLS cannot be opted out of: `ssl=False` still
  upgrades when the server advertises STARTTLS (same trap as
  parsedmarc#534). Filed 2026-10-05 after the verify-before-filing gates
  (master `imap.py` byte-identical at the quoted lines, no duplicate
  issue). RESOLVED UPSTREAM 2026-10-27 without our involvement: CLOSED
  COMPLETED, fixed by their PR #67 `feat/imap-starttls-opt-out` (a
  `starttls` opt-out on IMAPClient/IMAPConnection and `send_email`;
  releases 2.3.3/2.3.4) - the planned nudge is moot; residual = verify
  their `starttls` opt-out satisfies parsedmarc at the next
  mailsuite-advancing bump. Wrapper impact today: none - the parsedmarc
  e2e runs TLS IMAPS with DEFAULT verification.

## License

[MIT](LICENSE) (c) 2026 Lars Artmann.

## Security

Threat model and hardening posture: [docs/THREAT_MODEL.md](docs/THREAT_MODEL.md).
Vulnerability reporting and supported versions: [SECURITY.md](SECURITY.md).

## Contributing

[CONTRIBUTING.md](CONTRIBUTING.md) owns the verified-facts ledger rules,
the wrapper-change rules, the gate, and the release procedure. Change
history: [CHANGELOG.md](CHANGELOG.md); open work: [TODO_LIST.md](TODO_LIST.md);
feature status: [FEATURES.md](FEATURES.md).
