# perSystem packages: Stalwart 1.x, AHEAD of nixpkgs (owner decision
# 2026-11-05, "all my tech latest"). The expression is vendored under
# pkgs/stalwart_1/ (nixpkgs shape, provenance in-file) and exposed under
# nixpkgs' OWN attr name: the pin (c555305) ships `stalwart_1` 1.2.0 but
# no 1.x NixOS module, so the vendored copy carries the latest 1.2.2.
# When a pin ships stalwart_1 >= the vendored version WITH a 1.x module,
# delete the directory and point this output at pkgs.stalwart_1 with zero
# consumer churn.
#
# The wrapper DEFAULT is this vendored line since the owner flip of
# 2026-11-15 (modules/mail-server.nix callPackages it directly): a 1.x
# binary cannot run against a pre-1.0 store (v1.0.0 redesigned the
# database layout and renumbered every id space - migration via the
# pin's pkgs.stalwart-migrate is a hard prerequisite; ledger + the
# package.nix doctrine comment own the details). Consumers still on a
# pre-1.0 store pin services.stalwart.package = pkgs.stalwart_0_16 until
# migrated.
#
# RETIRED 2026-12-02 (pin advance fe132422 -> c555305): the vendor copies
# of the provision CLI (pkgs/stalwart-cli-1_0, 1.0.14) and the migration
# tool (pkgs/stalwart-migrate, v1.0.6) existed only while the pin was
# behind. The pin now ships stalwart-cli 2.0.1 and stalwart-migrate 1.0.9
# (OSS variant - built without the default `enterprise` feature, the
# edition the wrapper's OSS server opens), both upstream latest, and the
# wrapper + tests read them straight from pkgs.
{
  perSystem = {pkgs, ...}: {
    packages = {
      stalwart_1 = pkgs.callPackage ../pkgs/stalwart_1/package.nix {};
      # Re-exported for `nix run .#stalwart-migrate` (the 0.16 -> 1
      # store migration, README "Stalwart 1.x"): the pin's OSS build.
      stalwart-migrate = pkgs.stalwart-migrate;
    };
  };
}
