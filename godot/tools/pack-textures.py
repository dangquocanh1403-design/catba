#!/usr/bin/env python3
"""Tải ảnh vật liệu CC0 của Poly Haven (polyhaven.com/license) và đóng gói cho game.

Chạy từ thư mục godot/:  python3 tools/pack-textures.py [thư mục cache]
Ra: textures/pbr_ar.webp (4x4 lớp 1024: màu đã cân sáng về 0,5 + độ nhám ở alpha),
    textures/pbr_no.webp (pháp tuyến x, y + bóng khe ở B), textures/leaves.webp (tập ảnh cụm lá có alpha),
    textures/NGUON.md (tên, nguồn, giấy phép từng ảnh).
Màu được chia cho trung bình cục bộ (mờ rộng) rồi đưa về 0,5: shader nhân 2 lần ảnh này với bảng màu chung của bản đồ,
nên chi tiết là ảnh chụp thật còn tông màu do bảng màu quyết định, và không lộ vệt lặp ở xa.
"""
import json, math, os, random, sys, urllib.request
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, label

CACHE = sys.argv[1] if len(sys.argv) > 1 else '/tmp/ph_cache'
OUT = 'textures'
os.makedirs(CACHE, exist_ok=True); os.makedirs(OUT, exist_ok=True)
# thứ tự lớp phải khớp hằng số trong shaders/pbr.gdshaderinc
LAYERS = ['marble_cliff_01', 'marble_cliff_05', 'leafy_grass', 'forrest_ground_01',
          'coast_sand_01', 'clean_asphalt', 'concrete_pavement_02', 'granite_tile',
          'painted_plaster_wall', 'clay_roof_tiles_02', 'bark_brown_02', 'stone_wall_04',
          'concrete_floor_worn_001', 'palm_tree_bark', '*foliage', 'brick_pavement_03']
N = 1024
CHROMA = {'leafy_grass': 0.25, 'forrest_ground_01': 0.3, 'clay_roof_tiles_02': 0.3, 'bark_brown_02': 0.3, 'palm_tree_bark': 0.4, '*foliage': 0.2, 'marble_cliff_01': 0.55}


def fetch(url):
    return urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'godot-map-tools/1.0'}), timeout=180).read()


def files(k):
    p = f'{CACHE}/{k}.json'
    if not os.path.exists(p):
        data = fetch(f'https://api.polyhaven.com/files/{k}')
        open(p, 'wb').write(data)
    return json.load(open(p))


def img(k, m):
    d = files(k)
    key = next(x for x in d if x.lower() == m.lower())
    f = d[key]['1k'].get('jpg') or d[key]['1k']['png']
    p = f"{CACHE}/{k}_{m}.{f['url'].split('.')[-1]}"
    if not os.path.exists(p):
        data = fetch(f['url'])
        open(p, 'wb').write(data)
    return Image.open(p)


def gray8(im):
    return im.point(lambda v: v / 256).convert('L') if im.mode.startswith('I') else im.convert('L')


def level(a, sigma, keep, chroma):
    """Cân sáng: chia cho nền mờ rộng (cuộn mép), giữ lại `keep` phần biến thiên lớn; trung bình = 0,5.
    chroma: phần sắc độ của ảnh được giữ (bảng màu của bản đồ lo phần còn lại)."""
    a = a.mean(axis=2, keepdims=True) * (1 - chroma) + a * chroma
    lum = a.mean(axis=2)
    low = gaussian_filter(lum, sigma, mode='wrap')
    base = low ** (1 - keep) * lum.mean() ** keep
    out = a / np.maximum(base, 0.02)[..., None] * 0.5
    m = out.reshape(-1, 3).mean(0)
    return np.clip(out * (0.5 / m), 0, 1)


