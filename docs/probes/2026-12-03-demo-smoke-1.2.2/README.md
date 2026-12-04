# Demo VM smoke, CardDAV probe, and telemetry dump on Stalwart 1.2.2 (2026-12-03)

First 1.x runtime evidence for the human-facing contract: the
`scripts/demo-smoke.py` five-leg smoke, the unmodified 2026-10-19
CardDAV suite, the `/metrics/prometheus` series inventory, and the
InboxClean JMAP session shape, all against the wrapper default
(**stalwart 1.2.2**, demo VM on `nixosConfigurations.demo`, nixos
`27.05.20261201.c555305`, host ports 18080/2525/2587/2593 per the
README quickstart, credentials `demo@mail.demo.test` /
`demo-nixemail-2026`). In-guest `stalwart --version` printed `1.2.2`.

## Results

| Probe                         | Result on 1.2.2                                                                                                                            | Baseline                                    |
| ----------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------ | ------------------------------------------- |
| `demo-smoke.py` (5 legs)      | all PASS, exit 0 (log: `demo-smoke-1.2.2.log`)                                                                                             | 0.16.26 5/5 (2026-10-31)                    |
| CardDAV suite (18 verdicts)   | 17 PASS-tally, same single FAIL (T04.4); T04.5 reads SEE-TRANSCRIPT, proven a timing artifact below                                        | 17/18, FAIL = T04.4 (2026-10-19/28, 0.16.x) |
| `/metrics/prometheus` series  | 41 HELP series; diff vs the section 5.5 transcription below                                                                                | 37 HELP series (0.16.22/0.16.26)            |
| InboxClean JMAP session shape | UNCHANGED (307 redirect, accountId `c`, core limits, anonymous empty); additive only: new `mdn`/`metadata`/`webpush-vapid` capability URNs | 0.16.22 transcript (`docs/INBOXCLEAN.md`)   |

## CardDAV dialect verdict

The 0.16 dialect is reproduced unchanged on 1.2.2: discovery chain,
MKCOL, conditional PUT (If-Match stale 412 / matching 2xx), v3.0 PUT
converted to stored VERSION 4.0, multiget, sync-collection token
advance, duplicate-UID 412, param-filter/anyof-allof query semantics,
and the known T04.4 server fact (a garbage non-vCard PUT is accepted
with 201 instead of a 4xx).

T04.5 (addressbook-query EMAIL text-match) came back with 1 hit
instead of the baseline 2 in both runs of this session. Isolation
(`async-ingestion-race-excerpt.log`): replaying the probe's exact PUT
sequence and querying immediately reproduces 1 hit, and card2 appears
by the t+0.5 s re-query; with a 3 s settle all cards match, garbage
position has no effect. Verdict: the documented async ingestion
latency, not a query dialect change. Consumers that query straight
after PUTs should tolerate a just-written card being absent from the
first result set.

## Telemetry series diff (1.2.2 vs MONITORING section 5.5)

Every series now carries the `stalwart_` prefix and unit suffixes
(`_total` on counters, `_seconds`, `_bytes`). Beyond mechanical
renames, versus the section 5.5 transcription:

- added: `stalwart_cache_hit_total`, `stalwart_cache_miss_total`,
  `stalwart_search_index_batch_indexed_total`,
  `stalwart_task_manager_task_retry_total` (HELP "Task will be
  retried", the deferral/retry signal)
- renamed: `domain_count` -> `stalwart_domains`,
  `user_count` -> `stalwart_users`
- absent from a fresh-boot dump:
  `stalwart_smtp_rate_limit_exceeded_total` (cited by the MONITORING
  version note from an e2e run where a limit fired) is lazily
  registered, same shape as 0.16's `queue_rescheduled`
- no `queue_rescheduled` on 1.2.2; the retry signal lives on
  `stalwart_task_manager_task_retry_total`

Dump: `telemetry-1.2.2-series.txt`, taken from a real
`stalwart-e2e-v1` metrics-subtest run (`nix build
.#checks.x86_64-linux.stalwart-e2e-v1 -L --rebuild`, EXIT 0). The demo
VM itself does not expose the endpoint (`metrics.enable` is off in the
demo contract; unchanged since the 2026-10-31 smoke note).

## JMAP session shape (InboxClean contract)

Unchanged: `/.well-known/jmap` 307 -> `/jmap/session`, basic auth by
synthesized address, `accountId` still `"c"`, anonymous session 200
with empty `primaryAccounts`, `Mailbox/query` and `Email/query` answer
with `queryState` + `canCalculateChanges: true`, core limits still
`maxCallsInRequest` 16 / `maxObjectsInGet|Set` 500 / upload 50 MB.
Additive: `primaryAccounts` gains `urn:ietf:params:jmap:mdn` and
`urn:ietf:params:jmap:metadata`; server capabilities gain
`urn:ietf:params:jmap:webpush-vapid`. Excerpt:
`jmap-session-1.2.2-excerpt.txt`.

## Boot anomaly (reported, not root-caused)

The first boot of this session reached the guest login prompt but no
stalwart listener ever answered on the forwarded ports inside the
25-minute console timeout, and the serial console showed the provision
oneshot starting but never finishing. A reboot cleared it (two
following boots were serving within minutes; `systemctl is-active
stalwart` active, `stalwart-provision` exited 0, `ss -tlnp` shows
8080/25/465/587/993). One occurrence, no host-side evidence beyond the
serial log; if it recurs, capture `journalctl -u stalwart-provision`
in-guest before killing the VM.

RESOLVED 2026-12-04 (root cause, two reproductions with in-guest
journal): not a boot race. The demo disk at
`~/.cache/nix-email-demo/demo.qcow2` carried a 0.16-era store
(`/var/lib/stalwart/db` with `v016-store-migrated`, Oct 19), and Stalwart
1.2.2 refuses it: `server.startup-error: The data store was created by a
Stalwart version prior to 1.0 and cannot be opened by this version`,
repeating until `stalwart-provision.service` hit its 3-minute
`TimeoutStartSec`. The guest journal of that disk shows the same error on
every boot since 2026-11-16; the "good" boots of 2026-12-03 ran on a
different disk (`./demo.qcow2` in the repo root, written by
`scripts/demo-console.sh` before it pinned `NIX_DISK_IMAGE`). Fix: the
`vm` app stamps the disk with the Stalwart major version and moves a disk
from another series aside (README "Demo VM"). Still open: the apply loop
logs nothing while it waits for a server that will never come up.

## Files

- `demo-smoke-1.2.2.log` - the five-leg smoke, exit code 0
- `carddav-probe-1.2.2-trimmed.log` - 18 verdicts plus the T04.4/T04.5
  evidence and the run 2 corroboration
- `async-ingestion-race-excerpt.log` - the T04.5 timing isolation
- `telemetry-1.2.2-series.txt` - 41 HELP series + new/renamed HELP text
- `jmap-session-1.2.2-excerpt.txt` - session shape and core limits
