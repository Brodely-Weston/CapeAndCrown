"""Cape & Crown: people and their clothes for the game (Stage 1.83).

    python tools/people/build_people.py [--only=item,item]        -> godot/data/people/{man,woman,child}.bin

needs numpy, scipy, scikit-image, fast-simplification. Bodies, heads, hair and beards come from shapes.py, garments from wear.py.
Every mesh is made once for the plain build of its kind and carried over to a thin, a stout and a strong one (blend shapes;
heads also to a broad jaw, a big nose, a long face), and is hung on the thirteen bones that scripts/character_rig.gd poses.
A file is a JSON header (its length first, 4 bytes) and one deflated block for each mesh; scripts/people.gd reads them.
"""
import json, os, sys, time, zlib
from concurrent.futures import ProcessPoolExecutor
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wear import *
from faces import EXPR, features, hollow, inside, soften, surface
import style
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'godot', 'data', 'people')
BONES = ['Hips', 'Torso', 'Head', 'ArmL', 'ArmR', 'ForeL', 'ForeR', 'LegL', 'LegR', 'ShinL', 'ShinR', 'FootL', 'FootR',
         'HandL', 'HandR', 'IdxL', 'IdxR', 'Idx2L', 'Idx2R', 'FngL', 'FngR', 'Fng2L', 'Fng2R', 'ThbL', 'ThbR', 'Thb2L', 'Thb2R', 'ToeL', 'ToeR',
         'ShlL', 'ShlR', 'ElbL', 'ElbR', 'ThiL', 'ThiR', 'KneL', 'KneR',                      # Stage 2.43: half way round each of the great joints,
         'CapL', 'CapR', 'SkFL', 'SkFR', 'SkBL', 'SkBR', 'LoFL', 'LoFR', 'LoBL', 'LoBR', 'Nck']      # and what hangs free: a cloak's sides, a skirt before and behind, above and below the knee
HALF = dict(arm=29, fore=31, leg=33, shin=35); CAP, SKF, SKB, LOF, LOB, NECK = 37, 39, 41, 43, 45, 47      # (Stage 2.38: from the wrists and ankles on)
SLOTS = ['skin', 'shirt', 'legs', 'feet', 'body', 'waist', 'over', 'neck', 'head', 'hair', 'beard']
BUILDS = [dict(fat=-1.), dict(fat=1.), dict(fit=1.)]; FACES = [dict(jaw=1.), dict(nose=1.), dict(long=1.)]

def hand_frame(b):
    """The right hand as shapes.hands() has it: the wrist, along the fingers, toward the thumb, out of its back; and its measure."""
    d = unit(b.W - b.E); f = A([0, 1., 0]); f = unit(f - d * (f @ d)); return b.W, d, f, np.cross(d, f), b.g * (.93 if b.kind == 'woman' else 1.03)
def hand_joints(b):
    w, d, f, n, g = hand_frame(b); X = lambda a, c, e=0.: w + (d * a + f * c + n * e) * g
    return dict(IdxR=X(.080, .025), Idx2R=X(.114, .026), FngR=X(.080, -.012), Fng2R=X(.113, -.010), ThbR=X(.030, .028), Thb2R=X(.060, .047, -.008), ToeR=b.An + A([0, .078 * b.g, -.045 * b.g]))
