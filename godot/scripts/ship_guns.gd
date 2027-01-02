class_name ShipGuns
extends Node3D
## Stage 1.94: the guns fitted in a ship's cannon slots, standing on her deck; and how shot shows on her.
##
## A detailed ship (tools/blender/build_ship_hd.py) has places for guns: GunMount_<P|S|B>_<n>, on the deck at the inside of the bulwark (port, starboard, bow), each with a child
## Rail_... at the top of the rail, and GunPort_<P|S|B>_<n>, the piece of bulwark that closes the port there. They stay empty until something is fitted: then each set in her
## slots (Guns.sets) fills the next mounts of its side, half to port and half to starboard, with the model of that very gun (assets/models/guns.glb, build_ship_guns.py). A gun on a
## Stage 1.98: for ships of many guns they are drawn together: all of one kind aboard are one MultiMesh, near to as they are, from NEAR on as a plain shape of 100 triangles or so
## without outline or shadow; and all her shut ports are one mesh (kept, for others of her type with the same ports shut).
## (Stage 2.18) What a gun is made of and how it has kept shows on it: assets/textures/guns, laid over the model's own metal (_metal).
## carriage stands on the deck and its port is opened; a swivel gun goes into the socket in the rail and the port stays shut. Ships without mounts are left as they are.

const MODELS := "res://assets/models/guns.glb"
const NEAR := 75.0                        # metres beyond which guns are drawn as plain shapes
const FAR := 420.0                        # ... and beyond which not at all
const RECOIL := [0.45, 1.3]               # how far a gun on a carriage runs back when it is fired: at least, at most (Stage 2.16: until her muzzle is inboard, if the deck allows it)
const OUT_FROM := 0.62                    # (shares of the time it takes to load: she is heaved out to the port again from here ..
const OUT_TO := 0.86                      # .. to here, in HEAVES pulls)
const HEAVES := 4.0

static var _stock := {}                   # kind -> {mesh (with her materials), far, muzzle, swivel, back, half}
static var _aboard := {}                  # whose ("player" or an NPC ship's uid) -> ShipGuns

var whose = null
var _model: Node3D
var _mounts := {}                         # side letter -> [{at: Node3D, rail: Node3D, port: Node3D}]
var _guns: Array = []                     # {mesh, lot: MultiMesh, i: its place in it, kind, side, slot, k, rest: Transform3D, swivel, kick}
var on_deck: Array = []                   # those of them that are not under a deck, in anybody's way
var _drawn: Array = []                    # the nodes that draw them
var _shut: MeshInstance3D                 # her shut ports, all in one
var _built := ""                          # what she is built of (Shipwright.dress), if not as her model is
static var _shut_kept := {}               # model file + which are shut -> WeakRef of their mesh
var _sig := ""
var _plan := ""                           # (the same without what they are made of: for the deck they stand on)


static func has_mounts(model: Node3D) -> bool:
	return model.find_child("GunMount_*", true, false) != null


## The guns aboard a model, if it has been armed.
static func on(model: Node3D) -> ShipGuns:
	return model.get_node_or_null("ShipGuns") as ShipGuns


## Put into her mounts what is fitted in her slots (or take it out). whose: "player", or an NPC ship's uid, for Combat to find her muzzles by. null if she has no mounts.
static func arm(model: Node3D, fittings: Dictionary, whose_ = null) -> ShipGuns:
	var g := on(model)
	if g == null:
		if not has_mounts(model): return null
		g = ShipGuns.new()
		g.name = "ShipGuns"
		model.add_child(g)
		g._model = model
		g._read()
	if whose_ != null:
		g.whose = whose_
		_aboard[whose_] = g
	g.fit(fittings)
	return g


static func of(whose_) -> ShipGuns:
	var g = _aboard.get(whose_)
	return g if g != null and is_instance_valid(g) and g.is_inside_tree() else null


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and whose != null and is_same(_aboard.get(whose), self): _aboard.erase(whose)


