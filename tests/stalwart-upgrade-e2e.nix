# In-place 1.x UPGRADE rehearsal e2e (TODO row "In-place 1.x upgrade
# drill at every server advance"; plan task T20, 2026-12-30): ONE VM
# boots the PREVIOUS server train (the pin's `stalwart_1`, 1.2.4 at the
# 23bf3288 pin), stores a needle mail, then switches to the vendored
# train (`package`, 1.4.0) the way a host deploys - `switch-to-configuration
# switch` - and the NEW binary opens the SAME store in place. No store
# copy, no migration tool: this is the "upgrade in place" a 1.2.x host
# takes when its flake input advances.
#
# Shape (the 2026-10-17 lesson, tests/stalwart-migrate-e2e.nix header:
# a switch to a FOREIGN eval-config toplevel stopped backdoor.service and
# wedged the driver): the next generation is a SPECIALISATION of the
# booted system, the idiom of nixos/tests/activation/*.nix and
# nixos/tests/userborn.nix. It inherits the whole parent config,
# test instrumentation included, so the driver keeps its channel; only
# units whose definition changed restart (the server: new binary, new
# config.json).
#
# Subtests:
#   1. train N-1: boots, the boot-time apply finishes, the RUNNING
#      binary is the pin's package (version and /proc/<pid>/exe dumps)
#   2. a needle mail is stored through authenticated submission (587)
#   3. the switch: the server runs the vendored binary, the store is
#      the same directory (inode-stable marker file), the apply after
#      the switch is green
#   4. the account and the stored mail survive: IMAP login + needle
#   5. the role-permission one-shot of the release notes: ONE restart
#      with STALWART_UPDATE_ROLE_PERMISSIONS=true adds the 1.4.0
#      calendar-link permissions to the roles 1.2.4 created
#   6. the declarative plan still applies on the upgraded store
{
  pkgs,
  package ? (pkgs.callPackage ../pkgs/stalwart_1/package.nix {}),
  previousPackage ? pkgs.stalwart_1,
}: let
  inherit (pkgs) lib;

  # The drill is only a drill while the pin's line is OLDER than the
  # vendored one. When the pin advances past it, name the previous train
  # explicitly (previousPackage = <the last vendored train>) instead of
  # letting the test switch sideways or down.
  previous = assert lib.assertMsg (
    lib.versionOlder previousPackage.version package.version
  ) "stalwart-upgrade-e2e: the previous train (stalwart_1 ${previousPackage.version}) is not older than the vendored server (${package.version}); point previousPackage at the previous train"; previousPackage;

  common = import ./common.nix;
  testPass = "testpass-upgrade-4bQw";
  needle = "upgrade-inplace-needle-9c2e";

  mkUser = name: {
    "@type" = "User";
    inherit name;
    domainId = "#domain";
    roles."@type" = "User";
    credentials = [
      {
        "@type" = "Password";
        secret = [testPass];
      }
    ];
  };

  # The provision CLI - ABSOLUTE store path, never a PATH lookup (same
  # seam as stalwart-migrate-1x-e2e).
  cli = pkgs.stalwart-cli;

  nodeConfig = {...}: {
    imports = [
      ../modules/mail-server.nix
      common.dnslessVmPatches
      common.testAdminSecretModule
    ];

    system.stateVersion = "26.05";
    services.mail-server = {
      enable = true;
      hostname = "upgrade.test";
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
      (common.imapWait pkgs)
    ];
    virtualisation.memorySize = 2048;
  };
