#!/usr/bin/env python3
"""Export nix-email's EventCatalog source tree (services + ADRs).

Contract (hub: eventcatalog-hub build.sh + merge.py, verified 2026-10-24):
- Invoked as `python3 scripts/export-catalog.py -o <tree>` from the clone
  root. NEVER as `./scripts/...` - CI clone dirs are NOEXEC, only the
  interpreter (from PATH) executes.
- Emits ONLY services/<id>/index.mdx, adrs/<id>/index.mdx, and
  users/lars.mdx (the owner reference must resolve inside the tree:
  the hub's per-source governance lint checks each source IN
  ISOLATION - refs/owner-exists - so every source that names an owner
  ships its own user resource; identical copies union first-wins). No
  catalog.index.json (manifest-free sources render "-" in error
  insights; zero schemaVersion risk), no bootstrap files (hub owns
  them), no badges (deployment chips union in from the SystemNix
  inventory tree at merge time - merge.py unions by badge content,
  first source's body wins).
- Service `version` is LOCKSTEP with the hub's render-inventory.py
  (hardcoded 1.0.0): a mismatch forks the id's version set in the union.
- Deterministic: fixed data, fixed order, no timestamps - byte-stable
  across runs (the hub retries export jobs and diffs trees).
- Stdlib only (same contract as merge.py / render-inventory.py); the
  hub's python3 is a bare runner-PATH interpreter, no venv.

Usage:
  export-catalog.py -o <outdir>            # write tree (idempotent)
  export-catalog.py -o <outdir> --plain    # same tree; lint-tree parity
                                           # flag (no versioned outgoing
                                           # refs exist to strip)
  export-catalog.py --selftest             # golden test, no repo needed
"""

import argparse
import json
import re
import tempfile
from pathlib import Path

# LOCKSTEP with hub scripts/render-inventory.py ("version: 1.0.0").
RESOURCE_VERSION = "1.0.0"
OWNER = "lars"

SAFE_SCALAR_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9 ._/@()+-]*$")
DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")
ADR_STATUSES = ("proposed", "accepted", "rejected", "deprecated", "superseded")


def yaml_str(value):
    """Quote a frontmatter scalar only when YAML would misparse it.

    Same contract as hub render-inventory.py: bare unless needed; anything
    with a `: `, a leading special, or non-ASCII rides as a JSON string
    (a valid YAML double-quoted scalar).
    """
    text = str(value)
    if SAFE_SCALAR_RE.match(text) and ": " not in text and not text.endswith(":"):
        return text
    return json.dumps(text, ensure_ascii=False)