def hand_weights(b, V, W):
    w, d, f, n, g = hand_frame(b)
    for i, sd in ((0, -1), (1, 1)):
        k = V[:, 0] * sd > 0; q = (V[k] * [sd, 1, 1] - w) / g; a, c, e = q @ d, q @ f, q @ n
        hand = step(-.022, .012, a); one = step(.066, .092, a); two = step(.103, .125, a); idx = (c > .0165) & (a > .06)
        # the thumb: what lies nearer its own line than the palm's
        t0, t1, t2 = A([.022, .022]), A([.058, .046]), A([.088, .050]); p = np.stack([a, c], 1)
        far = lambda u, v: (lambda s: np.linalg.norm(p - u - s[:, None] * (v - u), axis=1))(np.clip(((p - u) @ (v - u)) / ((v - u) @ (v - u)), 0, 1))
        th = step(.026, .042, c) * (a < .100); th = np.where(np.minimum(far(t0, t1), far(t1, t2)) < .013, np.maximum(th, step(.022, .034, c)), th) * (np.minimum(far(t0, t1), far(t1, t2)) < .020); tip = step(.052, .068, a)
        th = np.where(idx & (np.minimum(far(t0, t1), far(t1, t2)) > far(A([.078, .024]), A([.144, .026]))), 0, th); R = np.zeros((k.sum(), len(BONES)))
        R[:, 5 + i] = 1 - hand; R[:, 23 + i] = hand * th * (1 - tip); R[:, 25 + i] = hand * th * tip; r = hand * (1 - th); R[:, 13 + i] = r * (1 - one)
        for m, x in ((idx, 15), (~idx, 19)): R[m, x + i] = (r * one * (1 - two))[m]; R[m, x + 2 + i] = (r * one * two)[m]
        W[k] = R
    return W
def halves(t):
    """From one bone to the next by way of the one half way between: how much of each."""
    return np.clip(1 - 2 * t, 0, 1), 1 - np.abs(2 * t - 1), np.clip(2 * t - 1, 0, 1)
def hanging(b, V, W, share, soft=False):
    """What hangs from the waist (`share` of each point), or a cloak from the shoulders: moved by bones of its own, before and behind, right and left, above and below the knee."""
    x, y, z = V.T; g = b.g; low = 1 - step(b.knee - .04 * g, b.knee + .13 * g, z); u = (np.arctan2(x, y + .012) / (np.pi / 2) + 2.5) % 4      # (round him: the middle of each quarter on a whole number, from behind on his left)
    for k, up in enumerate((SKB, SKF, SKF + 1, SKB + 1)):
        d = np.abs((u - k - 1 + 2) % 4 - 2); s = step(0, 1, np.clip(1 - d, 0, 1)); W[:, up] = share * s * (1 - low); W[:, up + 4] = share * s * low
