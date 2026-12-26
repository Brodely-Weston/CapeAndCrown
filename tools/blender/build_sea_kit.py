"""Stage 2.29: a culture's town kit as it is seen from the sea.

The open world shows a town that can be walked in (data/town_layouts.json) with the same buildings in the same places, but nobody goes
indoors there: this takes each building of the kit (assets/towns/kit_<kit>.glb: storeys, roof, doors, side windows), shuts its doors,
throws away every face that can't be seen from outside, and the small mouldings with them, and joins what is left into one light mesh.
  <T>          the building        <T>_SideL / <T>_SideR   the windows of a side with no neighbour
  <piece>      what of the kit's street furniture is big enough to be seen (PIECES)
Materials carry names only (Plaster, RoofTile, ...): in the game they are props.glb's, so nothing is loaded twice.

  python build_sea_kit.py [kit] [godot folder]   (in blender: --background --python build_sea_kit.py -- iberia)      ->  assets/towns/sea_<kit>.glb
"""
import bpy, bmesh, sys, os, json, math
from mathutils import Vector
from mathutils.bvhtree import BVHTree

args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else ([] if 'blender' in os.path.basename(sys.argv[0]).lower() else sys.argv[1:])
KIT = args[0] if args else 'iberia'
GODOT = args[1] if len(args) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'godot')
SMALL = 0.30                     # loose parts smaller than this across are left out
DIRS = [Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))) for e in (0.03, 0.35, 0.8) for a in [k * math.tau / 16 for k in range(16)]] + [Vector((0, 0, 1))]
INTO = {'Window': 'Dark', 'Iron': 'Dark', 'Floorboards': 'Wood', 'TileFloor': 'Trim', 'Slab': 'Trim', 'Limewash': 'Plaster', 'Marble': 'Trim',
        'Linen': 'Canvas', 'Cloth': 'Canvas', 'Leather': 'Wood', 'SignWood': 'Wood', 'Terracotta': 'RoofTile'}
PIECES = ['fountain_big', 'fountain_wall', 'fountain_small', 'wellhead', 'lavadouro', 'cruzeiro', 'pelourinho_stone', 'orange_tree', 'tree_bed', 'hedge', 'flowerbed',
          'pergola', 'kitchen_garden', 'haystack_small', 'stall_fruit', 'stall_fish', 'stall_cloth', 'stall_pots', 'stall_bread', 'quay_crane', 'timber_stack', 'plank_stack',
          'ship_on_stocks', 'ropewalk', 'net_rack', 'boat_upturned', 'kiln', 'oxcart', 'street_arch']          # what is big enough to be seen from a ship
GOODS = {'Bread', 'Fish', 'Produce2', 'Produce3', 'Produce4', 'Orange', 'Pewter', 'Copper', 'Wool', 'Straw', 'Hay', 'Net', 'Clay', 'Tar', 'OldRope', 'Fire', 'Leaves', 'FlowerRed', 'FlowerBlue'}

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.join(GODOT, 'assets/towns/kit_%s.glb' % KIT))
meta = json.load(open(os.path.join(GODOT, 'data/kits/%s_models.json' % KIT)))['buildings']
src = {o.name: o for o in bpy.data.objects if o.type == 'MESH'}
mats = {}


def mat(name):
    name = INTO.get(name, name)
    if name not in mats:
        m = bpy.data.materials.new('sea ' + name)
        o = bpy.data.materials.get(name)
        c = (0.6, 0.6, 0.6, 1)
        if o and o.use_nodes:
            for n in o.node_tree.nodes:
                if n.type == 'BSDF_PRINCIPLED': c = tuple(n.inputs['Base Color'].default_value)
        m.use_nodes = True
        for n in m.node_tree.nodes:
            if n.type == 'BSDF_PRINCIPLED': n.inputs['Base Color'].default_value = c
        m.diffuse_color = c
        mats[name] = m
    return mats[name]


def gather(parts, goods=False):
    """parts: [(object, matrix)] -> one bmesh with our own material slots"""
    bm = bmesh.new()
    slots = []
    uv = bm.loops.layers.uv.new('UVMap')
    for o, x in parts:
        t = bmesh.new()
        t.from_mesh(o.data)
        t.transform(x @ o.matrix_world)
        tu = t.loops.layers.uv.active
        names = [m.name for m in o.data.materials]
        vs = [bm.verts.new(v.co) for v in t.verts]
        for f in t.faces:
            n = names[f.material_index]
            if n in GOODS and not goods: continue
            m = mat(n)
            if m not in slots: slots.append(m)
            try: g = bm.faces.new([vs[v.index] for v in f.verts])
            except ValueError: continue
            g.material_index = slots.index(m)
            if tu:
                for a, b in zip(g.loops, f.loops): a[uv].uv = b[tu].uv
        t.free()
    bm.verts.index_update(); bm.faces.index_update(); bm.normal_update()
    return bm, slots


