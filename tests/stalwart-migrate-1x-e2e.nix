# 0.16 -> 1.0 store-migration REHEARSAL e2e (the gold-standard gate
# before any live 1.x flip; owner decision 2026-11-05 "all latest").
# Same TWO-NODE shape as stalwart-migrate-e2e.nix (0.15 -> 0.16): no
# in-VM switch-to-configuration ever runs; the store travels through the
# testers framework's writable /tmp/shared (virtfs).
#
# The boundary under test is HARDER than 0.15 -> 0.16: Stalwart 1.0.0
# redesigned the database layout and renumbered every numeric id space
# (stalwartlabs/stalwart-migrate SCHEMA_CHANGES.md), so RAW store copies
# are unsafe - only the official stalwart-migrate tool may produce a v1
# store: the vendored pkgs/stalwart-migrate, v1.2.0 since 2026-12-28
# (v1.1.0 from 2026-12-13; the tool that writes stores for the server
# line this flake deploys - 1.2.0 requires a server >= 1.3.1; the pin's
# 1.1.0 and 1.0.9 and a v1.0.6 vendor copy served the earlier trains).
# Verified facts
# this test is built on:
#   - the tool's exact-match schema gate (source-v016/adapter/mod.rs)
#     reads the store's DATABASE_SCHEMA_VERSION; 0.16.26 and 0.16.27 BOTH
#     ship schema 6 (stalwart crates/common/src/lib.rs at both tags), so
#     the pin's pkgs.stalwart_0_16 (0.16.26 at fe132422, 0.16.27 at
#     c555305 and 23bf3288) seeds a store the tool accepts despite the README's
#     "v0.16.27" prose (VM-proven HERE).
#   - `prepare` is interactive by design; `prepare --non-interactive`
#     only VALIDATES an existing answers.toml. The rehearsal drives the
#     interactive prompt through a pty (util-linux `script`) feeding
#     newlines = accept the RECOMMENDED answer everywhere, then Enter on
#     the final "Write answers.toml [Y/n]".
#   - target config.json shape (tool README) == the wrapper module's own
#     0.16+ config.json shape: top-level {"@type":"RocksDb","path":...}
#     (modules/stalwart-module/default.nix settings default).
#
# Subtests:
#   1. mig016 (the 0.16 line, PINNED - the wrapper default is the vendored 1.x
#      line since the 2026-11-15 flip): provision applies, a needle
#      mail is delivered to user1 and visible over IMAP (pre-state proof)
#   2. handoff: stop, tar the store to /tmp/shared
#   3. mig1x (vendored 1.x) baseline: virgin store + plan apply green
#      (the store-swap baseline, stalwart-e2e-v1 proves the battery)
#   4. migration: extract the 0.16 store locally, prepare (pty,
#      all-recommended), run --final --yes --owner <stalwart uid:gid>
#   5. cutover: the 1.x binary boots on the migrated store; user1's 0.16 password
#      authenticates over IMAP and the needle mail survived
#   6. versions: the in-guest `stalwart --version` / `stalwart-migrate
#      --version` dumps equal the versions this flake builds (transcript
#      names both ends of the "tool X -> server Y" claim)
#   7. post-upgrade one-shot: ONE restart with
#      STALWART_UPDATE_ROLE_PERMISSIONS=true (runtime unit drop-in) adds
#      the permissions the server release introduced to the migrated
#      default roles (the 1.4.0 calendar-link set since 2026-12-28)
#   8. orphan purge + plan apply: the migrated Tracer row rides a NEW
#      opaque id (id spaces renumbered) and 1.x allows exactly ONE
#      journal tracer - the runbook deletes provisioned Tracers via the
#      CLI, then the declarative plan applies clean
{
  pkgs,
  package ? (pkgs.callPackage ../pkgs/stalwart_1/package.nix {}),
  migrate ? (pkgs.callPackage ../pkgs/stalwart-migrate/package.nix {}),
}: let
  common = import ./common.nix;
  testPass = "testpass-x7Kk-9mQw";
  needle = "migrate1x-needle-7f3a";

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

  # IMAP wait-probe (login + INBOX scan for a body needle). Retry loop
  # because delivery is asynchronous; TLS is self-signed by the wrapper.
  imapWait = pkgs.writers.writePython3Bin "imap-wait" {} ''
    import imaplib
    import ssl
    import sys
    import time

    user, password, needle = sys.argv[1], sys.argv[2], sys.argv[3]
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
                        p[1] for p in msg if isinstance(p, tuple)
                    )
                    if needle.encode() in body:
                        print(f"needle present as {num.decode()}")
                        sys.exit(0)
                last_err = "needle not in any fetched message"
        except Exception as err:
            last_err = repr(err)
        time.sleep(3)
    print(f"imap-wait failed: {last_err}", file=sys.stderr)
    sys.exit(1)
  '';

  # The provision CLI - ABSOLUTE store path in the purge script, never
  # a bare `stalwart-cli` PATH lookup. Historically load-bearing: the
  # pin's 1.0.13 could not parse a 1.x schema (unknown variant `sieve`,
  # 2026-11-05); the pin ships 2.0.1 since 2026-12-02.
  cli = pkgs.stalwart-cli;

  # Minimal account plan shared by both nodes (same domain via hostname).
  nodeConfig = {...}: {
    imports = [
      ../modules/mail-server.nix
      common.dnslessVmPatches
      common.testAdminSecretModule
    ];

    system.stateVersion = "26.05";
    services.mail-server = {
      enable = true;
      hostname = "migrate1x.test";
      admin.secretFile = "/etc/test-admin-secret";
    };

    services.stalwart.provision.objects.Account = {
      reconcile = true;
      match = ["name"];
      objects.user1 = mkUser "user1";
    };

    environment.systemPackages = [
      pkgs.jq
      pkgs.swaks
      imapWait
    ];
    virtualisation.memorySize = 2048;
  };
