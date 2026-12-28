# InboxClean ↔ nix-email JMAP contract

The server-side counterpart of InboxClean's
[`docs/spec/jmap-spike.md`](https://github.com/LarsArtmann/InboxClean)
(M12 spike, ADR-023 "JMAP over IMAP"). Everything here is
**live-verified against the pinned binary** — each claim names its
transcript under `docs/probes/2026-10-05-jmap-demo-vm/` (probes run
2026-10-05 against the demo VM, Stalwart **0.15.5** as packaged by the
pinned nixpkgs rev). The repo's transcript rule applies across the
boundary: a claim without a transcript is a guess, and a pin advance
that touches Stalwart re-runs the probe (see "Re-verification" below).

> **PIN RIDE-ALONG NOTE 2026-10-28, RESOLVED SAME DAY**: the pin's Stalwart
> moved 0.16.22 -> 0.16.26 (fe132422 advance). The CardDAV probe re-baseline
> ran on the 0.16.26 demo VM: **17/18 PASS, the 0.16.22 baseline reproduced
> unchanged** (the one FAIL is the same T04.4 server fact; transcripts:
> `docs/probes/2026-10-28-carddav-01626/`). The JMAP/EventSource claims below
> remain 0.16.22-transcript-pinned (CardDAV surface re-proven; a JMAP-specific
> re-run is still owned by the re-verification section below at the next
> bump that touches JMAP).

> **1.x CHECK 2026-12-03 (demo VM, Stalwart 1.2.2; transcript
> `docs/probes/2026-12-03-demo-smoke-1.2.2/`)**: the shape this doc
> pins is UNCHANGED on 1.2.2 - `/.well-known/jmap` 307 ->
> `/jmap/session`, synthesized-address basic auth, `accountId` still
> `"c"`, anonymous session 200 with empty `primaryAccounts`, core
> limits (`maxCallsInRequest` 16, `maxObjectsInGet/Set` 500, upload
> 50 MB) and `Mailbox/query`/`Email/query` (`queryState`,
> `canCalculateChanges: true`) all as documented. ADDITIVE only:
> `primaryAccounts` gains `urn:ietf:params:jmap:mdn` and
> `urn:ietf:params:jmap:metadata`, server capabilities gain
> `urn:ietf:params:jmap:webpush-vapid`. The CardDAV suite reproduced
> its 17/18 baseline with the dialect unchanged (T04.4 garbage-PUT
> 201 still true; the T04.5 single-hit readout is the async-ingestion
> race, not a query change).

> **1.x RE-CHECK 2026-12-14 (demo VM, Stalwart 1.2.4; transcript
> `docs/probes/2026-12-14-demo-smoke-1.2.4/`)**: the shape above is
> UNCHANGED on 1.2.4 - all five asserted shape checks pass (redirect,
> authenticated session, account id `"c"` + mail capability + core
> limits, anonymous session, `Mailbox/query`/`Email/query`), and the
> `primaryAccounts` keys, server capabilities and both URLs are
> line-identical to the 1.2.2 excerpt. One-command re-check:
> `jmap_session_excerpt.py` in that directory.

> **1.x RE-CHECK 2026-12-28 (demo VM, Stalwart 1.4.0; transcript
> `docs/probes/2026-12-28-demo-smoke-1.4.0/`)**: the shape is UNCHANGED
> on 1.4.0 - all five asserted shape checks pass, and the excerpt body
> is line-identical to the 1.2.4 one (`jmap-session-1.4.0-excerpt.txt`;
> the re-check script is in that directory too).

> **0.16 RE-VERIFIED (2026-10-18, demo VM on the pin, Stalwart 0.16.22;**
> transcripts: `docs/probes/2026-10-18-demo-smoke-backup/`): the wire
> contract SURVIVES 0.16 with these deltas — `/.well-known/jmap` 307 →
> `/jmap/session` (same as the 0.16 banner below stated); Basic-auth
> identity = the SYNTHESIZED address `demo@mail.demo.test` (JMAP 200 +
> SMTP AUTH 235 both verified — the 0.15 login-by-principal-name trap
> stays gone); `accountId` is `"c"` (0.15 used `"e"` — the StateChange
> `changed` key changed accordingly); `primaryAccounts` has NO
> `urn:ietf:params:jmap:core` entry (mail/submission/vacation/
> contacts/calendars/websocket/sieve/blob/quota/principals(+availability)/
> filenode/mail:share plus `urn:stalwart:jmap` and
> `urn:ietf:params:jmap:emailpush` — new on 0.16); EventSource accepts
> `closeafter=no` (the 0.15.5 `400 Invalid parameters` quirk is GONE);
> `ping` numeric values are ACCEPTED but INERT on 0.16.22 — zero
> keep-alive comments at any cadence down to 100 ms; non-numeric `ping`
> still 400s (probe transcripts 2026-10-26,
> `docs/probes/2026-10-26-es-ping/`); the StateChange payload shape is
> unchanged. The
> Junk-filing automation path verified end-to-end: `Email/set`
> mailboxIds move to the `role:"junk"` mailbox (`updated`, Junk=1 /
> Inbox=2, state saq→sau). IMAP LIST roles on 0.16: INBOX, Junk Mail
> (\Junk), Drafts, Sent Items (\Sent), Deleted Items (\Trash).
> Filing NOTE: unauthenticated inbound landed INBOX on one boot and
> Junk Mail on another — 0.16 filing is score-based, not a fixed rule;
> adapters must not assume inbox placement. The 0.15 sections below are
> HISTORICAL (era-marked); the 0.15 probe transcripts stay under
> `docs/probes/2026-10-05-jmap-demo-vm/`.

> **0.16 BANNER (2026-10-17, superseded by the re-verification above):
> Stalwart 0.16.22 landed in tree** - the JMAP contract below is
> 0.15.5-historical. Known 0.16
> deltas that touch THIS contract: the session endpoint moved
> (`/.well-known/jmap` 307 -> `/jmap/session`; `GET /jmap` is 404), the
> auth identity is the SYNTHESIZED address `name@<Domain>` (accounts are
> localpart + Domain object), anonymous session returns 200 with
> `primaryAccounts: {}` (enforcement is the API POST 401), and `apiUrl`
> is absolute (strip scheme+authority in DNS-less contexts). The probe
> transcripts under `docs/probes/2026-10-05-jmap-demo-vm/` are 0.15
> history; the re-verification procedure below still applies, gated on
> the 0.16 gate going green (TODO_LIST). InboxClean adapter work must
> treat unauthenticated == empty primaryAccounts, not a 401.

> Version note: InboxClean's spike header says "Stalwart v1.0.0". The
> pinned binary self-reports and packages as **0.15.5**
> (`/nix/store/*-stalwart-0.15.5/bin/stalwart`; `service.version` string
> in the binary; nixpkgs package name). Treat 0.15.5 as the contract
> version.

## Endpoints and auth (demo VM posture)

- Discovery: `GET /.well-known/jmap` with HTTP Basic auth returns the
  session document. Unauthenticated requests still return 200 with
  **empty** `accounts` (matches InboxClean F056).
- **Basic-auth username = the full principal NAME**
  (`demo@mail.demo.invalid`), not a local part — same name-resolution
  rule the README ledger records for IMAP LOGIN
  (`session-user.json`: `jmap-probe@mail.demo.invalid` / `demo` → 200;
  bare `jmap-probe` → 401).
- The session's `apiUrl`/`eventSourceUrl`/`uploadUrl`/`downloadUrl` are
  **hostname-based** (`http://mail.demo.invalid:8080/...`). A client
  reaching the VM over the host forward MUST rewrite the host to
  `127.0.0.1:18080` before use (InboxClean spike already does this;
  `mailbox-probe.json` + `push-event.txt` were all captured over the
  rewritten URLs). In production the same rewrite is the reverse
  proxy's job — keep the loopback bind and let the proxy own TLS.
- Principal provisioning (server-side recipe, mirrors the demo
  oneshot): `POST /api/principal` with `type: individual`,
  `roles: ["user"]` (REQUIRED or submission is refused — README
  ledger), `emails`, and a `secrets` array carrying the sha512-crypt
  hash. Verified live: `create-probe-user.txt` (200, `data:4`).

## Capabilities (live-verified, `session-admin.json` / `session-user.json`)

Server-level: `jmap:core`, `jmap:mail`, `jmap:submission`, `jmap:blob`,
`jmap:websocket`, `jmap:sieve`, `jmap:vacationresponse`, `jmap:quota`,
`jmap:principals` (+`:availability`), `jmap:calendars` (+`:parse`),
`jmap:contacts` (+`:parse`), `jmap:filenode`.

Account-level for a `roles: ["user"]` principal: the same list minus
`jmap:quota` and the principals/availability pair (admin-only) — the
delta InboxClean's adapter may rely on: **mail/submission/blob/websocket
are present on plain user accounts**.

InboxClean-relevant core limits (from their F056, unchanged on this
pin): `maxCallsInRequest` 16, `maxObjectsInGet/Set` 500, upload cap
50 MB.

## Push vs poll (the sync verdict, probe 2026-10-05)

**Verdict: push works and is cheap to consume — use push for liveness,
keep one poll sweep as startup/fallback. Evidence:**

- `GET /jmap/eventsource/?types=Email` (or `types=*`) returns
  `200 text/event-stream` and, on a delivered message, emits an
  RFC 8620 §7.1 `StateChange` event naming the account with per-type
  state strings:

  ```
  event: state
  data: {"@type":"StateChange","changed":{"e":{"Thread":"saq","Mailbox":"saq","EmailDelivery":"saq","Email":"saq"}}}
  ```

  (`push-event.txt`: stream opened, SMTP delivery via :2525, event
  observed ~5 s later; the delivered message is then visible to
  `Email/query` — `email-after-push.json`.)
- **Parameter quirk (pin-specific):** the session template advertises
  `{types}`, `{closeafter}`, `{ping}`, but 0.15.5 answers
  `400 Invalid parameters` when `closeafter` or `ping` are present at
  any value; only `types` is accepted (matrix-probed, both user and
  admin). Clients must send `?types=<comma-list-or-*>` alone and treat
  disconnects as the closeafter signal.
- **0.16 update (probe 2026-10-26, `docs/probes/2026-10-26-es-ping/`):**
  `closeafter=no` and numeric `ping` values are both ACCEPTED on
  0.16.22 (non-numeric `ping` still 400s with `Invalid parameters`).
  But `ping` is INERT: no keep-alive comment or event frame at any
  cadence (100 ms/1 s/2 s/5 s, types=Email and types=*, windows to
  35 s; default stream sends no keep-alives either - the 2026-10-18
  40 s window saw only the state event). Do NOT rely on `ping` for
  liveness; consumer-side read timeouts + reconnect stay the
  mechanism.
- `urn:ietf:params:jmap:websocket` (`/jmap/ws`) is the other push
  channel; EventSource is the simpler one for a spike-grade consumer.
- Poll parity: `Email/query` carries `queryState` and
  `canCalculateChanges: true` (InboxClean F057), so
  `Email/query`+`Email/changes` incremental sync remains the fallback
  and the startup path.

## TLS posture delta (demo vs production)

The demo VM serves **plain HTTP** behind the host forward — acceptable
ONLY for the throwaway `.invalid` VM. Production (the mail-server
wrapper) terminates ACME TLS on the same listener, and neither
InboxClean nor parsedmarc should ever disable certificate verification:
the parsedmarc e2e runs with DEFAULT verification against a
self-signed-but-properly-SAN'd fixture, so the client side has no
skip-verify knob to reach for. The adapter's TLS config should be
"system trust store, SNI = the real hostname", demoing only over the
plain-HTTP forward.

## Label/keyword mapping (server side of InboxClean's F062 table)

- Gmail-style labels → JMAP **custom mailboxes** (`Mailbox/set`
  create/rename/destroy) plus **keywords** for flags:
  `$seen` (read), `$flagged` (star), `$junk`, `$answered`,
  `$forwarded` — null removes a keyword.
- Inbox is a mailbox with `role: "inbox"`, not "absence of labels";
  junk is the `role: "junk"` mailbox AND the `$junk` keyword AND
  `X-Spam-Status` (the demo files unauthenticated inbound there — the
  spam filter is real, README ledger).
- System roles on a fresh account: `inbox`, `trash`, `junk`, `drafts`,
  `sent` (`mailbox-probe.json`).

## Re-verification (when does this doc go stale?)

Any nixpkgs pin advance that moves `services.stalwart` past 0.15.5
invalidates every wire claim here. Re-run the probe set (boot
`nix run .#vm`, re-capture the four transcripts, diff capabilities and
the eventsource parameter matrix) before shipping the bump — the
pin-advance runbook (README) owns the procedure; this doc owns the
wire-level expectations.

The contacts surface has its OWN probe set (`docs/probes/2026-10-19-carddav-demo-vm/`,
written for the CRM data-mesh plan): on any pin advance, re-run
`carddav_probe.py` (17/18 PASS is the pin-0.16.22 baseline) and diff the
README ledger's "Contacts surface" dialect notes (If-Match-on-overwrite,
no-uid-conflict, async ingestion, sync-level-1, maxResults 2000) — a
changed dialect breaks the Kith CRM out-mirror's assumptions (T04–T06 +
T14 of the CRM plan; crm `docs/ops/CARDDAV-SYNC.md`).