static func _gun(kind: String) -> Dictionary:
	if _stock.is_empty():
		var sc: Node = (load(MODELS) as PackedScene).instantiate()
		for mi: MeshInstance3D in sc.find_children("Gun_*", "MeshInstance3D", true, false):
			var id := String(mi.name).substr(4)
			var mesh := mi.mesh.duplicate() as Mesh
			for i in mesh.get_surface_count(): mesh.surface_set_material(i, _metal(_named(mi.mesh.surface_get_material(i)), id, false))
			var plain := (sc.find_child("Far_" + id, true, false) as MeshInstance3D).mesh.duplicate() as Mesh
			for i in plain.get_surface_count():
				var mat := _named(plain.surface_get_material(i))
				mat.next_pass = null
				plain.surface_set_material(i, _metal(mat, id, true))
			var box := mi.mesh.get_aabb()
			_stock[id] = {"mesh": mesh, "far": plain, "muzzle": (mi.get_node("Muzzle_" + id) as Node3D).position, "swivel": mi.has_node("Swivel_" + id), "back": box.end.z, "half": maxf(-box.position.x, box.end.x)}
		sc.free()
	if not _stock.has(kind) and _stock.has(Guns.base(kind)): _stock[kind] = _made_of(_stock[Guns.base(kind)], kind)
	return _stock.get(kind, {})


## The same gun in another metal, or another state.
static func _made_of(G: Dictionary, kind: String) -> Dictionary:
	var out := G.duplicate()
	for what: String in ["mesh", "far"]:
		out[what] = (G[what] as Mesh).duplicate()
		for i in (out[what] as Mesh).get_surface_count():
			var m := (G[what] as Mesh).surface_get_material(i)
			(out[what] as Mesh).surface_set_material(i, _metal(m, kind, what == "far"))
	return out


const LOOKS := "res://assets/textures/guns/"
const DARKER := {"Bronze": 0.80, "BronzeOld": 0.60, "IronGun": 0.62, "Iron": 0.55}      # the metals of the model: old bronze has gone brown, straps are black
const SHEEN := {"pristine": 0.55, "worn": 0.3, "rusty": 0.1, "ruined": 0.0}
static var _metals := {}

## A metal in a state, out of the metal's sheet (a column for each state; above the colour, below the relief): a texture of its own, for it is laid on over and over.
static func _sheet(look: String, row: int) -> Texture2D:
	if _sheets.is_empty(): ready_looks()
	return _sheets.get("%s %d" % [look, row])


static var _sheets := {}

## Every sheet cut up at once, behind the loading screen (main.gd: _preload_hulls), so that a strange ship heaving in sight costs nothing.
static func ready_looks() -> void:
	if not _sheets.is_empty(): return
	for metal: String in Guns.data().metals:
		var im := (load(LOOKS + metal + ".png") as Texture2D).get_image()
		if im == null: continue
		if im.is_compressed(): im.decompress()
		for state: String in Guns.data().states:
			for row in 2: _sheets["%s_%s %d" % [metal, state, row]] = _square(im, "%s_%s" % [metal, state], row)


static func _square(im: Image, look: String, row: int) -> Texture2D:
	var n := im.get_height() / 2
	im = im.get_region(Rect2i(Guns.data().states.keys().find(look.get_slice("_", 1)) * n, row * n, n, n))
	im.generate_mipmaps(row == 1)
	var t := ImageTexture.create_from_image(im)
	t.resource_name = look
	return t


