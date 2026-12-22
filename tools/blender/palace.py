"""
Cape & Crown — the Paço da Ribeira, King Manuel's palace on the Lisbon waterfront (Stage 1.79).

The outside, drawn once for both uses: build_props.py makes the open world's solid prop of it ("Palace") and
build_walkable.py the hollow twin one walks into. After what is known of the Manueline palace (begun about 1500): a long
range of two storeys with an arcaded loggia toward the Terreiro and a gallery over it, and at the river end a tower of
three storeys carrying the royal arms, with battlements and conical pinnacles.

Frame, as the props': metres, front (the loggia, toward the square) at -Y, ground at z = 0; the river lies toward -X.
"""
import math
from mathutils import Vector, Matrix

X0, XT, X1 = -15.3, -5.1, 15.3          # river end | tower meets the range | landward end
YF, YB = -6.5, 6.5                      # the loggia's front | the back
YW = -3.1                               # the outer face of the wall behind the loggia
F0, Z1, Z2, Z3 = 0.12, 4.6, 9.2, 13.8   # floors: ground, first, second (tower only) | top of the tower
TH = 0.5                                # walls
DOOR = (0.0, 2.0, 3.2)                  # x, width, height of the great door


def wall(o, mat, a, b, thick, z0, z1, axis, face, inward, holes=(), uv=4.0):
    """A wall from a to b along x or y, its outer face on `face`, `inward` = +1 / -1 the way its thickness goes; holes [(centre, width, bottom, top)]."""
    c = face + inward * thick / 2
    def bx(u0, u1, w0, w1):
        if u1 - u0 < 0.01 or w1 - w0 < 0.01: return
        m = (u0 + u1) / 2
        o.mb.box((m, c, (w0 + w1) / 2) if axis == 'x' else (c, m, (w0 + w1) / 2), (u1 - u0, thick, w1 - w0) if axis == 'x' else (thick, u1 - u0, w1 - w0), o.m(mat), uv_scale=uv)
    u = a
    for (hc, hw, hb, ht) in sorted(holes):
        bx(u, hc - hw / 2, z0, z1); bx(hc - hw / 2, hc + hw / 2, z0, hb); bx(hc - hw / 2, hc + hw / 2, ht, z1); u = hc + hw / 2
    bx(u, b, z0, z1)


