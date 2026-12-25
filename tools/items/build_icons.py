"""Stage 1.89: the pictures of things the captain can carry (godot/assets/items/<id>.png, 160 px, clear ground).
Food, drink and physic are small models lit and rendered here (Cycles on the CPU, a couple of seconds each); the maps are cut from the
game's own chart, browned and laid on parchment.
    python tools/items/build_icons.py [id ...]        (needs bpy, numpy, Pillow)
"""
import math, os, random, sys
import bpy, bmesh
import numpy as np
from mathutils import Vector, noise
from PIL import Image, ImageDraw, ImageFilter
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, 'godot/assets/items')
PX = 160


# ------------------------------------------------------------------ small tools
def mat(col, rough=0.7, bump=0.0, scale=8.0, col2=None, metal=0.0, glass=0.0):
    m = bpy.data.materials.new('m'); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes['Principled BSDF']
    c = tuple(((v / 255) ** 2.2) for v in bytes.fromhex(col)) + (1,)
    b.inputs['Base Color'].default_value = c
    b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = metal
    if glass: b.inputs['Transmission Weight'].default_value = glass
    if col2 or bump:
        n = nt.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = scale; n.inputs['Detail'].default_value = 5
        co = nt.nodes.new('ShaderNodeTexCoord'); nt.links.new(co.outputs['Object'], n.inputs['Vector'])
        if col2:
            r = nt.nodes.new('ShaderNodeValToRGB')
            r.color_ramp.elements[0].position = 0.38; r.color_ramp.elements[1].position = 0.64
            r.color_ramp.elements[0].color = c
            r.color_ramp.elements[1].color = tuple(((v / 255) ** 2.2) for v in bytes.fromhex(col2)) + (1,)
            nt.links.new(n.outputs[0], r.inputs[0]); nt.links.new(r.outputs[0], b.inputs['Base Color'])
        if bump:
            u = nt.nodes.new('ShaderNodeBump'); u.inputs['Strength'].default_value = bump; u.inputs['Distance'].default_value = 0.05
            nt.links.new(n.outputs[0], u.inputs['Height']); nt.links.new(u.outputs[0], b.inputs['Normal'])
    return m


def obj(bm, m, at=(0, 0, 0), rot=(0, 0, 0), smooth=True):
    me = bpy.data.meshes.new('x'); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new('x', me); bpy.context.collection.objects.link(o)
    o.location = at; o.rotation_euler = rot
    me.materials.append(m)
    if smooth:
        for p in me.polygons: p.use_smooth = True
    return o


def ball(r, m, at=(0, 0, 0), sc=(1, 1, 1), rough=0.0, seed=0, rot=(0, 0, 0)):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=5, radius=r)
    for v in bm.verts:
        k = 1 + rough * noise.noise(v.co * (2.2 / r) + Vector((seed, 0, 0)))
        v.co = Vector((v.co.x * sc[0], v.co.y * sc[1], v.co.z * sc[2])) * k
    return obj(bm, m, at, rot)


def lathe(pts, m, at=(0, 0, 0), rot=(0, 0, 0), n=48):
    bm = bmesh.new(); rings = []
    for r, z in pts: rings.append([bm.verts.new((max(r, 1e-4) * math.cos(i * math.tau / n), max(r, 1e-4) * math.sin(i * math.tau / n), z)) for i in range(n)])
    for a, b in zip(rings, rings[1:]):
        for i in range(n): bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    uv = bm.loops.layers.uv.new('UVMap')                      # (once round, and by the length: for the metal of guns)
    for k, f in enumerate(bm.faces):
        for l, (i, j) in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))): l[uv].uv = ((k % n + i) / n, pts[k // n + j][1])
    bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
    return obj(bm, m, at, rot)


def tube(path, r, m, n=16, taper=None):
    path = [Vector(p) for p in path]; bm = bmesh.new(); rings = []
    for i, p in enumerate(path):
        t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        a = t.cross(Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))).normalized(); b = t.cross(a)
        k = r * (taper(i / (len(path) - 1)) if taper else 1)
        rings.append([bm.verts.new(p + (a * math.cos(j * math.tau / n) + b * math.sin(j * math.tau / n)) * k) for j in range(n)])
    for a, b in zip(rings, rings[1:]):
        for i in range(n): bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
    return obj(bm, m)


