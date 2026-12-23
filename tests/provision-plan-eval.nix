# Eval-time contract test for the provision PLAN STRUCTURE (2026-10-18,
# the V-generation fast-signal batch): `nix flake check` VM-proves the
# plan applies, but a ~10 s eval signal catches the paid-for plan-dialect
# bug classes BEFORE any VM boots:
#   - hostname vs Domain-name coherence (addresses synthesize as
#     name@<Domain(domainId).name> - a hostname/Domain split lands mail
#     outside the local namespace: auth 535, MAIL FROM 501, README ledger)
#   - match-property posture: reconcile sets MUST carry an explicit match
#     (reconcile deletes by key - a null match is a footgun); non-reconcile
#     sets without match are allowed only on the DOCUMENTED implicit-key
#     allowlist (Domain/MtaRoute/AcmeProvider - e2e-proven idempotent)
#   - the wrapper's listener plan still maps the fallback port set
#     (smtp 25, submission 587, submissions 465, imaps 993, http httpBind)
#     the bootstrap probe's built-in-endpoint fallback depends on
#   - no multi-line text inside systemd Exec* lines (the "Unbalanced
#     quoting" class that killed the first bind-e2e run)
#   - rate-limiter identity: MtaInboundThrottle matches on `description`
#     (no name field - the paid-for "match property is missing" refusal)
#   - webhook tracer (honest-tracking plan T05/T06, 2026-12-22): an UPSERT
#     on `url` (a reconcile would delete a consumer's own webhook), fixed
#     id, fixed shape, the plan's nineteen-event include set, the signing
#     key as a File secret path and never inline; the journal include set
#     EQUALS the list below (lockstep), so a planted `info` level fails;
#     on a 0.16 server the set drops exactly `telemetry.events-dropped`
# Pure eval, arch-independent.
{
  system,
  nixpkgs,
}: let
  inherit ((import ./common.nix)) dnslessVmPatches;

  # mkConfig: wrapper options only; mkConfigModules: plus raw NixOS
  # modules (for a consumer that extends the plan below the wrapper).
  mkConfig = extra: mkConfigModules extra [];
  mkConfigModules = extra: extraModules:
    (import (nixpkgs + "/nixos/lib/eval-config.nix")) {
      inherit system;
      modules =
        [
          ../modules/mail-server.nix
          {
            system.stateVersion = "26.05";
            services.mail-server =
              {
                enable = true;
                hostname = "mail.check.test";
                httpBind = "127.0.0.1:8082";
                admin.secretFile = "/etc/check-admin-secret";
              }
              // extra;
          }
          # DNS-less-VM plan posture (DnsResolver Cloudflare + pyzor off):
          # tests/common.nix owns the canonical copy and rationale.
          dnslessVmPatches
        ]
        ++ extraModules;
    };

  base = mkConfig {};
  throttled = mkConfig {rateLimits.enable = true;};

  provision = base.config.services.stalwart.provision;
  inherit (provision) objects;

  hostname = base.config.services.mail-server.hostname;

  # V9.4: the provisioned Domain's name IS the wrapper hostname.
  domainName = (objects.Domain.objects.domain or {}).name or "MISSING";

  # Match-posture audit over every set the wrapper renders.
  implicitKeyAllowlist = ["Domain" "MtaRoute" "AcmeProvider"];
  setNames = builtins.attrNames objects;

  reconcileWithoutMatch =
    builtins.filter (
      name: (objects.${name}.reconcile or false) && (objects.${name}.match or null) == null
    )
    setNames;

  noMatchOutsideAllowlist =
    builtins.filter (
      name: (objects.${name}.match or null) == null && !builtins.elem name implicitKeyAllowlist
    )
    setNames;

  accountSetMatchWrong = let
    accountMatch = objects.Account.match or null;
  in
    objects ? Account && accountMatch != ["name"];

  # V10.3: the fallback listener port set.
  listeners = objects.NetworkListener.objects or {};
  # binds render as lists in the wrapper (the lua sorter normalizes them
  # to maps on the wire) - accept either shape.
  bindList = name: let
    b = listeners.${name}.bind or [];
  in
    if builtins.isList b
    then b
    else builtins.attrNames b;
  listenerBind = name: port:
    builtins.any (b: lib.hasSuffix ":${toString port}" b) (bindList name);
  httpBindStr = base.config.services.mail-server.httpBind;
  httpListenerBinds = bindList "http";

  listenerPostureOk =
    (objects.NetworkListener.reconcile or false)
    && objects.NetworkListener.match == ["name"]
    && listenerBind "smtp" 25
    && listenerBind "submission" 587
    && listenerBind "submissions" 465
    && listenerBind "imaps" 993
    && builtins.any (b: b == httpBindStr) httpListenerBinds;

  # V10.2: multi-line text in Exec* is the systemd "Unbalanced quoting"
  # class - the wrapper keeps scripts on store paths for exactly this
  # reason; lint every Exec* line of the stalwart-related services.
  execKeys = ["ExecStart" "ExecStartPre" "ExecStartPost" "ExecStop" "ExecStopPost" "ExecReload"];
  stalwartServices = builtins.filter (name: lib.hasPrefix "stalwart" name) (
    builtins.attrNames base.config.systemd.services
  );
  multilineExecs =
    builtins.filter (
      svc:
        builtins.any (
          key: let
            value = base.config.systemd.services.${svc}.serviceConfig.${key} or null;
          in
            value != null && (builtins.isString value) && lib.hasInfix "\n" value
        )
        execKeys
    )
    stalwartServices;

  # SystemSettings singleton coherence (defaultDomainId points at the
  # wrapper Domain id; defaultHostname == hostname).
  systemSettings = provision.singletons.SystemSettings or {};
  settingsCoherent =
    systemSettings ? defaultHostname
    && systemSettings.defaultHostname == hostname
    && systemSettings ? defaultDomainId
    && systemSettings.defaultDomainId == "#domain";

  # Rate-limiter identity (second config with rateLimits on; the default
  # set id is "wrapper-sustained").
  throttleSet = throttled.config.services.stalwart.provision.objects.MtaInboundThrottle or null;
  throttleOk =
    throttleSet
    != null
    && throttleSet.match == ["description"]
    && (throttleSet.objects ? "wrapper-sustained")
    && throttleSet.objects."wrapper-sustained" ? description
    && builtins.isList throttleSet.objects."wrapper-sustained".key;

  # Delivery-tracker posture (2026-11-10): the Tracer op must stay a
  # reconcile with the wildcard match (x:Tracer has NO label property - a
  # matchOn-less reconcile is refused by the plan CLI), the Journal @type
  # scope, and the fate-focused include set. enable rides the option: the
  # disabled config must still render the tracer (disabled in place, not
  # stranded - an optional would leave a LIVE tracer in the store).
  fateEventIds = [
    "queue.message-queued"
    "queue.authenticated-message-queued"
    "queue.dsn-queued"
    "queue.rescheduled"
    "queue.blob-not-found"
    "queue.quota-exceeded"
    "queue.rate-limit-exceeded"
    "queue.concurrency-limit-exceeded"
    "queue.back-pressure"
    "delivery.delivered"
    "delivery.completed"
    "delivery.failed"
    "delivery.rcpt-to-rejected"
    "delivery.message-rejected"
    "delivery.dsn-success"
    "delivery.dsn-temp-fail"
    "delivery.dsn-perm-fail"
    "delivery.double-bounce"
    "message-ingest.ham"
    "message-ingest.spam"
    "message-ingest.error"
    "message-ingest.duplicate"
    # A failing webhook cannot report about itself: both Warn at v1.2.4.
    "telemetry.webhook-error"
    "telemetry.events-dropped"
  ];
  sorted = list: builtins.sort builtins.lessThan list;
  tracerSet = objects.Tracer or null;
  tracerBody = (tracerSet.objects or {}).wrapper-delivery-trail or null;
  tracerEvents =
    if tracerBody == null
    then null
    else if builtins.isList tracerBody.events
    then tracerBody.events
    else builtins.attrNames tracerBody.events;
  tracerPostureOk =
    tracerSet
    != null
    && tracerSet.reconcile or false
    && tracerSet.match or null == "*"
    && tracerSet.scope or null == {"@type" = "Journal";}
    && tracerBody != null
    && tracerBody."@type" or "" == "Journal"
    && tracerBody.enable or false == true
    # Level is dialect-aware: 0.16 fate events are Info-default, but
    # 1.0.3 dropped the Info arms for delivery.completed/dsn-success
    # (they default to Debug), so the wrapper renders "debug" there -
    # the include set stays the fate filter either way.
    && tracerBody.level
    or ""
    == (
      if lib.versionAtLeast base.config.services.stalwart.package.version "1.0"
      then "debug"
      else "info"
    )
    && tracerBody.eventsPolicy or "" == "include"
    && tracerBody.lossy or true == false
    && tracerEvents != null
    # LOCKSTEP: the include set equals the list above, not a superset of it.
    && sorted tracerEvents == sorted fateEventIds;

  trackingOff =
    (mkConfig {
      deliveryTracking.enable = false;
    })
    .config
    .services
    .stalwart
    .provision
    .objects
    .Tracer
    .objects
    .wrapper-delivery-trail
    or null;
  trackingOffOk = trackingOff != null && !(trackingOff.enable or true);

  # Webhook tracer (2026-12-22): the WebHook op must stay an UPSERT on
  # `url` with no scope (a reconcile would delete a consumer's own
  # webhook; `create` adds a row per apply, because the server assigns its
  # own store id - demo VM 2026-12-21). The object id, URL, level, lossy
  # flag, buffer numbers and the nineteen-event include set are the
  # contract; the signing key is a File secret path under the unit's
  # credential directory, never an inline value. Off by default, rendered
  # even when off.
  webhookEventIds = [
    "queue.message-queued"
    "queue.authenticated-message-queued"
    "queue.dsn-queued"
    "queue.rescheduled"
    "delivery.attempt-start"
    "delivery.delivered"
    "delivery.completed"
    "delivery.failed"
    "delivery.rcpt-to-rejected"
    "delivery.rcpt-to-failed"
    "delivery.message-rejected"
    "delivery.dsn-success"
    "delivery.dsn-temp-fail"
    "delivery.dsn-perm-fail"
    "delivery.double-bounce"
    "message-ingest.ham"
    "message-ingest.spam"
    "message-ingest.error"
    "message-ingest.duplicate"
  ];
  webhookSet = objects.WebHook or null;
  webhookBody = (webhookSet.objects or {})."wrapper-webhook-facts" or null;
  # The wrapper renders the set as a unique array (the plan validator's
  # required shape); a map is read by its keys.
  webhookEvents =
    if webhookBody == null
    then null
    else if builtins.isList webhookBody.events
    then webhookBody.events
    else builtins.attrNames (webhookBody.events or {});
  webhookPostureOk =
    webhookSet
    != null
    && !(webhookSet.reconcile or false)
    && (webhookSet.scope or null) == null
    && (webhookSet.match or null) == ["url"]
    && webhookBody != null
    # No "@type" in the body: the plan validator refuses it.
    && !(webhookBody ? "@type")
    && (webhookBody.enable or true) == false
    && (webhookBody.url or "") == "http://127.0.0.1:8098/hooks/stalwart"
    && (webhookBody.level or "") == "debug"
    && (webhookBody.lossy or true) == false
    && (webhookBody.eventsPolicy or "") == "include"
    && (webhookBody.discardAfter or 0) == 600000
    && (webhookBody.throttle or 0) == 1000
    && (webhookBody.timeout or 0) == 5000
    && webhookEvents != null
    && sorted webhookEvents == sorted webhookEventIds
    && (webhookBody.signatureKey or {}) ? "@type"
    && webhookBody.signatureKey."@type" == "File"
    && lib.hasPrefix "/run/credentials/" (webhookBody.signatureKey.filePath or "")
    && !(webhookBody.signatureKey ? secret);

  # enable = true with a key and a moved port/buffer: the object follows,
  # and the stalwart unit loads the credential.
  webhookOn = mkConfig {
    deliveryTracking.webhook = {
      enable = true;
      secretFile = "/etc/check-webhook-key";
      port = 8099;
      discardAfter = 120000;
    };
  };
  webhookOnBody = webhookOn.config.services.stalwart.provision.objects.WebHook.objects."wrapper-webhook-facts" or null;
  webhookOnOk =
    webhookOnBody
    != null
    && (webhookOnBody.enable or false)
    && (webhookOnBody.url or "") == "http://127.0.0.1:8099/hooks/stalwart"
    && (webhookOnBody.discardAfter or 0) == 120000
    && builtins.any (
      entry: entry == "mail-server-webhook-signing-key:/etc/check-webhook-key"
    ) (webhookOn.config.systemd.services.stalwart.serviceConfig.LoadCredential or []);

  # enable = true without a key: the wrapper's own assertion fires at eval.
  webhookNoKey = mkConfig {deliveryTracking.webhook.enable = true;};
  webhookNoKeyOk =
    builtins.any (
      a: !a.assertion && lib.hasInfix "deliveryTracking.webhook" a.message
    )
    webhookNoKey.config.assertions;

  # A consumer that pins the pre-1.0 server (the migrate tests' posture):
  # the webhook object still renders intact, and the journal include set
  # drops exactly the one event that server does not have
  # (`telemetry.events-dropped`: no variant at v0.16.27, present at
  # v1.0.0). Enabling the webhook there is refused: the signed-batch
  # contract is probed on 1.x only.
  pinPkgs = nixpkgs.legacyPackages.${system};
  on016 = extra:
    (mkConfigModules extra [{services.stalwart.package = pinPkgs.stalwart_0_16;}]).config;
  cfg016 = on016 {};
  tracer016 = cfg016.services.stalwart.provision.objects.Tracer.objects."wrapper-delivery-trail" or null;
  webhook016 = (cfg016.services.stalwart.provision.objects.WebHook.objects or {})."wrapper-webhook-facts" or null;
  old016Ok =
    tracer016
    != null
    && builtins.isList tracer016.events
    && builtins.elem "telemetry.webhook-error" tracer016.events
    && !(builtins.elem "telemetry.events-dropped" tracer016.events)
    && sorted tracer016.events
    == sorted (builtins.filter (event: event != "telemetry.events-dropped") fateEventIds)
    && webhook016
    != null
    && builtins.isList webhook016.events
    && sorted webhook016.events
    == sorted webhookEventIds;
  webhookOn016 = on016 {
    deliveryTracking.webhook = {
      enable = true;
      secretFile = "/etc/check-webhook-key";
    };
  };
  webhookOn016Rejected =
    builtins.any (
      a: !a.assertion && lib.hasInfix "deliveryTracking.webhook" a.message && lib.hasInfix "1.x server" a.message
    )
    webhookOn016.assertions;

  # A consumer's own webhook in the same class survives the wrapper's op:
  # both ids are in the set and the op stays an upsert.
  consumerWebhookSet =
    (mkConfigModules {} [
      {
        services.stalwart.provision.objects.WebHook.objects.siem = {
          enable = true;
          url = "https://siem.example.test/hook";
          level = "info";
          lossy = true;
          eventsPolicy = "exclude";
          events = [];
          httpAuth."@type" = "Unauthenticated";
          httpHeaders = {};
        };
      }
    ])
    .config
    .services
    .stalwart
    .provision
    .objects
    .WebHook;
  consumerWebhookOk =
    consumerWebhookSet.objects ? siem
    && consumerWebhookSet.objects ? "wrapper-webhook-facts"
    && !(consumerWebhookSet.reconcile or false);

  inherit (nixpkgs.legacyPackages.${system}) lib;

  renderedAttrs = {
    inherit domainName hostname;
    inherit reconcileWithoutMatch noMatchOutsideAllowlist accountSetMatchWrong;
    inherit listenerPostureOk settingsCoherent throttleOk;
    inherit tracerPostureOk trackingOffOk;
    inherit webhookPostureOk webhookOnOk webhookNoKeyOk consumerWebhookOk;
    inherit old016Ok webhookOn016Rejected;
    multilineExecs = builtins.length multilineExecs == 0;
    wrapperAssertionsClean = builtins.length wrapperAssertionFires == 0;
  };
  rendered = builtins.toJSON renderedAttrs;

  # NixOS base assertions (fileSystems, bootloader) fire in any partial
  # eval without a VM base - scope the cleanliness claim to the wrapper's
  # own assertion surface (mail-server/stalwart messages).
  wrapperAssertionFires =
    builtins.filter (
      a: !a.assertion && (lib.hasInfix "mail-server" a.message || lib.hasInfix "stalwart" a.message)
    )
    base.config.assertions;
