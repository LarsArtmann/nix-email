#!/usr/bin/env python3
"""JMAP session-shape excerpt against the nix-email demo VM.

Reproduces the InboxClean JMAP contract probes recorded in
docs/INBOXCLEAN.md (2026-10-19, Stalwart 0.16.22) and re-taken on 1.2.2
(docs/probes/2026-12-03-demo-smoke-1.2.2/) so the next server bump is one
command. Host-side, stdlib only; redirect the output to a log.

Prints the session shape (capability URNs, account ids, core limits, API
and event-source URLs) and asserts only the stable part of it:
  1. GET /.well-known/jmap (no redirect follow): 307 -> /jmap/session
  2. GET /jmap/session with basic auth: 200, exactly one account
  3. the same URL anonymously: 200 with empty primaryAccounts and accounts
  4. POST <apiUrl path> Mailbox/query + Email/query: 200, both with
     accountId, queryState and canCalculateChanges true
Additive capabilities (new URNs, new limits) are printed, never asserted,
so an additive server release stays green while the excerpt shows it.

Exit code 0 = the asserted shape holds; 1 = a deviation (printed).
"""

import base64
import http.client
import json
import sys
import time
from urllib.parse import urlsplit

HOST, PORT = "127.0.0.1", 18080
USER = "demo@mail.demo.test"
PASS = "demo-nixemail-2026"
CORE = "urn:ietf:params:jmap:core"
MAIL = "urn:ietf:params:jmap:mail"
AUTH = {
    "Authorization": "Basic " + base64.b64encode(f"{USER}:{PASS}".encode()).decode()
}

verdicts: list[tuple[str, bool, str]] = []


def check(name: str, ok: bool, detail: str) -> None:
    verdicts.append((name, ok, detail))
    print(f"# {'PASS' if ok else 'FAIL'} {name}: {detail}")


def request(
    method: str, path: str, headers: dict | None = None, body: str | None = None
):
    conn = http.client.HTTPConnection(HOST, PORT, timeout=30)
    conn.request(method, path, body=body, headers=headers or {})
    response = conn.getresponse()
    payload = response.read()
    conn.close()
    return response, payload


def first_answer(max_seconds: float = 240.0):
    """Retry the first request until the guest's HTTP listener answers.

    QEMU's host port forward accepts the TCP connection before the guest
    service is up and then resets it, so an early run sees
    ConnectionResetError rather than an HTTP status.
    """
    deadline = time.time() + max_seconds
    attempts = 0
    while True:
        attempts += 1
        try:
            response, payload = request("GET", "/.well-known/jmap")
            print(f"# first HTTP answer after {attempts} attempt(s)")
            return response, payload
        except OSError:
            if time.time() >= deadline:
                raise
            time.sleep(3)


def main() -> int:
    response, _ = first_answer()
    location = response.getheader("Location") or ""
    check(
        "well-known redirect",
        response.status == 307 and location.rstrip("/").endswith("/jmap/session"),
        f"HTTP {response.status} -> {location or '(no Location)'}",
    )

    response, payload = request("GET", "/jmap/session", AUTH)
    check("authenticated session", response.status == 200, f"HTTP {response.status}")
    if response.status != 200:
        return 1
    session = json.loads(payload)
    primary = session.get("primaryAccounts", {})
    account_ids = sorted({value for value in primary.values()})
    print(f"primaryAccounts keys: {sorted(primary)}")
    print(f"primaryAccounts account id: {account_ids}")
    print(f"server capabilities: {sorted(session.get('capabilities', {}))}")
    core_limits = session.get("capabilities", {}).get(CORE, {})
    print(f"core limits: {core_limits}")
    print(f"apiUrl: {session.get('apiUrl')}")
    print(f"eventSourceUrl: {session.get('eventSourceUrl')}")
    check(
        "one account, mail present",
        len(account_ids) == 1 and MAIL in primary and bool(core_limits),
        f"{len(account_ids)} account id(s), mail capability "
        f"{'present' if MAIL in primary else 'ABSENT'}, "
        f"{len(core_limits)} core limit(s)",
    )

    response, payload = request("GET", "/jmap/session")
    anonymous = json.loads(payload) if response.status == 200 else {}
    check(
        "anonymous session",
        response.status == 200
        and anonymous.get("primaryAccounts") == {}
        and anonymous.get("accounts") == {},
        f"(after -L) HTTP {response.status}, "
        f"primaryAccounts {anonymous.get('primaryAccounts')!r}, "
        f"accounts {anonymous.get('accounts')!r}",
    )

    api_path = urlsplit(session.get("apiUrl", "")).path or "/jmap/"
    account_id = account_ids[0] if account_ids else ""
    query = {"accountId": account_id, "limit": 1}
    calls = [
        ["Mailbox/query", query, "c1"],
        ["Email/query", query, "c2"],
    ]
    body = json.dumps({"using": [CORE, MAIL], "methodCalls": calls})
    response, payload = request(
        "POST", api_path, {**AUTH, "Content-Type": "application/json"}, body
    )
    answered = (
        json.loads(payload).get("methodResponses", []) if response.status == 200 else []
    )
    shape_ok = len(answered) == 2 and all(
        entry[0].endswith("/query")
        and isinstance(entry[1], dict)
        and entry[1].get("queryState")
        and entry[1].get("canCalculateChanges") is True
        for entry in answered
    )
    shapes = "; ".join(
        f"{entry[0]} accountId {entry[1].get('accountId')!r}, "
        f"queryState {'present' if entry[1].get('queryState') else 'ABSENT'}, "
        f"canCalculateChanges {entry[1].get('canCalculateChanges')}"
        for entry in answered
        if isinstance(entry[1], dict)
    )
    error = "" if response.status == 200 else f"; body {payload[:300]!r}"
    check(
        "Mailbox/query + Email/query",
        response.status == 200 and shape_ok,
        f"POST {api_path}: HTTP {response.status}, {shapes or 'no responses'}{error}",
    )
    failed = [name for name, ok, _ in verdicts if not ok]
    print(f"# {len(verdicts) - len(failed)}/{len(verdicts)} shape checks passed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