def box(sx, sy, sz, m, at=(0, 0, 0), rot=(0, 0, 0), bev=0.04):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts: v.co = Vector((v.co.x * sx, v.co.y * sy, v.co.z * sz))
    if bev: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bev, segments=4, profile=0.5, affect='EDGES')
    return obj(bm, m, at, rot)


def arc(r, a0, a1, z=0.0, n=30, c=(0, 0)): return [(c[0] + r * math.cos(a0 + (a1 - a0) * i / n), c[1] + r * math.sin(a0 + (a1 - a0) * i / n), z) for i in range(n + 1)]


# ------------------------------------------------------------------ the things
def bread():
    m = mat('b9743a', 0.8, 0.5, 5, 'd99f5a')
    ball(1.0, m, (0, 0, .5), (1.05, 1.05, .62), .08, 3)
    f = mat('f0d9a8', .95, .4, 14)
    for a in (-.42, 0, .42): tube([(x / 10, a + .06 * math.sin(x), .5 + .63 * math.sqrt(max(.05, 1 - (x / 10 / 1.05) ** 2 - (a / 1.05) ** 2)) - .005) for x in range(-7, 8)], .055, f, taper=lambda t: .3 + math.sin(t * math.pi))
def broa():
    m = mat('8a5a2a', .9, .9, 4, 'd8b06a')
    ball(1.0, m, (-.1, .1, .42), (1, 1, .55), .16, 8)
    ball(.62, m, (.75, -.75, .3), (1, .9, .55), .14, 21)
def biscuit():
    m = mat('c9a060', .9, .35, 9, 'dfbf84'); h = mat('7a5426', 1)
    for i, (x, y, z, r) in enumerate([(-.25, .3, .12, 0), (.25, .05, .36, .5), (-.1, -.2, .6, 1.1)]):
        lathe([(0, -.1), (.8, -.1), (.86, -.05), (.86, .05), (.8, .1), (0, .1)], m, (x, y, z), (0, 0, r))
        if i == 2:
            for a in range(3):
                for b in range(3): ball(.05, h, (x + (a - 1) * .33, y + (b - 1) * .33, z + .1), (1, 1, .5))
def cheese():
    rind = mat('c98f35', .6, .25, 7, 'e0ac50'); paste = mat('f6e3a6', .55, .15, 12)
    n = 60; a0 = .5; bm = bmesh.new(); prof = [(0, -.36), (.98, -.36), (1.06, -.2), (1.06, .2), (.98, .36), (0, .36)]
    ang = [a0 + (math.tau - .95) * i / n for i in range(n + 1)]
    R = [[bm.verts.new((r * math.cos(a), r * math.sin(a), z)) for r, z in prof] for a in ang]
    for p, q in zip(R, R[1:]):
        for i in range(5): bm.faces.new((p[i], q[i], q[i + 1], p[i + 1]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)
    obj(bm, rind, (0, 0, .4), (0, 0, -1.2), False)
    for a in (ang[0], ang[-1]):
        b2 = bmesh.new(); b2.faces.new([b2.verts.new((r * math.cos(a), r * math.sin(a), z)) for r, z in prof]); obj(b2, paste, (0, 0, .4), (0, 0, -1.2), False)
def chourico():
    m = mat('6e1f16', .38, .5, 9, '94321f'); s = mat('d9c79a', .9)
    tube([(.78 * math.cos(t), .9 * math.sin(t), .25) for t in [(-.5 + 1.28 * i / 40) * math.pi * 1.2 for i in range(41)]], .24, m, 24, lambda t: min(1, 5 * min(t, 1 - t) + .35))
    a = -.5 * 1.2 * math.pi; b = .78 * 1.2 * math.pi
    tube([(.78 * math.cos(a), .9 * math.sin(a), .25), (.1, -.7, .3), (-.3, -.2, .28), (.78 * math.cos(b), .9 * math.sin(b), .25)], .035, s)
def fish(at, rot, k, back, belly):
    m = mat(back, .3, .15, 20, belly, .35)
    prof = [(0, 0), (.1, .06), (.2, .3), (.24, .7), (.2, 1.2), (.1, 1.65), (.05, 1.8), (0, 1.85)]
    o = lathe([(r * k, z * k) for r, z in prof], m, at, rot); o.scale = (.55, 1, 1)
    bm = bmesh.new(); v = [bm.verts.new(Vector(p) * k) for p in [(0, 0, 1.72), (0, .34, 2.15), (0, .06, 2.02), (0, -.06, 2.02), (0, -.34, 2.15)]]; bm.faces.new(v)
    t = obj(bm, m, at, rot, False); s = t.modifiers.new('s', 'SOLIDIFY'); s.thickness = .03
    e = mat('101010', .2); q = o.matrix_basis.to_euler().to_matrix()
    for sg in (1, -1): ball(.035 * k, e, Vector(at) + q @ (Vector((.075 * sg, .05, .24)) * k))
def sardines():
    lathe([(0, 0), (1.15, 0), (1.25, .12), (1.2, .12), (1.1, .06), (0, .06)], mat('b5673a', .6, .2, 6))
    for i in range(4): fish((-.95 + .05 * i, -.48 + i * .32, .16 + .02 * i), (0, math.pi / 2, .08 * (i - 1)), .98, '34506a', 'b8c6cc')
def bacalhau():
    m = mat('cdb98a', .85, .6, 7, 'e8dcb8'); bm = bmesh.new()
    out = [(-1.15, 0), (-.95, .42), (-.4, .72), (.2, .58), (.65, .2), (1.0, .42), (1.12, .3), (.95, 0), (1.12, -.3), (1.0, -.42), (.65, -.2), (.2, -.58), (-.4, -.72), (-.95, -.42)]
    bm.faces.new([bm.verts.new((x, y, 0)) for x, y in out]); e = bmesh.ops.extrude_face_region(bm, geom=bm.faces[:])
    for v in e['geom']:
        if isinstance(v, bmesh.types.BMVert): v.co.z += .14
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); o = obj(bm, m, (0, 0, .2), (.12, 0, .45), False); b = o.modifiers.new('b', 'BEVEL'); b.width = .05; b.segments = 3
    tube([(-.95 + i * .15, .03 * math.sin(i), .36) for i in range(12)], .035, mat('8d7a50', .9)).rotation_euler = (.12, 0, .45)
