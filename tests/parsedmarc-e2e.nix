# End-to-end VM test for modules/dmarc-monitor.nix against the REAL
# vendored parsedmarc closure (11.3.0 on the pin's mailsuite 2.3.7;
# the wrapper default - the pin's own pkgs.parsedmarc 11.0.4 is a pin fact
# only), no mocks.
#
# WHY: tests/dmarc-eval.nix only proves the rendered configuration; this
# test proves the service actually COLLECTS: real DMARC reports (RFC 7489
# aggregate, RFC 8460 SMTP TLS-RPT, RFC 6591 forensic/failure) are mailed
# to the dmarc recipient, parsedmarc ingests them, and parsed JSON+CSV
# land in the wrapper's output directory - the zero-dependency file sink
# this wrapper exists to provide (no OpenSearch, no Splunk).
#
#   1. machine: provision.localMail (postfix + a [maildir] watch - since
#      the fe132422 pin (PR #566282) localMail no longer wires dovecot/
#      IMAP at all; nixpkgs' own localMail test rides the same shape)
#   2. A real upstream sample aggregate report (.xml.zip attachment) is
#      SMTP'd to dmarc@localhost
#   3. parsedmarc (watch=true) parses it and save_output() writes
#      aggregate.json/aggregate.csv into /var/lib/parsedmarc/reports
#      (verified against 11.x source: cli.py "if opts.output:" ->
#      __init__.py save_output with fixed filenames)
#   4. The StateDirectory/ReadWritePaths hardening from the wrapper is
#      what makes step 3 possible at all - the nixpkgs DynamicUser unit
#      prepares no writable state (the latent prod bug this fixes), so a
#      Permission denied here means the fix regressed.
#
# Sample report: the same upstream sample nixpkgs' own parsedmarc VM test
# uses (report_id 2940, org infonacot.gob.mx, policy domain example.com).
#
# TWO nodes, two collection shapes:
#   machine - maildir flow (the module's own localMail provision)
#   tls     - production-shaped IMAPS 993 polling over the WRAPPER's
#             settings.imap: the test owns the mail stack (dovecot +
#             postfix + dmarc user) since the module stopped providing
#             one (shape mirrors nixpkgs' parsedmarc-external-mail test);
#             self-signed cert with proper SANs, trusted machine-wide,
#             parsedmarc ssl=true with DEFAULT certificate verification
#             (parsedmarc only exposes skip_certificate_verification,
#             default off; mailsuite uses create_default_context() - full
#             chain + hostname checks)
{pkgs}: let
  common = import ./common.nix;

  # Shared fixture (tests/common.nix dmarcAggregateReport) - the same
  # upstream aggregate sample the header above describes.
  dmarcTestReport = common.dmarcAggregateReport pkgs;

  # RFC 6591 DMARC failure (forensic) report fixture: upstream's own
  # sample (multipart/report carrying a message/feedback-report part -
  # Feedback-Type auth-failure, Source-IP 10.10.10.10, Reported-Domain
  # domain.de, Delivery-Result smg-policy-action - plus a
  # message/rfc822 sample whose Subject header is the literal string
  # "Subject"). Pin note: the ORIGINAL samples/forensic/subject.eml
  # (still present at the aggregate fixture's rev f45ab94e) is
  # MALFORMED - its blank separator lines contain a single space, so
  # the stdlib email parser folds them into the previous header and
  # parse_report_email's payload walk (__init__.py:2088-2123, pinned
  # 11.0.1) never sees Feedback-Type -> InvalidDMARCReport "is not a
  # valid report" (reproduced host-side against the pinned package,
  # 2026-09-23, before any VM run). Upstream repaired those bytes when
  # renaming forensic->failure (commit ae1e5adb, PR #659); this pins
  # the repaired artifact verbatim. save_output then writes
  # failure.json/failure.csv and samples/<subject>.eml UNCONDITIONALLY
  # once output is set (the save_failure flag only gates network
  # sinks, cli.py:2117-2130), and append_json skips empty inputs - so
  # failure.json existing at all proves a forensic report was parsed.
  forensicSampleReport = pkgs.fetchurl {
    name = "failure-sample-report";
    url = "https://github.com/domainaware/parsedmarc/raw/ae1e5adb6609946209278b2bf3f633c752a09383/samples/failure/DMARC%20Failure%20Report%20for%20domain.de%20(mail-from=sharepoint@domain.de,%20ip=10.10.10.10).eml";
    sha256 = "0prhfmph6rr41c1x1m4jy4ga9i6p46l3xf7ymrbfpqx59c2kwj6j";
  };

  # Forensic BREADTH fixtures (2026-10-05): two more upstream failure
  # reports at the same repaired rev, adding three timezone conversions
  # (+0800 netease, +0000 linkedin besides the +0200 domain.de one) and
  # two more reporter shapes (netease: bounce VERP mail-from + cardinal.com
  # reported domain; linkedin: .crlf line endings, null original_mail_from,
  # recipient@linkedin.com rcpt). Host-dry-run GREEN first against the
  # pinned parser via scripts/host-parse-fixture.py (report_type=failure,
  # arrival_date_utc transcribed from those runs) - parser-vs-fixture
  # blame settled before any VM run, per AGENTS.md.
  neteaseSampleReport = pkgs.fetchurl {
    name = "netease-failure-report";
    url = "https://github.com/domainaware/parsedmarc/raw/ae1e5adb6609946209278b2bf3f633c752a09383/samples/failure/%5BNetease%20DMARC%20Failure%20Report%5D%20Rent%20Reminder.eml";
    sha256 = "sha256-YyqROU+Qq2bWqszbE+UKWjq7zLVIZR9z9VACoqvuBuE=";
  };
  linkedinSampleReport = pkgs.fetchurl {
    name = "linkedin-failure-report";
    url = "https://github.com/domainaware/parsedmarc/raw/ae1e5adb6609946209278b2bf3f633c752a09383/samples/failure/dmarc_ruf_report_linkedin.crlf.eml";
    sha256 = "sha256-aegJU+XZopkjx3t70/3yN5e9Xn963/zRpoK42VytR/g=";
  };

  # RFC 8460 SMTP TLS-RPT fixture (fields mirror RFC 8460 A.2; the parser's
  # REQUIRED fields are organization-name, date-range, contact-info,
  # report-id, policies[] with policy.{policy-type,policy-domain} +
  # summary.{total-successful,total-failure}-session-count - verified
  # against the pinned parsedmarc 11.0.1 parse_smtp_tls_report_json and
  # _parse_smtp_tls_report_policy). RFC 8460 sends these as
  # application/tlsrpt+json attachments - the content type parsedmarc's
  # mailbox poll routes to parse_smtp_tls_report_json (__init__.py:2118).
  # Inline (not fetchurl): zero moving parts, byte-stable forever.
  smtpTlsReport = pkgs.writeText "smtp-tls-report" (builtins.toJSON {
    organization-name = "Company-X";
    date-range = {
      start-datetime = "2026-09-22T00:00:00Z";
      end-datetime = "2026-09-22T23:59:59Z";
    };
    contact-info = "sts-reporting@company-x.example";
    report-id = "5065427c-23d3-47ca-b6e0-946ea0e8c4be";
    policies = [
      {
        policy = {
          policy-type = "sts";
          policy-domain = "company-y.example";
          policy-string = [
            "version: STSv1"
            "mode: testing"
            "mx: *.mail.company-y.example"
            "max_age: 86400"
          ];
          mx-host-pattern = ["*.mail.company-y.example"];
        };
        summary = {
          total-successful-session-count = 5324;
          total-failure-session-count = 303;
        };
        failure-details = [
          {
            result-type = "certificate-expired";
            sending-mta-ip = "2001:db8:abcd:0012::1";
            receiving-mx-hostname = "*.mail.company-y.example";
            receiving-mx-helo = "mail.company-y.example";
            failed-session-count = 137;
          }
        ];
      }
    ];
  });

  # Mails the sample report as a .xml.zip attachment (cribbed from
  # nixpkgs nixos/tests/parsedmarc: parsedmarc extracts report files by
  # attachment extension .xml/.xml.gz/.zip).
  sendEmail = pkgs.writeScriptBin "send-email" ''
    #!${pkgs.python3.interpreter}
    import smtplib
    from email import encoders
    from email.mime.base import MIMEBase
    from email.mime.multipart import MIMEMultipart
    from email.mime.text import MIMEText

    sender_email = "dmarc_tester@fake.domain"
    receiver_email = "dmarc@localhost"

    message = MIMEMultipart()
    message["From"] = sender_email
    message["To"] = receiver_email
    message["Subject"] = "DMARC test"

    message.attach(MIMEText("Testing parsedmarc", "plain"))

    attachment = MIMEBase("application", "zip")

    with open("${dmarcTestReport}", "rb") as report:
        attachment.set_payload(report.read())

    encoders.encode_base64(attachment)

    attachment.add_header(
        "Content-Disposition",
        "attachment; filename= estadocuenta1.infonacot.gob.mx!example.com!1536853302!1536939702!2940.xml.zip",
    )

    message.attach(attachment)
    text = message.as_string()

    with smtplib.SMTP('localhost') as server:
        server.sendmail(sender_email, receiver_email, text)
        server.quit()

    # SMTP TLS-RPT (RFC 8460) probe: the _smtp._tls rua mailto lands in the
    # SAME mailbox as DMARC rua - one poll must carry both report types.
    tls_message = MIMEMultipart()
    tls_message["From"] = sender_email
    tls_message["To"] = receiver_email
    tls_message["Subject"] = "Report Domain: company-y.example Submitter: Company-X"

    tls_attachment = MIMEBase("application", "tlsrpt+json")
    with open("${smtpTlsReport}", "rb") as report:
        tls_attachment.set_payload(report.read())
    encoders.encode_base64(tls_attachment)
    tls_attachment.add_header(
        "Content-Disposition", "attachment", filename="company-y.example!5065427c.json"
    )
    tls_message.attach(tls_attachment)
    tls_text = tls_message.as_string()

    with smtplib.SMTP('localhost') as server:
        server.sendmail(sender_email, receiver_email, tls_text)
        server.quit()

    # RFC 6591 forensic/failure probe: the ruf (forensic) address rides
    # the SAME poll. Sent VERBATIM (raw upstream .eml bytes) - a real
    # reporter artifact, not a hand-reconstructed MIME tree.
    with open("${forensicSampleReport}", "rb") as report:
        forensic_bytes = report.read()

    with smtplib.SMTP('localhost') as server:
        server.sendmail(sender_email, receiver_email, forensic_bytes)
        server.quit()

    # Breadth probes (2026-10-05): two more real reporter artifacts -
    # different timezones (+0800/+0000 vs +0200), CRLF line endings
    # (linkedin), a VERP bounce mail-from (netease). All three parse
    # green under the pinned parser host-side before this VM run.
    with open("${neteaseSampleReport}", "rb") as report:
        netease_bytes = report.read()

    with smtplib.SMTP('localhost') as server:
        server.sendmail(sender_email, receiver_email, netease_bytes)
        server.quit()

    with open("${linkedinSampleReport}", "rb") as report:
        linkedin_bytes = report.read()

    with smtplib.SMTP('localhost') as server:
        server.sendmail(sender_email, receiver_email, linkedin_bytes)
        server.quit()
  '';

  # Self-signed cert fixture for the TLS node. SANs matter: mailsuite's
  # default verification context does HOSTNAME checks against the
  # configured host, not just chain validation - a bare CN-only cert
  # fails with a hostname mismatch. The tls node connects as
  # host = "127.0.0.1" (IP literal), so the load-bearing SAN is
  # IP:127.0.0.1 - and the full login proof passed against it
  # (imap-login "Logged in: ... TLS", parsedmarc-e2e runs 2-3
  # transcripts 2026-10-28): Python's ssl match_hostname DOES verify
  # IP entries in subjectAltName, not just DNS names.
  #
  # DISTINCTION vs bind-e2e's testCert (2026-10-23): both use `-days 3650`
  # but the failure modes differ. Here the cert is CLIENT-TRUST only (the
  # probe passes it as a cafile); an expired one fails LOUDLY at
  # verification, so a long validity is convenience, not load-bearing. In
  # bind-e2e the same number IS load-bearing: stalwart silently falls back
  # to its rcgen runtime cert when the pinned one expires (the 2026-10-19
  # -days 2 incident), so shortening THAT one reintroduces a time bomb.
  # Do not "harmonize" the two.
  imapTestCert =
    pkgs.runCommand "dmarc-imap-test-cert" {
      nativeBuildInputs = [pkgs.openssl];
    } ''
      mkdir -p $out
      openssl req -x509 -newkey rsa:2048 -sha256 -days 3650 -nodes \
        -keyout $out/key.pem -out $out/cert.pem \
        -subj "/CN=localhost" \
        -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
    '';