## What stands for one of the model's materials on a gun of this kind: iron parts of a bronze gun are ordinary iron, as well or badly kept as she is; wood is wood.
static func _metal(src: Material, kind: String, plain_: bool) -> Material:
	var of := String(src.resource_name)
	if not DARKER.has(of): return src
	var iron := of.begins_with("Iron")
	var metal := Guns.metal(kind) if of != "Iron" and iron == (Guns.plain(kind) != "bronze") else ("iron" if iron else "bronze")
	var look := "%s_%s" % [metal, Guns.state(kind)]
	var k := "%s %s %s" % [look, of, plain_]
	if not _metals.has(k):
		var m := src.duplicate() as ShaderMaterial
		m.set_shader_parameter("albedo", Color(DARKER[of], DARKER[of], DARKER[of]))
		m.set_shader_parameter("albedo_texture", _sheet(look, 0))
		m.set_shader_parameter("use_texture", true)
		m.set_shader_parameter("specular_amount", SHEEN[Guns.state(kind)] * (0.4 if of == "Iron" or int(Guns.data().metals[metal].rank) == 0 else 1.0))
		if not plain_:
			m.set_shader_parameter("normal_map", _sheet(look, 1))
			m.set_shader_parameter("use_normal_map", true)
			m.set_shader_parameter("normal_strength", 0.55)
		_metals[k] = m
	return _metals[k]


## A model's material as the game draws it, under the name it had there.
static func _named(src: Material) -> Material:
	var m := ToonMaterials.convert_material(src).duplicate() as Material
	m.resource_name = src.resource_name
	return m


func _read() -> void:
	for m: Node3D in _model.find_children("GunMount_*", "", true, false):
		var p := String(m.name).split("_")
		if not _mounts.has(p[1]): _mounts[p[1]] = []
		(_mounts[p[1]] as Array).append({"n": int(p[2]), "at": m, "rail": m.find_child("Rail_*", false, false), "port": _model.find_child("GunPort_%s_%s" % [p[1], p[2]], true, false), "open": _model.find_child("GunOpen_%s_%s" % [p[1], p[2]], true, false)})
	for k in _mounts: (_mounts[k] as Array).sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.n < b.n)


func fit(fittings: Dictionary) -> void:
	var sets := Guns.sets(fittings)
	var sig := str(sets)
	if sig == _sig: return
	_sig = sig
	_plan = str(sets.map(func(p: Dictionary) -> Array: return [p.slot, Guns.base(p.kind), p.n]))
	for n: Node in _drawn: n.queue_free()
	_drawn.clear()
	_guns.clear()
	# (Stage 2.20: a ship with mounts in her bow and on her sides, a galleass, has every set shared out between them)
	var all := 0
	for side: String in _mounts: all += (_mounts[side] as Array).size()
	var both: bool = _mounts.has("B") and _mounts.size() > 1
	var shared: Array = Guns.shared(sets, (_mounts.B as Array).size(), all) if both else []
	for side: String in _mounts:
		var list: Array = _mounts[side]
		var i := 0
		for m: Dictionary in list:
			_open(m, false)
		for s: Dictionary in sets:
			var G := _gun(s.kind)
			if G.is_empty(): continue
			var here := int(s.n) if side == "B" else int(ceil(int(s.n) / 2.0))
			if both:
				for q: Dictionary in shared: if q.slot == s.slot: here = int(q.n) if side == "B" else int(q.side)
			for k in here:
				if i >= list.size(): break                       # (more guns than places for them: the rest are below)
				var m: Dictionary = list[i]
				i += 1
				var on_rail: bool = G.swivel and m.rail != null
				var below: bool = (m.open != null and m.at.find_child("OnDeck*", false, false) == null) or m.at.find_child("Below*", false, false) != null      # (under a deck, not in anybody's way)
				_open(m, m.open != null or not on_rail)                   # (at a lidded port a swivel gun stands on the sill)
				_guns.append({"mesh": G.mesh, "kind": s.kind, "side": side, "slot": int(s.slot), "k": k, "rest": _in_model(m.rail if on_rail else m.at), "now": _in_model(m.rail if on_rail else m.at), "swivel": on_rail, "below": below, "t": 0.0, "T": 0.0, "off": 0.0, "run": 0.0, "half": G.half, "back": G.back, "muzzle": G.muzzle, "breech": Guns.gun(s.kind).get("load", "") == "breech", "vent": 0.42 if on_rail else clampf(float(G.back) * 0.45, 0.35, 0.95)})
	on_deck = _guns.filter(func(g: Dictionary) -> bool: return not g.below)
	give_room([])
	var kinds := {}
	for g: Dictionary in _guns:
		if not kinds.has(g.kind): kinds[g.kind] = []
		kinds[g.kind].append(g)
	for kind: String in kinds: _draw_together(kind, kinds[kind])
	_shut_ports()
	set_process(false)