def cut(k, m_diff, m_alpha, boxes):
    """Cắt từng lá theo ô (x0, y0, x1, y1 phần nghìn) thành ảnh RGBA sát mép."""
    rgb = img(k, m_diff).convert('RGB').resize((N, N)); al = gray8(img(k, m_alpha)).resize((N, N))
    im = rgb.convert('RGBA'); im.putalpha(al)
    out = []
    for b in boxes:
        c = im.crop([int(v * N / 1000) for v in b])
        a = np.asarray(c).copy(); lab, n = label(a[..., 3] > 110) # chỉ giữ lá lớn nhất trong ô, bỏ mảnh của lá bên cạnh
        big = lab == 1 + np.argmax(np.bincount(lab.ravel())[1:])
        a[..., 3] = np.where(gaussian_filter(big.astype(np.float32), 1) > 0.1, a[..., 3], 0)
        c = Image.fromarray(a, 'RGBA'); bb = c.getchannel('A').point(lambda v: 255 if v > 100 else 0).getbbox()
        out.append(c.crop(bb))
    return out


def tint(im, rgb, gain=1.0):
    """Đổi tông lá về màu mong muốn, giữ gân lá và vệt sáng tối."""
    a = np.asarray(im).astype(np.float32) / 255
    l = a[..., :3].mean(2); al = a[..., 3]
    mean = (l * al).sum() / max(al.sum(), 1)
    col = np.clip((l / mean)[..., None] ** 0.9 * np.array(rgb) * gain * 0.75 + a[..., :3] * 0.25, 0, 1)
    return Image.fromarray((np.dstack([col, al]) * 255).astype(np.uint8), 'RGBA')


def bleed(im):
    """Loang màu lá ra vùng trong suốt để mip không viền đen."""
    a = np.asarray(im).astype(np.float32); al = a[..., 3:] / 255
    rgb = a[..., :3]; acc = rgb * al; w = al.copy()
    for s in (2, 6, 18, 50):
        ab = gaussian_filter(rgb * al, (s, s, 0)); wb = gaussian_filter(al, (s, s, 0))
        k = 10.0 ** (-s / 6)
        acc += ab * k; w += wb * k
    out = np.where(al > 0.6, rgb, acc / np.maximum(w, 1e-6))
    return Image.fromarray(np.dstack([np.clip(out, 0, 255), a[..., 3]]).astype(np.uint8), 'RGBA')


def scatter(leaves, size, count, scale, radius, rng, seamless=False, base=None):
    """Cụm lá: rải lá xoay ngẫu nhiên, lớp dưới tối hơn lớp trên."""
    im = Image.new('RGBA', (size, size)) if base is None else base
    for i in range(count):
        t = i / count
        l = rng.choice(leaves); s = scale * rng.uniform(0.75, 1.25) * size / max(l.size)
        l = l.resize((max(2, int(l.width * s)), max(2, int(l.height * s))), Image.LANCZOS)
        a = rng.uniform(0, math.tau)
        if seamless:
            x, y = rng.uniform(0, size), rng.uniform(0, size); ang = rng.uniform(0, 360)
        else:
            r = radius * size * math.sqrt(rng.random()) * (1.0 if t < 0.6 else 0.8)
            x, y = size / 2 + math.cos(a) * r, size / 2 + math.sin(a) * r
            ang = -math.degrees(a) - 90 + rng.uniform(-50, 50)
        l = l.rotate(ang, expand=True, resample=Image.BICUBIC)
        k = 0.42 + 0.62 * t + rng.uniform(-0.08, 0.08)
        r_, g_, b_, al = l.split()
        l = Image.merge('RGBA', [c.point(lambda v, k=k: min(255, int(v * k))) for c in (r_, g_, b_)] + [al])
        for ox in ((-size, 0, size) if seamless else (0,)):
            for oy in ((-size, 0, size) if seamless else (0,)):
                px, py = int(x - l.width / 2 + ox), int(y - l.height / 2 + oy)
                if px < size and py < size and px + l.width > 0 and py + l.height > 0:
                    im.alpha_composite(l, (max(px, 0), max(py, 0)), (max(-px, 0), max(-py, 0)))
    return im


