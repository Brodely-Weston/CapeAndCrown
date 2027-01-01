class_name ShipRopes
extends MeshInstance3D
## A ship's running rigging, drawn live: every Rope_<n>_<slack‰>_<radius mm>_A/_B marker pair in the model
## (see tools/blender/ship_rig.py) becomes a rope from one end to the other. The ends may sit on yards that brace
## round or sails that furl, so ropes always stay made fast. A rope slackens when its ends come closer than its
## working length (the lee brace and sheet hang in a curve, the weather ones pull straight), and slack rope
## sags under gravity, is pushed downwind and sways in the wind. Drawn as camera-facing ribbons in one mesh.
## Stage 2.27: the ribbons are shaped by shaders/rope.gdshader; only where the ends are made fast is worked out here, and only when a yard, a sail or
## whatever else carries them has moved (every rope of every ship near by was built anew each frame).

## Stage 2.56: and on the ship one sails they swing: the belly of every slack rope is a weight on a line as long as its sag lets it be, that lags behind when she rolls, pitches or a
## yard is braced round, is carried off downwind, fetches up when the rope comes taut (and then the rope shivers), and swings itself out (_swing).

const SEG := 16
const FREE := 0.05            # metres of sag from which a rope swings
const DAMP := 0.55            # how fast it comes to rest (1/s)
const AIR := 4.4              # what a full wind weighs against a rope, beside its own weight of 9.8
const HEMP := Color(0.46, 0.37, 0.24)

var _ropes: Array = []        # {a: Node3D, b: Node3D, rest: float, r: float, phase: float}
var _img: Image               # the ends, for the shader
var _tex: ImageTexture
var _movers: Array = []       # the nodes between the ropes' ends and the ship that may move
var _stood: Array = []        # where they stood when the ends were last worked out
var _mat: ShaderMaterial
var _model: Node3D
var _t := 0.0
var phys: RigSim                 # Stage 2.68: what reckons them as chains of links; till it has (or without it) the simpler sums below hold
var moved_yards := true
var _frame := 0
var wind_dir := Vector3.ZERO  # world direction the wind blows toward, scaled by strength (set by the ship)
var static_mode := false      # moored ships in town: no sway, refreshed every few frames


func setup(model: Node3D, still := false) -> void:
	_model = model
	static_mode = still
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/rope.gdshader")
	_mat.set_shader_parameter("albedo", HEMP)
	material_override = _mat
	var ends := {}
	for n: Node3D in model.find_children("Rope_*", "", true, false):
		var nm := String(n.name)
		var parts := nm.split("_")
		if parts.size() < 5:
			continue
		var key := "_".join(parts.slice(0, 4))
		var e: Dictionary = ends.get(key, {"slack": float(parts[2]) / 1000.0, "r": float(parts[3]) / 1000.0})
		e[parts[4]] = n
		ends[key] = e
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for key in ends:
		var e: Dictionary = ends[key]
		if not (e.has("A") and e.has("B")):
			continue
		var d := (e.A as Node3D).global_position.distance_to((e.B as Node3D).global_position)
		# the marker's slack (‰ of length) is scaled down: a few tenths of a percent already hangs a visible curve
		_ropes.append({"a": e.A, "b": e.B, "rest": d * (1.0 + float(e.slack) * 0.2), "give": 1.0 + float(e.slack) * 0.1, "r": maxf(0.018, float(e.r)), "phase": rng.randf() * TAU})
	if _ropes.is_empty(): return
	var known := {}
	for rp in _ropes:
		for e: Node3D in [rp.a, rp.b]:
			var n: Node = e
			while n is Node3D and n != model:
				if not known.has(n):
					known[n] = true
					_movers.append(n)
					_stood.append(Transform3D())
				n = n.get_parent()
	_img = Image.create_empty(_ropes.size(), 4, false, Image.FORMAT_RGBAF)
	for i in _ropes.size(): _img.set_pixel(i, 2, Color(float(_ropes[i].phase), 0, 0, 0))
	_mat.set_shader_parameter("swaying", 0.0 if static_mode else 1.0)
	mesh = _ribbons(_ropes.size())
	rebuild()


## Stage 2.68: the ropes of a ship that lies moored, reeved anew with whatever has been put on her since (ShipGear), and let fall as they will lie (RigSim.settle).
static func lie(model: Node3D, type: String, path := "", let_fall := true) -> ShipRopes:
	for o: Node in model.get_children():
		if o is ShipRopes: o.free()
	var r := ShipRopes.new()
	model.add_child(r)
	r.setup(model, true)
	if let_fall and r.rope_count() > 0 and model.is_inside_tree(): RigSim.settle(model, type, r, path)
	return r


static var _shared := {}      # number of ropes -> the ribbons, which are the same for every ship with so many