def weights(b, V, how):
    W = np.zeros((len(V), len(BONES))); x, y, z = V.T; g = b.g
    if how == 'head':                                                                                                  # Stage 2.44: by way of the neck, which bends half as far; the jaw, though it hangs lower than the nape, is all head
        t = step(b.sh + .030 * g, b.chin + .050, z); jaw = step(.012, .001, b.head_sdf(V)) * step(.002, .014, b.neck0(V)) * step(-.01, .03, y - b.hc[1]); t = np.maximum(t, jaw); W[:, 1], W[:, NECK], W[:, 2] = halves(t); return W
    if how == 'hat': W[:, 2] = 1; return W
    a, on = b.arm(V); L = x < 0; free = how == 'soft'
    arm = step(-.050 * g, .035 * g, on) * step(-.075 * g, -.01 * g, a + .055 * g) * (0 if free else 1); fore = step(-.040 * g, .040 * g, a - b.up) * (0 if free else 1)
    if how == 'hand': return hand_weights(b, V, W)
    if free:                                                                                                            # a cloak: its yoke on the shoulders, its sides with the arms, the rest falls
        side = step(.055 * g, .13 * g, np.abs(x)) * step(b.S[2] + .055 * g, b.S[2] - .08 * g, z) * step(-.16 * g, -.05 * g, y); fall = 1 - step(b.hip - .05 * g, b.waist + .02 * g, z); fall = fall * .85
        less = side * (.75 - .45 * (1 - step(b.knee, b.waist, z))); hanging(b, V, W, fall * (1 - less)); W[:, 1] = (1 - fall) * (1 - side)
        for i, m in ((0, L), (1, ~L)): W[m, CAP + i] = side[m] * (1 - fall[m]) + less[m] * fall[m]
        return W
    trunk = step(b.waist - .06 * g, b.waist + .05 * g, z); thigh = 1 - step(b.hip - .10 * g, b.hip + .045 * g, z); wide = {'close': .014, 'skirt': .075, 'soft': .16}.get(how, .014) * g
    r = step(-wide, wide, x); shin = (1 - step(b.knee - .045 * g, b.knee + .045 * g, z)) * (1 if how == 'close' else .85); q = thigh * (.30 if free else 1)
    n_, h_, y_ = halves(arm); body = n_; W[:, 1] = body * trunk
    if how == 'skirt':
        q = 1 - step(b.hip - .03 * g, b.waist - .03 * g, z); W[:, 0] = body * (1 - trunk) * (1 - q); hanging(b, V, W, body * (1 - trunk) * q)
    else:
        a0, a1, a2 = halves(q); k0, k1, k2 = halves(shin); W[:, 0] = body * (1 - trunk) * a0
        for i, s in ((0, 1 - r), (1, r)): c = body * (1 - trunk) * s; W[:, 33 + i] = c * a1; W[:, 7 + i] = c * a2 * k0; W[:, 35 + i] = c * a2 * k1; W[:, 9 + i] = c * a2 * k2
    if how == 'close':                                                                                                  # below the ankle: the foot (what hangs loose there stays with the shin)
        foot = 1 - step(b.An[2] - .022 * g, b.An[2] + .026 * g, z)
        for i in (0, 1): W[:, 11 + i] = W[:, 9 + i] * foot; W[:, 9 + i] *= 1 - foot
        toe = step(b.An[1] + .058 * g, b.An[1] + .098 * g, y)                                                          # and before its ball: the toes
        for i in (0, 1): W[:, 27 + i] = W[:, 11 + i] * toe; W[:, 11 + i] *= 1 - toe
    for i, m in ((0, L), (1, ~L)): W[m, 29 + i] = h_[m]; e0, e1, e2 = halves(fore[m]); W[m, 3 + i] = y_[m] * e0; W[m, 31 + i] = y_[m] * e1; W[m, 5 + i] = y_[m] * e2
    return W
def near_bone(W):
    """From afar there are the first thirteen only: a hand is its forearm, toes the foot."""
    w = W[:, :13].copy()
    for i in (0, 1): w[:, 5 + i] += W[:, 13 + i:27:2].sum(1) + W[:, 31 + i] * .5; w[:, 11 + i] += W[:, 27 + i]; w[:, 3 + i] += W[:, 29 + i] * .6 + W[:, 31 + i] * .5; w[:, 7 + i] += W[:, 33 + i] * .5 + W[:, 35 + i] * .5; w[:, 9 + i] += W[:, 35 + i] * .5
    w[:, 1] += W[:, NECK] * .5; w[:, 2] += W[:, NECK] * .5; w[:, 0] += W[:, 39:NECK].sum(1) + W[:, 33:35].sum(1) * .5; w[:, 1] += W[:, 37:39].sum(1) + W[:, 29:31].sum(1) * .4
    return np.argmax(w, 1)
def pack4(W):
    I = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, I, 1); w = np.round(w / w.sum(1, keepdims=True) * 64) / 64; w[:, 0] += 1 - w.sum(1); I = np.where(w > 0, I, 0); return I.astype('<i4'), w.astype('<f4')
def coords(b, V):
    """Where on the body a point lies, for hiding what is worn over: the height (0..1), or 2 + how far down the arm; and how far from the middle in front."""
    a, on = b.arm(V); c = np.where(on > 0, 2 + np.clip(a / b.L, 0, 1.5), V[:, 2] / b.H); return np.stack([c, np.where(V[:, 1] > 0, np.abs(V[:, 0]) / b.g, 1)], 1)
def shut_in(f, V, N, amt):
    o = 0
    for d, w in ((.02, .5), (.045, .3), (.09, .2)): o = o + w * np.clip(1 - f(V + N * d) / d, 0, 1)
    return 1 - amt * np.clip(o, 0, 1)