in
  pkgs.testers.runNixOSTest {
    name = "stalwart-migrate-1x-e2e";

    # Test-level v2 cpu for EVERY node (structurally unforgottable,
    # tests/common.nix v2CpuPatches): the 1.x binary needs x86-64-v2.
    defaults = common.v2CpuPatches;

    nodes = {
      # PIN the 0.16 line: the migration under test seeds a REAL 0.16
      # store (schema 6) - the wrapper default is the vendored 1.x line
      # since the 2026-11-15 flip, and a 1.x binary cannot seed it
      # (poison class). Plain set beats the module's mkDefault.
      mig016 = {...}: {
        imports = [nodeConfig];
        services.stalwart.package = pkgs.stalwart_0_16;
      };

      mig1x = {...}: {
        imports = [nodeConfig];
        # Plain list: the module system CONCATENATES this onto the
        # shared nodeConfig's packages (a config.X ++ self-reference in
        # a module that also defines X would recurse).
        services.stalwart.package = package;
        environment.systemPackages = [
          migrate
        ];
      };
    };

    testScript = ''
      start_all()

      with subtest("mig016: the 0.16 wrapper stack provisions and serves"):
          mig016.wait_for_unit("stalwart.service", timeout=180)
          mig016.wait_for_open_port(25, timeout=120)
          mig016.wait_for_open_port(8080, timeout=120)
          mig016.succeed(
              'test "$(systemctl show -p Result --value '
              'stalwart-provision.service)" = success'
          )
          # The provision unit's trailing reload action RESTARTS stalwart
          # after apply (the "Stopping Stalwart Server" journal line);
          # re-wait the ports or the first swaks races the restart window
          # (round-1 lesson, same discipline as stalwart-e2e's machine
          # node).
          mig016.wait_for_open_port(25, timeout=120)
          mig016.wait_for_open_port(8080, timeout=120)

      with subtest("mig016: needle mail delivered to user1 over IMAP"):
          # Authenticated submission on 587 (the e2e's proven no-stall
          # shape): a port-25 delivery from an EXTERNAL sender stalls
          # past swaks --timeout on the RCPT policy lookups (SPF/PTR/
          # DMARC for the external domain, ~30-45 s each serialized
          # behind one response in the DNS-less VM, round-2 transcript).
          # The migration proof cares about the STORE content, not the
          # ingress path.
          mig016.wait_for_open_port(587, timeout=120)
          mig016.succeed(
              "swaks --timeout 120 --server 127.0.0.1:587 --tls "
              "--auth PLAIN --auth-user user1@migrate1x.test "
              "--auth-password '${testPass}' "
              "--from user1@migrate1x.test --to user1@migrate1x.test "
              "--body ${needle} > /tmp/swaks-seed.log 2>&1"
          )
          mig016.succeed("cat /tmp/swaks-seed.log >&2")
          mig016.succeed("imap-wait user1@migrate1x.test '${testPass}' ${needle}")

      with subtest("handoff: stopped 0.16 store travels to the share"):
          mig016.succeed("systemctl stop stalwart.service")
          mig016.succeed("systemctl stop stalwart-provision.service || true")
          # tar, not cp -a: virtfs rejects chown; ownership/modes travel
          # INSIDE the archive (same lesson as stalwart-migrate-e2e).
          mig016.succeed(
              "tar -C /var/lib -cf /tmp/shared/store016.tar stalwart"
          )
          mig016.succeed("test -s /tmp/shared/store016.tar")

      with subtest("mig1x baseline: the vendored 1.x package provisions a virgin store"):
          mig1x.wait_for_unit("stalwart.service", timeout=180)
          mig1x.wait_for_open_port(25, timeout=120)
          mig1x.wait_for_open_port(8080, timeout=120)
          mig1x.succeed(
              'test "$(systemctl show -p Result --value '
              'stalwart-provision.service)" = success'
          )
          # Same post-reload re-wait as mig016.
          mig1x.wait_for_open_port(25, timeout=120)
          mig1x.wait_for_open_port(8080, timeout=120)

      with subtest("migration: extract, prepare (pty, recommended), final run"):
          mig1x.succeed(
              "systemctl stop stalwart.service; "
              "systemctl stop stalwart-provision.service || true"
          )
          # The final target is the module's OWN live store path: empty it
          # of the virgin store first (the tool requires an empty target).
          mig1x.succeed("rm -rf /var/lib/stalwart")
          mig1x.succeed("mkdir -p /var/lib/premigrate")
          mig1x.succeed(
              "tar -C /var/lib/premigrate -xf /tmp/shared/store016.tar"
          )
          mig1x.succeed("test -d /var/lib/premigrate/stalwart/db")
          mig1x.succeed(
              "cat > /run/source-config.json <<'EOF'\n"
              '{"@type": "RocksDb", "path": "/var/lib/premigrate/stalwart/db"}\n'
              "EOF"
          )
          mig1x.succeed(
              "cat > /run/target-config.json <<'EOF'\n"
              '{"@type": "RocksDb", "path": "/var/lib/stalwart/db"}\n'
              "EOF"
          )
          mig1x.succeed("mkdir -p /var/lib/migrate-state")
          # prepare is interactive by design: drive it through a pty,
          # answering every question with Enter (= the recommended
          # answer) and confirming the answers.toml write. The log is
          # dumped UNCONDITIONALLY before the exit code propagates
          # (round-3 lesson: a redirected, success-only dump is a
          # dump that never runs on the round you need it).
          mig1x.succeed(
              "sh -c 'yes \"\" | head -200 | script -qec " # vm-pipe-ok: pty feeder (200 Enters), rc propagated below
              '"stalwart-migrate prepare '
              "--source /run/source-config.json "
              "--state /var/lib/migrate-state\" /dev/null "
              "> /tmp/prepare.log 2>&1; "
              "rc=$?; head -c 12000 /tmp/prepare.log >&2; "
              "tail -c 8000 /tmp/prepare.log >&2; exit $rc'"
          )
          mig1x.succeed("test -f /var/lib/migrate-state/answers.toml")
          owner = mig1x.succeed(
              "id -u stalwart | tr -d '\\n'; echo -n :; id -g stalwart"
          ).strip()
          mig1x.succeed(
              "sh -c 'stalwart-migrate run --final --yes "
              "--source /run/source-config.json "
              "--target /run/target-config.json "
              "--state /var/lib/migrate-state "
              f"--owner {owner} > /tmp/run-final.log 2>&1; "
              "rc=$?; tail -c 12000 /tmp/run-final.log >&2; exit $rc'"
          )
          mig1x.succeed("test -f /var/lib/migrate-state/final-report.txt")
          mig1x.succeed("test -d /var/lib/stalwart/db")

      with subtest("cutover: the 1.x binary serves the migrated store"):
          # The 0.16 store guard (modules/stalwart-module/default.nix) is
          # a shell heuristic: non-empty db dir + no marker = pre-0.16
          # store, refuse. The rehearsal wiped the dataDir (the tool
          # requires an empty target), taking the virgin-boot marker with
          # it; the migrate-written 1.0 store then trips the heuristic.
          # Use the guard's OWN documented escape hatch for "this store
          # was migrated by other means" - which is literally true here.
          # A live pbx flip does NOT need this (its marker survives from
          # the 0.16 era); the consumer-flip runbook owns that note.
          mig1x.succeed("touch /var/lib/stalwart/v016-store-migrated")
          mig1x.succeed("systemctl start stalwart.service")
          mig1x.wait_for_unit("stalwart.service", timeout=180)
          mig1x.wait_for_open_port(25, timeout=120)
          mig1x.wait_for_open_port(8080, timeout=120)
          # The 0.16 password and the delivered mail both survived the
          # id-space renumbering: login + needle fetch over IMAP.
          mig1x.succeed("imap-wait user1@migrate1x.test '${testPass}' ${needle}")

      with subtest("versions: the store was written by the tool under test"):
          # TRANSCRIPT-FIRST version pin (2026-12-14): the rehearsal's
          # claim "tool X -> server Y" rested on evaluation alone - name
          # both binaries in the transcript and assert the versions the
          # flake builds, so a bump that silently kept an old closure
          # cannot pass. File dumps, never a pipe (CONTRIBUTING "The gate").
          mig1x.succeed(
              "${package}/bin/stalwart --version > /tmp/server-version.dump"
          )
          mig1x.succeed(
              "${migrate}/bin/stalwart-migrate --version > /tmp/migrate-version.dump"
          )
          mig1x.succeed(
              "cat /tmp/server-version.dump /tmp/migrate-version.dump >&2"
          )
          mig1x.succeed(
              "grep -qx '${package.version}' /tmp/server-version.dump"
          )
          mig1x.succeed(
              "grep -qx 'stalwart-migrate ${migrate.version}' /tmp/migrate-version.dump"
          )

      with subtest("post-upgrade: default roles in the migrated store"):
          # 1.2.x post-upgrade VM-check (TODO_LIST "MIGRATED stores" row,
          # question (a)): whether a store written by stalwart-migrate
          # gets the 1.x default roles on first 1.x boot. TRANSCRIPT-FIRST
          # (AGENTS: no assertion without a transcript): the strings
          # below are the ones `query Role` printed on the migrated
          # store (run 2026-12-03, /tmp/migrate-1x-run1.log).
          mig1x.succeed(
              "sh -c 'PW=$(cat /etc/test-admin-secret); "
              "run() { ${cli}/bin/stalwart-cli --url http://127.0.0.1:8080 "
              "--user admin --password \"$PW\" \"$@\"; }; "
              "run query Role > /tmp/roles.dump 2>&1; "
              "run query SpamFilterMaintenance "
              "> /tmp/sfm.dump 2>&1 || true; "
              "run describe Role > /tmp/roles-schema.dump 2>&1 || true; "
              "run describe SpamFilterMaintenance "
              "> /tmp/sfm-schema.dump 2>&1 || true; "
              "echo \"=== query Role ===\" >&2; "
              "cat /tmp/roles.dump >&2; "
              "echo \"=== query SpamFilterMaintenance ===\" >&2; "
              "cat /tmp/sfm.dump >&2; "
              "echo \"=== describe SpamFilterMaintenance ===\" >&2; "
              "cat /tmp/sfm-schema.dump >&2'"
          )
          mig1x.succeed("grep -q 'System Administrator' /tmp/roles.dump")
          mig1x.succeed(
              "grep -q 'Tenant Administrator' /tmp/roles.dump"
          )
          mig1x.succeed("grep -qw Group /tmp/roles.dump")
          mig1x.succeed("grep -qw User /tmp/roles.dump")
          # NO assertion on /tmp/sfm.dump: the SpamFilterMaintenance
          # update task (TODO row (b)) is NOT CLI-queryable - cli 2.0.1
          # answers `error: unknown object: SpamFilterMaintenance`
          # (run-1 transcript; the 1.2.x source - checked at 1.2.2 and
          # 1.2.4, the scheduling condition re-read at 1.4.0 - schedules it
          # into the
          # task queue at BOOT only when no SpamRule objects exist and
          # no spam_filter_rules_url is set, crates/common/src/manager/
          # defaults.rs, and TaskStatus::now() dequeues it right after).
          # No grounded stable observable for "singleton present" - the
          # dump stays transcript-only for the runbook question.

      with subtest(
          "post-upgrade one-shot: STALWART_UPDATE_ROLE_PERMISSIONS adds the 1.4.0 permissions"
      ):
          # The upgrade instruction of the server release, proven on a
          # MIGRATED store - 1.2.4's on 2026-12-14 (sysBrandingGet +
          # sysBrandingUpdate, System Administrator 435 -> 437), 1.4.0's on
          # 2026-12-28: default roles created by an earlier version lack
          # the calendar-link permissions; ONE restart with
          # STALWART_UPDATE_ROLE_PERMISSIONS=true adds them
          # (crates/common/src/manager/defaults.rs, read at v1.4.0: every
          # default permission newer than V1_0_0_LAST_PERMISSION that a
          # default role neither enables nor disables). On the 2026-12-28
          # run the store was written by stalwart-migrate 1.2.0, which
          # already carries the v1.3 permissions into the migrated roles
          # (sysBrandingGet is in the BEFORE dump), so the one-shot adds
          # exactly the 1.4.0 set and nothing else: System Administrator
          # 475 -> 480 (+ the five sysCalendarLink*), Group 270 -> 276 and
          # User 292 -> 298 (+ those five and calendarLinkPublish), Tenant
          # Administrator 53 unchanged. TRANSCRIPT-FIRST: the counts are
          # evidence (printed by the cat below); the assertions are the
          # before/after presence of one named permission of each shape.
          # The unit env goes in through a RUNTIME
          # drop-in under /run: the wrapper's only static env surface is
          # services.stalwart.environmentFile.
          mig1x.succeed(
              "sh -c 'PW=$(cat /etc/test-admin-secret); "
              "${cli}/bin/stalwart-cli --url http://127.0.0.1:8080 "
              "--user admin --password \"$PW\" query Role --json "
              "--fields description,enabledPermissions "
              "> /tmp/role-perms-before.dump 2>&1'"
          )
          mig1x.succeed("mkdir -p /run/systemd/system/stalwart.service.d")
          mig1x.succeed(
              "sh -c 'echo \"[Service]\"; "
              "echo \"Environment=STALWART_UPDATE_ROLE_PERMISSIONS=true\"' "
              "> /run/systemd/system/stalwart.service.d/90-update-role-permissions.conf"
          )
          mig1x.succeed(
              "systemctl daemon-reload && systemctl restart stalwart.service"
          )
          mig1x.wait_for_open_port(8080, timeout=180)
          mig1x.succeed(
              "sh -c 'PW=$(cat /etc/test-admin-secret); "
              "${cli}/bin/stalwart-cli --url http://127.0.0.1:8080 "
              "--user admin --password \"$PW\" query Role --json "
              "--fields description,enabledPermissions "
              "> /tmp/role-perms-after.dump 2>&1'"
          )
          mig1x.succeed(
              "rm /run/systemd/system/stalwart.service.d/90-update-role-permissions.conf"
          )
          mig1x.succeed("systemctl daemon-reload")
          mig1x.succeed(
              "cat /tmp/role-perms-before.dump /tmp/role-perms-after.dump >&2"
          )
          mig1x.succeed("grep -q sysBrandingGet /tmp/role-perms-after.dump")
          mig1x.succeed(
              "! grep -q sysCalendarLinkGet /tmp/role-perms-before.dump"
          )
          mig1x.succeed(
              "! grep -q calendarLinkPublish /tmp/role-perms-before.dump"
          )
          mig1x.succeed("grep -q sysCalendarLinkGet /tmp/role-perms-after.dump")
          mig1x.succeed(
              "grep -q calendarLinkPublish /tmp/role-perms-after.dump"
          )

      with subtest("orphan purge: journal tracers the migration brought over"):
          # stalwart-migrate carries the 0.16-era Tracer row into the v1
          # store under a NEW opaque id (every id space is renumbered).
          # The wrapper's Tracer reconcile matches "*": x:Tracer has NO
          # label property, so the plan can never destroy the orphan -
          # and 1.x reload validation enforces "Only one journal tracer
          # is allowed" (round-gate transcript 2026-11-15). RUNBOOK STEP:
          # with the 1.x server serving the migrated store, delete every
          # provisioned Tracer before the plan applies (the plan
          # recreates the wrapper's own; this store holds ONLY the
          # orphan - a live store must filter to Journal-type tracers
          # here, consumer Log/Otel tracers are unaffected by the cap).
          mig1x.succeed(
              "sh -c 'set -e; PW=$(cat /etc/test-admin-secret); "
              "run() { ${cli}/bin/stalwart-cli --url http://127.0.0.1:8080 "
              "--user admin --password \"$PW\" \"$@\"; }; "
              "echo \"raw tracer query (transcript-first):\" >&2; "
              "run query Tracer >&2 || exit 1; "
              "ids=$(run query Tracer | grep \"  Journal \" | sed \"s/ .*//\"); " # vm-pipe-ok: extraction pump, empty ids checked below
              "if [ -n \"$ids\" ]; then "
              "printf \"%s\\n\" \"$ids\" | run delete Tracer --stdin; fi'"
          )

      with subtest("post-cutover: the declarative plan still applies"):
          mig1x.succeed("systemctl start stalwart-provision.service")
          mig1x.succeed(
              'test "$(systemctl show -p Result --value '
              'stalwart-provision.service)" = success'
          )
    '';
  }