in
  pkgs.testers.runNixOSTest {
    name = "parsedmarc-e2e";

    nodes.machine = {...}: {
      imports = [../modules/dmarc-monitor.nix];

      virtualisation.memorySize = 2048;

      services = {
        dmarc-monitor = {
          enable = true;
          # parsedmarc 11 does DNS at PARSE time (reverse-DNS map, geolocation)
          # against Cloudflare/Google by default (constants.py
          # RECOMMENDED_DNS_NAMESERVERS = 1.1.1.1, 8.8.8.8) - in the DNS-less
          # VM every lookup stalls and parsing never completes. offline=true
          # skips all online enrichment ([general] offline, cli.py:778).
          settings.general.offline = true;
        };

        # The nixpkgs parsedmarc module's localMail provision at the
        # fe132422 pin (PR #566282 reworked it): postfix + the dmarc user
        # + a [maildir] watch merged into services.parsedmarc.settings -
        # NO dovecot, NO [imap] leg (the IMAP-polling proof moved to the
        # `tls` node, which owns its mail stack). The wrapper's own
        # contributions stay in force: general.output=/var/lib/parsedmarc/reports,
        # heavy sinks off, StateDirectory/ReadWritePaths on the unit.
        # Delivery semantics (pinned from the green run's journal,
        # 2026-10-28 run 5): postfix 3.11.7 local(8) delivers into a
        # MAILDIR TREE at /var/spool/mail/dmarc - "status=sent (delivered
        # to maildir)" - because the module's mail_spool_directory
        # default carries a TRAILING SLASH (postfix's maildir-delivery
        # trigger); not an mbox file.
        # Collapsed attrset (statix W20 robustness - a dotted
        # parsedmarc.<key> pair trips W20 the moment a second one appears,
        # tests/parsedmarc-e2e.nix tls node + AGENTS.md Working rules).
        parsedmarc = {
          provision = {
            geoIp = false;
            localMail = {
              enable = true;
              hostname = "localhost";
            };
          };
        };
      };

      environment.systemPackages = [
        sendEmail
        pkgs.jq
      ];
    };

    # Production-shaped IMAPS variant: since the fe132422 pin (PR #566282)
    # the module's localMail provides NO mail server, so this node owns the
    # stack outright (shape mirrors nixpkgs' parsedmarc-external-mail
    # test): dovecot IMAPS 993 with a machine-trusted fixture cert +
    # postfix delivering into the dmarc user's Maildir, and parsedmarc
    # polling it through the WRAPPER's settings.imap with ssl=true and
    # DEFAULT verification (create_default_context: chain + hostname).
    nodes.tls = {
      config,
      lib,
      ...
    }: {
      imports = [../modules/dmarc-monitor.nix];

      virtualisation.memorySize = 2048;

      # Trust the fixture CA machine-wide so mailsuite's default
      # verification context accepts the chain.
      security.pki.certificateFiles = ["${imapTestCert}/cert.pem"];

      # The IMAP login user (localMail used to create it; test-owned now).
      # isNormalUser: PAM unix auth + a home dir for the ~/Maildir postfix
      # delivers into (postfix home_mailbox below).
      users.users.dmarc = {
        isNormalUser = true;
        password = "dmarc-imap-fixture-pass";
      };

      services = {
        dovecot2 = {
          enable = true;
          # PAM passdb for the dmarc user's login (the 2.4 module ships no
          # passdb by default - enablePAM adds passdb/userdb + the PAM
          # service; plaintext-password unix auth).
          enablePAM = true;
          settings = {
            # Dovecot 2.4 REQUIRES explicit version pins (base-module
            # assertions). The VM's storage is ephemeral, so pin both to
            # the shipped package version (the auto-update variant).
            dovecot_config_version = config.services.dovecot2.package.version;
            dovecot_storage_version = config.services.dovecot2.package.version;
            protocols.imap = true;
            # Must match postfix's home_mailbox below so the IMAP INBOX is
            # exactly the Maildir postfix writes.
            mail_driver = "maildir";
            mail_path = "~/Maildir";
            # Implicit TLS on 993 (imap-login "TLS," marker in the journal
            # is asserted below as the positive handshake proof).
            ssl = "required";
            # Dovecot 2.4 cert key names (the NixOS module's own rename
            # assertion names them; 2.3 was ssl_cert/ssl_key). NO "<" prefix:
            # that is dovecot's read-value-from-file syntax - the module inlines
            # the file contents into dovecot.conf and doveconf then dies parsing
            # the first PEM line as a path (observed in this test, 2026-09-15).
            ssl_server_cert_file = "${imapTestCert}/cert.pem";
            ssl_server_key_file = "${imapTestCert}/key.pem";
          };
        };

        postfix = {
          enable = true;
          settings.main = {
            myhostname = "localhost";
            mydestination = "localhost";
            myorigin = "localhost";
            # Deliver INTO the Maildir dovecot serves (postfix local(8)
            # default is the mbox in /var/mail, which dovecot's maildir
            # INBOX would never see).
            home_mailbox = "Maildir/";
          };
        };

        # The wrapper path (production shape): the consumer's imap block
        # rides services.dmarc-monitor.settings; the password is a store
        # path STRING, which the module's imap.password apply wraps into
        # {_secret = ...} - exercising the ini secret-replacement path.
        dmarc-monitor = {
          enable = true;
          settings = {
            general.offline = true;
            imap = {
              host = "127.0.0.1";
              port = 993;
              ssl = true;
              user = "dmarc";
              password = "${pkgs.writeText "dmarc-imap-password" "dmarc-imap-fixture-pass"}";
            };
          };
        };
      };

      # Boot-race resilience (fixture-level): parsedmarc connects to IMAPS
      # at start; if it wins the race against dovecot's 993 listener it exits
      # 1. The nixpkgs unit ships no Restart policy, so one lost race would
      # leave it dead - a poller daemon should retry (SystemNix layers the
      # same intent via startLimitBurst on the consumer side).
      #
      # DynamicUser: the module computes it as `!localMail.enable` = true
      # here, while its ExecStartPre chowns the ini to User=dmarc - a name
      # that EXISTS statically on this node (dovecot PAM + Maildir need
      # it). Force the static shape: systemd would reuse the static user
      # anyway; pinning it removes the dynamic-allocation corner from the
      # fixture entirely (StateDirectory re-owns /var/lib/parsedmarc to
      # the static dmarc).
      systemd.services.parsedmarc.serviceConfig = {
        DynamicUser = lib.mkForce false;
        Restart = "on-failure";
        RestartSec = "2s";
      };

      environment.systemPackages = [
        sendEmail
        pkgs.jq
      ];
    };

    testScript = ''
      start_all()

      machine.wait_for_unit("postfix.service")
      machine.wait_for_unit("parsedmarc.service")
      machine.wait_for_open_port(25, timeout=60)

      # The wrapper must render a clean unit BEFORE any report exists:
      # the heavy sinks stay out of the config (the maildir flow carries
      # no secret; the tls node below asserts the secret-replacement
      # contract on its [imap] leg).
      machine.succeed(
          # The WRAPPER's contract is that no sink TARGET is configured:
          # no splunk_hec section, no hosts line anywhere in the ini.
          "! grep -qiE '^\\[splunk_hec\\]' /run/parsedmarc/parsedmarc.ini"
      )
      machine.succeed(
          "! grep -qiE '^hosts' /run/parsedmarc/parsedmarc.ini"
      )
      machine.succeed(
          # The strip workaround's OWN contract, asserted directly: with
          # OpenSearch off, nixpkgs still renders an inert host-less
          # [opensearch] section (cert_path/ssl are typed and survive
          # the module's null/[]/{} filter; PR #566282 renamed the
          # option 2026-10-28 at the fe132422 pin) - it must be provably
          # GONE from the runtime ini. parsedmarc merely STARTING is
          # necessary but not sufficient: cli.py only refuses a section
          # that is present AND hosts-less.
          "! grep -qiE '^\\[opensearch\\]' /run/parsedmarc/parsedmarc.ini"
      )
      machine.succeed(
          # ini renders key=value with NO spaces (parsedmarc.nix flips
          # mkKeyValueDefault "=") - verified against the rendered file.
          "grep -q '^output=/var/lib/parsedmarc/reports$' /run/parsedmarc/parsedmarc.ini"
      )

      with subtest("aggregate report mailed into the local mailbox is parsed"):
          machine.succeed("send-email >&2")
          # IMAP IDLE/watch -> parse -> save_output is async; poll for the
          # fixed filenames (save_output writes aggregate.json/csv, verified
          # against parsedmarc 11.0.1 __init__.py save_output).
          machine.wait_until_succeeds(
              # Healthy parse is ~9 s; 300 s rides out a cache-throttled,
              # build-saturated CI runner (2026-11-01: 120 s died there,
              # same class as the bind-e2e TimeoutStartSec lesson)
              # without making a slow-but-working parse flaky.
              "test -s /var/lib/parsedmarc/reports/aggregate.json",
              timeout=300,
          )

      with subtest("parsed aggregate JSON carries the report's identity"):
          # report_id 2940, org "XYZ Corporation", policy domain example.com
          # - the parsed XML's OWN metadata: the sample FILENAME says
          # infonacot.gob.mx but the XML body's org_name is XYZ Corporation
          # (verified by parsing the fixture with the pinned parsedmarc).
          # Plain `jq -e '.[] | select(...)': NO -s slurp (it would wrap the
          # array and make select test the inner array instead of reports).
          machine.succeed(
              "jq -e '.[] | select(.report_metadata.report_id == \"2940\")' "
              "/var/lib/parsedmarc/reports/aggregate.json"
          )
          machine.succeed(
              "jq -e '.[] | select(.report_metadata.org_name == \"XYZ Corporation\")' "
              "/var/lib/parsedmarc/reports/aggregate.json"
          )
          machine.succeed(
              "jq -e '.[] | select(.policy_published.domain == \"example.com\")' "
              "/var/lib/parsedmarc/reports/aggregate.json"
          )

      with subtest("CSV sink carries the same report"):
          # Row count, not mere existence: `test -s` alone would pass on a
          # header-only or truncated sink. The parsed report must produce a
          # header line plus at least one data row.
          machine.succeed(
              "test \"$(wc -l < /var/lib/parsedmarc/reports/aggregate.csv)\" -ge 2"
          )
          machine.succeed(
              "grep -q 'example.com' /var/lib/parsedmarc/reports/aggregate.csv"
          )

      with subtest("SMTP TLS-RPT report rides the same mailbox poll"):
          # RFC 8460 reports arrive as application/tlsrpt+json mail in the
          # rua mailbox; parsedmarc 11 classifies them inside the SAME poll
          # (no separate TLS-RPT config) and save_output writes fixed
          # filenames smtp_tls.json/csv next to the aggregate sink
          # (11.0.1 __init__.py save_output defaults). The TLS-RPT DNS
          # record itself is the DNS-estate's job (_smtp._tls TXT, see the
          # go-live runbook).
          machine.wait_until_succeeds(
              "test -s /var/lib/parsedmarc/reports/smtp_tls.json",
              timeout=300,
          )
          machine.succeed(
              "jq -e '.[] | select(.organization_name == \"Company-X\")' "
              "/var/lib/parsedmarc/reports/smtp_tls.json"
          )
          machine.succeed(
              "jq -e '.[] | select(.policies[0].policy_domain == \"company-y.example\")' "
              "/var/lib/parsedmarc/reports/smtp_tls.json"
          )
          machine.succeed(
              "jq -e '.[] | select(.policies[0].failure_details[0].result_type == \"certificate-expired\")' "
              "/var/lib/parsedmarc/reports/smtp_tls.json"
          )
          machine.succeed(
              "test \"$(wc -l < /var/lib/parsedmarc/reports/smtp_tls.csv)\" -ge 2"
          )

      with subtest("forensic failure report rides the same mailbox poll"):
          # RFC 6591 ruf reports reach the SAME mailbox; parsedmarc 11
          # classifies them via the message/feedback-report MIME part and
          # save_output writes failure.json/csv plus the raw sample into
          # samples/ (named after the sample's own Subject header run
          # through get_filename_safe_string - "Subject.eml" here). The
          # delivery_result assertion proves the normalization path:
          # "smg-policy-action" -> "policy" (parse_failure_report).
          try:
              machine.wait_until_succeeds(
                  "test -s /var/lib/parsedmarc/reports/failure.json",
                  timeout=300,
              )
          except Exception:
              # Diagnosability: a parse refusal logs only a warning and
              # the mail is archived to Invalid - the 2026-09-23 red run
              # left no console evidence and had to be re-derived
              # host-side. Surface the poller journal on timeout.
              machine.succeed("journalctl -u parsedmarc -b 0 -o cat >&2")
              raise
          machine.succeed(
              "jq -e '.[] | select(.feedback_type == \"auth-failure\")' "
              "/var/lib/parsedmarc/reports/failure.json"
          )
          machine.succeed(
              "jq -e '.[] | select(.reported_domain == \"domain.de\")' "
              "/var/lib/parsedmarc/reports/failure.json"
          )
          machine.succeed(
              "jq -e '.[] | select(.source.ip_address == \"10.10.10.10\")' "
              "/var/lib/parsedmarc/reports/failure.json"
          )
          machine.succeed(
              "jq -e '.[] | select(.delivery_result == \"policy\")' "
              "/var/lib/parsedmarc/reports/failure.json"
          )
          machine.succeed(
          "jq -e '.[] | select(.parsed_sample.subject == \"Subject\")' "
          "/var/lib/parsedmarc/reports/failure.json"
          )
          machine.succeed(
          "test -s '/var/lib/parsedmarc/reports/samples/Subject.eml'"
          )
          # arrival_date_utc conversions (host-dry-run transcripts,
          # scripts/host-parse-fixture.py 2026-10-05): +0200 -> 09:20:27,
          # +0800 -> 08:48:42, +0000 -> 02:09:00 - one UTC normalization
          # assertion per reporter timezone.
          machine.succeed(
          "jq -e '.[] | select(.arrival_date_utc == \"2018-10-01 09:20:27\")' "
          "/var/lib/parsedmarc/reports/failure.json"
          )
          machine.succeed(
          "jq -e '.[] | select(.arrival_date_utc == \"2018-09-28 08:48:42\")' "
          "/var/lib/parsedmarc/reports/failure.json"
          )
          machine.succeed(
          "jq -e '.[] | select(.arrival_date_utc == \"2019-04-30 02:09:00\")' "
          "/var/lib/parsedmarc/reports/failure.json"
          )
          # Breadth probes' distinguishing fields (same transcripts):
          # netease carries a VERP bounce mail-from and cardinal.com as
          # the reported domain; linkedin has a null original_mail_from
          # and a linkedin.com rcpt (its .crlf shape is what parses).
          machine.succeed(
          "jq -e '.[] | select(.reported_domain == \"cardinal.com\")' "
          "/var/lib/parsedmarc/reports/failure.json"
          )
          machine.succeed(
          "jq -e '.[] | select(.original_rcpt_to == \"recipient@linkedin.com\")' "
          "/var/lib/parsedmarc/reports/failure.json"
          )
          machine.succeed(
          "test \"$(wc -l < /var/lib/parsedmarc/reports/failure.csv)\" -ge 4"
          )
          machine.succeed(
              "grep -q 'domain.de' /var/lib/parsedmarc/reports/failure.csv"
          )

      with subtest("no file-output errors: StateDirectory fix holds"):
          # A "File output Error" in the journal is the exact symptom of the
          # DynamicUser-writes-to-root-owned-path bug the wrapper's
          # StateDirectory/ReadWritePaths addition fixes. Dump to a file, then
          # grep the file: under pipefail, `journalctl | grep -q` EPIPEs
          # journalctl when grep exits early, and the negated form can
          # phantom-green (metrics-curl lesson, 2026-09-15).
          machine.succeed(
              "journalctl -u parsedmarc -b 0 -o cat > /tmp/journal-parsedmarc.log"
          )
          machine.succeed("cat /tmp/journal-parsedmarc.log >&2")
          machine.succeed(
              "! grep -qi 'File output Error' /tmp/journal-parsedmarc.log"
          )
          machine.succeed(
              "! grep -qi 'Permission denied' /tmp/journal-parsedmarc.log"
          )

      with subtest("IP database cache dir is writable by the service user"):
          # This VM runs offline (no download, so parsedmarc never
          # warns), but the unit must still hand the process a writable
          # cache: without XDG_CACHE_HOME a DynamicUser parsedmarc picks
          # /.cache/parsedmarc, read-only under ProtectSystem=strict,
          # and re-downloads the IP database on every start (host
          # reproduction 2026-12-03). Shape-only proof here; dmarc-eval
          # pins the Environment line.
          machine.succeed(
              "systemctl show parsedmarc -p CacheDirectory --value > /tmp/cache-dir.txt"
          )
          machine.succeed("grep -qx parsedmarc /tmp/cache-dir.txt")
          # The running process's REAL environ (not `systemctl show`,
          # which expands the %C specifier): the specifier must have
          # resolved to the unit's cache directory for the dynamic user.
          machine.succeed(
              "systemctl show parsedmarc -p MainPID --value > /tmp/pid.txt"
          )
          machine.succeed("test \"$(cat /tmp/pid.txt)\" -gt 1")
          machine.succeed(
              "tr '\\0' '\\n' < /proc/$(cat /tmp/pid.txt)/environ > /tmp/env.txt"
          )
          machine.succeed("cat /tmp/env.txt >&2")
          machine.succeed(
              "grep -qx XDG_CACHE_HOME=/var/cache/parsedmarc /tmp/env.txt"
          )
          machine.succeed(
              "stat -c '%a %u' /var/cache/parsedmarc > /tmp/cache-stat.txt"
          )
          machine.succeed("cat /tmp/cache-stat.txt >&2")
          # parsedmarc refuses a cache dir that is root-owned or carries
          # a group/other write bit; find prints the path only in those
          # cases. Transcripts: "755 <uid>" for a static user (this VM
          # pins User=dmarc), "700"/"755 <dynamic uid>" for a DynamicUser.
          machine.succeed(
              "find /var/cache/parsedmarc -maxdepth 0 -user root > /tmp/cache-bad.txt"
          )
          machine.succeed(
              "find /var/cache/parsedmarc -maxdepth 0 -perm /022 >> /tmp/cache-bad.txt"
          )
          machine.succeed("cat /tmp/cache-bad.txt >&2")
          machine.succeed("! grep -q . /tmp/cache-bad.txt")

      # --- TLS node: the production-shaped IMAPS collection path ----------
      tls.wait_for_unit("postfix.service")
      tls.wait_for_unit("dovecot.service")
      tls.wait_for_open_port(993, timeout=60)
      # parsedmarc may still be in its boot-race restart loop; wait for it
      # to settle into active after the listener exists.
      tls.wait_for_unit("parsedmarc.service")

      # Secret-replacement contract (rode the machine node's [imap] leg
      # until fe132422; this node owns the [imap] section now): the
      # writeText password _secret must be MATERIALIZED in the runtime
      # ini - a positive proof, stronger than grepping for an unexpanded
      # placeholder shape (the module's replace-secret writes the hash and
      # swaps it for the file contents at unit start).
      tls.succeed(
          "grep -q 'dmarc-imap-fixture-pass' /run/parsedmarc/parsedmarc.ini"
      )

      with subtest("TLS variant: report collected over IMAPS 993"):
          # The runtime ini must carry the production shape: ssl=True on
          # port 993 (the module's ini generator renders bools Python-style,
          # "True"/"False" - parsedmarc.nix mkValueString), and NO
          # skip_certificate_verification escape hatch (mailsuite then
          # verifies chain + hostname via its default context against the
          # machine-trusted fixture cert).
          tls.succeed("grep -q '^ssl=True$' /run/parsedmarc/parsedmarc.ini")
          tls.succeed("grep -q '^port=993$' /run/parsedmarc/parsedmarc.ini")
          tls.succeed(
              "! grep -q 'skip_certificate_verification' /run/parsedmarc/parsedmarc.ini"
          )
          tls.succeed("send-email >&2")
          tls.wait_until_succeeds(
              "test -s /var/lib/parsedmarc/reports/aggregate.json",
              timeout=300,
          )
          tls.succeed(
              "jq -e '.[] | select(.report_metadata.report_id == \"2940\")' "
              "/var/lib/parsedmarc/reports/aggregate.json"
          )
          # If certificate verification had failed, parsedmarc would
          # crash-loop at the IMAP connect and the JSON above would never
          # exist; assert the journal shows no TLS failures all the same.
          tls.succeed(
              "journalctl -u parsedmarc -b 0 -o cat > /tmp/journal-tls.log"
          )
          tls.succeed("cat /tmp/journal-tls.log >&2")
          tls.succeed(
              "! grep -qiE 'CERTIFICATE_VERIFY_FAILED|SSL:.+(WRONG|FAILED)' /tmp/journal-tls.log"
          )
          # POSITIVE handshake proof (not just failure absence), from the
          # dovecot journal: IMAPS logins carry the ", TLS," marker
          # (transcript-verified 2026-09-16: `imap-login: Logged in:
          # user=<dmarc>, method=PLAIN, ..., TLS, session=...`; the plain
          # machine's non-TLS logins log "secured" without TLS).
          tls.succeed(
              "journalctl -u dovecot -b 0 -o cat > /tmp/journal-dovecot.log && { "
              "cat /tmp/journal-dovecot.log >&2; "
              "grep -E 'imap-login: Logged in: user=<dmarc>.* TLS, session=' /tmp/journal-dovecot.log; }"
          )

      with subtest("TLS variant: forensic breadth fixtures ride the same IMAPS poll"):
          # Coverage gap closed (2026-10-26): the Netease + LinkedIn failure
          # fixtures previously rode the PLAINTEXT node only. send-email
          # mails every fixture to both nodes, so the TLS node's failure
          # sink proves the production-shaped IMAPS path carries the
          # breadth set too. Values are the host-dry-run transcripts the
          # plaintext node already pins (scripts/host-parse-fixture.py,
          # 2026-10-05) - parsing is transport-independent; the run proves
          # the TRANSPORT, the asserted values are the proven ones.
          try:
              tls.wait_until_succeeds(
                  "test -s /var/lib/parsedmarc/reports/failure.json",
                  timeout=300,
              )
          except Exception:
              tls.succeed("journalctl -u parsedmarc -b 0 -o cat >&2")
              raise
          tls.succeed(
              "jq -e '.[] | select(.reported_domain == \"cardinal.com\")' "
              "/var/lib/parsedmarc/reports/failure.json"
          )
          tls.succeed(
              "jq -e '.[] | select(.original_rcpt_to == \"recipient@linkedin.com\")' "
              "/var/lib/parsedmarc/reports/failure.json"
          )
          # One UTC normalization per breadth timezone over IMAPS: +0800
          # (netease) and +0000 (linkedin).
          tls.succeed(
              "jq -e '.[] | select(.arrival_date_utc == \"2018-09-28 08:48:42\")' "
              "/var/lib/parsedmarc/reports/failure.json"
          )
          tls.succeed(
              "jq -e '.[] | select(.arrival_date_utc == \"2019-04-30 02:09:00\")' "
              "/var/lib/parsedmarc/reports/failure.json"
          )
          # All three forensic fixtures arrived on this node as well.
          tls.succeed(
              "test \"$(wc -l < /var/lib/parsedmarc/reports/failure.csv)\" -ge 4"
          )
    '';
  }
