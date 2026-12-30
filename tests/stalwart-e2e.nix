# End-to-end VM test for modules/mail-server.nix against the REAL Stalwart
# 0.16.x binary from nixpkgs (stalwart_0_16, no mocks). Pattern borrowed from
# simple-nixos-mailserver's external.nix: exercise the FULL mail path with
# real accounts, not just protocol greetings.
#
# 0.16 REWORK (2026-10-16): accounts/domain/listeners/DKIM are DECLARATIVE
# now - provisioned at boot by stalwart-provision (stalwart-cli apply, the
# vendored module's typed plan). The pre-0.16 REST API (/api/principal,
# /api/dkim, /api/reload, /api/reports) is GONE upstream, so:
#   - the "pre-provision poison + negative-cache heal" subtests are dropped:
#     everything exists before the first bind, so there is nothing left to
#     poison (directoryCacheTtlNegative stays for consumers that provision
#     accounts at runtime);
#   - the "admin API" probes moved to the JMAP session endpoint (0.16 moved
#     the session off /jmap, which now answers 404);
#   - the webadmin DKIM-keygen subtest became a second DECLARATIVE signature
#     (ed25519) asserted on the wire (dual DKIM-Signature headers);
#   - the offline backup/restore subtest is dropped: 0.16 removed the
#     `--export/--import` flags (no such commands in crates/main/src/main.rs;
#     backups move to datastore-level tooling - consumer concern).
#   1.  Service starts and stays up against the RocksDB store; the
#       declarative plan applies clean (stalwart-provision oneshot)
#   2.  SMTP dialogue with unknown recipient REJECTED 5xx (directory lookup)
#   3.  IMAPS implicit-TLS greeting; HTTP answers on loopback
#   4.  JMAP session: fallback-admin authenticates via /.well-known/jmap,
#       anonymous session grants no accounts (primaryAccounts = {})
#   5.  Accounts + domain provisioned DECLARATIVELY (plan, not API calls)
#   6.  Authenticated submission on 587 (STARTTLS + AUTH PLAIN)
#   7.  Delivery: message lands in the recipient's INBOX, fetched via IMAPS
#   8.  DKIM signing: both declarative signatures (rsa + ed25519) stamp the
#       submission - one message, two DKIM-Signature headers
#   9.  Metrics: /metrics/prometheus answers 200 on the HTTP listener
#  10. Journal hygiene: no configuration build errors
#  11. Restart persistence: message survives `systemctl restart`, anonymous
#      session keeps primaryAccounts empty
#  12. Alias delivery: a provisioned EmailAlias on user4 receives into the
#      same account's INBOX
#  13. Catch-all: applied AT RUNTIME via a second `stalwart-cli apply`
#      (Domain patch BEFORE the Account - "#id" references resolve only
#      against earlier ops in the same plan) - proves apply
#      idempotency against a live server AND the ordering semantics: before
#      the catch-all exists, unknown local parts are REJECTED (subtest 2)
#  14. Account quota: quotas.maxDiskQuota = 1 makes delivery RETRY forever -
#      message accepted at SMTP time, never ingested, retry asserted in the
#      journal
#  15. Spam classification: a GTUBE body message gets X-Spam-Status: Yes
#      and is STILL delivered to INBOX (the default filter scans
#      authenticated submission but does NO Junk filing; Junk routing is
#      consumer sieve territory - README ledger)
#  16. Native report ingestion: a DMARC aggregate mailed to a
#      ReportSettings.inboundReportAddresses recipient with
#      inboundReportForwarding=false is CONSUMED (no INBOX delivery; the
#      pre-0.16 /api/reports store read is gone with the REST API)
#  16b. ARF ingest (C42's last runtime gap): an RFC 5965
#      message/feedback-report with Feedback-Type: auth-failure to the same
#      recipient is CONSUMED too - detection there is MIME-typed, not
#      filename-based (upstream arf/parse.rs) - while a report-LESS control
#      message to that address IS delivered (excludes address-wide
#      swallowing)
#  17. JMAP: session, mailboxes, and the delivered needle over the API
#  17b. JMAP push: EventSource delivers StateChange on a new mail
#  18. Nothing panics in the journal
# 19. Wrapper rate limiter trips at runtime (flood node, M14 evidence)
# 20. Restart persistence: INBOX survives, admin stays locked, AND the
#      provision oneshot does NOT re-run (active-enter timestamp pinned)
# 21. Webhook tracer (honest-tracking plan T05/T06): the wrapper's WebHook
#      row is ONE row after the plan's second apply (an upsert on `url` -
#      never a create, which adds a row per apply, nor a reconcile, which
#      would delete a consumer's own row), disabled by default with its
#      signing key as a File reference; a consumer's own row survives the
#      wrapper's third apply (last subtest on purpose: the re-apply also
#      re-reconciles the wrapper's own sets)
#
# RUNTIME BUDGET DOCTRINE (decided 2026-10-23, closes W6.4): two windows
# dominate the wall clock and neither is a product default we may trim:
#   - the unknown-recipient probe (~35 s): the DNS-less VM waits out real
#     resolver timeouts. That wait IS the evidence (a resolver that
#     answered instantly would prove nothing about the real path), so it
#     stays.
#   - the report-ingestion subtests (~200 s together: ~75 s for the DMARC
#     aggregate leg, ~121 s for the ARF leg + its delivery control). Each
#     swaks upload stalls ~45 s in the DNS-less VM (real RCPT policy
#     lookups) and the non-delivery windows are the proof. Shrinking them
#     means asserting before ingestion can finish, i.e. trading
#     determinism for speed.
# The ONLY test-profile knob allowed to differ is directoryCacheTtlNegative
# (= 5 here, upstream default 3600): a low negative-cache TTL makes a stall
# LOUD sooner and is a canary, not a relaxation. Doctrine: a test-profile
# setting may shorten a WAIT, never relax a product assertion; never weaken
# a module default to make a test faster - fix the test.
#
# NOT covered (needs DNS + external relay creds): outbound smarthost relay
# (see stalwart-relay-e2e). Those stay live-host go-live checks - see
# README verified-facts ledger for the keys.
{
  pkgs,
  package ? pkgs.stalwart_0_16,
}: let
  common = import ./common.nix;

  # Stalwart 1.x dialect branch (EmailAlias.enabled -> enable,
  # SCHEMA_CHANGES 3.1): the same fixture renders the plan key the
  # deployed schema knows.
  aliasEnableKey =
    if pkgs.lib.versionAtLeast package.version "1.0"
    then "enable"
    else "enabled";

  # Runtime-apply CLI: the pin's stalwart-cli (2.0.1 since the
  # 2026-12-02 pin advance) parses BOTH the 0.16 and the 1.x schema - the
  # same binary services.stalwart.provision.package defaults to. Until
  # 1.0.14 the pin's CLI could not read a 1.x server (`unknown variant
  # \`sieve\``), so 1.x rode a vendored CLI here (retired 2026-12-02).
  cli = pkgs.stalwart-cli;

  # A consumer's own webhook row (the last webhook subtest): the shape
  # runtime provisioning sends - a `create`, so the server assigns its own
  # store id - with the body the demo VM accepted on 2026-12-21 (events as
  # a map). Disabled, so it never dials its url; no secret, so a store
  # path is fine.
  consumerWebhookPlanFile = pkgs.writeText "consumer-webhook-plan.ndjson" (
    builtins.toJSON {
      "@type" = "create";
      object = "WebHook";
      value."test-siem" = {
        enable = false;
        url = "https://siem.example.test/hook";
        level = "info";
        lossy = true;
        throttle = 1000;
        discardAfter = 600000;
        timeout = 5000;
        allowInvalidCerts = false;
        httpAuth."@type" = "Unauthenticated";
        httpHeaders = {};
        eventsPolicy = "exclude";
        events."queue.message-queued" = true;
      };
    }
    + "\n"
  );

  # JMAP EventSource listener (W6.6): raw-socket long-poll of the
  # eventSourceUrl path on the loopback listener; exits 0 as soon as a
  # StateChange event arrives (probe-proven shape, demo VM 2026-10-18:
  # StateChange fires on delivery; t+7.65s worst case there).
  esListener = pkgs.writers.writePython3Bin "es-listen" {} ''
    import base64
    import socket
    import sys
    import time

    path, creds = sys.argv[1], sys.argv[2]
    token = base64.b64encode(creds.encode()).decode()
    request = (
        "GET "
        + path
        + " HTTP/1.1\r\nHost: 127.0.0.1\r\n"
        + "Authorization: Basic "
        + token
        + "\r\nAccept: text/event-stream\r\nConnection: close\r\n\r\n"
    )
    deadline = time.time() + 25
    stream = socket.create_connection(("127.0.0.1", 8080), timeout=5)
    stream.sendall(request.encode())
    stream.settimeout(5)
    buffered = b""
    while time.time() < deadline:
        try:
            chunk = stream.recv(4096)
        except socket.timeout:
            continue
        if not chunk:
            break
        buffered += chunk
        if b"StateChange" in buffered:
            sys.stdout.buffer.write(buffered)
            sys.exit(0)
    sys.stdout.buffer.write(buffered)
    sys.exit(1)
  '';
  # Account identity contract (0.16 schema, apply-transcript-verified
  # 2026-10-16): User.name is the LOCAL PART (a full address fails apply
  # with "Invalid email local part | Properties: name"); the primary
  # address is synthesized as name@<Domain(domainId).name> and is the
  # unique 'email' index. Auth (SMTP AUTH, JMAP basic) resolves that
  # synthesized address - which is why the wrapper hostname below must
  # equal example.test, or every address lands in the wrong namespace
  # (auth 535s, MAIL FROM 501s). MAIL FROM outside an account's address
  # set 501s.
  testPass = "testpass-x7Kk-9mQw";

  # 0.16 User shape shared by every account below (local-part contract:
  # see the comment block above; there is no separate emailAddress
  # field). Callers merge per-account extras (quotas, aliases) on top.
  mkUser = name: {
    "@type" = "User";
    inherit name;
    domainId = "#domain";
    roles."@type" = "User";
    credentials = [
      {
        "@type" = "Password";
        secret = testPass;
      }
    ];
  };

  # Shared fixture (tests/common.nix dmarcAggregateReport) - see there
  # for the report-shaped-filename requirement.
  dmarcSample = common.dmarcAggregateReport pkgs;

  # Test-only RSA key (PKCS#8) for the DKIM signing subtest. Published in a
  # public repo ON PURPOSE: it signs nothing but the test domain.
  testDkimKey = ''
    -----BEGIN PRIVATE KEY-----
    MIIEvgIBADANBgkqhkiG9w0BAQEFAASCBKgwggSkAgEAAoIBAQDIqJDyBWA3cV59
    0cJRC00yhs2aLSU5a1LoDQpwIDBCCQVSI6z/Q4VJbc+Hpjccy/vrQ+DFbGT5WHoh
    LXHFC9wU5WBDOzQigLIncKpeQdBHfmY9lPeA1dvKeYzGav4dbmb4r++ZPk0rDlck
    c65lzxyuZsj5LFrRITQq8hVGOK/keIazFNqxpdJVzlV/pXRoNPQIzR4dIn6UwtX4
    YkoNfyiM6cWNXqxNrolgI+6pcpjZXjDXdtW2XPHFvVFkeMEIMhuCm+aSbxCQy5Jb
    nHOBumlddQKQMACKtnJvJHHrMOhIbv+qJc+kHAE4IGvX4dAwF9FzgvIt+Oa8LEPV
    56f9L1uZAgMBAAECggEAAZN8Yi0U+96AuRRUYy9UUNPClx+CNQS6kU7MtxCAdiMf
    87/kVrPbGHzVTI0YTmCf5t6A8pmjo4Da/CCuB14swUyQPUfAfmhiuqdUH6eP76EG
    w9Adz3kU9luBz1gTpqhhayDm2be474AeQsLc9Iw3ZXtlpvplL+xKBPyjJ0q5vyp7
    h5xBB9wuWJlvRbELqqb8j1QlXK90dmrtshrtM1UhLZk9JLlTo31FLjky3mJwXXp9
    6Q7FPIw3IoUFHSuomaALJ8XAAKNoCiw54xK5+yv78HpFhrYWJIvI+jO4j5XZcUnl
    zSdGHj0hXrf1kIYtsvBv1p2J/ISJWw6hjgmTr2q7sQKBgQDrfH2DbwHWjQsOXM8u
    vez2BnlQeCyEaTlf2cE0uZRCglYSBctroxfWVzIXhkIgGK1ufq+mXiU9+EikGS85
    QJA1BU1SpKTQ8bQAUT4aMUCGQyyi1FuBAIDAq0UqfRPr+7WM6Gt94Wvl2XwddVbE
    BEuswDBAuZ8mfSIJt1qTHgQhkQKBgQDaI2QPje04k7jvhddsnhutI8fXbPsTXBc8
    fXqgW3L+PvwD0CWUCBCqdadC0x6X/+gm6hmah5KOYBvHi0d00NLB/eUTHs6yqIuf
    xDeOlsZkUklEZyUr47XzN4JAc8oyAIrOWOiFTMC8xTvRhR8ogjYOOJ/WMITuI18c
    aJvddnCViQKBgQCtMeV6aoWWkCvGh3oV7bg/hqlpBsnvJRj+p0BTj/48IHI/VSW0
    58Ibcgw0gxlVU/ESqHh1yx5nApoinyc9W3/0jw68rr1Ns8doyFf9maXUWcmVhMw8
    B+uqSQ1Y359sW7e+iB6u+cGKzrdbTzbeei5SQxP6NsuX2kbTkJg8RcJSEQKBgQCK
    0hj8mRrNdZ0suWV2F0yPrASiwRUrpeCXu1cNtAUDbjvdhVpU0akhgcxXB5ohq1cn
    ZLW0lPCcsOcc3zMzUS2/DP/6YhGyuvZYT3v3v1Y0Q/WilW2fd8O0K7A1qjqUBapQ
    VV5sboL93xsJZImGsw8Jj9mQasI99r6xipUepCBT2QKBgCv1Ih3nvW41YxLca2gg
    xLP5uVbtiajeGgmJ+KZMjh3n/3SkA6aH8jfHSpmMbormHlCRaWzwTIUe9agjDYue
    xWBHNvRL726BfdDRf+TYc+nz4XuJ+0S0qKjPwZ1DI3n3SxbnBny8qlb+8IfXKsTN
    OmzBN6eQXVlGB7V9d4yLpNEn
    -----END PRIVATE KEY-----
  '';

  # Second (ed25519) declarative signature - the 0.16 replacement of the
  # old webadmin /api/dkim keygen subtest: both signatures ride the boot
  # plan, and the wire assertion is still "one message, two
  # DKIM-Signature headers" (rsa-sha256 + ed25519-sha256).
  testDkimEd25519Key = ''
    -----BEGIN PRIVATE KEY-----
    MC4CAQAwBQYDK2VwBCIEIHrMbshXJBICmrXes9yZvgdoXWWMC61TpZ4zwH2gL+eR
    -----END PRIVATE KEY-----
  '';

  # Runs INSIDE the VM (the testScript itself runs on the driver host):
  # one shared IMAPS polling skeleton with three verdict modes (exit
  # codes and messages are transcript-pinned - keep them verbatim).
  # Delivery is async (queue -> local delivery) and the self-signed
  # cert handshake can be slow on first connect, so every mode polls
  # instead of single-shotting:
  #   wait   needle [user [password]] - exit 0 once the needle arrives
  #          (defaults: user2@example.test / testPass, 180 s deadline);
  #          exit 1 at the deadline.
  #   absent needle user password window_s - exit 1 (definitive) the
  #          moment the needle EVER lands (quota / report-consumption
  #          non-delivery proofs); exit 0 at the deadline.
  #   header needle header [user [password]] - exit 0 when the needle
  #          message carries the header line (DKIM / X-Spam
  #          assertions); finding the needle WITHOUT the header is
  #          definitive (headers are set at queue time) - fail fast
  #          instead of polling.
  imapProbe = pkgs.writers.writePython3Bin "imap-probe" {} ''
    import imaplib
    import ssl
    import sys
    import time

    mode = sys.argv[1]
    needle = sys.argv[2].encode()
    if mode == "header":
        header = sys.argv[3].encode()
        user = sys.argv[4] if len(sys.argv) > 4 else "user2@example.test"
        password = sys.argv[5] if len(sys.argv) > 5 else "${testPass}"
        deadline = time.time() + 180
    elif mode == "absent":
        user = sys.argv[3]
        password = sys.argv[4]
        deadline = time.time() + int(sys.argv[5])
    else:
        user = sys.argv[3] if len(sys.argv) > 3 else "user2@example.test"
        password = sys.argv[4] if len(sys.argv) > 4 else "${testPass}"
        deadline = time.time() + 180

    ctx = ssl.create_default_context()
    ctx.check_hostname = False
    ctx.verify_mode = ssl.CERT_NONE
    last_err = None
    while time.time() < deadline:
        try:
            with imaplib.IMAP4_SSL("127.0.0.1", 993, ssl_context=ctx) as imap:
                imap.login(user, password)
                status, _ = imap.select("INBOX")
                assert status == "OK"
                status, data = imap.search(None, "ALL")
                assert status == "OK"
                for num in data[0].split():
                    status, msg = imap.fetch(num, "(RFC822)")
                    body = b"".join(
                        part[1] for part in msg if isinstance(part, tuple)
                    )
                    if needle not in body:
                        continue
                    if mode == "absent":
                        print(
                            "over-quota message WAS delivered (definitive)",
                            file=sys.stderr,
                        )
                        sys.exit(1)
                    if mode == "header":
                        head = body.split(b"\r\n\r\n", 1)[0]
                        if header in head:
                            print("header present on needle message")
                            sys.exit(0)
                        print(
                            "needle arrived but {} missing (definitive)".format(
                                header
                            ),
                            file=sys.stderr,
                        )
                        sys.exit(1)
                    print("needle found in INBOX")
                    sys.exit(0)
                imap.close()
        except Exception as err:
            last_err = err
            print("retry: {}".format(err), file=sys.stderr)
        time.sleep(3)
    if mode == "absent":
        print("needle never delivered within window")
        sys.exit(0)
    msg = "needle never arrived (last error: {})".format(last_err)
    print(msg, file=sys.stderr)
    sys.exit(1)
  '';
