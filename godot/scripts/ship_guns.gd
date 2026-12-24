class_name ShipGuns
extends Node3D
## Stage 1.94: the guns fitted in a ship's cannon slots, standing on her deck; and how shot shows on her.
##
## A detailed ship (tools/blender/build_ship_hd.py) has places for guns: GunMount_<P|S|B>_<n>, on the deck at the inside of the bulwark (port, starboard, bow), each with a child
## Rail_... at the top of the rail, and GunPort_<P|S|B>_<n>, the piece of bulwark that closes the port there. They stay empty until something is fitted: then each set in her
## slots (Guns.sets) fills the next mounts of its side, half to port and half to starboard, with the model of that very gun (assets/models/guns.glb, build_ship_guns.py). A gun on a
## carriage stands on the deck and its port is opened; a swivel gun goes into the socket in the rail and the port stays shut. Ships without mounts are left as they are.

const MODELS := "res://assets/models/guns.glb"
const FAR := 260.0                        # metres beyond which guns aren't drawn
const RECOIL := 0.42                      # how far a gun on a carriage runs back when it is fired

static var _stock := {}                   # kind -> {mesh, mats, muzzle, swivel, back, half}
static var _aboard := {}                  # whose ("player" or an NPC ship's uid) -> ShipGuns

var whose = null
var _model: Node3D
var _mounts := {}                         # side letter -> [{at: Node3D, rail: Node3D, port: Node3D}]
var _guns: Array = []                     # {node, kind, side, slot, k, rest: Transform3D, swivel, kick}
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
			var mats: Array = []
			for i in mi.mesh.get_surface_count(): mats.append(ToonMaterials.convert_material(mi.mesh.surface_get_material(i)))
			var box := mi.mesh.get_aabb()
			_stock[id] = {"mesh": mi.mesh, "mats": mats, "muzzle": (mi.get_node("Muzzle_" + id) as Node3D).position, "swivel": mi.has_node("Swivel_" + id), "back": box.end.z, "half": maxf(-box.position.x, box.end.x)}
		sc.free()
	return _stock.get(kind, {})


func _read() -> void:
	for m: Node3D in _model.find_children("GunMount_*", "", true, false):
		var p := String(m.name).split("_")
		if not _mounts.has(p[1]): _mounts[p[1]] = []
		(_mounts[p[1]] as Array).append({"n": int(p[2]), "at": m, "rail": m.find_child("Rail_*", false, false), "port": _model.find_child("GunPort_%s_%s" % [p[1], p[2]], true, false)})
	for k in _mounts: (_mounts[k] as Array).sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.n < b.n)


func fit(fittings: Dictionary) -> void:
	var sets := Guns.sets(fittings)
	var sig := str(sets)
	if sig == _sig: return
	_sig = sig
	for g: Dictionary in _guns:
		(g.node as Node3D).queue_free()
	_guns.clear()
	for side: String in _mounts:
		var list: Array = _mounts[side]
		var i := 0
		for m: Dictionary in list:
			if m.port: (m.port as Node3D).visible = true
		for s: Dictionary in sets:
			var G := _gun(s.kind)
			if G.is_empty(): continue
			for k in (int(s.n) if side == "B" else int(ceil(int(s.n) / 2.0))):
				if i >= list.size(): break                       # (more guns than places for them: the rest are below)
				var m: Dictionary = list[i]
				i += 1
				var mi := MeshInstance3D.new()
				mi.mesh = G.mesh
				for q in (G.mats as Array).size(): mi.set_surface_override_material(q, G.mats[q])
				mi.visibility_range_end = FAR
				add_child(mi)
				var on_rail: bool = G.swivel and m.rail != null
				mi.transform = _in_model(m.rail if on_rail else m.at)
				if m.port: (m.port as Node3D).visible = on_rail
				_guns.append({"node": mi, "kind": s.kind, "side": side, "slot": int(s.slot), "k": k, "rest": mi.transform, "swivel": on_rail, "kick": 0.0})
	set_process(false)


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
		g.node.transform = (g.rest as Transform3D) * (Transform3D(Basis(Vector3.RIGHT, 0.16 * back), Vector3.ZERO) if g.swivel else Transform3D(Basis(), Vector3(0.0, 0.0, RECOIL * back)))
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
