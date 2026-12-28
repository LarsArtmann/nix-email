# The ahead-of-nixpkgs parsedmarc closure, assembled in ONE place:
# parsedmarc 11.3.0 (vendored; the 23bf3288 pin ships 11.0.4) on the PIN's
# own mailsuite 2.3.7 - parsedmarc 11.3.0 floors mailsuite >= 2.3.7, and a
# vendor mailsuite copy (2.3.4) rode along only until the 2026-12-02 pin
# advance shipped the floor in-pin. The wrapper module
# (modules/dmarc-monitor.nix) defaults services.dmarc-monitor.package to
# this closure, and flake-modules/parsedmarc-package.nix exposes it as
# packages.parsedmarc - both import THIS file so there is exactly one
# definition of what "the deployed parsedmarc" is. When the pin advance
# ships parsedmarc >= 11.3.0, delete this directory and point the seam
# back at pkgs.parsedmarc (zero consumer churn; same retirement doctrine
# as pkgs/stalwart_1).
{pkgs}:
pkgs.python3.pkgs.callPackage ./package.nix {}