def figs():
    m = mat('4a2a3a', .75, .5, 8, '7a5040')
    for i, (x, y, z) in enumerate([(-.5, .1, .35), (.45, .25, .35), (0, -.5, .35), (.02, .1, .85)]):
        ball(.45, m, (x, y, z), (1, 1, .85), .14, i * 5); ball(.09, mat('6a4a30'), (x, y, z + .42), (1, 1, 1.4))
    ball(.34, mat('d8b890', .8, .4, 20, 'a04a3a'), (.85, -.5, .3), (1, .35, 1), .05, 3, (.3, 0, .6))
def marmelada():
    box(1.7, 1.2, .16, mat('a47a4a', .8, .2, 3, '8a6238'), (0, 0, .08))
    m = mat('a83c18', .22, .05, 4, 'c25a24'); box(.95, .7, .55, m, (-.2, .12, .44), (0, 0, .2), .07); box(.14, .7, .55, m, (.52, -.1, .3), (0, -1.1, .2), .04)
def olives():
    lathe([(0, 0), (.7, 0), (1.0, .4), (1.05, .62), (.97, .62), (.9, .4), (0, .3)], mat('b0633a', .55, .15, 5))
    random.seed(4)
    for i in range(26):
        a = random.random() * math.tau; r = .75 * math.sqrt(random.random())
        ball(.17, mat(random.choice(['5c6a2a', '6f7a30', '3a2a34']), .25), (r * math.cos(a), r * math.sin(a), .56 + .16 * (1 - r)), (1.25, 1, 1), 0, 0, (0, random.random(), a))
def queijada():
    c = mat('d49a4a', .75, .4, 8, 'b87530'); f = mat('f2cf6a', .4, .3, 5, 'a8642a')
    for x, y, z in [(-.45, .25, 0), (.5, .1, 0), (0, -.4, .38)]:
        lathe([(0, 0), (.42, 0), (.58, .3), (.5, .3), (.46, .24), (0, .24)], c, (x, y, z)); ball(.48, f, (x, y, z + .22), (1, 1, .3), .05, x * 9)
