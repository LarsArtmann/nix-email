#!/usr/bin/env python3
"""Host-side proof of the parsedmarc IP-db cache trap (DynamicUser).

Reproduces on the HOST the systemd semantics behind the
XDG_CACHE_HOME pin in modules/dmarc-monitor.nix: a DynamicUser unit
gets NO HOME and NO XDG_CACHE_HOME and its synthesized passwd home is
"/", so parsedmarc's _ip_db_cache_dir() candidate is
/.cache/parsedmarc, unwritable under ProtectSystem=strict; the chosen
dir then falls back to a per-run temp dir and the IP database is
re-downloaded on every start. Two sudo systemd-run transient units:

  1. control (no XDG_CACHE_HOME): the trap - candidate is
     /.cache/parsedmarc, the chosen dir is the temp fallback.
  2. pin (-E XDG_CACHE_HOME=/var/cache/parsedmarc): candidate and
     chosen both /var/cache/parsedmarc/parsedmarc, writable via
     CacheDirectory=parsedmarc.

The parser closure is this flake's vendored package
(packages.x86_64-linux.parsedmarc, the wrapper default since
2026-11-06), located with the same nix-store closure walk as
scripts/host-parse-fixture.py. Verified 2026-12-03, transcript
/tmp/ipdb-proof.log (CHANGELOG Unreleased/Added).
"""

import os
import subprocess
import sys
from pathlib import Path

EXPECTED_XDG = "/var/cache/parsedmarc"
EXPECTED_CACHE_DIR = EXPECTED_XDG + "/parsedmarc"
TRAP_CANDIDATE = "/.cache/parsedmarc"

PROBE = """
import os
from parsedmarc.utils import _ip_db_cache_dir, _ip_db_cache_dir_candidate
candidate = _ip_db_cache_dir_candidate()
chosen = _ip_db_cache_dir()
print("IPDB_CANDIDATE=" + candidate)
print("IPDB_CHOSEN=" + chosen)
print("IPDB_WRITABLE=" + str(os.access(chosen, os.W_OK)))
"""


def sh(*cmd: str) -> str:
    result = subprocess.run(cmd, capture_output=True, text=True, check=False)
    if result.returncode != 0:
        raise SystemExit(
            f"command failed ({result.returncode}): {' '.join(cmd)}\n"
            f"{result.stderr.strip()}"
        )
    return result.stdout.strip()


def find_parser_env() -> tuple[Path, list[Path]]:
    """Return (python binary, site-packages dirs) from the package.

    The parsedmarc package's own site-packages lacks its dependencies
    (mailparser, mailsuite, dnspython, httpx, maxminddb, expiringdict);
    they live in sibling python env site-packages. Every closure ref
    with a python3.X/site-packages goes on PYTHONPATH.
    """
    drv = sh(
        "nix",
        "eval",
        "--raw",
        ".#packages.x86_64-linux.parsedmarc.drvPath",
    )
    refs = sh("nix-store", "-qR", "--include-outputs", drv).splitlines()
    site_packages: list[Path] = []
    for ref in refs:
        candidate = Path(ref) / "lib"
        if candidate.is_dir():
            for pydir in sorted(candidate.glob("python3.*")):
                sp = pydir / "site-packages"
                if sp.is_dir() and any(sp.iterdir()):
                    site_packages.append(sp)
    if not any((sp / "parsedmarc").is_dir() for sp in site_packages):
        raise SystemExit(
            "parsedmarc site-packages not found in closure of the "
            "packages.x86_64-linux.parsedmarc drv\n(build it first: "
            "nix build .#packages.x86_64-linux.parsedmarc)"
        )
    minor = next(sp.parent.name for sp in site_packages if (sp / "parsedmarc").is_dir())
    site_packages = [sp for sp in site_packages if sp.parent.name == minor]
    python_bin = None
    for ref in refs:
        exact = Path(ref) / "bin" / minor
        if exact.is_file() and exact.stat().st_mode & 0o111:
            python_bin = exact
            break
    if not python_bin:
        raise SystemExit(f"python {minor} interpreter not found in closure")
    return python_bin, site_packages


