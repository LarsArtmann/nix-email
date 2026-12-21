#!/usr/bin/env python3
"""Host-side raw SMTP submission probe against the demo VM's 587 listener.

Records the full SMTP dialogue (every client line and server line, multiline
replies included) to a transcript file and prints the final DATA reply.

Usage:
  smtp_probe.py --name NAME --out FILE --user USER --password PASS \
      --from SENDER [--envid ID] --rcpt RECIPIENT [--orcpt ADDR] \
      [--subject SUBJECT] [--body BODY] [--no-starttls] [--port 2587]

Exit code 0 if the dialogue reached QUIT (even if the server rejected a
command); 1 on connection/TLS failure. The DATA reply is printed as:
  DATA_REPLY: <code> <text without CRLF>
"""
import argparse
import base64
import socket
import ssl
import sys


class SMTPTranscript:
    def __init__(self, host, port, out_path, starttls=True):
        self.host = host
        self.port = port
        self.out_path = out_path
        self.starttls = starttls
        self.sock = None
        self.f = open(out_path, "w")
        self.data_reply = None
        self.transcript = []

    def log(self, prefix, text):
        line = f"{prefix}{text}"
        self.transcript.append(line)
        self.f.write(line + "\n")
        self.f.flush()

    def read_reply(self):
        lines = []
        while True:
            buf = b""
            while not buf.endswith(b"\n"):
                chunk = self.sock.recv(1)
                if not chunk:
                    break
                buf += chunk
            text = buf.decode("utf-8", "replace").rstrip("\r\n")
            lines.append(text)
            self.log("S: ", text)
            if len(text) >= 4 and text[3] == " ":
                break
            if len(text) < 4:
                break
        return lines

    def send(self, line):
        self.log("C: ", line)
        self.sock.sendall((line + "\r\n").encode())

    def command(self, line):
        self.send(line)
        return self.read_reply()

    def connect(self):
        self.sock = socket.create_connection((self.host, self.port), timeout=30)
        self.sock.settimeout(30)
        return self.read_reply()

    def starttls_upgrade(self):
        ctx = ssl.create_default_context()
        ctx.check_hostname = False
        ctx.verify_mode = ssl.CERT_NONE
        self.sock = ctx.wrap_socket(self.sock, server_hostname=self.host)
        self.sock.settimeout(30)

    def auth_plain(self, user, password):
        token = base64.b64encode(f"\0{user}\0{password}".encode()).decode()
        return self.command(f"AUTH PLAIN {token}")

    def close(self):
        try:
            self.sock.close()
        finally:
            self.f.close()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--name", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--port", type=int, default=2587)
    ap.add_argument("--user", required=True)
    ap.add_argument("--password", required=True)
    ap.add_argument("--from", dest="mail_from", required=True)
    ap.add_argument("--envid")
    ap.add_argument("--rcpt", required=True)
    ap.add_argument("--orcpt")
    ap.add_argument("--subject", default="phase0 probe")
    ap.add_argument("--body", default="phase0 probe body")
    ap.add_argument("--message-file")
    ap.add_argument("--no-starttls", action="store_true")
    ap.add_argument("--no-auth", action="store_true")
    args = ap.parse_args()

    s = SMTPTranscript(args.host, args.port, args.out, starttls=not args.no_starttls)
    s.log("#", f" phase0 SMTP probe {args.name}")
    try:
        s.log("#", f" target {args.host}:{args.port} user={args.user} from={args.mail_from} rcpt={args.rcpt}")
        s.connect()
        s.command("EHLO phase0.probe")
        if not args.no_starttls:
            s.command("STARTTLS")
            s.starttls_upgrade()
            s.command("EHLO phase0.probe")
        if not args.no_auth:
            s.auth_plain(args.user, args.password)
        mail_cmd = f"MAIL FROM:<{args.mail_from}>"
        if args.envid:
            mail_cmd += f" ENVID={args.envid}"
        s.command(mail_cmd)
        rcpt_cmd = f"RCPT TO:<{args.rcpt}>"
        if args.orcpt:
            rcpt_cmd += f" ORCPT=rfc822;{args.orcpt}"
        s.command(rcpt_cmd)
        s.command("DATA")
        if args.message_file:
            with open(args.message_file, "rb") as mf:
                raw_msg = mf.read()
            raw_msg = raw_msg.replace(b"\r\n", b"\n").replace(b"\n", b"\r\n")
            if not raw_msg.endswith(b"\r\n"):
                raw_msg += b"\r\n"
            msg_bytes = raw_msg + b".\r\n"
        else:
            msg_bytes = (
                f"From: <{args.mail_from}>\r\n"
                f"To: <{args.rcpt}>\r\n"
                f"Subject: {args.subject}\r\n"
                f"Message-ID: <phase0-{args.name}@mail.demo.test>\r\n"
                f"\r\n"
                f"{args.body}\r\n"
                f".\r\n"
            ).encode()
        for part in msg_bytes.decode("utf-8", "replace").split("\r\n"):
            s.log("C> ", part)
        s.sock.sendall(msg_bytes)
        reply = s.read_reply()
        s.data_reply = reply
        s.command("QUIT")
    except Exception as exc:  # noqa: BLE001
        s.log("#ERROR ", repr(exc))
        s.close()
        print(f"DATA_REPLY: ERROR {exc!r}")
        return 1
    s.close()
    if s.data_reply:
        text = " ".join(s.data_reply)
        code = s.data_reply[-1][:3] if s.data_reply else ""
        print(f"DATA_REPLY: {code} {text}")
    else:
        print("DATA_REPLY: NONE")
    return 0


if __name__ == "__main__":
    sys.exit(main())