def swell(b, o, V):
    """A first guess at where points go on another build o: out (or in) with the trunk beneath them, so that none is left
    deep inside the new shape, where the nearest way out may lead through a seam."""
    _, _, (rx, ry, cy) = secs_at(b.T, V[:, 2]); _, _, (qx, qy, qc) = secs_at(o.T, V[:, 2]); w = 1 - step(-.03 * b.g, .03 * b.g, b.arm(V)[1]); W = V.copy()
    q = np.maximum(np.hypot(V[:, 0] / rx, (V[:, 1] - cy) / ry), 1e-6); u = np.clip(q, 0, 1) / q
    W[:, 0] += w * V[:, 0] * u * (qx - rx) / rx; W[:, 1] += w * ((qc - cy) + (V[:, 1] - cy) * u * (qy - ry) / ry); return W
def make(kind, name):
    """One mesh of one kind of body: [parts of (palette row, V, F, N, shade, [V in each build])], and how it is hung."""
    b = Body(kind); P = []; how = 'close'; morph = BUILDS; box = ((-.74 * b.g - .05, -.45, -.01), (.74 * b.g + .05, .45, b.sh + .14))
    if name == 'skin':
        f = b.sdf; V, F, N = mesh(f, box[0], (box[1][0], .3, b.sh + .045 * b.g), .0105, 5200); C = V[F].mean(1); a, on = b.arm(C); z = C[:, 2]
        V, F, N = compact(V, F[~((on > 0) & (a > b.L - .004))], N)
        P.append((0, V, F, N, shut_in(f, V, N, .30), [project(q.sdf, swell(b, q, V), 8) for q in (Body(kind, **m) for m in morph)])); Vh, Fh, Nh = hands(b); P.append((0, Vh, Fh, Nh, np.ones(len(Vh)), [Vh + (Body(kind, **m).W - b.W) * np.sign(Vh[:, :1]) * A([[1, 0, 0]]) + (Body(kind, **m).W - b.W) * A([[0, 1, 1]]) for m in morph], 'hand'))
    elif name == 'head':
        morph = BUILDS + FACES; how = 'head'; f = b.headneck; V, F, N = mesh(f, b.hc - .17 * b.hs, b.hc + .15 * b.hs, .0023 * b.hs, 6500); V, F, N = style.finer(b, V, F, N); V, F, N = compact(V, F[~inside(b, V)[F].all(1)], N); hs = [Body(kind, **m) for m in morph]
        P.append((0, V, F, soften(b, V, N), hollow(b, V, N), [project(q.headneck, V, 8, .012) for q in hs] + [V] * len(EXPR), 'head', dict(zone=np.zeros(len(V)))))
        base = features(b); others = [features(q) for q in hs] + [features(b, **{x: 1.}) for x in EXPR]
        for i, p in enumerate(base): P.append((0, p['V'], p['F'], soften(b, p['V'], p['N']) if p['zone'].max() < 1 else p['N'], p['shade'] * (hollow(b, p['V'], p['N']) if p['zone'].max() < 1 else 1), [o[i]['V'] for o in others], 'head', p))
        morph = morph + EXPR
    elif name.startswith('hair:') or name.startswith('beard:'):
        how = 'hat'; t, st = name.split(':'); under = st.endswith('+'); st = st.rstrip('+')
        if t == 'hair': V, F, N = hair(b, st, under); q = (V - b.hc) / b.hs + [0, .013, -.03]; sh = np.clip(.66 + .36 * (np.linalg.norm(q / [1, 1.12, 1.08], axis=1) - .088) / .026, .58, 1.0); P.append((36, V, F, N, sh, [V] * 3))
        else: morph = BUILDS + FACES; V, F, N = beard(b, st); hf = b.head_sdf; P.append((40, V, F, N, np.clip(.75 + 18 * hf(V) / b.hs, .7, 1), [V - (Body(kind, **m).head_sdf(V) - hf(V))[:, None] * grad(hf, V) for m in morph]))
    else:
        it = ITEMS[name]; row = SLOTS.index(it['slot']) * 4; parts = it['fn'](b); bs = [Body(kind, **m) for m in morph]; others = [it['fn'](o) for o in bs]; trunk = it['slot'] not in ('head', 'neck', 'feet'); how = 'hat' if it['slot'] == 'head' and name != 'veil' else ('head' if name == 'veil' else 'soft' if it['soft'] else 'skirt' if it['slot'] in ('legs', 'body', 'over', 'waist') and name not in ('hose', 'breeches', 'trousers', 'sirwal', 'dhoti', 'slops', 'calf_trousers', 'jerkin', 'waistcoat', 'bodice', 'short_jacket', 'breeches_stockings') else 'close')
        for i, p in enumerate(parts):
            if p[0] == 's':
                lo, hi = p[5] or box; V, F, N = mesh(p[2], lo, hi, p[3], p[4])
                if it['slot'] == 'legs' and how == 'close': c = V[F]; V, F, N = compact(V, F[~((c[:, :, 0].min(1) <= 0) & (c[:, :, 0].max(1) > 0) & (c[:, :, 2].max(1) < b.hip - .15 * b.g))], N)      # (no cloth from one leg to the other)
                P.append((row + p[1], V, F, N, shut_in(p[2], V, N, .75), [project(o[i][2], swell(b, q, V) if trunk else V, 8) for q, o in zip(bs, others)]))
            else: V, F, N = p[2]; P.append((row + p[1], V, F, N, np.ones(len(V)), [o[i][2][0] for o in others]))
    return b, P, how, len(morph)

