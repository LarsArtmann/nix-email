# Eval-time contract for modules/mail-facts.nix (honest e-mail tracking,
# plan task T08, 2026-12-23). Pure eval, arch-independent; no VM boots.
#
#   - INERT BY DEFAULT: no unit, no user, no tmpfiles rule, and the
#     server's webhook tracer stays off.
#   - ENABLED with a consumer-supplied package: the unit runs
#     `<package>/bin/mail-facts serve`, reads the contract's five
#     environment names with the expected values, loads the key as a
#     systemd credential, runs as its own system user under the
#     dmarc-monitor hardening set, and writes ONE state directory that
#     tmpfiles creates at boot.
#   - THE SERVER'S TRACER FOLLOWS the receiver: enabled, same port, same
#     key file, in the options AND in the rendered WebHook object; a moved
#     port moves both.
#   - FIVE REFUSALS fire at eval: no package (the private-repository
#     message), no key file, no mail server on the host, a tracer port
#     the receiver does not listen on, and a 0.16 server (the tracer the
#     receiver switches on is 1.x-only).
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
            admin.secretFile = "/etc/check-admin-secret";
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

  rendered = builtins.toJSON {
    inherit inertOk unitOk stateOk tracerOk movedOk;
    inherit noPackageRefused noKeyRefused noServerRefused portSplitRefused;
    inherit oldServerRefused;
    inherit hardeningDrift fetchOffenders lockClean detectorCatches noFetchOk;
  };

  inherit ((pkgs.nixosOptionsDoc {inherit (on) options;})) optionsCommonMark;
in
  assert inertOk || throw "mail-facts-eval: services.mail-facts must be inert by default (no unit, no user, no tmpfiles rule, the tracer off).";
  assert unitOk || throw "mail-facts-eval: the mail-facts unit drifted (serve verb, notify type, service user, the credential, the five contract environment names, the state whitelist; hardening drift: ${toString hardeningDrift}).";
  assert stateOk || throw "mail-facts-eval: the state directory must be created by tmpfiles at boot for the service user (d /var/lib/mail-facts 0700 mail-facts).";
  assert tracerOk || throw "mail-facts-eval: the server's webhook tracer must follow the receiver (enabled, same port, same key file, in the options and in the rendered WebHook object and the stalwart unit's credential).";
  assert movedOk || throw "mail-facts-eval: a moved services.mail-facts.port must move the unit's listen address and the tracer's url together.";
  assert noPackageRefused || throw "mail-facts-eval: enabling without a package must fire the wrapper's assertion (the private-repository message).";
  assert noKeyRefused || throw "mail-facts-eval: enabling without secretFile must fire the wrapper's assertion.";
  assert noServerRefused || throw "mail-facts-eval: enabling without services.mail-server.enable on the host must fire the wrapper's assertion.";
  assert portSplitRefused || throw "mail-facts-eval: a tracer port the receiver does not listen on must fire the wrapper's assertion.";
  assert oldServerRefused || throw "mail-facts-eval: enabling the receiver on a 0.16 server must be refused (the tracer it switches on is 1.x-only).";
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
      grep -q '"fetchOffenders":\[\]' "$renderedPath"
      grep -q '"lockClean":true' "$renderedPath"
      grep -q '"hardeningDrift":\[\]' "$renderedPath"
      # The options doc must name the package rule and the contract
      # (specific strings: the doc lists every NixOS option).
      grep -q 'no default can live here' "$optionsCommonMark"
      grep -q 'MAIL_FACTS_SIGNING_KEY_FILE' "$optionsCommonMark"
      # Negative self-test (the dmarc-eval pattern): the greps must
      # DISCRIMINATE. Flip one verdict in a copy; the matcher must miss.
      sed 's/"inertOk":true/"inertOk":false/' "$renderedPath" > neg.json
      if grep -q '"inertOk":true' neg.json; then
        echo "FATAL: the inertOk matcher is vacuous" >&2
        exit 1
      fi
      touch "$out"
    ''
