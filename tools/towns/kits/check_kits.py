"""Stage 2.47: is every building whole? Each of a culture's buildings is put together from its floors, roof and door, and looked at from 45 sides:
  LOOSE    parts that touch nothing on the way to the ground          FLICKER  faces that lie in one another and can be seen
  OPEN     places where one sees the back of a face, that is through it, into or out of the building (a side that was left out, a gable that is missing)
  HOLE     from inside a storey, upward: sky through the roof         BURIED   windows and doors that hardly show from any side        DOOR  something stands in the doorway
    python3 check_kits.py [cultures...] [--only=name] [--json=out.json]"""
import os, sys, json, ctypes, subprocess, math, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..', 'things')); import check_shapes as K
from check_shapes import C, F, I
SO = '/tmp/look_%d.so' % int(os.path.getmtime(os.path.join(HERE, 'look.c')))
if not os.path.exists(SO): subprocess.check_call(['gcc', '-O3', '-march=native', '-ffast-math', '-shared', '-fPIC', '-o', SO, os.path.join(HERE, 'look.c'), '-lm'])
L = ctypes.CDLL(SO); B8 = ctypes.POINTER(ctypes.c_ubyte); L.view.argtypes = [F, ctypes.c_int, F, ctypes.c_float, ctypes.c_float, ctypes.c_int, I, I, I, B8, F, F]; L.rays.argtypes = [F, ctypes.c_int, F, F, ctypes.c_int, I, F, B8]
G = os.path.join(HERE, '..', '..', '..', 'godot'); PARTS = ['_L%d' % i for i in range(9)] + ['_Roof', '_Door']; p = lambda a, t: a.ctypes.data_as(t)
DIRS = [(a * 30 + (15 if e % 2 else 0), el) for e, el in enumerate((-28, 4, 24, 50)) for a in range(12)] + [(10, 88)]


def whole(key):
    """-> {building: (meta, names of materials, tris, material of each, part of each)}"""
    D = json.load(open(os.path.join(G, 'data', 'town_kits', key + '.json')))['buildings']; M = dict(K.glb(os.path.join(G, 'assets', 'towns', 'cultures', key + '.glb'))); out = {}
    for n, m in D.items():
        T = []; ma = []; pa = []; names = []
        for q in PARTS:
            for mat, t in M.get(n + q, []):
                if mat not in names: names.append(mat)
                T.append(t); ma += [names.index(mat)] * len(t); pa += [q[1:]] * len(t)
        if not T: print('!!', n, 'has no model'); continue
        T = np.concatenate(T).astype(np.float32); a = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1) > 1e-7; out[n] = (m, names, np.ascontiguousarray(T[a]), np.array(ma)[a], np.array(pa)[a])
    return out


def heap(P, by=.6):
    """Points gathered into places."""
    left = np.arange(len(P)); out = []
    while len(left): c = P[left[0]]; near = np.linalg.norm(P[left] - c, axis=1) < by; g = left[near]; out.append(g); left = left[~near]
    return out


