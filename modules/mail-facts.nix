# services.mail-facts: the receiver half of delivery facts (honest
# e-mail tracking, plan task T08; the design and plan are
# docs/planning/2026-12-19_16-40_SUPERB-honest-email-tracking-design-and-pareto-plan.html).
#
# WHAT IT IS. One unit, `mail-facts.service`, running the service of the
# private repository `mail-facts`. It takes the server's SIGNED webhook
# batches - the `WebHook` tracer the wrapper renders through
# `services.mail-server.deliveryTracking.webhook` - verifies each batch's
# `X-Signature` with the shared HMAC key, and turns the events into
# per-message delivery facts (the service's own plan tasks T09 to T11; it
# reads the environment names below, five always and four when configured).
# This module is
# everything around the binary: the user, the state directory, the
# credential, the hardening, and the wiring that switches the server's
# tracer on.
#
# WHAT IT IS NOT. There is no default `package`: this flake is public and
# the repository is private, so nothing here may fetch it (the
# nix-private-go-repos rule: a private flake input needs a token on every
# building machine). The consumer supplies the package; enabling without
# one fails at eval with a message that says so.
#
# THE INVOCATION CONTRACT (one source: modules/delivery-facts-contract.nix):
#
#   mail-facts serve
#
# with its settings from the environment, the key as a systemd credential:
#
#   MAIL_FACTS_ADDR=127.0.0.1:<port>
#   MAIL_FACTS_HOOK_PATH=/hooks/stalwart
#   MAIL_FACTS_SIGNING_KEY_FILE=/run/credentials/mail-facts.service/signing-key
#   MAIL_FACTS_STATE_DIR=/var/lib/mail-facts
#   MAIL_FACTS_LOG_LEVEL=<level>
#   MAIL_FACTS_API_KEY_FILE=/run/credentials/mail-facts.service/api-key
#     (when `apiKeyFile` is set: the Query API's `/v1` then requires the
#     bearer token the file holds)
#   MAIL_FACTS_STALWART_URL=http://<services.mail-server.httpBind>
#   MAIL_FACTS_STALWART_USER=<services.mail-server.admin.username>
#   MAIL_FACTS_STALWART_PASSWORD_FILE=/run/credentials/mail-facts.service/stalwart-password
#     (the three Stalwart names when `stalwart.enable` is true: the
#     service's self-checks read this server's management API)
#
# The first five are always set; the other four only as marked. The
# service reports readiness with sd_notify (Type=notify).
#
# ONE KEY, TWO CREDENTIALS. `secretFile` is loaded by BOTH units: the
# stalwart unit signs with it (`mail-server-webhook-signing-key`) and this
# unit verifies with it (`signing-key`). The file never enters the store,
# and an assertion below keeps the two sides on the same file and port.
#
# THREE CREDENTIALS, TWO OF THEM OPTIONAL. This unit always loads
# `signing-key`; `apiKeyFile` adds `api-key`, and `stalwart.enable` adds
# `stalwart-password`, this unit's OWN copy of the Stalwart admin password
# (`services.mail-server.admin.secretFile` is the same secret). The
# server's copy cannot be shared: systemd mounts a unit's credential
# directory into that unit's namespace only, so the mail-facts unit (its
# own user, `PrivateUsers`) never sees what the stalwart unit loaded.
# `stalwart.passwordFile` therefore names a file of its own, and an
# assertion below refuses `stalwart.enable` without one.
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.mail-facts;
  contract = import ./delivery-facts-contract.nix;
  credentialName = "signing-key";
  credentialPath = "/run/credentials/mail-facts.service/${credentialName}";
  # The two optional credentials (header: THREE CREDENTIALS): the Query
  # API's bearer token and this unit's copy of the Stalwart admin password.
  apiKeyCredentialName = "api-key";
  apiKeyCredentialPath = "/run/credentials/mail-facts.service/${apiKeyCredentialName}";
  stalwartPasswordCredentialName = "stalwart-password";
  stalwartPasswordCredentialPath = "/run/credentials/mail-facts.service/${stalwartPasswordCredentialName}";
  stateDir = "/var/lib/mail-facts";
  tracer = config.services.mail-server.deliveryTracking.webhook;