def draw_frond(T, rng):
    """Tàu lá dừa vẽ tay: sống lá giữa ô, lá chét dài chĩa về ngọn (gốc ở dưới, ngọn ở trên)."""
    S = T * 3; im = Image.new('RGBA', (S, S)); d = ImageDraw.Draw(im)
    n = 58
    for i in range(n):
        t = (i + 0.5) / n; y = S * (0.97 - 0.90 * t)
        ln = S * 0.47 * (math.sin(math.pi * min(1, 0.22 + t * 0.80)) ** 0.7)
        for side in (-1, 1):
            a = math.radians(18 + 42 * t + rng.uniform(-5, 5)); L = ln * rng.uniform(0.9, 1.05)
            dx, dy = side * math.cos(a), -math.sin(a); w = S * 0.0085 * rng.uniform(0.8, 1.15)
            k = rng.uniform(0.72, 1.12); base = (0.27 * k, 0.40 * k, 0.11 * k)
            pts = [(S / 2 + dx * L * u, y + dy * L * u + S * 0.05 * u * u) for u in (0, 0.35, 0.7, 1)]
            nx, ny = -dy, dx
            for half, sh in ((1, 1.0), (-1, 0.78)):
                poly = [(p[0], p[1]) for p in pts] + [(p[0] + nx * w * half * q, p[1] + ny * w * half * q) for p, q in zip(pts[::-1], (0, 0.8, 1, 0.6))]
                d.polygon(poly, fill=tuple(int(255 * min(1, c * sh)) for c in base) + (255,))
    d.line([(S / 2, S), (S / 2, S * 0.06)], fill=(128, 138, 62, 255), width=int(S * 0.012))
    return im.resize((T, T), Image.LANCZOS)


def draw_grass(T, rng):
    S = T * 3; im = Image.new('RGBA', (S, S)); d = ImageDraw.Draw(im)
    for i in range(150):
        k = 0.55 + 0.55 * i / 150 + rng.uniform(-0.08, 0.08); x = S * rng.uniform(0.14, 0.86); h = S * rng.uniform(0.35, 0.92) * (1 - 0.5 * abs(x / S - 0.5))
        bend = S * rng.uniform(-0.16, 0.16); w = S * rng.uniform(0.006, 0.011); c = (0.32, 0.46, 0.14) if rng.random() < 0.85 else (0.50, 0.48, 0.22)
        for j in range(6):
            u, v = j / 6, (j + 1) / 6; g = k * (0.55 + 0.5 * v)
            f = lambda q, s: (x + bend * q * q + s * w * (1 - q), S - h * q)
            d.polygon([f(u, -1), f(u, 1), f(v, 1), f(v, -1)], fill=tuple(int(255 * min(1, e * g)) for e in c) + (255,))
    return im.resize((T, T), Image.LANCZOS)


