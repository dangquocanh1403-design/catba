#!/usr/bin/env python3
"""Dựng tiếng đổ xăng vào sounds/: máy bơm chạy, nhấc và treo vòi, cắm vòi, cò tự ngắt. Tất cả là tiếng tổng hợp, không phải bản ghi âm.

Chạy: python3 tools/make-pump-sounds.py --out=.   (cần numpy, scipy, soundfile)"""
import os
import sys

import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfiltfilt

args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
OUT = os.path.join(args.get("out", "."), "sounds")
R = 44100
rng = np.random.default_rng(89)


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


# máy bơm: mô tơ 50 Hz, cánh bơm, dòng xăng chảy trong ống; số chu kỳ chẵn trong 4 giây nên lặp không ngắt
n = 4 * R
t = np.arange(n) / R
motor = sum(a * np.sin(2 * np.pi * f * t + p) for f, a, p in [(49.0, .5, 0), (98.0, 1.0, .7), (147.0, .35, 2), (196.0, .45, 1.1), (294.0, .22, .3), (588.0, .08, 2.2)])
motor *= 1 + 0.10 * np.sin(2 * np.pi * 12.25 * t)
wide = np.tile(rng.standard_normal(n), 3)
rush = band(wide, 500, 3800)[n:2 * n]
gurgle = band(wide, 180, 700)[n:2 * n] * (1 + 0.5 * np.sin(2 * np.pi * 3.0 * t + 1.5 * np.sin(2 * np.pi * 0.75 * t)))
save("may_bom_xang", level(motor / motor.std() * 0.55 + rush / rush.std() * 0.38 + gurgle / gurgle.std() * 0.45, -20))

save("voi_nhac", level(fade(ring([[1830, .5, .035, 0], [2740, .3, .025, 0], [960, .5, .05, .07], [2210, .25, .04, .07]], .34) + thud(.34, 0, .02, 600, 5000, .6) + thud(.34, .07, .035, 200, 2500, .9)), -21))
save("voi_cam", level(fade(ring([[1420, .4, .03, .02], [3150, .2, .05, .02], [720, .4, .05, .11]], .32) + thud(.32, 0, .05, 1500, 6000, .35) + thud(.32, .11, .03, 180, 1800, .9)), -21))
save("voi_ngat", level(fade(ring([[2350, .6, .018, 0], [1180, .7, .03, .004], [480, .5, .05, .008]], .24) + thud(.24, 0, .012, 900, 7000, 1.0)), -18))
