#!/usr/bin/env python3
"""Dựng tiếng va chạm, vỡ kính, rê lốp, cháy, nổ, ngã trong sounds/ (nguồn từng tệp: sounds/NGUON.md).

Chạy: python3 tools/make-crash-sounds.py --esc=THƯ_MỤC_ESC50_audio --out=.
Tiếng kim loại móp và lốp rít là tổng hợp (không tìm được bản ghi CC0 lấy được); phần còn lại ghép từ bản ghi thật CC0.
Cần numpy, scipy, soundfile."""
import glob, os, sys
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt, sosfiltfilt

args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
ESC, OUT = args["esc"], os.path.join(args.get("out", "."), "sounds")
R = 44100
rng = np.random.default_rng(63)


def esc(clip, from_hit=True, long=5.0):
    x, r = sf.read(glob.glob(f"{ESC}/{clip}-*.wav")[0])
    assert r == R
    x = x if x.ndim == 1 else x.mean(1)
    live = np.nonzero(np.abs(x) > 1e-4)[0]
    x = x[live[0]:live[-1] + 1]
    if from_hit:  # bắt đầu ngay trước chỗ to đầu tiên
        k = np.nonzero(np.abs(x) > 0.35 * np.abs(x).max())[0][0]
        x = x[max(k - int(0.004 * R), 0):]
    x = x[: int(long * R)]
    return x / np.abs(x).max()


def band(x, lo=None, hi=None, order=2):
    if lo:
        x = sosfiltfilt(butter(order, lo, "high", fs=R, output="sos"), x)
    if hi:
        x = sosfiltfilt(butter(order, hi, "low", fs=R, output="sos"), x)
    return x


def fit(x, seconds):
    n = int(seconds * R)
    return np.pad(x, (0, max(n - len(x), 0)))[:n]


def at(x, seconds, when=0.0, gain=1.0):
    return fit(np.pad(x, (int(when * R), 0)), seconds) * gain


def fade(n, half):
    return 0.5 ** (np.arange(n) / R / half)


def tune(x, k):
    """Đổi tông: k < 1 trầm hơn và dài hơn."""
    return np.interp(np.arange(0, len(x) - 1, k), np.arange(len(x)), x)


def thud(low, half, seconds):
    n = int(seconds * R)
    t = np.arange(n) / R
    f = low * (1 + 1.6 * np.exp(-t * 45))
    return np.sin(2 * np.pi * np.cumsum(f) / R) * fade(n, half)


def metal(seconds, low, high, modes, half):
    """Tôn móp: nhiều cộng hưởng lệch nhau tắt nhanh, kích bằng một chùm va đập nhỏ."""
    n = int(seconds * R)
    hits = np.zeros(n)
    when = np.concatenate([[0], np.sort(rng.exponential(0.055, 14)).cumsum() * 0.16])
    for i, w in enumerate(when):
        k = int(w * R)
        if k < n - 200:
            m = 200
            hits[k:k + m] += rng.normal(size=m) * np.hanning(m) * 0.75 ** i
    out = np.zeros(n)
    for f in np.exp(rng.uniform(np.log(low), np.log(high), modes)):
        decay = half * (low / f) ** 0.35 * rng.uniform(0.6, 1.4)
        r = 0.5 ** (1 / (decay * R))
        w = 2 * np.pi * f / R
        out += sosfilt([[1 - r, 0, 0, 1, -2 * r * np.cos(w), r * r]], hits) * rng.uniform(0.4, 1.0) * (1 if f < 1500 else 0.6)
    return out / np.abs(out).max()


def loop(x, seconds):
    n = int(seconds * R)
    t = np.linspace(0, np.pi / 2, n)
    y = x[:-n].copy()
    y[:n] = y[:n] * np.sin(t) + x[-n:] * np.cos(t)
    return y


def rms(x):
    return float(np.sqrt((x ** 2).mean()))


def level(x, db):
    """Đưa 0,3 giây to nhất về mức db rồi nén mềm phần đỉnh."""
    w = int(0.3 * R)
    e = np.sqrt(np.convolve(x ** 2, np.ones(w) / w, "same").max())
    return 0.89 * np.tanh(x * 10 ** (db / 20) / e / 0.89)


def save(name, x, tail=0.05, ends=True):
    x = x.copy()
    if ends:
        x[:32] *= np.linspace(0, 1, 32)
        k = int(tail * R)
        x[-k:] *= np.linspace(1, 0, k)
    assert np.isfinite(x).all() and np.abs(x).max() < 0.99, name
    path = f"{OUT}/{name}.ogg"
    with sf.SoundFile(path, "w", R, 1, format="OGG", subtype="VORBIS", compression_level=0.6) as f:
        for i in range(0, len(x), 65536):
            f.write(x[i:i + 65536].astype(np.float32))
    X = np.abs(np.fft.rfft(x)) ** 2
    print(f"{name:12s} {len(x) / R:5.2f} s  {20 * np.log10(rms(x)):6.1f} dB  đỉnh {np.abs(x).max():.2f}  trọng tâm {(X * np.fft.rfftfreq(len(x), 1 / R)).sum() / X.sum():6.0f} Hz")