def arcade(o, mat, a, b, n, thick, z0, spring, z1, axis, face, inward, pier, seg=10, trim='Trim', base=None):
    """n round arches from a to b: piers `pier` wide, springing at z = spring, wall above to z1."""
    mb = o.mb; bay = (b - a) / n; r = (bay - pier) / 2; f0, f1 = face, face + inward * thick
    P = lambda u, v, z: Vector((u, v, z)) if axis == 'x' else Vector((v, u, z))
    def quad(pts, uv, m, out):
        """A quad facing `out`."""
        nrm = (pts[1] - pts[0]).cross(pts[2] - pts[0])
        if nrm.dot(out) < 0: pts = pts[::-1]; uv = uv[::-1]
        mb.face([mb.add_v(p) for p in pts], uv, o.m(m), False)
    ny = P(0, -inward, 0)
    for k in range(n + 1):
        w = pier if 0 < k < n else pier / 2; c = a + k * bay + (pier / 4 if k == 0 else (-pier / 4 if k == n else 0))
        mb.box(tuple(P(c, (f0 + f1) / 2, (z0 + z1) / 2)), (w, thick, z1 - z0) if axis == 'x' else (thick, w, z1 - z0), o.m(mat), uv_scale=3.0)
        cw, ct = w + 0.14, thick + 0.14                     # impost and base
        for z, h in ((spring - 0.07, 0.14), (z0 + (0.12 if base is None else base), 0.24)):
            mb.box(tuple(P(c, (f0 + f1) / 2, z)), (cw, ct, h) if axis == 'x' else (ct, cw, h), o.m(trim))
    for k in range(n):
        c = a + (k + 0.5) * bay
        for i in range(seg):
            t0, t1 = math.pi * (1 - i / seg), math.pi * (1 - (i + 1) / seg)
            u0, u1 = c + r * math.cos(t0), c + r * math.cos(t1); h0, h1 = spring + r * math.sin(t0), spring + r * math.sin(t1)
            for f, s in ((f0, 1), (f1, -1)):
                quad([P(u0, f, h0), P(u1, f, h1), P(u1, f, z1), P(u0, f, z1)], [(u0 / 3, h0 / 3), (u1 / 3, h1 / 3), (u1 / 3, z1 / 3), (u0 / 3, z1 / 3)], mat, ny * s)
            mid = P(c, 0, spring) - P((u0 + u1) / 2, 0, (h0 + h1) / 2)
            quad([P(u0, f0, h0), P(u1, f0, h1), P(u1, f1, h1), P(u0, f1, h0)], [(0, 0), (.2, 0), (.2, .2), (0, .2)], trim, mid)
            # a moulding round the arch, standing a little proud of the wall
            R0, R1, pr = r, r + 0.16, f0 - inward * 0.05
            q = [P(c + R * math.cos(t), pr, spring + R * math.sin(t)) for (R, t) in ((R0, t0), (R0, t1), (R1, t1), (R1, t0))]
            quad(q, [(0, 0), (.2, 0), (.2, .1), (0, .1)], trim, ny)
            quad([P(c + R1 * math.cos(t0), pr, spring + R1 * math.sin(t0)), P(c + R1 * math.cos(t1), pr, spring + R1 * math.sin(t1)), P(c + R1 * math.cos(t1), f0, spring + R1 * math.sin(t1)), P(c + R1 * math.cos(t0), f0, spring + R1 * math.sin(t0))],
                 [(0, 0), (.2, 0), (.2, .05), (0, .05)], trim, -mid)


def twin_window(o, x, y, z, face, w=1.5, h=2.1):
    """A Manueline window: two round-headed lights with a colonette between, in a carved frame."""
    nx, ny = face; t = Vector((-ny, nx, 0)); n = Vector((nx, ny, 0)); rz = math.atan2(ny, nx) - math.pi / 2; c = Vector((x, y, z)); B = o.mb.box
    B(tuple(c + n * 0.03), (w + 0.44, 0.08, h + 0.44), o.m('Trim'), (0, 0, rz))
    B(tuple(c + n * 0.10 + Vector((0, 0, -h / 2 - 0.16))), (w + 0.7, 0.24, 0.12), o.m('Trim'), (0, 0, rz)); B(tuple(c + n * 0.08 + Vector((0, 0, h / 2 + 0.24))), (w + 0.62, 0.2, 0.1), o.m('Trim'), (0, 0, rz))
    lw = w / 2 - 0.09
    for s in (-1, 1):
        m = c + t * s * (w / 4 + 0.02)
        B(tuple(m + n * 0.055 - Vector((0, 0, lw / 4))), (lw, 0.06, h - lw / 2), o.m('Dark'), (0, 0, rz))
        top = m + Vector((0, 0, h / 2 - lw / 2)); o.mb.cyl(tuple(top + n * 0.02), tuple(top + n * 0.085), lw / 2, lw / 2, o.m('Dark'), 14)
        B(tuple(c + t * s * (w / 2 + 0.18) + n * 0.09), (0.09, 0.1, h + 0.3), o.m('Trim'), (0, 0, rz))
        o.mb.lathe(tuple(c + t * s * (w / 2 + 0.18) + n * 0.09 + Vector((0, 0, h / 2 + 0.28))), [(0.09, 0), (0.1, 0.08), (0.001, 0.42)], o.m('Trim'), 8)
    o.mb.cyl(tuple(c + n * 0.11 - Vector((0, 0, h / 2))), tuple(c + n * 0.11 + Vector((0, 0, h / 2 - lw / 2))), 0.05, 0.05, o.m('Trim'), 8)