in
  pkgs.testers.runNixOSTest {
    name = "stalwart-upgrade-e2e";

    # Test-level v2 cpu for EVERY node (tests/common.nix v2CpuPatches):
    # both server lines are 1.x and need x86-64-v2.
    defaults = common.v2CpuPatches;

    nodes.machine = {...}: {
      imports = [nodeConfig];
      # Train N-1, the PREVIOUS server line. A plain set beats the
      # module's mkDefault (the vendored package).
      services.stalwart.package = previous;
      # Train N: a specialisation of this same system, reachable in the
      # VM as /run/current-system/specialisation/next-train and inside
      # the booted system's closure (system.switch.enable turns itself
      # on for specialisations, nixos/lib/testing/nixos-test-base.nix).
      # mkForce: the parent's plain set and this one would clash.
      specialisation.next-train.configuration = {
        services.stalwart.package = lib.mkForce package;
      };
    };

    testScript = ''
      start_all()

      with subtest("train N-1: boots, the boot-time apply finishes, serves"):
          machine.wait_for_unit("stalwart.service", timeout=180)
          # Ports 25 and 8080 are BUILT-IN listeners and answer while the
          # boot-time apply still runs: wait for the apply to FINISH
          # (its trailing reload restarts the server once), then re-wait
          # the provisioned ports (AGENTS rule d).
          machine.wait_for_unit("stalwart-provision.service", timeout=240)
          for port in (25, 587, 993, 8080):
              machine.wait_for_open_port(port, timeout=120)
          machine.succeed(
              'test "$(systemctl show -p Result --value '
              'stalwart-provision.service)" = success'
          )
          # TRANSCRIPT-FIRST version pin: name the RUNNING binary
          # (unit definition AND /proc/<pid>/exe), never only the
          # package the flake builds.
          machine.succeed(
              "${previous}/bin/stalwart --version > /tmp/server-version-before.dump"
          )
          machine.succeed(
              "sh -c 'pid=$(systemctl show -p MainPID --value stalwart.service); "
              "readlink \"/proc/$pid/exe\" > /tmp/running-exe-before.dump'"
          )
          machine.succeed(
              "cat /tmp/server-version-before.dump /tmp/running-exe-before.dump >&2"
          )
          machine.succeed("grep -qx '${previous.version}' /tmp/server-version-before.dump")
          machine.succeed(
              "grep -qF '${previous}/bin/stalwart' /tmp/running-exe-before.dump"
          )
          # The store directory the next train must open in place.
          machine.succeed("test -d /var/lib/stalwart")
          machine.succeed("stat -c %i /var/lib/stalwart > /tmp/store-inode-before.dump")
          machine.succeed("touch /var/lib/stalwart/same-store-marker")

      with subtest("train N-1: a needle mail is stored for user1"):
          # Authenticated submission on 587 (the e2e's proven no-stall
          # shape): the upgrade proof cares about the STORE content.
          machine.wait_for_open_port(587, timeout=120)
          machine.succeed(
              "swaks --timeout 120 --server 127.0.0.1:587 --tls "
              "--auth PLAIN --auth-user user1@upgrade.test "
              "--auth-password '${testPass}' "
              "--from user1@upgrade.test --to user1@upgrade.test "
              "--body ${needle} > /tmp/swaks-seed.log 2>&1"
          )
          machine.succeed("cat /tmp/swaks-seed.log >&2")
          machine.succeed("imap-wait user1@upgrade.test '${testPass}' ${needle}")

      with subtest("switch: the next train's generation switches in place"):
          machine.succeed(
              "test -x /run/current-system/specialisation/next-train/bin/switch-to-configuration"
          )
          # The dump is UNCONDITIONAL (the exit code propagates after
          # it): a redirected, success-only dump never runs on the
          # round it is needed.
          machine.succeed(
              "sh -c '/run/current-system/specialisation/next-train/bin/switch-to-configuration "
              "switch > /tmp/switch.log 2>&1; rc=$?; cat /tmp/switch.log >&2; exit $rc'"
          )
          machine.wait_for_unit("stalwart.service", timeout=180)
          # The switch restarts a unit whose definition changed; the
          # provision unit is only re-run when its plan changed. WAIT for
          # it either way (never restart an apply in flight).
          machine.wait_for_unit("stalwart-provision.service", timeout=240)
          for port in (25, 587, 993, 8080):
              machine.wait_for_open_port(port, timeout=180)
          machine.succeed(
              'test "$(systemctl show -p Result --value '
              'stalwart-provision.service)" = success'
          )
          machine.succeed(
              "${package}/bin/stalwart --version > /tmp/server-version-after.dump"
          )
          machine.succeed(
              "sh -c 'pid=$(systemctl show -p MainPID --value stalwart.service); "
              "readlink \"/proc/$pid/exe\" > /tmp/running-exe-after.dump'"
          )
          machine.succeed(
              "stat -c %i /var/lib/stalwart > /tmp/store-inode-after.dump"
          )
          machine.succeed(
              "cat /tmp/server-version-after.dump /tmp/running-exe-after.dump "
              "/tmp/store-inode-before.dump /tmp/store-inode-after.dump >&2"
          )
          machine.succeed("grep -qx '${package.version}' /tmp/server-version-after.dump")
          machine.succeed(
              "grep -qF '${package}/bin/stalwart' /tmp/running-exe-after.dump"
          )
          # Same store directory, not a rebuilt one.
          machine.succeed("test -f /var/lib/stalwart/same-store-marker")
          machine.succeed(
              "cmp /tmp/store-inode-before.dump /tmp/store-inode-after.dump"
          )

      with subtest("after the switch: the account and the stored mail survive"):
          machine.succeed("imap-wait user1@upgrade.test '${testPass}' ${needle}")

      with subtest("roles: what train N-1 left its default roles"):
          # TRANSCRIPT-FIRST: the dump is the evidence; the two absent
          # permissions are the ones the 1.4.0 release introduced
          # (crates/common/src/manager/defaults.rs, read at v1.4.0).
          machine.succeed(
              "sh -c 'PW=$(cat /etc/test-admin-secret); "
              "${cli}/bin/stalwart-cli --url http://127.0.0.1:8080 "
              "--user admin --password \"$PW\" query Role --json "
              "--fields description,enabledPermissions "
              "> /tmp/role-perms-before.dump 2>&1'"
          )
          machine.succeed("cat /tmp/role-perms-before.dump >&2")
          machine.succeed("grep -q 'System Administrator' /tmp/role-perms-before.dump")
          machine.succeed("! grep -q sysCalendarLinkGet /tmp/role-perms-before.dump")
          machine.succeed("! grep -q calendarLinkPublish /tmp/role-perms-before.dump")

      with subtest(
          "post-upgrade one-shot: STALWART_UPDATE_ROLE_PERMISSIONS adds the 1.4.0 permissions"
      ):
          # The upgrade instruction of the server release, here on a
          # store the PREVIOUS SERVER opened in place (the migrated-store
          # variant is stalwart-migrate-1x-e2e): ONE restart with the
          # variable set adds every default permission newer than the
          # store's roles. The unit env goes in through a RUNTIME
          # drop-in under /run.
          machine.succeed("mkdir -p /run/systemd/system/stalwart.service.d")
          machine.succeed(
              "sh -c 'echo \"[Service]\"; "
              "echo \"Environment=STALWART_UPDATE_ROLE_PERMISSIONS=true\"' "
              "> /run/systemd/system/stalwart.service.d/90-update-role-permissions.conf"
          )
          machine.succeed(
              "systemctl daemon-reload && systemctl restart stalwart.service"
          )
          machine.wait_for_open_port(8080, timeout=180)
          machine.wait_for_open_port(993, timeout=180)
          machine.succeed(
              "sh -c 'PW=$(cat /etc/test-admin-secret); "
              "${cli}/bin/stalwart-cli --url http://127.0.0.1:8080 "
              "--user admin --password \"$PW\" query Role --json "
              "--fields description,enabledPermissions "
              "> /tmp/role-perms-after.dump 2>&1'"
          )
          machine.succeed(
              "rm /run/systemd/system/stalwart.service.d/90-update-role-permissions.conf"
          )
          machine.succeed("systemctl daemon-reload")
          machine.succeed("cat /tmp/role-perms-after.dump >&2")
          machine.succeed("grep -q sysCalendarLinkGet /tmp/role-perms-after.dump")
          machine.succeed("grep -q calendarLinkPublish /tmp/role-perms-after.dump")

      with subtest("post-upgrade: the declarative plan still applies"):
          # A deploy's re-apply: the unit is active (exited) - its
          # apply finished at boot and, if its plan changed, again in
          # the switch - so a restart here starts a clean run with the
          # NEXT train's plan on the upgraded store.
          machine.succeed("systemctl restart stalwart-provision.service")
          machine.wait_for_open_port(8080, timeout=180)
          machine.wait_for_open_port(993, timeout=180)
          machine.succeed(
              'test "$(systemctl show -p Result --value '
              'stalwart-provision.service)" = success'
          )
          machine.succeed("imap-wait user1@upgrade.test '${testPass}' ${needle}")
    '';
  }