func _draw_together(kind: String, list: Array) -> void:
	var G := _gun(kind)
	for near: bool in [true, false]:
		var lot := MultiMesh.new()
		lot.transform_format = MultiMesh.TRANSFORM_3D
		lot.mesh = G.mesh if near else G.far
		lot.instance_count = list.size()
		for i in list.size():
			lot.set_instance_transform(i, list[i].rest)
			if near:
				list[i].lot = lot
				list[i].i = i
		var n := MultiMeshInstance3D.new()
		n.name = ("Guns_" if near else "FarGuns_") + kind.replace(":", "_")
		n.multimesh = lot
		if near:
			n.visibility_range_end = NEAR
			n.visibility_range_end_margin = 4.0
		else:
			n.visibility_range_begin = NEAR
			n.visibility_range_begin_margin = 4.0
			n.visibility_range_end = FAR
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		_drawn.append(n)


## Her ports are pieces of bulwark, or lids, of their own, so that each can be opened: a ship of many guns has as many of them. Those showing are put together in one mesh; the pieces
## stay where they are, seen by no camera (layers = 0), as the record of what is open.
func _shut_ports() -> void:
	var pieces: Array = []
	var key := _model.scene_file_path + _built
	for side: String in _mounts:
		for m: Dictionary in _mounts[side]:
			for p: MeshInstance3D in [m.port, m.open]:
				if p == null: continue
				p.layers = 0
				if p.visible:
					pieces.append(p)
					key += " " + String(p.name)
	if _shut == null:
		_shut = MeshInstance3D.new()
		_shut.name = "ShutPorts"
		add_child(_shut)
	var kept: WeakRef = _shut_kept.get(key)
	var mesh: ArrayMesh = kept.get_ref() if kept else null
	if mesh == null and not pieces.is_empty():
		var by := {}                           # material -> SurfaceTool
		for p: MeshInstance3D in pieces:
			for q in p.mesh.get_surface_count():
				var mat := p.get_active_material(q)
				if not by.has(mat): by[mat] = SurfaceTool.new()
				(by[mat] as SurfaceTool).append_from(p.mesh, q, _in_model(p))
		mesh = ArrayMesh.new()
		for mat: Material in by:
			(by[mat] as SurfaceTool).commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
		for k in _shut_kept.keys(): if (_shut_kept[k] as WeakRef).get_ref() == null: _shut_kept.erase(k)
		_shut_kept[key] = weakref(mesh)
	_shut.mesh = mesh


## Stage 2.12: her planks have been changed for another wood's: the shut ports with them.
func rebuilt(built: String) -> void:
	if built == _built: return
	_built = built
	_shut_ports()


## GunOpen_...: the port's lid, raised (only ports low in her side have one).
func _open(m: Dictionary, yes: bool) -> void:
	if m.port: (m.port as Node3D).visible = not yes
	if m.open: (m.open as Node3D).visible = yes


func _in_model(n: Node3D) -> Transform3D:
	var t := Transform3D()
	var p: Node = n
	while p != _model and p != null:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


func count() -> int:
	return _guns.size()