MAIL_SERVER_BODY = """
NixOS wrapper module (`services.mail-server`) around the vendored Stalwart
module (`modules/stalwart-module/`, from nixpkgs PR #552103). The wrapper
default is the vendored Stalwart **1.x** line since 2026-11-15 (server
1.2.2 on the 2026-12-03 train, nixpkgs pin `c555305`); the pin's own
`stalwart_0_16` (0.16.27) stays selectable, and a pre-1.0 store must run
`stalwart-migrate` before switching. Sections below that name 0.16
describe that line; the 1.x deltas live in the README ledger "Stalwart
1.x". The
wrapper owns NixOS wiring only - systemd credentials, firewall, provision
plan rendering - everything else passes through to Stalwart untouched
(thin-wrapper doctrine, see the ADRs below).

## Listeners (one RFC-compliant set)

| Port                                | Listener    | Notes                      |
| ----------------------------------- | ----------- | -------------------------- |
| 25                                  | smtp        | inbound MX, STARTTLS       |
| 587                                 | submission  | client auth + STARTTLS     |
| 465                                 | submissions | implicit TLS               |
| 993                                 | imaps       | implicit TLS               |
| httpBind (default `127.0.0.1:8080`) | http        | web admin / JMAP, proxy it |

## Option surface

`enable`, `hostname` (FQDN; on 0.16 it ALSO becomes the provisioned Domain
value, so account addresses synthesize as `name@<hostname>`), `httpBind`
(loopback default; never expose the admin listener raw - reverse-proxy
it; a non-8080 port bootstraps provisioning through the built-in 8080
endpoint and replaces it at apply), `publicUrl`, `admin`
(the 0.16 fallback admin is a REQUIRED systemd credential - the wrapper
refuses to eval without the secret), `stateVersion`, `relay` (outbound
smarthost), `metrics.enable` (`/metrics/prometheus` on the HTTP
listener), `certificate` (`self-signed | acme | manual` tier with
completeness assertions), `deliverabilityChecks` (continuous
deliverability probes: DNS MX/SPF/DMARC/DKIM, DNSBL, transport TLS,
cert expiry, round-trip canary; emission-only - exit code, report JSON,
Prometheus textfile; alert routing is consumer-side), and the opt-in
hardening options `rateLimits` and `spamFilter.dnsbl.servers`.

## Stalwart 0.16 doctrine

`services.stalwart.settings` is ONLY the config.json datastore descriptor;
domains, accounts, DKIM, routes and catch-all live in the datastore as
JMAP objects, provisioned declaratively via
`services.stalwart.provision.singletons/.objects` (consumer plans MERGE
into the wrapper's). Hardening defaults are OFF by design: the DNSBL plan
always carries an empty reconcile set destroying 0.16.22's 18
shipped-broken default rows at apply time.

The 0.15 to 0.16 store boundary is guarded (unit guard + migration script
preflight) - see the `store-boundary-guard` ADR. The full transcript-
pinned 0.16 dialect lives in the repo README's VERIFIED-FACTS LEDGER.

## Consumers

Consumed by SystemNix via hard-pinned release tags (currently v0.4.0; the
0.16 world lands at v0.5.0). Consumer layers (sops, ports, Gatus,
onFailure, backup-coordination) belong to the consumer wrapper, not here.

Source: [LarsArtmann/nix-email](https://github.com/LarsArtmann/nix-email)
README "Module: services.mail-server" and the VERIFIED-FACTS LEDGER own
the full detail.
"""

DMARC_MONITOR_BODY = """
NixOS wrapper module (`services.dmarc-monitor`) enabling nixpkgs
`services.parsedmarc` (vendored 11.3.0 on mailsuite 2.3.7, 2026-12-03;
the pin's own 11.0.4 line is retired here) with the heavy sinks OFF. The
unit owns `StateDirectory=parsedmarc` and, since 2026-12-03,
`CacheDirectory=parsedmarc` + `XDG_CACHE_HOME` so the IP-database
download is cached across restarts: parsedmarc polls
the `rua` mailboxes over IMAP and writes JSON+CSV reports to
`outputDirectory` (default `/var/lib/parsedmarc/reports`). Closes the
domains-repo findings that aggregate reports go nowhere today.

Options: `enable`, `outputDirectory`, `settings` (passthrough to the
parsedmarc ini).

## Keep-or-retire caveat (decision C42, status: proposed)

Stalwart 0.16 natively imports and ANALYZES inbound DMARC and TLS
aggregate reports (DMARCbis, 0.16.12+) plus authentication-failure
reports (ARF) - parsedmarc's parsing monopoly is gone. It still uniquely
owns file-sink outputs and arbitrary-mailbox IMAP polling. Retire-or-keep
is owner-gated decision C42; the module stands until that call (see the
`parsedmarc-keep-or-retire` ADR).

## Consumer wiring

The SystemNix consumer wrapper already exists (`nix-email.nix`: sops
secrets for the IMAP password, onFailure alert routing, the
integration-registry backup-freshness entry) and is eval-contract-tested;
enabling dmarc-monitor on a host is a consumer-config flip plus filling
the real secret, not new wiring. Deployment chips on this page come from
the SystemNix platform inventory.

Source: [LarsArtmann/nix-email](https://github.com/LarsArtmann/nix-email)
README "Module: services.dmarc-monitor" owns the full detail.
"""

