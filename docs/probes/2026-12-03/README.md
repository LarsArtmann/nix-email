# 2026-12-03 evidence set: flood-limiter minute boundary + parsedmarc IP-DB cache

Two host/CI-derived proofs behind the 2026-12-03 fixes. Facts live in the
README ledger ("Stalwart 1.x": clock-aligned rate windows; parsedmarc
section: the IP-database cache dir); this directory holds the transcripts.

## 1. Flood-limiter subtest red on CI (run 47112189601)

Files: `flood-limiter-ci-47112189601-trimmed.log` (the failing run),
`flood-limiter-local-fixed-excerpts.log` (both local runs after the fix,
`stalwart-e2e-v1` and `stalwart-e2e`, EXIT 0 each).

| Observation                                                  | Value                                                                            |
| ------------------------------------------------------------ | -------------------------------------------------------------------------------- |
| Driver t0 (the `[0.01s] flood: starting vm` line)            | 13:09:09.69 UTC                                                                  |
| Burst (10 connections, 3 banners + 7 HANGUPs) at `[409.48s]` | 13:15:59.16                                                                      |
| Probe at `[411.66s]`                                         | 13:16:01.34 - a banner, so the limiter had refilled                              |
| `stalwart_smtp_rate_limit_exceeded_total`                    | 7 (the burst tripped exactly 7 of 10)                                            |
| Park step after the fix (`date +%S` was 45 -> slept 15 s)    | burst and probe share one wall-clock minute; 3 banners + 7 HANGUPs, probe HANGUP |

Reading the CI log: GitHub stamps each line with its FLUSH time, and output
arrives in batches; only a batch that provably streams in real time (the
flood subtest batch: 2.16 s of driver time across 2.18 s of stamp time) can
be mapped onto the wall clock. `stalwart-e2e` and `stalwart-e2e-v1` share
the `vm-test-run-stalwart-e2e>` prefix in the CI log; match a batch by
`t0 + driver time` before trusting it.

## 2. parsedmarc IP-database cache under the unit sandbox (host)

File: `parsedmarc-ipdb-cache-host-reproduction.log` (command shape and the
three outcomes). The unit as it was (DynamicUser, StateDirectory,
ProtectHome, ProtectSystem=strict) has no `HOME` and no `XDG_CACHE_HOME`;
its passwd home is `/`; parsedmarc 11.3.0 therefore picks
`/.cache/parsedmarc`, cannot create it, warns, and uses a per-run temp
directory. `CacheDirectory=` alone does not export `XDG_CACHE_HOME` on this
systemd; `CacheDirectory=` plus the variable fixes it (mode 0700, writable).