gd = lambda V: np.stack([V[:, 0], V[:, 2], -V[:, 1]], 1)
def face_uv(b, V, F):
    """The face shader draws by longitude and latitude; where the seam runs down the back of the head, points are doubled."""
    q = V - b.hc; lon = np.degrees(np.arctan2(q[:, 1], q[:, 0])); lon = np.where(lon < -90, lon + 360, lon); lat = np.degrees(np.arcsin(np.clip(q[:, 2] / np.linalg.norm(q, axis=1), -1, 1))); F = F.copy(); src = list(range(len(V))); lo = list(lon)
    for t in np.where(np.ptp(lon[F], axis=1) > 180)[0]:
        for j in range(3):
            i = F[t, j]
            if lon[i] > 90: src.append(i); lo.append(lon[i] - 360); F[t, j] = len(src) - 1
    src = A(src); return src, F, np.stack([A(lo) / 360, (90 - lat[src]) / 180], 1)
def lighter(v, f, share):
    """The same part with fewer faces, on the points it has already: for the engine to change to a few paces off."""
    from scipy.spatial import cKDTree; gv, gf = simplify(v, f, max(int(len(f) * share), 8)); i = cKDTree(v).query(gv)[1][gf]; return i[(i[:, 0] != i[:, 1]) & (i[:, 1] != i[:, 2]) & (i[:, 2] != i[:, 0])]