SERVICES = [
    {
        "id": "mail-server",
        "name": "Mail Server (Stalwart 1.x / 0.16)",
        "summary": (
            "NixOS wrapper around Stalwart 1.x (default) and 0.16 (SMTP,"
            " IMAP, JMAP, CardDAV) - thin wrapper, declarative provision"
            " plans, guarded store boundaries"
        ),
        "body": MAIL_SERVER_BODY,
    },
    {
        "id": "dmarc-monitor",
        "name": "DMARC Monitor (parsedmarc)",
        "summary": (
            "NixOS wrapper around parsedmarc 11.3.0 - polls rua mailboxes"
            " over IMAP, writes JSON+CSV aggregate reports (keep-or-retire"
            " decision C42 pending)"
        ),
        "body": DMARC_MONITOR_BODY,
    },
]

ADR_THIN_WRAPPER = """
## Context

Every option a wrapper adds is an option that must be tested, documented,
and reconciled when the upstream module moves. The nixos-mailserver
history lesson: broad wrapper surfaces (backup, monitoring, client
config) rot fastest because they duplicate what the platform already
owns. nixos-mailserver ended up REMOVING its backup and monitoring
options for exactly this class of reason.

## Decision

The nix-email wrappers wrap ONLY what needs NixOS wiring: systemd
credentials, firewall, provision plan rendering, secret file plumbing.
Everything else passes through `services.stalwart.settings` /
`services.stalwart.provision` untouched. Consumer-side concerns (sops
templates, port registration, Gatus checks, onFailure alerting,
backup-coordination) belong to the consumer wrapper (SystemNix), not
here.

## Consequences

- Small, auditable wrapper option surface; upstream module churn rarely
  touches it.
- Consumers compose their own layers instead of waiting for wrapper
  options.
- The README VERIFIED-FACTS LEDGER carries the full 0.16 provision
  dialect so passthrough stays safe (several obvious keys are wrong).
"""

ADR_VENDOR_MODULE = """
## Context

The nixpkgs Stalwart module only supports 0.16 as PR #552103
("nixos/stalwart: update module for 0.16+"); the nixpkgs rev this flake
pins ships the 0.15-era module. Waiting for the PR to merge would block
the 0.16 move (security window past CVE-2026-81036, the new provision
object model) on upstream timing.

## Decision

Vendor the module into `modules/stalwart-module/` at rev 9b15e1f0
(0x57e11a/nixpkgs), with the provenance header and a retirement
checklist in-file. The Stalwart binary is the pin's own `stalwart_0_16`
package (no binary overlay).

## Consequences

- The wrapper controls its module destiny; 0.16 semantics are pinned in
  tests regardless of nixpkgs merge timing.
- Drop-in retirement once the PR merges into the pinned nixpkgs rev
  (checklist in-file; the nixos/mail path replaces the vendored dir).
- Vendor drift is a tracked liability: the 0.16.22-to-0.16.26 overlay
  question (decision C45) must re-check the vendor against upstream.
"""

ADR_HARDENING_OFF = """
## Context

Stalwart 0.16 ships default inbound rate limiters and DNSBL rows. The 18
default DNSBL rows in 0.16.22 reference the `bit_and` expression
function - which the .22 parser itself rejects: the defaults are
shipped-broken. Silently enabling either class from a wrapper would make
a mail host emit unexpected outbound DNS queries and damp legitimate
burst traffic without an operator decision.

## Decision

`rateLimits` and `spamFilter.dnsbl` default OFF; both are deliberate
opt-ins. When a DNSBL plan is enabled it ALWAYS carries an empty
reconcile set that destroys 0.16.22's shipped-broken default rows at
apply time. Rate-limit sizing guidance (buckets, `authenticated_as`
vocabulary, verify-by-connection-count) lives in the README module docs.

## Consequences

- No silent hardening side effects; first enable is an explicit act with
  sizing responsibility on the operator.
- The e2e flood subtest pins the limiter shape (pre-SMTP hangup, never
  an SMTP code) so the opt-in stays honest.
- Do NOT "fix" these defaults to ON: the empty reconcile set is load-
  bearing against the shipped-broken rows.
"""