def lemons():
    m = mat('e8c62a', .4, .25, 24, 'f0d648')
    for x, y, r in [(-.5, .2, .4), (.45, .35, -.5)]:
        o = lathe([(0, -.72), (.1, -.66), (.36, -.45), (.5, 0), (.36, .45), (.1, .64), (.07, .74), (0, .76)], m, (x, y, .5), (1.4, 0, r))
    o = lathe([(0, 0), (.5, 0), (.36, -.45), (.1, -.64), (0, -.7)], m, (.1, -.62, .46), (1.25, 0, .15)); d = Vector((0, 0, 1)); d.rotate(o.rotation_euler)
    p = Vector((.1, -.62, .46)); lathe([(0, 0), (.5, 0), (.5, .012), (0, .012)], mat('f8f0c8', .5), p, o.rotation_euler)
    lathe([(0, .012), (.43, .012), (.43, .026), (0, .026)], mat('f2dc60', .25, .3, 16, 'e6c83a'), p, o.rotation_euler)
    ball(.2, mat('3f6a2a', .5), (-.9, -.35, .3), (1.6, .7, .12), 0, 0, (0, .3, .6))
def water():
    m = mat('7a4c28', .65, .4, 4, '5e381c')
    ball(.85, m, (0, 0, .8), (.95, .5, 1), .07, 2); lathe([(.26, 0), (.17, .2), (.16, .42), (.2, .44), (.2, .5), (0, .5)], m, (.05, 0, 1.5)); lathe([(.14, 0), (.12, .2), (0, .2)], mat('c8a878'), (.05, 0, 1.98))
    s = mat('3c2414', .7); tube([(-.8, 0, .7), (-1.0, 0, 1.4), (-.6, .1, 2.1), (.1, .15, 2.3), (.7, .1, 2.0), (1.0, 0, 1.4), (.8, 0, .7)], .05, s); tube([(.24 * math.cos(a), .24 * math.sin(a), 1.56) for a in [i * math.tau / 20 for i in range(21)]], .045, s)
def bottle(col, straw):
    g = mat(col, .08, 0, 1); lathe([(0, 0), (.58, 0), (.68, .15), (.68, .75), (.5, 1.1), (.2, 1.35), (.16, 1.95), (.21, 1.97), (.21, 2.07), (0, 2.07)], g)
    if straw:
        w = mat('c8a75e', .9, .6, 14, 'a98644')
        for i in range(9): z = .06 + i * .09; tube([(.7 * math.cos(a), .7 * math.sin(a), z) for a in [k * math.tau / 40 for k in range(41)]], .055, w)
    lathe([(.13, 0), (.13, .16), (0, .16)], mat('b98d5a', .9), (0, 0, 2.05))
def red_wine(): bottle('3a0c14', True)
def madeira():
    bottle('4a2a10', False); box(.62, .03, .42, mat('ece0c0', .9, .1, 5), (-.33, -.6, .55), (0, 0, -.5), .0); tube([(.19 * math.cos(a), .19 * math.sin(a), 1.6) for a in [k * math.tau / 20 for k in range(21)]], .05, mat('8c1c1c', .5))
def spiced_wine():
    m = mat('9a9a92', .32, .1, 5, None, .85)
    lathe([(0, 0), (.6, 0), (.62, .1), (.55, .2), (.62, .6), (.6, 1.2), (.64, 1.3), (.57, 1.3), (.54, 1.15), (0, 1.12)], m); lathe([(0, 1.14), (.55, 1.14), (.55, 1.17), (0, 1.17)], mat('6a1420', .12))
    tube([(.58, 0, 1.05), (.95, 0, 1.05), (1.05, 0, .75), (.95, 0, .4), (.58, 0, .35)], .07, m)
    tube([(-.2, .1, 1.15), (.1, -.1, 1.75)], .06, mat('8a4c20', .8)); ball(.3, mat('d87a20', .5, .3, 20), (-.15, -.25, 1.2), (1, 1, .2))
def bandage():
    m = mat('efe6d0', .95, .5, 30, 'ddd0b4')
    for x, y, z, r in [(-.45, .2, .42, .4), (.5, .1, .42, -.3), (0, -.45, .42, 1.2)]:
        p = [(0, -.5), (.4, -.5)] + [(.42, -.48), (.42, .48)] + [(.4, .5), (0, .5)]
        lathe(p, m, (x, y, z), (math.pi / 2, 0, r)); d = Vector((0, 0, 1)); d.rotate(bpy.context.collection.objects[-1].rotation_euler)
        q = mat('b8a888', .95); c = Vector((x, y, z))
        for s in (.14, .24, .33):
            o = tube([(s * math.cos(a), s * math.sin(a), .51) for a in [k * math.tau / 30 for k in range(31)]], .012, q); o.location = c; o.rotation_euler = bpy.context.collection.objects[-2].rotation_euler if False else (math.pi / 2, 0, r)
