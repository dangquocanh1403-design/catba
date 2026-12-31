"""Bước 1: xuất tọa độ người nam, người nữ và mọi nét chỉnh ra một file .npz (chạy bằng bpy + tiện ích MPFB, CC0).
    python3 dump_body.py --out=<body.npz>"""
import bpy, addon_utils, sys, os, gzip, importlib, copy
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import shapes as S
ARG = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--"))
addon_utils.enable("bl_ext.user_default.mpfb", default_set=True)
P = "bl_ext.user_default.mpfb.services."
HS = importlib.import_module(P + "humanservice").HumanService
TS = importlib.import_module(P + "targetservice").TargetService
DATA = os.path.join(os.path.dirname(importlib.import_module(P + "targetservice").__file__), "..", "data")
RACE = {"asian": .85, "caucasian": .1, "african": .05}
BASE = {
    # nam: giữ đúng dáng của characters/player.glb để động tác cũ khớp
    "nam": dict(gender=1.0, age=.5, muscle=.62, weight=.47, proportions=.8, height=.57, cupsize=.5, firmness=.5, race=RACE),
    "nu": dict(gender=0.0, age=.5, muscle=.52, weight=.44, proportions=.85, height=.56, cupsize=.5, firmness=.65, race=RACE)}
EYES = {f"eyes/{s}-eye-height{i}-incr": .4 for s in "lr" for i in (1, 2, 3)}
FIX = {"nam": {**EYES, "eyebrows/eyebrows-angle-up": .4, "eyebrows/eyebrows-trans-up": .35, "mouth/mouth-angles-up": .3, "head/head-oval": .35, "torso/measure-shoulder-dist-decr": .6},
       "nu": {**{k: .5 for k in EYES}, "eyebrows/eyebrows-trans-up": .3, "mouth/mouth-angles-up": .35, "head/head-oval": .5, "chin/chin-width-decr": .25,
              "nose/nose-scale-horiz-decr": .2, "chin/chin-triangle": .2}}

def target(name):
    d = np.zeros((N, 3), np.float32)
    with gzip.open(os.path.join(DATA, "targets", name + ".target.gz"), "rt") as f:
        for l in f:
            p = l.split()
            if len(p) == 4 and p[0] != "#":
                x, y, z = map(float, p[1:])
                d[int(p[0])] = (x * .1, y * .1, z * .1)  # MakeHuman: dm, Y hướng lên, Z ra trước = cùng hệ với glTF
    return d

def coords(macro):
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    b = HS.create_human(macro_detail_dict=macro, feet_on_ground=False)
    TS.reapply_macro_details(b) if False else None
    bpy.context.view_layer.update()
    base = np.empty(len(b.data.vertices) * 3, np.float32)
    b.data.vertices.foreach_get("co", base)
    out = base.reshape(-1, 3).copy()
    if b.data.shape_keys:
        for k in b.data.shape_keys.key_blocks[1:]:
            c = np.empty(len(k.data) * 3, np.float32)
            k.data.foreach_get("co", c)
            out += (c.reshape(-1, 3) - base.reshape(-1, 3)) * k.value
    return np.stack([out[:, 0], out[:, 2], -out[:, 1]], 1)  # Blender -> Y hướng lên

res = {}
for sex, m in BASE.items():
    b0 = coords(m)
    N = len(b0)
    ref = b0 + sum(target(t) * w for t, w in FIX[sex].items())
    res[f"{sex}/goc"] = ref
    for n, (ax, lo, hi) in S.MACRO.items():
        for sg, v in (("-", lo), ("+", hi)):
            if v is None or (n == "vong_mot" and sex == "nam"):
                continue
            mm = copy.deepcopy(m)
            if ax == "race":
                mm["race"] = {k: (.9 if k == v else .05) for k in RACE}
            elif ax == "height":
                mm["height"] = m["height"] + v
            else:
                mm[ax] = v
            res[f"{sex}/{n}{sg}"] = coords(mm) - b0
for n, (a, b) in {**S.FACE, **S.LIVE, **S.BODY}.items():
    for sg, ts in (("-", a), ("+", b)):
        if ts:
            res[f"chung/{n}{sg}"] = sum(target(t) * w for t, w in ts.items())
np.savez_compressed(ARG["out"], **res)
for sex in BASE:
    p = res[f"{sex}/goc"][:13380]
    print(sex, "cao", np.ptp(p[:, 1]).round(3), {k: float(np.ptp((p + v[:13380])[:, 1]).round(3)) for k, v in res.items() if k.startswith(sex + "/ch")})
print(len(res), "nét")