ADR_STORE_BOUNDARY = """
## Context

The 0.16 binary refuses to boot against a 0.15-era store: exit 101,
panic at `crates/migration/src/lib.rs:95`. Worse, every attempted boot
POISONS the settings subspace for 0.15.5 BEFORE panicking - a
crash-looping unit destroys its own recovery path, because the
sanctioned migration dumps old settings through a running 0.15.x
(pbx-artmann outage, 2026-10-17).

## Decision

The store boundary is a hard guard, not a runbook note:

- The systemd unit guard (`modules/stalwart-module/default.nix`) is the
  hard boundary refusing a 0.16 boot on an un-migrated store.
- The migration script's poison preflight is a hard stop.
- The dump runs from a pre-0.16 copy (`--backup-dir`) while recovery
  mode fixes the LIVE store; recovery port is
  `STALWART_RECOVERY_MODE_PORT` - never assume 8080.

## Consequences

- A fleet-safe 0.15-to-0.16 path that never depends on the panicking
  binary for its own recovery.
- Upgrades are owner-run events with the migration script, never a
  nixos-rebuild footgun.
"""

ADR_HARD_PIN = """
## Context

The wrapper is verified against a SPECIFIC Stalwart version (0.16.22 via
the vendored module and the pin's `stalwart_0_16`) at a specific nixpkgs
rev, and nix-email and SystemNix deliberately pin the SAME nixpkgs rev
(compat doctrine). A floating consumer (`?ref=master`) would decouple
that pair on every rebuild - the 2026-09-22 violation class.

## Decision

Consumers of this flake MUST pin it by a hard rev/tag, never
`?ref=master` (decision-batch C17a, executed 2026-10-05: SystemNix pins
`github:LarsArtmann/nix-email?ref=v0.4.0`). nixpkgs stays pinned to
SystemNix's lock rev; both repos bump together via the README
pin-advance runbook; Renovate PRs are approval-gated so a nixpkgs move
never lands unreviewed.

## Consequences

- Every release tag carries an implicit compat contract (wrapper binary
  x nixpkgs x consumer expectations); breaking changes ship as new major
  tags (the 0.16 world is v0.5.0).
- Floating consumers are acceptable ONLY where no nixpkgs-version-
  sensitive contract exists (InboxClean's `?ref=master` is fine; this
  repo's consumers are not).
"""

ADR_PARSEDMARC = """
## Context

Stalwart 0.16 natively imports and ANALYZES inbound DMARC and TLS
aggregate reports (DMARCbis, 0.16.12+) and authentication-failure
reports (DKIM/SPF/DMARC, ARF). parsedmarc's parsing monopoly is gone.
It still uniquely owns file-sink outputs (JSON+CSV trees other tools
read) and arbitrary-mailbox IMAP polling (evidence recorded 2026-10-17,
stalw.art/docs/mta/reports).

## Decision

UNDECIDED - owner-gated decision C42. The dmarc-monitor module stands
until that call: it closes the domains-repo findings that aggregate
reports go nowhere today, and the SystemNix consumer wiring already
exists.

## Consequences

- The catalog service page carries this ADR's proposed status; retiring
  the module flips the page and closes the findings differently (native
  Stalwart ingestion instead of file sinks).
- Until C42: no new parsedmarc-only features beyond what the findings
  require.
"""

ADR_PIN_VS_OVERLAY = """
## Context

The pin's nixpkgs ships Stalwart 0.16.22. The recorded 0.16.23-to-
0.16.26 delta (fetched 2026-10-18 from the upstream CHANGELOG/releases):

- 0.16.23 adds `bit_and` - the exact function 0.16.22's 18 shipped
  default DNSBL rows reference (the wrapper's empty-reconcile workaround
  predates this fix).
- 0.16.24 makes spam-rule updates insert-only on .22-.23 (an argument
  for the declarative reconcile posture).
- 0.16.25: DNSBL multi-return-code scoring, negative-TTL caching fixes.
- 0.16.26 is BREAKING for us: x86_64 builds (except musl) require
  x86-64-v2 CPUs and REFUSE to start otherwise - QEMU default CPU
  models are affected, so the wrapper's VM tests could not even boot it
  without a host cpu-type change.

No CVEs in the window (CVE-2026-81036 affects through 0.16.19 only).

## Decision

SUPERSEDED 2026-10-28 - by events, not by an owner call (C45 in the
original numbering): the consumer-driven pin advance to fe132422
landed `stalwart_0_16` 0.16.26 via the PIN itself, so the overlay arm
is moot. The delta above remains as the landed-change record. The
x86-64-v2 requirement is absorbed in VMs by `tests/common.nix`
`v2CpuPatches` (`-cpu max`); REAL hosts need a consumer-side v2 CPU
check before deploying the advanced pin.

## Consequences

- The empty DNSBL reconcile set stays load-bearing as the STANDING
  posture (0.16.24 made upstream rule updates insert-only for existing
  installs - only a reconciled declarative set converges); it is no
  longer a .22-specific workaround.
- An overlay decision (any future one) must bundle the VM cpu-type
  change and a re-check of the vendored module against upstream.
"""

