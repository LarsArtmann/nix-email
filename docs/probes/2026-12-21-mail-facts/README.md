# Mail facts, phase 0: what Stalwart 1.2.4 says about a message (2026-12-21)

The four demo-VM probes that the tracking design
(`docs/planning/2026-12-19_16-40_SUPERB-honest-email-tracking-design-and-pareto-plan.html`)
needed before any code: what the submission reply says, what the webhook
tracer posts, what the queue exposes and whether a sender may differ from
the authenticated account. All against the wrapper default (**stalwart
1.2.4**, `stalwart-cli` 2.0.1, demo VM on `nixosConfigurations.demo`,
nixos `27.05.20261201.c555305`, host ports 18080/2525/2587/2593 per the
README quickstart, credentials `demo@mail.demo.test` /
`demo-nixemail-2026`, admin `admin` / `demo-admin`).

## Results

| Claim                                                  | Verdict                      | Evidence (transcript)                                                                                                                                                                                                                                                                                                      |
| ------------------------------------------------------ | ---------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| S1 the queued reply carries an id                      | confirmed                    | `250 2.0.0 Message queued with id 4d1638613800000.` (`t03-t04/02-t03a-S1-smtp.txt`)                                                                                                                                                                                                                                        |
| S2 a consumed report gets the bare reply               | confirmed, with a condition  | bare `250 2.0.0 Message queued for delivery.` only with the report address in `ReportSettings.inboundReportAddresses` AND `inboundReportForwarding=false` (`t03-t04/11b-`, `11c-`); with the demo defaults a report to `postmaster@` got the id reply and was still stored in `DmarcExternalReport` (`t03-t04/06-`, `10-`) |
| S3 the spam-filter discard gets the bare reply         | not reproduced               | GTUBE: id reply `4d163e4bcc00e00`, journal `Possible spam message ingested` then `Delivery completed` (`t03-t04/12-`, `12b-`)                                                                                                                                                                                              |
| S4 the Sieve discard gets the bare reply               | confirmed                    | bare reply with a `discard;` system script active (`t03-t04/04-t03b-S4-smtp.txt`)                                                                                                                                                                                                                                          |
| S27 the queue entry has per-recipient status and times | confirmed                    | every `QueuedMessage` and `QueuedRecipient` field on the wire of `x:QueuedMessage/get` (`t02/04-raw/`)                                                                                                                                                                                                                     |
| S28 a live-delivery route with its own grant           | confirmed, with a correction | `GET /api/token/delivery` and `GET /api/live/delivery/<target>`: admin 200, demo user 403, anonymous 401; the target is a domain or an address, a queue id gets 400 (`t02/05a-` to `05g-`)                                                                                                                                 |
| S29 envelope id and original recipient are kept        | confirmed                    | `"envId":"t04c-123"` and the recipient's `orcpt` on the queue entry (`t03-t04/16b-`, `t02/04-raw/`)                                                                                                                                                                                                                        |
| W43 a variable return path is accepted                 | refuted                      | `501 5.5.4 You are not allowed to send from this address.` (`t03-t04/13-t04a-W43-smtp.txt`)                                                                                                                                                                                                                                |
| W44 a service account may send as the applications     | refuted                      | the same 501 (`t03-t04/14-t04b-W44-smtp.txt`)                                                                                                                                                                                                                                                                              |
| W45 a local ingest event carries the queue id          | confirmed                    | `message-ingest.ham` has `data.queueId` (`t01/captures/0002.body`, `0005.body`)                                                                                                                                                                                                                                            |
| T01 the tracer posts signed batches                    | confirmed                    | 5 captures, 28 events, all 5 signatures verified (`t01/04-verify-hmac.txt`, `t01/captures/`)                                                                                                                                                                                                                               |

## One queue id, three spellings

The same 60-bit number appears in three places, so everything can be
joined exactly:

- SMTP reply, hex: `4d165d792802400`
- webhook, decimal JSON integer: `data.queueId` = `347170622834484224`
- queue entry, the registry `id`: `julf71jiajaa`, the base32 numeral of
  that number in the alphabet `abcdefghijklmnopqrstuvwxyz792013`
  (encodify 1.0.3, `src/base32/alphabet.rs`; the `Id` type is
  `crates/types/src/id.rs`, and `QueueId` is a `u64`,
  `crates/smtp/src/queue/mod.rs:46`)

