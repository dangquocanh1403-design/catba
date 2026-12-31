#!/usr/bin/env python3
"""Tiếng xe đạp vào sounds/: chuông, líp kêu khi thôi đạp. Tổng hợp, không phải bản ghi âm.

Chạy: python3 tools/make-cycle-sounds.py --out=.   (cần numpy, scipy, soundfile)"""
import os
import sys

import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfiltfilt

args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
OUT = os.path.join(args.get("out", "."), "sounds")
R = 44100
rng = np.random.default_rng(97)


def band(x, lo, hi):
    return sosfiltfilt(butter(2, [lo, hi], "band", fs=R, output="sos"), x)


def level(x, db):
    x = x * (10 ** (db / 20) / float(np.sqrt((x ** 2).mean())))
    return 0.89 * np.tanh(x / 0.89)


def save(name, x):
    x = np.asarray(x, dtype=np.float32)
    path = f"{OUT}/{name}.ogg"
    with sf.SoundFile(path, "w", R, 1, format="OGG", subtype="VORBIS", compression_level=0.6) as f:
        for i in range(0, len(x), 65536):
            f.write(x[i:i + 65536])
    print(f"{name:14s} {len(x) / R:5.2f} s  {20 * np.log10(np.sqrt((x ** 2).mean())):6.1f} dB  đỉnh {np.abs(x).max():.2f}")


def ring(parts, length):
    """Tiếng kim loại, nhựa gõ: [tần số, độ to, thời gian tắt, lúc bắt đầu]."""
    t = np.arange(int(length * R)) / R
    x = np.zeros_like(t)
    for f, a, decay, at in parts:
        k = np.clip(t - at, 0, None)
        x += np.where(t >= at, a * np.sin(2 * np.pi * f * k) * np.exp(-k / decay), 0)
    return x


def thud(length, at, decay, lo, hi, gain):
    t = np.arange(int(length * R)) / R
    n = band(rng.standard_normal(len(t)), lo, hi)
    return gain * n / np.abs(n).max() * np.where(t >= at, np.exp(-np.clip(t - at, 0, None) / decay), 0)


def fade(x):
    n = int(0.03 * R)
    x[-n:] *= np.linspace(1, 0, n)
    return x


# chuông tay gạt: hai tiếng "ring ring", mỗi tiếng là mấy cú búa nhỏ gõ liên tiếp vào chén chuông
hits = []
for start in (0.0, 0.26):
    for i in range(6):
        at, a = start + i * .021, .5 * (1 - .09 * i)
        hits += [[2630, a, .24, at], [2652, a * .7, .24, at], [5480, a * .45, .11, at], [8120, a * .22, .06, at]]
save("chuong_xe_dap", level(fade(ring(hits, .95) + sum(thud(.95, s + i * .021, .004, 3000, 9000, .25) for s in (0, .26) for i in range(6))), -20))

# líp: 26 tiếng tách mỗi giây ở pitch 1, lặp không ngắt (tiếng cuối tắt trước mép)
n = 26
clicks = np.zeros(R)
for i in range(n):
    at = int(i * R / n)
    m = int(.022 * R)
    t = np.arange(m) / R
    f = 3300 * (1 + .05 * rng.standard_normal())
    c = (np.sin(2 * np.pi * f * t) * .6 + np.sin(2 * np.pi * f * 1.73 * t) * .35 + rng.standard_normal(m) * .35) * np.exp(-t / .0032)
    clicks[at:at + m] += c[:len(clicks) - at] * (.85 + .15 * rng.random())
save("lip_xe_dap", level(clicks, -27))
