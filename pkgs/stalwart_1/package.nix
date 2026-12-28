# VENDORED from NixOS/nixpkgs pkgs/by-name/st/stalwart_1/package.nix at
# rev 23bf3288d87fd6d46b0f2ef6e7050b770839f5d6 (this flake's own nixpkgs
# pin, 2026-12-28; packaged there as `stalwart_1` 1.2.4 with NO NixOS
# module). Local deltas ONLY: version 1.2.4 -> 1.4.0 (upstream latest,
# 2026-12-28; derived here the same day - nixpkgs master was still at
# 1.3.2: src hash by `nix flake prefetch`, cargoHash by a fake-hash
# vendor build), the TOOLCHAIN (rustPackages_1_100.rustPlatform instead of
# the pin's default rustc 1.99.1 - see the TOOLCHAIN DELTA comment below
# the argument list), the update-script machinery and the maintainers list
# dropped (vendored files do not self-update), and provenance comments.
#
# The expression is otherwise verbatim and the output attr carries
# nixpkgs' own name (flake `packages.stalwart_1`), so a future pin that
# ships stalwart_1 >= this version TOGETHER WITH a 1.x NixOS module can
# delete this directory wholesale.
#
# 1.4.0 against this expression: the crate pin the build leans on is
# unchanged (librocksdb-sys 0.19.0+11.8.1 at 1.2.4 and at 1.4.0, so
# rocksdb_11_8 stays) and the `foundationdb` build feature survives (only
# `foundationdb-c` was removed).
#
# History: first vendored 2026-11-05 from nixpkgs master (fb5c4451) at
# 1.0.0 -> 1.0.3 under the name `stalwart_1_0`, when the pin had no 1.x
# attr at all. Re-based on the pin's own expression at the 2026-12-02 pin
# advance (fe132422 -> c555305) and renamed to nixpkgs' real attr name;
# advanced to 1.2.4 on 2026-12-13; re-based at the 2026-12-28 pin advance
# (c555305 -> 23bf3288, where nixpkgs ships that same 1.2.4 and drops the
# `cargoTestFlags` line - dropped here too).
# The first copy linked openssl/protobuf and DROPPED the ROCKSDB_* env
# vars to build the librocksdb-sys-vendored RocksDB 11.8.1 (the old pin's
# system rocksdb 10.10.1 failed with `rocksdb_slicetransform_create`
# arity errors); the pin now ships rocksdb_11_8, so that delta is gone.
#
# DEPLOYMENT DOCTRINE (nix-email): this package is the stay-current path
# for the Stalwart 1.x line, AHEAD of nixpkgs by owner decision ("all my
# tech latest"), and the WRAPPER DEFAULT since the owner flip of
# 2026-11-15 (modules/mail-server.nix callPackages it). 1.x is a hard
# store boundary: Stalwart 1.0.0 redesigned the database layout and
# renumbered every numeric id space; a 1.x binary CANNOT run against a
# 0.16 store - migrate offline with stalwart-migrate (the vendored
# pkgs/stalwart-migrate since 2026-12-13, v1.2.0) FIRST, or pin
# services.stalwart.package =
# pkgs.stalwart_0_16 (README ledger "Stalwart 1.x").
{
  lib,
  stdenv,
  callPackage,
  fetchFromGitHub,
  aws-lc,
  bzip2,
  pkg-config,
  rocksdb_11_8,
  rust-jemalloc-sys-unprefixed,
  rustPackages_1_100,
  sqlite,
  zstd,
  stalwartEnterprise ? false,
}: let
  rocksdb = rocksdb_11_8;
  # TOOLCHAIN DELTA (2026-12-28, with 1.4.0): 1.4.0's lockfile carries
  # smallvec 2.0.0, whose rust-version is 1.100, and cargo refuses the
  # pin's default platform ("rustc 1.99.1 is not supported by the following
  # package: smallvec@2.0.0 requires rustc 1.100"). This pin ships 1.100.0
  # as rustPackages_1_100 (in the binary cache; the in-tree idiom at this
  # rev, e.g. by-name aurelia, cargo-binstall, gopher64). Drop this line
  # once a pin's default rustc is >= 1.100 (nixpkgs master 956944b7:
  # 1.100.1).
  inherit (rustPackages_1_100) rustPlatform;
