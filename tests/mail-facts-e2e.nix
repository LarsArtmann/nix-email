# mail-facts e2e (honest e-mail tracking, plan task T08, 2026-12-23): the
# wrapper's receiver MODULE against a STUB receiver, on the wrapper
# default server (the only line on which the webhook tracer may be
# enabled: 1.x - 1.4.0 since 2026-12-28, 1.2.4 before).
#
# WHY A STUB. The real service lives in the private repository
# `mail-facts`; this flake is public and never fetches it. The stub
# mirrors the invocation contract (modules/delivery-facts-contract.nix:
# `serve`, the five environment names, sd_notify READY) and does the one
# thing the wire proof needs: it verifies each batch's X-Signature
# (HMAC-SHA256, base64, over the raw body) with the SAME file the server
# signed with, appends every accepted event to
# /var/lib/mail-facts/events.ndjson and every refused batch to
# rejected.ndjson. The real service replaces it when a consumer supplies
# the package; the module does not change.
#
# Subtests:
#   1. Receiver: the unit starts against the stub under the hardened unit
#      (Type=notify), on the contract's loopback port and route, as the
#      service user, over a state directory tmpfiles created at boot
#   2. Tracer follows the module: the stored WebHook row is enabled and
#      points at the receiver (store read-back)
#   3. THE WIRE PROOF: an authenticated submission reaches the receiver
#      as a signed batch - queued and ingested events of ONE queue id
#      (the hex reply id equals data.queueId as a decimal), every line
#      signature-verified, nothing rejected. This closes the loopback
#      question of the tracer's `port` option: the webhook client is a
#      plain HTTP client, the SMTP loopback refusal does not apply
#   3b. The sequence: one local delivery yields EXACTLY five events at
#      the receiver, in a pinned order (a fact, not a smoke signal)
#   4. The verifier DISCRIMINATES: an unsigned POST is refused with 401
#      and recorded (so the verified lines of subtest 3 mean something)
#   5. Journal hygiene: no "Webhook collector error" and no "Telemetry
#      events dropped" while the receiver is up
{pkgs, ...}: let
  common = import ./common.nix;
  testPass = "testpass-x7Kk-9mQw";
  cli = pkgs.stalwart-cli;

  # The stub receiver: the invocation contract, HMAC verification, two
  # append-only files. No `${` in the python (Nix interpolation).
  stubReceiver = pkgs.writers.writePython3Bin "mail-facts" {} ''
    import base64
    import hashlib
    import hmac
    import json
    import os
    import socket
    import sys
    from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

    ADDR = os.environ["MAIL_FACTS_ADDR"]
    HOOK_PATH = os.environ["MAIL_FACTS_HOOK_PATH"]
    KEY_FILE = os.environ["MAIL_FACTS_SIGNING_KEY_FILE"]
    STATE_DIR = os.environ["MAIL_FACTS_STATE_DIR"]
    EVENTS = os.path.join(STATE_DIR, "events.ndjson")
    REJECTED = os.path.join(STATE_DIR, "rejected.ndjson")
    MAX_BODY = 16 * 1024 * 1024


    def append(path, record):
        with open(path, "a", encoding="utf-8") as handle:
            handle.write(json.dumps(record, sort_keys=True) + "\n")


    def notify_ready():
        notify_socket = os.environ.get("NOTIFY_SOCKET")
        if not notify_socket:
            return
        if notify_socket.startswith("@"):
            notify_socket = "\0" + notify_socket[1:]
        with socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM) as sock:
            sock.connect(notify_socket)
            sock.sendall(b"READY=1")


    class Handler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, fmt, *args):
            pass

        def send_body(self, status, body):
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self):
            if self.path == "/healthz":
                self.send_body(200, b'{"status":"ok"}')
            else:
                self.send_body(404, b'{"error":"not found"}')

        def do_POST(self):
            length = int(self.headers.get("Content-Length") or 0)
            if length > MAX_BODY:
                self.send_body(413, b'{"error":"too large"}')
                return
            body = self.rfile.read(length) if length else b""
            if self.path != HOOK_PATH:
                append(REJECTED, {"reason": "unknown path", "path": self.path})
                self.send_body(404, b'{"error":"not found"}')
                return
            with open(KEY_FILE, "rb") as handle:
                key = handle.read().strip()
            expected = base64.b64encode(
                hmac.new(key, body, hashlib.sha256).digest()
            ).decode()
            presented = self.headers.get("X-Signature") or ""
            if not presented or not hmac.compare_digest(presented, expected):
                append(
                    REJECTED,
                    {"reason": "bad signature", "presented": presented[:16]},
                )
                self.send_body(401, b'{"error":"bad signature"}')
                return
            batch = json.loads(body)
            events = batch.get("events", [])
            for event in events:
                data = event.get("data") or {}
                append(
                    EVENTS,
                    {
                        "signature": "verified",
                        "id": event.get("id"),
                        "type": event.get("type"),
                        "queueId": data.get("queueId"),
                        "data": data,
                    },
                )
            self.send_body(200, json.dumps({"accepted": len(events)}).encode())


    def main():
        host, _, port = ADDR.rpartition(":")
        server = ThreadingHTTPServer((host, int(port)), Handler)
        notify_ready()
        server.serve_forever()
        return 0


    if __name__ == "__main__":
        sys.exit(main())
  '';
