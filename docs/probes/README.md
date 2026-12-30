# Probe transcripts: the evidence directory

Every behavioural claim in this repository that could not be settled by
reading the pinned source lives here as a directory of raw logs, JSON
dumps and a `README.md` that states what was run, against which pin, and
what it proved. Citations elsewhere (`README.md`, the ledger,
`docs/INBOXCLEAN.md`, `docs/MONITORING.md`) point at these paths.

Rules for adding a probe: one directory named `<YYYY-MM-DD>-<slug>`,
a `README.md` that names the pin, the exact commands and the verdict, and
the raw artifacts beside it unedited. A probe directory without a README
is a finding, not a convention.

| Directory                                    | Date       | Pin     | What it proves                                                                                                                                                                                            |
| -------------------------------------------- | ---------- | ------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `2026-10-05-jmap-demo-vm/`                   | 2026-10-05 | 0.15.5  | JMAP session, mailbox and push shapes from the host over the 18080 forward                                                                                                                                |
| `2026-10-17-quota-journal-silence/`          | 2026-10-17 | 0.16.22 | Over-quota delivery is SMTP-accepted, absent from IMAP, and silent in the journal (three boots)                                                                                                           |
| `2026-10-18-demo-smoke-backup/`              | 2026-10-18 | 0.16.22 | Demo smoke plus the 0.16 backup-story proof, with an EventSource probe                                                                                                                                    |
| `2026-10-19-carddav-demo-vm/`                | 2026-10-19 | 0.16.22 | CardDAV drill: 10k-card benchmark verdict (close, do not file upstream) and E2E shape                                                                                                                     |
| `2026-10-26-es-ping/`                        | 2026-10-26 | 0.16.22 | The JMAP EventSource `ping` parameter matrix, mode by mode                                                                                                                                                |
| `2026-10-28-carddav-01626/`                  | 2026-10-28 | 0.16.26 | CardDAV re-baseline after the pin advance, with a probe-port diff                                                                                                                                         |
| `2026-10-29-caldav-01626/`                   | 2026-10-29 | 0.16.26 | CalDAV discovery and query behaviour (the gate artifact for the single-truth decision)                                                                                                                    |
| `2026-10-31-demo-smoke-01626/`               | 2026-10-31 | 0.16.26 | Fresh demo-VM smoke: anonymous JMAP, submission to IMAPS round-trip, catch-all                                                                                                                            |
| `2026-10-31-dnsmasq-forward/`                | 2026-10-31 | in-test | Why `10.0.2.3` is a blackhole in multi-node test VMs and a live forward in demos                                                                                                                          |
| `2026-11-01_demo-smoke-tooling/`             | 2026-11-01 | 0.16.26 | The one-command smoke (`demo-console.sh` + `demo-smoke.py`) and the FIFO console                                                                                                                          |
| `2026-12-03/`                                | 2026-12-03 | CI      | The flood-limiter minute boundary and the parsedmarc IP-database cache transcripts behind that day's fixes                                                                                                |
| `2026-12-03-demo-smoke-1.2.2/`               | 2026-12-03 | 1.2.2   | First 1.x runtime evidence: five-leg smoke, CardDAV suite, telemetry series, JMAP session shape                                                                                                           |
| `2026-12-14-demo-smoke-1.2.4/`               | 2026-12-14 | 1.2.4   | The human-facing contract re-taken on the advanced vendor train (CardDAV dialect unchanged, 41 series)                                                                                                    |
| `2026-12-14-migrate-1x-rehearsal-1.2.4/`     | 2026-12-14 | 1.2.4   | The migration rehearsal with stalwart-migrate 1.1.0: tool and server pairing, role-permission one-shot on a migrated store                                                                                |
| `2026-12-21-mail-facts/`                     | 2026-12-21 | 1.2.4   | What a message reports about itself: four submission replies, signed webhook batches, the queue read, the sender check, one queue id in three spellings                                                   |
| `2026-12-28-demo-smoke-1.4.0/`               | 2026-12-28 | 1.4.0   | The human-facing contract on the advanced vendor train: demo smoke, CardDAV suite, telemetry series, JMAP session shape                                                                                   |
| `2026-12-28-migrate-1x-rehearsal-1.4.0/`     | 2026-12-28 | 1.4.0   | The migration rehearsal with stalwart-migrate 1.2.0 on a 1.4.0 server, role-permission one-shot included                                                                                                  |
| `2026-12-30-ci-interrupted-apply/`           | 2026-12-30 | 1.4.0   | A provision apply killed mid-flight on CI: the next apply converged once and failed once (a race the test no longer has)                                                                                  |
| `2026-12-30-inplace-upgrade-1.2.4-to-1.4.0/` | 2026-12-30 | 1.4.0   | The in-place upgrade rehearsal on CI: a store 1.2.4 wrote opens in 1.4.0 after a generation switch; the password, a stored mail, the plan apply and the role-permission one-shot are proven on that store |

Adding a row here is cheap; a transcript whose verdict lives only in a
status report is one archive move away from being unfindable.
