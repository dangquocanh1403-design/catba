#!/usr/bin/env python3
"""Dò những cột, biển báo, tường, khối nhà nhìn thấy mà chưa có va chạm, ghi data/solids.json (scripts/solids.gd đọc).

Chạy ở thư mục gốc repo, sau khi thêm hay sửa công trình (khoảng 1,5 phút, cần numpy, scipy):
    python3 godot/tools/solids.py --godot /đường/dẫn/godot
Cách làm: dựng map thật không cửa sổ, tách từng khối liền nhau trong mọi lưới, bỏ khối đã có va chạm sát bên,
bỏ hàng rào, lan can thấp, cánh cửa, lá cây, đồ dưới 0,6 m, thuyền. Không đoán hình: hộp bao sát khối, khối lõm dùng đúng tam giác.
"""
import argparse, collections, json, os, re, subprocess, tempfile
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import ConvexHull

GODOT_DIR = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
# Thuyền, phà, tượng, khu Cái Giá (v83) (có va chạm riêng), vách hang và đá vách, lan can lối mòn.
SKIP = re.compile(r"^Amatina/|Bay/(mui|kayak|ca_no|thuyen)|GiaLuan/(ca_no|@|Roro)|^Ferries/|^LanHa/Tau|/PRail|Paving_|Quay|Statue|PCaveRock|_rock$|/@")


def footprint(p):
    """Chữ nhật xoay nhỏ nhất ôm các điểm trên mặt bằng: tâm, trục, nửa dài, nửa rộng."""
    try:
        p = p[ConvexHull(p).vertices]
        e = np.roll(p, -1, 0) - p
        n = np.hypot(*e.T)
        axes = e[n > 1e-6] / n[n > 1e-6][:, None]
    except Exception:
        axes = [np.linalg.svd(p - p.mean(0), full_matrices=False)[2][0]] if len(p) > 1 else [np.array([1.0, 0.0])]
    best = None
    for u in axes:
        w = np.array([-u[1], u[0]])
        a, b = p @ u, p @ w
        area = (np.ptp(a) + 0.01) * (np.ptp(b) + 0.01)
        if best is None or area < best[0]:
            best = (area, u, w, a.min(), a.max(), b.min(), b.max())
    _, u, w, a0, a1, b0, b1 = best
    c, ha, hb = u * (a0 + a1) / 2 + w * (b0 + b1) / 2, (a1 - a0) / 2, (b1 - b0) / 2
    return (c, u, ha, hb) if ha >= hb else (c, w, hb, ha)


def split(tmp):
    index = json.load(open(tmp + "/tris.json"))
    raw = np.memmap(tmp + "/tris.bin", dtype="u1", mode="r")
    rows, tris = [], []
    for mi, (path, surface, shader, off, nv, ni, _) in enumerate(index):
        if SKIP.search(path):
            continue
        v = np.frombuffer(raw[off:off + nv * 12], "f4").reshape(-1, 3).astype("f8")
        ix = np.frombuffer(raw[off + nv * 12:off + nv * 12 + ni * 4], "i4").reshape(-1, 3)
        w = np.unique(np.round(v * 200).astype("i8"), axis=0, return_inverse=True)[1].ravel()
        t, n = w[ix], w.max() + 1
        k, lab = connected_components(coo_matrix((np.ones(len(t) * 2), (np.r_[t[:, 0], t[:, 1]], np.r_[t[:, 1], t[:, 2]])), shape=(n, n)), directed=False)
        of = lab[w]
        lo, hi = np.full((k, 3), 1e9), np.full((k, 3), -1e9)
        np.minimum.at(lo, of, v)
        np.maximum.at(hi, of, v)
        d = hi - lo
        wide = np.maximum(d[:, 0], d[:, 2])
        ok = (d[:, 1] > 0.5) & (wide > 0.05) & (wide < 40)
        if not ok.any():
            continue
        tl = of[ix[:, 0]]
        order = np.argsort(tl, kind="stable")
        start = np.searchsorted(tl[order], np.arange(k + 1))
        for c in np.where(ok)[0]:
            f = v[ix[order[start[c]:start[c + 1]]]]
            if not len(f):
                continue
            m, u, ha, hb = footprint(np.unique(np.round(f.reshape(-1, 3)[:, [0, 2]], 3), axis=0))
            o = f[0, 0]
            vol = abs(np.einsum("ij,ij->", f[:, 0] - o, np.cross(f[:, 1] - o, f[:, 2] - o)) / 6)
            fill = vol / max(4 * max(ha, 0.005) * max(hb, 0.005) * d[c, 1], 1e-9)
            rows.append([mi, m[0], m[1], u[0], u[1], ha, hb, lo[c, 1], hi[c, 1], fill, len(f)])
            tris.append(f)
    return index, np.array(rows), tris


def choose(rows, probe):
    ha, hb, lo, hi, fill, nt = rows[:, 5], rows[:, 6], rows[:, 7], rows[:, 8], rows[:, 9], rows[:, 10]
    floor, cover = probe[:, 0], probe[:, 1]
    long, thin, top, tall = ha * 2, hb * 2, hi - floor, hi - np.maximum(lo, floor)
    open_ = (cover >= 0) & (cover < 0.7)
    post = open_ & (long < 0.5) & (tall >= 1.4) & (top >= (np.where(long < 0.055, 1.6, 1.5))) & (lo < floor + 0.7)
    fence = (top < 1.45) & (long > 1.5) & (thin < 0.3)
    door = (long > 0.55) & (long < 1.5) & (thin < 0.12) & (tall > 1.8) & (tall < 2.8) & (lo < floor + 0.25)
    block = open_ & ~post & (thin >= 0.3) & (top > 0.6)
    panel = open_ & ~post & ~block & (long >= 0.4) & ~fence & ~door & ((long >= 0.55) | (top >= 1.6)) & ~((top < 1.4) & (thin < 0.06))
    return dict(cot=post, khoi=block, tam=panel)