def merlons(o, a, b, axis, at, z, mat='Trim', step=1.15, w=0.62, t=0.36, h=0.75):
    """Battlements with bevelled heads along a low parapet."""
    n = max(1, int(round((b - a) / step))); st = (b - a) / n
    o.mb.box(((a + b) / 2, at, z + 0.18) if axis == 'x' else (at, (a + b) / 2, z + 0.18), (b - a, t, 0.36) if axis == 'x' else (t, b - a, 0.36), o.m(mat), uv_scale=2)
    for k in range(n):
        u = a + (k + 0.5) * st; p = (u, at) if axis == 'x' else (at, u)
        o.mb.box((*p, z + 0.36 + h / 2), (w, t, h) if axis == 'x' else (t, w, h), o.m(mat), uv_scale=2)
        o.mb.lathe((*p, z + 0.36 + h), [(0.707, 0.0), (0.001, 0.36)], o.m(mat), 4, scale=(w, t, 1) if axis == 'x' else (t, w, 1), rot=(0, 0, 0)) if False else _cap(o, p, z + 0.36 + h, (w, t) if axis == 'x' else (t, w), mat)


def _cap(o, p, z, s, mat):
    mb = o.mb; q = [(-1, -1), (1, -1), (1, 1), (-1, 1)]; top = Vector((*p, z + 0.3))
    for i in range(4):
        a, b = q[i], q[(i + 1) % 4]
        mb.face([mb.add_v((p[0] + a[0] * s[0] / 2, p[1] + a[1] * s[1] / 2, z)), mb.add_v((p[0] + b[0] * s[0] / 2, p[1] + b[1] * s[1] / 2, z)), mb.add_v(top)], [(0, 0), (.3, 0), (.15, .2)], o.m(mat), False)


def pinnacle(o, x, y, z, s=1.0, mat='Trim'):
    """A twisted-looking conical pinnacle with a ball on top."""
    o.mb.lathe((x, y, z), [(0.22 * s, 0), (0.22 * s, 0.35 * s), (0.30 * s, 0.42 * s), (0.30 * s, 0.52 * s), (0.20 * s, 0.6 * s), (0.02, 1.9 * s)], o.m(mat), 10, uv_v=1)
    o.mb.blob((x, y, z + 1.95 * s), (0.09 * s,) * 3, o.m('Gilt'), 1, 1, 0.0)


def royal_arms(o, x, y, z, face, s=1.0):
    """The arms of Portugal: five blue shields in a cross on white, a red border with gold castles, a crown over all."""
    nx, ny = face; t = Vector((-ny, nx, 0)); n = Vector((nx, ny, 0)); rz = math.atan2(ny, nx) - math.pi / 2; c = Vector((x, y, z))
    def shield(m, w, h, d, th=0.05):
        mb = o.mb; pts = [(-w / 2, h / 2), (w / 2, h / 2), (w / 2, -h * 0.12), (w * 0.38, -h * 0.32), (0, -h / 2), (-w * 0.38, -h * 0.32), (-w / 2, -h * 0.12)][::-1]
        f = [c + t * (u * s) + Vector((0, 0, v * s)) + n * d for u, v in pts]
        if (f[1] - f[0]).cross(f[2] - f[0]).dot(n) < 0: f = f[::-1]
        mb.face([mb.add_v(p) for p in f], [(0.1, 0.1)] * len(f), o.m(m), False)
        for i in range(len(f)):
            a, b = f[i], f[(i + 1) % len(f)]; mb.face([mb.add_v(p) for p in (a - n * th, b - n * th, b, a)], [(0, 0), (.1, 0), (.1, .1), (0, .1)], o.m(m), False)
    o.mb.box(tuple(c + n * 0.04), (2.7 * s, 0.1, 3.5 * s), o.m('Trim'), (0, 0, rz), uv_scale=2)
    shield('PaintRed', 1.9, 2.3, 0.17, 0.1); shield('Salt', 1.3, 1.62, 0.2)
    for (u, v) in ((0, 0.05), (0.4, 0.05), (-0.4, 0.05), (0, 0.5), (0, -0.4)): o.mb.box(tuple(c + t * u * s + Vector((0, 0, v * s)) + n * 0.23), (0.26 * s, 0.04, 0.32 * s), o.m('ShutterBlue'), (0, 0, rz))
    for (u, v) in ((-0.78, 0.98), (0, 0.98), (0.78, 0.98), (-0.79, 0.2), (0.79, 0.2), (-0.62, -0.55), (0.62, -0.55)): o.mb.box(tuple(c + t * u * s + Vector((0, 0, v * s)) + n * 0.21), (0.2 * s, 0.05, 0.22 * s), o.m('Gilt'), (0, 0, rz))
    o.mb.box(tuple(c + Vector((0, 0, 1.32 * s)) + n * 0.2), (1.3 * s, 0.14, 0.16 * s), o.m('Gilt'), (0, 0, rz))
    for k in range(5): o.mb.box(tuple(c + t * (k - 2) * 0.28 * s + Vector((0, 0, (1.5 + (0.06 if k % 2 == 0 else 0)) * s)) + n * 0.2), (0.12 * s, 0.1, 0.24 * s), o.m('Gilt'), (0, 0, rz))


