#!/usr/bin/env python3
"""Verify X-Signature (HMAC-SHA256/base64) of every captured webhook body.

Reads <capture-dir>/index.jsonl and the companion *.body files (exact bytes
received on the wire) and reports per capture:
  - event count and event types
  - observed X-Signature vs computed base64(HMAC-SHA256(key, raw body))
  - id shapes and data key sets per event type

Exit 0 only if every capture carried X-Signature and every signature matches.
"""
import argparse
import base64
import hashlib
import hmac
import json
import os
import sys


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--capture-dir", required=True)
    ap.add_argument("--key", required=True)
    args = ap.parse_args()
    key = args.key.encode()
    index_path = os.path.join(args.capture_dir, "index.jsonl")
    entries = []
    with open(index_path) as f:
        for line in f:
            if line.strip():
                entries.append(json.loads(line))
    all_ok = True
    print(f"key (UTF-8 bytes, len={len(key)}): {args.key}")
    print(f"captures: {len(entries)}")
    for entry in entries:
        seq = entry["seq"]
        body_path = os.path.join(args.capture_dir, entry["body_file"])
        with open(body_path, "rb") as f:
            body = f.read()
        sig_obs = entry.get("signature") or ""
        expected = base64.b64encode(hmac.new(key, body, hashlib.sha256).digest()).decode()
        match = hmac.compare_digest(sig_obs, expected)
        all_ok = all_ok and bool(sig_obs) and match
        print(f"\n=== capture {seq:04d} file={entry['file']} body_len={len(body)} ===")
        print(f"X-Signature observed : {sig_obs}")
        print(f"X-Signature computed : {expected}")
        print(f"signature match      : {match}")
        try:
            doc = json.loads(body.decode())
        except Exception as exc:  # noqa: BLE001
            print(f"body not JSON: {exc!r}")
            all_ok = False
            continue
        events = doc.get("events", [])
        print(f"events: {len(events)}")
        for ev in events:
            eid = ev.get("id", "")
            etype = ev.get("type", "")
            data = ev.get("data", {})
            print(
                f"  id={eid} len={len(eid)} createdAt={ev.get('createdAt')} "
                f"type={etype} keys={sorted(data.keys())}"
            )
    print("\nRESULT:", "ALL SIGNATURES VERIFIED" if all_ok else "MISMATCH OR MISSING SIGNATURE")
    return 0 if all_ok else 1


if __name__ == "__main__":
    sys.exit(main())