Verified on two reply-and-entry pairs from this directory
(`t03-t04/16b-t04c-S29-nonlocal-queue.txt`: `4d1640530601200` is
`juleauygaeqa`; `t02/03-smtp-reply.txt` and `t02/04-raw/`: `4d165d792802400`
is `julf71jiajaa`) and on the five webhook values of T01.
`scripts/queue-id-spellings.py` converts between the three
(`--selftest` re-checks the pairs). The queue entry has no field that
names the number: its `id` IS the number, spelled.

## What the webhook tracer sends

The `WebHook` object of `plans/webhook-plan.ndjson` (level `debug`,
`eventsPolicy: include`, the nineteen events, `signatureKey` of type
`Value`, `throttle` 1000) applied as written. Every POST body is
`{"events": [...]}`; every event has the keys `id`, `createdAt`, `type`,
`data` in that order. The `id` is a string of 13 to 15 decimal digits
whose first ten are the Unix time; all 28 were unique. The signature
header arrives lowercase (`x-signature`), HMAC-SHA256, base64, over the
exact body bytes. With a 1000 ms throttle one batch held 20 events from
several messages, so a receiver must split by `data.queueId`.

`data` always has `spanId`, `queueId`, `from`, `to`, `size`; these add to it:

| Event                                | Further keys                                                                                                     | `to`   | Seen when                              |
| ------------------------------------ | ---------------------------------------------------------------------------------------------------------------- | ------ | -------------------------------------- |
| `queue.authenticated-message-queued` | `expires`, `listenerId`, `localPort`, `nextDsn`, `nextRetry`, `remoteIp`, `remotePort`                           | array  | the DATA reply of a submission         |
| `queue.rescheduled`                  | `expires`, `nextDsn`, `nextRetry`, `queueName`, `total`                                                          | array  | a deferred attempt                     |
| `queue.dsn-queued`                   | `expires`, `nextDsn`, `nextRetry`, `queueName`, `total`                                                          | array  | a bounce is queued                     |
| `delivery.attempt-start`             | `queueName`, `total`                                                                                             | array  | every attempt                          |
| `delivery.delivered`                 | `code`, `details`, `elapsed`, `hostname`, `queueName`, `total`                                                   | string | a 2xx from the next hop, per recipient |
| `delivery.rcpt-to-rejected`          | `code`, `details`, `elapsed`, `hostname`, `queueName`, `total`                                                   | string | a 5xx at RCPT, per recipient           |
| `delivery.dsn-perm-fail`             | `details`, `hostname`, `queueName`, `total`                                                                      | string | after a permanent failure              |
| `delivery.dsn-success`               | `code`, `details`, `hostname`, `queueName`, `total`                                                              | string | a delivered DSN                        |
| `delivery.completed`                 | `elapsed`, `queueName`, `total`                                                                                  | array  | the last recipient is done             |
| `message-ingest.ham`                 | `accountId`, `blobId`, `changeId`, `documentId`, `elapsed`, `id`, `mailboxId`, `messageId`, `queueName`, `total` | array  | a local delivery lands in a mailbox    |

Three things the raw bodies show that the source reading did not:

- A rejection is three events plus a new message: `delivery.rcpt-to-rejected`
  (`code` 550), `delivery.dsn-perm-fail`, `queue.dsn-queued` for the
  bounce, and the bounce's own `message-ingest.ham` under a NEW queue id
  (`from: "<>"`). A folder of received bounces therefore produces ingest
  events that look like deliveries.
- A deferral is `queue.rescheduled` with the next retry time; no
  `delivery.failed` fired in the observation window.
- A local delivery to the demo's catch-all shows the catch-all account in
  `data.to` (`catchall@mail.demo.test`), not the original recipient, and a
  submission with two local recipients produced ONE queue id and one
  ingest event. `data.messageId` keeps the header Message-ID.

Nine of the nineteen event types did not fire:
`queue.message-queued` (unauthenticated inbound mail),
`delivery.failed`, `delivery.rcpt-to-failed`, `delivery.message-rejected`,
`delivery.dsn-temp-fail`, `delivery.double-bounce`,
`message-ingest.spam`, `message-ingest.error`, `message-ingest.duplicate`.

## The four submission replies

| Path                | Reply                                              | Pinned by      |
| ------------------- | -------------------------------------------------- | -------------- |
| queued              | `250 2.0.0 Message queued with id <hex>.`          | `t03-t04/02-`  |
| Sieve `discard`     | `250 2.0.0 Message queued for delivery.`           | `t03-t04/04-`  |
| report consumed     | `250 2.0.0 Message queued for delivery.`           | `t03-t04/11b-` |
| spam filter discard | not reproduced (GTUBE is classified and delivered) | `t03-t04/12-`  |

