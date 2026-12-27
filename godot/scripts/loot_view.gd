extends Node3D
## Stage 2.39: what is left floating (Loot), drawn: casks, crates and planks riding the waves about the place, a corsair's flag on its broken yard where there is a battle trophy to be had, and a
## mark over it that can be seen from some way off.

const SEEN := 1300.0

var cam: Camera3D
var _of := {}                    # item id -> {node, parts: [[MeshInstance3D, offset, spin]], mark}
var _meshes := {}


func _ready() -> void:
	var g: Node = (preload("res://assets/models/lair.glb") as PackedScene).instantiate()
	ToonMaterials.apply(g)
	for mi: MeshInstance3D in g.find_children("Float_*", "MeshInstance3D", true, false):
		_meshes[String(mi.name)] = [mi.mesh, range(mi.mesh.get_surface_count()).map(func(i: int) -> Material: return mi.get_surface_override_material(i))]
	g.free()


func _piece(kind: String, parent: Node) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[kind][0]
	for i in (_meshes[kind][1] as Array).size(): mi.set_surface_override_material(i, _meshes[kind][1][i])
	parent.add_child(mi)
	return mi


func _make(it: Dictionary) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(it.id) * 7919
	var parts: Array = []
	var units := 0.0
	for g: String in it.goods: units += float(it.goods[g])
	var kinds: Array = []
	if it.goods.has("trophy"): kinds.append("Float_Flag")
	for i in clampi(2 + int(units / 6.0), 3, 9): kinds.append(["Float_Cask", "Float_Crate", "Float_Cask", "Float_Plank"][rng.randi() % 4])
	var R := clampf(float(it.L) * 0.35, 4.0, 11.0)
	for k: String in kinds:
		var a := rng.randf() * TAU
		var r := R * sqrt(rng.randf()) if k != "Float_Flag" else 1.0
		parts.append([_piece(k, n), Vector2(cos(a), sin(a)) * r, rng.randf() * TAU, k])
	var l := Label3D.new()
	l.text = "🏴" if it.goods.has("trophy") else "◆"
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.pixel_size = 0.0008
	l.font_size = 30
	l.outline_size = 10
	l.modulate = Color(1.0, 0.86, 0.45)
	l.outline_modulate = Color(0.1, 0.06, 0.03)
	l.position.y = 7.0
	n.add_child(l)
	return {"node": n, "parts": parts, "mark": l}


func _process(_delta: float) -> void:
	var here := {}
	var c := Vector2(cam.global_position.x, cam.global_position.z)
	var t := Time.get_ticks_msec() / 1000.0
	for it: Dictionary in Loot.items:
		var p: Vector2 = it.pos
		if p.distance_to(c) > SEEN: continue
		here[it.id] = true
		if not _of.has(it.id): _of[it.id] = _make(it)
		var e: Dictionary = _of[it.id]
		(e.node as Node3D).position = Vector3(p.x, 0.0, p.y)
		(e.mark as Node3D).visible = float(it.left) > 8.0
		var going := clampf(float(it.left) / 12.0, 0.0, 1.0)              # (it sinks at last)
		for q: Array in e.parts:
			var o: Vector2 = q[1]
			var w := World.wave_height(p.x + o.x, p.y + o.y)
			var dx := World.wave_height(p.x + o.x + 1.0, p.y + o.y) - w
			var dz := World.wave_height(p.x + o.x, p.y + o.y + 1.0) - w
			var b := Basis(Quaternion(Vector3.UP, Vector3(-dx, 1.0, -dz).normalized())) * Basis(Vector3.UP, float(q[2]) + 0.1 * sin(t * 0.3 + o.x))
			if q[3] == "Float_Cask": b = b * Basis(Vector3.RIGHT, 0.5 * sin(t * 0.7 + o.y))
			(q[0] as Node3D).transform = Transform3D(b, Vector3(o.x, w + (0.16 if q[3] == "Float_Plank" else 0.34 if q[3] == "Float_Flag" else 0.24) - (1.0 - going) * 2.0, o.y))
	for id in _of.keys():
		if here.has(id): continue
		(_of[id].node as Node).queue_free()
		_of.erase(id)