def run_unit(
    python: Path,
    site_packages: list[Path],
    label: str,
    xdg_pin: str | None,
) -> dict[str, str]:
    """Run PROBE in a DynamicUser transient unit; return its key=val lines."""
    cmd = [
        "systemd-run",
        "--quiet",
        "--pipe",
        "--wait",
        "--collect",
        "-p",
        "DynamicUser=yes",
        "-p",
        "StateDirectory=parsedmarc-ipdbproof",
        "-p",
        "CacheDirectory=parsedmarc",
        "-p",
        "ProtectHome=yes",
        "-p",
        "ProtectSystem=strict",
        "-p",
        "PrivateTmp=yes",
        "-p",
        "Environment=PYTHONPATH=" + ":".join(str(sp) for sp in site_packages),
    ]
    if xdg_pin is not None:
        cmd += ["-p", f"Environment=XDG_CACHE_HOME={xdg_pin}"]
    cmd += [str(python), "-c", PROBE]
    print(f"=== {label} ===")
    # Redact the PYTHONPATH property (hundreds of store paths); the
    # remaining properties are the reproduction recipe itself.
    props = [v for v in cmd[5:] if not v.startswith("Environment=")]
    print("unit cmd: systemd-run ... " + " ".join(props), file=sys.stderr)
    print(
        "unit env: PYTHONPATH=(%d site-packages dirs), "
        "XDG_CACHE_HOME=%s"
        % (
            len(site_packages),
            xdg_pin if xdg_pin is not None else "<unset>",
        ),
        file=sys.stderr,
    )
    result = subprocess.run(cmd, capture_output=True, text=True, check=False)
    print(result.stdout, end="")
    if result.stderr:
        print(result.stderr, file=sys.stderr)
    if result.returncode != 0:
        raise SystemExit(f"{label}: transient unit failed ({result.returncode})")
    out = {}
    for line in result.stdout.splitlines():
        if "=" in line:
            key, _, value = line.partition("=")
            out[key] = value
    for key in ("IPDB_CANDIDATE", "IPDB_CHOSEN", "IPDB_WRITABLE"):
        if key not in out:
            raise SystemExit(f"{label}: probe printed no {key} line")
    return out


def main() -> None:
    if os.geteuid() != 0:
        raise SystemExit("run me as root (sudo): the units need DynamicUser")
    python, site_packages = find_parser_env()
    print(f"pinned env: python={python}", file=sys.stderr)
    print(f"site-packages dirs: {len(site_packages)}", file=sys.stderr)

    trap = run_unit(python, site_packages, "control (no pin)", None)
    assert trap["IPDB_CANDIDATE"] == TRAP_CANDIDATE, (
        f"control: candidate {trap['IPDB_CANDIDATE']!r} is not the "
        f"DynamicUser trap {TRAP_CANDIDATE!r}"
    )
    assert trap["IPDB_CHOSEN"] != trap["IPDB_CANDIDATE"], (
        "control: chosen dir equals the candidate - no fallback, the "
        "trap did not reproduce"
    )
    print(
        "PASS control: DynamicUser trap reproduced - candidate "
        f"{trap['IPDB_CANDIDATE']}, chosen temp fallback "
        f"{trap['IPDB_CHOSEN']}"
    )

    pin = run_unit(python, site_packages, "pin (XDG_CACHE_HOME)", EXPECTED_XDG)
    assert pin["IPDB_CANDIDATE"] == EXPECTED_CACHE_DIR, (
        f"pin: candidate {pin['IPDB_CANDIDATE']!r} != {EXPECTED_CACHE_DIR!r}"
    )
    assert pin["IPDB_CHOSEN"] == EXPECTED_CACHE_DIR, (
        f"pin: chosen {pin['IPDB_CHOSEN']!r} != {EXPECTED_CACHE_DIR!r} - "
        "the cache dir did not resolve to the CacheDirectory path"
    )
    assert pin["IPDB_WRITABLE"] == "True", (
        f"pin: {EXPECTED_CACHE_DIR} is not writable by the dynamic user"
    )
    print(
        "PASS pin: cache dir resolves to "
        + EXPECTED_CACHE_DIR
        + " and is writable under DynamicUser + CacheDirectory"
    )


if __name__ == "__main__":
    main()
