class_name Wake
extends MeshInstance3D
## Foam wake trailing behind a ship: a ribbon that widens and fades as it ages, riding the waves.
## Stage 2.27: only where the ship has been is kept here, a point every STEP seconds; its shape on the water is made in shaders/wake.gdshader. So a wake
## costs next to nothing, and the ships one meets have theirs too (scripts/npc_ships.gd calls trail() for each).

const LIFETIME := 7.0
const STEP := 0.12
const ACROSS := 4                      # (Stage 1.70) points on each row, not just its two edges, so the ribbon follows a sea running across it

@export var ship_path: NodePath
var ship: Ship
var _pts: Array = []                   # newest first: {p: Vector2, t: when, w: half breadth, s: strength, d: heading, v: metres / 10 along}
var _t := 0.0
var _ox := 0.0                         # the node's place (the points are metres from it)
var _oz := 0.0
var _arr := ArrayMesh.new()
var spread := 1.4                      # Stage 2.59: metres a second it widens to either side (a dolphin's less than a ship's)
var step := STEP
var brief := 0.0                       # 0: it lasts LIFETIME; 1: a quarter of that

static var _index := {}                # how many rows -> their triangles (always the same: Stage 2.59)

static var _mat: ShaderMaterial
static var _origin := Vector2.ZERO


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://shaders/wake.gdshader")
		_mat.set_shader_parameter("foam_tex", load("res://assets/textures/foam_noise.png"))
		_mat.set_shader_parameter("lifetime", LIFETIME)
		_mat.render_priority = 2
	return _mat


## The sea as it is this frame, for all of them (scripts/ocean.gd).
static func follow(ox: float, oz: float) -> void:
	_origin = Vector2(ox, oz)
	World.set_waves(material(), ox, oz)
	_mat.set_shader_parameter("now", World.time)


func _ready() -> void:
	if not ship_path.is_empty(): ship = get_node(ship_path) as Ship
	mesh = null
	material_override = material()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_process(ship != null)


func _process(delta: float) -> void:
	trail(Vector2(ship.position.x, ship.position.z), ship.forward(), ship.speed, ship.length, ship.beam, delta)


## She is here now, going so fast.
## strength (Stage 2.59: whales and dolphins, scripts/wildlife.gd): how much of a wake she makes just now, 0 when she is under water; left out, by her speed.
func trail(at: Vector2, f: Vector3, speed: float, length: float, beam: float, delta: float, strength := -1.0) -> void:
	_t += delta
	var under_way := absf(speed) > 1.0
	if strength >= 0.0: under_way = strength > 0.02 or not _pts.is_empty() and float(_pts[0].s) > 0.0
	if _pts.is_empty() and not under_way:
		visible = false
		return
	var stern := at - Vector2(f.x, f.z) * length * 0.45
	var changed := false
	while not _pts.is_empty() and World.time - float(_pts[-1].t) > LIFETIME:
		_pts.pop_back()
		changed = true
	if strength < 0.0: strength = minf(1.0, clampf(absf(speed) / 18.0, 0.15, 1.0) * 1.4)
	elif _pts.is_empty() or float(_pts[0].s) == 0.0 and stern.distance_to(_pts[0].p) > 2.5: strength = 0.0          # (it begins from nothing, and isn't drawn on from where she went down)
	if _t > step and under_way:
		_t = 0.0
		var v := 0.0
		if not _pts.is_empty():
			var gone: float = stern.distance_to(_pts[0].p)
			if gone > 60.0: _pts.clear()             # (put somewhere else)
			else: v = float(_pts[0].v) + gone / 10.0      # (measured from where it began, so the foam lies still on the water)
		_pts.push_front({"p": stern, "t": World.time, "w": beam * 0.45, "s": strength, "d": Vector2(f.x, f.z), "v": v})
		changed = true
	if changed: _rebuild()
	visible = _pts.size() >= 2
	if visible:
		var near: Vector2 = _pts[0].p
		var q := stern if under_way else near
		set_instance_shader_parameter("head", Vector4(q.x - _ox, q.y - _oz, float(_pts[0].v) + q.distance_to(near) / 10.0, float(_pts[0].s)))
		set_instance_shader_parameter("from_origin", Vector2(_ox - _origin.x, _oz - _origin.y))


func _rebuild() -> void:
	_arr.clear_surfaces()
	var n := _pts.size()
	if n < 2:
		return
	var o: Vector2 = _pts[0].p
	_ox = o.x
	_oz = o.y
	global_position = Vector3(_ox, 0.0, _oz)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var cols := PackedColorArray()
	var total := (n + 1) * ACROSS
	for a in [verts, norms, uv, uv2, cols]: a.resize(total)
	var box := Rect2()
	var k := 0
	for i in n + 1:
		var q: Dictionary = _pts[maxi(0, i - 1)]
		var p: Vector2 = q.p - o
		var side := Vector3(-(q.d as Vector2).y, 0.0, (q.d as Vector2).x)
		box = box.expand(p)
		var u2 := Vector2(q.t, q.w)
		var c := Color(1.0 if i == 0 else 0.0, spread / 4.0, brief, q.s)
		for e in ACROSS:
			verts[k] = Vector3(p.x, 0.0, p.y)
			norms[k] = side
			uv[k] = Vector2(float(e) / (ACROSS - 1), q.v)
			uv2[k] = u2
			cols[k] = c
			k += 1
	if not _index.has(n):
		var idx := PackedInt32Array()
		for i in range(1, n + 1):
			for e in range(1, ACROSS):
				var c := i * ACROSS + e
				idx.append_array([c - ACROSS - 1, c - 1, c, c - ACROSS - 1, c, c - ACROSS])
		_index[n] = idx
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = _index[n]
	_arr.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if mesh == null: mesh = _arr
	box = box.grow(LIFETIME * 1.4 + 12.0)
	custom_aabb = AABB(Vector3(box.position.x, -9.0, box.position.y), Vector3(box.size.x, 18.0, box.size.y))