## The rectangles of deck the guns stand on, or swing over: [Transform2D (to the gun's own space, x across, y inboard), half its width, how far inboard]. For DeckSpace.
func footprints() -> Array:
	var out: Array = []
	for g: Dictionary in _guns:
		if g.below: continue
		var G := _gun(g.kind)
		var t: Transform3D = g.rest
		var f := Transform2D(Vector2(t.basis.x.x, t.basis.x.z), Vector2(t.basis.z.x, t.basis.z.z), Vector2(t.origin.x, t.origin.z))
		out.append([f.affine_inverse(), float(G.half), minf(float(G.back), 1.0) if g.swivel else float(G.back), clampf((g.mesh as Mesh).get_aabb().end.y * 0.6, 0.2, 0.6)])
	return out


## What her deck looks like with these guns on it, for keeping copies of it.
func layout() -> String:
	return _plan


## Where a gun's mouth is in the world: battery "port", "starboard" or "bow", the slot its set is in, and which of the set on that side it is. INF if she has no model of it.
func muzzle(battery: String, slot: int, k: int) -> Vector3:
	for g: Dictionary in _guns:
		if g.side == battery.left(1).to_upper() and g.slot == slot and g.k == k: return _model.global_transform * ((g.rest as Transform3D) * (_gun(g.kind).muzzle as Vector3))
	return Vector3.INF


## The guns of a set go off: they run back, are loaded (`secs`: how long that takes) and heaved up to the port again. The crew keep time with it (scripts/battle_stations.gd).
func kick(battery: String, slot: int, secs := 9.0) -> void:
	for g: Dictionary in _guns:
		if g.side == battery.left(1).to_upper() and g.slot == slot:
			g.t = -randf() * 0.10
			g.T = maxf(2.0, secs)
	fired_t = 0.0
	set_process(true)


var fired_t := INF                        # seconds since any of them last fired


## How far a gun has got with its loading: 0 the moment it is fired .. 1 loaded, and waiting.
static func drill(g: Dictionary) -> float:
	return 1.0 if float(g.T) <= 0.0 else clampf(float(g.t) / float(g.T), 0.0, 1.0)


## The pull of those who run her out: 0 .. 1 .. 0 for every heave.
static func heave(f: float) -> float:
	if f < OUT_FROM or f > OUT_TO: return 0.0
	return sin(PI * minf(1.0, fposmod((f - OUT_FROM) / (OUT_TO - OUT_FROM) * HEAVES, 1.0) / 0.7)) if f < OUT_TO else 0.0


func _process(delta: float) -> void:
	var busy := false
	fired_t += delta
	for g: Dictionary in _guns:
		if float(g.T) <= 0.0: continue
		busy = true
		g.t = float(g.t) + delta
		var f := drill(g)
		var back := 0.0
		if f < 1.0 and float(g.t) >= 0.0:
			back = 1.0 - pow(1.0 - clampf(float(g.t) / (0.28 if not g.swivel else 0.10), 0.0, 1.0), 2.5)
			if g.swivel: back *= 1.0 - smoothstep(0.15, 0.9, float(g.t))
			elif f > OUT_FROM:
				var h := minf((f - OUT_FROM) / (OUT_TO - OUT_FROM), 1.0) * HEAVES
				back = 1.0 - (floorf(h) + smoothstep(0.0, 0.7, h - floorf(h))) / HEAVES if h < HEAVES else 0.0
		g.off = 0.0 if g.swivel else float(g.run) * back
		if f >= 1.0:                                         # (Stage 2.25: loaded and run out: to the very place she was fitted in, whatever went before)
			g.T = 0.0
			g.off = 0.0
			_put(g, g.rest)
			continue
		_put(g, (g.rest as Transform3D) * (Transform3D(Basis(Vector3.RIGHT, 0.16 * back), Vector3.ZERO) if g.swivel else Transform3D(Basis(), Vector3(0.0, 0.0, g.off))))
	if not busy: set_process(false)


static func _put(g: Dictionary, x: Transform3D) -> void:
	g.now = x
	(g.lot as MultiMesh).set_instance_transform(g.i, x)


