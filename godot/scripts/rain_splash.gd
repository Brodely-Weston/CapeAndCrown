class_name RainSplash
extends Node3D
## Stage 2.76: rain that is seen to fall on something: on the ground of a town and its quay, on the sea about the captain's ship, and on the decks of the ships that lie or sail near by.
## Each drop is given its place on this side (the height of the street, of the wave, or of her deck there: data/hull_tops.bin), a few of them a frame, in a ring of places that are used over
## and over; the graphics card draws it for a third of a second (shaders/rain_splash.gdshader). A ship's drops are in her own space and go with her.

const MOST := 1800                    # to be seen at once, in the heaviest rain
const ON_DECK := 500
const AT_SEA := 6500                  # Stage 2.84: on the open sea, out to WIDE; the first MOST of them close about her
const WIDE := 150.0
const LIFE := 0.32

static var _mesh: ArrayMesh

const PLACES := 480                   # in a town: so many places at a time are known, and the drops fall on those (Stage 2.82: a new one had been looked for for every drop)
const NEW := 16                       # of them found anew each frame

var _sea: MultiMeshInstance3D
var _sea_mat: ShaderMaterial
var _places := PackedVector3Array()
var _place := 0
var _pools := {}                      # 0: the ground and the sea; else a ship's node -> {mmi, next, owe}
var _mat: ShaderMaterial
var _now := 0.0
var _rng := RandomNumberGenerator.new()


static func mesh() -> ArrayMesh:
	if _mesh: return _mesh
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	for q: Array in [[Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1), 0.0], [Vector3(-1, 1.6, 0), Vector3(1, 1.6, 0), Vector3(1, 0, 0), Vector3(-1, 0, 0), 1.0],
			[Vector3(0, 1.6, -1), Vector3(0, 1.6, 1), Vector3(0, 0, 1), Vector3(0, 0, -1), 1.0]]:
		for i: int in [0, 1, 2, 0, 2, 3]:
			v.append(q[i])
			uv.append([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)][i])
			c.append(Color(q[4], 0, 0))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = c
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return _mesh


func _ready() -> void:
	_rng.randomize()
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/rain_splash.gdshader")


## Stage 2.82: the splashes on the sea are all the graphics card's work (shaders/rain_sea.gdshader). Gives the material, which the sea hands its waves and the hulls to.
func at_sea(sea: Node3D) -> ShaderMaterial:
	_sea_mat = ShaderMaterial.new()
	_sea_mat.shader = preload("res://shaders/rain_sea.gdshader")
	World.set_wave_maps(_sea_mat)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh()
	mm.instance_count = AT_SEA
	for i in AT_SEA: mm.set_instance_transform(i, Transform3D())
	_sea_mat.set_shader_parameter("wide", WIDE)
	_sea = MultiMeshInstance3D.new()
	_sea.multimesh = mm
	_sea.material_override = _sea_mat
	_sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sea.custom_aabb = AABB(Vector3(-WIDE - 10.0, -20, -WIDE - 10.0), Vector3(WIDE * 2.0 + 20.0, 40, WIDE * 2.0 + 20.0))
	_sea.visible = false
	_sea.set_meta("sea", sea)
	add_child(_sea)
	return _sea_mat


func _pool(key: Variant, n: int) -> Dictionary:
	if _pools.has(key): return _pools[key]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh()
	mm.instance_count = n
	for i in n: mm.set_instance_custom_data(i, Color(-99, 1, 0, 0))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-20000, -100, -20000), Vector3(40000, 300, 40000)) if key is int else AABB(Vector3(-60, -5, -60), Vector3(120, 60, 120))
	mmi.top_level = true
	add_child(mmi)
	_pools[key] = {"mmi": mmi, "next": 0, "owe": 0.0}
	return _pools[key]


func _fall(p: Dictionary, at: Vector3, size: float) -> void:
	var mm: MultiMesh = (p.mmi as MultiMeshInstance3D).multimesh
	var i: int = p.next
	p.next = (i + 1) % mm.instance_count
	mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), at - (p.mmi as Node3D).global_position if not p.has("ship") else at))
	mm.set_instance_custom_data(i, Color(_now, LIFE * _rng.randf_range(0.75, 1.2), size * _rng.randf_range(0.6, 1.15), 0.0))


