#!/usr/bin/env python3
"""Dựng thư mục sounds/ từ bản ghi âm thật, giấy phép CC0 (nguồn từng tệp: sounds/NGUON.md).

Chạy: python3 tools/make-sounds.py --esc=THƯ_MỤC_ESC50_audio --kenney=THƯ_MỤC_KENNEY --out=.
Cần numpy, scipy, soundfile. Vòng lặp được nối chéo nên không nghe tiếng ngắt ở chỗ lặp lại."""
import sys, glob, os
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt, sosfiltfilt

args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
ESC, KEN, OUT = args["esc"], args["kenney"], os.path.join(args.get("out", "."), "sounds")
R = 44100
os.makedirs(OUT, exist_ok=True)


def esc(clip, a=0.0, b=5.0):
    x, r = sf.read(glob.glob(f"{ESC}/{clip}-*.wav")[0])
    assert r == R
    x = x if x.ndim == 1 else x.mean(1)
    live = np.nonzero(np.abs(x) > 1e-4)[0]  # bỏ đoạn đệm im lặng của bộ dữ liệu
    x = x[: live[-1] + 1]
    return x[int(a * R): int(b * R)]


def band(x, lo=None, hi=None):
    if lo:
        x = sosfiltfilt(butter(2, lo, "high", fs=R, output="sos"), x)
    if hi:
        x = sosfiltfilt(butter(2, hi, "low", fs=R, output="sos"), x)
    return x


def rms(x):
    return float(np.sqrt((x ** 2).mean()))


def level(x, db):
    x = x * (10 ** (db / 20) / max(rms(x), 1e-6))
    return limit(x)


def limit(x, top=0.89):
    """Nén mềm phần đỉnh cho khỏi vỡ tiếng."""
    return top * np.tanh(x / top)


def loop(parts, fade=1.2):
    """Nối các đoạn bằng nối chéo, đoạn cuối nối chéo về đoạn đầu."""
    n = int(fade * R)
    t = np.linspace(0, np.pi / 2, n)
    up, down = np.sin(t), np.cos(t)
    out = parts[0].copy()
    for p in parts[1:]:
        out[-n:] = out[-n:] * down + p[:n] * up
        out = np.concatenate([out, p[n:]])
    out[:n] = out[:n] * up + out[-n:] * down
    return out[:-n]


def even(x, target, slow=0.5):
    """Cân độ to nhỏ chậm giữa các đoạn, giữ nhịp sóng."""
    return x * (target / max(rms(x), 1e-6)) ** slow


def save(name, x, q=0.4):
    x = np.asarray(x, dtype=np.float32)
    assert np.isfinite(x).all() and np.abs(x).max() <= 0.99, name
    path = f"{OUT}/{name}.ogg"
    with sf.SoundFile(path, "w", R, 1, format="OGG", subtype="VORBIS", compression_level=1 - q) as f:
        for i in range(0, len(x), 65536):
            f.write(x[i:i + 65536])
    print(f"{name:16s} {len(x) / R:6.2f} s  {20 * np.log10(rms(x) + 1e-9):6.1f} dB  {os.path.getsize(path) // 1024} KB")


def shot(x, tail=0.03):
    n = int(tail * R)
    x = x.copy()
    x[:64] *= np.linspace(0, 1, 64)
    x[-n:] *= np.linspace(1, 0, n)
    return x


sea = [even(esc(c), 0.12) for c in ["4-182613-A", "5-208810-A", "2-125966-A", "4-182613-B", "5-208810-B", "4-204618-A"]]
save("bien", level(band(loop(sea, 1.6), 45), -20))
birds = [level(band(esc(c), 900), -26) for c in ["4-187769-B", "4-223127-A", "4-182795-A", "4-223125-A"]]
save("chim", level(loop(birds, 1.4), -26))
bugs = [level(band(esc(c), 700), -26) for c in ["4-163697-A", "5-210540-A", "4-202749-A"]]
save("de", level(loop(bugs, 1.6), -27))
wind = [level(band(esc(c), 60, 5000), -22) for c in ["3-117504-A", "1-29532-A", "3-117504-B"]]
save("gio", level(loop(wind, 1.6), -23))
save("may_thuyen", level(loop([band(esc("5-243773-B"), 40)], 0.5), -18))
save("may_ca_no", level(loop([band(esc("4-186936-A"), 40)], 0.5), -18))
save("may_mau", level(shot(band(esc("5-243773-B", 1.0, 1.7), 40), 0.2), -20))  # nghe thử khi chỉnh âm lượng máy
for i, c in enumerate(["4-208021-A", "5-233160-A"]):
    x = esc(c)
    loud = np.nonzero(np.abs(x) > 0.02)[0]
    save(f"ga_{i + 1}", level(shot(x[loud[0]:loud[-1]], 0.15), -18))
save("uong", level(shot(esc("4-194808-A", 0.25, 1.7), 0.1), -20))
save("an", level(shot(band(esc("5-204114-A", 1.6, 3.2), 120), 0.15), -21))
for i, (a, b) in enumerate([(1.0, 1.75), (2.0, 2.7), (4.1, 4.8)]):  # tiếng khỏa nước lấy từ lúc sóng vỗ
    x = band(esc("5-208810-A", a, b), 250)
    save(f"nuoc_{i + 1}", level(x * np.hanning(len(x)) ** 0.7, -20))
for new, old in {"da": "concrete", "co": "grass", "go": "wood", "cat": "snow"}.items():
    for i in range(5):
        x, r = sf.read(f"{KEN}/footstep_{old}_{i}.ogg")
        x = x if x.ndim == 1 else x.mean(1)
        assert r == R
        save(f"chan_{new}_{i + 1}", shot(level(x, -24)))
for new, old in {"ui_re": "tick_002", "ui_bam": "click_002", "ui_mo": "open_001", "ui_dong": "close_001", "ui_xong": "confirmation_001", "ui_loi": "error_004"}.items():
    x, r = sf.read(f"{KEN}/{old}.wav")
    x = x if x.ndim == 1 else x.mean(1)
    if r != R:
        x = np.interp(np.arange(int(len(x) * R / r)) * r / R, np.arange(len(x)), x)
    save(new, shot(level(x, -24), 0.01))