in
  assert domainName == hostname || throw "provision-plan-eval: the wrapper Domain name (${domainName}) must equal services.mail-server.hostname (${hostname}) - addresses synthesize as name@<Domain.name>, a split lands them outside the local namespace.";
  assert builtins.length reconcileWithoutMatch == 0 || throw "provision-plan-eval: reconcile sets without an explicit match property: ${toString reconcileWithoutMatch} - reconcile DELETES by key, a null match is a footgun.";
  assert builtins.length noMatchOutsideAllowlist == 0 || throw "provision-plan-eval: object sets without match outside the documented implicit-key allowlist (${toString implicitKeyAllowlist}): ${toString noMatchOutsideAllowlist}.";
  assert !accountSetMatchWrong || throw "provision-plan-eval: an Account set exists but does not match on [\"name\"] (the e2e/demo idempotence posture).";
  assert listenerPostureOk || throw "provision-plan-eval: the NetworkListener plan drifted from the fallback port set (smtp 25 / submission 587 / submissions 465 / imaps 993 / http httpBind) or lost match=[name]+reconcile.";
  assert settingsCoherent || throw "provision-plan-eval: SystemSettings.defaultHostname/defaultDomainId drifted from the wrapper hostname/Domain id.";
  assert (builtins.length multilineExecs == 0) || throw "provision-plan-eval: multi-line text found in Exec* of ${toString multilineExecs} - systemd rejects it ('Unbalanced quoting'); scripts must stay on store paths.";
  assert throttleOk || throw "provision-plan-eval: the MtaInboundThrottle set lost its description match key / body key vocabulary.";
  assert tracerPostureOk || throw "provision-plan-eval: the delivery-tracker Tracer op drifted (reconcile + match \"*\" + Journal scope + wrapper-delivery-trail body with the fate include set) - the per-message journal trail depends on this exact shape.";
  assert trackingOffOk || throw "provision-plan-eval: deliveryTracking.enable=false must still render the Tracer provisioned-but-disabled (enable=false), not omit it.";
  assert webhookPostureOk || throw "provision-plan-eval: the webhook tracer op drifted (upsert on [\"url\"], no scope, the wrapper-webhook-facts body: debug, lossy=false, include, the nineteen events, a File signing key under /run/credentials, never inline, off by default) - the mail-facts receiver depends on this exact shape.";
  assert webhookOnOk || throw "provision-plan-eval: deliveryTracking.webhook.enable=true must enable the object, move its URL and buffer with the options, and load the signing key as a systemd credential of the stalwart unit.";
  assert webhookNoKeyOk || throw "provision-plan-eval: deliveryTracking.webhook.enable=true without secretFile must fire the wrapper's assertion (the receiver refuses an unsigned batch).";
  assert consumerWebhookOk || throw "provision-plan-eval: a consumer's own WebHook object must survive beside the wrapper's (the op is an upsert, never a reconcile).";
  assert old016Ok || throw "provision-plan-eval: on a 0.16 server the journal tracer must drop exactly telemetry.events-dropped (the server has no such event) and the webhook object must stay intact.";
  assert webhookOn016Rejected || throw "provision-plan-eval: deliveryTracking.webhook.enable=true on a 0.16 server must fire the wrapper's assertion (the signed-batch contract is probed on 1.x only).";
  assert (builtins.length wrapperAssertionFires == 0) || throw "provision-plan-eval: the base config carries firing wrapper assertions: ${toString (map (a: a.message) wrapperAssertionFires)}";
    builtins.derivation {
      name = "provision-plan-eval-${system}";
      inherit system;
      PATH = "${nixpkgs.legacyPackages.${system}.coreutils}/bin:${nixpkgs.legacyPackages.${system}.gnugrep}/bin";
      passAsFile = ["rendered"];
      inherit rendered;
      builder = "/bin/sh";
      args = [
        "-c"
        ''
          grep -q '"domainName":"mail.check.test"' "$renderedPath"
          grep -q '"reconcileWithoutMatch":\[\]' "$renderedPath"
          grep -q '"noMatchOutsideAllowlist":\[\]' "$renderedPath"
          grep -q '"accountSetMatchWrong":false' "$renderedPath"
          grep -q '"listenerPostureOk":true' "$renderedPath"
          grep -q '"settingsCoherent":true' "$renderedPath"
          grep -q '"multilineExecs":true' "$renderedPath"
          grep -q '"throttleOk":true' "$renderedPath"
          grep -q '"tracerPostureOk":true' "$renderedPath"
          grep -q '"trackingOffOk":true' "$renderedPath"
          grep -q '"webhookPostureOk":true' "$renderedPath"
          grep -q '"webhookOnOk":true' "$renderedPath"
          grep -q '"webhookNoKeyOk":true' "$renderedPath"
          grep -q '"consumerWebhookOk":true' "$renderedPath"
          grep -q '"old016Ok":true' "$renderedPath"
          grep -q '"webhookOn016Rejected":true' "$renderedPath"
          grep -q '"wrapperAssertionsClean":true' "$renderedPath"
          touch "$out"
        ''
      ];
    }
