#!/usr/bin/env python3
"""D-174o (owner: "hits are only ~5 dB louder than the fire/power-up/music bed; target 12-15 dB"): measure a
recorded fight clip's mix.

    python3 tools/audio/mix_check.py <clip.avi|wav> <contact_frame> [<contact_frame> ...] [--fps 60]
        [--before A:B]   frames of plain fight (music + crowd) before the ultimate, for the music-duck check

Prints, per contact: the hit's short-term level (loudest 50 ms window within 60 ms after contact) and the bed
around it (median 50 ms level in the gaps 120-260 ms before and after the contact, i.e. no hit or whoosh), and
the difference. With --before, also the bed level of that plain stretch and how far the ultimate's bed sits
below or above it. Levels are dBFS (RMS).
"""
import argparse
import subprocess
import tempfile

import numpy as np


def load(path):
    with tempfile.NamedTemporaryFile(suffix=".raw") as t:
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", path, "-vn", "-ac", "1", "-ar", "48000", "-f", "s16le",
                        t.name], check=True)
        return np.frombuffer(open(t.name, "rb").read(), dtype=np.int16).astype(float) / 32768.0


def db(x):
    return 20.0 * np.log10(max(1e-9, float(np.sqrt(np.mean(x * x)))))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("clip")
    ap.add_argument("contacts", nargs="+", type=int)
    ap.add_argument("--fps", type=float, default=60.0)
    ap.add_argument("--before")
    a = ap.parse_args()
    sr = 48000
    s = load(a.clip)
    win = int(0.05 * sr)

    def level(t0, t1):
        i0, i1 = max(0, int(t0 * sr)), min(len(s), int(t1 * sr))
        return [db(s[i:i + win]) for i in range(i0, max(i0 + 1, i1 - win), win // 2)]

    diffs = []
    beds = []
    for c in a.contacts:
        t = c / a.fps
        hit = max(level(t, t + 0.11))
        bed = float(np.median(level(t - 0.26, t - 0.12) + level(t + 0.12, t + 0.26)))
        beds.append(bed)
        diffs.append(hit - bed)
        print(f"contact f{c} ({t:.2f}s): hit {hit:6.1f} dB, bed {bed:6.1f} dB -> hit {hit - bed:+5.1f} dB above the bed")
    print(f"mean: hits {np.mean(diffs):.1f} dB above the bed (min {min(diffs):.1f})")
    if a.before:
        f0, f1 = (int(v) for v in a.before.split(":"))
        plain = float(np.median(level(f0 / a.fps, f1 / a.fps)))
        print(f"plain fight bed (f{f0}-f{f1}): {plain:.1f} dB; ultimate bed {np.median(beds):.1f} dB "
              f"({np.median(beds) - plain:+.1f} dB)")


if __name__ == "__main__":
    main()