## How far each gun can run back: until her muzzle is inboard, but not into a mast, a hatch, another gun, or anybody who has his work there (`lanes`: places on deck).
func give_room(lanes: Array) -> void:
	var id := _model.scene_file_path.get_file().get_basename()
	var sp := DeckSpace.of("lightCaravel" if id == "caravel" else id)
	for g: Dictionary in _guns:
		if g.swivel: continue
		var want := clampf(0.20 - float((g.muzzle as Vector3).z), RECOIL[0], RECOIL[1])
		if g.below:
			g.run = clampf(absf((g.rest as Transform3D).origin.x) - float(g.back) - 0.15, 0.3, want)            # (Stage 2.25: under a deck too her muzzle comes inboard, if the ship is wide enough)
			continue
		var d := 0.0
		while d < want:
			var free := true
			for x: float in [-0.8, 0.0, 0.8]:
				var p: Vector3 = (g.rest as Transform3D) * Vector3(x * float(g.half), 0.0, float(g.back) + d + 0.15)
				var q := Vector2(p.x, p.z)
				if sp.at(q) == 0 or on_a_gun(q, g, 0.35) or lanes.any(func(l: Vector2) -> bool: return l.distance_to(q) < 0.35): free = false
			if not free: break
			d += 0.05
		g.run = clampf(d, 0.18, want)


## Does anybody at this place on deck stand on a gun (other than `but`)?
func on_a_gun(p: Vector2, but: Dictionary, more := 0.18) -> bool:
	for g: Dictionary in on_deck:
		if is_same(g, but): continue
		var q: Vector3 = (g.rest as Transform3D).affine_inverse() * Vector3(p.x, (g.rest as Transform3D).origin.y, p.y)
		if absf(q.x) < float(g.half) + more and q.z > -0.3 and q.z < (1.0 if g.swivel else float(g.back)) + more: return true
	return false


## The guns on deck in the order in which crews are found for them: side about, those nearest `to` first.
func manned_first(to: Vector2) -> Array:
	var by := {}
	for g: Dictionary in _guns:
		if not g.below: by.get_or_add(g.side, []).append(g)
	var out: Array = []
	for s in by: (by[s] as Array).sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Vector2(a.rest.origin.x, a.rest.origin.z).distance_squared_to(to) < Vector2(b.rest.origin.x, b.rest.origin.z).distance_squared_to(to))
	var i := 0
	while out.size() < 64:
		var any := false
		for s in ["S", "P", "B"]:
			if by.has(s) and i < by[s].size():
				out.append(by[s][i])
				any = true
		if not any: break
		i += 1
	return out


# ------------------------------------------------------------------ how shot shows
## hull, rig: what is left of her hull and her sails, 0..1. Below 70% and 40% of her hull the parts of her that are made to be shot away (Whole_1, Whole_2 in a detailed ship) are
## changed for the broken ones; holes and rents open in any ship's sails as they are torn. Only for ships whose sail materials are their own.
static func wear(model: Node3D, hull: float, rig: float) -> void:
	var stage := 2 if hull < 0.4 else (1 if hull < 0.7 else 0)
	if int(model.get_meta("worn", 0)) != stage:
		model.set_meta("worn", stage)
		for k in [1, 2]:
			var whole := model.find_child("Whole_%d" % k, true, false) as Node3D
			var broken := model.find_child("Broken_%d" % k, true, false) as Node3D
			if whole == null or broken == null: continue
			whole.visible = stage < k
			broken.visible = stage >= k
	var tear := snappedf(clampf((1.0 - rig) / 0.65, 0.0, 1.0), 0.02)
	if float(model.get_meta("torn", 0.0)) != tear:
		model.set_meta("torn", tear)
		for s: MeshInstance3D in model.find_children("Sail_*", "MeshInstance3D", true, false):
			var mat := s.get_surface_override_material(0) as ShaderMaterial
			if mat: mat.set_shader_parameter("tear", tear)