ADR_EMISSION_ONLY = """
## Context

The continuous deliverability probe (services.mail-server
.deliverabilityChecks) watches DNS records, DNSBL listings, transport
TLS, certificate expiry, and canary round-trips. The obvious wiring -
alert on failure right where the check runs - would put the monitoring
channels (push/SigNoz/Gatus) on the SAME host, service, and systemd
instance it watches. A hung Stalwart or a dead host then takes its own
alarm down with it (the monitor-rides-the-monitored failure), and
every consumer inherits alert routing they never chose.

## Decision

The probe is EMISSION ONLY. It emits everything a consumer needs to
route alerts itself: a process exit code (0 iff no CRITICAL check
failed - WARNING never fails the unit, so a stalled DMARC sink or a
Junk-delivered canary degrades without paging), journald lines, a
report.json + rolling history, and a Prometheus textfile with
per-check gauges plus the dead-man timestamp. Alert ROUTING (channels,
thresholds, escalation) is wired by the CONSUMER layer - copy-paste
wirings for push, SigNoz, and Gatus live in docs/MONITORING.md
section 8. The probe itself carries NO OnFailure, no notification
code, and no channel credentials.

## Consequences

- Alerts never ride the mail stack they watch (MONITORING.md routing
  table); a totally dead mail host is caught by the dead-man rule on
  mail_deliverability_probe_timestamp_seconds, scraped from OUTSIDE.
- Every checker is itself monitored: the timestamp gauge must be
  scraped and dead-man'd by the consumer - an unmonitored emission
  probe is silent green.
- Severity is part of the contract: CRITICAL failure flips the exit
  code (unit failure -> consumer push); WARNING-severity checks (PTR
  mismatches, self-signed tiers, sink freshness) surface as degraded
  gauges without paging.
- Consumers decide cadence and dedup; the wrapper ships only the
  timer (OnCalendar) and Persistent=true.
"""

