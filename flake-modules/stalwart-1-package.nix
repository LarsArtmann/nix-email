# perSystem packages: Stalwart 1.x, AHEAD of nixpkgs (owner decision
# 2026-11-05, "all my tech latest"). The expression is vendored under
# pkgs/stalwart_1/ (nixpkgs shape, provenance in-file) and exposed under
# nixpkgs' OWN attr name: the pin (c555305) ships `stalwart_1` 1.2.0 but
# no 1.x NixOS module, so the vendored copy carries the latest 1.2.4
# (+ webui 2.2.0 + spam-filter 3.0.5).
# When a pin ships stalwart_1 >= the vendored version WITH a 1.x module,
# delete the directory and point this output at pkgs.stalwart_1 with zero
# consumer churn.
#
# The wrapper DEFAULT is this vendored line since the owner flip of
# 2026-11-15 (modules/mail-server.nix callPackages it directly): a 1.x
# binary cannot run against a pre-1.0 store (v1.0.0 redesigned the
# database layout and renumbered every id space - migration via
# stalwart-migrate is a hard prerequisite; ledger + the
# package.nix doctrine comment own the details). Consumers still on a
# pre-1.0 store pin services.stalwart.package = pkgs.stalwart_0_16 until
# migrated.
#
# RETIRED 2026-12-02 (pin advance fe132422 -> c555305): the vendor copy
# of the provision CLI (pkgs/stalwart-cli-1_0, 1.0.14) existed only while
# the pin was behind; the pin ships stalwart-cli 2.0.1 (still upstream
# latest 2026-12-13) and the wrapper + tests read it straight from pkgs.
#
# RE-VENDORED 2026-12-13: the migration tool (pkgs/stalwart-migrate,
# v1.1.0). The pin still ships 1.0.9 and cannot move alone (SystemNix
# pairing doctrine), while 1.1.0 is the tool that writes stores for the
# server this flake now deploys (1.2.4) - provenance + retirement
# trigger in-file. The migration rehearsal (tests/stalwart-migrate-1x-
# e2e.nix) runs THIS copy against THIS server.
{
  perSystem = {pkgs, ...}: {
    packages = {
      stalwart_1 = pkgs.callPackage ../pkgs/stalwart_1/package.nix {};
      # Exposed for `nix run .#stalwart-migrate` (the 0.16 -> 1 store
      # migration, README "Stalwart 1.x"): the vendored OSS build.
      stalwart-migrate = pkgs.callPackage ../pkgs/stalwart-migrate/package.nix {};
    };
  };
}