The two bare replies are textually identical, and neither names an id.
The SMTP dialogue alone therefore cannot tell "consumed as a report"
from "discarded by a rule", and a bare reply gives the sender no handle
for a later lookup. The report path needs TWO settings: the address in
`ReportSettings.inboundReportAddresses` and
`inboundReportForwarding=false`; the demo default is
`{"inboundReportAddresses":{"postmaster@*":true},"inboundReportForwarding":true}`
and answers with an id while still storing the report. The demo VM has
no `dmarc-monitor` service and no report account; the probe created
`reports@mail.demo.test` at runtime and reverted.

## The sender must match the account

Authenticated as `demo@mail.demo.test` (235), both of these were refused
at MAIL FROM, before any recipient was accepted:

- `MAIL FROM:<bounce+t04a@mail.demo.test>`: `501 5.5.4 You are not
  allowed to send from this address.`
- `MAIL FROM:<noreply@app.example>`: the same 501.

The governing setting is `MtaStageAuth.mustMatchSender`, on the demo
`{"match":{},"else":"true"}`; its own field description reads
"Specifies whether the authenticated user or any of their associated
e-mail addresses must match the sender of the email message"
(`t03-t04/14d-t04b-W44-stage-mail-settings.txt`). So Stalwart offers two
routes to a lawful allowance, neither probed yet: addresses ASSOCIATED
with the account (bounded, the applications' sender addresses), or a
relaxed expression (unbounded local parts, the per-recipient return
path). The default journal printed no line for either refusal.

## Reading the queue

There is no `/api` route for the queue. The queue is read through JMAP:
`POST /jmap/` with `using: ["urn:ietf:params:jmap:core", "urn:stalwart:jmap"]`,
then `x:QueuedMessage/query` (returns `ids`) and `x:QueuedMessage/get`
(returns full objects); `x:QueuedMessage/set` destroys. The permissions
are `sysQueuedMessageQuery`, `...Get`, `...Update`, `...Destroy`; the
demo user gets HTTP 200 with a JMAP `forbidden` error. In the guest,
`stalwart-cli query QueuedMessage --json` prints a projection
(`createdAt`, `nextRetry`, `returnPath`, `size`, `id`) and
`stalwart-cli get QueuedMessage <id> --json` the full object.

A deferred entry carries: `createdAt`, `nextRetry`, `nextNotify`,
`blobId`, `returnPath`, `recipients`, `receivedFromIp`, `receivedViaPort`,
`flags`, `envId`, `priority`, `size`, and per recipient `retryCount`,
`retryDue`, `notifyCount`, `notifyDue`, `expires`, `queueName`, `status`,
`flags`, `orcpt`. The status is an object; a deferral is
`{"@type":"TemporaryFailure","errorType":"unexpectedResponse","errorCommand":"RCPT TO:<...>","responseHostname":"10.0.2.2","responseCode":451,"responseEnhanced":"4.3.0","responseMessage":"try again later"}`.
There is no top-level status or last error.

Retry cadence for a 451 at RCPT, watched to the second: first attempt
`03:30:53Z`, the entry promised `03:32:53Z` (+120 s) and the sink saw the
retry at `03:32:53.52Z`; the entry then promised `03:37:53Z` (+300 s).
`nextNotify` was +24 h and the time to live +3 days. The second retry was
not waited for.

## The live-delivery route is a diagnostic

`GET /api/token/delivery` (Basic admin) returns a plain token;
`GET /api/live/delivery/<target>?token=...&timeout=N` returns an
`text/event-stream` of a standalone delivery test: `mxLookupStart`,
then for `gmail.com` `mxLookupSuccess`, `mtaStsFetchStart`,
`tlsRptLookupStart`, `ipLookupSuccess`, `startTlsStart`, `deliveryAttemptStart`
and `completed`. For `defer.route.test`, a domain
the VM routes through an `MtaRoute` relay, it answered `mxLookupError:
DNS record not found: Non-Existent Domain`: the test resolves DNS and
ignores the relay and the queued message. It is a tool for an operator,
not a per-message feed.

## What the plan takes from this

- The join key is exact in both directions: keep the hex reply, store the
  number, compare against `data.queueId`, and derive the registry `id`
  when the queue is read. No scan, no time-window match.
- A bare reply gives no id. The Send API must not depend on the reply
  text for messages it sends as a report or through a rule; it binds by
  its own Message-ID and the queue entry it can read back only while the
  message is queued.
- Local delivery drains the queue at once (an S29 entry for a local
  recipient was gone before the first read), so a local fate is learned
  from `message-ingest.ham` alone.
- Per-recipient facts come from the per-recipient events (`to` is a
  string there); the message-level events carry `to` as an array and one
  queue id for the whole submission.
- Bounces arrive as new local messages. A consumer that treats every
  `message-ingest.ham` as a delivery reports its own bounces as
  delivered mail.
- The sender allowance is a consumer-visible requirement: without
  associated addresses or a relaxed `mustMatchSender`, no service account
  can send as an application, and no per-recipient return path works.

## Not reproduced, not exercised

- S3, the spam-filter discard reply: the demo has no spam model; GTUBE is
  classified ("Possible spam message ingested") and delivered.
- Nine of the nineteen event types (listed above).
- `retries_exhausted`: the retry schedule was read, its end was not
  reached.
- The envelope id on a LOCAL queue entry: read only on a non-local one.
- The analyzer's own journal line for a consumed report: nothing at the
  default level; the evidence is the reply plus the `DmarcExternalReport`
  row.
- Any form of sender allowance (associated addresses, a relaxed
  expression): not tried.
- The second retry and anything later in the schedule.

## How it was run

One demo VM session (`scripts/demo-console.sh 14400`, about one hour of
probing), three narrow probe passes in sequence, each leaving the VM as it
found it: plans applied with `stalwart-cli apply` in the guest, sinks and
the capture endpoint on the host, reached from the guest at `10.0.2.2`.
The toolkit is in `scripts/` (`guest_run.py` runs a guest command through
the console FIFO, `smtp_probe.py` writes a submission dialogue,
`host_http.py` captures the tracer's POSTs, `fake_smtp.py` and
`fake_smtp_tempfail.py` are the accept, reject and tempfail sinks,
`verify_hmac.py` checks the signatures, `queue_probe.py` speaks JMAP and
the live route, `make_plans.py` wrote `plans/`). `wait_ready.py` polls
the forwarded ports (its IMAPS leg reads a banner that a TLS port never
sends; ports 25, 587 and 8080 are the ones that count).

Two host facts cost most of the session and are now in CONTRIBUTING "VM
debug loops": a shell that exports `LD_LIBRARY_PATH` with a pipewire JACK
library kills the pinned QEMU at start (`env -u LD_LIBRARY_PATH`), and a
host at load 150 or more starves the guest so that provisioning does not
finish in 25 minutes.

Three traps of the toolkit itself: opening the console FIFO for writing
blocks forever when no VM holds it (`guest_run.py` and a plain
`echo > FIFO` alike); a
"closed port" on the host may be open (port 8099 was, for an unrelated
service, and the relay deferred anyway); and raw JSON transcripts carry a
`.json.txt` suffix here so the repository formatter leaves them unedited.

The probes left this on the demo disk, which was then replaced with a
fresh one: a disabled `WebHook` object (`julesvfiaaqa`), three `MtaRoute`
relays (`phase0-accept`, `phase0-reject`, `phase0-defer`), an unreferenced
`SieveSystemScript` (`phase0-discard`), test messages in the demo
mailboxes and a few `DmarcExternalReport` rows. `MtaOutboundStrategy`,
`ReportSettings` and `MtaStageData` were restored and verified before
the VM was powered off.

## Files

- `reports/T01.md`, `reports/T02.md`, `reports/T03-T04.md`: the three
  pass reports, as written against the running VM; the paths inside them
  point at this directory's copies (they named a scratch directory).
- `t01/`: the tracer apply, five SMTP dialogues, the captures with their
  index, the signature check, the journal, the restore.
- `t02/`: the source excerpts, the deferral, the CLI and JMAP queue reads
  with raw responses, the retry watch, the live-route transcripts, the
  restore and the queue delete.
- `t03-t04/`: the unit and CLI discovery, the four reply paths, the two
  refused senders, the envelope id and original recipient.
- `plans/`: the plan files as applied, and the throwaway signing key.
- `scripts/`: the toolkit and the queue id spelling helper.

Live-delivery tokens in the `t02/` transcripts are replaced by
`[REDACTED]` (they expired with the VM); everything else is as recorded.
