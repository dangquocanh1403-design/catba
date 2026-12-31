"""Cho vải rủ trên người bằng bộ mô phỏng vải của Blender (bpy). Chạy như tiến trình riêng: python3 sim.py vao.npz ra.npz
vào: v, quads/tris (f: N x 4, -1 nếu tam giác), pin (0..1), bv, bt (thân người), tham số kw (json)."""
import sys, json
import numpy as np

def main(inp, out):
    import bpy
    z = np.load(inp)
    kw = json.loads(str(z["kw"]))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    K = kw.get("phong", 1.0)
    conv = lambda v: np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1) * K  # Blender: z hướng lên
    def mesh(n, v, f):
        m = bpy.data.meshes.new(n)
        m.from_pydata(conv(v).tolist(), [], [[int(i) for i in q if i >= 0] for q in f])
        o = bpy.data.objects.new(n, m)
        sc.collection.objects.link(o)
        return o
    body = mesh("than", z["bv"], z["bt"])
    c = body.modifiers.new("c", "COLLISION")
    body.collision.thickness_outer = kw.get("day", .004)
    body.collision.cloth_friction = kw.get("ma_sat", 6)
    o = mesh("vai", z["v"], z["f"])
    g = o.vertex_groups.new(name="pin")
    for i, w in enumerate(z["pin"]):
        if w > 0:
            g.add([i], float(w), "REPLACE")
    md = o.modifiers.new("vai", "CLOTH")
    s = md.settings
    s.quality = kw.get("buoc", 6)
    s.mass = kw.get("nang", .25)
    s.tension_stiffness = s.compression_stiffness = kw.get("cung", 12)
    s.shear_stiffness = kw.get("cat", 4)
    s.bending_stiffness = kw.get("uon", .12)
    s.tension_damping = s.compression_damping = s.shear_damping = 5
    s.air_damping = 2
    if (z["pin"] > 0).any():
        s.vertex_group_mass = "pin"
        s.pin_stiffness = kw.get("giu", 1)
    s.shrink_min = -kw.get("rong", .04)
    cs = md.collision_settings
    cs.use_collision = True
    cs.collision_quality = 3
    cs.distance_min = kw.get("cach", .003)
    cs.use_self_collision = bool(kw.get("tu_cham", 0))
    cs.self_distance_min = .002
    n = kw.get("khung", 40)
    sc.frame_end = n
    md.point_cache.frame_end = n
    s.effector_weights.gravity = kw.get("luc", 1.0)
    for f in range(1, n + 1):
        sc.frame_set(f)
    ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    q = np.zeros(len(ev.vertices) * 3, np.float32)
    ev.vertices.foreach_get("co", q)
    q = q.reshape(-1, 3) / K
    np.savez(out, v=np.stack([q[:, 0], q[:, 2], -q[:, 1]], 1))

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