## rain: 0..1. about: where to; reach: how far round it; size: of a splash; level: Callable(Vector2) -> how high it is there (NAN: nothing falls there, or it is not to be seen).
## ships: [[her model, her type]] of those near by.
func falls(delta: float, rain: float, day: float, about: Vector3, reach: float, size: float, level: Callable, ships: Array) -> void:
	_now += delta
	visible = rain > 0.01 or visible and _now - float(get_meta("last", -9.0)) < 1.0
	if rain > 0.01: set_meta("last", _now)
	_mat.set_shader_parameter("now", _now)
	_mat.set_shader_parameter("day", day)
	if not visible: return
	var many := clampf(rain, 0.0, 1.0) * Settings.weather_particles()
	if _sea:
		_sea.visible = rain > 0.01
		if _sea.visible:
			var o: Vector3 = (_sea.get_meta("sea") as Node3D).global_position
			_sea.global_position = about
			_sea.multimesh.visible_instance_count = MOST + int((AT_SEA - MOST) * clampf(many * 1.15, 0.25, 1.0))
			for e: Array in [["now", fposmod(_now, 3600.0)], ["day", day], ["amount", many], ["size", size], ["reach", reach], ["about", Vector2(about.x - o.x, about.z - o.z)]]: _sea_mat.set_shader_parameter(e[0], e[1])
	else: _on_ground(delta, many, about, reach, size, level)
	_on_ships(delta, rain, many, about, reach, size, ships)


func _on_ground(delta: float, many: float, about: Vector3, reach: float, size: float, level: Callable) -> void:
	var p := _pool(0, MOST)
	p.owe = minf(float(p.owe) + delta * many * MOST / LIFE, 60.0)
	if (p.mmi as Node3D).global_position.distance_squared_to(about) > 250000.0:          # (so that far out on the map a place is still a place to within a hair)
		(p.mmi as Node3D).global_position = about
		for i in MOST: (p.mmi as MultiMeshInstance3D).multimesh.set_instance_custom_data(i, Color(-99, 1, 0, 0))
	if many <= 0.0: return
	for i in (NEW if _places.size() >= PLACES else 60):
		var a := _rng.randf() * TAU
		var r := pow(_rng.randf(), 0.62) * reach
		var q := Vector2(about.x + cos(a) * r, about.z + sin(a) * r)
		var y: float = level.call(q)
		if is_nan(y): continue
		if _places.size() < PLACES: _places.append(Vector3(q.x, y + 0.025, q.y))
		else:
			_places[_place] = Vector3(q.x, y + 0.025, q.y)
			_place = (_place + 1) % PLACES
	if _places.is_empty():
		p.owe = 0.0
		return
	while p.owe >= 1.0:
		p.owe -= 1.0
		_fall(p, _places[_rng.randi() % _places.size()], size)


func _on_ships(delta: float, rain: float, many: float, about: Vector3, reach: float, size: float, ships: Array) -> void:
	var seen := {}
	for s: Array in ships:
		if not is_instance_valid(s[0]): continue
		var model: Node3D = s[0]
		if model.global_position.distance_to(about) > reach + 45.0 or not model.is_visible_in_tree(): continue
		var T := RigSim.top_of(s[1])
		if T.is_empty(): continue
		seen[model] = true
		var d := _pool(model, ON_DECK)
		d.ship = true
		(d.mmi as Node3D).global_transform = model.global_transform
		d.owe = minf(float(d.owe) + delta * many * ON_DECK / LIFE, 30.0)
		while d.owe >= 1.0:
			d.owe -= 1.0
			var i := _rng.randi_range(0, int(T[0]) - 1)
			var j := _rng.randi_range(0, int(T[1]) - 1)
			var b: int = (T[4] as PackedByteArray)[j * int(T[0]) + i]
			if b == 0: continue
			_fall(d, Vector3(float(T[2]) + (i + _rng.randf_range(-0.4, 0.4)) * RigSim.CELL, b * 0.05 + 0.07, float(T[3]) + (j + _rng.randf_range(-0.4, 0.4)) * RigSim.CELL), size * 0.8)
	for k: Variant in _pools.keys():
		if k is int or seen.has(k): continue
		if not is_instance_valid(k) or rain <= 0.01:
			(_pools[k].mmi as Node).queue_free()
			_pools.erase(k)


## Whether that place (in the world) is over a ship: there the drop falls on her, not on the sea.
static func over(ships: Array, q: Vector2) -> bool:
	for s: Array in ships:
		if not is_instance_valid(s[0]): continue
		var l := (s[0] as Node3D).global_transform.affine_inverse() * Vector3(q.x, (s[0] as Node3D).global_position.y, q.y)
		if absf(l.x) > 12.0 or absf(l.z) > 45.0: continue
		var T := RigSim.top_of(s[1])
		if T.is_empty(): continue
		var i := roundi((l.x - float(T[2])) / RigSim.CELL)
		var j := roundi((l.z - float(T[3])) / RigSim.CELL)
		if i >= 0 and j >= 0 and i < int(T[0]) and j < int(T[1]) and (T[4] as PackedByteArray)[j * int(T[0]) + i] > 0: return true
	return false