def job(a):
    kind, name = a; t = time.time(); b, P, how, nm = make(kind, name); V, F, N, UV, UV2, BI, BW, D = [], [], [], [], [], [], [], [[] for _ in range(nm)]; fV, fF, fN, fC, fI = [], [], [], [], []; LF = []; o = fo = 0
    for p in P:
        row, v, f, n, sh, ms = p[:6]; h = p[6] if len(p) > 6 else how; I, w = pack4(weights(b, v, h)); uv = np.stack([sh, np.full(len(v), row, float)], 1)
        if name == 'head':
            x = p[7]; src, f, uv = face_uv(b, v, f) if x.get('uv') is None else (np.arange(len(v)), f, x['uv']); uv2 = np.stack([sh[src], x['zone'][src]], 1); v, n, I, w = v[src], n[src], I[src], w[src]; ms = [m[src] for m in ms]
        else: uv2 = coords(b, v)
        V.append(v); F.append(f + o); N.append(n); LF += [lighter(v, f, .22 if name == 'head' else .30) + o] if name == 'head' or name.startswith('hair') or name == 'skin' else []; UV.append(uv); UV2.append(uv2); BI.append(I); BW.append(w); o += len(v)
        for d, m in zip(D, ms): d.append(m - v)
        # the same seen from some way off: a fifth of the faces, and no buttons
        if len(f) >= 60 or 32 <= row < 44:
            if name.startswith('hair') or name == 'head': continue
            gv, gf = (v, f) if len(f) < 60 else simplify(v, f, max(int(len(f) * .10), 24)); fV.append(gv); fF.append(gf + fo); fN.append(normals(gv, face_out(gv, gf, normals(gv, gf)))); fC.append(np.full(len(gv), row)); fI.append((lambda q: np.where((h == 'skirt') & (q >= 7), 0, q))(near_bone(weights(b, gv, h)))); fo += len(gv)
    if name == 'head':                                                # from afar an eye is a dark spot, a brow a stroke (in the colour of the hair)
        E = b.eye; gv, gf, gn = mesh(b.headneck, b.hc - .17 * b.hs, b.hc + .15 * b.hs, .0080 * b.hs, 200); fV, fF, fN, fC, fI = [gv], [gf], [gn], [np.zeros(len(gv))], [np.full(len(gv), 2)]; fo = len(gv)
        for sd in SIDES:
            for x, z, w, h in ((E['x'], E['z'] + .002, E['w'] * .72, E['up'] * .62), (E['x'], E['z'] + E['up'] + E['gap'] + .002, .017, .0022)):
                c = A([[sd * (x + w * i), 0, z + h * j] for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]); c[:, 1] = surface(b, c[:, 0], c[:, 2]) + .004; gv = b.hc + c * b.hs; gf = A([[0, 1, 2], [0, 2, 3]]); gf = gf if sd < 0 else gf[:, ::-1]; fV.append(gv); fF.append(gf + fo); fN.append(np.repeat([[0., 1, 0]], 4, 0)); fC.append(np.full(4, 36)); fI.append(np.full(4, 2)); fo += 4
    if name.startswith('hair'):                                       # hair from afar: its outline, as one solid
        v = np.concatenate(V); cen = v.mean(0); lo, hi = v.min(0) - .02, v.max(0) + .02; from scipy.spatial import cKDTree; tr = cKDTree(v[np.unique(np.concatenate(F))]); gv, gf, gn = mesh(lambda P: tr.query(P)[0] - .013, lo, hi, .012, 240); gv = gv - gn * .008; fV, fF, fN, fC, fI = [gv], [gf], [gn], [np.full(len(gv), 36)], [np.full(len(gv), 2)]
    kept = [i for i, d in enumerate(D) if np.abs(np.concatenate(d)).max() > 2e-4] if name != 'head' else list(range(nm))      # (only what moves it: fewer to mix in the game)
    V, F, N, UV, UV2, BI, BW = map(np.concatenate, (V, F, N, UV, UV2, BI, BW)); r3 = lambda a, q: (np.round(np.asarray(a) * q) / q).astype('<f4').tobytes()
    raw = r3(gd(V), 1e4) + r3(gd(N), 128) + r3(UV, 256 if name != 'head' else 1e5) + r3(UV2, 512) + BI.tobytes() + BW.tobytes() + b''.join(r3(gd(np.concatenate(D[i])), 1e4) for i in kept) + F[:, ::-1].astype('<i4').tobytes() + b''.join(q[:, ::-1].astype('<i4').tobytes() for q in LF)
    if not fV: fV, fF, fN, fC, fI = [np.zeros((0, 3))], [np.zeros((0, 3), int)], [np.zeros((0, 3))], [np.zeros(0)], [np.zeros(0)]
    fV, fF, fN, fC, fI = map(np.concatenate, (fV, fF, fN, fC, fI)); raw += r3(gd(fV), 1e3) + r3(gd(fN), 64) + np.stack([fC, fI], 1).astype('<f4').tobytes() + fF[:, ::-1].astype('<i4').tobytes()
    e = dict(nv=len(V), nf=len(F), nl=sum(map(len, LF)), nm=len(kept), mix=[MIX(name)[i] for i in kept], fv=len(fV), ff=len(fF), raw=len(raw))
    if name in ITEMS:
        it = ITEMS[name]; c = it['covers'](b); n = lambda z: 9 if z >= 9 else round(z / b.H, 4); e.update(slot=it['slot'], label=it['label'], hat=it['hat'] or '', hang=(how if how in ('soft', 'skirt') and it['slot'] not in ('head', 'neck') and any(p[1][:, 2].min() < b.hip for p in P) else ''), covers=[round(c.get('arm', 0), 3), n(c.get('lo', 9)), n(c.get('hi', 0)), round(c.get('gap', 0), 3)])
    return kind, name, e, zlib.compress(raw, 9), time.time() - t