in
  rustPlatform.buildRustPackage (finalAttrs: {
    pname = "stalwart" + (lib.optionalString stalwartEnterprise "-enterprise");
    version = "1.4.0";

    __structuredAttrs = true;

    src = fetchFromGitHub {
      owner = "stalwartlabs";
      repo = "stalwart";
      tag = "v${finalAttrs.version}";
      hash = "sha256-hi/1ihekxnADiRaJquPWuveg1Eq/Zb3/wM3bsjppUS0=";
    };

    cargoHash = "sha256-MOoZK15Aq/76GUEWkFpcBc08hgv9qrC+km9Dzj7Ddh8=";

    env =
      {
        ROCKSDB_INCLUDE_DIR = "${rocksdb}/include";
        ROCKSDB_LIB_DIR = "${rocksdb}/lib";
      }
      // lib.optionalAttrs
      (stdenv.hostPlatform.isLinux && (stdenv.hostPlatform.isAarch64 || stdenv.hostPlatform.isArmv7))
      {
        # Required to fix Stalwart on ARM systems with 16 KB page size.
        JEMALLOC_SYS_WITH_LG_PAGE = 16;
      };

    # for jieba-rs's include-flate proc macro
    depsBuildBuild = [
      pkg-config
      zstd
    ];

    nativeBuildInputs = [
      pkg-config
      rustPlatform.bindgenHook
    ];

    buildInputs = [
      aws-lc
      bzip2
      rust-jemalloc-sys-unprefixed
      sqlite
      zstd
    ];

    # https://github.com/stalwartlabs/stalwart/blob/v1.2.2/.github/workflows/ci.yml#L360
    buildNoDefaultFeatures = true;
    buildFeatures =
      [
        "sqlite"
        "postgres"
        "mysql"
        "rocks"
        "foundationdb"
        "s3"
        "redis"
        "keep"
        "azure"
        "nats"
        "exchange"
      ]
      ++ lib.optionals stalwartEnterprise ["enterprise"];

    cargoBuildFlags = [
      "-p"
      "stalwart"
    ];

    # Since 0.16.27 -> 1.0.0, tests have been deleted from upstream and only accessible in a private repository [1].
    # Therefore, removing all code related to setting up test infra to clean up module, and disable doCheck.
    #  [1] https://stalw.art/blog/protecting-stalwart/
    doCheck = false;

    postInstall = ''
      mkdir -p $out/etc/stalwart

      mkdir -p $out/lib/systemd/system

      substitute resources/systemd/stalwart-mail.service $out/lib/systemd/system/stalwart.service \
        --replace-fail "__PATH__" "$out"
    '';

    passthru = {
      inherit rocksdb; # make used rocksdb version available (e.g., for backup scripts)
      webui = callPackage ./webui.nix {};
      spam-filter = callPackage ./spam-filter.nix {};
    };

    meta = {
      description = "Secure, modern, all-in-one mail and collaboration server";
      longDescription = ''
        Secure, scalable and fluent in every protocol (IMAP, JMAP, SMTP, CalDAV, CardDAV, WebDAV).
      '';
      homepage = "https://github.com/stalwartlabs/stalwart";
      changelog = "https://github.com/stalwartlabs/stalwart/blob/${finalAttrs.src.tag}/CHANGELOG.md";
      license =
        [
          lib.licenses.agpl3Only
        ]
        ++ lib.optionals stalwartEnterprise [
          lib.licenses.stalwart
        ];
      maxSilent = 14400; # 4 hours
      mainProgram = "stalwart";
    };
  })
