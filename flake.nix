{
  description = "nix-email: declarative mail stack (Stalwart server + DMARC report monitoring) for LarsArtmann hosts";

  inputs = {
    # Pinned to the same nixpkgs rev as SystemNix (compat doctrine):
    # services.stalwart runs Stalwart 1.x via the VENDORED 1.x package
    # (pkgs/stalwart_1/, ahead of the pin) on the VENDORED 0.16 module
    # (modules/stalwart-module/, from nixpkgs PR #552103 - nixpkgs' own
    # stalwart.nix is still the 0.15 module at this rev (pkgs.stalwart =
    # 0.15.5 alias; still a single file, `services/mail/stalwart.nix`, in
    # module-list, checked 2026-12-28) and is disabledModules-swapped by
    # our wrapper.
    # Verified present at this rev (nix eval 2026-12-28): stalwart_0_16
    # 0.16.27 (x86_64 needs x86-64-v2 - VMs set -cpu max, see
    # tests/common.nix v2CpuPatches), stalwart_1 1.2.4 (NO 1.x NixOS
    # module - the reason the 1.x line stays vendored), stalwart-cli 2.0.1
    # (the provision CLI for BOTH lines - >= 1.0.14 parses the 1.x
    # schema), stalwart-migrate 1.1.0 (OSS variant), parsedmarc 11.0.4
    # (py3.14.10, imapclient 4.3.0), mailsuite 2.3.7, mailpit 1.34.1,
    # swaks 20240103.0, imapsync 2.314, stalwart-vandelay 2.0.1. PR #566282
    # (parsedmarc OpenSearch switch) IS in this pin:
    # provision.elasticsearch is mkRemovedOptionModule - the wrapper ports
    # to provision.opensearch.
    # AHEAD OF NIXPKGS (owner decision 2026-11-05, "all latest"): the
    # pin's parsedmarc 11.0.4 is a PIN FACT ONLY - the wrapper default is
    # the vendored 11.3.0 closure (pkgs/parsedmarc/; delete wholesale
    # when the pin ships >= 11.3.0) on the pin's mailsuite 2.3.7. Stalwart
    # 1.4.0 (+ webui 2.3.1 + spam-filter 3.0.8) is vendored in
    # pkgs/stalwart_1/ (advanced 2026-12-28 from 1.2.4/2.2.0, on the
    # rustPackages_1_100 platform - 1.4.0 needs rustc >= 1.100) - the
    # module DEFAULT is that 1.x line since the
    # owner flip of 2026-11-15 (1.x is a hard store boundary: a pre-1.0
    # store migrates via stalwart-migrate BEFORE switching, or pins
    # stalwart_0_16; stalwart-e2e + the migration rehearsal keep the flip
    # verified). The 1.x provision CLI rode a vendor copy
    # (pkgs/stalwart-cli-1_0/) only while the pin was behind - RETIRED
    # 2026-12-02 (the pin ships 2.0.1). The migration tool is VENDORED
    # since 2026-12-13 (pkgs/stalwart-migrate/, 1.2.0): it "writes stores
    # for Stalwart v1.3.1, which it now requires" - the tool that matches
    # the server train. This pin ships stalwart_1 1.2.4 and
    # stalwart-migrate 1.1.0 (the train this wrapper deployed until
    # 2026-12-28), one release behind each copy; delete each copy when a
    # pin ships >= its version for good.
    # ADVANCED 2026-12-28 c555305 -> 23bf3288 to track SystemNix's lock
    # (their nixpkgs floats nixos-unstable; they moved first, on
    # 2026-12-17 - their follows already forced this rev onto the
    # wrapper's contract check; the c555305 -> 23bf3288 nixpkgs delta for
    # this wrapper: the parsedmarc module and the 0.15 stalwart.nix are
    # byte-identical, stalwart_1 1.2.0 -> 1.2.4, stalwart-migrate 1.0.9 ->
    # 1.1.0, mailpit 1.34.0 -> 1.34.1, stalwart-vandelay 1.0.15 -> 2.0.1,
    # kernel 6.18.66 -> 6.18.68; python 3.14.10, imapclient 4.3.0,
    # mailsuite 2.3.7, systemd 262.2 and rocksdb_11_8 11.8.1 unchanged).
    nixpkgs.url = "github:NixOS/nixpkgs/23bf3288d87fd6d46b0f2ef6e7050b770839f5d6";

    # flake-parts (SystemNix / nix-international-telephony pattern).
    # nixpkgs-lib follows OUR pinned nixpkgs, so perSystem's `lib` special
    # arg is the same lib the modules and tests evaluate against - no
    # second nixpkgs rev enters the lock.
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
  };

  # NOTE: keep the ellipsis - Nix ALWAYS passes `self` to outputs, and
  # flake-parts additionally needs the whole `inputs` set. A closed
  # pattern (the "flake lint nit" of commit a4fc343) broke evaluation:
  # "function 'outputs' called with unexpected argument 'self'".
  # Only `flake-parts` stays in the destructure since the module split
  # (2026-10-05): `self`/`nixpkgs` ride in `inputs` for the sub-modules'
  # module args, and named-but-unused patterns trip deadnix + statix.
  outputs = inputs @ {flake-parts, ...}: let
    # EVAL-TIME GUARDS (SystemNix allEvalGuards pattern) live in
    # flake-modules/lock-guards.nix. MEASURED 2026-09-22: `nix flake lock`
    # is NOT outputs-forcing - it neither runs these guards nor forces
    # check leaves; drift that moves the lock behind nix's back is caught
    # at the next outputs-forcing command (details in that file).
    allEvalGuards = import ./flake-modules/lock-guards.nix {
      lockFile = builtins.fromJSON (builtins.readFile ./flake.lock);
    };
  in
    builtins.seq allEvalGuards
    flake-parts.lib.mkFlake {inherit inputs;} {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      # flake-parts module split (2026-10-05): each file contributes
      # flake-level and/or perSystem outputs. `checks` and `demo-vm`
      # receive `inputs`/`self` as module args; perSystem files destructure
      # `pkgs` (flake-parts' built-in nixpkgs module) and use `pkgs.lib`.
      imports = [
        ./flake-modules/nixos-modules.nix
        ./flake-modules/demo-vm.nix
        ./flake-modules/checks.nix
        ./flake-modules/devshells.nix
        ./flake-modules/probe-package.nix
        ./flake-modules/stalwart-1-package.nix
        ./flake-modules/parsedmarc-package.nix
      ];
    };
}
