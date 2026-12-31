#!/usr/bin/env python3
"""Dựng tiếng đội mũ bảo hiểm, thắt dây an toàn, chuông nhắc vào sounds/ (nguồn: sounds/NGUON.md).

Chạy: python3 tools/make-safety-sounds.py --esc=THƯ_MỤC_ESC50_audio --out=.
Tiếng khóa lấy từ bản ghi CC0 (tiếng bấm chuột 2-146877-A, gõ gỗ 1-81001-A); tiếng rút dây lọc từ tiếng gió 3-117504-A; chuông nhắc là tổng hợp. Cần numpy, scipy, soundfile."""
import glob, os, sys
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfiltfilt

args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
ESC, OUT = args["esc"], os.path.join(args.get("out", "."), "sounds")
R = 44100


def esc(clip):
    x, r = sf.read(glob.glob(f"{ESC}/{clip}-*.wav")[0])
    assert r == R
    return x if x.ndim == 1 else x.mean(1)


def band(x, lo, hi):
    return sosfiltfilt(butter(2, [lo, hi], "band", fs=R, output="sos"), x)


def slower(x, k):
    return np.interp(np.arange(0, len(x) - 1, k), np.arange(len(x)), x)


def peak(x, before, long):
    i = int(np.abs(x).argmax())
    x = x[max(i - int(before * R), 0): i + int(long * R)]
    return x / np.abs(x).max()


def save(name, x, db, tail=0.03):
    n = int(tail * R)
    x = np.asarray(x, dtype=np.float32).copy()
    x[:64] *= np.linspace(0, 1, 64)
    x[-n:] *= np.linspace(1, 0, n) ** 1.5
    x *= 10 ** (db / 20) / np.sqrt((x ** 2).mean())
    x = 0.89 * np.tanh(x / 0.89)
    with sf.SoundFile(f"{OUT}/{name}.ogg", "w", R, 1, format="OGG", subtype="VORBIS", compression_level=0.6) as f:
        f.write(x)
    print(f"{name:12s} {len(x) / R:5.2f} s  đỉnh {np.abs(x).max():.2f}")


def mix(seconds, *parts):
    out = np.zeros(int(seconds * R))
    for x, when, gain in parts:
        i = int(when * R)
        x = x[: len(out) - i]
        out[i: i + len(x)] += x * gain
    return out


tick = peak(esc("2-146877-A"), 0.008, 0.09)
knock = peak(esc("1-81001-A"), 0.004, 0.10)
wind = esc("3-117504-A")
wind = wind / np.sqrt((wind ** 2).mean()) * 0.3

# khóa dây an toàn: chốt trượt vào, lò xo bật "tách"
save("day_cai", mix(0.24, (slower(tick, 0.8), 0.0, 0.45), (slower(tick, 0.62), 0.055, 1.0), (band(knock, 180, 2600), 0.057, 0.55)), -20)
# khóa quai mũ: nhựa, nhỏ và cao hơn
save("mu_cai", mix(0.18, (slower(tick, 1.25), 0.0, 0.5), (slower(tick, 1.05), 0.045, 1.0)), -23)
# mũ úp xuống đầu: tiếng xốp, vải trầm
t = np.arange(int(0.28 * R)) / R
save("mu_doi", band(wind[R: R + len(t)], 250, 2400) * np.exp(-((t - 0.10) / 0.06) ** 2) + mix(0.28, (band(knock, 70, 500), 0.13, 0.25)), -25)
# rút dây khỏi cuộn: tiếng vải sượt nhanh dần rồi dừng, lẫn tiếng lẫy quay
t = np.arange(int(0.72 * R)) / R
speed = np.sin(np.pi * np.clip(t / 0.72, 0, 1)) ** 0.7
turns = np.cumsum(20 + 55 * speed) / R
save("day_keo", band(wind[2 * R: 2 * R + len(t)], 900, 6500) * speed * (0.75 + 0.25 * np.sin(2 * np.pi * turns)), -26, 0.08)
# chuông nhắc hai nốt như trong xe con
t = np.arange(int(0.75 * R)) / R
ding = lambda f, half: sum(a * np.sin(2 * np.pi * f * k * t) * 0.5 ** (t / (half / k)) for k, a in [(1, 1.0), (2, 0.28), (3, 0.10)])
save("chuong_day", mix(0.95, (ding(988, 0.13), 0.0, 1.0), (ding(784, 0.17), 0.26, 1.0)), -21, 0.1)