def armillary(o, x, y, z, face, r=0.75):
    """King Manuel's own device, the armillary sphere."""
    nx, ny = face; c = Vector((x, y, z)) + Vector((nx, ny, 0)) * 0.2; rz = math.atan2(ny, nx) - math.pi / 2
    g = o.m('Gilt'); o.mb.torus(tuple(c), r, 0.05, g, 24, 5, rot=(math.pi / 2, 0, rz)); o.mb.torus(tuple(c), r * 0.96, 0.04, g, 24, 5, rot=(math.pi / 2, 1.2, rz))
    for q in (0.0, 0.42, -0.42): o.mb.torus(tuple(c + Vector((0, 0, q * r))), r * math.sqrt(1 - q * q) * 0.98, 0.035, g, 22, 4, rot=(0.25, 0, rz))
    o.mb.blob(tuple(c), (0.16 * r,) * 3, g, 1, 1, 0.0); o.mb.cyl(tuple(c - Vector((0, 0, r * 1.3))), tuple(c + Vector((0, 0, r * 1.2))), 0.035, 0.035, g, 6)


def outside(o0, o1, o2, top, roof):
    """Everything seen from without, storey by storey into o0, o1, o2 and `top` (which may all be one object)."""
    # ---- ground storey
    b = o0.mb.box
    b((0, 0, -2.45), (X1 - X0 + 0.4, YB - YF + 0.4, 4.86), o0.m('Stone'), uv_scale=3.0)
    b((0, 0, F0 - 0.08), (X1 - X0 - 0.1, YB - YF - 0.1, 0.16), o0.m('Slab' if 'Slab' in o0.names else 'Paving'), uv_scale=4.0)
    wall(o0, 'Plaster', X0, X1, TH, 0, Z1, 'x', YB, -1)
    wall(o0, 'Stone', YF + TH, YB - TH, TH, 0, Z1, 'y', X0, 1, uv=3.0)
    wall(o0, 'Plaster', YW, YB - TH, TH, 0, Z1, 'y', X1, -1)
    wall(o0, 'Stone', X0, XT, TH, 0, Z1, 'x', YF, 1, uv=3.0)
    wall(o0, 'Plaster', XT, X1 - TH, 0.4, 0, Z1, 'x', YW, 1, [(DOOR[0], DOOR[1], 0, DOOR[2])])
    wall(o0, 'Stone', YF + TH, YW, 0.4, 0, Z1, 'y', XT, -1, uv=3.0)
    arcade(o0, 'Stone', XT, X1, 6, 0.6, 0.0, 2.55, Z1 - 0.3, 'x', YF, 1, 0.62)
    arcade(o0, 'Stone', YF + 0.6, YW, 1, 0.5, 0.0, 2.55, Z1 - 0.3, 'y', X1, -1, 0.6)
    b(((XT + X1) / 2, YF + 0.3, Z1 - 0.15), (X1 - XT, 0.6, 0.3), o0.m('Stone'), uv_scale=3); b((X1 - 0.25, (YF + YW) / 2, Z1 - 0.15), (0.5, YW - YF, 0.3), o0.m('Stone'), uv_scale=3)
    # the great door's carved frame: clustered shafts, a round head with a gable of rope moulding, pinnacles
    dx, dw, dh = DOOR
    for s in (-1, 1):
        for k, q in enumerate((0.14, 0.36)): o0.mb.cyl((dx + s * (dw / 2 + q), YW - 0.08 - 0.05 * k, 0), (dx + s * (dw / 2 + q), YW - 0.08 - 0.05 * k, dh + 0.1), 0.1, 0.1, o0.m('Trim'), 8)
        o0.mb.lathe((dx + s * (dw / 2 + 0.36), YW - 0.13, dh + 0.1), [(0.14, 0), (0.14, 0.1), (0.001, 0.75)], o0.m('Trim'), 8)
    b((dx, YW - 0.06, dh + 0.12), (dw + 0.9, 0.24, 0.24), o0.m('Trim')); b((dx, YW + 0.16, 0.0), (dw, 0.75, F0 * 2 + 0.01), o0.m('Stone'), uv_scale=2)
    armillary(o0, dx, YW, dh + 0.72, (0, -1), 0.4)
    for x in (4.9, 8.5, 12.1, -3.2): twin_window(o0, x, YW, 2.2, (0, -1), 1.2, 1.5)
    for k in range(7): twin_window(o0, -12.6 + k * 4.1, YB, 2.5, (0, 1), 1.2, 1.5)
    twin_window(o0, X1, 1.6, 2.4, (1, 0), 1.2, 1.5)
    for y in (-3.4, 3.4): twin_window(o0, X0, y, 2.8, (-1, 0), 1.0, 1.4)
    twin_window(o0, -10.2, YF, 2.8, (0, -1), 1.0, 1.4)
    for (x, y) in ((X0, YF), (X0, YB), (X1, YB), (XT, YF)): b((x, y, Z1 / 2), (0.5, 0.5, Z1), o0.m('Trim'), uv_scale=2)
    # ---- first storey: the gallery over the loggia, the great hall behind
    b = o1.mb.box
    b((0, YB + 0.02, Z1), (X1 - X0 + 0.2, 0.2, 0.24), o1.m('Trim')); b(((XT + X1) / 2, YF - 0.04, Z1), (X1 - XT + 0.1, 0.24, 0.26), o1.m('Trim')); b((X1 + 0.02, 0, Z1), (0.2, YB - YF, 0.24), o1.m('Trim'))
    wall(o1, 'Plaster', X0, X1, TH, Z1, Z2, 'x', YB, -1)
    wall(o1, 'Stone', YF + TH, YB - TH, TH, Z1, Z2, 'y', X0, 1, uv=3.0)
    wall(o1, 'Plaster', YW, YB - TH, TH, Z1, Z2, 'y', X1, -1)
    wall(o1, 'Stone', X0, XT, TH, Z1, Z2, 'x', YF, 1, uv=3.0)
    wall(o1, 'Plaster', XT, X1 - TH, 0.4, Z1, Z2, 'x', YW, 1, [(1.7, 1.5, Z1, Z1 + 2.8), (10.2, 1.5, Z1, Z1 + 2.8)])
    wall(o1, 'Stone', YF + TH, YW, 0.4, Z1, Z2, 'y', XT, -1, uv=3.0)
    b(((XT + X1) / 2, YF + 0.2, Z1 + 0.5), (X1 - XT, 0.36, 1.0), o1.m('Trim'), uv_scale=2.5); b((X1 - 0.2, (YF + YW) / 2, Z1 + 0.5), (0.36, YW - YF, 1.0), o1.m('Trim'), uv_scale=2.5)
    b(((XT + X1) / 2, YF + 0.18, Z1 + 1.04), (X1 - XT + 0.1, 0.52, 0.1), o1.m('Trim'))
    arcade(o1, 'Plaster', XT, X1, 12, 0.36, Z1 + 1.0, Z1 + 2.75, Z2, 'x', YF + 0.02, 1, 0.3, 8, base=0.12)
    arcade(o1, 'Plaster', YF + 0.38, YW, 2, 0.36, Z1 + 1.0, Z1 + 2.75, Z2, 'y', X1 - 0.02, -1, 0.3, 8, base=0.12)
    for x in (-3.0, 5.9, 13.4): twin_window(o1, x, YW, Z1 + 2.2, (0, -1), 1.4, 2.0)
    for x in (1.7, 10.2):
        for s in (-1, 1): b((x + s * 0.85, YW - 0.04, Z1 + 1.45), (0.2, 0.16, 2.9), o1.m('Trim'))
        b((x, YW - 0.04, Z1 + 2.9), (2.0, 0.2, 0.2), o1.m('Trim'))
    for k in range(7): twin_window(o1, -12.6 + k * 4.1, YB, Z1 + 2.4, (0, 1), 1.5, 2.1)
    twin_window(o1, X1, 1.6, Z1 + 2.4, (1, 0))
    royal_arms(o1, X0, 0, Z1 + 2.3, (-1, 0), 1.1)
    for y in (-3.7, 3.7): twin_window(o1, X0, y, Z1 + 2.4, (-1, 0))
    twin_window(o1, -10.2, YF, Z1 + 2.4, (0, -1), 1.7, 2.3)
    for (x, y) in ((X0, YF), (X0, YB), (X1, YB), (XT, YF)): b((x, y, (Z1 + Z2) / 2), (0.5, 0.5, Z2 - Z1), o1.m('Trim'), uv_scale=2)
    # ---- the tower's top storey
    b = o2.mb.box; cx, tw = (X0 + XT) / 2, XT - X0
    for y, i in ((YF, 1), (YB, -1)): wall(o2, 'Stone', X0, XT, TH, Z2, Z3, 'x', y, i, uv=3.0)
    for x, i in ((X0, 1), (XT, -1)): wall(o2, 'Stone', YF + TH, YB - TH, TH, Z2, Z3, 'y', x, i, uv=3.0)
    b((cx, YF - 0.03, Z2), (tw + 0.2, 0.2, 0.24), o2.m('Trim')); b((X0 - 0.03, 0, Z2), (0.2, YB - YF + 0.2, 0.24), o2.m('Trim')); b((cx, YB + 0.03, Z2), (tw + 0.2, 0.2, 0.24), o2.m('Trim'))
    armillary(o2, cx, YF, Z2 + 2.4, (0, -1), 0.95)
    for x in (cx - 3.2, cx + 3.2): twin_window(o2, x, YF, Z2 + 2.3, (0, -1), 1.3, 2.0)
    for x in (cx - 2.4, cx + 2.4): twin_window(o2, x, YB, Z2 + 2.3, (0, 1), 1.3, 2.0)
    for y in (-3.7, 0, 3.7): twin_window(o2, X0, y, Z2 + 2.3, (-1, 0), 1.4, 2.0)
    for (x, y) in ((X0, YF), (X0, YB), (XT, YF), (XT, YB)): b((x, y, (Z2 + Z3) / 2), (0.5, 0.5, Z3 - Z2), o2.m('Trim'), uv_scale=2)
    # ---- the roofs
    o = top; b = o.mb.box
    b(((XT + X1) / 2, 0, Z2 + 0.04), (X1 - XT, YB - YF, 0.08), o.m('Wood'))
    roof(o, (XT + X1) / 2 + 0.2, 0, Z2 + 0.08, X1 - XT - 0.8, YB - YF - 0.9, 4.0, 0.0, o.m('RoofTile'))
    for (y, s) in ((YF + 0.18, -1), (YB - 0.18, 1)): merlons(o, XT, X1, 'x', y, Z2)
    merlons(o, YF + 0.4, YB - 0.4, 'y', X1 - 0.18, Z2)
    b(((XT + X1) / 2, YF - 0.03, Z2 + 0.02), (X1 - XT, 0.24, 0.2), o.m('Trim'))
    for k in range(1, 7): pinnacle(o, XT + k * 3.4 - (0.1 if k == 6 else 0), YF + 0.15, Z2 + 0.3, 1.05)
    pinnacle(o, X1 - 0.15, YB - 0.15, Z2 + 0.3, 1.05)
    b((cx, 0, Z3 + 0.05), (tw, YB - YF, 0.1), o.m('Paving'), uv_scale=4)
    b((cx, 0, Z3 - 0.12), (tw + 0.5, YB - YF + 0.5, 0.24), o.m('Trim'))
    for y in (YF, YB): merlons(o, X0 + 0.8, XT - 0.8, 'x', y, Z3, 'Stone', 1.4, 0.8, 0.45, 0.95)
    for x in (X0, XT): merlons(o, YF + 0.8, YB - 0.8, 'y', x, Z3, 'Stone', 1.4, 0.8, 0.45, 0.95)
    for (x, y) in ((X0, YF), (X0, YB), (XT, YF), (XT, YB)):              # corner turrets under ribbed cones
        o.mb.lathe((x, y, Z3 - 2.2), [(0.05, 0), (0.95, 1.1), (1.0, 1.3), (1.0, 4.1), (1.12, 4.15), (1.12, 4.35)], o.m('Stone'), 12, uv_v=2)
        o.mb.lathe((x, y, Z3 + 2.15), [(1.12, 0), (0.8, 0.9), (0.42, 1.9), (0.05, 3.0)], o.m('Trim'), 12, uv_v=2)
        o.mb.blob((x, y, Z3 + 5.25), (0.14,) * 3, o.m('Gilt'), 1, 1, 0.0)
        for a in (0.4, 1.97, 3.54, 5.11): b((x + 1.0 * math.cos(a), y + 1.0 * math.sin(a), Z3 + 0.9), (0.1, 0.2, 0.8), o.m('Dark'), (0, 0, a))
    # the King's banner over the tower
    o.mb.cyl((cx, 0, Z3), (cx, 0, Z3 + 7.4), 0.09, 0.05, o.m('Wood'), 8); o.mb.blob((cx, 0, Z3 + 7.5), (0.14,) * 3, o.m('Gilt'), 1, 1, 0.0)
    n = 10; L_, H_ = 3.0, 2.1; wv = lambda u: 0.2 * math.sin(u * 5.0) * u
    for i in range(n):
        for s in (1, -1):
            u0, u1 = i / n, (i + 1) / n; q = [Vector((cx + 0.08 + u * L_, wv(u), Z3 + 5.1 + v * H_ - 0.12 * u)) for u, v in ((u0, 0), (u1, 0), (u1, 1), (u0, 1))]
            if s < 0: q = q[::-1]
            o.mb.face([o.mb.add_v(p) for p in q], [(0, 0), (.1, 0), (.1, 1), (0, 1)], o.m('Salt'), False)
    u = 0.5
    for s in (-1, 1):
        y = wv(u) + s * 0.07
        b((cx + 0.08 + u * L_, y, Z3 + 6.1), (1.0, 0.03, 1.2), o.m('PaintRed'), (0, 0, -0.35)); b((cx + 0.08 + u * L_, y + s * 0.02, Z3 + 6.12), (0.7, 0.03, 0.86), o.m('Salt'), (0, 0, -0.35))
        for (p, q) in ((0, 0), (0.22, 0), (-0.22, 0), (0, 0.26), (0, -0.26)): b((cx + 0.08 + u * L_ + p * 0.94, y + s * 0.04 - p * 0.34, Z3 + 6.12 + q), (0.15, 0.03, 0.19), o.m('ShutterBlue'), (0, 0, -0.35))