in {
  options.services.mail-facts = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Run the mail-facts receiver: it verifies the server's signed
        webhook batches and turns them into per-message delivery facts.
        Enabling it switches the server's webhook tracer on
        (`services.mail-server.deliveryTracking.webhook`), on the same
        port and key file.

        The unit runs `mail-facts serve` with its settings from the
        environment (one source for the names: the flake's
        `modules/delivery-facts-contract.nix`): the listen address
        `MAIL_FACTS_ADDR`, the route `MAIL_FACTS_HOOK_PATH`, the key
        `MAIL_FACTS_SIGNING_KEY_FILE` (a systemd credential loaded from
        `secretFile`), the state directory `MAIL_FACTS_STATE_DIR`
        (`/var/lib/mail-facts`, created at boot) and the log level
        `MAIL_FACTS_LOG_LEVEL`. Four more names are set only when their
        options are: the Query API's key `MAIL_FACTS_API_KEY_FILE`
        (`apiKeyFile`), and for the self-checks' access to this server
        `MAIL_FACTS_STALWART_URL`, `MAIL_FACTS_STALWART_USER` and
        `MAIL_FACTS_STALWART_PASSWORD_FILE` (`stalwart.enable`).
      '';
    };

    package = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = null;
      example = lib.literalExpression "mail-facts.packages.\${pkgs.stdenv.hostPlatform.system}.default";
      description = ''
        The mail-facts package (a binary named `mail-facts`). The consumer
        supplies it: this flake is public and the repository is private,
        so no default can live here. Enabling the service without a
        package fails at eval time.
      '';
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 8098;
      description = ''
        Loopback port the receiver listens on. The same number is handed
        to the server's webhook tracer, so the two cannot disagree; set it
        here, never on `services.mail-server.deliveryTracking.webhook.port`
        (an override there fails the eval with a message).
      '';
    };

    secretFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = ''
        Path to the HMAC signing key (sops template / credential file on
        real hosts). Loaded as a systemd credential by this unit AND by
        the stalwart unit, which signs each batch with the same key; the
        file never enters the Nix store. Required when enable is true.
      '';
    };

    logLevel = lib.mkOption {
      type = lib.types.enum ["debug" "info" "warn" "error"];
      default = "info";
      description = "Log level of the receiver (journald carries its lines).";
    };

    apiKeyFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = ''
        Path to the file holding the bearer token the Query API (`/v1`)
        requires (sops template / credential file on real hosts). Loaded
        as the systemd credential `api-key`
        (`/run/credentials/mail-facts.service/api-key`); the service reads
        it at startup and refuses an unreadable, empty or multi-token
        file. The file never enters the Nix store. null (the default)
        sets no name and leaves `/v1` open, which is safe only while the
        receiver listens on the loopback.
      '';
    };

    stalwart = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Turn on the service's self-checks against this server's
          management API: the counter check, which compares the server's
          per-event counters with the events the receiver ingested, and
          the reconciler, which reads the server's JMAP queue and records
          what the events did not tell (a stuck or a vanished delivery).
          Both call the server's HTTP listener (the queue at `/jmap/`,
          the counters at `/metrics/prometheus`) with HTTP Basic
          credentials: the admin account named by `user`, its password in
          `passwordFile`.

          The server serves its counters only with
          `services.mail-server.metrics.enable`, so enabling this turns
          that option on by default; an explicit `false` there fails at
          eval time (the counter check would read nothing).

          `passwordFile` is this unit's OWN copy of the admin password.
          The server loads `services.mail-server.admin.secretFile` into
          the stalwart unit's credential directory, which is private to
          that unit's namespace, so the mail-facts unit (its own user,
          `PrivateUsers`) cannot read it and needs a file of its own.
        '';
      };

      url = lib.mkOption {
        type = lib.types.str;
        default = "http://${config.services.mail-server.httpBind}";
        description = ''
          Scheme and host of the server's HTTP listener as the
          self-checks reach it. Defaults to `http://` plus
          `services.mail-server.httpBind`, the plain listener a
          TLS-terminating reverse proxy sits in front of (the self-checks
          stay on the host, so they dial the listener itself). Override it
          when the self-checks should dial another address than the bind
          spells. An empty string keeps both self-checks off.
        '';
      };

      user = lib.mkOption {
        type = lib.types.str;
        default = config.services.mail-server.admin.username;
        description = ''
          The Basic username of the admin account the self-checks
          authenticate with. Defaults to
          `services.mail-server.admin.username`, the account whose password
          `passwordFile` holds.
        '';
      };

      passwordFile = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
        description = ''
          Path to the password of the admin account named by `user` (sops
          template / credential file on real hosts): the same secret as
          `services.mail-server.admin.secretFile`, loaded as this unit's
          own systemd credential (`stalwart-password`) because the server's
          copy is private to the stalwart unit. The file never enters the
          Nix store. Required when enable is true.
        '';
      };
    };
  };

  config = lib.mkIf cfg.enable {
    assertions =
      [
        {
          assertion = cfg.package != null;
          message = "services.mail-facts.package is unset. This flake is public and the mail-facts repository is private, so no default can live here: supply the package from the consumer (for example the private flake's output, services.mail-facts.package = mail-facts.packages.${pkgs.stdenv.hostPlatform.system}.default, or a locally built checkout). Until then leave services.mail-facts.enable = false; the wrapper's webhook tracer stays off with it.";
        }
        {
          assertion = cfg.secretFile != null;
          message = "services.mail-facts: enable = true needs secretFile - the HMAC key the receiver verifies the server's signed batches with. It is the SAME file the wrapper hands to the server's webhook tracer (one key, two systemd credentials).";
        }
        {
          assertion = config.services.mail-server.enable;
          message = "services.mail-facts: enable = true needs services.mail-server.enable on the same host - the receiver takes its batches from this server's webhook tracer, addressed at the loopback.";
        }
        {
          assertion = tracer.enable && tracer.port == cfg.port && tracer.secretFile == cfg.secretFile;
          message = "services.mail-facts: the server's webhook tracer and the receiver must agree (port ${toString cfg.port}, one key file). Set services.mail-facts.port and services.mail-facts.secretFile; a direct services.mail-server.deliveryTracking.webhook override would point the server at a port or key the receiver does not use.";
        }
      ]
      ++ lib.optionals cfg.stalwart.enable [
        {
          assertion = cfg.stalwart.passwordFile != null;
          message = "services.mail-facts.stalwart: enable = true needs passwordFile - the password of the admin account (services.mail-server.admin.username) the self-checks authenticate with. It is the SAME secret as services.mail-server.admin.secretFile, but this unit needs its own file: the server loads that one into the stalwart unit's credential directory, which the mail-facts unit cannot read.";
        }
        {
          assertion = config.services.mail-server.metrics.enable;
          message = "services.mail-facts.stalwart: the counter check reads the server's per-event counters at /metrics/prometheus, which the server serves only with services.mail-server.metrics.enable = true (this module sets it by default when stalwart.enable is true). The explicit false on that option breaks the counter check: drop it, or leave stalwart.enable off.";
        }
      ];

    # The tracer follows the receiver: same port, same key, switched on.
    services.mail-server.deliveryTracking.webhook = {
      enable = lib.mkDefault true;
      port = lib.mkDefault cfg.port;
      secretFile = lib.mkDefault cfg.secretFile;
    };

    # The counter check reads the server's per-event counters, which the
    # server serves on its metrics listener only: that listener follows
    # `stalwart.enable` (a default, so a consumer's explicit `false` wins
    # and is refused by the assertion above).
    services.mail-server.metrics.enable = lib.mkIf cfg.stalwart.enable (lib.mkDefault true);

    users.groups.mail-facts = {};
    users.users.mail-facts = {
      isSystemUser = true;
      group = "mail-facts";
      home = stateDir;
      description = "mail-facts receiver (signed webhook batches)";
    };

    # The state directory is created at BOOT, owned by the service user,
    # before any unit start: the unit's ReadWritePaths entry below is
    # evaluated once at namespace setup, so the directory must exist then
    # (the `-`-prefixed ReadWritePaths trap, AGENTS.md Working rules).
    systemd.tmpfiles.rules = [
      "d ${stateDir} 0700 mail-facts mail-facts -"
    ];

    systemd.services.mail-facts = {
      description = "mail-facts: receiver for the server's signed webhook batches";
      wantedBy = ["multi-user.target"];
      after = ["network.target"];
      serviceConfig = {
        Type = "notify";
        NotifyAccess = "main";
        ExecStart = "${lib.getExe cfg.package} serve";
        User = "mail-facts";
        Group = "mail-facts";
        DynamicUser = false;
        Restart = "on-failure";
        RestartSec = "2s";
        # The five contract names are always set; the optional four only
        # when configured (header: THE INVOCATION CONTRACT).
        Environment =
          [
            "${contract.environment.addr}=${contract.host}:${toString cfg.port}"
            "${contract.environment.hookPath}=${contract.hookPath}"
            "${contract.environment.signingKeyFile}=${credentialPath}"
            "${contract.environment.stateDir}=${stateDir}"
            "${contract.environment.logLevel}=${cfg.logLevel}"
          ]
          ++ lib.optionals (cfg.apiKeyFile != null) [
            "${contract.environment.apiKeyFile}=${apiKeyCredentialPath}"
          ]
          ++ lib.optionals cfg.stalwart.enable [
            "${contract.environment.stalwartUrl}=${cfg.stalwart.url}"
            "${contract.environment.stalwartUser}=${cfg.stalwart.user}"
            "${contract.environment.stalwartPasswordFile}=${stalwartPasswordCredentialPath}"
          ];
        LoadCredential =
          ["${credentialName}:${cfg.secretFile}"]
          ++ lib.optionals (cfg.apiKeyFile != null) [
            "${apiKeyCredentialName}:${cfg.apiKeyFile}"
          ]
          ++ lib.optionals cfg.stalwart.enable [
            "${stalwartPasswordCredentialName}:${cfg.stalwart.passwordFile}"
          ];
        ReadWritePaths = [stateDir];
        # Hardening: the dmarc-monitor unit's set (the nixpkgs parsedmarc
        # unit plus the wrapper's additions there, pin c555305 - the same
        # bytes at 23bf3288), copied
        # 2026-12-23 so both receivers of this flake sit in the same cage.
        # A listener on the loopback needs nothing beyond AF_UNIX (sd_notify)
        # and the two IP families.
        CapabilityBoundingSet = "";
        PrivateDevices = true;
        PrivateMounts = true;
        PrivateUsers = true;
        PrivateTmp = true;
        ProtectClock = true;
        ProtectControlGroups = true;
        ProtectHome = true;
        ProtectHostname = true;
        ProtectKernelLogs = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        ProtectProc = "invisible";
        ProcSubset = "pid";
        ProtectSystem = "strict";
        NoNewPrivileges = true;
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        RestrictAddressFamilies = ["AF_UNIX" "AF_INET" "AF_INET6"];
        SystemCallFilter = ["@system-service" "~@privileged" "~@resources"];
        SystemCallArchitectures = "native";
        MemoryDenyWriteExecute = true;
        LockPersonality = true;
      };
    };
  };
}
