"""Lông mày (MakeHuman, CC0): lưới mỏng ôm sát trán, có nét chỉnh như khuôn mặt."""
from bind import *
from PIL import Image
OUT = GODOT + "/characters/hair/brows/"
os.makedirs(OUT, exist_ok=True)
for i in range(1, 13):
    c = Clo(SYS + f"eyebrows/eyebrow{i:03d}/eyebrow{i:03d}.mhclo")
    src = [x for x in os.listdir(c.dir) if x.endswith(".png") and "normal" not in x][0]
    a = np.asarray(Image.open(c.dir + "/" + src).convert("RGBA").resize((512, 512), Image.LANCZOS)).copy()
    a[..., :3] = 128
    a[..., 3] = (255 * (a[..., 3] / 255.) ** .55).astype(np.uint8)  # sợi mày đậm hơn ảnh gốc
    Image.fromarray(a).save(OUT + f"may_{i:02d}.webp", quality=88, exact=True)
    for sex, d in (("nam", "male"), ("nu", "female")):
        raw, sh = MB.PEOPLE[sex]
        vi, ti, tri = split_uv(c.f, c.ft)
        p = c.fit(raw)
        n = normals(p, c.f)
        out = {}
        for k, dl in sh.items():
            q = c.fit(raw + dl) - p
            if np.abs(q).max() > 3e-4:
                out[k] = [(q[vi], None)]
        p = p + n * .0004
        s = write_glb(OUT + f"{d}/may_{i:02d}.glb", joints(raw), [dict(name="long_may", surfaces=[dict(mat="long_may", pos=p[vi], nrm=n[vi], uv=c.vt[ti], tri=tri,
                  w=np.eye(len(BONES), dtype=np.float32)[[BONES.index("head")] * len(vi)], two=True)], shapes=out)])
print("lông mày:", len(vi), "đỉnh", s)