ADRS = [
    {
        "id": "thin-wrapper-doctrine",
        "name": "Thin wrapper doctrine",
        "summary": (
            "Wrap only what needs NixOS wiring; everything else passes"
            " through to Stalwart untouched"
        ),
        "status": "accepted",
        "date": "2026-09-14",
        "applies": [("service", "mail-server"), ("service", "dmarc-monitor")],
        "body": ADR_THIN_WRAPPER,
    },
    {
        "id": "vendor-stalwart-016-module",
        "name": "Vendor the Stalwart 0.16 nixpkgs module",
        "summary": (
            "Vendor nixpkgs PR #552103's 0.16 module with provenance and"
            " a retirement checklist instead of waiting on upstream"
        ),
        "status": "accepted",
        "date": "2026-10-17",
        "applies": [("service", "mail-server")],
        "body": ADR_VENDOR_MODULE,
    },
    {
        "id": "hardening-defaults-off",
        "name": "Hardening defaults OFF (opt-in rate limits and DNSBL)",
        "summary": (
            "rateLimits and spamFilter.dnsbl are deliberate opt-ins; the"
            " DNSBL plan always carries an empty reconcile set destroying"
            " 0.16.22's shipped-broken default rows"
        ),
        "status": "accepted",
        "date": "2026-09-14",
        "applies": [("service", "mail-server")],
        "body": ADR_HARDENING_OFF,
    },
    {
        "id": "store-boundary-guard",
        "name": "Hard guard on the 0.15 to 0.16 store boundary",
        "summary": (
            "The 0.16 binary panics on pre-0.16 stores and poisons the"
            " settings subspace first; the unit guard and migration"
            " preflight are hard stops"
        ),
        "status": "accepted",
        "date": "2026-10-17",
        "applies": [("service", "mail-server")],
        "body": ADR_STORE_BOUNDARY,
    },
    {
        "id": "hard-pin-compat-doctrine",
        "name": "Hard-pin consumers and nixpkgs (compat doctrine)",
        "summary": (
            "Consumers pin release tags, never master; nixpkgs pinned to"
            " SystemNix's lock rev and bumped together (C17a executed)"
        ),
        "status": "accepted",
        "date": "2026-10-05",
        "applies": [("service", "mail-server"), ("service", "dmarc-monitor")],
        "body": ADR_HARD_PIN,
    },
    {
        "id": "parsedmarc-keep-or-retire",
        "name": "parsedmarc keep-or-retire (decision C42)",
        "summary": (
            "Stalwart 0.16 ingests aggregate reports natively; parsedmarc"
            " keeps file sinks and IMAP polling - owner-gated call"
        ),
        "status": "proposed",
        "date": "2026-10-17",
        "applies": [("service", "dmarc-monitor")],
        "body": ADR_PARSEDMARC,
    },
    {
        "id": "stalwart-pin-vs-overlay",
        "name": "Stay on the pin's Stalwart 0.16.22 vs overlay newer (C45)",
        "summary": (
            "SUPERSEDED 2026-10-28: the pin advance shipped 0.16.26 via the"
            " pin itself - the overlay arm is moot; delta kept as the"
            " landed-change record"
        ),
        "status": "superseded",
        "date": "2026-10-18",
        "applies": [("service", "mail-server")],
        "body": ADR_PIN_VS_OVERLAY,
    },
    {
        "id": "deliverability-probe-emission-only",
        "name": "Deliverability probe emits, consumers route alerts",
        "summary": (
            "The probe ships exit code, journal, JSON, and Prometheus"
            " gauges - never the alert channels; routing lives on the"
            " consumer host so monitors never ride the stack they watch"
        ),
        "status": "accepted",
        "date": "2026-11-02",
        "applies": [("service", "mail-server")],
        "body": ADR_EMISSION_ONLY,
    },
]


def expected_paths():
    paths = [f"services/{s['id']}/index.mdx" for s in SERVICES]
    paths += [f"adrs/{a['id']}/index.mdx" for a in ADRS]
    paths.append("users/lars.mdx")
    return sorted(paths)


def render_user():
    lines = [
        "---",
        f"id: {OWNER}",
        "name: Lars Artmann",
        "email: git@lars.software",
        "---",
        "",
        "# Lars Artmann",
    ]
    return "\n".join(lines) + "\n"


def render_service(svc):
    lines = [
        "---",
        f"id: {svc['id']}",
        f"name: {yaml_str(svc['name'])}",
        f"version: {RESOURCE_VERSION}",
        f"summary: {yaml_str(svc['summary'])}",
        "owners:",
        f"    - {OWNER}",
        "---",
        "",
    ]
    lines += svc["body"].strip("\n").split("\n")
    return "\n".join(lines) + "\n"


def render_adr(adr):
    lines = [
        "---",
        f"id: {adr['id']}",
        f"name: {yaml_str(adr['name'])}",
        f"summary: {yaml_str(adr['summary'])}",
        f"version: {RESOURCE_VERSION}",
        f"status: {adr['status']}",
        f"date: {adr['date']}",
        "owners:",
        f"    - {OWNER}",
        "appliesTo:",
    ]
    for kind, rid in adr["applies"]:
        lines += [f"  - type: {kind}", f"    id: {rid}"]
    lines += ["---", ""]
    lines += adr["body"].strip("\n").split("\n")
    return "\n".join(lines) + "\n"


def ensure_writable(outdir: Path) -> None:
    """Refuse to write into a dir that is not (a previous run of) ours.

    The hub retries export jobs, so re-exporting over our own tree must
    stay legal (idempotent overwrite); anything else (e.g. `-o .` in a
    checkout) is refused.
    """
    if not outdir.exists():
        return
    if not outdir.is_dir():
        raise SystemExit(f"output path exists and is not a directory: {outdir}")
    known = {"services", "adrs", "users"}
    foreign = sorted(p.name for p in outdir.iterdir() if p.name not in known)
    if foreign:
        raise SystemExit(
            f"refusing to export into non-empty dir {outdir}: "
            f"unexpected entries {foreign} (only services/, adrs/ and "
            "users/ are ever written; is -o pointing at a checkout?)"
        )


