# VENDORED from NixOS/nixpkgs pkgs/by-name/st/stalwart_1/spam-filter.nix
# at rev 23bf3288d87fd6d46b0f2ef6e7050b770839f5d6 (packaged there as
# spam-filter 3.0.5). Local deltas ONLY: version 3.0.5 -> 3.0.8 (upstream
# latest, 2026-12-20; src hash is nixpkgs master's own committed 3.0.8
# value), the `stalwart_1` meta-maintainers argument, the
# update-script machinery, provenance comments, and `passthru.resource`
# ADDED: the vendored NixOS module's spam-filter seam consumes
# `cfg.package.spam-filter.resource or "<out>/spam-filter.toml"`, so the
# 1.x subpackage (json.gz payload) and the 0.16 pin's subpackage (toml
# payload) both resolve without version-string matching in the module.
# First vendored 2026-11-05 from nixpkgs master (fb5c4451) at 3.0.3 ->
# 3.0.4; re-based on the pin's expression at the 2026-12-02 pin advance
# and at the 2026-12-28 one (c555305 -> 23bf3288).
{
  lib,
  fetchFromGitHub,
  stdenvNoCC,
  python3,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "spam-filter";
  version = "3.0.8";

  src = fetchFromGitHub {
    owner = "stalwartlabs";
    repo = "spam-filter";
    tag = "v${finalAttrs.version}";
    hash = "sha256-CwidlnVMa6AsfAg/wVc+SxgsR2CfsoKUDlU+o/s8EaY=";
  };

  __structuredAttrs = true;

  nativeBuildInputs = [python3];

  buildPhase = ''
    runHook preBuild
    python3 generate_rules_json.py
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp spam-filter-rules.json.gz $out
    runHook postInstall
  '';

  passthru = {
    resource = "${finalAttrs.finalPackage}/spam-filter-rules.json.gz";
  };

  meta = {
    description = "Spam filter module for the Stalwart server";
    homepage = "https://github.com/stalwartlabs/spam-filter";
    changelog = "https://github.com/stalwartlabs/spam-filter/blob/${finalAttrs.src.tag}/CHANGELOG.md";
    license = with lib.licenses;
      OR [
        mit
        asl20
      ];
  };
})
