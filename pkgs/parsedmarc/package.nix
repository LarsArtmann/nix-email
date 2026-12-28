# Vendored parsedmarc 11.3.0, AHEAD of nixpkgs (owner decision 2026-11-05,
# "all my tech latest"). The 23bf3288 pin ships 11.0.4; 11.3.0 is upstream
# latest (2026-11-11) and carries the 11.2.x/11.3.0 security fixes on top
# of the 11.2.1 STARTTLS-strip credential-leak fix (GHSA-3588-2mr7-vrcm,
# affects <= 11.2.0 - the fix rides mailsuite's refusal to authenticate
# over plain text): the 11.2.2 parse-DoS family (GHSA-qcc2-4x3v-v4g7,
# -q7gm-8cj9-94hr, -p85v-578x-3wcf, -4272-4r8g-6c5h, -qpcg-29vr-jwm3)
# and the 11.3.0 set (GHSA-9fw6-mwqr-p43m report-cache memory,
# -rwfh-ww9c-jm9m reverse-DNS DoS, -fxr7-7h9q-v949 / -xvp7-7762-gx9g /
# -74xv-rmpx-2pjm PostgreSQL + ES output leaks, -5f56-8ph8-v9q5 IP-DB
# cache in world-writable /tmp, -rg4h-58fm-8pc9 Log Analytics).
#
# 11.2.x RESTRUCTURED the dependency set (upstream issue #883): every
# heavy sink moved from base to EXTRAS, so the nixpkgs expression (11.0.4,
# flat base deps incl. dateparser/requests/urllib3/elasticsearch/kafka/
# azure) does not match the contract. Dependencies below are re-derived
# from 11.3.0's own pyproject.toml (fetched 2026-12-02; identical to the
# 11.2.1 set except the mailsuite floor 2.3.4 -> 2.3.7):
# dnspython[doh]>=2.7.0 expiringdict>=1.1.4 httpx>=0.25 lxml>=4.4.0
# mailsuite>=2.3.7 maxminddb>=2.0.0 publicsuffixlist>=0.10.0
# python-dateutil>=2.8.0 tqdm>=4.31.1 xmltodict>=0.12.0 PyYAML>=6.0.3 -
# notably dateparser is GONE (python-dateutil is imported directly at
# utils.py) and requests is GONE from base (only the maintainer [build]
# extra). This wrapper needs only the base install: IMAP polling + local
# JSON/CSV output - no elastic/opensearch/kafka/s3/gelf/loganalytics/
# msgraph/gmail/postgresql. Floors eval-verified against the 23bf3288 pin
# (2026-12-28; first against c555305 on 2026-12-02): dnspython 2.9.2,
# expiringdict 1.2.2, lxml 6.1.3, mailsuite
# 2.3.7 (the pin's own package, injected by default.nix), maxminddb 3.1.1,
# publicsuffixlist 1.1.2, python-dateutil 2.9.0.post0, tqdm 4.70.0,
# xmltodict 1.0.4, pyyaml 6.0.4; python3 3.14.10 satisfies the 11.3.0
# `requires-python = ">=3.11"`. The [doh] extra supplies the HTTP client
# DNS-over-HTTPS needs - appended below via the pin's own
# optional-dependencies wiring.
#
# NO postPatch: 11.2.1 parked `requires_python` inside [build-system] (not
# a valid build-system property; the pin's hatchling refused the build -
# VM-free build transcript 2026-11-06), which the 11.2.1 copy stripped
# with a `--replace-fail`. 11.3.0 removed the line upstream, so that patch
# would now fail its own replace. The nixpkgs-master grafana-dashboard
# pyproject rewrite is NOT carried either: it only feeds the nixpkgs
# module's grafana provision option, which this wrapper never enables.
{
  lib,
  buildPythonPackage,
  fetchFromGitHub,
  hatchling,
  # dependencies
  dnspython,
  expiringdict,
  httpx,
  lxml,
  mailsuite,
  maxminddb,
  publicsuffixlist,
  python-dateutil,
  pyyaml,
  tqdm,
  xmltodict,
}:
buildPythonPackage (finalAttrs: {
  pname = "parsedmarc";
  version = "11.3.0";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "domainaware";
    repo = "parsedmarc";
    tag = finalAttrs.version;
    hash = "sha256-Tga4c+ZmzMuXlPE110MJmoQV4VD/quRzu+5uW72VPFM=";
  };

  build-system = [hatchling];

  # Upstream's own suite contacts DNS servers at 1.1.1.1/8.8.8.8 by
  # design; behavior verification here is the parsedmarc-e2e VM battery
  # (IMAP ingestion, fixture parsing, output contracts) per the
  # VM-E2E-for-behavior doctrine.
  doCheck = false;

  dependencies =
    [
      dnspython
      expiringdict
      httpx
      lxml
      mailsuite
      maxminddb
      publicsuffixlist
      python-dateutil
      pyyaml
      tqdm
      xmltodict
    ]
    ++ dnspython.optional-dependencies.doh;

  pythonImportsCheck = ["parsedmarc"];

  meta = {
    description = "Python module and CLI utility for parsing DMARC reports";
    homepage = "https://domainaware.github.io/parsedmarc/";
    changelog = "https://github.com/domainaware/parsedmarc/blob/${finalAttrs.src.tag}/CHANGELOG.md";
    license = lib.licenses.asl20;
    mainProgram = "parsedmarc";
  };
})
