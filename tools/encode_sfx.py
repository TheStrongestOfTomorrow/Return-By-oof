#!/usr/bin/env python3
"""Bake the Return by Death recording into a Lua module.

Why this exists
---------------
getcustomasset() needs a real file on disk, and the executor can only produce
one with writefile(). Shipping the mp3 means a download at runtime, which fails
on a bad connection, on a filtered network, or behind an executor that refuses
HttpGet. Baking the audio into the bundle removes every one of those failure
modes: the bytes are already in the script that is already running.

Why OGG Vorbis rather than WAV
------------------------------
Measured on this recording: only 0.22% of the energy sits above 11 kHz and 0.85%
above 8 kHz, so a 44.1 kHz 16-bit WAV would spend ~90% of its bytes on nothing.
Vorbis at 44.1 kHz stereo gets the whole cue into ~24 kB. WAV would be 160 kB+.
Roblox accepts .ogg for SoundId, and getcustomasset does not care that it is a
local file.

Why 44.1 kHz and not lower
--------------------------
The cue is stereo (L/R correlation 0.386 -- it is a real wide mix, not a mono
file with a stereo flag). Downsampling to 22 kHz would halve the size again but
audibly dull a formant-heavy vocal, which is the entire character of this cue.
24 kB is cheap enough that the trade is not worth making.

Usage
-----
    python3 tools/encode_sfx.py            # rewrites src/audio/data/*.lua
    python3 tools/encode_sfx.py --check    # exit 1 if the module is stale

The generated module is committed, so the normal Lua build stays dependency-free.
"""

from __future__ import annotations

import argparse
import base64
import hashlib
import io
import json
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
SOURCE = REPO / "re-zero-return-by-death (1).mp3"
OUT = REPO / "src" / "audio" / "data" / "cue_return_by_death.lua"

# The cue opens with silence. Measured on the file, not guessed: the first
# sample above 0.005 is at 0.849 s. Trim just before it.
TRIM_START = 0.84

# Normalise to this peak. The source peaks at ~0.17, which is far quieter than
# the synthesised cues; baking the gain in means the runtime needs no special
# case and the cue is audible at default volume.
TARGET_PEAK = 0.90

SAMPLE_RATE = 44100
LINE_WIDTH = 80
# Strings per table.concat block: a few hundred args overflows Lua's stack.
BLOCK_SIZE = 64


def load_audio():
    import soundfile as sf

    if not SOURCE.exists():
        sys.exit(f"source audio missing: {SOURCE}")
    data, rate = sf.read(str(SOURCE), always_2d=True)
    return data, rate


def process(data, rate):
    import numpy as np

    trimmed = data[int(TRIM_START * rate):]
    if trimmed.size == 0:
        sys.exit("trim removed everything - is TRIM_START correct?")

    peak = float(np.abs(trimmed).max())
    if peak <= 0:
        sys.exit("source is silent")
    trimmed = trimmed * (TARGET_PEAK / peak)

    # A short fade in/out removes the click a hard cut at a non-zero sample
    # would produce. 3 ms is inaudible but kills the transient.
    fade = max(1, int(0.003 * rate))
    ramp = np.linspace(0.0, 1.0, fade)[:, None]
    trimmed[:fade] *= ramp
    trimmed[-fade:] *= ramp[::-1]

    return trimmed, peak


def encode(data, rate):
    """Encode to OGG Vorbis deterministically.

    libsndfile/ogg writes a random 32-bit stream serial into every page header,
    so two encodes of identical audio differ in 8 bytes per page - the serial,
    and the page CRC that covers it. That makes the generated module, and
    therefore the bundle hash, non-deterministic, and makes
    `encode_sfx.py --check` always report "stale".

    Fix: force the serial to zero and recompute each page's CRC32. Ogg's CRC is
    a standard non-reflected/reflected hybrid with polynomial 0x04C11DB7, zero
    initial value, no final xor, computed with the CRC field itself zeroed.
    """
    import soundfile as sf

    buf = io.BytesIO()
    sf.write(buf, data, rate, format="OGG", subtype="VORBIS")
    return normalise_ogg(buf.getvalue())


def _crc_table() -> list[int]:
    table = []
    for i in range(256):
        r = i << 24
        for _ in range(8):
            r = ((r << 1) ^ 0x04C11DB7) & 0xFFFFFFFF if r & 0x80000000 else (r << 1) & 0xFFFFFFFF
        table.append(r)
    return table


