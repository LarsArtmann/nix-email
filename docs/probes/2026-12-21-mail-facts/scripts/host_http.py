#!/usr/bin/env python3
"""Host-side HTTP endpoint for the mail-facts phase-0 probes.

Routes:
  POST /hooks/stalwart      append one raw capture file per request + index.jsonl
  GET  /ping                reachability probe (QEMU slirp host 10.0.2.2)
  GET  /files/<name>        serve a file from --files-dir to the guest
  PUT/POST /upload/<name>   save request body bytes into --uploads-dir

Stdlib only. Binds 127.0.0.1:<port>; the guest reaches it at
10.0.2.2:<port> under QEMU user-mode networking.
"""
import argparse
import datetime
import hashlib
import json
import os
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import unquote, urlsplit

LOCK = threading.Lock()
STATE = {"seq": 0}
CONFIG = {}


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt, *args):
        print("http %s %s" % (self.address_string(), fmt % args), flush=True)

    def _read_body(self):
        length = self.headers.get("Content-Length")
        if length is not None:
            return self.rfile.read(int(length))
        if (self.headers.get("Transfer-Encoding") or "").lower() == "chunked":
            chunks = []
            while True:
                line = self.rfile.readline().strip()
                size = int(line.split(b";", 1)[0], 16)
                if size == 0:
                    # consume trailers
                    while self.rfile.readline() not in (b"\r\n", b"\n", b""):
                        pass
                    break
                chunks.append(self.rfile.read(size))
                self.rfile.read(2)  # CRLF after chunk
            return b"".join(chunks)
        return b""

    def _reply(self, code, body=b"", content_type="text/plain; charset=utf-8"):
        if isinstance(body, str):
            body = body.encode()
        self.send_response(code)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if body:
            self.wfile.write(body)

    def _capture_webhook(self):
        body = self._read_body()
        now = datetime.datetime.now(datetime.timezone.utc).isoformat()
        headers = list(self.headers.items())
        request_line = self.requestline
        with LOCK:
            STATE["seq"] += 1
            seq = STATE["seq"]
            cap_dir = CONFIG["capture_dir"]
            os.makedirs(cap_dir, exist_ok=True)
            base = f"{seq:04d}"
            raw = []
            raw.append(request_line + "\r\n")
            for k, v in headers:
                raw.append(f"{k}: {v}\r\n")
            raw.append("\r\n")
            raw_bytes = "".join(raw).encode("latin-1") + body
            path = os.path.join(cap_dir, base + ".request")
            with open(path, "wb") as f:
                f.write(raw_bytes)
            # also keep the exact body separately for byte-exact HMAC work
            with open(os.path.join(cap_dir, base + ".body"), "wb") as f:
                f.write(body)
            entry = {
                "seq": seq,
                "received_at": now,
                "client": self.client_address[0] + ":" + str(self.client_address[1]),
                "request_line": request_line,
                "headers": headers,
                "body_len": len(body),
                "body_sha256": hashlib.sha256(body).hexdigest(),
                "signature": self.headers.get("X-Signature"),
                "file": os.path.basename(path),
                "body_file": base + ".body",
            }
            with open(os.path.join(cap_dir, "index.jsonl"), "a") as f:
                f.write(json.dumps(entry) + "\n")
            with open(os.path.join(cap_dir, "index.txt"), "a") as f:
                f.write(
                    f"{seq:04d} {now} {self.client_address[0]} {request_line} "
                    f"len={len(body)} X-Signature={self.headers.get('X-Signature')}\n"
                )
        print(
            f"capture {seq:04d}: {request_line} from {self.client_address[0]} "
            f"len={len(body)} X-Signature={self.headers.get('X-Signature')}",
            flush=True,
        )
        self._reply(200, '{"ok":true}\n', "application/json")

    def _serve_file(self, path):
        name = unquote(path[len("/files/") :])
        safe = os.path.normpath(name).lstrip("/")
        if safe.startswith(".."):
            self._reply(400, "bad path\n")
            return
        full = os.path.join(CONFIG["files_dir"], safe)
        if not os.path.isfile(full):
            self._reply(404, "not found\n")
            return
        with open(full, "rb") as f:
            data = f.read()
        self._reply(200, data, "application/octet-stream")

    def _save_upload(self, path):
        name = unquote(path[len("/upload/") :])
        name = os.path.basename(name)
        body = self._read_body()
        os.makedirs(CONFIG["uploads_dir"], exist_ok=True)
        full = os.path.join(CONFIG["uploads_dir"], name)
        with open(full, "wb") as f:
            f.write(body)
        print(f"upload {name}: {len(body)} bytes", flush=True)
        self._reply(200, f"saved {name} {len(body)}\n")

    def do_GET(self):
        path = urlsplit(self.path).path
        if path == "/ping":
            self._reply(200, "pong\n")
        elif path.startswith("/files/"):
            self._serve_file(path)
        elif path.startswith("/hooks/"):
            # not a webhook POST; just say ok, don't capture
            self._reply(200, "ok\n")
        else:
            self._reply(404, "not found\n")

    def do_POST(self):
        path = urlsplit(self.path).path
        if path == "/hooks/stalwart":
            self._capture_webhook()
        elif path.startswith("/upload/"):
            self._save_upload(path)
        elif path == "/hooks/":
            self._capture_webhook()
        else:
            self._read_body()
            self._reply(404, "not found\n")

    def do_PUT(self):
        path = urlsplit(self.path).path
        if path.startswith("/upload/"):
            self._save_upload(path)
        else:
            self._read_body()
            self._reply(404, "not found\n")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--bind", default="127.0.0.1")
    ap.add_argument("--port", type=int, default=8098)
    ap.add_argument("--capture-dir", required=True)
    ap.add_argument("--files-dir", required=True)
    ap.add_argument("--uploads-dir", required=True)
    args = ap.parse_args()
    for d in (args.capture_dir, args.files_dir, args.uploads_dir):
        os.makedirs(d, exist_ok=True)
    CONFIG.update(
        capture_dir=args.capture_dir,
        files_dir=args.files_dir,
        uploads_dir=args.uploads_dir,
    )
    srv = ThreadingHTTPServer((args.bind, args.port), Handler)
    print(f"listening on http://{args.bind}:{args.port}", flush=True)
    srv.serve_forever()


if __name__ == "__main__":
    main()
