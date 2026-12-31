"""Bước 4c: ảnh chất liệu lặp liền mép (characters/fabrics/*.webp): đỏ, lục = pháp tuyến; lam = độ sáng của sợi. Một ô = 4 cm vải (len: 8 cm)."""
from kit import GODOT
import numpy as np, os
from PIL import Image
from scipy.ndimage import gaussian_filter
N = 512
y, x = np.mgrid[0:N, 0:N] / N
rng = np.random.default_rng(4)
TAU = 2 * np.pi
blur = lambda a, s: gaussian_filter(a, s, mode="wrap")
def noise(s, seed=0):
    a = blur(np.random.default_rng(seed).standard_normal((N, N)), s)
    return a / a.std()
def save(name, h, power, alb):
    h = h.astype(np.float64)
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * power
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * power
    n = np.stack([-dx, dy, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    alb = np.clip(alb / alb.mean() * .5, 0, 1)
    out = np.dstack([n[..., 0] * .5 + .5, n[..., 1] * .5 + .5, alb])
    os.makedirs(GODOT + "/characters/fabrics", exist_ok=True)
    Image.fromarray((out * 255).astype(np.uint8)).save(f"{GODOT}/characters/fabrics/{name}.webp", quality=93, method=6)

def weave(k):  # dệt trơn
    a, b = x * k, y * k
    ov = ((np.floor(a) + np.floor(b)) % 2) == 0
    wx, wy = np.sin(np.pi * (a % 1)), np.sin(np.pi * (b % 1))
    return np.where(ov, wx ** .7 * (.55 + .45 * wy), wy ** .7 * (.55 + .45 * wx))
h = weave(64) + noise(1, 1) * .05
save("vai_tho", h, 1.6, .75 + .25 * h + .03 * noise(6, 2))
# thun dệt kim: mũi chữ V nhỏ
def knit(cols, rows, lean=.33, sharp=1.0):
    a, b = x * cols, y * rows
    u = a % 1
    s = np.where(u < .5, 1, -1)
    c = (u % .5) / .5
    v = (b + s * (c - .5) * lean * 2) % 1
    return (np.sin(np.pi * c) ** .6 * np.sin(np.pi * v) ** sharp)
h = knit(40, 52)
save("vai_thun", h + noise(1, 3) * .05, 1.1, .82 + .18 * h + .025 * noise(8, 4))
# denim: chéo go, sợi trắng lẫn sợi chàm
k = 56
tw = ((np.floor(x * k) + np.floor(y * k)) % 4) / 4
a, b = x * k, y * k
over = tw < .5
h = np.where(over, np.sin(np.pi * (b % 1)) ** .6, np.sin(np.pi * (a % 1)) ** .6 * .6) + .35 * np.sin(TAU * (a + b) / 4)
fade = noise(2.2, 5) * .05 + blur(np.random.default_rng(6).standard_normal((N, N)), (9, .7)) * .9
save("denim", h + noise(.8, 7) * .08, 1.2, .62 + .30 * h + .16 * np.where(over, 0, 1) + fade)
h = knit(16, 20, .42, .8)
save("len", blur(h, 1.0) + noise(1.2, 8) * .06 + .05 * np.sin(TAU * (x * 16 * 6 + y * 20 * 4)), 5.0, .55 + .45 * h + .04 * noise(2, 9))
# da thật: vân hạt không đều (voronoi)
p = rng.random((900, 2))
from scipy.spatial import cKDTree
q = np.concatenate([p + [i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)])
d, _ = cKDTree(q).query(np.stack([x, y], -1).reshape(-1, 2), k=2)
c = (d[:, 1] - d[:, 0]).reshape(N, N) * 30
h = 1 - np.exp(-c * 3.2)
save("da", blur(h, .8) + noise(3, 10) * .04, 3.2, .80 + .20 * h + .03 * noise(10, 11))
f = blur(np.random.default_rng(12).standard_normal((N, N)), (.7, 2.5)) + blur(np.random.default_rng(13).standard_normal((N, N)), (2.5, .7))
f /= f.std()
save("ni", f * .3 + noise(5, 14) * .25, 1.8, 1 + .07 * f + .05 * noise(5, 14))
s = blur(np.random.default_rng(15).standard_normal((N, N)), (.6, 14)); s /= s.std()
save("lua", s * .12, 1.0, 1 + .02 * s)
rib = np.sin(np.pi * ((x * 20) % 1)) ** .6
save("gan", rib + knit(80, 52) * .2, 3.0, .75 + .25 * rib)
g = np.sin(TAU * x * 40) * np.sin(TAU * y * 40)
save("luoi", np.clip(g * 1.4, -1, .4), 1.6, .8 + .2 * np.clip(g * 1.4, -1, .4))
print("chất liệu:", sorted(os.listdir(GODOT + "/characters/fabrics")))