_CRC_TABLE = _crc_table()


def ogg_crc(page: bytes) -> int:
    crc = 0
    table = _CRC_TABLE
    for byte in page:
        crc = ((crc << 8) & 0xFFFFFFFF) ^ table[((crc >> 24) & 0xFF) ^ byte]
    return crc


def normalise_ogg(ogg: bytes) -> bytes:
    """Zero the stream serial and fix every page CRC."""
    out = bytearray(ogg)

    pos = 0
    while pos + 27 <= len(out):
        if out[pos:pos + 4] != b"OggS":
            pos += 1
            continue

        segments = out[pos + 26]
        header_len = 27 + segments
        body_len = sum(out[pos + 27:pos + 27 + segments])
        page_end = pos + header_len + body_len
        if page_end > len(out):
            break

        # The serial only has to be unique per multiplexed stream; this file
        # holds exactly one.
        out[pos + 14:pos + 18] = b"\x00\x00\x00\x00"

        # CRC covers the whole page with the CRC field zeroed.
        out[pos + 22:pos + 26] = b"\x00\x00\x00\x00"
        crc = ogg_crc(bytes(out[pos:page_end]))
        out[pos + 22:pos + 26] = crc.to_bytes(4, "little")

        pos = page_end

    return bytes(out)


def chunk(b64: str, width: int = LINE_WIDTH) -> list[str]:
    return [b64[i:i + width] for i in range(0, len(b64), width)]


def build_module(ogg: bytes, rate: int, seconds: float, source_peak: float) -> str:
    b64 = base64.b64encode(ogg).decode("ascii")
    digest = hashlib.sha256(ogg).hexdigest()
    lines = chunk(b64)

    # Lua cannot take hundreds of arguments in one table.concat - it overflows
    # the register stack. Fold the payload in blocks, then join the blocks.
    blocks = []
    for start in range(0, len(lines), BLOCK_SIZE):
        group = lines[start:start + BLOCK_SIZE]
        inner = "\n".join(f'\t\t"{line}",' for line in group)
        blocks.append(f"\ttable.concat({{\n{inner}\n\t}}),")

    body = "\n".join(blocks)

    return f'''--!optimize 2
-- src/audio/data/cue_return_by_death.lua
-- GENERATED FILE - do not edit by hand.
-- Regenerate with: python3 tools/encode_sfx.py
--
-- The Return by Death cue, baked into the bundle as OGG Vorbis so it cannot
-- fail. getcustomasset() needs a path on disk; this module is written out with
-- base64decode + writefile on first run, then served normally.
--
-- Source   : re-zero-return-by-death (1).mp3
-- Rate     : {rate} Hz
-- Length   : {seconds:.3f} s (lead silence trimmed at {TRIM_START}s)
-- Peak     : source {source_peak:.3f} -> normalised to {TARGET_PEAK:.2f}
-- Payload  : {len(ogg)} bytes, {len(b64)} base64
-- sha256   : {digest}
return {{
\tformat = "ogg",
\tsampleRate = {rate},
\tduration = {seconds:.3f},
\tbytes = {len(ogg)},
\tsha256 = "{digest}",
\t-- The audio, as base64. Concatenated so the line breaks stay readable.
\tdata = table.concat({{
{body}
\t}}, ""),
}}
'''


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true",
                        help="verify the committed module matches the source")
    args = parser.parse_args()

    data, rate = load_audio()
    processed, source_peak = process(data, rate)
    ogg = encode(processed, rate)
    seconds = processed.shape[0] / rate
    module = build_module(ogg, rate, seconds, source_peak)

    if args.check:
        if not OUT.exists():
            print(f"STALE: {OUT.relative_to(REPO)} does not exist", file=sys.stderr)
            return 1
        if OUT.read_text() != module:
            print(f"STALE: {OUT.relative_to(REPO)} is out of date", file=sys.stderr)
            return 1
        print(f"up to date: {OUT.relative_to(REPO)}")
        return 0

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(module)

    print(json.dumps({
        "module": str(OUT.relative_to(REPO)),
        "source_bytes": SOURCE.stat().st_size,
        "ogg_bytes": len(ogg),
        "base64_bytes": len(base64.b64encode(ogg)),
        "seconds": round(seconds, 3),
        "rate": rate,
    }, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
