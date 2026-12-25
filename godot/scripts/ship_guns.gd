class_name ShipGuns
extends Node3D
## Stage 1.94: the guns fitted in a ship's cannon slots, standing on her deck; and how shot shows on her.
##
## A detailed ship (tools/blender/build_ship_hd.py) has places for guns: GunMount_<P|S|B>_<n>, on the deck at the inside of the bulwark (port, starboard, bow), each with a child
## Rail_... at the top of the rail, and GunPort_<P|S|B>_<n>, the piece of bulwark that closes the port there. They stay empty until something is fitted: then each set in her
## slots (Guns.sets) fills the next mounts of its side, half to port and half to starboard, with the model of that very gun (assets/models/guns.glb, build_ship_guns.py). A gun on a
## Stage 1.98: for ships of many guns they are drawn together: all of one kind aboard are one MultiMesh, near to as they are, from NEAR on as a plain shape of 100 triangles or so
## without outline or shadow; and all her shut ports are one mesh (kept, for others of her type with the same ports shut).
## carriage stands on the deck and its port is opened; a swivel gun goes into the socket in the rail and the port stays shut. Ships without mounts are left as they are.

const MODELS := "res://assets/models/guns.glb"
const NEAR := 75.0                        # metres beyond which guns are drawn as plain shapes
const FAR := 420.0                        # ... and beyond which not at all
const RECOIL := 0.42                      # how far a gun on a carriage runs back when it is fired

static var _stock := {}                   # kind -> {mesh (with her materials), far, muzzle, swivel, back, half}
static var _aboard := {}                  # whose ("player" or an NPC ship's uid) -> ShipGuns

var whose = null
var _model: Node3D
var _mounts := {}                         # side letter -> [{at: Node3D, rail: Node3D, port: Node3D}]
var _guns: Array = []                     # {mesh, lot: MultiMesh, i: its place in it, kind, side, slot, k, rest: Transform3D, swivel, kick}
var _drawn: Array = []                    # the nodes that draw them
var _shut: MeshInstance3D                 # her shut ports, all in one
var _built := ""                          # what she is built of (Shipwright.dress), if not as her model is
static var _shut_kept := {}               # model file + which are shut -> WeakRef of their mesh
var _sig := ""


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
			for i in mesh.get_surface_count(): mesh.surface_set_material(i, ToonMaterials.convert_material(mi.mesh.surface_get_material(i)))
			var plain := (sc.find_child("Far_" + id, true, false) as MeshInstance3D).mesh.duplicate() as Mesh
			for i in plain.get_surface_count():
				var mat := ToonMaterials.convert_material(plain.surface_get_material(i)).duplicate() as Material
				mat.next_pass = null
				plain.surface_set_material(i, mat)
			var box := mi.mesh.get_aabb()
			_stock[id] = {"mesh": mesh, "far": plain, "muzzle": (mi.get_node("Muzzle_" + id) as Node3D).position, "swivel": mi.has_node("Swivel_" + id), "back": box.end.z, "half": maxf(-box.position.x, box.end.x)}
		sc.free()
	return _stock.get(kind, {})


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
	for n: Node in _drawn: n.queue_free()
	_drawn.clear()
	_guns.clear()
	for side: String in _mounts:
		var list: Array = _mounts[side]
		var i := 0
		for m: Dictionary in list:
			_open(m, false)
		for s: Dictionary in sets:
			var G := _gun(s.kind)
			if G.is_empty(): continue
			for k in (int(s.n) if side == "B" else int(ceil(int(s.n) / 2.0))):
				if i >= list.size(): break                       # (more guns than places for them: the rest are below)
				var m: Dictionary = list[i]
				i += 1
				var on_rail: bool = G.swivel and m.rail != null
				var below: bool = (m.open != null and m.at.find_child("OnDeck*", false, false) == null) or m.at.find_child("Below*", false, false) != null      # (under a deck, not in anybody's way)
				_open(m, m.open != null or not on_rail)                   # (at a lidded port a swivel gun stands on the sill)
				_guns.append({"mesh": G.mesh, "kind": s.kind, "side": side, "slot": int(s.slot), "k": k, "rest": _in_model(m.rail if on_rail else m.at), "swivel": on_rail, "below": below, "kick": 0.0})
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
		n.name = ("Guns_" if near else "FarGuns_") + kind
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
		out.append([f.affine_inverse(), float(G.half), minf(float(G.back), 1.0) if g.swivel else float(G.back)])
	return out


## What her deck looks like with these guns on it, for keeping copies of it.
func layout() -> String:
	return _sig


## Where a gun's mouth is in the world: battery "port", "starboard" or "bow", the slot its set is in, and which of the set on that side it is. INF if she has no model of it.
func muzzle(battery: String, slot: int, k: int) -> Vector3:
	for g: Dictionary in _guns:
		if g.side == battery.left(1).to_upper() and g.slot == slot and g.k == k: return _model.global_transform * ((g.rest as Transform3D) * (_gun(g.kind).muzzle as Vector3))
	return Vector3.INF


## The guns of a set go off: they run back, and are hauled up to the port again.
func kick(battery: String, slot: int) -> void:
	for g: Dictionary in _guns:
		if g.side == battery.left(1).to_upper() and g.slot == slot: g.kick = 1.0 + randf() * 0.12
	set_process(true)


func _process(delta: float) -> void:
	var busy := false
	for g: Dictionary in _guns:
		if float(g.kick) <= 0.0: continue
		g.kick = maxf(0.0, float(g.kick) - delta * 0.55)
		busy = true
		var x := clampf(1.0 - float(g.kick), 0.0, 1.0)            # 0 the moment it is fired .. 1 run out again
		var back := smoothstep(0.0, 0.06, x) * (1.0 - smoothstep(0.35, 1.0, x))
		if float(g.kick) <= 0.0: back = 0.0
		(g.lot as MultiMesh).set_instance_transform(g.i, (g.rest as Transform3D) * (Transform3D(Basis(Vector3.RIGHT, 0.16 * back), Vector3.ZERO) if g.swivel else Transform3D(Basis(), Vector3(0.0, 0.0, RECOIL * back))))
	if not busy: set_process(false)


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
