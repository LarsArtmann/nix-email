#!/usr/bin/env python3
"""Copy of phase-0 SMTP sink with an added tempfail mode (T02).

Modes:
  accept   - accepts MAIL FROM / RCPT TO / DATA with 250
  reject   - rejects RCPT TO with 550 5.1.1
  tempfail - answers RCPT TO with 451 4.3.0 try again later (clean deferral)

Binds 127.0.0.1:<port>; reachable from the demo guest at 10.0.2.2:<port>.
Logs every SMTP line to <logfile>.
"""
import argparse
import datetime
import socketserver
import threading

LOCK = threading.Lock()


class Handler(socketserver.StreamRequestHandler):
    def send_line(self, line):
        self.wfile.write((line + "\r\n").encode())
        self.wfile.flush()
        with LOCK, open(self.server.logfile, "a") as f:
            f.write(f"{datetime.datetime.now(datetime.timezone.utc).isoformat()} S: {line}\n")

    def log_line(self, line):
        with LOCK, open(self.server.logfile, "a") as f:
            f.write(f"{datetime.datetime.now(datetime.timezone.utc).isoformat()} C: {line}\n")

    def handle(self):
        self.send_line("220 phase0-sink.local ESMTP phase0 sink")
        in_data = False
        while True:
            raw = self.rfile.readline()
            if not raw:
                break
            line = raw.decode("utf-8", "replace").rstrip("\r\n")
            self.log_line(line)
            if in_data:
                if line == ".":
                    in_data = False
                    self.send_line("250 2.0.0 OK: accepted by phase0 sink")
                continue
            verb = line.split(" ", 1)[0].upper()
            if verb in ("EHLO", "HELO"):
                if verb == "EHLO":
                    self.send_line("250-phase0-sink.local Hello")
                    self.send_line("250 SIZE 104857600")
                else:
                    self.send_line("250 phase0-sink.local Hello")
            elif verb == "MAIL":
                self.send_line("250 2.1.0 Sender OK")
            elif verb == "RCPT":
                if self.server.mode == "reject":
                    self.send_line("550 5.1.1 Recipient rejected by phase0 sink")
                elif self.server.mode == "tempfail":
                    self.send_line("451 4.3.0 try again later")
                else:
                    self.send_line("250 2.1.5 Recipient OK")
            elif verb == "DATA":
                self.send_line("354 End data with <CR><LF>.<CR><LF>")
                in_data = True
            elif verb == "RSET":
                self.send_line("250 2.0.0 Reset OK")
            elif verb == "NOOP":
                self.send_line("250 2.0.0 OK")
            elif verb == "QUIT":
                self.send_line("221 2.0.0 Bye")
                break
            else:
                self.send_line("502 5.5.2 Command not implemented")


class ThreadingTCPServer(socketserver.ThreadingTCPServer):
    allow_reuse_address = True
    daemon_threads = True


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--bind", default="127.0.0.1")
    ap.add_argument("--port", type=int, required=True)
    ap.add_argument("--mode", choices=["accept", "reject", "tempfail"], required=True)
    ap.add_argument("--log", required=True)
    args = ap.parse_args()
    srv = ThreadingTCPServer((args.bind, args.port), Handler)
    srv.mode = args.mode
    srv.logfile = args.log
    print(f"phase0 sink mode={args.mode} listening on {args.bind}:{args.port}", flush=True)
    srv.serve_forever()


if __name__ == "__main__":
    main()