def lighten(bm, slots):
    """What can't be seen from outside goes, and the small loose parts."""
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bm.normal_update()
    # loose parts by size
    seen = set(); gone = []
    for f0 in bm.faces:
        if f0 in seen: continue
        st = [f0]; seen.add(f0); part = []
        while st:
            f = st.pop(); part.append(f)
            for e in f.edges:
                for g in e.link_faces:
                    if g not in seen: seen.add(g); st.append(g)
        vs = [v.co for f in part for v in f.verts]
        size = Vector([max(v[i] for v in vs) - min(v[i] for v in vs) for i in range(3)])
        s = sorted(size)
        tile = slots[part[0].material_index].name == 'sea RoofTile'            # (the rows of tile ends along the eaves)
        if slots[part[0].material_index].name.startswith('sea Foliage'): continue
        if s[2] < (0.5 if tile else SMALL) or s[1] < 0.075: gone += part
    bmesh.ops.delete(bm, geom=gone, context='FACES')
    tree = BVHTree.FromBMesh(bm)
    gone = []
    for f in bm.faces:
        if slots[f.material_index].name.startswith('sea Foliage'): continue
        if f.normal.z < -0.7: gone.append(f); continue        # (undersides: never seen from a ship)
        c = f.calc_center_median()
        pts = [c] + [c.lerp(v.co, 0.85) for v in f.verts]
        ok = False
        for p in pts:
            for d in DIRS:
                if d.dot(f.normal) <= 0.02: continue
                if tree.ray_cast(p + f.normal * 0.004 + d * 0.002, d, 60.0)[0] is None: ok = True; break
            if ok: break
        if not ok: gone.append(f)
    bmesh.ops.delete(bm, geom=gone, context='FACES')
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(2.0), use_dissolve_boundaries=False, verts=bm.verts, edges=bm.edges, delimit={'MATERIAL', 'NORMAL'})
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')


def finish(bm, slots, name, most=0):
    me = bpy.data.meshes.new(name)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(me); n = len(bm.faces); bm.free()
    for m in slots: me.materials.append(m)
    for p in me.polygons: p.use_smooth = False
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    if most and n > most * 1.12:            # (a stall's fruit, a crane's ropes; never a building: its walls would go too)
        d = o.modifiers.new('d', 'DECIMATE'); d.ratio = most / n
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier='d')
        n = len(o.data.polygons)
    # slots left empty by what was thrown away
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.material_slot_remove_unused()
    o.select_set(False)
    return o, n


from mathutils import Matrix
made = []
for t, m in meta.items():
    parts = [(src['%s_L%d' % (t, k)], Matrix()) for k in range(len(m['levels']))]
    if t + '_Roof' in src: parts.append((src[t + '_Roof'], Matrix()))
    face = m['size'][1] * 0.5 - m.get('porch', 0.0)
    for d in m['doors']:
        parts.append((src[t + '_Door'], Matrix.Translation((d['x'], -(face - 0.16), m['levels'][0])) @ Matrix.Rotation(0.0 if d['dir'] > 0 else math.pi, 4, 'Z')))
    bm, slots = gather(parts)
    before = sum(len(f.verts) - 2 for f in bm.faces)
    lighten(bm, slots)
    o, n = finish(bm, slots, 'Sea_' + t)
    made.append(o)
    side = []
    for e in 'LR':
        s = src.get('%s_Side%s' % (t, e))
        if not s: continue
        b2, sl = gather([(s, Matrix())])
        lighten(b2, sl)
        o2, n2 = finish(b2, sl, 'Sea_%s_Side%s' % (t, e))
        made.append(o2); side.append(n2)
    print('SEA', t, before, '->', n, side, len(o.data.materials))
for t in PIECES:
    bm, slots = gather([(src[t], Matrix())], True)
    before = sum(len(f.verts) - 2 for f in bm.faces)
    lighten(bm, slots)
    o, n = finish(bm, slots, 'Sea_' + t, 1500 if t == 'ship_on_stocks' else 700)
    made.append(o)
    print('SEA piece', t, before, '->', n)
for o in list(bpy.data.objects):
    if o not in made: bpy.data.objects.remove(o)
for o in made: o.data.name = o.name
for n, m in list(mats.items()):
    if n in bpy.data.materials: bpy.data.materials[n].name = 'kit ' + n
    m.name = n
for img in list(bpy.data.images): bpy.data.images.remove(img)
out = os.path.join(GODOT, 'assets/towns/sea_%s.glb' % KIT)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_yup=True, export_apply=True, export_animations=False, use_selection=True)
print('SEA wrote', out, os.path.getsize(out))