in
  pkgs.testers.runNixOSTest {
    name = "stalwart-e2e";

    # Test-level v2 cpu for EVERY node (structurally unforgottable -
    # the flood near-miss lesson 2026-10-28; tests/common.nix
    # v2CpuPatches).
    defaults = common.v2CpuPatches;

    nodes.machine = {...}: {
      imports = [
        ../modules/mail-server.nix
        common.dnslessVmPatches
        common.testAdminSecretModule
      ];

      services = {
        mail-server = {
          enable = true;
          # hostname IS the provisioned mail domain (the wrapper derives
          # the Domain object + SystemSettings.defaultHostname from it, and
          # account addresses synthesize as <name>@<hostname>): it must
          # equal example.test or every account below lands outside the
          # local namespace (transcript 2026-10-16: hostname
          # mail.example.test rendered user1@mail.example.test and rejected
          # user1@example.test everywhere).
          hostname = "example.test";
          metrics.enable = true;
          # Low negative-cache TTL (upstream default 3600 s): kept from the
          # 0.15 era as a cheap canary - the declarative plan means nothing
          # SHOULD poison the cache anymore, so any stall here is a real
          # regression signal.
          directoryCacheTtlNegative = 5;
          # 0.16: the fallback admin is the provisioning CLI's only
          # credential path (systemd-creds).
          admin.secretFile = "/etc/test-admin-secret";
        };

        # Stalwart 1.x variant runs THIS SAME battery against the
        # vendored ahead-of-nixpkgs package (checks.nix stalwart-e2e-v1;
        # default stays the pin's 0.16 line - a 1.x flip is a
        # store-migration event, see pkgs/stalwart_1/package.nix).
        stalwart.package = package;
        # DNS-less-VM reload-validation patches (DnsResolver Cloudflare
        # + pyzor off) ride the imports above (tests/common.nix holds
        # the canonical copy and rationale).
        stalwart.provision = {
          # Native report ingestion: recipients matching
          # inboundReportAddresses get inbound report messages ANALYZED
          # into the report store instead of delivered - but ONLY with
          # inboundReportForwarding = false (the pre-0.16
          # report.analysis.{addresses,forward} pair).
          singletons.ReportSettings = {
            inboundReportAddresses = ["reports@example.test"];
            inboundReportForwarding = false;
          };
          objects = {
            Account = {
              reconcile = true;
              match = ["name"];
              objects = {
                user1 = mkUser "user1";
                user2 = mkUser "user2";
                reports = mkUser "reports";
                # quota: maxDiskQuota = 1 BYTE - over-quota delivery
                # retries forever, never ingested (the SMTP-accept +
                # IMAP-absence + journal-silence assertions below).
                user3 = mkUser "user3" // {quotas.maxDiskQuota = 1;};
                # aliases = the 0.16 replacement of the pre-0.16 second
                # `emails` entry on a principal. EmailAlias.name takes the
                # LOCAL PART only - a full address fails apply with
                # "Invalid email local part | Properties: aliases/name"
                # (transcript 2026-10-16); domainId carries the domain
                # side.
                user4 =
                  mkUser "user4"
                  // {
                    aliases = [
                      {
                        name = "alias4";
                        domainId = "#domain";
                        ${aliasEnableKey} = true;
                      }
                    ];
                  };
              };
            };
            DkimSignature = {
              reconcile = false;
              objects = {
                rsa-test = {
                  "@type" = "Dkim1RsaSha256";
                  domainId = "#domain";
                  selector = "test";
                  privateKey = {
                    "@type" = "Text";
                    secret = testDkimKey;
                  };
                  stage = "active";
                };
                ed-test = {
                  "@type" = "Dkim1Ed25519Sha256";
                  domainId = "#domain";
                  selector = "ed";
                  privateKey = {
                    "@type" = "Text";
                    secret = testDkimEd25519Key;
                  };
                  stage = "active";
                };
              };
            };
          };
        };
      };

      environment.systemPackages = [
        pkgs.python3
        pkgs.swaks
        pkgs.openssl
        pkgs.curl
        pkgs.jq
        imapProbe
      ];

      virtualisation.memorySize = 2048;
    };

    # Flood-probe node (M14 runtime evidence, 2026-09-22): one
    # wrapper-managed inbound limiter at a tight 3/1m per-remote_ip rate,
    # deliberately a SEPARATE node so its bucket cannot perturb the main
    # subtests' connections. A tripped inbound limiter is
    # CONNECTION-GATING - a pre-SMTP hangup, never a 4xx code (README
    # ledger (i) source cite + (m) live observation on the 0.15 default
    # 5/1s limiter: 12 rapid connections -> 5 banners + 7 empties; the
    # 0.16 behavior is asserted from THIS build's transcript).
    nodes.flood = {...}: {
      imports = [
        ../modules/mail-server.nix
        common.dnslessVmPatches
        common.testAdminSecretModule
      ];

      system.stateVersion = "26.05";

      services.stalwart.package = package;
      services.mail-server = {
        enable = true;
        hostname = "mail.flood.test";
        admin.secretFile = "/etc/test-admin-secret";
        # Limiter observability for the capture-first protocol below:
        # the Prometheus body carries the rate-limiter series the flake
        # forensics need.
        metrics.enable = true;
        rateLimits = {
          enable = true;
          rate = "3/1m";
        };
      };

      virtualisation.memorySize = 1024;
    };

    testScript = ''
      import time

      # Authenticated submission from user1 (the constant sender across
      # the delivery subtests): one swaks shape, one log dump, one
      # no-error-marker check per call (file-based greps only - the
      # pipe-lint rule). Non-587 or --attach variants stay handwritten
      # at their call sites.
      def submit(subject, body, recipient, log):
          machine.succeed(
              "swaks --timeout 120 --server 127.0.0.1:587 --tls --auth PLAIN "
              "--auth-user user1@example.test --auth-password '${testPass}' "
              "--from user1@example.test --to " + recipient + " "
              "--header 'Subject: " + subject + "' --body '" + body + "' "
              "> " + log + " 2>&1"
          )
          machine.succeed("cat " + log + " >&2")
          machine.succeed("! grep -q '<\\*\\*' " + log)

      start_all()

      machine.wait_for_unit("stalwart.service", timeout=180)
      machine.wait_for_open_port(25, timeout=60)
      machine.wait_for_open_port(8080, timeout=60)

      # The declarative plan applies via stalwart-provision (wanted by
      # multi-user.target). `systemctl restart` BLOCKS until the oneshot
      # finishes, so a failure surfaces here with the unit's exit status
      # instead of as mysterious 550s later - and the journal is dumped
      # for the transcript either way. NOTE: the vendored module's unit
      # RESTARTS stalwart after a successful apply (listener sockets do
      # not re-spawn on reload), so the mail ports flap here - re-wait
      # for them before any probe.
      #
      # Ports 25 and 8080 are BUILT-IN listeners: they answer while the
      # boot-time apply is still running. Wait for that apply to finish
      # BEFORE the restart - a restart TERMs an apply in flight, and on
      # CI's loaded runner the second apply then died on "Account:
      # create failed for `user1`: Primary key violation" (run
      # 52644044904, 2026-12-30, transcript under
      # docs/probes/2026-12-30-ci-interrupted-apply/).
      machine.wait_for_unit("stalwart-provision.service", timeout=180)
      machine.succeed("systemctl restart stalwart-provision.service")
      machine.succeed(
          "journalctl -u stalwart-provision -b 0 -o cat > /tmp/provision.log"
      )
      machine.succeed("cat /tmp/provision.log >&2")
      machine.wait_for_open_port(25, timeout=120)
      machine.wait_for_open_port(8080, timeout=60)

      with subtest(
          "webhook tracer: exactly one wrapper row after the plan's second apply"
      ):
          # The wrapper always renders its WebHook tracer as an UPSERT on
          # `url`: a `create` adds one row per apply, because the server
          # assigns its own store id (demo VM 2026-12-21), and a reconcile
          # would delete a consumer's own webhook. The plan has now been
          # applied TWICE (boot, then the restart above), so the class must
          # hold exactly ONE row - the wrapper's, disabled by default, at
          # the loopback receiver port. Transcript first: every dump is the
          # evidence on failure.
          machine.succeed(
              "STALWART_URL=http://127.0.0.1:8080 STALWART_USER=admin "
              "STALWART_PASSWORD=${common.testAdminSecret} "
              "${pkgs.lib.getExe cli} query WebHook --fields id,url,enable,level --json"
              " > /tmp/webhook-rows.json 2> /tmp/webhook-rows.err"
          )
          machine.succeed("cat /tmp/webhook-rows.json /tmp/webhook-rows.err >&2")
          # `query --json` prints one object per row; slurp + flatten also
          # accepts a single JSON array.
          machine.succeed(
              "jq -e -s --arg u 'http://127.0.0.1:8098/hooks/stalwart'"
              " 'flatten | length == 1 and (map(select(.url == $u)) | length == 1)'"
              " /tmp/webhook-rows.json > /dev/null"
          )
          machine.succeed(
              "jq -e -s 'flatten | .[0] | .enable == false and .level == \"debug\"'"
              " /tmp/webhook-rows.json > /dev/null"
          )
          machine.succeed(
              "jq -j -s 'flatten | .[0].id' /tmp/webhook-rows.json > /tmp/webhook-id.txt"
          )
          machine.succeed(
              "STALWART_URL=http://127.0.0.1:8080 STALWART_USER=admin "
              "STALWART_PASSWORD=${common.testAdminSecret} "
              "${pkgs.lib.getExe cli} get WebHook \"$(cat /tmp/webhook-id.txt)\" --json"
              " > /tmp/webhook-row.json 2> /tmp/webhook-row.err"
          )
          machine.succeed("cat /tmp/webhook-row.json /tmp/webhook-row.err >&2")
          # Pinned from the VM transcript (0.16.27, 2026-12-23): the stored
          # key is the credential PATH (no secret value anywhere in the
          # row), the include set is the plan's nineteen events, and the
          # buffer numbers are the wrapper's.
          machine.succeed(
              "jq -e '.signatureKey == {\"@type\": \"File\","
              " \"filePath\": \"/run/credentials/stalwart.service/mail-server-webhook-signing-key\"}"
              " and (.events | keys | length == 19)"
              " and (.events | has(\"delivery.completed\") and has(\"queue.rescheduled\"))"
              " and .eventsPolicy == \"include\" and .lossy == false"
              " and .throttle == 1000 and .timeout == 5000 and .discardAfter == 600000"
              " and .allowInvalidCerts == false"
              " and .httpAuth.\"@type\" == \"Unauthenticated\"' /tmp/webhook-row.json > /dev/null"
          )
          machine.succeed("! grep -q '\"secret\"' /tmp/webhook-row.json")

      with subtest("SMTP: full dialogue, unknown recipient rejected 5xx"):
          # --timeout 120: the RCPT decision runs SPF/DNSBL checks whose
          # resolver calls stall ~30s each in the DNS-less VM before failing
          # (deterministic NXDOMAIN-timeout behavior, live-observed). The
          # module defaults keep the DNS checks - a real MX should do them.
          reject_t0 = time.monotonic()
          machine.succeed(
              "swaks --timeout 120 --server 127.0.0.1:25 --ehlo probe.example.test --from probe@example.test --to nobody@example.test --quit-after RCPT > /tmp/swaks.log 2>&1 || true"
          )
          machine.succeed("cat /tmp/swaks.log >&2")
          # swaks marks error-response lines with "<**" and success with "<-"
          machine.succeed("grep -E '(<-|<\\*\\*) *5[0-9][0-9]' /tmp/swaks.log")
          machine.log(
              "unknown-recipient probe wall cost: {:.0f}s (resolver timeouts)".format(
                  time.monotonic() - reject_t0
              )
          )

      with subtest("IMAPS: implicit TLS with IMAP greeting"):
          # The self-signed certificate (rcgen) is generated asynchronously at
          # first start and can take tens of seconds in the entropy-poor,
          # DNS-less VM (observed >80s once) - poll instead of single-shotting.
          machine.wait_until_succeeds(
              "echo | openssl s_client -connect 127.0.0.1:993 2>/dev/null > /tmp/tls-greeting.txt "
              + "&& { cat /tmp/tls-greeting.txt >&2; grep -q 'OK' /tmp/tls-greeting.txt; }",
              timeout=180,
          )

      # NOTE: no HTTP-root subtest - 0.16's listener root is NOT the webadmin
      # mount anymore (WebUI lives at /admin as a downloadable Application
      # bundle; a DNS-less VM cannot even fetch it) and / answers 4xx. The
      # /jmap subtests below are the loopback-HTTP contract.

      with subtest("management: fallback-admin authenticates on the session endpoint"):
          # 0.16 moved the JMAP session endpoint (demo-VM transcript,
          # 2026-10-16): GET /jmap is 404 for everyone; the session lives
          # at /.well-known/jmap (307 -> location /jmap/session). The
          # fallback admin authenticates there (vendored module admin
          # option). Anonymous gets a 200 session SHELL with EMPTY
          # primaryAccounts - the enforcement point is the API POST (401,
          # pinned with this exact body). File-based: dump to /tmp,
          # grep/jq the file (pipe-lint rule).
          machine.succeed(
              "curl -fsSL -u admin:${common.testAdminSecret} "
              "http://127.0.0.1:8080/.well-known/jmap -o /tmp/jmap-admin-session.json"
          )
          machine.succeed("cat /tmp/jmap-admin-session.json >&2")
          machine.succeed("grep -q 'capabilities' /tmp/jmap-admin-session.json")
          machine.succeed("grep -q '\"username\":\"admin\"' /tmp/jmap-admin-session.json")
          machine.succeed(
              "curl -fsS http://127.0.0.1:8080/jmap/session -o /tmp/jmap-anon-session.json"
          )
          machine.succeed(
              "jq -e '.primaryAccounts == {}' /tmp/jmap-anon-session.json > /dev/null"
          )
          machine.succeed(
              "curl -sS -o /dev/null -w '%{http_code}' "
              "-H 'Content-Type: application/json' "
              "-d '{\"using\":[\"urn:ietf:params:jmap:core\",\"urn:ietf:params:jmap:mail\"],"
              "\"methodCalls\":[[\"Mailbox/query\",{\"accountId\":\"\",\"filter\":null},\"a\"]}' "
              "http://127.0.0.1:8080/jmap/ > /tmp/jmap-anon-code.txt"
              "&& { cat /tmp/jmap-anon-code.txt >&2; grep -q 401 /tmp/jmap-anon-code.txt; }"
          )

      with subtest("submission: authenticated SMTP on 587 delivers to INBOX"):
          submit(
              "e2e-needle",
              "needle-576a4565b70f5a4c",
              "user2@example.test",
              "/tmp/swaks-sub.log",
          )

          # Delivery is async (queue -> local delivery); probe IMAPS until the
          # needle message appears in user2's INBOX (script runs in the VM).
          machine.succeed("imap-probe wait needle-576a4565b70f5a4c")

      with subtest("DKIM: submission is signed with the declarative signature"):
          # The same needle message was submitted by user1@example.test (a
          # local domain) - the default sign expression must have stamped a
          # DKIM-Signature header with our selector onto it.
          machine.succeed("imap-probe header needle-576a4565b70f5a4c 'DKIM-Signature:'")
          machine.succeed(
              "imap-probe header needle-576a4565b70f5a4c 'd=example.test'"
          )

      with subtest("DKIM: BOTH declarative signatures stamp the submission"):
          # 0.16 replacement of the webadmin keygen subtest: the ed25519
          # signature is DECLARATIVE too (DkimSignature objects, stage
          # active). One message, TWO DKIM-Signature headers: rsa from
          # rsa-test, ed25519 from ed-test.
          submit(
              "dual-sign",
              "needle-eddsa-77aa",
              "user2@example.test",
              "/tmp/swaks-dual.log",
          )
          machine.succeed("imap-probe wait needle-eddsa-77aa")
          machine.succeed("imap-probe header needle-eddsa-77aa 'a=rsa-sha256'")
          machine.succeed(
              "imap-probe header needle-eddsa-77aa 'a=ed25519-sha256'"
          )

      with subtest("metrics: /metrics/prometheus answers on the HTTP listener"):
          # metrics.prometheus.enable has no auth configured here - the loopback
          # bind is the exposure control (README doctrine); assert the endpoint
          # speaks Prometheus text format, not just any 200. File-based, never
          # `curl | grep -q`: under the test shell's pipefail, grep -q's early
          # exit EPIPEs curl - observed ONCE as exit 23 (write error) on a
          # MATCHING payload in CI (2026-09-15); the negated form would
          # phantom-green for the same reason.
          machine.succeed(
              "curl -fsS http://127.0.0.1:8080/metrics/prometheus -o /tmp/metrics.prom "
              + "&& grep -qE '^# (HELP|TYPE)' /tmp/metrics.prom"
          )
          # Transcript-first doctrine (AGENTS.md): queue/auth/capacity alert
          # rules are written ONLY from observed series names - dump the full
          # body into the test log so series names are transcribable from
          # THIS build log (docs/MONITORING.md row 2 feeds off it).
          machine.succeed("cat /tmp/metrics.prom >&2")

      with subtest("journal: no configuration build errors"):
          # 0.16 posture: the plan typechecks at BUILD time (the vendored
          # module's Lua schema check), so any config error surviving to
          # runtime is a real defect. The 0.15 era carried exactly one
          # benign resolver line in this DNS-less VM; the 0.16 journal is
          # asserted clean after transcript inspection (VM run of this
          # file).
          machine.succeed(
              "journalctl -u stalwart -b 0 -o cat > /tmp/journal-config.log && { "
              "cat /tmp/journal-config.log >&2; "
              "if grep -q 'Configuration build error' /tmp/journal-config.log; then exit 1; fi; }"
          )

      with subtest("alias: second emails entry delivers to the same account"):
          submit(
              "alias-needle",
              "needle-alias-2c8e",
              "alias4@example.test",
              "/tmp/swaks-alias.log",
          )
          machine.succeed(
              "imap-probe wait needle-alias-2c8e user4@example.test '${testPass}'"
          )

      with subtest("catch-all: applied at runtime via a second stalwart-cli apply"):
          # 0.16 object model: Domain.catchAllAddress points at an account's
          # email address; mail for ANY unknown local part lands in that
          # account. Applied HERE, not in the boot plan, for two reasons:
          # (a) a live catch-all makes EVERY local part deliverable, which
          # would turn the "unknown recipient rejected 5xx" assertion above
          # into a 250; (b) it exercises `stalwart-cli apply` idempotency
          # against a LIVE server with an incremental plan (Domain upsert
          # patch + new Account), the exact workflow runtime account
          # provisioning uses. IMAP LOGIN is by full EMAIL ADDRESS in 0.16.
          machine.succeed("cat > /tmp/catchall-plan.ndjson <<'PLAN'\n{\"@type\":\"upsert\",\"object\":\"Domain\",\"value\":{\"domain\":{\"name\":\"example.test\",\"catchAllAddress\":\"catchall@example.test\"}}}\n{\"@type\":\"upsert\",\"object\":\"Account\",\"value\":{\"catchall\":{\"@type\":\"User\",\"name\":\"catchall\",\"domainId\":\"#domain\",\"roles\":{\"@type\":\"User\"},\"credentials\":{\"0\":{\"@type\":\"Password\",\"secret\":\"${testPass}\"}}}}}\nPLAN")
          # Plan ORDER matters: ops apply SEQUENTIALLY and "#id" references
          # resolve against EARLIER ops in the same plan only - the Domain
          # upsert (patching the wrapper's boot-time "domain" object with
          # catchAllAddress) must come BEFORE the Account whose domainId
          # references it, or apply fails with invalidResultReference:
          # 'Invalid reference to non-existing object "domain"'
          # (apply-log transcript 2026-10-16). The apply log is dumped even
          # on failure: a silent log cost one full VM run (2026-10-16).
          applyStatus = machine.execute(
              "STALWART_URL=http://127.0.0.1:8080 STALWART_USER=admin "
              "STALWART_PASSWORD=${common.testAdminSecret} "
              "${pkgs.lib.getExe cli} apply --file /tmp/catchall-plan.ndjson"
              " > /tmp/catchall-apply.log 2>&1"
          )[0]
          machine.succeed("cat /tmp/catchall-apply.log >&2")
          assert applyStatus == 0, (
              f"catch-all stalwart-cli apply failed (exit {applyStatus}) - "
              "see the /tmp/catchall-apply.log dump above"
          )
          submit(
              "catchall-needle",
              "needle-catchall-7d1a",
              "stranger42@example.test",
              "/tmp/swaks-catchall.log",
          )
          machine.succeed(
              "imap-probe wait needle-catchall-7d1a catchall@example.test '${testPass}'"
          )

      with subtest("dkim survival: both signatures still stamp AFTER the Domain patch"):
          # The catch-all subtest patched the wrapper's Domain object at
          # runtime (an upsert carrying only name + catchAllAddress). If
          # that patch had REPLACED the object instead of merging into
          # it, dkimManagement."@type" = "Manual" would be gone and
          # signing would silently stop - assert the BEHAVIOR (both
          # declarative signatures on a fresh post-patch submission)
          # rather than the store shape (no `stalwart-cli get` transcript
          # exists for the object shape). Same probe patterns as the
          # pre-patch dual-signature subtest.
          submit(
              "post-patch-sign",
              "needle-dkimsurv-31c4",
              "user2@example.test",
              "/tmp/swaks-dkimsurv.log",
          )
          machine.succeed("imap-probe wait needle-dkimsurv-31c4")
          machine.succeed("imap-probe header needle-dkimsurv-31c4 'a=rsa-sha256'")
          machine.succeed(
              "imap-probe header needle-dkimsurv-31c4 'a=ed25519-sha256'"
          )

      with subtest("quota: over-quota message accepted at SMTP, never delivered"):
          submit(
              "quota-needle",
              "needle-quota-9e3b",
              "user3@example.test",
              "/tmp/swaks-quota.log",
          )
          # Accepted at RCPT/DATA (0.16.22 transcript 2026-10-17: the exact
          # acceptance line is `250 2.0.0 Message queued with id <id>`):
          # quota is an ingest-stage decision, not an SMTP-stage rejection.
          machine.succeed("grep -q 'queued with id' /tmp/swaks-quota.log")
          machine.succeed(
              "imap-probe absent needle-quota-9e3b user3@example.test '${testPass}' 21"
          )
          # 0.16.22 HISTORY (debug-driver transcripts 2026-10-17, three
          # independent boots): with NO provisioned tracer the journal was
          # silent - 0.16 release builds ship no default tracer, the event
          # stream drops wholesale (telemetry.rs Tracers::parse). The
          # wrapper's deliveryTracking Journal tracer re-enabled it, and the
          # over-quota fate is now observable (transcript-pinned 2026-11-10,
          # THIS subtest's own dump): the queue emits `Message rescheduled
          # for delivery` - ingest fails, the queue treats it as a temp
          # failure and retries (the 0.15 retry semantics, back in view).
          # The line carries no queue id (journald drops the tracer's
          # mixed-case field names), so the assertion is the line itself.
          machine.succeed(
              "journalctl -u stalwart.service -b 0 -o cat > /tmp/journal-quota.log && "
              "grep -q 'Message rescheduled for delivery' /tmp/journal-quota.log"
          )

      with subtest("spam: GTUBE message gets X-Spam-Status (no auto-Junk filing)"):
          # GTUBE rides the BODY (the canonical vector - the rule does not
          # match subject-only text). VM-verified defaults 2026-09-15: the
          # filter scans authenticated submission too, tags X-Spam-Status,
          # and delivers to INBOX; no server-side Junk filing (README
          # ledger has the experiment - filing would be consumer sieve
          # territory).
          submit(
              "spamcheck-gtube",
              "XJS*C4JDBQADN1.NSBN3*2IDNEN*GTUBE-STANDARD-ANTI-UBE-TEST-EMAIL*C.34X needle-junk-5f7c",
              "user2@example.test",
              "/tmp/swaks-junk.log",
          )
          machine.succeed("imap-probe header needle-junk-5f7c 'X-Spam-Status'")

      with subtest("native ingestion: DMARC aggregate consumed, not delivered"):
          # Mechanism: recipient matches ReportSettings.inboundReportAddresses
          # + inboundReportForwarding=false -> inbound DATA goes to the report
          # analyzer INSTEAD of the mailbox (the pre-0.16
          # report.analysis.{addresses,forward} pair). The zip keeps its
          # report-shaped filename - the detector matches '!' / '.xml' in the
          # ATTACHMENT NAME. swaks --attach needs the @-prefix to read a FILE:
          # a bare path is attached as LITERAL STRING data with no filename=
          # header (host-verified 2026-09-16) - the analysis then silently
          # finds no report part.
          machine.succeed(
              "cp '${dmarcSample}' '/tmp/estadocuenta1.infonacot.gob.mx!example.com!1536853302!1536939702!2940.xml.zip'"
          )
          machine.succeed(
              "swaks --timeout 120 --server 127.0.0.1:25 "
              "--ehlo reporter.external.example "
              "--from reporter@external.example --to reports@example.test "
              "--header 'Subject: Report Domain: example.com' "
              "--body 'report-consumed-needle-9d2f' "
              "--attach-type application/zip "
              "--attach '@/tmp/estadocuenta1.infonacot.gob.mx!example.com!1536853302!1536939702!2940.xml.zip' "
              "> /tmp/swaks-report.log 2>&1"
          )
          machine.succeed("cat /tmp/swaks-report.log >&2")
          machine.succeed("! grep -q '<\\*\\*' /tmp/swaks-report.log")
          # 0.16: the /api/reports store read is GONE (REST API removed); the
          # parsed-report evidence lives in the journal instead - dumped here
          # for transcript-first follow-ups (metrics/alert rules read from
          # observed transcripts, never expectations).
          machine.succeed(
              "journalctl -u stalwart -b 0 -o cat > /tmp/journal-report.log"
          )
          machine.succeed("cat /tmp/journal-report.log >&2")
          # Consumed, never delivered: the analysis path returns before the
          # delivery queue - non-delivery is deterministic.
          machine.succeed(
              "imap-probe absent report-consumed-needle-9d2f reports@example.test '${testPass}' 30"
          )
          # CONTROL (E5.2, mirrors the 16b shape): a message to the SAME
          # report address carrying NO report part is delivered normally -
          # the absence above is report-specific, not address-wide.
          machine.succeed(
              "swaks --timeout 120 --server 127.0.0.1:25 "
              "--ehlo reporter.external.example "
              "--from reporter@external.example --to reports@example.test "
              "--header 'Subject: not a report' "
              "--body 'aggregate-control-needle-7e3a' "
              "> /tmp/swaks-agg-control.log 2>&1"
          )
          machine.succeed("cat /tmp/swaks-agg-control.log >&2")
          machine.succeed(
              "imap-probe wait aggregate-control-needle-7e3a reports@example.test '${testPass}'"
          )

      with subtest("native ingestion: ARF auth-failure report consumed, not delivered"):
          # C42 evidence gap (decision-batch: "the remaining runtime gap is
          # ONE e2e probe ... parked as test-polish"): 0.16 also analyses
          # inbound authentication-failure reports. Detection here is
          # MIME-typed, NOT filename-based (upstream
          # crates/smtp-report/src/arf/parse.rs: the message/feedback-report
          # part must carry a Feedback-Type field with a known value; the
          # multipart/report wrapper, the Subject, and the envelope sender
          # are never inspected - contrast the aggregate detector, which
          # keys on the attachment NAME). swaks --attach-type shapes the
          # part; the body carries the needle.
          machine.succeed(
              "cat > /tmp/arf-feedback.txt <<'EOF'\n"
              "Feedback-Type: auth-failure\n"
              "User-Agent: e2e-report-generator/1.0\n"
              "Version: 1\n"
              "Original-Mail-From: victim@external.example\n"
              "Original-Rcpt-To: reports@example.test\n"
              "Reported-Domain: external.example\n"
              "Source-IP: 203.0.113.9\n"
              "Authentication-Results: external.example; dmarc=fail "
              "header.from=external.example\n"
              "EOF"
          )
          machine.succeed(
              "swaks --timeout 120 --server 127.0.0.1:25 "
              "--ehlo reporter.external.example "
              "--from reporter@external.example --to reports@example.test "
              "--header 'Subject: Report Domain: external.example' "
              "--body 'arf-consumed-needle-4b8e' "
              "--attach-type message/feedback-report "
              "--attach '@/tmp/arf-feedback.txt' "
              "> /tmp/swaks-arf.log 2>&1"
          )
          machine.succeed("cat /tmp/swaks-arf.log >&2")
          machine.succeed("! grep -q '<\\*\\*' /tmp/swaks-arf.log")
          # Transcript-first: the whole journal is dumped BEFORE the verdict
          # so a red here carries its own evidence (the incoming-report.*
          # event names are not asserted - upstream is not evidence of what
          # the pin logs; this dump is how a future assertion gets pinned).
          machine.succeed(
              "journalctl -u stalwart -b 0 -o cat > /tmp/journal-arf.log"
          )
          machine.succeed("cat /tmp/journal-arf.log >&2")
          # Consumed, never delivered: analysis returns before the delivery
          # queue, so non-delivery is deterministic (same shape as the
          # aggregate subtest's proof).
          machine.succeed(
              "imap-probe absent arf-consumed-needle-4b8e reports@example.test '${testPass}' 30"
          )
          # CONTROL (excludes "reports@ swallows everything"): a message to
          # the SAME address carrying NO report part is delivered normally
          # (upstream: "messages to report addresses containing no report
          # are delivered normally"). The absence above is therefore
          # report-specific, not address-wide.
          machine.succeed(
              "swaks --timeout 120 --server 127.0.0.1:25 "
              "--ehlo reporter.external.example "
              "--from reporter@external.example --to reports@example.test "
              "--header 'Subject: not a report' "
              "--body 'control-delivered-needle-6c1d' "
              "> /tmp/swaks-control.log 2>&1"
          )
          machine.succeed("cat /tmp/swaks-control.log >&2")
          machine.succeed(
              "imap-probe wait control-delivered-needle-6c1d reports@example.test '${testPass}'"
          )

      with subtest("JMAP: session, mailboxes, and the delivered needle over the API"):
          # 0.16 moved the session endpoint (demo-VM transcript,
          # 2026-10-16): GET /jmap is 404; /.well-known/jmap answers 307
          # (location: /jmap/session) and -L lands on the session doc.
          # apiUrl is an ABSOLUTE https://hostname URL (pinned:
          # https://mail.demo.test/jmap/ on the demo VM) - unusable from
          # this DNS-less VM, so assert its shape, strip scheme+authority
          # with jq, and ride the loopback listener at the extracted path.
          # user2 is a roles:["user"] principal - exactly the adapter's
          # auth shape. All assertions are file-based (dump to /tmp,
          # grep/jq the file), never from expected output.
          machine.succeed(
              "curl -sS -o /dev/null -w '%{http_code}' "
              "http://127.0.0.1:8080/jmap > /tmp/jmap-old-code.txt"
              "&& { cat /tmp/jmap-old-code.txt >&2; grep -q 404 /tmp/jmap-old-code.txt; }"
          )
          machine.succeed(
              "curl -fsSL -u user2@example.test:${testPass} "
              "http://127.0.0.1:8080/.well-known/jmap -o /tmp/jmap-session.json"
          )
          machine.succeed("cat /tmp/jmap-session.json >&2")
          machine.succeed("grep -q 'user2@example.test' /tmp/jmap-session.json")
          machine.succeed("grep -q 'urn:ietf:params:jmap:mail' /tmp/jmap-session.json")
          machine.succeed("grep -q 'eventSourceUrl' /tmp/jmap-session.json")
          machine.succeed(
              "jq -j '.apiUrl | sub(\"^https?://[^/]+\"; \"\")' "
              "/tmp/jmap-session.json > /tmp/jmap-api-path.txt"
          )
          machine.succeed("cat /tmp/jmap-api-path.txt >&2")
          machine.succeed("grep -q '^/jmap/$' /tmp/jmap-api-path.txt")
          machine.succeed(
              "jq -j '.primaryAccounts[\"urn:ietf:params:jmap:mail\"]' "
              "/tmp/jmap-session.json > /tmp/jmap-acct.txt"
          )
          machine.succeed(
              "jq -n --rawfile acct /tmp/jmap-acct.txt "
              "'{using:[\"urn:ietf:params:jmap:core\",\"urn:ietf:params:jmap:mail\"],"
              "methodCalls:[[\"Mailbox/query\",{accountId:$acct},\"a\"],"
              "[\"Mailbox/get\",{accountId:$acct,"
              "\"#ids\":{resultOf:\"a\",name:\"Mailbox/query\",path:\"/ids\"}},\"b\"]]}' "
              "> /tmp/jmap-mb-req.json"
          )
          machine.succeed(
              "curl -fsS -u user2@example.test:${testPass} "
              "-H 'Content-Type: application/json' "
              "http://127.0.0.1:8080$(cat /tmp/jmap-api-path.txt) -o /tmp/jmap-mailboxes.json "
              "-d @/tmp/jmap-mb-req.json"
          )
          machine.succeed("cat /tmp/jmap-mailboxes.json >&2")
          machine.succeed(
              "jq -e '.methodResponses[] | select(.[0] == \"Mailbox/get\") "
              "| .[1].list[] | select(.role == \"inbox\")' "
              "/tmp/jmap-mailboxes.json > /dev/null"
          )
          machine.succeed(
              "jq -e '.methodResponses[] | select(.[0] == \"Mailbox/get\") "
              "| .[1].list[] | select(.role == \"junk\")' "
              "/tmp/jmap-mailboxes.json > /dev/null"
          )
          machine.succeed(
              "jq -n --rawfile acct /tmp/jmap-acct.txt "
              "'{using:[\"urn:ietf:params:jmap:core\",\"urn:ietf:params:jmap:mail\"],"
              "methodCalls:[[\"Email/query\",{accountId:$acct,"
              "filter:{text:\"needle-576a4565b70f5a4c\"}},\"a\"],"
              "[\"Email/get\",{accountId:$acct,"
              "\"#ids\":{resultOf:\"a\",name:\"Email/query\",path:\"/ids\"},"
              "properties:[\"subject\",\"mailboxIds\"]},\"b\"]]}' "
              "> /tmp/jmap-email-req.json"
          )
          machine.succeed(
              "curl -fsS -u user2@example.test:${testPass} "
              "-H 'Content-Type: application/json' "
              "http://127.0.0.1:8080$(cat /tmp/jmap-api-path.txt) -o /tmp/jmap-email.json "
              "-d @/tmp/jmap-email-req.json"
          )
          machine.succeed("cat /tmp/jmap-email.json >&2")
          machine.succeed(
              "jq -e '.methodResponses[] | select(.[0] == \"Email/get\") "
              "| .[1].list[] | select(.subject == \"e2e-needle\")' "
              "/tmp/jmap-email.json > /dev/null"
          )

      with subtest("JMAP push: EventSource delivers StateChange on a new mail"):
          # W6.6: the point-in-time needle query above cannot see stale-cache
          # classes; the PUSH side can. Extract the eventSourceUrl path the
          # same way as apiUrl (absolute https URL, DNS-less VM -> loopback),
          # listen in the background, deliver a fresh needle, and require a
          # StateChange event to arrive over the stream.
          # The session's eventSourceUrl is a TEMPLATE (literal
          # {types}/{closeafter}/{ping} placeholders - a raw GET is a 400,
          # observed 2026-10-19). Expand it with the probe-proven params
          # (demo VM 2026-10-18: types=Email, closeafter=no).
          machine.succeed(
              "jq -j '.eventSourceUrl | sub(\"^https?://[^/]+\"; \"\")' "
              "/tmp/jmap-session.json "
              "| sed -e 's/{types}/Email/' -e 's/{closeafter}/no/' -e 's/&ping={ping}//' "
              "> /tmp/es-path.txt"
          )
          machine.succeed("cat /tmp/es-path.txt >&2")
          machine.execute(
              "nohup python3 ${esListener}/bin/es-listen \"$(cat /tmp/es-path.txt)\" "
              "'user2@example.test:${testPass}' > /tmp/es.log 2>&1 &"
          )
          submit(
              "e2e-push",
              "needle-push-9c3f1a",
              "user2@example.test",
              "/tmp/swaks-push.log",
          )
          machine.succeed(
              "for i in $(seq 1 30); do "
              "grep -q StateChange /tmp/es.log 2>/dev/null && exit 0; "
              "sleep 1; done; "
              "cat /tmp/es.log >&2; exit 1"
          )

      with subtest("restart persistence: INBOX survives, admin stays locked"):
          # W6.5: restarting the SERVER must not re-run the provision
          # oneshot (an apply on every restart would fight runtime state;
          # the unit is ordered After=stalwart.service but is not bound to
          # its restarts) - pin the active-enter timestamp across it.
          machine.succeed(
              "systemctl show -p ActiveEnterTimestamp --value stalwart-provision.service "
              "> /tmp/prov-ts-before.txt"
          )
          machine.succeed("systemctl restart stalwart.service")
          machine.wait_for_unit("stalwart.service", timeout=120)
          machine.wait_for_open_port(993, timeout=180)
          machine.succeed("imap-probe wait needle-576a4565b70f5a4c")
          machine.succeed(
              "curl -fsS http://127.0.0.1:8080/jmap/session "
              "-o /tmp/jmap-anon-session2.json"
              "&& jq -e '.primaryAccounts == {}' /tmp/jmap-anon-session2.json > /dev/null"
          )
          machine.succeed(
              "systemctl show -p ActiveEnterTimestamp --value stalwart-provision.service "
              "> /tmp/prov-ts-after.txt"
          )
          machine.succeed(
              "cat /tmp/prov-ts-before.txt /tmp/prov-ts-after.txt >&2"
          )
          machine.succeed("diff /tmp/prov-ts-before.txt /tmp/prov-ts-after.txt")

      with subtest("no crashes"):
          machine.succeed(
              "journalctl -u stalwart -b 0 > /tmp/journal-full.log "
              + "&& ! grep -qiE 'panic|fatal error' /tmp/journal-full.log"
          )

      with subtest("wrapper rate limiter trips at runtime (M14 evidence)"):
          # CAPTURE-FIRST PROTOCOL (2026-10-19 single-observation refill
          # flake): the final still-gated probe once got a banner (burst
          # counts exact, immediate rerun green, config eval-identical).
          # If ANY assertion in this subtest fails again, the dump below
          # carries the flood journal + both probe logs + the limiter
          # metrics INTO THIS BUILD LOG - debug from that transcript,
          # never blind-rerun (a rerun destroys the bucket state).
          flood.wait_for_unit("stalwart.service", timeout=180)
          flood.wait_for_open_port(25, timeout=60)
          # CLOCK-ALIGNED WINDOW (source-proven at 1.2.2, unchanged at
          # 1.2.4 and 1.4.0:
          # crates/store/src/dispatch/lookup.rs RateWindow::new - the
          # bucket key carries `now / period`, so a 1m bucket refills at
          # every wall-clock :00, NOT 60 s after the first hit). A burst
          # that straddles a minute boundary refills for the 2 s probe
          # below: CI run 47112189601 (2026-12-03) burst at 13:15:59.4,
          # probe at 13:16:01.5, exactly 3 banners + 7 hangups in the
          # burst, then a banner - and the 2026-10-19 single-observation
          # flake is the same class. Park the VM in the first half of a
          # minute so burst and probe share one window.
          flood.succeed(
              "s=$(date +%S); if [ \"$s\" -gt 25 ]; then sleep $((61 - s)); fi"
          )
          # 10 rapid connections from one source IP: the wrapper's 3/1m
          # remote_ip bucket must allow exactly 3 banners; the rest are
          # pre-banner hangups (connection gating, ledger (m)). File-based
          # counting - never a producer|grep pipe (pipe-lint rule).
          flood.succeed(
              "rm -f /tmp/flood.log; for i in $(seq 1 10); do "
              "exec 3<>/dev/tcp/127.0.0.1/25; "
              "if IFS= read -r -t 10 line <&3; then echo \"$line\" >> /tmp/flood.log; "
              "else echo HANGUP >> /tmp/flood.log; fi; exec 3<&- 3>&-; done"
          )
          banners = flood.succeed("grep -c '^220' /tmp/flood.log || true").strip()
          hangups = flood.succeed("grep -c HANGUP /tmp/flood.log || true").strip()
          flood.succeed("cat /tmp/flood.log >&2")
          assert banners == "3", "expected exactly 3 banners (rate 3/1m), got " + banners
          assert hangups == "7", "expected 7 pre-banner hangups, got " + hangups
          # The 1m window must NOT refill after 2 s: a fresh connection is
          # still gated. This distinguishes the wrapper's 1m bucket from the
          # upstream default 5/1s burst limiter (which would have refilled).
          flood.succeed("sleep 2")
          flood.succeed(
              "exec 3<>/dev/tcp/127.0.0.1/25; "
              "if IFS= read -r -t 10 line <&3; then echo \"$line\" >> /tmp/flood2.log; "
              "else echo HANGUP >> /tmp/flood2.log; fi; exec 3<&- 3>&-"
          )
          flood.succeed("cat /tmp/flood2.log >&2")
          try:
              flood.succeed("grep -q HANGUP /tmp/flood2.log")
          except Exception:
              # Capture-first: preserve the evidence BEFORE the failure
              # propagates (files die with the VM; the build log survives).
              flood.succeed(
                  "journalctl -u stalwart -b 0 > /tmp/flood-journal.log "
                  "&& cat /tmp/flood-journal.log >&2"
              )
              flood.succeed("cat /tmp/flood.log /tmp/flood2.log >&2")
              flood.succeed(
                  "curl -fsS http://127.0.0.1:8080/metrics/prometheus "
                  "-o /tmp/flood-metrics.prom "
                  "&& cat /tmp/flood-metrics.prom >&2"
              )
              raise

      with subtest(
          "webhook tracer: a consumer's own row survives the wrapper's third apply"
      ):
          # The wrapper's op is an UPSERT on `url`, never a reconcile: a row
          # a consumer added by hand must survive the wrapper's plan being
          # applied again. Add one the way runtime provisioning does (the
          # phase-0 probe's accepted `create` shape, demo VM 2026-12-21),
          # apply the wrapper's plan a THIRD time by restarting the
          # provision oneshot, then read the class back: two rows, each url
          # exactly once.
          machine.succeed("cat ${consumerWebhookPlanFile} >&2")
          consumerApplyStatus = machine.execute(
              "STALWART_URL=http://127.0.0.1:8080 STALWART_USER=admin "
              "STALWART_PASSWORD=${common.testAdminSecret} "
              "${pkgs.lib.getExe cli} apply --file ${consumerWebhookPlanFile}"
              " > /tmp/consumer-webhook-apply.log 2>&1"
          )[0]
          machine.succeed("cat /tmp/consumer-webhook-apply.log >&2")
          assert consumerApplyStatus == 0, (
              "consumer webhook apply failed (exit {}) - see the "
              "/tmp/consumer-webhook-apply.log dump above".format(consumerApplyStatus)
          )
          machine.succeed("systemctl restart stalwart-provision.service")
          machine.wait_for_open_port(25, timeout=120)
          machine.wait_for_open_port(8080, timeout=60)
          machine.succeed(
              "STALWART_URL=http://127.0.0.1:8080 STALWART_USER=admin "
              "STALWART_PASSWORD=${common.testAdminSecret} "
              "${pkgs.lib.getExe cli} query WebHook --fields id,url,enable,level --json"
              " > /tmp/webhook-rows-3.json 2> /tmp/webhook-rows-3.err"
          )
          machine.succeed("cat /tmp/webhook-rows-3.json /tmp/webhook-rows-3.err >&2")
          machine.succeed(
              "jq -e -s --arg w 'http://127.0.0.1:8098/hooks/stalwart'"
              " --arg c 'https://siem.example.test/hook'"
              " 'flatten | length == 2"
              " and (map(select(.url == $w)) | length == 1)"
              " and (map(select(.url == $c)) | length == 1)'"
              " /tmp/webhook-rows-3.json > /dev/null"
          )
          # The wrapper's row kept its store id across the third apply: the
          # upsert patched the SAME row (0.16.27 transcript, 2026-12-23).
          machine.succeed(
              "jq -e -s --arg w 'http://127.0.0.1:8098/hooks/stalwart'"
              " --rawfile id /tmp/webhook-id.txt"
              " 'flatten | map(select(.url == $w))[0].id == $id'"
              " /tmp/webhook-rows-3.json > /dev/null"
          )
    '';
  }
