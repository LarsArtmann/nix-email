#!/usr/bin/env python3
"""Generate the throwaway runtime plan files for the phase-0 probes."""
import json
import os

OUT = "/home/lars/.cache/mail-facts-phase0/plans"
os.makedirs(OUT, exist_ok=True)

KEY = "phase0-throwaway-demo-hmac-key-2026-12-21"
WEBHOOK_URL = "http://10.0.2.2:18098/hooks/stalwart"

EVENTS = [
    "queue.message-queued",
    "queue.authenticated-message-queued",
    "queue.dsn-queued",
    "queue.rescheduled",
    "delivery.attempt-start",
    "delivery.delivered",
    "delivery.completed",
    "delivery.failed",
    "delivery.rcpt-to-rejected",
    "delivery.rcpt-to-failed",
    "delivery.message-rejected",
    "delivery.dsn-success",
    "delivery.dsn-temp-fail",
    "delivery.dsn-perm-fail",
    "delivery.double-bounce",
    "message-ingest.ham",
    "message-ingest.spam",
    "message-ingest.error",
    "message-ingest.duplicate",
]
assert len(EVENTS) == 19

webhook_plan = [
    {
        "@type": "create",
        "object": "WebHook",
        "value": {
            "phase0-webhook": {
                "@type": "WebHook",
                "enable": True,
                "level": "debug",
                "lossy": False,
                "throttle": 1000,
                "discardAfter": 600000,
                "timeout": 5000,
                "url": WEBHOOK_URL,
                "allowInvalidCerts": False,
                "httpAuth": {"@type": "Unauthenticated"},
                "httpHeaders": {},
                "eventsPolicy": "include",
                "events": {ev: True for ev in EVENTS},
                "signatureKey": {"@type": "Value", "secret": KEY},
            }
        },
    },
    {
        "@type": "create",
        "object": "MtaRoute",
        "value": {
            "phase0-accept": {
                "@type": "Relay",
                "name": "phase0-accept",
                "description": "phase0 accept sink",
                "host": "10.0.2.2",
                "port": 8025,
                "protocol": "smtp",
                "allowInvalidCerts": False,
                "implicitTls": False,
                "auth": {"@type": "None"},
                "tlsSettings": {"@type": "Default"},
            },
            "phase0-reject": {
                "@type": "Relay",
                "name": "phase0-reject",
                "description": "phase0 reject sink",
                "host": "10.0.2.2",
                "port": 8027,
                "protocol": "smtp",
                "allowInvalidCerts": False,
                "implicitTls": False,
                "auth": {"@type": "None"},
                "tlsSettings": {"@type": "Default"},
            },
            "phase0-defer": {
                "@type": "Relay",
                "name": "phase0-defer",
                "description": "phase0 closed port for deferral",
                "host": "10.0.2.2",
                "port": 8099,
                "protocol": "smtp",
                "allowInvalidCerts": False,
                "implicitTls": False,
                "auth": {"@type": "None"},
                "tlsSettings": {"@type": "Default"},
            },
        },
    },
    {
        "@type": "update",
        "object": "MtaOutboundStrategy",
        "value": {
            "route": {
                "match": {
                    "0": {
                        "if": "is_local_domain(rcpt_domain)",
                        "then": "'local'",
                    },
                    "1": {
                        "if": "rcpt_domain == 'accept.route.test'",
                        "then": "'phase0-accept'",
                    },
                    "2": {
                        "if": "rcpt_domain == 'reject.route.test'",
                        "then": "'phase0-reject'",
                    },
                    "3": {
                        "if": "rcpt_domain == 'defer.route.test'",
                        "then": "'phase0-defer'",
                    },
                },
                "else": "'mx'",
            }
        },
    },
    {
        "@type": "create",
        "object": "Action",
        "value": {"phase0-reload-webhook": {"@type": "ReloadSettings"}},
    },
]

sieve_plan = [
    {
        "@type": "create",
        "object": "SieveSystemScript",
        "value": {
            "phase0-discard": {
                "name": "phase0-discard",
                "description": "phase0 discard probe",
                "isActive": True,
                "contents": "discard;",
            }
        },
    },
    {
        "@type": "update",
        "object": "MtaStageData",
        "value": {"script": {"else": "'phase0-discard'"}},
    },
    {
        "@type": "create",
        "object": "Action",
        "value": {"phase0-reload-sieve": {"@type": "ReloadSettings"}},
    },
]

sieve_revert_plan = [
    {
        "@type": "update",
        "object": "MtaStageData",
        "value": {"script": {"else": "false"}},
    },
    {
        "@type": "create",
        "object": "Action",
        "value": {"phase0-reload-sieve-off": {"@type": "ReloadSettings"}},
    },
]

report_plan = [
    {
        "@type": "update",
        "object": "ReportSettings",
        "value": {
            "inboundReportForwarding": False,
            "inboundReportAddresses": {
                "postmaster@*": True,
                "reports@mail.demo.test": True,
            },
        },
    },
    {
        "@type": "create",
        "object": "Action",
        "value": {"phase0-reload-report": {"@type": "ReloadSettings"}},
    },
]

for name, ops in [
    ("webhook-plan.ndjson", webhook_plan),
    ("sieve-plan.ndjson", sieve_plan),
    ("sieve-revert-plan.ndjson", sieve_revert_plan),
    ("report-plan.ndjson", report_plan),
]:
    with open(os.path.join(OUT, name), "w") as f:
        for op in ops:
            f.write(json.dumps(op, separators=(",", ":")) + "\n")
    print("wrote", os.path.join(OUT, name))
print("webhook key:", KEY)
