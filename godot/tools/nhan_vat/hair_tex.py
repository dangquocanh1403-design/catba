"""Ảnh lọn tóc: 8 cột, mỗi cột một lọn gồm nhiều nhúm sợi, ngọn tách ra. rgb: sáng tối của sợi, a: có sợi hay không.
Cột 0-2 dày (lớp trong), 3-5 vừa, 6-7 thưa (sợi bay)."""
import numpy as np, os
from PIL import Image
from kit import GODOT
W, H = 2048, 2048
rng = np.random.default_rng(11)
a = np.zeros((H, W), np.float32)
c = np.full((H, W), .5, np.float32)
y = np.arange(H)
t = y / H
cw = W // 8
NH = [9, 8, 7, 6, 6, 5, 4, 3]  # số nhúm
PER = [15, 14, 13, 12, 10, 9, 7, 5]  # sợi mỗi nhúm
for col in range(8):
    x0 = col * cw
    for h in range(NH[col]):
        cen = (h + .5 + rng.normal(0, .22)) / NH[col]
        end = cen + rng.normal(0, .07)
        amp, ph, fr = rng.uniform(.006, .022), rng.random() * 6.28, rng.uniform(3, 7)
        spread = .5 / NH[col] * rng.uniform(.85, 1.35)
        tip_h = rng.uniform(.72, 1.0)
        base = rng.uniform(.30, .75)
        for s in range(PER[col] * 2):
            o = rng.uniform(-1, 1)
            tip = tip_h * rng.uniform(.80, 1.0)
            pin = 1 - .82 * np.clip((t / tip_h - .35) / .65, 0, 1) ** 1.3  # nhúm chụm lại ở ngọn
            x = cen + (end - cen) * t ** 1.5 + o * spread * pin + amp * np.sin(t * fr + ph) + .003 * np.sin(t * 11 + s)
            if rng.random() < .08:  # sợi lạc
                x = x + rng.normal(0, .10) * t ** 1.5
            x = np.clip(x, .03, .97)
            px = x0 + 4 + x * (cw - 8)
            w = (1.2 + 1.7 * rng.random()) * np.clip((tip - t) / .25, 0, 1) ** .6
            shade = np.clip(base + rng.normal(0, .17), .08, 1)
            for dx in range(-4, 5):
                xi = np.floor(px + dx).astype(int)
                d = np.abs(xi + .5 - px)
                cov = np.clip(w - d + .5, 0, 1)
                ok = (xi >= x0 + 2) & (xi < x0 + cw - 2) & (cov > 0)
                yy, xx, cv = y[ok], xi[ok], cov[ok]
                c[yy, xx] = c[yy, xx] * (1 - cv) + shade * (1 - .3 * d[ok] / np.maximum(w[ok], .5)) * cv
                a[yy, xx] = np.maximum(a[yy, xx], cv)
os.makedirs(GODOT + "/characters/hair", exist_ok=True)
# nền trong suốt lấy màu quanh đó để mép không viền sáng
from raster import grow
v = (grow(c, a > .3, 10) * 255).clip(0, 255).astype(np.uint8)
im = Image.fromarray(np.stack([v, v, v, (a * 255).astype(np.uint8)], -1), "RGBA").resize((1024, 1024), Image.LANCZOS)
im.save(GODOT + "/characters/hair/soi_toc.webp", quality=92, exact=True)
print([round(float(a[:, i * cw:(i + 1) * cw].mean()), 2) for i in range(8)])