static func _ribbons(n: int) -> ArrayMesh:
	if _shared.has(n): return _shared[n]
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	for i in n:
		for k in SEG + 1:
			var at := v.size()
			v.append(Vector3(i, float(k) / SEG, -1.0))
			v.append(Vector3(i, float(k) / SEG, 1.0))
			if k < SEG: ix.append_array([at, at + 3, at + 1, at, at + 2, at + 3])          # (clockwise as seen from the camera: Godot's front face)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_shared[n] = m
	return m


# ------------------------------------------------------------------ Stage 2.84: taken in and paid out
## A rope is as long as the work asks of it, not as long as it was on the day it was reeved: when a yard swings round or a sail comes in, the hands at its
## fall take in what has gone slack (so many metres a second), and pay out when it draws taut. (The surplus had lain in loops all over the deck.)
const TAKE_IN := 1.1                     # m/s, hand over hand
const LOOSE := 0.22                      # never looser than this, metres, and so much of its length
const LOOSE_K := 0.012
var haste := 1.0                         # 0: nobody aboard to do it; more with men at the falls (scripts/sail_work.gd)

func _work(delta: float) -> void:
	for rp: Dictionary in _ropes:
		var d := (rp.la as Vector3).distance_to(rp.lb)
		var want := d * float(rp.give)
		var have: float = rp.rest
		if have > want: have = minf(move_toward(have, want, TAKE_IN * haste * delta), want + LOOSE + d * LOOSE_K) if haste > 0.0 else have
		else: have = want
		rp.rest = have


# ------------------------------------------------------------------ Stage 2.56: swinging
var swing := false                       # on the captain's own ship (scripts/ship.gd)
var _s := PackedVector3Array()           # where each belly is from the middle of its rope, along the world's axes
var _v := PackedVector3Array()
var _mid := PackedVector3Array()         # the middles, from the ship's own place, as they were
var _shiver := PackedFloat32Array()
var moved := 0.0                         # (tests) how far the bellies are from where they would hang, on the whole

func _swing(delta: float) -> void:
	var n := _ropes.size()
	var dt := minf(delta, 0.034)
	var B := global_basis
	var inv := B.inverse()
	var fresh := _s.size() != n
	if fresh:
		_s.resize(n); _v.resize(n); _mid.resize(n); _shiver.resize(n)
	moved = 0.0
	for i in n:
		var rp: Dictionary = _ropes[i]
		var a: Vector3 = B * (rp.la as Vector3)
		var b: Vector3 = B * (rp.lb as Vector3)
		var ab := b - a
		var d := ab.length()
		var rest: float = rp.rest
		var sag := minf(sqrt(maxf(0.0, 3.0 * d * (rest - d) / 8.0)), rest * 0.3) + d * 0.004
		var mid := (a + b) * 0.5
		var gust := 0.6 + 0.4 * sin(_t * 0.7 + float(rp.phase) * 0.3)
		var pull := Vector3(0, -9.8, 0) + wind_dir * AIR * gust
		var along := ab / maxf(d, 0.001)
		pull -= along * pull.dot(along)                         # (it hangs between its ends, not along itself)
		var hang := pull.normalized() * sag
		if fresh or sag < FREE:
			if not fresh and _shiver[i] > 0.001:
				var q := along.cross(Vector3.UP)
				hang += (q.normalized() if q.length() > 0.1 else Vector3.RIGHT) * _shiver[i] * sin(_t * (38.0 + 9.0 * float(rp.phase)))
				_shiver[i] = _shiver[i] * maxf(0.0, 1.0 - 3.2 * dt)
			_s[i] = hang
			_v[i] = Vector3.ZERO
			_mid[i] = mid
		else:
			var by := mid - _mid[i]                             # the rope has gone on by so much: its belly has not
			_mid[i] = mid
			if by.length() > 1.5: by = Vector3.ZERO
			var v: Vector3 = _v[i] + pull * dt
			v *= maxf(0.0, 1.0 - DAMP * dt)
			var s: Vector3 = _s[i] - by + v * dt
			s -= along * s.dot(along)
			v -= along * v.dot(along)
			var l := s.length()
			if l > sag:
				var out := s / l
				var hit := v.dot(out)
				if hit > 0.0:
					v -= out * hit * 1.12                       # (fetched up short; it gives a little back)
					if hit > 1.1: _shiver[i] = minf(0.05, hit * 0.012)
				s = out * sag
				v += -by / maxf(dt, 0.001) * 0.10
			_s[i] = s
			_v[i] = v.limit_length(9.0)
			moved += s.distance_to(hang)
			if _shiver[i] > 0.001:
				s += along.cross(s).normalized() * _shiver[i] * sin(_t * (30.0 + 7.0 * float(rp.phase)))
				_shiver[i] = _shiver[i] * maxf(0.0, 1.0 - 3.2 * dt)
			hang = s
		var o := inv * hang
		_img.set_pixel(i, 2, Color(float(rp.phase), o.x, o.y, o.z))
	_tex.update(_img)