def look(b, deep=True):
    m, names, T, ma, pa = b; R = {}; w = K.parts(T); o = np.argsort(w, kind='stable'); T = np.ascontiguousarray(T[o]); w = w[o]; ma = ma[o]; pa = pa[o]; c = int(w[-1]) + 1; at = np.searchsorted(w, np.arange(c + 1)).astype(np.int32); n = len(T); wh = lambda i: '%s/%s' % (pa[i], names[ma[i]]); r2 = lambda v: [round(float(x), 2) for x in v]
    # loose
    D = np.zeros((c, c), np.float32); C.apart(p(T, F), p(at, I), c, 2.0, p(D, F)); lo = np.array([T[at[i]:at[i + 1]].min((0, 1)) for i in range(c)]); hi = np.array([T[at[i]:at[i + 1]].max((0, 1)) for i in range(c)]); on = lo[:, 1] < max(.06, float(lo[:, 1].min()) + .05)
    while True:
        new = on | (D[:, on] < .015).any(1)
        if (new == on).all(): break
        on = new
    off = np.where(~on)[0]; seen = set(); R['loose'] = []
    for i in off:
        if i in seen: continue
        g = {i}; st = [i]
        while st: j = st.pop(); [(g.add(k), st.append(k)) for k in off if k not in g and D[j, k] < .015]
        seen |= g; q = sorted(g); R['loose'].append((round(float(D[np.ix_(q, np.where(on)[0])].min()), 3), len(q), wh(at[q[0]]), r2((lo[q].min(0) + hi[q].max(0)) / 2), r2(hi[q].max(0) - lo[q].min(0))))
    R['loose'].sort(reverse=True)
    # flicker
    buf = np.zeros(3 * 4000, np.float32); k = C.doubled(p(T, F), n, .0035, .0006, p(buf, F), 4000); q = buf[:3 * k].reshape(-1, 3); R['flicker'] = (round(float(q[:, 2].sum()), 3), [(round(float(q[i, 2]), 3), wh(int(q[i, 0])), wh(int(q[i, 1])), r2(T[int(q[i, 0])].mean(0))) for i in np.argsort(-q[:, 2])[:6]]) if k else (0, [])
    # from outside
    px = .05; most = 6000000; who = np.zeros(most, np.int32); back = np.zeros(most, np.uint8); Z = np.zeros(most, np.float32); see = np.zeros(n); P = []; Q = []; per = np.zeros((n,)); ang = np.zeros(n, int); span = float((hi.max(0) - lo.min(0)).max()); px = max(px, span / 700)
    low = T[T[:, :, 1].min(1) < .3]; low = low if len(low) else T; gl, gh = low.min((0, 1)), low.max((0, 1))
    for az, el in DIRS:
        a, e = math.radians(az), math.radians(el); d = np.array([math.sin(a) * math.cos(e), -math.sin(e), math.cos(a) * math.cos(e)], np.float32); W = ctypes.c_int(); H = ctypes.c_int(); og = np.zeros(2, np.float32); k = L.view(p(T, F), n, p(d, F), px, .03, most, ctypes.byref(W), ctypes.byref(H), p(who, I), p(back, B8), p(Z, F), p(og, F))
        if not k: continue
        s = who[:k]; f = s >= 0; v = np.bincount(s[f & (back[:k] == 0)], minlength=n) * px * px; see = np.maximum(see, v)
        bb = (back[:k] == 1).reshape(H.value, W.value); er = bb.copy(); er[1:-1, 1:-1] &= bb[:-2, 1:-1] & bb[2:, 1:-1] & bb[1:-1, :-2] & bb[1:-1, 2:]; er[0] = er[-1] = False; er[:, 0] = er[:, -1] = False          # (more than a hair's breadth)
        if er.any() and el < 0:                               # (looking up: not through the ground under her own floor)
            yy, xx = np.nonzero(er); u = np.cross(d, [0, 1, 0]); u /= np.linalg.norm(u); vv = np.cross(u, d); q = u * (og[0] + (xx + .5) * px)[:, None] + vv * (og[1] + (yy + .5) * px)[:, None] + d * Z[:k].reshape(er.shape)[yy, xx][:, None]; g = q - d * (q[:, 1] / d[1])[:, None]; bad = (g[:, 0] > gl[0] - .1) & (g[:, 0] < gh[0] + .1) & (g[:, 2] > gl[2] - .1) & (g[:, 2] < gh[2] + .1); er[yy[bad], xx[bad]] = False
        if er.any(): t, cnt = np.unique(s.reshape(er.shape)[er], return_counts=True); ang[t[cnt * px * px > per[t]]] = az * 1000 + el; per[t] = np.maximum(per[t], cnt * px * px)
    t = np.where(per > .003)[0]; R['open'] = []
    if len(t):
        cen = T[t].mean(1)
        for g in heap(cen, 1.5): i = t[g]; R['open'].append((round(float(per[i].sum()), 3), wh(int(i[np.argmax(per[i])])), r2((cen[g] * per[i][:, None]).sum(0) / per[i].sum()), int(ang[i[np.argmax(per[i])]])))
        R['open'].sort(reverse=True)
    # windows and doors that do not show
    R['buried'] = []
    for i in range(c):
        nm = names[ma[at[i]]]
        if pa[at[i]] == 'Door': continue
        if not any(x in nm for x in ('Glaze', 'Glass', 'Shutter', 'Door', 'Lattice', 'Paper', 'Louver')): continue
        t = T[at[i]:at[i + 1]]; nn = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]) / 2; a = np.linalg.norm(nn, axis=1); big = nn[np.argmax(a)] / a.max(); face = a[(nn @ big) / a > .97].sum()
        if face < .15: continue
        sh = see[at[i]:at[i + 1]].sum()
        if sh < face * .1: R['buried'].append((round(float(sh / face), 2), round(float(face), 2), wh(at[i]), r2(t.mean((0, 1)))))
    q = pa == 'Door'
    if q.any(): bb = T[q]; face = float(np.linalg.norm(np.cross(bb[:, 1] - bb[:, 0], bb[:, 2] - bb[:, 0]), axis=1).sum() / 4); sh = float(see[q].sum()); sh < face * .2 and R['buried'].append((round(sh / face, 2), round(face, 2), 'Door', r2(bb.mean((0, 1)))))
    # from inside, up through the roof
    inn = m.get('inner'); R['hole'] = []
    if inn and m.get('levels') and not (m.get('open') or m.get('solid') or m.get('through') or m.get('type') in ('gate', 'pyramid')):
        top = m['levels'][-2] if len(m['levels']) > 1 else m['levels'][0]; xs = np.linspace(inn[0], inn[2], 7)[1:-1]; ys = np.linspace(inn[1], inn[3], 7)[1:-1]; O = []; Dd = []
        for x in xs:
            for y in ys:
                for a in range(8):
                    for e in (35, 60): O.append((x, top + 1.6, -y)); Dd.append((math.cos(a * .785) * math.cos(math.radians(e)), math.sin(math.radians(e)), math.sin(a * .785) * math.cos(math.radians(e))))
                O.append((x, top + 1.6, -y)); Dd.append((0, 1, 0))
        O = np.array(O, np.float32); Dd = np.array(Dd, np.float32); h = np.zeros(len(O), np.int32); ds = np.zeros(len(O), np.float32); bk = np.zeros(len(O), np.uint8); L.rays(p(T, F), n, p(O, F), p(Dd, F), len(O), p(h, I), p(ds, F), p(bk, B8)); R['hole'] = round(float((h < 0).mean()), 3)
    # the doorway
    R['door'] = []; dr = m.get('door')
    if dr and 'front' in m:
        x, wd, ht = dr[:3]; fr = m['front']; X = [x + wd * k for k in (-.3, 0, .3)]; O = np.array([(a, .5 + y + (m.get('levels') or [0])[0], -(fr - 1.6)) for a in X for y in (.3, .7, 1.0)], np.float32); Dd = np.tile(np.array([0, 0, -1], np.float32), (len(O), 1)); h = np.zeros(len(O), np.int32); ds = np.zeros(len(O), np.float32); bk = np.zeros(len(O), np.uint8); L.rays(p(T, F), n, p(O, F), p(Dd, F), len(O), p(h, I), p(ds, F), p(bk, B8)); z = [(round(float(ds[i]), 2), wh(int(h[i]))) for i in range(len(O)) if h[i] >= 0 and ds[i] < 1.25 and pa[h[i]] != 'Door']; R['door'] = z[:3] if len(z) > 2 else []
    return R


