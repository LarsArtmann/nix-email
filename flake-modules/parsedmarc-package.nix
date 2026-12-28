# perSystem package: parsedmarc 11.3.0, AHEAD of nixpkgs (owner decision
# 2026-11-05, "all my tech latest"; the 11.2.x/11.3.0 security-fix line,
# led by GHSA-3588-2mr7-vrcm). The pin (23bf3288) ships 11.0.4. Unlike the
# stalwart_1 case there is NO store-migration boundary - parsedmarc is a
# stateless parser/poller - so the wrapper DEFAULT is this closure
# (modules/dmarc-monitor.nix services.dmarc-monitor.package); the attr
# name matches nixpkgs exactly, so the pin advance that ships parsedmarc
# >= 11.3.0 deletes pkgs/parsedmarc/ wholesale with zero consumer churn.
{
  perSystem = {pkgs, ...}: {
    packages.parsedmarc = import ../pkgs/parsedmarc {inherit pkgs;};
  };
}
