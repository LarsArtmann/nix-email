# VENDORED from NixOS/nixpkgs pkgs/by-name/st/stalwart-migrate/package.nix
# at rev 23bf3288d87fd6d46b0f2ef6e7050b770839f5d6 (this flake's own nixpkgs
# pin, 2026-12-28; packaged there as `stalwart-migrate` 1.1.0). Local
# deltas ONLY: version 1.1.0 -> 1.2.0 (upstream latest, 2026-12-21; src +
# cargoHash are nixpkgs master's own committed 1.2.0 values, commit
# 956944b7), the `passthru.tests` self-reference and the
# `stalwart-migrate` argument it resolved dropped (a vendored copy sits
# OUTSIDE the nixpkgs package scope, so `stalwart-migrate.override` would
# silently bind to the PIN's package and build that one with tests), the
# maintainers list dropped (vendored files do not self-update), and
# provenance comments. The `checkFlags` flaky-test skip is nixpkgs' own
# at this rev (inert at the default `withTests = false`). The expression
# is otherwise verbatim.
#
# WHY vendored (2026-12-13; the copy survived the 2026-12-28 pin advance,
# where the pin caught up with its then version 1.1.0): the tool must
# match the server train. 1.2.0 "writes stores for Stalwart v1.3.1,
# which it now requires" (upstream CHANGELOG) and pairs with the
# wrapper's default server (pkgs/stalwart_1, 1.4.0 since 2026-12-28);
# 1.1.0 was the tool of the 1.2.x line, whose stores are one release
# behind what the pin ships. Same shape as v1.0.6 until the 2026-12-02
# pin advance retired that copy. When a pin ships stalwart-migrate >=
# this version, delete this directory and point `packages.stalwart-migrate`
# back at pkgs.stalwart-migrate (zero consumer churn).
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
    version = "1.2.0";

    src = fetchFromGitHub {
      owner = "stalwartlabs";
      repo = "stalwart-migrate";
      tag = "v${finalAttrs.version}";
      hash = "sha256-Wh+fzCM1C6Riso1gbsbtR+79r2ZhFp/RiPCMVbFBKBE=";
    };

    cargoHash = "sha256-hdJ08hJ+Xr5l/MvCBsLnQ3jbeTP1xubRNTv2EkgSbtk=";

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
