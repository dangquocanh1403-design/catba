"""Khối dựng tay cho phụ kiện, chi tiết quần áo: ống, vòng, khối tròn xoay, hộp bo, mắt xích, dải ôm người. Đơn vị m."""
import numpy as np
unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)

def hexc(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)

class Solid:
    """Gom nhiều khối; mỗi khối thuộc một vật liệu, có màu đỉnh."""
    def __init__(self):
        self.p = []  # (mat, pos, nrm, uv, tri, col, group)

    def add(self, mat, pos, tri, uv=None, col="ffffff", nrm=None, group=0, smooth=True):
        pos, tri = np.asarray(pos, np.float64), np.asarray(tri, int)
        if nrm is None:
            if smooth:
                n = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])
                nrm = np.zeros_like(pos)
                for k in range(3):
                    np.add.at(nrm, tri[:, k], n)
                nrm = unit(nrm)
            else:
                n = unit(np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]]))
                uv = uv[tri].reshape(-1, 2) if uv is not None else None
                pos, nrm = pos[tri].reshape(-1, 3), np.repeat(n, 3, 0)
                tri = np.arange(len(pos)).reshape(-1, 3)
        if uv is None:
            uv = np.stack([pos[:, 0] + pos[:, 2], pos[:, 1]], 1)
        c = np.tile(hexc(col), (len(pos), 1)) if isinstance(col, str) else np.asarray(col)
        self.p.append((mat, pos, nrm, np.asarray(uv, float), tri, c, group))
        return self

    def grid(self, mat, G, closed_u=False, closed_v=False, flip=False, **kw):
        """G: (U, V, 3) lưới điểm."""
        U, V = G.shape[:2]
        if closed_u:
            G = np.concatenate([G, G[:1]]); U += 1
        if closed_v:
            G = np.concatenate([G, G[:, :1]], 1); V += 1
        du = np.concatenate([np.zeros((1, V)), np.cumsum(np.linalg.norm(np.diff(G, axis=0), axis=2), 0)])
        dv = np.concatenate([np.zeros((U, 1)), np.cumsum(np.linalg.norm(np.diff(G, axis=1), axis=2), 1)], 1)
        i = (np.arange(U - 1)[:, None] * V + np.arange(V - 1)[None]).ravel()
        t = np.concatenate([np.stack([i, i + V, i + 1], 1), np.stack([i + 1, i + V, i + V + 1], 1)])
        if flip:
            t = t[:, ::-1]
        # pháp tuyến theo lưới, nối liền ở mép khép kín
        a = np.gradient(G, axis=0); b = np.gradient(G, axis=1)
        if closed_u:
            a[0] = a[-1] = G[1] - G[-2]
        if closed_v:
            b[:, 0] = b[:, -1] = G[:, 1] - G[:, -2]
        n = np.cross(a, b)
        bad = np.linalg.norm(n, axis=2) < 1e-14
        if bad.any():  # cực: lấy hàng kế bên
            for u in (0, U - 1):
                if bad[u].any():
                    n[u] = n[1 if u == 0 else U - 2].mean(0)
            for v in (0, V - 1):
                if bad[:, v].any():
                    n[:, v] = n[:, 1 if v == 0 else V - 2].mean(0)
        n = unit(n) * (-1 if flip else 1)
        kw.setdefault("uv", np.stack([du, dv], -1).reshape(-1, 2))
        return self.add(mat, G.reshape(-1, 3), t, nrm=n.reshape(-1, 3), **kw)

    def tube(self, mat, path, r, n=8, closed=False, sq=1.0, up=None, caps=True, **kw):
        """Ống quanh đường path; sq: bẹp theo hướng `up`."""
        path = np.asarray(path, float)
        T = unit(np.gradient(path, axis=0)) if not closed else unit(np.roll(path, -1, 0) - np.roll(path, 1, 0))
        if up is None:
            u = np.zeros_like(path)
            a = np.array([0, 1, 0.]) if abs(T[0][1]) < .9 else np.array([1., 0, 0])
            for i in range(len(path)):
                a = unit(a - T[i] * (a @ T[i])); u[i] = a
        else:
            u = unit(np.asarray(up) - T * (np.asarray(up) * T).sum(1, keepdims=True))
        s = np.cross(T, u)
        a = np.linspace(0, 2 * np.pi, n, endpoint=False)
        r = np.broadcast_to(r, len(path))[:, None, None]
        G = path[:, None] + (u[:, None] * np.cos(a)[None, :, None] * sq + s[:, None] * np.sin(a)[None, :, None]) * r
        self.grid(mat, G, closed_u=closed, closed_v=True, flip=False, **kw)
        if caps and not closed:
            for e, f in ((0, True), (-1, False)):
                self.disc(mat, G[e], T[e] * (1 if e else -1), **kw)
        return self

    def disc(self, mat, ring, nrm, **kw):  # nắp phẳng
        kw.pop("uv", None)
        c = ring.mean(0)
        P = np.concatenate([c[None], ring])
        n = len(ring)
        t = np.array([(0, 1 + i, 1 + (i + 1) % n) for i in range(n)])
        g = np.cross(P[t[0, 1]] - P[0], P[t[0, 2]] - P[0])
        if g @ nrm < 0:
            t = t[:, ::-1]
        return self.add(mat, P, t, nrm=np.tile(unit(nrm), (n + 1, 1)), **kw)

    def lathe(self, mat, prof, at, axis, n=24, ref=None, **kw):
        """prof: [(bán kính, cao dọc trục)] từ dưới lên, mặt ngoài hướng ra."""
        ax = unit(np.array(axis, float))
        u = unit(np.cross(ax, [0, 0, 1.] if abs(ax[2]) < .9 else [1., 0, 0])) if ref is None else unit(ref - ax * (np.asarray(ref) @ ax))
        v = np.cross(ax, u)
        a = np.linspace(0, 2 * np.pi, n, endpoint=False)
        d = u * np.cos(a)[:, None] + v * np.sin(a)[:, None]
        p = np.asarray(prof, float)
        G = np.asarray(at) + d[:, None] * p[None, :, :1] + ax * p[None, :, 1:]
        return self.grid(mat, G, closed_u=True, **kw)

    def ball(self, mat, at, r, n=12, sc=(1, 1, 1), **kw):
        a = np.linspace(-np.pi / 2, np.pi / 2, n // 2 + 1)
        b = np.linspace(0, 2 * np.pi, n, endpoint=False)
        G = np.stack([np.cos(a)[None] * np.cos(b)[:, None], np.tile(np.sin(a), (n, 1)), -np.cos(a)[None] * np.sin(b)[:, None]], -1) * r * np.array(sc) + np.asarray(at)
        return self.grid(mat, G, closed_u=True, **kw)

    def box(self, mat, at, size, R=np.eye(3), bevel=.15, **kw):
        """Hộp bo cạnh: R cột = trục của hộp."""
        s = np.array(size, float) / 2
        b = min(s) * 2 * bevel
        P, T, N = [], [], []
        for ax in range(3):
            for sg in (1, -1):
                u, v = (ax + 1) % 3, (ax + 2) % 3
                q = np.zeros((4, 3))
                q[:, ax] = sg * s[ax]
                q[:, u] = np.array([-1, 1, 1, -1]) * (s[u] - b)
                q[:, v] = np.array([-1, -1, 1, 1]) * (s[v] - b)
                n = np.zeros(3); n[ax] = sg
                k = len(P) * 4
                P.append(q); N.append(np.tile(n, (4, 1)))
                T += [(k, k + 1, k + 2), (k, k + 2, k + 3)] if sg > 0 else [(k, k + 2, k + 1), (k, k + 3, k + 2)]
        P0, N0 = np.concatenate(P), np.concatenate(N)
        # cạnh vát, góc: nối các mặt bằng bao lồi
        from scipy.spatial import ConvexHull
        h = ConvexHull(P0)
        have = {tuple(sorted(t)) for t in T}
        cen = P0.mean(0)
        for f, e in zip(h.simplices, h.equations):
            if max(abs(e[:3])) > .999:
                continue
            a, c, d = P0[f]
            if np.cross(c - a, d - a) @ e[:3] < 0:
                f = f[::-1]
            T.append(tuple(f))
        return self.add(mat, P0 @ R.T + np.asarray(at), np.array(T), nrm=N0 @ R.T, uv=np.stack([P0[:, 0] + P0[:, 2], P0[:, 1]], 1), **kw)

    def ribbon(self, mat, path, out, width, thick, closed=True, edge=.25, **kw):
        """Dải dẹt (dây đeo, quai, cạp): tiết diện chữ nhật bo, `out` là hướng ra ngoài."""
        path = np.asarray(path, float)
        T = unit(np.roll(path, -1, 0) - np.roll(path, 1, 0)) if closed else unit(np.gradient(path, axis=0))
        o = unit(out - T * (out * T).sum(1, keepdims=True))
        s = np.cross(T, o)
        w = np.broadcast_to(width, len(path))[:, None, None] / 2
        h = np.broadcast_to(thick, len(path))[:, None, None]
        c = np.array([(-1, 0), (-1, .7), (-1 + edge * .5, 1), (0, 1.12), (1 - edge * .5, 1), (1, .7), (1, 0)])
        G = path[:, None] + s[:, None] * c[None, :, :1] * w + o[:, None] * c[None, :, 1:] * h
        self.grid(mat, G, closed_u=closed, flip=True, **kw)
        return self

    def chain(self, mat, path, link, wire, closed=True, flat=False, n=9, m=5, **kw):
        """Dây xích: mắt xích bầu dục xoay xen kẽ 90 độ. link: dài một mắt."""
        path = np.asarray(path, float)
        if closed:
            path = np.concatenate([path, path[:1]])
        arc = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
        N = max(int(arc[-1] / (link * .74)), 2)
        if N % 2 and closed:
            N += 1
        s = np.linspace(0, arc[-1], N, endpoint=not closed)
        P = np.stack([np.interp(s, arc, path[:, k]) for k in range(3)], 1)
        T = unit(np.stack([np.interp(s + 1e-3, arc, path[:, k]) - np.interp(s - 1e-3, arc, path[:, k]) for k in range(3)], 1))
        up = kw.pop("up", None)
        for i in range(N):
            u0 = np.array([0, 1, 0.]) if up is None else up[int(i * len(up) / N) % len(up)]
            if abs(u0 @ T[i]) > .95:
                u0 = np.array([0, 0, 1.])
            u = unit(np.cross(T[i], u0)); v = np.cross(u, T[i])
            if i % 2 and not flat:
                u, v = v, -u
            elif flat:
                u, v = u * np.cos(.5) + v * np.sin(.5), v * np.cos(.5) - u * np.sin(.5)
            a = np.linspace(0, 2 * np.pi, n, endpoint=False)
            ring = P[i] + T[i] * (np.cos(a) * link * .5)[:, None] + u * (np.sin(a) * link * .36)[:, None]
            self.tube(mat, ring, wire, m, closed=True, up=np.tile(v, (n, 1)), **kw)
        return self

    def surfaces(self, weights):
        """Ghép theo vật liệu thành surface cho write_glb. weights(pos, group) -> trọng số xương."""
        out = []
        for mat in dict.fromkeys(x[0] for x in self.p):
            P, N, U, T, C, G, k = [], [], [], [], [], [], 0
            for m, p, n, u, t, c, g in self.p:
                if m == mat:
                    P.append(p); N.append(n); U.append(u); T.append(t + k); C.append(c); G.append(np.full(len(p), g))
                    k += len(p)
            P = np.concatenate(P).astype(np.float32)
            out.append(dict(mat=mat, pos=P, nrm=np.concatenate(N).astype(np.float32), uv=np.concatenate(U).astype(np.float32), tri=np.concatenate(T).astype(np.uint32),
                            col=np.concatenate([np.concatenate(C), np.ones((len(P), 1))], 1), grp=np.concatenate(G), w=weights(P, np.concatenate(G))))
        return out

def resample(path, n, closed=True):
    p = np.concatenate([path, path[:1]]) if closed else path
    arc = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    s = np.linspace(0, arc[-1], n, endpoint=not closed)
    return np.stack([np.interp(s, arc, p[:, k]) for k in range(3)], 1)

def hull_loop(pts, origin, normal, off=0.0, n=64, thick=.008, soft=2):
    """Vòng ôm sát tiết diện của đám điểm `pts` tại mặt phẳng (origin, normal), căng như dây (bao lồi). Trả về (đường, hướng ra ngoài)."""
    from scipy.spatial import ConvexHull
    nn = unit(np.array(normal, float))
    d = (pts - origin) @ nn
    q = pts[np.abs(d) < thick]
    e1 = unit(np.cross(nn, [0, 1, 0.] if abs(nn[1]) < .9 else [1., 0, 0])); e2 = np.cross(nn, e1)
    uv = np.stack([(q - origin) @ e1, (q - origin) @ e2], 1)
    h = uv[ConvexHull(uv).vertices]
    h3 = resample(np.concatenate([h, np.zeros((len(h), 1))], 1), n)[:, :2]
    for _ in range(soft):
        h3 = h3 * .5 + (np.roll(h3, 1, 0) + np.roll(h3, -1, 0)) * .25
    t = np.roll(h3, -1, 0) - np.roll(h3, 1, 0)
    o = unit(np.stack([t[:, 1], -t[:, 0]], 1))
    if ((h3 - h3.mean(0)) * o).sum(1).mean() < 0:
        o = -o
    h3 = h3 + o * off
    P = origin + h3[:, :1] * e1 + h3[:, 1:] * e2
    return P, o[:, :1] * e1 + o[:, 1:] * e2