def pot(col, cloth):
    lathe([(0, 0), (.6, 0), (.8, .3), (.82, .8), (.65, 1.1), (.7, 1.2), (0, 1.2)], mat(col, .35, .1, 5)); c = mat(cloth, .9, .3, 12)
    lathe([(.92, 1.0), (.78, 1.12), (.72, 1.24), (.5, 1.32), (0, 1.34)], c); tube([(.74 * math.cos(a), .74 * math.sin(a), 1.13) for a in [k * math.tau / 30 for k in range(31)]], .04, mat('8a2a1e', .8))
def honey_salve():
    pot('d9cfae', 'e6d6a8'); box(.55, .04, .4, mat('f0e6c8', .9), (-.42, -.68, .55), (0, 0, -.52), 0); ball(.14, mat('d8921a', .2), (-.44, -.72, .56), (1, .4, 1))
def theriac():
    lathe([(0, 0), (.5, 0), (.52, .08), (.4, .2), (.5, .5), (.52, 1.3), (.42, 1.45), (.5, 1.55), (.5, 1.65), (.3, 1.8), (.1, 1.9), (.12, 2.0), (0, 2.05)], mat('e8e2d2', .2, .02, 3))
    b = mat('28508c', .3)
    for z in (.42, .62, 1.12, 1.28): tube([(.515 * math.cos(a), .515 * math.sin(a), z) for a in [k * math.tau / 40 for k in range(41)]], .022, b)
    tube([(.53 * math.cos(a), .53 * math.sin(a), .87 + .1 * math.sin(a * 9)) for a in [k * math.tau / 120 for k in range(121)]], .035, b)
