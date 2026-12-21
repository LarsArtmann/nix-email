#!/usr/bin/env python3
"""Host-side probe for Stalwart's queue query and live-delivery routes.

Modes:
  queue  GET session, POST x:QueuedMessage/query, POST x:QueuedMessage/get;
         log every request and response verbatim to --out (and raw JSON files
         next to --out if --raw-dir is given).
  live   GET /api/token/delivery then GET /api/live/delivery/<target> and log
         both exchanges (SSE body included); also usable to confirm the
         permission split between admin and demo user.

Stdlib only; talks to http://127.0.0.1:18080 (demo VM host-forwarded port).
"""
import argparse
import base64
import http.client
import json
import sys
from urllib.parse import quote, urlsplit


class Client:
    def __init__(self, host, port, out_path, raw_dir=None):
        self.host = host
        self.port = port
        self.f = open(out_path, "w")
        self.raw_dir = raw_dir

    def log(self, text=""):
        self.f.write(text + "\n")
        self.f.flush()

    def request(self, method, path, user=None, password=None, body=None, headers=None):
        hdrs = {"Host": f"{self.host}:{self.port}", "Connection": "close"}
        if user is not None:
            token = base64.b64encode(f"{user}:{password}".encode()).decode()
            hdrs["Authorization"] = f"Basic {token}"
        if headers:
            hdrs.update(headers)
        if body is not None:
            if isinstance(body, str):
                body = body.encode()
            hdrs["Content-Length"] = str(len(body))
        self.log(f"=== REQUEST {method} {path} ===")
        for k, v in hdrs.items():
            self.log(f"{k}: {v}")
        self.log("")
        if body is not None:
            self.log(body.decode("utf-8", "replace"))
            self.log("")
        conn = http.client.HTTPConnection(self.host, self.port, timeout=30)
        conn.request(method, path, body=body, headers=hdrs)
        resp = conn.getresponse()
        resp_headers = resp.getheaders()
        data = resp.read()
        conn.close()
        self.log(f"=== RESPONSE {resp.status} {resp.reason} ===")
        for k, v in resp_headers:
            self.log(f"{k}: {v}")
        self.log("")
        self.log(data.decode("utf-8", "replace"))
        self.log("")
        return resp.status, resp_headers, data

    def session(self, user, password):
        status, headers, data = self.request(
            "GET", "/.well-known/jmap", user, password
        )
        # Follow the 307 to /jmap/session if needed (http.client does not auto-follow).
        if status in (301, 302, 303, 307, 308) and headers:
            loc = dict((k.lower(), v) for k, v in headers).get("location")
            if loc:
                path = urlsplit(loc).path if loc.startswith("http") else loc
                if not path.startswith("/"):
                    path = "/" + path
                status, headers, data = self.request(
                    "GET", path, user, password
                )
        return status, json.loads(data.decode())

    def jmap_call(self, acct, user, password, method, args, call_id):
        payload = {
            "using": ["urn:ietf:params:jmap:core", "urn:stalwart:jmap"],
            "methodCalls": [[method, dict(args, accountId=acct), call_id]],
        }
        return self.request(
            "POST",
            "/jmap/",
            user,
            password,
            json.dumps(payload),
            {"Content-Type": "application/json"},
        )

    def close(self):
        self.f.close()


def raw_write(raw_dir, name, data):
    if not raw_dir:
        return
    import os

    os.makedirs(raw_dir, exist_ok=True)
    with open(os.path.join(raw_dir, name), "wb") as f:
        f.write(data if isinstance(data, bytes) else data.encode())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--mode", choices=["queue", "live"], required=True)
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--port", type=int, default=18080)
    ap.add_argument("--user", default="admin")
    ap.add_argument("--password", default="demo-admin")
    ap.add_argument("--out", required=True)
    ap.add_argument("--raw-dir")
    ap.add_argument("--target", default="nonexistent.invalid")
    ap.add_argument("--sse-timeout", default="3")
    args = ap.parse_args()

    c = Client(args.host, args.port, args.out, args.raw_dir)
    try:
        status, sess = c.session(args.user, args.password)
        acct = None
        if isinstance(sess.get("primaryAccounts"), dict):
            acct = sess["primaryAccounts"].get("urn:ietf:params:jmap:mail")
        if not acct and isinstance(sess.get("accounts"), dict) and sess["accounts"]:
            acct = next(iter(sess["accounts"].keys()))
        print(f"session status={status} accountId={acct!r}")
        if args.mode == "queue":
            q_status, _, q_body = c.jmap_call(
                acct,
                args.user,
                args.password,
                "x:QueuedMessage/query",
                {"limit": 100},
                "q0",
            )
            raw_write(args.raw_dir, "queue-query-response.json", q_body)
            try:
                parsed = json.loads(q_body.decode())
                ids = parsed["methodResponses"][0][1].get("ids", [])
            except Exception as exc:  # noqa: BLE001
                print(f"query parse error: {exc!r}")
                ids = []
            print(f"query status={q_status} ids={ids}")
            if ids:
                g_status, _, g_body = c.jmap_call(
                    acct,
                    args.user,
                    args.password,
                    "x:QueuedMessage/get",
                    {"ids": ids},
                    "g0",
                )
                raw_write(args.raw_dir, "queue-get-response.json", g_body)
                print(f"get status={g_status} bytes={len(g_body)}")
            # also ask get with no ids (all queued) and keep the response
            g2_status, _, g2_body = c.jmap_call(
                acct,
                args.user,
                args.password,
                "x:QueuedMessage/get",
                {},
                "g1",
            )
            raw_write(args.raw_dir, "queue-get-all-response.json", g2_body)
            print(f"get-all status={g2_status} bytes={len(g2_body)}")
        else:
            t_status, _, t_body = c.request(
                "GET", "/api/token/delivery", args.user, args.password
            )
            raw_write(args.raw_dir, "live-token-response.txt", t_body)
            token = t_body.decode().strip()
            print(f"token status={t_status} token={token[:20]!r}...")
            if t_status == 200 and token:
                target = quote(args.target, safe="")
                path = (
                    f"/api/live/delivery/{target}?token={quote(token, safe='')}"
                    f"&timeout={args.sse_timeout}"
                )
                d_status, _, d_body = c.request("GET", path, body=None)
                raw_write(args.raw_dir, "live-sse-response.txt", d_body)
                print(f"live status={d_status} bytes={len(d_body)}")
            else:
                print(f"live skipped: token endpoint returned {t_status}")
    finally:
        c.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
