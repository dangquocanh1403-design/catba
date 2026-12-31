#!/usr/bin/env python3
"""Tiếng máy ATM đếm tiền -> sounds/may_dem_tien.ogg. Tổng hợp, không phải bản ghi âm. Chạy: python3 tools/make-atm-sound.py (cần numpy, ffmpeg)"""
import subprocess

import numpy as np

R = 44100
rng = np.random.default_rng(95)
t = np.arange(int(1.35 * R)) / R
x = np.zeros_like(t)
for at in np.arange(0.12, 1.02, 0.045):  # từng tờ giấy lật
    k = np.clip(t - at, 0, None)
    x += np.where(t >= at, rng.uniform(0.7, 1.0) * np.diff(rng.standard_normal(len(t) + 1)) * np.exp(-k / 0.008), 0)
hum = np.sin(2 * np.pi * 140 * t) + 0.5 * np.sin(2 * np.pi * 283 * t) + 0.25 * np.sin(2 * np.pi * 560 * t)
x += 0.10 * hum * np.clip(np.minimum(t / 0.1, (1.12 - t) / 0.1), 0, 1)
k = np.clip(t - 1.14, 0, None)  # cửa nhả tiền mở
x += np.where(t >= 1.14, (0.8 * np.sin(2 * np.pi * 620 * k) + rng.standard_normal(len(t)) * 0.6) * np.exp(-k / 0.03), 0)
x = 0.8 * np.tanh(x * 0.55)
x[-900:] *= np.linspace(1, 0, 900)
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(R), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "5", "sounds/may_dem_tien.ogg"], input=x.astype(np.float32).tobytes(), check=True)