def main():
    rng = random.Random(1959)
    broad = [tint(l, (0.30, 0.42, 0.13)) for l in cut('island_tree_01', 'leaves_diff', 'leaves_alpha',
             [(0, 0, 150, 440), (150, 0, 345, 440), (345, 0, 500, 440), (500, 0, 670, 440), (690, 0, 850, 440), (0, 600, 200, 1000), (200, 560, 400, 1000), (400, 600, 600, 1000)])]
    glossy = [tint(l, (0.20, 0.34, 0.10)) for l in cut('anthurium_botany_01', 'Diffuse', 'Alpha', [(20, 40, 450, 230), (480, 10, 990, 240), (220, 310, 640, 480), (10, 480, 700, 700), (90, 710, 730, 990)])]
    glossy = [l.rotate(90, expand=True) for l in glossy]
    palmate = [tint(l, (0.24, 0.38, 0.12)) for l in cut('pachira_aquatica_01', 'leaves_diff', 'leaves_alpha', [(30, 30, 465, 545), (485, 30, 890, 500), (10, 450, 480, 990), (490, 450, 850, 950)])]
    feather = [tint(l, (0.30, 0.44, 0.14)) for l in cut('jacaranda_tree', 'leaves_diff', 'leaves_alpha', [(150, 20, 990, 470), (240, 570, 1000, 1000)])]
    feather = [feather[0].rotate(90, expand=True), feather[1].rotate(-90, expand=True)]
    small = [tint(l, (0.26, 0.38, 0.13)) for l in cut('searsia_lucida', 'Diffuse', 'Alpha', [(40, 70, 190, 220), (220, 60, 340, 180), (280, 130, 450, 250), (500, 20, 590, 210), (40, 200, 180, 400), (180, 220, 330, 420), (360, 220, 510, 400)])]
    petal = [tint(l, (0.78, 0.20, 0.46), 1.05) for l in small[:4]]
    T = 512
    atlas = Image.new('RGBA', (T * 4, T * 2))
    tiles = [scatter(broad, T, 46, 0.30, 0.34, rng), scatter(glossy, T, 34, 0.34, 0.32, rng),
             scatter(palmate, T, 24, 0.40, 0.30, rng), scatter(feather, T, 22, 0.52, 0.24, rng),
             None, scatter(small, T, 120, 0.13, 0.39, rng), None, None]
    tiles[4] = draw_frond(T, rng); tiles[6] = draw_grass(T, rng)
    tiles[7] = scatter(petal, T, 90, 0.085, 0.37, rng, base=scatter(small, T, 80, 0.13, 0.38, rng))
    for i, t in enumerate(tiles):
        atlas.paste(bleed(t), (i % 4 * T, i // 4 * T))
    atlas.save(f'{OUT}/leaves.webp', quality=92, exact=True, method=5)

    ar = Image.new('RGBA', (N * 4, N * 4)); no = Image.new('RGB', (N * 4, N * 4))
    for i, k in enumerate(LAYERS):
        if k == '*foliage':
            f = scatter(small + broad, N, 900, 0.11, 0, rng, seamless=True, base=Image.new('RGBA', (N, N), (22, 30, 10, 255))).convert('RGB')
            d = np.asarray(f).astype(np.float32) / 255
            h = gaussian_filter(d.mean(2), 2, mode='wrap'); gy, gx = np.gradient(h)
            nx, ny = np.clip(0.5 - gx * 9, 0, 1), np.clip(0.5 + gy * 9, 0, 1)
            rough = np.full((N, N), 0.75); ao = np.clip(d.mean(2) * 3.2, 0.3, 1)
        else:
            d = np.asarray(img(k, 'Diffuse').convert('RGB').resize((N, N))).astype(np.float32) / 255
            arm = np.asarray(img(k, 'arm').convert('RGB').resize((N, N))).astype(np.float32) / 255
            n = np.asarray(img(k, 'nor_gl').convert('RGB').resize((N, N))).astype(np.float32) / 255
            nx, ny, rough, ao = n[..., 0], n[..., 1], arm[..., 1], arm[..., 0]
        d = level(d, 90, 0.35, CHROMA.get(k, 0.6))
        L = Image.fromarray((np.dstack([d, rough]) * 255).astype(np.uint8), 'RGBA')
        M = Image.fromarray((np.dstack([nx, ny, ao]) * 255).astype(np.uint8), 'RGB')
        ar.paste(L, (i % 4 * N, i // 4 * N)); no.paste(M, (i % 4 * N, i // 4 * N))
    ar.save(f'{OUT}/pbr_ar.webp', quality=90, exact=True, method=4); no.save(f'{OUT}/pbr_no.webp', quality=92, method=4)

    leaf_src = ['island_tree_01', 'anthurium_botany_01', 'pachira_aquatica_01', 'jacaranda_tree', 'searsia_lucida']
    with open(f'{OUT}/NGUON.md', 'w') as o:
        o.write('# Nguồn ảnh vật liệu\n\nTất cả lấy từ Poly Haven, giấy phép CC0 (https://polyhaven.com/license), tải ngày 2026-12-24 bằng `tools/pack-textures.py`.\n\n')
        for k in LAYERS:
            if k[0] != '*': o.write(f'- Vật liệu `{k}`: https://polyhaven.com/a/{k}\n')
        for k in leaf_src: o.write(f'- Ảnh lá `{k}`: https://polyhaven.com/a/{k}\n')
        o.write('- Lớp `foliage` và các cụm lá trong `leaves.webp`: ghép từ các ảnh lá trên; tàu dừa và bụi cỏ do công cụ tự vẽ.\n')


if __name__ == '__main__':
    main()