in
  pkgs.testers.runNixOSTest {
    name = "mail-facts-e2e";

    defaults = common.v2CpuPatches;

    nodes.machine = {...}: {
      imports = [
        ../modules/mail-server.nix
        ../modules/mail-facts.nix
        common.dnslessVmPatches
        common.testAdminSecretModule
        common.testWebhookKeyModule
      ];

      system.stateVersion = "26.05";

      services = {
        mail-server = {
          enable = true;
          # hostname IS the provisioned mail domain: account addresses
          # synthesize as <name>@<hostname> (the stalwart-e2e lesson).
          hostname = "facts.test";
          admin.secretFile = "/etc/test-admin-secret";
        };

        stalwart.provision.objects.Account = {
          reconcile = true;
          match = ["name"];
          objects.user1 = {
            "@type" = "User";
            name = "user1";
            domainId = "#domain";
            roles."@type" = "User";
            credentials = [
              {
                "@type" = "Password";
                secret = testPass;
              }
            ];
          };
        };

        # THE MODULE UNDER TEST: enabled with a consumer-supplied package.
        mail-facts = {
          enable = true;
          package = stubReceiver;
          secretFile = "/etc/test-webhook-key";
        };
      };

      environment.systemPackages = [
        pkgs.swaks
        pkgs.curl
        pkgs.jq
      ];

      virtualisation.memorySize = 1536;
    };

    testScript = ''
      import re
      import time

      machine.wait_for_unit("mail-facts.service", timeout=120)
      machine.wait_for_open_port(8098, timeout=30)

      with subtest("receiver: the unit starts against the stub on the contract's port and route"):
          machine.succeed(
              "curl -fsS http://127.0.0.1:8098/healthz -o /tmp/health.json"
          )
          machine.succeed("cat /tmp/health.json >&2")
          machine.succeed("jq -e '.status == \"ok\"' /tmp/health.json > /dev/null")
          machine.succeed(
              "systemctl show -p User -p DynamicUser -p Type mail-facts.service"
              " > /tmp/unit-show.txt"
          )
          machine.succeed("cat /tmp/unit-show.txt >&2")
          machine.succeed("grep -q '^User=mail-facts$' /tmp/unit-show.txt")
          machine.succeed("grep -q '^DynamicUser=no$' /tmp/unit-show.txt")
          machine.succeed("grep -q '^Type=notify$' /tmp/unit-show.txt")
          # tmpfiles created the state directory at boot, for the service user.
          machine.succeed(
              "stat -c '%U:%G %a' /var/lib/mail-facts > /tmp/state-stat.txt"
          )
          machine.succeed("cat /tmp/state-stat.txt >&2")
          machine.succeed("grep -q '^mail-facts:mail-facts 700$' /tmp/state-stat.txt")

      machine.wait_for_unit("stalwart.service", timeout=180)
      machine.wait_for_open_port(8080, timeout=60)
      # The declarative plan applies via the boot-time stalwart-provision
      # oneshot: wait for it to FINISH (a failed apply raises here), dump
      # its journal, and re-wait for the mail ports - the unit restarts
      # the server after a successful apply, so they flap.
      machine.wait_for_unit("stalwart-provision.service", timeout=240)
      machine.succeed(
          "journalctl -u stalwart-provision -b 0 -o cat > /tmp/provision.log"
      )
      machine.succeed("cat /tmp/provision.log >&2")
      machine.wait_for_open_port(25, timeout=120)
      machine.wait_for_open_port(587, timeout=60)

      with subtest("tracer follows the module: the stored webhook is enabled and points at the receiver"):
          machine.succeed(
              "STALWART_URL=http://127.0.0.1:8080 STALWART_USER=admin "
              "STALWART_PASSWORD=${common.testAdminSecret} "
              "${pkgs.lib.getExe cli} query WebHook --fields id,url,enable,level --json"
              " > /tmp/webhook-rows.json 2>&1"
          )
          machine.succeed("cat /tmp/webhook-rows.json >&2")
          machine.succeed(
              "jq -e -s 'flatten | length == 1 and .[0].enable == true"
              " and .[0].url == \"http://127.0.0.1:8098/hooks/stalwart\"' /tmp/webhook-rows.json > /dev/null"
          )

      with subtest("wire proof: a signed batch reaches the receiver, queued and ingested under one queue id"):
          machine.succeed(
              "swaks --timeout 120 --server 127.0.0.1:587 --tls --auth PLAIN "
              "--auth-user user1@facts.test --auth-password '${testPass}' "
              "--from user1@facts.test --to user1@facts.test "
              "--header 'Subject: facts-needle' --body 'needle-facts-7c1e' "
              "> /tmp/swaks.log 2>&1"
          )
          machine.succeed("cat /tmp/swaks.log >&2")
          machine.succeed("! grep -q '<\\*\\*' /tmp/swaks.log")
          reply = machine.succeed("cat /tmp/swaks.log")
          # 1.2.4 and 1.4.0 reply "250 2.0.0 Message queued with id <hex>."
          # with no brackets around the id (VM transcripts 2026-12-23 and
          # 2026-12-28).
          queued = re.search(r"queued with id ([0-9a-f]+)\.", reply)
          assert queued, "the submission reply names no queue id: " + reply[-400:]
          queue_hex = queued.group(1)
          queue_number = int(queue_hex, 16)
          machine.log("submission queue id " + queue_hex + " = " + str(queue_number))
          # The batch rides a 1000 ms throttle: poll the VERDICT on the
          # receiver's file (a line count would pass on a half-written
          # batch) until it holds, then assert it once more.
          verdict = (
              "jq -e -s --argjson q " + str(queue_number) + " "
              "'map(select(.queueId == $q))"
              " | (map(.type) | index(\"queue.authenticated-message-queued\") != null)"
              " and (map(.type) | index(\"message-ingest.ham\") != null)"
              " and all(.signature == \"verified\")'"
              " /var/lib/mail-facts/events.ndjson > /dev/null"
          )
          deadline = time.monotonic() + 120
          while machine.execute(verdict)[0] != 0 and time.monotonic() < deadline:
              time.sleep(2)
          machine.succeed("cat /var/lib/mail-facts/events.ndjson > /tmp/events.ndjson")
          machine.succeed("cat /tmp/events.ndjson >&2")
          machine.succeed(verdict)
          machine.succeed("! test -e /var/lib/mail-facts/rejected.ndjson")

      with subtest("one local delivery yields exactly five events at the receiver, in order"):
          # Pinned from the VM transcript of 2026-12-23 (wrapper default
          # server): queued, attempt-start, ingested as ham, DSN success,
          # completed - ONE queue id, every line signature-verified. A new
          # server that changes the sequence fails HERE first (ledger).
          settled = (
              "jq -e -s --argjson q " + str(queue_number) + " "
              "'map(select(.queueId == $q)) | map(.type) == ["
              "\"queue.authenticated-message-queued\", "
              "\"delivery.attempt-start\", "
              "\"message-ingest.ham\", "
              "\"delivery.dsn-success\", "
              "\"delivery.completed\"]"
              " and all(.signature == \"verified\")"
              " and all(.id != null)' /var/lib/mail-facts/events.ndjson > /dev/null"
          )
          settled_deadline = time.monotonic() + 120
          while machine.execute(settled)[0] != 0 and time.monotonic() < settled_deadline:
              time.sleep(2)
          machine.succeed("cat /var/lib/mail-facts/events.ndjson > /tmp/events-settled.ndjson")
          machine.succeed("cat /tmp/events-settled.ndjson >&2")
          machine.succeed(settled)
          machine.succeed("! test -e /var/lib/mail-facts/rejected.ndjson")

      with subtest("the verifier discriminates: an unsigned POST is refused and recorded"):
          machine.succeed(
              "curl -s -o /tmp/unsigned.out -w '%{http_code}' -X POST"
              " --data '{\"events\":[]}' http://127.0.0.1:8098/hooks/stalwart"
              " > /tmp/unsigned.code"
          )
          machine.succeed("cat /tmp/unsigned.code /tmp/unsigned.out >&2")
          machine.succeed("grep -q '^401$' /tmp/unsigned.code")
          machine.succeed(
              "grep -q '\"reason\": \"bad signature\"' /var/lib/mail-facts/rejected.ndjson"
          )

      with subtest("journal: no webhook delivery errors while the receiver is up"):
          machine.succeed("journalctl -u stalwart -b 0 -o cat > /tmp/journal.log")
          machine.succeed("cat /tmp/journal.log >&2")
          machine.succeed("! grep -q 'Webhook collector error' /tmp/journal.log")
          machine.succeed("! grep -q 'Telemetry events dropped' /tmp/journal.log")
    '';
  }