glass = [esc(c, True, 1.6) for c in ["3-203371-A", "3-203373-A", "2-112213-A"]]
for i, g in enumerate(glass[:2]):
    save(f"vo_kinh_{i + 1}", level(fit(band(g, 350), 1.3), -17), 0.4)

wood = band(esc("1-81001-A", True, 0.25), 60, 1800)
for i, (low, half, long) in enumerate([(58, 0.10, 1.1), (50, 0.12, 1.3)]):  # móp mạnh
    x = at(thud(low, half, long), long, 0, 1.0) + at(metal(long, 170, 3800, 70, 0.10), long, 0.004, 0.85)
    x += at(tune(wood, 0.6), long, 0, 0.6) + at(band(rng.normal(size=int(0.12 * R)), 200, 3500) * fade(int(0.12 * R), 0.022), long, 0, 0.55)
    x += at(band(glass[i], 900), long, 0.05, 0.22)
    save(f"dam_xe_{i + 1}", level(x, -12), 0.3)
long = 0.5  # xe máy, va nhẹ: ít trầm, nhiều nhựa và tôn mỏng
x = at(thud(95, 0.04, long), long, 0, 0.7) + at(metal(long, 420, 5200, 45, 0.05), long, 0, 0.7) + at(wood, long, 0, 0.7)
save("dam_nhe", level(x, -16), 0.15)
long = 0.45  # người ngã: trầm, mờ, không có tiếng kim loại
soft = band(rng.normal(size=int(long * R)), 90, 700) * fade(int(long * R), 0.035)
save("nga", level(at(thud(72, 0.05, long), long) + soft * 0.9 + at(tune(band(wood, None, 500), 0.7), long, 0, 0.5) + at(soft, long, 0.11, 0.4), -16), 0.1)

long = 0.28  # đấm trúng người: bụp trầm, một chút da thịt, không vang
skin = band(rng.normal(size=int(long * R)), 250, 1900) * fade(int(long * R), 0.012)
save("dam_trung", level(at(thud(105, 0.022, long), long) + skin * 0.55 + at(tune(band(wood, None, 900), 0.8), long, 0, 0.45), -15), 0.08)
n = int(0.24 * R)  # vung tay: luồng gió lướt nhanh
save("vung_tay", level(band(rng.normal(size=n), 350, 2400) * np.hanning(n) ** 2, -24), 0.03)

boom = esc("2-117616-A", True, 2.0)
roll = band(esc("4-156993-A", False, 4.5), None, 900)
long = 3.4
x = at(thud(34, 0.35, long), long, 0, 1.0) + at(tune(boom, 0.5), long, 0, 0.8) + at(roll, long, 0.05, 0.55) * fade(int(long * R), 0.9)
n = int(0.9 * R)
x += at(band(rng.normal(size=n), None, 1400) * fade(n, 0.13), long, 0, 0.5) + at(metal(1.6, 200, 3000, 50, 0.12), long, 0.55, 0.12)
save("no", level(x, -9), 1.0)

fire = [band(esc(c, False), 70) for c in ["4-182369-A", "4-181563-A"]]
fire = [f * 0.1 / rms(f) for f in fire]
n = min(len(f) for f in fire)
save("chay_xe", level(loop(fire[0][:n] + 0.8 * fire[1][:n] + band(rng.normal(size=n), 60, 420) * 0.05, 0.8), -18), ends=False)

n = int(4.6 * R)  # lốp rít: vài cộng hưởng cao độ run nhẹ, chồng lên tiếng cào nền đường
t = np.arange(n) / R
x = np.zeros(n)
for f, g in [(690, 0.5), (930, 1.0), (1180, 0.65), (1870, 0.35), (2790, 0.16)]:
    wob = band(rng.normal(size=n), 0.6, 9, 1)
    wob = wob / np.abs(wob).max() * 0.035
    rough = band(rng.normal(size=n), None, 45, 1)
    x += np.sin(2 * np.pi * np.cumsum(f * (1 + wob)) / R + rough / rms(rough) * 0.9) * g * (1 + 0.35 * rough / rms(rough))
hiss = band(rng.normal(size=n), 500, 5200)
save("truot_banh", level(loop(x / rms(x) + hiss / rms(hiss) * 0.55, 0.8), -19), ends=False)