def say(n, R):
    s = []
    f = lambda l, k: ' '.join(k(x) for x in l[:3]) + (' +%d' % (len(l) - 3) if len(l) > 3 else '')
    if R['loose']: s.append('LOOSE ' + f(R['loose'], lambda x: '%.0fmm x%d %s@%s %s' % (x[0] * 1000, x[1], x[2], x[3], x[4])))
    if R['flicker'][0] > .01: s.append('FLICKER %.2fm2 ' % R['flicker'][0] + f(R['flicker'][1], lambda x: '%s|%s@%s' % (x[1], x[2], x[3])))
    if R['open'] and sum(x[0] for x in R['open']) > .02: s.append('OPEN %.2fm2 ' % sum(x[0] for x in R['open']) + f(R['open'], lambda x: '%.2f %s@%s from %d' % x))
    if R['buried']: s.append('BURIED ' + f(R['buried'], lambda x: '%.2f of %.1f %s@%s' % x))
    if R['hole'] and R['hole'] > .01: s.append('HOLE %.2f' % R['hole'])
    if R['door']: s.append('DOOR ' + f(R['door'], lambda x: '%.2f %s' % x))
    return ['%-34s %s' % (n, x) for x in s]


def do(a):
    key, only = a; return key, {n: look(b) for n, b in whole(key).items() if only in n}


if __name__ == '__main__':
    A = dict(a[2:].split('=') if '=' in a else (a[2:], '1') for a in sys.argv[1:] if a[:2] == '--'); keys = [a for a in sys.argv[1:] if a[:2] != '--'] or sorted(f[:-5] for f in os.listdir(os.path.join(G, 'data', 'town_kits'))); from multiprocessing import Pool
    keys = [k for k in keys if os.path.exists(os.path.join(G, 'assets', 'towns', 'cultures', k + '.glb'))]; T = {}
    with Pool(2) as po:
        for k, r in po.imap_unordered(do, [(k, A.get('only', '')) for k in keys], chunksize=1): T[k] = r; [print(l, flush=True) for n in r for l in say(n, r[n])]
    al = [r for k in T.values() for r in k.values()]; print('%d buildings: %d with loose parts, %d flicker, %d open, %d with buried windows, %d with a hole in the roof, %d with a blocked door' % (len(al), sum(bool(r['loose']) for r in al), sum(r['flicker'][0] > .01 for r in al), sum(sum(x[0] for x in r['open']) > .02 for r in al), sum(bool(r['buried']) for r in al), sum(bool(r['hole']) and r['hole'] > .01 for r in al), sum(bool(r['door']) for r in al)))
    if 'json' in A: json.dump(T, open(A['json'], 'w'))
