"""Bám theo cơ thể: chuyển độ dời của từng nét và trọng số xương từ da sang tóc, quần áo, phụ kiện mềm."""
import numpy as np
from scipy.spatial import cKDTree
from kit import *
import make_base as MB

class Person:
    def __init__(self, sex):
        self.sex = sex
        self.g, self.sh, self.under = MB.prepare(sex)
        self.raw, self.rsh = MB.PEOPLE[sex]
        self.J = joints(self.raw)
        self.j = {b: self.J[i] for i, b in enumerate(BONES)}
        self.n = normals(self.g, MB.FACES)
        self.used = np.zeros(NB, bool)
        ok = ~MB.inner
        for f, k in zip(MB.FACES, ok):
            if k:
                self.used[f] = True
        self.idx = np.flatnonzero(self.used)
        self.tree = cKDTree(self.g[self.idx])
        self.top = self.g[:NB, 1].max()
        self.tri = np.array([(f[0], f[i], f[i + 1]) for f, k in zip(MB.FACES, ok) if k for i in range(1, len(f) - 1)])
        a, b, c = (self.g[self.tri[:, i]] for i in range(3))
        self.area = np.linalg.norm(np.cross(b - a, c - a), axis=1) / 2

    def points(self, n, sel=None, seed=0):  # rải điểm đều trên da: vị trí, pháp tuyến
        rng = np.random.default_rng(seed)
        w = self.area * (sel if sel is not None else 1)
        t = rng.choice(len(self.tri), n, p=w / w.sum())
        u, v = rng.random(n), rng.random(n)
        u, v = np.where(u + v > 1, 1 - u, u), np.where(u + v > 1, 1 - v, v)
        T = self.tri[t]
        p = self.g[T[:, 0]] * (1 - u - v)[:, None] + self.g[T[:, 1]] * u[:, None] + self.g[T[:, 2]] * v[:, None]
        m = self.n[T[:, 0]] * (1 - u - v)[:, None] + self.n[T[:, 1]] * u[:, None] + self.n[T[:, 2]] * v[:, None]
        return p, m / np.linalg.norm(m, axis=1, keepdims=True)

    def link(self, p, k=10, soft=.012, among=None):  # mỗi điểm bám k đỉnh da gần nhất
        if among is None:
            tr, idx = self.tree, self.idx
        else:
            idx = np.flatnonzero(self.used & among[:NB])
            tr = cKDTree(self.g[idx])
        d, i = tr.query(p, k=k)
        w = 1 / (d - d[:, :1] + soft) ** 2
        return idx[i], (w / w.sum(1, keepdims=True)).astype(np.float32)

    def shapes(self, link, floor=3e-4, only=None):
        i, w = link
        out = {}
        for k, d in self.sh.items():
            if only and k not in only:
                continue
            m = (d[i] * w[..., None]).sum(1)
            m[np.abs(m) < 2e-5] = 0
            if np.abs(m).max() > floor:
                out[k] = m.astype(np.float32)
        return out

    def bones(self, link):
        i, w = link
        return (BW[i] * w[..., None]).sum(1)
