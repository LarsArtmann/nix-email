#!/usr/bin/env python3
"""One Stalwart queue id, three spellings.

The SMTP reply prints it in hex ("Message queued with id 4d165d792802400"),
the webhook carries it as the JSON integer `data.queueId` (347170622834484224),
and the queue entry's registry `id` is its base32 numeral in the Stalwart
alphabet ("julf71jiajaa"; encodify 1.0.3, src/base32/alphabet.rs, and the
Id type in crates/types/src/id.rs).

Usage: queue-id-spellings.py <hex-id | decimal-id | base32-id> [...]
       queue-id-spellings.py --selftest
"""
import sys

ALPHABET = "abcdefghijklmnopqrstuvwxyz792013"


def to_base32(value):
    if value == 0:
        return ALPHABET[0]
    digits = []
    while value:
        value, rem = divmod(value, 32)
        digits.append(ALPHABET[rem])
    return "".join(reversed(digits))


def from_base32(text):
    if not text or len(text) > 13:
        raise ValueError("a base32 queue id has 1 to 13 symbols")
    value = 0
    for char in text:
        value = value * 32 + ALPHABET.index(char)
    return value


def parse(text):
    if all(c in "0123456789" for c in text) and len(text) > 16:
        return int(text)
    if len(text) <= 16 and all(c in "0123456789abcdef" for c in text) and any(c in "abcdef" for c in text):
        return int(text, 16)
    if all(c in ALPHABET for c in text) and len(text) <= 13:
        return from_base32(text)
    if all(c in "0123456789" for c in text):
        return int(text)
    raise ValueError(f"not a queue id spelling: {text!r}")


def spellings(value):
    return {"smtp_reply_hex": format(value, "x"),
            "webhook_decimal": str(value),
            "registry_base32": to_base32(value)}


def selftest():
    cases = [("4d165d792802400", "julf71jiajaa"), ("4d1640530601200", "juleauygaeqa"),
             ("4d1649e6ea01600", "juletzxkafqa"), ("4d164a771a02000", "juleu0y7aiaa")]
    for hex_id, base32_id in cases:
        value = int(hex_id, 16)
        assert to_base32(value) == base32_id, (hex_id, to_base32(value))
        assert from_base32(base32_id) == value, base32_id
    assert spellings(20080258862541)["registry_base32"] == "singleton"
    print(f"selftest ok: {len(cases)} transcript pairs")


if __name__ == "__main__":
    args = sys.argv[1:]
    if args[:1] == ["--selftest"]:
        selftest()
    else:
        for arg in args:
            print(arg, "->", " ".join(f"{k}={v}" for k, v in spellings(parse(arg)).items()))
