# Demo VM smoke, CardDAV probe, telemetry dump and JMAP shape on Stalwart 1.4.0 (2026-12-28)

The human-facing contract re-taken on the advanced vendor train: the
`scripts/demo-smoke.py` smoke, the unmodified 2026-10-19 CardDAV suite
(three runs), the `/metrics/prometheus` series inventory, and the
InboxClean JMAP session shape, all against the wrapper default
(**stalwart 1.4.0** + webui 2.3.1, demo VM on `nixosConfigurations.demo`,
nixos `27.05.20261216.23bf3288`, host ports 18080/2525/2587/2593 per the
README quickstart, credentials `demo@mail.demo.test` /
`demo-nixemail-2026`). In-guest `stalwart --version` printed `1.4.0`,
`systemctl is-active stalwart stalwart-provision` printed `active`
twice, `ss -tlnp` showed stalwart on 25/465/587/993/8080, and the
server journal of that boot held 22 lines with no error, warning or
panic line. The store was VIRGIN: `demo.qcow2` did not exist before
this boot (the directory held only the moved-aside 0.16-era disk), so
this drill says nothing about a 1.2.x store opened by 1.4.0.

## Results

| Probe                         | Result on 1.4.0                                                                                                                                               | Baseline                                       |
| ----------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------- |
| `demo-smoke.py`               | run 1 RED on one leg, a server behavior change (below; `demo-smoke-1.4.0-run1-red.log`); script fixed, run 2 all 6 legs PASS, exit 0 (`demo-smoke-1.4.0.log`) | 1.2.4 5/5 (2026-12-14)                         |
| CardDAV suite (18 verdicts)   | three runs: 16 PASS, the single FAIL = T04.4, T04.5 1 hit (SEE-TRANSCRIPT) each time; the same request after a pause returns 3 hits                           | 17/18, FAIL = T04.4 (2026-10-19 to 2026-12-14) |
| `/metrics/prometheus` series  | 46 HELP series in the dump, one of them new (`stalwart_auth_credentials_required_total`)                                                                      | 41 in the 1.2.4 dump                           |
| InboxClean JMAP session shape | UNCHANGED: the body is line-identical to the 1.2.4 excerpt; 5/5 asserted shape checks                                                                         | 1.2.4 transcript                               |

## A server behavior change the smoke found

Leg 4 (catch-all accept) sends unauthenticated mail and, until today,
sent it without a `From` header. Since 1.3.1 the server refuses that
at DATA (this flake meets the rule with 1.4.0):

    [FAIL] catch-all accept: SMTPDataError(550, b'5.7.1 Missing author address in From header.')

Source: `crates/smtp/src/inbound/data.rs` at v1.4.0, the guard
`parsed_message.all_from().next().is_none()` inside the block for an
unauthenticated `MessageOrigin::Client` whose DMARC author domain is
empty; the string does not exist at v1.2.4. The [1.3.1] section of
the CHANGELOG (read at v1.4.0) names it: "Unauthenticated mail without a From header and without a DMARC
author domain is rejected, like mail whose From has no valid address".
The 1.3.0 and 1.3.1 releases were withdrawn upstream (1.3.2 is the
surviving 1.3), so the rule reaches this flake with 1.4.0.
Authenticated submission is not affected (leg 2 sends no `From` either
and passed in both runs).

The script now sends a valid message on leg 4 (a `From` header; the
leg still proves that any random local part is accepted) and asserts
the refusal as leg 6, transcribed from the reply above:

    [PASS] missing From refused: 550 b'5.7.1 Missing author address in From header.'

## CardDAV dialect verdict

Reproduced unchanged on 1.4.0: discovery chain, MKCOL, conditional PUT
(stale `If-Match` 412, matching 2xx), v3.0 PUT stored as VERSION 4.0,
multiget, sync-collection token advance, duplicate-UID 412,
param-filter and anyof/allof query semantics, and the known T04.4
server fact (a garbage non-vCard PUT is accepted with 201). T04.5
(EMAIL text-match) returned 1 hit at query time in all three runs, and
T04.6a a moment later already found 3 cards; the identical T04.5
request, re-issued after a pause against the run-3 book, returned
card1, card2 and card5 (`carddav-t045-requery.log`). That is the
async-ingestion latency the 2026-12-03 and 2026-12-14 drills isolated,
not a query dialect change.

## Telemetry series (1.4.0 vs 1.2.4)

The dump is taken from the `stalwart-e2e-v1` metrics subtest (the demo
VM does not expose the endpoint: `services.stalwart.settings` of
`nixosConfigurations.demo` has no `metrics` key, eval 2026-12-29). The
Prometheus text body lists only series with activity at
dump time, so a name absent from one dump is not evidence of removal:
`stalwart_auth_failed_total`, for example, is in the 1.2.4 dump and
not in this one. Two facts are solid:

- the metric CATALOG grew by exactly one type between v1.2.4 and v1.4.0
  (`TOTAL_METRIC_COUNT` 402 -> 403, `AuthCredentialsRequired`;
  `crates/trc/src/event/enums.rs`), and
- the new series is in the dump: `# HELP stalwart_auth_credentials_required_total Credentials required` (counter). The 1.4.0 CHANGELOG: "HTTP: a request without credentials is now the event `auth.credentials-required`, counted by `stalwart_auth_credentials_required_total`, instead of `auth.failed`", so `auth.failed` counts drop on upgraded hosts and an alert on that series may need its threshold re-based.

`stalwart_search_index_batch_indexed_total` ("Search index batch
written") also appears in this dump; it is catalog-older than 1.4.0
but was outside the 41 names of the 1.2.4 file.

## Session notes

- **Leave at least a second between two CardDAV runs.** The suite
  derives its address-book name from `int(time.time())`; two runs that
  start in the same second share the book, and the second one reports
  MKCOL 405 and PUT 204 for that reason alone. Seen once today before
  the recorded runs; not a server behavior.
- QEMU's host port forward still accepts TCP before the guest listener
  answers (the 2026-12-14 trap): wait for an HTTP answer, as the
  excerpt script does.
- After `poweroff` the console session ended by itself (rc 0).

## Files

- `demo-smoke-1.4.0-run1-red.log` - the first run, before the script
  fix: the catch-all leg refused with the 1.4.0 reply
- `demo-smoke-1.4.0.log` - the fixed script: 6/6 legs, exit 0
- `carddav-probe-1.4.0-trimmed.log` - verdicts of the three runs plus
  the T04.4/T04.5 evidence
- `carddav-t045-requery.log` - the T04.5 request re-issued after the
  pause (3 hits)
- `telemetry-1.4.0-series.txt` - the 46 HELP series of the 1.4.0 dump
- `jmap-session-1.4.0-excerpt.txt` - the recorded shape run (exit 0)
- `jmap_session_excerpt.py` - the re-check script (unchanged copy of
  the 2026-12-14 one; run against a booted demo VM)
