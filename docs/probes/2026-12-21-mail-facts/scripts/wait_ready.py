#!/usr/bin/env python3
"""Wait until the demo VM's forwarded ports answer. Usage: wait_ready.py [seconds]"""
import socket
import sys
import time
import urllib.request

budget = int(sys.argv[1]) if len(sys.argv) > 1 else 360
t0 = time.time()


def tcp(port):
    try:
        with socket.create_connection(("127.0.0.1", port), timeout=3) as s:
            s.settimeout(3)
            return s.recv(200).decode("latin1").strip().split("\n")[0][:60]
    except Exception as e:  # noqa: BLE001
        return f"no ({type(e).__name__})"


def http():
    try:
        r = urllib.request.urlopen("http://127.0.0.1:18080/", timeout=4)
        return f"HTTP {r.status}"
    except urllib.error.HTTPError as e:
        return f"HTTP {e.code}"
    except Exception as e:  # noqa: BLE001
        return f"no ({type(e).__name__})"


while True:
    s25, s587, s993, h = tcp(2525), tcp(2587), tcp(2593), http()
    ok = s25.startswith("220") and s587.startswith("220") and s993.startswith("* OK") and h.startswith("HTTP")
    print(f"[{int(time.time()-t0):4d}s] 25={s25!r} 587={s587!r} 993={s993!r} 8080={h}", flush=True)
    if ok:
        print("READY")
        sys.exit(0)
    if time.time() - t0 > budget:
        print("NOT READY within budget")
        sys.exit(1)
    time.sleep(15)
