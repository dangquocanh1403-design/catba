#!/usr/bin/env python3
"""Dựng tiếng xe vào sounds/: máy ô tô, máy xe máy, mô tơ xe điện, bánh lăn, còi, cửa, đề máy, va chạm.

Chạy: python3 tools/make-vehicle-sounds.py --esc=THƯ_MỤC_ESC50_audio --out=.
Bản ghi âm thật giấy phép CC0 (nguồn từng tệp: sounds/NGUON.md); riêng mô tơ điện là tiếng tự tổng hợp. Cần numpy, scipy, soundfile."""
import sys, glob, os
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfiltfilt

args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
ESC, OUT = args["esc"], os.path.join(args.get("out", "."), "sounds")
R = 44100
rng = np.random.default_rng(7)


def esc(clip, a=0.0, b=5.0):
    x, r = sf.read(glob.glob(f"{ESC}/{clip}-*.wav")[0])
    assert r == R
    x = x if x.ndim == 1 else x.mean(1)
    return x[int(a * R): int(b * R)]


def band(x, lo=None, hi=None):
    if lo:
        x = sosfiltfilt(butter(2, lo, "high", fs=R, output="sos"), x)
    if hi:
        x = sosfiltfilt(butter(2, hi, "low", fs=R, output="sos"), x)
    return x


def level(x, db, top=0.89):
    x = x * (10 ** (db / 20) / max(float(np.sqrt((x ** 2).mean())), 1e-6))
    return top * np.tanh(x / top)


def loop(x, fade=0.5):
    """Nối chéo đoạn cuối về đoạn đầu để lặp không nghe tiếng ngắt."""
    n = int(fade * R)
    t = np.linspace(0, np.pi / 2, n)
    out = x.copy()
    out[:n] = out[:n] * np.sin(t) + out[-n:] * np.cos(t)
    return out[:-n]


def shot(x, tail=0.03, head=64):
    n = int(tail * R)
    x = x.copy()
    x[:head] *= np.linspace(0, 1, head)
    x[-n:] *= np.linspace(1, 0, n) ** 1.5
    return x


def pitch(x, k):
    """Phát nhanh k lần (k có thể là mảng thay đổi theo thời gian)."""
    k = np.broadcast_to(k, (int(len(x) / np.mean(k)),)) if np.ndim(k) == 0 else k
    at = np.cumsum(k)
    return np.interp(at[at < len(x) - 1], np.arange(len(x)), x)


def save(name, x, q=0.4):
    x = np.asarray(x, dtype=np.float32)
    assert np.isfinite(x).all() and np.abs(x).max() <= 0.99, name
    path = f"{OUT}/{name}.ogg"
    with sf.SoundFile(path, "w", R, 1, format="OGG", subtype="VORBIS", compression_level=1 - q) as f:
        for i in range(0, len(x), 65536):
            f.write(x[i:i + 65536])
    print(f"{name:14s} {len(x) / R:6.2f} s  {20 * np.log10(np.sqrt((x ** 2).mean()) + 1e-9):6.1f} dB  {os.path.getsize(path) // 1024} KB")


car = band(esc("4-186935-A", 0.05, 3.3), 38, 5200)
save("may_oto", level(loop(car), -19))
bike = band(esc("3-119455-A"), 45, 7000)
save("may_xe_may", level(loop(bike), -19))
# mô tơ điện: tiếng rít nhẹ của mô tơ và hộp số, không có nhịp nổ
n = 4 * R
t = np.arange(n) / R
hum = sum(a * np.sin(2 * np.pi * f * t + p) for f, a, p in [(110, .5, 0), (220, .8, 1), (440, .55, 2), (660, .28, .5), (1320, .16, 1.4), (1980, .07, .2)])
hum *= 1 + 0.06 * np.sin(2 * np.pi * 6 * t)
hiss = band(rng.standard_normal(n), 700, 2600)
save("may_xe_dien", level(loop(hum + 0.35 * hiss), -23))
roll = band(esc("3-117504-A"), 90, 1500)
roll /= np.maximum(sosfiltfilt(butter(1, 1.5, "low", fs=R, output="sos"), np.abs(roll)), np.abs(roll).mean() * 0.3)  # san đều, bỏ nhịp gió giật
save("lan_banh", level(loop(roll, 0.8), -22))

horn = band(esc("2-125520-A", 1.0, 3.4), 250)
loud = np.nonzero(np.abs(horn) > np.abs(horn).max() * 0.3)[0][0]
save("coi_oto", level(shot(horn[loud: loud + int(0.55 * R)], 0.06, 300), -17))
beep = band(esc("1-17124-A", 0.06, 0.42), 300)
save("coi_xe_may", level(shot(beep, 0.08, 200), -18))

knock = esc("1-81001-A")
hits = np.nonzero(np.abs(knock) > np.abs(knock).max() * 0.6)[0][0]
hit = knock[max(hits - 300, 0): hits + int(0.19 * R)]
save("cua_xe_dong", level(shot(band(pitch(hit, 0.72), 45, 1500), 0.16), -19))
tick = esc("2-146877-A")
i = np.abs(tick).argmax()
tick = tick[max(i - 400, 0): i + int(0.12 * R)]
latch = np.zeros(int(0.30 * R))
latch[: len(tick)] += tick / np.abs(tick).max()
soft = band(pitch(hit, 1.15), 90, 1800)
soft = soft[: len(latch) - 3000]
latch[3000: 3000 + len(soft)] += 0.35 * soft / np.abs(soft).max()
save("cua_xe_mo", level(shot(latch, 0.08), -23))
crash = band(pitch(hit, 0.5), 35, 900) / np.abs(hit).max()
rattle = band(rng.standard_normal(len(crash)), 900, 4200) * np.exp(-np.arange(len(crash)) / (0.07 * R))
save("va_cham", level(shot(crash + 0.35 * rattle / np.abs(rattle).max(), 0.2), -17))

for name, src, lo in [("de_oto", car, 0.55), ("de_xe_may", bike, 0.6)]:
    crank = np.full(int(0.55 * R), 0.95)
    rise = np.concatenate([np.linspace(0.7, 1.5, int(0.25 * R)), np.linspace(1.5, 1.0, int(0.6 * R))])
    x = pitch(np.concatenate([src, src]), np.concatenate([crank, rise]))
    k = np.arange(len(x)) / R
    gain = np.where(k < 0.55, 0.22 + 0.35 * np.clip(np.sin(2 * np.pi * 9.5 * k), 0, 1), np.clip(0.4 + (k - 0.55) * 5, 0, 1.0))
    save(name, level(shot(x * gain, 0.35, 900), -19))