def export_tree(outdir: Path, plain: bool = False) -> None:
    # `plain` is the hub lint-tree parity flag: this tree has no versioned
    # outgoing refs, so the bytes MUST be identical in both modes - the
    # selftest asserts that parity, and any future render divergence
    # between the modes fails there instead of silently forking the
    # hub-side lint view from the publish view.
    del plain
    ensure_writable(outdir)
    for svc in SERVICES:
        target = outdir / "services" / svc["id"] / "index.mdx"
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(render_service(svc))
    for adr in ADRS:
        target = outdir / "adrs" / adr["id"] / "index.mdx"
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(render_adr(adr))
    user = outdir / "users" / f"{OWNER}.mdx"
    user.parent.mkdir(parents=True, exist_ok=True)
    user.write_text(render_user())


def frontmatter_of(text):
    if not text.startswith("---\n"):
        raise AssertionError("file does not start a frontmatter block")
    end = text.index("\n---\n", 4)
    return text[4:end].split("\n")


def assert_table_rows_balanced(rel, lines):
    for line in lines:
        if line.startswith("|") and line.count("|") % 2 != 0:
            raise AssertionError(f"{rel}: odd pipe count in table row: {line}")


MD_LINK = re.compile(r"\]\(([^)]+)\)")


def assert_body_links_absolute(rel, text):
    for m in MD_LINK.finditer(text):
        target = m.group(1).strip()
        if target.startswith("#"):
            continue
        if not (target.startswith("http://") or target.startswith("https://")):
            raise AssertionError(
                f"{rel}: body link target is not absolute (the REPO_BASE "
                f"class of bug - the hub serves this tree at its own "
                f"origin): {target}"
            )


def assert_exact_service_frontmatter(rel, fm, svc):
    expected = [
        f"id: {svc['id']}",
        f"name: {yaml_str(svc['name'])}",
        f"version: {RESOURCE_VERSION}",
        f"summary: {yaml_str(svc['summary'])}",
        "owners:",
        f"    - {OWNER}",
    ]
    assert fm == expected, (
        f"{rel}: frontmatter shape drift\n got:      {fm}\n expected: {expected}"
    )


def assert_exact_adr_frontmatter(rel, fm, adr):
    expected = [
        f"id: {adr['id']}",
        f"name: {yaml_str(adr['name'])}",
        f"summary: {yaml_str(adr['summary'])}",
        f"version: {RESOURCE_VERSION}",
        f"status: {adr['status']}",
        f"date: {adr['date']}",
        "owners:",
        f"    - {OWNER}",
        "appliesTo:",
    ]
    for kind, rid in adr["applies"]:
        expected += [f"  - type: {kind}", f"    id: {rid}"]
    assert fm == expected, (
        f"{rel}: frontmatter shape drift\n got:      {fm}\n expected: {expected}"
    )


def assert_adr_crosslinks(rel, text, adr_ids):
    for m in MD_LINK.finditer(text):
        target = m.group(1).strip()
        mref = re.match(r"(?:https?://[^/]+)?/?adrs/([a-z0-9-]+)", target)
        if mref:
            assert mref.group(1) in adr_ids, (
                f"{rel}: ADR cross-link points at a non-exported id: {target}"
            )