def willow_bark():
    m = mat('6a5236', .9, .8, 6, '94764c'); i = mat('c89a5c', .8, .2, 8)
    for k in range(6): tube([(-1.0 + .05 * k, (k % 3 - 1) * .3, .2 + .3 * (k // 3)), (0, (k % 3 - 1) * .3 + .05 * math.sin(k), .22 + .3 * (k // 3)), (1.0 - .08 * k, (k % 3 - 1) * .3, .2 + .3 * (k // 3))], .15, m if k % 2 else i, 10)
    for x in (-.35, .4): tube([(x, .55 * math.cos(a), .36 + .42 * math.sin(a)) for a in [q * math.tau / 24 for q in range(25)]], .045, mat('d9c79a', .9))
    for s in (0, .25): ball(.2, mat('6f8a45', .6), (.75, -.7 + s, .3 + s), (2.2, .5, .1), 0, 0, (0, .2, .5 + s))
def rhubarb():
    m = mat('8a4a1e', .85, .7, 5, 'b87830'); c = mat('e8a040', .6, .4, 18, 'c06a20')
    ball(.5, m, (-.4, .2, .5), (1.6, .9, .9), .3, 5, (0, .1, .4)); ball(.32, m, (.55, .45, .3), (1.5, .9, .9), .3, 9, (0, 0, -.4))
    for x, y in [(.25, -.55), (.8, -.3)]: lathe([(0, 0), (.36, 0), (.4, .06), (.36, .13), (0, .13)], c, (x, y, .12), (.25, 0, 0))
def cordial():
    lathe([(0, 0), (.42, 0), (.6, .3), (.55, .65), (.18, .95), (.13, 1.45), (.2, 1.5), (0, 1.5)], mat('c0405a', .06, 0, 1)); lathe([(.12, 0), (.16, .22), (0, .26)], mat('b98d5a', .9), (0, 0, 1.46))
    r = mat('d86a80', .6)
    for i in range(7): a = i * .9; ball(.2, r, (.75 + .1 * math.cos(a), -.42 + .1 * math.sin(a), .16 + .02 * i), (1, .8, .5), 0, 0, (.4, .3, a))
def surgeon_roll():
    l = mat('6a3f22', .7, .35, 5, '4e2c16'); st = mat('c8ccd0', .22, 0, 1, None, .95); w = mat('3a2416', .5)
    box(2.3, 1.5, .1, l, (0, 0, .06), (0, 0, 0), .04); tube([(1.15, -.75, .2), (1.15, .75, .2)], .2, l)
    for i, x in enumerate((-.85, -.5, -.15, .2, .55)):
        tube([(x, -.55, .17), (x, .0, .17)], .065, w); tube([(x, .0, .17), (x + (.1 if i % 2 else 0), .62, .17)], .045, st, 10, lambda t: 1 - .7 * t)
    tube([(-1.1, -.1, .19), (.85, -.1, .19)], .05, l)
def letter():
    p = mat('efe3c2', .9, .1, 4); box(1.8, 1.2, .07, p, (0, 0, .1), (.1, 0, .3), .02)
    d = mat('cbb98c', .9)
    for a, b in [((-.88, .56), (0, -.05)), ((.88, .56), (0, -.05))]: tube([(a[0], a[1], .05), (b[0], b[1], .05)], .012, d).rotation_euler = (.1, 0, .3); bpy.context.collection.objects[-1].location = (0, 0, .1)
    ball(.2, mat('2c6a3a', .3, .2, 8), (.02, -.05, .17), (1, 1, .3), .12, 3)


THINGS = [bread, broa, biscuit, cheese, chourico, sardines, bacalhau, figs, marmelada, olives, queijada, lemons, water, red_wine, madeira, spiced_wine,
          bandage, honey_salve, theriac, willow_bark, rhubarb, cordial, surgeon_roll, letter]


def studio():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.cycles.samples = 40; s.cycles.use_denoising = False
    s.render.resolution_x = s.render.resolution_y = PX * 2; s.render.film_transparent = True; s.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.95, .93, .9, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .55
    for loc, e, size, col in [((-4, -3, 6), 420, 3, (1, .95, .86)), ((4, -1, 3), 90, 4, (.85, .9, 1)), ((1, 5, 4), 160, 2, (1, 1, 1))]:
        l = bpy.data.lights.new('l', 'AREA'); l.energy = e; l.size = size; l.color = col; o = bpy.data.objects.new('l', l); s.collection.objects.link(o); o.location = loc
        o.rotation_euler = (-Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    return s


def frame(s):
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); pts = []
    for o in s.objects:
        if o.type == 'MESH': pts += [o.matrix_world @ v.co for v in o.evaluated_get(dg).data.vertices]
    d = Vector((.35, -1, .72)).normalized(); q = d.to_track_quat('Z', 'Y'); inv = q.to_matrix().inverted(); L = [inv @ p for p in pts]
    x0, x1 = min(p.x for p in L), max(p.x for p in L); y0, y1 = min(p.y for p in L), max(p.y for p in L)
    c = bpy.data.cameras.new('c'); c.type = 'ORTHO'; c.ortho_scale = max(x1 - x0, y1 - y0) * 1.1; o = bpy.data.objects.new('c', c); s.collection.objects.link(o)
    o.rotation_euler = q.to_euler(); o.location = q.to_matrix() @ Vector(((x0 + x1) / 2, (y0 + y1) / 2, max(p.z for p in L) + 10)); c.clip_end = 100; s.camera = o


def picture(f):
    s = studio(); f(); frame(s); t = '/tmp/_item.png'; s.render.filepath = t; bpy.ops.render.render(write_still=True)
    im = Image.open(t).convert('RGBA'); a = np.asarray(im).astype(np.float32); al = a[..., 3:4] / 255
    im = Image.fromarray(np.concatenate([a[..., :3] * al, a[..., 3:4]], -1).astype(np.uint8), 'RGBA').resize((PX, PX), Image.LANCZOS)       # (premultiplied while it is made smaller)
    a = np.asarray(im).astype(np.float32); al = np.maximum(a[..., 3:4], 1) / 255; im = Image.fromarray(np.concatenate([np.clip(a[..., :3] / al, 0, 255), a[..., 3:4]], -1).astype(np.uint8), 'RGBA')
    edge = im.getchannel('A').filter(ImageFilter.MaxFilter(3)); o = Image.new('RGBA', im.size, (54, 34, 18, 0)); o.putalpha(edge.point(lambda v: int(v * .75))); o.alpha_composite(im)
    o.save(os.path.join(OUT, f.__name__ + '.png'))


# ------------------------------------------------------------------ maps, from the game's chart: lon west, east, lat south, north
MAPS = {'map_portugal': (-12.5, -4, 36, 42.5), 'map_strait': (-11, 4, 31, 44), 'map_islands': (-33, -10, 13, 41), 'map_guinea': (-20, 14, -8, 22), 'map_flanders': (-8, 6, 47, 54), 'map_west_med': (2, 18, 35.5, 45),
        'map_levant': (12, 37, 30, 46), 'map_india': (14, 80, -37, 26), 'map_west': (-72, -28, -20, 52)}


def maps(which):
    import json
    Image.MAX_IMAGE_PIXELS = None; w = Image.open(os.path.join(ROOT, 'godot/assets/textures/world_map.png')).convert('RGB'); W, H = w.size
    t = json.load(open(os.path.join(ROOT, 'godot/data/terrain.json'))); deg, x0, z0, cell = 1500.0, t['x0'], t['z0'], t['map_cell']
    rng = np.random.default_rng(1502)
    for k, (lo0, lo1, la0, la1) in MAPS.items():
        if which and k not in which: continue
        px = lambda lon, lat: (((lon + 20) * deg - x0) / cell, ((36 - lat) * deg - z0) / cell)
        a, b = px(lo0, la1), px(lo1, la0); n = 132; cx, cy = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2; r = max(b[0] - a[0], b[1] - a[1]) / 2
        c = np.asarray(w.crop((int(cx - r), int(cy - r), int(cx + r), int(cy + r))).resize((n * 2, n * 2), Image.BILINEAR)).astype(np.float32)
        sea = c[..., 2] > c[..., 0] * 1.25; land = ~sea
        g = np.asarray(Image.fromarray((land * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))).astype(np.float32) / 255; soft = np.asarray(Image.fromarray((land * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(7))).astype(np.float32) / 255
        base = np.array([222, 205, 160.]) * (1 - g[..., None]) + np.array([196, 158, 96.]) * g[..., None]; base -= ((soft * (1 - g)) * 60)[..., None] * np.array([.6, .5, .3]); line = np.clip(1 - abs(g - .5) * 2.6, 0, 1)[..., None]; base = base * (1 - line) + np.array([74, 44, 20.]) * line
        base += rng.normal(0, 4, base.shape[:2])[..., None]; m = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8)); d = ImageDraw.Draw(m, 'RGBA'); q = (n * 1.45, n * 1.5) if k != 'map_india' else (n * .5, n * 1.2)
        for i in range(16): d.line([q, (q[0] + 900 * math.cos(i * math.tau / 16), q[1] + 900 * math.sin(i * math.tau / 16))], fill=(150, 50, 30, 70) if i % 2 else (40, 60, 90, 90), width=1)
        for i in range(8): t_ = i * math.tau / 8; R = 24 if i % 2 == 0 else 14; d.polygon([(q[0] + R * math.cos(t_), q[1] + R * math.sin(t_)), (q[0] + 6 * math.cos(t_ + .4), q[1] + 6 * math.sin(t_ + .4)), q], fill=(150, 40, 28, 230)); d.polygon([(q[0] + R * math.cos(t_), q[1] + R * math.sin(t_)), (q[0] + 6 * math.cos(t_ - .4), q[1] + 6 * math.sin(t_ - .4)), q], fill=(30, 50, 86, 230))
        d.rectangle([3, 3, n * 2 - 4, n * 2 - 4], outline=(74, 44, 20, 255), width=3); m = m.resize((n, n), Image.LANCZOS)
        im = Image.new('RGBA', (PX, PX), (0, 0, 0, 0)); d = ImageDraw.Draw(im); d.rectangle([12, 14, 147, 145], fill=(206, 184, 134, 255), outline=(70, 44, 22, 255)); im.paste(m, (14, 14))
        for y in (4, 141):            # rolled ends
            for j in range(15): s = math.sin((j + .5) / 15 * math.pi); d.line([(7, y + j), (152, y + j)], fill=(int(120 + 110 * s), int(96 + 100 * s), int(56 + 84 * s), 255))
            d.rectangle([6, y, 153, y + 15], outline=(70, 44, 22, 255))
        im.save(os.path.join(OUT, k + '.png'))


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True); want = [a for a in sys.argv[1:] if not a.startswith('-')]
    for f in THINGS:
        if not want or f.__name__ in want: picture(f)
    maps(want)