def samples(paths):
    """Điểm cách nhau 0,25 m dọc mọi lối đi khai báo trong walk_paths."""
    out = []
    for p in paths:
        p = np.array(p, "f8")
        for a, b in zip(p[:-1], p[1:]):
            n = max(1, int(np.ceil(np.linalg.norm(b - a) / 0.25)))
            out.append(a + (b - a) * (np.arange(n + 1) / n)[:, None])
    return np.concatenate(out)


def crosses(pts, row, f, exact):
    """Lối đi có chạy xuyên qua khối không (người rộng 0,32 m, từ bậc 0,35 m tới đầu)."""
    x, z, ux, uz, ha, hb, lo, hi = row[1:9]
    d = pts[:, [0, 2]] - [x, z]
    near = (np.abs(d @ [ux, uz]) < ha + 0.33) & (np.abs(d @ [-uz, ux]) < hb + 0.33) & (pts[:, 1] + 0.35 < hi) & (pts[:, 1] + 1.6 > lo)
    if not exact or not near.any():
        return near.any()
    for p in pts[near]: # khối lõm: xét từng tam giác ở tầm thân người
        t = f[(f[:, :, 1].max(1) > p[1] + 0.35) & (f[:, :, 1].min(1) < p[1] + 1.6)][:, :, [0, 2]]
        a, b = t.reshape(-1, 2), np.roll(t, -1, 1).reshape(-1, 2)
        e = b - a
        k = np.clip(((p[[0, 2]] - a) * e).sum(1) / np.maximum((e * e).sum(1), 1e-9), 0, 1)
        if len(a) and (np.hypot(*(a + e * k[:, None] - p[[0, 2]]).T) < 0.33).any():
            return True
    return False


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--godot", default="godot")

    a = ap.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        def run(script):
            r = subprocess.run([a.godot, "--headless", "--path", GODOT_DIR, "-s", "res://tools/solids/" + script, "--", "--no-solids", "--no-animals", "--new-bag", "--dir=" + tmp], capture_output=True, text=True)
            if "SCRIPT ERROR" in r.stdout + r.stderr:
                raise SystemExit(r.stdout[-3000:] + r.stderr[-3000:])
        run("dump.gd")
        index, rows, tris = split(tmp)
        pts = samples(json.load(open(tmp + "/paths.json")))
        rows.astype("f8").tofile(tmp + "/cand.f64")
        run("probe.gd")
        probe = np.fromfile(tmp + "/keep.f32", "f4").reshape(-1, 2)
    kinds = choose(rows, probe)
    out = collections.OrderedDict()
    seen = set()
    dropped = []
    for i in np.where(np.logical_or.reduce(list(kinds.values())))[0]:
        mi, x, z, ux, uz, ha, hb, lo, hi, fill, nt = rows[i]
        path, surface, _, _, nv, _, box = index[int(mi)]
        m = out.setdefault((path, surface), {"path": path, "surface": surface, "verts": nv, "box": [round(q, 2) for q in box]})
        floor = float(probe[i, 0])
        # Khối lõm, dốc nghiêng hoặc rất rộng: hộp bao sẽ bịt cả chỗ trống, nên dùng đúng tam giác (phần dưới 3 m).
        exact = (fill < 0.6 and nt > 2 and ha > 0.5) or (fill < 0.85 and ha > 0.9 and hi - lo > 0.6) or ha > 9
        if ha > 0.5 and crosses(pts, rows[i], tris[i], exact):
            dropped.append("%s (%.1f, %.1f)" % (path, x, z))
            continue
        if exact:
            f = tris[i]
            f = f[(f[:, :, 1].min(1) < floor + 3.0) & (f[:, :, 1].max(1) > floor + 0.1)]
            if len(f):
                m.setdefault("tris", []).extend(np.round(f.reshape(-1), 2).tolist())
            continue
        key = tuple(np.round([x, z, ha, hb], 1))
        if key in seen: # nhiều lớp vẽ chồng lên cùng một chỗ
            continue
        seen.add(key)
        m.setdefault("boxes", []).append([round(float(q), 3) for q in (x, z, np.arctan2(-uz, ux), max(ha, 0.03), max(hb, 0.03), max(lo, floor - 0.3), min(hi, floor + 4.0))])
    meshes = [m for m in out.values() if "boxes" in m or "tris" in m]
    print("Bỏ %d khối cắt ngang lối đi: %s" % (len(dropped), "; ".join(dropped)))
    path = os.path.join(GODOT_DIR, "data", "solids.json")
    with open(path, "w") as f:
        f.write('{"note": "tools/solids.py sinh ra, đừng sửa tay", "meshes": [\n' + ",\n".join(json.dumps(m, ensure_ascii=False, separators=(",", ":")) for m in meshes) + "\n]}\n")
    print("%d lưới, %d hộp, %d tam giác; %s; %.0f KB" % (len(meshes), sum(len(m.get("boxes", [])) for m in meshes), sum(len(m.get("tris", [])) for m in meshes) // 9,
          ", ".join("%s %d" % (k, v.sum()) for k, v in kinds.items()), os.path.getsize(path) / 1024))


if __name__ == "__main__":
    main()