def selftest() -> None:
    expected = expected_paths()
    service_ids = {s["id"] for s in SERVICES}
    adr_ids = {a["id"] for a in ADRS}
    assert len(service_ids) == len(SERVICES), "duplicate service ids"
    assert len(adr_ids) == len(ADRS), "duplicate adr ids"

    with tempfile.TemporaryDirectory() as tmp:
        first = Path(tmp) / "a"
        second = Path(tmp) / "b"
        plain = Path(tmp) / "c"
        export_tree(first)
        export_tree(second)
        export_tree(plain, plain=True)

        walked = sorted(
            str(p.relative_to(first)) for p in first.rglob("*") if p.is_file()
        )
        assert walked == expected, f"file set drift: {walked} != {expected}"

        for svc in SERVICES:
            rel = f"services/{svc['id']}/index.mdx"
            text = (first / rel).read_text()
            fm = frontmatter_of(text)
            assert_exact_service_frontmatter(rel, fm, svc)
            assert "badges" not in fm, (
                f"{rel}: sources must not emit badges (deployment chips "
                "union in from the SystemNix inventory tree)"
            )
            assert_body_links_absolute(rel, text)
            assert_table_rows_balanced(rel, text.split("\n"))

        for adr in ADRS:
            rel = f"adrs/{adr['id']}/index.mdx"
            text = (first / rel).read_text()
            fm = frontmatter_of(text)
            assert_exact_adr_frontmatter(rel, fm, adr)
            assert adr["status"] in ADR_STATUSES, f"{rel}: bad status"
            assert DATE_RE.match(adr["date"]), f"{rel}: bad date {adr['date']}"
            assert_body_links_absolute(rel, text)
            assert_adr_crosslinks(rel, text, adr_ids)
            # appliesTo gate mirror (merge.py validate_adr_refs): every
            # pointer must resolve in-union by construction.
            for kind, rid in adr["applies"]:
                assert kind == "service", f"{rel}: unexpected kind {kind}"
                assert rid in service_ids, (
                    f"{rel}: appliesTo id {rid} not exported by this tree"
                )

        for rel in expected:
            assert (first / rel).read_bytes() == (second / rel).read_bytes(), (
                f"{rel}: export is not byte-deterministic"
            )
            assert (first / rel).read_bytes() == (plain / rel).read_bytes(), (
                f"{rel}: --plain parity broken (hub lint view diverged "
                "from the publish view)"
            )

        user_fm = frontmatter_of((first / "users/lars.mdx").read_text())
        assert f"id: {OWNER}" in user_fm, "user resource must match OWNER"

    print(
        f"selftest PASS: {len(SERVICES)} services, {len(ADRS)} adrs, "
        f"1 user, {len(expected)} files, deterministic, --plain parity, "
        "absolute body links, exact frontmatter shapes, appliesTo, "
        "ADR cross-links and owner resolve in-tree"
    )


def check_drift(outdir: Path):
    """Re-render to a temp dir; return [(rel, reason)] vs the -o tree."""
    drift = []
    with tempfile.TemporaryDirectory() as tmp:
        fresh = Path(tmp) / "fresh"
        export_tree(fresh)
        for rel in expected_paths():
            got = outdir / rel
            want = fresh / rel
            if not got.is_file():
                drift.append((rel, "missing from the target tree"))
            elif got.read_bytes() != want.read_bytes():
                drift.append((rel, "bytes differ from the current render"))
    return drift


def main() -> None:
    ap = argparse.ArgumentParser(
        description="Export nix-email's EventCatalog source tree."
    )
    ap.add_argument("-o", "--out", type=Path, help="output tree root")
    ap.add_argument(
        "--plain",
        action="store_true",
        help=(
            "lint-tree parity flag (hub lint block); this tree has no "
            "versioned outgoing refs, so the output is identical"
        ),
    )
    ap.add_argument(
        "--selftest",
        action="store_true",
        help="run the golden selftest (no -o needed) and exit",
    )
    ap.add_argument(
        "--check",
        action="store_true",
        help=(
            "drift guard: re-export to a temp dir and byte-compare "
            "against the -o tree; exit 1 listing drifted files (CI mode)"
        ),
    )
    args = ap.parse_args()

    if args.selftest:
        selftest()
        return
    if not args.out:
        ap.error("-o/--out is required unless --selftest is given")
    if args.check:
        drifted = check_drift(args.out)
        if drifted:
            print(
                "--check: %d file(s) drifted from the exporter's current "
                "render:" % len(drifted)
            )
            for rel, why in drifted:
                print(f"  {rel}: {why}")
            raise SystemExit(1)
        print(f"--check OK: {len(expected_paths())} files byte-identical")
        return
    export_tree(args.out)
    print(f"exported {len(expected_paths())} files to {args.out}")


if __name__ == "__main__":
    main()