def MIX(name):
    """What the blend shapes of a mesh are called."""
    return (['thin', 'stout', 'strong'] + ['jaw', 'nose', 'long'] + EXPR)[:None if name == 'head' else 6] if name == 'head' or ':' in name else style.PARTS
def main():
    only = [a[7:].split(',') for a in sys.argv[1:] if a.startswith('--only=')]; jobs = []
    for kind, w in (('man', 'm'), ('woman', 'w'), ('child', 'c')):
        names = ['skin', 'head'] + ['hair:' + s + u for s in STYLES[kind] for u in ('', '+')] + (['beard:' + s for s in BEARDS] if kind == 'man' else []) + [n for n, i in ITEMS.items() if w in i['who']]; jobs += [(kind, n) for n in names if not only or n in only[0] or n.split(':')[0] in only[0]]
    os.makedirs(OUT, exist_ok=True); done = {k: {} for k in ('man', 'woman', 'child')}
    with ProcessPoolExecutor(2) as ex:
        for kind, name, e, z, t in ex.map(job, jobs): done[kind][name] = (e, z); print('%-6s %-22s %5d faces %4d far  %3d kB  %.1f s' % (kind, name, e['nf'], e['ff'], len(z) // 1024, t), flush=True)
    for kind, D in done.items():
        p = os.path.join(OUT, kind + '.bin')
        if only and os.path.exists(p):                                   # (the rest as it was)
            r = open(p, 'rb').read(); n = int.from_bytes(r[:4], 'little'); h = json.loads(r[4:4 + n]); D = {**{k: (e, r[4 + n + e['at']:4 + n + e['at'] + e['size']]) for k, e in h['meshes'].items()}, **D}
        b = Body(kind); J = {k: [round(float(q), 5) for q in gd(A([v]))[0]] for k, v in dict(Hips=[0, 0, b.waist], Torso=[0, 0, b.waist], Head=[0, -.014, b.sh + .040 * b.g], Skull=[0, b.hc[1] - .004, b.chin + .048], ArmR=b.S, ForeR=b.E, HandR=b.W, **hand_joints(b), LegR=b.Hp, ShinR=b.Kn, Foot=b.An, HeadC=b.hc).items()}; at = 0
        for e, z in D.values(): e.update(at=at, size=len(z)); at += len(z)
        h = json.dumps(dict(kind=kind, height=b.H, g=b.g, neck=(b.sh + .025 * b.g) / b.H, neck_y=b.sh + .028 * b.g, parts=style.PARTS, joints=J, meshes={k: e for k, (e, z) in D.items()})).encode(); open(p, 'wb').write(len(h).to_bytes(4, 'little') + h + b''.join(z for e, z in D.values())); print(kind, len(D), 'meshes', os.path.getsize(p) // 1024, 'kB')

if __name__ == '__main__':
    style.install(sys.modules['__main__']); main()
