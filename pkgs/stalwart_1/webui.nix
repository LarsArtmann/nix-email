# VENDORED from NixOS/nixpkgs pkgs/by-name/st/stalwart_1/webui.nix at
# rev c555305170f8bdcc9d420912c04cdf3d6d61d08c (packaged there as webui
# 2.1.1). Local deltas ONLY: version 2.1.1 -> 2.2.0 (upstream latest,
# 2026-12-07 - REQUIRED by server 1.2.4 for the branding settings; src +
# npmDepsHash are nixpkgs master's own committed 2.2.0 values, commit
# 340739dc), the `stalwart_1` meta-maintainers argument, the
# update-script machinery, and provenance comments. First vendored
# 2026-11-05 from nixpkgs master (fb5c4451) at 2.0.0 -> 2.0.5; re-based
# on the pin's expression at the 2026-12-02 pin advance.
{
  lib,
  buildNpmPackage,
  zip,
  fetchFromGitHub,
}:
buildNpmPackage (finalAttrs: {
  pname = "webui";
  version = "2.2.0";

  src = fetchFromGitHub {
    owner = "stalwartlabs";
    repo = "webui";
    tag = "v${finalAttrs.version}";
    hash = "sha256-UfEFU37BGCzpN8nnGrMebjHPmKIFsiYbZXhzErqb6lE=";
  };

  npmDepsHash = "sha256-GRWQDcd/5t5oUasnDTaEQ7KMSKZVfcS9mRa4EDc0uAY=";
  __structuredAttrs = true;

  env = {
    # https://github.com/stalwartlabs/webui/tree/main#environment-variables
    # https://github.com/stalwartlabs/webui/blob/main/.env.development
    VITE_API_BASE_URL = "";
  };

  nativeBuildInputs = [zip];
  preBuild = ''
    rm .env.development
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cd dist
    zip -r $out/webui.zip *
    cd ..
    runHook postInstall
  '';

  meta = {
    description = "Stalwart WebUI";
    longDescription = ''
      Stalwart WebUI is schema-driven single-page application for administering Stalwart.

      After authentication the panel fetches a JSON schema from the server and dynamically
      generates all forms, lists, navigation, and layouts from that schema. Nothing is hardcoded.
    '';
    homepage = "https://github.com/stalwartlabs/webui";
    changelog = "https://github.com/stalwartlabs/webui/blob/${finalAttrs.src.tag}/CHANGELOG.md";
    license = lib.licenses.OR [
      lib.licenses.agpl3Only
      {
        fullName = "Stalwart Enterprise License 2.0 (SELv2) Agreement";
        url = "https://github.com/stalwartlabs/webui/blob/main/LICENSES/LicenseRef-SEL.txt";
        free = false;
        redistributable = false;
      }
    ];
  };
})
