#!/usr/bin/env python3
"""Send one shell command to the demo VM FIFO console and capture its output.

Usage: guest_run.py <console-log> <fifo> <timeout> <command>
Prints the output between unique markers (ANSI stripped, CR removed) and exits
with the remote command's exit status (or 124 on timeout).
"""
import os
import re
import secrets
import sys
import time

ANSI = re.compile(r"\x1b\[[0-9;?]*[ -/]*[@-~]|\x1b\][^\x07]*\x07|\r")


def read_new(path, offset):
    with open(path, "rb") as f:
        f.seek(offset)
        data = f.read()
        return data, f.tell()


def main():
    log_path, fifo_path, timeout_s, command = sys.argv[1:5]
    timeout = float(timeout_s)
    tok = secrets.token_hex(4)
    begin = f"__PHASE0_BEGIN_{tok}__"
    end = f"__PHASE0_END_{tok}__"
    # Marker printed before and after; payload between the marker lines.
    line = f"printf '\\n%s\\n' {begin}; ( {command} ); __rc=$?; printf '\\n%s:%s\\n' {end} $__rc\n"
    # Note: use a subshell so cd etc does not leak; capture stderr as well.
    line = (
        f"echo {begin}; ( {command} ) 2>&1; "
        f"echo {end}:$?\n"
    )
    size = os.path.getsize(log_path) if os.path.exists(log_path) else 0
    with open(fifo_path, "w") as fifo:
        fifo.write(line)
        fifo.flush()
    deadline = time.time() + timeout
    buf = ""
    offset = size
    begin_seen = False
    collected = []
    while time.time() < deadline:
        data, offset = read_new(log_path, offset)
        if data:
            buf += data.decode("utf-8", "replace")
            clean = ANSI.sub("", buf)
            lines = clean.split("\n")
            buf = lines[-1]
            for ln in lines[:-1]:
                s = ln.strip()
                if not begin_seen:
                    if s == begin:
                        begin_seen = True
                        collected = []
                    continue
                if s.startswith(end + ":"):
                    rc_text = s[len(end) + 1 :].strip()
                    try:
                        rc = int(rc_text)
                    except ValueError:
                        rc = 255
                    sys.stdout.write("\n".join(collected) + ("\n" if collected else ""))
                    return rc
                collected.append(ln)
        else:
            time.sleep(0.1)
    sys.stderr.write(f"guest_run timeout after {timeout}s for command: {command}\n")
    return 124


if __name__ == "__main__":
    sys.exit(main())
