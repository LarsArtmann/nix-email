# Demo VM smoke, CardDAV probe, telemetry dump and JMAP shape on Stalwart 1.2.4 (2026-12-14)

The human-facing contract re-taken on the advanced vendor train: the
`scripts/demo-smoke.py` five-leg smoke, the unmodified 2026-10-19 CardDAV
suite (twice), the `/metrics/prometheus` series inventory, and the
InboxClean JMAP session shape, all against the wrapper default
(**stalwart 1.2.4** + webui 2.2.0, demo VM on `nixosConfigurations.demo`,
nixos `27.05.20261201.c555305`, host ports 18080/2525/2587/2593 per the
README quickstart, credentials `demo@mail.demo.test` /
`demo-nixemail-2026`). In-guest `stalwart --version` printed `1.2.4`,
`systemctl is-active stalwart stalwart-provision` printed `active`
twice, and `ss -tlnp` showed stalwart on 25/465/587/993/8080.

## Results

| Probe                         | Result on 1.2.4                                                                                                | Baseline                                   |
| ----------------------------- | -------------------------------------------------------------------------------------------------------------- | ------------------------------------------ |
| `demo-smoke.py` (5 legs)      | all PASS, exit 0 (log: `demo-smoke-1.2.4.log`)                                                                 | 1.2.2 5/5 (2026-12-03)                     |
| CardDAV suite (18 verdicts)   | run 1: 17 PASS-tally, same single FAIL (T04.4), T04.5 PASS with 2 hits; run 2: T04.5 1 hit (SEE-TRANSCRIPT)    | 17/18, FAIL = T04.4 (2026-10-19/28, 1.2.2) |
| `/metrics/prometheus` series  | 41 HELP series, identical names to the 1.2.2 dump                                                              | 41 HELP series (1.2.2), 37 (0.16.x)        |
| InboxClean JMAP session shape | UNCHANGED: redirect chain, capability URNs, account id, the six numeric core limits; 5/5 asserted shape checks | 1.2.2 transcript                           |

## CardDAV dialect verdict

The dialect is reproduced unchanged on 1.2.4: discovery chain, MKCOL,
conditional PUT (If-Match stale 412 / matching 2xx), v3.0 PUT converted
to stored VERSION 4.0, multiget, sync-collection token advance,
duplicate-UID 412, param-filter/anyof-allof query semantics, and the
known T04.4 server fact (a garbage non-vCard PUT is accepted with 201
instead of a 4xx). T04.5 (addressbook-query EMAIL text-match) PASSed
with the baseline 2 hits in run 1, right after boot; the immediate
re-run returned 1 hit, the same async-ingestion latency the 2026-12-03
probe isolated (`async-ingestion-race-excerpt.log` there): a card
written milliseconds earlier is not yet in the search index. Not a
query dialect change.

## Telemetry series diff (1.2.4 vs 1.2.2)

None: 41 series with identical names, and the six HELP texts the 1.2.2
dump recorded are unchanged (`telemetry-1.2.4-series.txt`). The dump was
taken from the `stalwart-e2e-v1` metrics subtest of the 2026-12-14 run
(the demo VM does not expose the endpoint: `metrics.enable` is off in
the demo contract).

## JMAP session shape (InboxClean contract)

`jmap_session_excerpt.py` in this directory is now the one-command
re-check (stdlib only; asserts the stable shape, prints additive
capabilities). On 1.2.4: `/.well-known/jmap` 307 -> `/jmap/session`,
basic auth by synthesized address, `accountId` `"c"`, anonymous session
200 with empty `primaryAccounts`/`accounts`, `Mailbox/query` and
`Email/query` answer with `queryState` + `canCalculateChanges: true`,
core limits `maxCallsInRequest` 16 / `maxObjectsInGet|Set` 500 / upload
50 MB / request 10 MB / 4 concurrent. `primaryAccounts` keys, server
capabilities and both URLs are line-identical to the 1.2.2 excerpt. The
1.2.4 excerpt also prints `collationAlgorithms` (`i;ascii-numeric`,
`i;ascii-casemap`, `i;unicode-casemap`); the 1.2.2 excerpt did not
record that field, so it is "not captured then", not "new now".

## Session notes (two traps hit, both tooling)

- **QEMU's host port forward accepts TCP before the guest listener is
  up.** A `wait_for_open_port`-style TCP probe on 18080 succeeds while
  the VM is still booting; the next HTTP request is reset and console
  commands typed that early vanish. Wait for an HTTP answer (the
  excerpt script retries its first request for this reason).
- The first JMAP attempt of the day returned HTTP 400 because the
  request omitted the per-call ids of `methodCalls` (a bug in the new
  script, fixed before the recorded run); the 400 never came from a
  server change.
- After `poweroff` the demo console session used to idle to its
  timeout: the `cat` feeder stays blocked on the FIFO while the holder
  lives, and a session that idles that long can kill the NEXT session's
  VM with its late orphan sweep. `scripts/demo-console.sh` drops the
  holder once QEMU is gone (2026-12-14; live-tested: the session ended
  by itself 15 s after `poweroff`, rc 0).

## Files

- `demo-smoke-1.2.4.log` - the five-leg smoke, exit code 0
- `carddav-probe-1.2.4-trimmed.log` - run 1 verdicts + T04.4/T04.5
  evidence, run 2 corroboration
- `telemetry-1.2.4-series.txt` - 41 HELP series, diff note vs 1.2.2
- `jmap-session-1.2.4-excerpt.txt` - the recorded shape run (exit 0)
- `jmap_session_excerpt.py` - the re-check script (run against a
  booted demo VM; exit 0 = asserted shape holds)
