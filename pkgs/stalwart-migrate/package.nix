# VENDORED from NixOS/nixpkgs pkgs/by-name/st/stalwart-migrate/package.nix
# at rev c555305170f8bdcc9d420912c04cdf3d6d61d08c (this flake's own nixpkgs
# pin, 2026-12-01; packaged there as `stalwart-migrate` 1.0.9). Local
# deltas ONLY: version 1.0.9 -> 1.1.0 (upstream latest, 2026-12-03; src +
# cargoHash are nixpkgs master's own committed 1.1.0 values, commit
# 79e8a1e2), the `checkFlags` flaky-test skip carried over from that
# master commit (inert at the default `withTests = false`), the
# `passthru.tests` self-reference and the `stalwart-migrate` argument it
# resolved dropped (a vendored copy sits OUTSIDE the nixpkgs package
# scope, so `stalwart-migrate.override` would silently bind to the PIN's
# package and build that one with tests), the maintainers list dropped
# (vendored files do not self-update), and provenance comments. The
# expression is otherwise verbatim.
#
# WHY vendored again (2026-12-13): 1.1.0 "writes stores for Stalwart
# v1.2.3, which it now requires" (upstream CHANGELOG) and is the tool
# that matches the wrapper's default server (pkgs/stalwart_1, 1.2.4
# since 2026-12-13): migrated default roles get the v1.2 permissions,
# relay routes with a user name and secret become `Basic` auth, vacation
# responses become the v1.2 managed Sieve script. The pin still ships
# 1.0.9 and cannot move alone (the SystemNix pairing doctrine), so the
# tool rides the all-latest vendor train again - the same shape it had
# at v1.0.6 until the 2026-12-02 pin advance retired that copy. When a
# pin ships stalwart-migrate >= this version, delete this directory and
# point `packages.stalwart-migrate` back at pkgs.stalwart-migrate (zero
# consumer churn).
#
# EDITION CONTRACT: the default build is OSS (`withEnterprise ? false`,
# no `enterprise` feature) - "The edition of the v1 server that will
# open the target must match the edition of this tool", and the
# wrapper's server is the OSS build (pkgs/stalwart_1,
# `stalwartEnterprise ? false`). The rehearsal that proves the tool +
# server pairing is tests/stalwart-migrate-1x-e2e.nix; the tool's own
# suite runs against live stores by design and is off by default.
{
  lib,
  fetchFromGitHub,
  rustPlatform,
  versionCheckHook,
  aws-lc,
  pkg-config,
  cacert,
  sqlite,
  zstd,
  withEnterprise ? false,
  withTests ? false,
}: let
  variant = lib.optionalString withEnterprise "enterprise";
in
  rustPlatform.buildRustPackage (finalAttrs: {
    pname = "stalwart-migrate" + lib.optionalString withEnterprise "-${variant}";
    version = "1.1.0";

    src = fetchFromGitHub {
      owner = "stalwartlabs";
      repo = "stalwart-migrate";
      tag = "v${finalAttrs.version}";
      hash = "sha256-T2i50ExWmafbBa5yHbH1B3kX7ijsDmqtJfTt2JumTt0=";
    };

    cargoHash = "sha256-ri8RSBoS3fYHJ5cGdfUQMjUf7PXYJz+/NThpEjsA/rY=";

    __structuredAttrs = true;
    strictDeps = true;

    env = {
      STRESS_SEEDS = 5;
    };

    nativeBuildInputs = [
      pkg-config
      rustPlatform.bindgenHook
    ];

    buildInputs = [
      aws-lc
      sqlite
      zstd
    ];

    buildNoDefaultFeatures = true;
    buildFeatures =
      [
        "rocks"
        "sqlite"
        "postgres"
        "mysql"
        "s3"
        "azure"
        "redis"
      ]
      ++ lib.optionals withEnterprise ["enterprise"];

    cargoBuildFlags = [
      "-p"
      "migrate"
    ];

    doCheck = withTests;

    nativeCheckInputs = [
      cacert
    ];

    cargoTestFlags = finalAttrs.cargoBuildFlags;

    checkFlags = map (test: "--skip=${test}") [
      # flaky test, may fail due to:
      #  thread 'write_slots_bound_the_account_split' (348591) panicked at crates/migrate/tests/orchestrator.rs:1620:5:
      #  peak 1
      "write_slots_bound_the_account_split"
    ];

    nativeInstallCheckInputs = [
      versionCheckHook
    ];

    doInstallCheck = true;

    meta = {
      description =
        "Tool to assist with migration from v0.16.27 to v1"
        + lib.optionalString (variant != "") " (${variant})";

      longDescription =
        ''
          `stalwart-migrate` moves the data of a Stalwart Mail and Collaboration Server v0.16.27 deployment
          to Stalwart v1, and can move it back again if the upgrade has to be reverted.

          `${
            if variant == ""
            then "oss"
            else variant
          }` variant is built with the following features:
        ''
        + lib.strings.concatMapStrings (feat: "* " + feat + "\n") finalAttrs.buildFeatures;
      homepage = "https://github.com/stalwartlabs/stalwart-migrate";
      changelog = "https://github.com/stalwartlabs/stalwart-migrate/releases/tag/${finalAttrs.src.tag}";
      license =
        [
          lib.licenses.agpl3Only
        ]
        ++ lib.optionals withEnterprise [
          lib.licenses.stalwart
        ];
      mainProgram = "stalwart-migrate";
    };
  })