# ------------------------------------------------------------------ Stage 2.59: giving way to the canvas
const AT := [0.2, 0.35, 0.5, 0.65, 0.8]
const A_TIME := 5                        # so many ropes looked at in a frame, one after another: by and by all of them
var sails: Array = []                    # the ship's own (scripts/ship.gd _sails)
var _cloth := {}                         # sail -> SailCloth
var _next := 0
var _want := PackedVector3Array()        # how far each rope's belly has to stand off
var _off := PackedVector3Array()

## A rope that runs where the canvas is lies against it, as a slack rope does: bowed out on its own side.
func _give_way(delta: float) -> void:
	var n := _ropes.size()
	if _want.size() != n:
		_want.resize(n)
		_off.resize(n)
	var inv := global_transform.affine_inverse()
	for j in mini(A_TIME, n):
		_next = (_next + 1) % n
		var rp: Dictionary = _ropes[_next]
		var push := Vector3.ZERO
		for s: Dictionary in sails:
			if not is_instance_valid(s.sail) or s.mat == null: continue
			var node: MeshInstance3D = s.sail
			if node.scale.y < 0.3: continue
			var x := node.global_transform.affine_inverse() * global_transform
			var a: Vector3 = x * (rp.la as Vector3)
			var b: Vector3 = x * (rp.lb as Vector3)
			if not (s.aabb as AABB).grow(0.7).intersects_segment(a, b): continue
			if not _cloth.has(node): _cloth[node] = SailCloth.of(node, s.square)
			var c: SailCloth = _cloth[node]
			var ax := 2 if s.square else 0
			var u := 0 if s.square else 2
			var sag: Vector3 = x.basis * (_s[_next] if _s.size() == n else Vector3.DOWN * 0.1)
			var over := []
			var side := 0.0
			for t: float in AT:
				var p := a.lerp(b, t) + sag * 4.0 * t * (1.0 - t)
				var y := c.belly(Vector2(p[u], p.y))
				if y == INF: continue
				over.append([t, p[ax] - y])
				side += p[ax] - y
			if over.is_empty(): continue
			side = 1.0 if side > 0.0 else -1.0
			var most := 0.0
			for o: Array in over: most = maxf(most, (float(rp.r) + 0.07 - o[1] * side) / (4.0 * o[0] * (1.0 - o[0])))
			if most > 0.0: push += node.global_transform.basis.orthonormalized()[ax] * side * minf(most, 1.1)
		_want[_next] = inv.basis * push
	var changed := false
	for i in n:
		if _off[i].distance_squared_to(_want[i]) > 0.0001:
			_off[i] = _off[i].lerp(_want[i], minf(1.0, delta * 4.0))
			_img.set_pixel(i, 3, Color(_off[i].x, _off[i].y, _off[i].z, 0.0))
			changed = true
	if changed and not swing: _tex.update(_img)


func colour(c: Color) -> void: _mat.set_shader_parameter("albedo", c)


func rope_count() -> int:
	return _ropes.size()


func _process(delta: float) -> void:
	if _model == null:
		return
	_t += delta
	_frame += 1
	if not static_mode or _frame % 8 == 0:
		for i in _movers.size():
			if not (_movers[i] as Node3D).transform.is_equal_approx(_stood[i]):
				rebuild()
				break
	# which way is down, and downwind, in the ship's own space
	var inv := global_basis.inverse()
	_mat.set_shader_parameter("down", inv * Vector3.DOWN)
	if static_mode: return
	if delta > 0.0: _work(delta)
	if phys: pass
	elif swing and is_visible_in_tree() and _tex and delta > 0.0:
		_mat.set_shader_parameter("swings", 1.0)
		if not sails.is_empty(): _give_way(delta)
		_swing(delta)
	_mat.set_shader_parameter("wind_l", inv * wind_dir)
	_mat.set_shader_parameter("rope_t", _t)


## Where the ends are now.
func rebuild() -> void:
	moved_yards = true
	if _ropes.is_empty():
		return
	for i in _movers.size(): _stood[i] = (_movers[i] as Node3D).transform
	var inv := global_transform.affine_inverse()
	var box := AABB()
	for i in _ropes.size():
		var rp: Dictionary = _ropes[i]
		var a: Vector3 = inv * (rp.a as Node3D).global_position
		var b: Vector3 = inv * (rp.b as Node3D).global_position
		rp.la = a
		rp.lb = b
		if static_mode: rp.rest = a.distance_to(b) * float(rp.give)          # (Stage 2.84: on a ship seen from elsewhere, at once)
		_img.set_pixel(i, 0, Color(a.x, a.y, a.z, rp.rest))
		_img.set_pixel(i, 1, Color(b.x, b.y, b.z, rp.r))
		if i == 0: box = AABB(a, Vector3.ZERO)
		box = box.expand(a).expand(b)
	if _tex == null:
		_tex = ImageTexture.create_from_image(_img)
		_mat.set_shader_parameter("ends", _tex)
	else: _tex.update(_img)
	custom_aabb = box.grow(3.0)
