"""Stage 2.47: a building looked at as a whole once it is drawn (its floors, roof and door together): what is a hand's breadth short of what should carry it is brought to it, and of two faces that lie in one another
the smaller piece's comes forward by a finger. What is further out is a mistake in the drawing (kits/check_kits.py lists it)."""
import os, sys, numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'things'))
import mend_shapes as M


def whole(meshes, far=.16):
    P = []; back = []
    for m in meshes:
        for mat, (p, n, u) in m.t.items():
            q = np.concatenate(p); q = np.stack([q[:, 0], q[:, 2], -q[:, 1]], 1).astype(np.float32); v = np.concatenate([np.round(q * 2000), np.round(np.concatenate(n) * 50)], 1).astype(np.int64); _, one, ix = np.unique(v, axis=0, return_index=True, return_inverse=True); P.append((mat, q[one], ix.reshape(-1))); back.append((m.t[mat], ix.reshape(-1)))          # (corners that are one place on one face are one)
    s = M.Shape(P); was = s.P.copy(); g = s.gather(False, False, far); f = s.part(.0035, .009)
    if not g and not f: return 0, 0
    for i, (e, ix) in enumerate(back):
        by = (s.P - was)[s.off[i]:s.off[i + 1]][ix]; by = np.stack([by[:, 0], -by[:, 2], by[:, 1]], 1).astype(float); k = np.cumsum([0] + [len(a) for a in e[0]]); e[0][:] = [e[0][j] + by[a:b] for j, (a, b) in enumerate(zip(k, k[1:]))]
    return g, f
