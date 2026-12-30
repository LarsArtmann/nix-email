# Eval-time contract for modules/mail-facts.nix (honest e-mail tracking,
# plan task T08, 2026-12-23). Pure eval, arch-independent; no VM boots.
#
#   - INERT BY DEFAULT: no unit, no user, no tmpfiles rule, and the
#     server's webhook tracer stays off.
#   - ENABLED with a consumer-supplied package: the unit runs
#     `<package>/bin/mail-facts serve`, reads the contract's five
#     always-set environment names with the expected values and NO
#     optional one (exactly five), loads the key as its ONE systemd
#     credential, runs as its own system user under the
#     dmarc-monitor hardening set, and writes ONE state directory that
#     tmpfiles creates at boot.
#   - THE OPTIONAL NAMES (2026-12-30) join only when configured:
#     `apiKeyFile` adds a sixth (the api-key credential) and a second
#     credential; `stalwart.enable` adds the three Stalwart names (the
#     url built from the HTTP bind, the user from the admin username, the
#     password credential path), the credential `stalwart-password`, and
#     switches the server's metrics listener on (the counter check reads
#     the counters there). With Stalwart access off that listener keeps
#     its own default.
#   - THE SERVER'S TRACER FOLLOWS the receiver: enabled, same port, same
#     key file, in the options AND in the rendered WebHook object; a moved
#     port moves both.
#   - SEVEN REFUSALS fire at eval: no package (the private-repository
#     message), no key file, no mail server on the host, a tracer port
#     the receiver does not listen on, a 0.16 server (the tracer the
#     receiver switches on is 1.x-only), Stalwart access without a
#     password file, and Stalwart access with the metrics listener
#     forced off.
#   - NO FETCH OF THE PRIVATE REPOSITORY: no input, no URL, in any file
#     that wires an input (flake.nix, flake-modules/, modules/, pkgs/)
#     and nothing in flake.lock; a consumer's flake holds the input.
#
# Hardening is a DROP detector (the dmarc-eval pattern): a missing
# attribute fails through the readout with its designed message, and the
# build-time greps must discriminate (a mutated copy must miss).
{
  nixpkgs,
  system,
}: let
  pkgs = nixpkgs.legacyPackages.${system};
  # The flake input's lib carries nixosSystem (legacyPackages' lib does not).
  inherit (nixpkgs) lib;

  # NOTHING IN THIS FLAKE MAY FETCH THE PRIVATE REPOSITORY (the third
  # done-condition of plan task T08): an input is wired in flake.nix,
  # flake-modules/, a module or a package expression, so a line THERE
  # that names mail-facts beside a fetch or an input is a violation, and
  # the lock is read as data. The consumer's flake holds the input.
  fetchWords = [
    "github:"
    "git+"
    "forgejo"
    "inputs."
    "getFlake"
    "fetchTree"
    "fetchGit"
    "fetchurl"
    ".url"
  ];
  namesAFetch = text:
    builtins.any (
      line: lib.hasInfix "mail-facts" line && builtins.any (word: lib.hasInfix word line) fetchWords
    ) (lib.splitString "\n" text);
  nixFiles = dir: let
    entries = builtins.readDir dir;
  in
    lib.concatMap (name: (
      if entries.${name} == "directory"
      then nixFiles (dir + "/${name}")
      else lib.optional (lib.hasSuffix ".nix" name) (dir + "/${name}")
    )) (builtins.attrNames entries);
  wiringFiles = [../flake.nix] ++ nixFiles ../flake-modules ++ nixFiles ../modules ++ nixFiles ../pkgs;
  fetchOffenders = builtins.filter (file: namesAFetch (builtins.readFile file)) wiringFiles;
  lockText = builtins.readFile ../flake.lock;
  lockClean = !lib.hasInfix "mail-facts" lockText;
  # The detector must DISCRIMINATE: a planted input line is flagged, a
  # prose mention of the repository is not.
  detectorCatches =
    namesAFetch ''
      mail-facts.url = "github:LarsArtmann/mail-facts";''
    && !namesAFetch "  # the private repository mail-facts supplies the package";
  noFetchOk = fetchOffenders == [] && lockClean && detectorCatches;
  contract = import ../modules/delivery-facts-contract.nix;

  # A stand-in for the consumer-supplied package: the eval contract reads
  # the unit line, it never runs the binary.
  stubPackage = pkgs.writeScriptBin "mail-facts" ''
    #!/bin/sh
    echo "stub receiver: the eval contract never runs this" >&2
    exit 1
  '';
  keyFile = "/etc/check-webhook-key";
  # The files of the two optional credentials: dummy paths like the two
  # above (the eval contract reads the unit lines, it never opens a file).
  # The Stalwart password is the admin's, so it is the admin secret's path.
  apiKeyFile = "/etc/check-facts-api-key";
  adminSecretFile = "/etc/check-admin-secret";

  mkConfig = extra:
    lib.nixosSystem {
      inherit system;
      modules = [
        ../modules/mail-server.nix
        ../modules/mail-facts.nix
        {
          system.stateVersion = "26.05";
          services.mail-server = {
            enable = true;
            hostname = "mail.check.test";
            httpBind = "127.0.0.1:8082";
            admin.secretFile = adminSecretFile;
          };
        }
        extra
      ];
    };

  off = mkConfig {};
  on = mkConfig {
    services.mail-facts = {
      enable = true;
      package = stubPackage;
      secretFile = keyFile;
    };
  };
  # The moved port is a literal no other contract file assigns: nix-checker
  # flags one port assigned in two places (8099 is provision-plan-eval's).
  moved = mkConfig {
    services.mail-facts = {
      enable = true;
      package = stubPackage;
      secretFile = keyFile;
      port = 8177;
      logLevel = "debug";
    };
  };
  # The two optional settings. The admin username is moved off its default
  # so the Stalwart user is proven to FOLLOW it, and the HTTP bind is
  # already non-default (8082 above), so the url is proven to be built from
  # it rather than spelled.
  withApiKey = mkConfig {
    services.mail-facts = {
      enable = true;
      package = stubPackage;
      secretFile = keyFile;
      inherit apiKeyFile;
    };
  };
  withStalwart = mkConfig {
    services.mail-server.admin.username = "facts-admin";
    services.mail-facts = {
      enable = true;
      package = stubPackage;
      secretFile = keyFile;
      stalwart = {
        enable = true;
        passwordFile = adminSecretFile;
      };
    };
  };
  fires = config: infix:
    builtins.any (a: !a.assertion && lib.hasInfix infix a.message) config.config.assertions;

  unit = on.config.systemd.services.mail-facts.serviceConfig or {};
  env = lib.toList (unit.Environment or []);
  tracerBody = on.config.services.stalwart.provision.objects.WebHook.objects."wrapper-webhook-facts" or null;
  movedEnv = lib.toList (moved.config.systemd.services.mail-facts.serviceConfig.Environment or []);
  movedTracerBody = moved.config.services.stalwart.provision.objects.WebHook.objects."wrapper-webhook-facts" or null;

  # The dmarc-monitor unit's cage, name for name (the nixpkgs parsedmarc
  # unit at the pin plus the wrapper's additions there). Expected values
  # are plain so a consumer's stricter override fails HERE as a drift,
  # never silently.
  hardening = {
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
  hardeningDrift = builtins.filter (name: !builtins.hasAttr name unit || unit.${name} != hardening.${name}) (builtins.attrNames hardening);

  inertOk =
    !(off.config.systemd.services ? mail-facts)
    && !(off.config.users.users ? mail-facts)
    && !(off.config.users.groups ? mail-facts)
    && !off.config.services.mail-server.deliveryTracking.webhook.enable
    && builtins.length (builtins.filter (rule: lib.hasInfix "mail-facts" rule) off.config.systemd.tmpfiles.rules) == 0;

  unitOk =
    lib.hasSuffix "/bin/mail-facts serve" (unit.ExecStart or "")
    && unit.Type or "" == "notify"
    && unit.NotifyAccess or "" == "main"
    && unit.User or "" == "mail-facts"
    && unit.Group or "" == "mail-facts"
    && (unit.DynamicUser or true) == false
    && unit.LoadCredential or [] == ["signing-key:${keyFile}"]
    && lib.toList (unit.ReadWritePaths or []) == ["/var/lib/mail-facts"]
    && builtins.length hardeningDrift == 0
    # Exactly the five: no optional name without its option.
    && builtins.length env == 5
    && builtins.all (entry: builtins.elem entry env) [
      "${contract.environment.addr}=127.0.0.1:8098"
      "${contract.environment.hookPath}=/hooks/stalwart"
      "${contract.environment.signingKeyFile}=/run/credentials/mail-facts.service/signing-key"
      "${contract.environment.stateDir}=/var/lib/mail-facts"
      "${contract.environment.logLevel}=info"
    ];

  stateOk =
    builtins.elem "d /var/lib/mail-facts 0700 mail-facts mail-facts -" on.config.systemd.tmpfiles.rules
    && on.config.users.users.mail-facts.isSystemUser
    && on.config.users.users.mail-facts.group == "mail-facts"
    && on.config.users.groups ? mail-facts;

  tracerOk = let
    tracer = on.config.services.mail-server.deliveryTracking.webhook;
  in
    tracer.enable
    && tracer.port == 8098
    && toString tracer.secretFile == keyFile
    && tracerBody != null
    && tracerBody.enable
    && tracerBody.url == "http://127.0.0.1:8098/hooks/stalwart"
    && lib.hasPrefix "/run/credentials/" (tracerBody.signatureKey.filePath or "")
    && builtins.any (
      entry: entry == "mail-server-webhook-signing-key:${keyFile}"
    ) (lib.toList on.config.systemd.services.stalwart.serviceConfig.LoadCredential);

  movedOk =
    builtins.elem "${contract.environment.addr}=127.0.0.1:8177" movedEnv
    && builtins.elem "${contract.environment.logLevel}=debug" movedEnv
    && movedTracerBody != null
    && movedTracerBody.url == "http://127.0.0.1:8177/hooks/stalwart";

  # The optional names: each config adds exactly its names and its
  # credential to the five of the default unit (`env`, above).
  apiKeyUnit = withApiKey.config.systemd.services.mail-facts.serviceConfig or {};
  apiKeyEnv = lib.toList (apiKeyUnit.Environment or []);
  # Six names: the five plus the API key's.
  apiKeyNames = builtins.length apiKeyEnv;
  apiKeyCredential = "api-key:${apiKeyFile}";
  apiKeyOk =
    builtins.elem "${contract.environment.apiKeyFile}=/run/credentials/mail-facts.service/api-key" apiKeyEnv
    && apiKeyNames == 6
    && lib.toList (apiKeyUnit.LoadCredential or []) == ["signing-key:${keyFile}" apiKeyCredential]
    && builtins.all (entry: builtins.elem entry apiKeyEnv) env;

  stalwartUnit = withStalwart.config.systemd.services.mail-facts.serviceConfig or {};
  stalwartEnv = lib.toList (stalwartUnit.Environment or []);
  # Eight names: the five plus the three Stalwart ones.
  stalwartNames = builtins.length stalwartEnv;
  stalwartCredential = "stalwart-password:${adminSecretFile}";
  stalwartOk =
    builtins.elem "${contract.environment.stalwartUrl}=http://${withStalwart.config.services.mail-server.httpBind}" stalwartEnv
    && builtins.elem "${contract.environment.stalwartUser}=${withStalwart.config.services.mail-server.admin.username}" stalwartEnv
    && builtins.elem "${contract.environment.stalwartPasswordFile}=/run/credentials/mail-facts.service/stalwart-password" stalwartEnv
    && stalwartNames == 8
    && lib.toList (stalwartUnit.LoadCredential or []) == ["signing-key:${keyFile}" stalwartCredential]
    && builtins.all (entry: builtins.elem entry stalwartEnv) env
    && withStalwart.config.services.mail-server.metrics.enable;

  # Stalwart access off: the server's metrics listener keeps its own
  # default (off); the module switches it on for the counter check only.
  stalwartOffKeepsMetrics = !on.config.services.mail-server.metrics.enable;

  noPackageRefused = fires (mkConfig {
    services.mail-facts = {
      enable = true;
      secretFile = keyFile;
    };
  }) "services.mail-facts.package is unset";

  noKeyRefused = fires (mkConfig {
    services.mail-facts = {
      enable = true;
      package = stubPackage;
    };
  }) "enable = true needs secretFile";

  noServerRefused = fires (mkConfig {
    services.mail-server.enable = lib.mkForce false;
    services.mail-facts = {
      enable = true;
      package = stubPackage;
      secretFile = keyFile;
    };
  }) "needs services.mail-server.enable";

  portSplitRefused = fires (mkConfig {
    services.mail-server.deliveryTracking.webhook.port = 8123;
    services.mail-facts = {
      enable = true;
      package = stubPackage;
      secretFile = keyFile;
    };
  }) "the server's webhook tracer and the receiver must agree";

  # The tracer's own refusal reaches THROUGH the module: the webhook is a
  # 1.x-only tracer, and the receiver switches it on, so enabling the
  # receiver on a 0.16 server is refused by the server module's message.
  oldServerRefused = fires (mkConfig {
    services.stalwart.package = pkgs.stalwart_0_16;
    services.mail-facts = {
      enable = true;
      package = stubPackage;
      secretFile = keyFile;
    };
  }) "needs a 1.x server";

  # Stalwart access needs its own password file (the server's credential is
  # private to the stalwart unit) and the metrics listener the counter check
  # reads: a consumer's explicit `false` there is refused.
  noStalwartPasswordRefused = fires (mkConfig {
    services.mail-facts = {
      enable = true;
      package = stubPackage;
      secretFile = keyFile;
      stalwart.enable = true;
    };
  }) "enable = true needs passwordFile";

  metricsOffRefused = fires (mkConfig {
    services.mail-server.metrics.enable = false;
    services.mail-facts = {
      enable = true;
      package = stubPackage;
      secretFile = keyFile;
      stalwart = {
        enable = true;
        passwordFile = adminSecretFile;
      };
    };
  }) "the counter check reads the server's per-event counters";

  rendered = builtins.toJSON {
    inherit inertOk unitOk stateOk tracerOk movedOk;
    inherit apiKeyOk stalwartOk stalwartOffKeepsMetrics;
    inherit noPackageRefused noKeyRefused noServerRefused portSplitRefused;
    inherit oldServerRefused;
    inherit noStalwartPasswordRefused metricsOffRefused;
    inherit hardeningDrift fetchOffenders lockClean detectorCatches noFetchOk;
  };

  inherit ((pkgs.nixosOptionsDoc {inherit (on) options;})) optionsCommonMark;
in
  assert inertOk || throw "mail-facts-eval: services.mail-facts must be inert by default (no unit, no user, no tmpfiles rule, the tracer off).";
  assert unitOk || throw "mail-facts-eval: the mail-facts unit drifted (serve verb, notify type, service user, the credential, exactly the five contract environment names, the state whitelist; hardening drift: ${toString hardeningDrift}).";
  assert stateOk || throw "mail-facts-eval: the state directory must be created by tmpfiles at boot for the service user (d /var/lib/mail-facts 0700 mail-facts).";
  assert tracerOk || throw "mail-facts-eval: the server's webhook tracer must follow the receiver (enabled, same port, same key file, in the options and in the rendered WebHook object and the stalwart unit's credential).";
  assert movedOk || throw "mail-facts-eval: a moved services.mail-facts.port must move the unit's listen address and the tracer's url together.";
  assert apiKeyOk || throw "mail-facts-eval: apiKeyFile must add exactly the sixth contract name (MAIL_FACTS_API_KEY_FILE as the api-key credential) and the second credential, the five names unchanged.";
  assert stalwartOk || throw "mail-facts-eval: stalwart.enable must add exactly the three Stalwart names (the url built from the HTTP bind, the user from the admin username, the password credential path), the stalwart-password credential and the server's metrics listener, the five names unchanged.";
  assert stalwartOffKeepsMetrics || throw "mail-facts-eval: with Stalwart access off the server's metrics listener must keep its own default (off).";
  assert noPackageRefused || throw "mail-facts-eval: enabling without a package must fire the wrapper's assertion (the private-repository message).";
  assert noKeyRefused || throw "mail-facts-eval: enabling without secretFile must fire the wrapper's assertion.";
  assert noServerRefused || throw "mail-facts-eval: enabling without services.mail-server.enable on the host must fire the wrapper's assertion.";
  assert portSplitRefused || throw "mail-facts-eval: a tracer port the receiver does not listen on must fire the wrapper's assertion.";
  assert oldServerRefused || throw "mail-facts-eval: enabling the receiver on a 0.16 server must be refused (the tracer it switches on is 1.x-only).";
  assert noStalwartPasswordRefused || throw "mail-facts-eval: Stalwart access without a password file must fire the wrapper's assertion.";
  assert metricsOffRefused || throw "mail-facts-eval: Stalwart access with services.mail-server.metrics.enable forced to false must fire the wrapper's assertion.";
  assert noFetchOk || throw "mail-facts-eval: nothing in this flake may fetch the private repository (offenders: ${toString fetchOffenders}; lock clean: ${toString lockClean}; detector: ${toString detectorCatches}).";
    pkgs.runCommand "mail-facts-eval-${system}"
    {
      passAsFile = ["rendered"];
      inherit rendered optionsCommonMark;
    }
    ''
      grep -q '"inertOk":true' "$renderedPath"
      grep -q '"unitOk":true' "$renderedPath"
      grep -q '"stateOk":true' "$renderedPath"
      grep -q '"tracerOk":true' "$renderedPath"
      grep -q '"movedOk":true' "$renderedPath"
      grep -q '"noPackageRefused":true' "$renderedPath"
      grep -q '"noKeyRefused":true' "$renderedPath"
      grep -q '"noServerRefused":true' "$renderedPath"
      grep -q '"portSplitRefused":true' "$renderedPath"
      grep -q '"noFetchOk":true' "$renderedPath"
      grep -q '"oldServerRefused":true' "$renderedPath"
      grep -q '"apiKeyOk":true' "$renderedPath"
      grep -q '"stalwartOk":true' "$renderedPath"
      grep -q '"stalwartOffKeepsMetrics":true' "$renderedPath"
      grep -q '"noStalwartPasswordRefused":true' "$renderedPath"
      grep -q '"metricsOffRefused":true' "$renderedPath"
      grep -q '"fetchOffenders":\[\]' "$renderedPath"
      grep -q '"lockClean":true' "$renderedPath"
      grep -q '"hardeningDrift":\[\]' "$renderedPath"
      # The options doc must name the package rule and the contract
      # (specific strings: the doc lists every NixOS option).
      grep -q 'no default can live here' "$optionsCommonMark"
      grep -q 'MAIL_FACTS_SIGNING_KEY_FILE' "$optionsCommonMark"
      # The optional names are documented on their options as well.
      grep -q 'MAIL_FACTS_API_KEY_FILE' "$optionsCommonMark"
      grep -q 'MAIL_FACTS_STALWART_PASSWORD_FILE' "$optionsCommonMark"
      grep -q 'services.mail-server.metrics.enable' "$optionsCommonMark"
      # Negative self-test (the dmarc-eval pattern): the greps must
      # DISCRIMINATE. Flip one verdict in a copy; the matcher must miss.
      sed 's/"inertOk":true/"inertOk":false/' "$renderedPath" > neg.json
      if grep -q '"inertOk":true' neg.json; then
        echo "FATAL: the inertOk matcher is vacuous" >&2
        exit 1
      fi
      touch "$out"
    ''
