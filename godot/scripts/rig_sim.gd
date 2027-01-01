class_name RigSim
extends Node
## Stage 2.68: the canvas and the cordage of a ship as bodies of their own, that have weight, are carried by the wind and come up against things.
##   a rope  is a chain of SEG links that do not stretch, hanging between where its ends are made fast. It lies over rails and castles (data/hull_tops.bin), round masts, stays, shrouds and yards,
##           and against the sails, on whichever side of them it is.
##   a sail  is a skin of N x N weights drawn tight between yard and clews. It is thrown about by the way she rolls and pitches, by gusts and by its own shaking when it luffs; and it fetches up
##           against masts, shrouds and stays (those SailClear.near has found for it) instead of going through them.
## All of the reckoning is done on another processor (WorkerThreadPool), STEP by STEP, while the game goes on; what comes of it is handed to the shaders (toon_sail, rope) as little pictures of
## numbers, the last two of them, between which they go over smoothly. On this side it is a matter of saying where everything stands. Only the captain's own ship is reckoned all the time; one that
## lies moored is let settle once (settle()), and the ships met at sea keep to the simpler sums in the shaders.

const SEG := 8                       # links to a rope
const N := 9                         # weights to a side of a sail
const STEP := 1.0 / 50.0
const MOST_STEPS := 6
const CELL := 0.25                   # of hull_tops.bin
const AIR := 4.4                     # what a full wind weighs against a rope beside its own weight
const SEEN := 260.0                  # metres from the camera beyond which nothing is reckoned

static var _tops := {}               # ship -> [nx, nz, x0, z0, bytes]
static var _index := {}
static var _skins := {}              # which sail -> what of it does not change

var ship_type := ""
var model: Node3D
var ropes: ShipRopes
var sails: Array = []                # the ship's own list (scripts/ship.gd _sails)
var lines: Array = []                # SailClear.lines
var wind := Vector3.ZERO             # which way it blows, in the world, by its strength
var gone := {}                       # shrouds cast off
var once := false

var _task := -1
var _looked := 0.0                   # how long ago it was last seen where everything stands
var _show := 0.0                     # what time it is in what is seen,
var _then_t := -STEP                 # ...and what time it was in the two pictures it goes between
var _now_t := 0.0
var _ready_t := 0.0                  # ...and in the one that is ready to follow them
var _frame := 0.016
var _basis_was := Basis()
var _S: Array = []                   # sails, as the reckoning knows them
var _R: Array = []                   # ropes
var _caps: Array = []                # [A, B, r, group] of all that is hard, in the ship's space
var _top: Array = []
var _made := false
var _turn := Basis()                 # how she has turned since the last time
var _steps := 0
var _down := Vector3.DOWN * 9.8
var _blow := Vector3.ZERO
var _t := 0.0
var _bytes := PackedByteArray()
var _img: Image
var _tex: ImageTexture
var _next := 0
var took := 0.0                      # (tests) milliseconds the last reckoning took, on its own processor
var strain := 0.0                    # (tests) how far the ropes are from where they would hang still


static func top_of(type: String) -> Array:
	if _tops.has(type): return _tops[type]
	var f := FileAccess.open("res://data/hull_tops.bin", FileAccess.READ)
	if f == null: return []
	if _index.is_empty():
		_index = JSON.parse_string(f.get_line())
		_index["_from"] = f.get_position()
	if not _index.has(type): return []
	var e: Array = _index[type]
	f.seek(int(_index["_from"]) + int(e[0]))
	_tops[type] = [int(e[1]), int(e[2]), float(e[3]), float(e[4]), f.get_buffer(int(e[1]) * int(e[2]))]
	return _tops[type]


static func on(p_model: Node3D, type: String, p_ropes: ShipRopes, p_sails: Array, p_lines: Array) -> RigSim:
	var r := RigSim.new()
	r.name = "RigSim"
	r.model = p_model
	r.ship_type = type
	r.ropes = p_ropes
	r.sails = p_sails
	r.lines = p_lines
	p_model.add_child(r)
	return r


## For a ship that lies still: her ropes let fall as they will lie, once.
static func settle(p_model: Node3D, type: String, p_ropes: ShipRopes, path := "") -> RigSim:
	var r := on(p_model, type, p_ropes, [], SailClear.lines(p_model, path))
	r.once = true
	return r


func _exit_tree() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1


# ------------------------------------------------------------------ what there is
func _make() -> void:
	_made = true
	_top = top_of(ship_type)
	_basis_was = model.global_basis.orthonormalized()
	_R.clear()
	for i in ropes.rope_count():
		var rp: Dictionary = ropes._ropes[i]
		var a: Vector3 = rp.la
		var b: Vector3 = rp.lb
		var p := PackedVector3Array()
		p.resize(SEG + 1)
		var d := a.distance_to(b)
		var sag := minf(sqrt(maxf(0.0, 3.0 * d * (float(rp.rest) - d) / 8.0)), float(rp.rest) * 0.3) + d * 0.004
		for k in SEG + 1:
			var t := float(k) / SEG
			p[k] = a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
		_R.append({"p": p, "was": p.duplicate(), "a": a, "b": b, "link": float(rp.rest) * 1.002 / SEG, "r": float(rp.r), "near": [], "cloth": {}, "ph": float(rp.phase)})
	var n := _R.size()
	if n > 0:
		_bytes.resize(n * (SEG + 1) * 2 * 16)
		_img = Image.create_from_data(n, (SEG + 1) * 2, false, Image.FORMAT_RGBAF, _bytes)
		_tex = ImageTexture.create_from_image(_img)
	_find_caps()


## Masts, stays, shrouds, tops, bowsprit; and the yards and booms where they are now.
func _find_caps() -> void:
	_caps.clear()
	for l: Dictionary in lines:
		if not gone.has(l.group): _caps.append([l.A, l.B, float(l.r), l.group])
	var inv := model.global_transform.affine_inverse()
	for y: MeshInstance3D in model.find_children("Yard_*", "MeshInstance3D", true, false) + model.find_children("Boom_*", "MeshInstance3D", true, false):
		if not y.is_visible_in_tree() and not once or y.mesh == null: continue
		var bb := y.get_aabb()
		var ax := bb.size.max_axis_index()
		if bb.size[ax] < 1.0: continue
		var c := bb.get_center()
		c[(ax + 1) % 3] = 0.0 if absf(c[(ax + 1) % 3]) < 0.3 else c[(ax + 1) % 3]
		c[(ax + 2) % 3] = 0.0 if absf(c[(ax + 2) % 3]) < 0.3 else c[(ax + 2) % 3]
		var a := c
		var b := c
		a[ax] = bb.position[ax]
		b[ax] = bb.end[ax]
		var x := inv * y.global_transform
		_caps.append([x * a, x * b, 0.05 + bb.size[ax] * 0.003, "yard"])


## What of a sail stays as it is: its weights, how far each bellies as it was cut, how free it is, and whether there is canvas there at all.
static func _skin(node: MeshInstance3D, square: bool) -> Dictionary:
	var key := "%s|%s|%s" % [node.name, node.mesh.get_aabb(), node.mesh.surface_get_array_len(0)]          # (not the mesh itself: that would keep it, and all her others, for good)
	if _skins.has(key): return _skins[key]
	var kept := SailCloth._read.has(node.mesh)
	var c := SailCloth.of(node, square)
	var bb := node.mesh.get_aabb()
	var u := 0 if square else 2
	var fwd := -1.0 if square else 1.0
	var o := Vector2(bb.position[u], bb.position.y)
	var cell := Vector2(bb.size[u], bb.size.y) / (N - 1)
	var mid := o + Vector2(bb.size[u], bb.size.y) * 0.5
	var sum := Vector2.ZERO                                              # (the middle of the canvas itself: a lateen's is not that of the box about it)
	for t: Array in c._tris: sum += (t[0] + t[1] + t[2]) / 3.0
	if not c._tris.is_empty(): mid = sum / c._tris.size()
	var rest := PackedFloat32Array()
	var free := PackedFloat32Array()
	var is_in := PackedByteArray()
	var pins: Array = []
	for e in node.get_children(): if String(e.name).begins_with("Clew"): pins.append(Vector2((e as Node3D).position[u], (e as Node3D).position.y))
	for j in N:
		for i in N:
			var q := o + cell * Vector2(i, j)
			var at := q
			var r := c.raw(at)
			var there := r.x != INF
			for k in 30:
				if r.x != INF: break
				at = q.lerp(mid, (k + 1) / 30.0)
				r = c.raw(at)
			if r.x == INF: r = Vector3(0, 0, 1)
			var m := clampf(1.0 - r.z, 0.0, 1.0)
			for p: Vector2 in pins: m *= smoothstep(0.0, 1.1, p.distance_to(at))
			rest.append(r.x * fwd)
			free.append(m)
			is_in.append(1 if there or at.distance_to(q) < maxf(cell.x, cell.y) * 0.3 else 0)
	if not kept: SailCloth._read.erase(node.mesh)
	_skins[key] = {"o": o, "cell": cell, "rest": rest, "free": free, "in": is_in, "u": u, "ax": 2 if square else 0, "fwd": fwd, "size": minf(bb.size[u], bb.size.y)}
	return _skins[key]


func _sail_of(s: Dictionary) -> Dictionary:
	var e: Dictionary = {"s": s, "node": s.sail, "skin": _skin(s.sail, s.square), "z": PackedFloat32Array(), "v": PackedFloat32Array(), "lo": PackedFloat32Array(), "hi": PackedFloat32Array(),
		"fill": float(s.fill), "fill_was": float(s.fill), "flutter": 0.0, "push": PackedFloat32Array([0, 0, 0, 0]), "at": [], "vel": [], "picked": [], "new": true, "ph": randf() * 9.0, "x": Transform3D(), "inv": Transform3D(), "set": true}
	for k: Array in [["z", 0.0], ["v", 0.0], ["lo", -99.0], ["hi", 99.0]]:
		var f := PackedFloat32Array()
		f.resize(N * N)
		f.fill(k[1])
		e[k[0]] = f
	var b := PackedByteArray()
	b.resize(N * N * 2 * 4)
	e.bytes = b
	e.img = Image.create_from_data(N, N * 2, false, Image.FORMAT_RF, b)
	e.tex = ImageTexture.create_from_image(e.img)
	var S: Dictionary = e.skin
	var m: ShaderMaterial = s.mat
	if m:
		m.set_shader_parameter("skin_map", e.tex)
		m.set_shader_parameter("skin_box", Vector4(S.o.x, S.o.y, 1.0 / maxf(0.01, S.cell.x), 1.0 / maxf(0.01, S.cell.y)))
		m.set_shader_parameter("skin", 1.0)
	s.skin_sim = e
	(s.sail as Node).set_meta("skin", e)
	return e


# ------------------------------------------------------------------ every frame
func _process(delta: float) -> void:
	if model == null or not is_instance_valid(ropes) or delta <= 0.0: return
	if not _made:
		if ropes.rope_count() > 0 and not ropes._ropes[0].has("la"): return
		_make()
	# Stage 2.76: what is seen runs on a clock of its own, STEP by STEP behind the reckoning, and goes over from one picture to the next just when it has come to the first of them. (The pictures
	# had been put up as soon as they were ready, wherever between the last two she was: she leapt back, or stood still, and went over the same bit of its way again.)
	_looked += delta
	_show += delta
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_ready_t = _t
		if once:
			_publish()
			_tell_mix(1.0)
			queue_free()
			return
	if _task < 0 and _ready_t > _now_t and _show >= _now_t:
		_publish()
		_then_t = _now_t
		_now_t = _ready_t
	_show = minf(_show, _now_t)                                           # (late: it waits, and goes on from there)
	_tell_mix(clampf((_show - _then_t) / maxf(_now_t - _then_t, 0.001), 0.0, 1.0))
	if _task >= 0 or _ready_t > _now_t: return
	if once: _steps = 90
	else:
		_frame = lerpf(_frame, minf(delta, 0.1), 0.1)
		_steps = clampi(ceili((_show + _frame * 2.0 - _now_t) / STEP), 1, MOST_STEPS)
		var cam := get_viewport().get_camera_3d()
		if cam and cam.global_position.distance_squared_to(model.global_position) > SEEN * SEEN: return
		if not model.is_visible_in_tree(): return
	_look(_looked)
	_looked = 0.0
	_task = WorkerThreadPool.add_task(_reckon, false, "rig")


func _tell_mix(k: float) -> void:
	if ropes._mat: ropes._mat.set_shader_parameter("sim_mix", k)
	for e: Dictionary in _S: if e.s.mat: (e.s.mat as ShaderMaterial).set_shader_parameter("skin_mix", k)


## Where everything stands: the reckoning reads nothing of the scene itself.
func _look(dt: float) -> void:
	var B := model.global_basis.orthonormalized()
	_turn = B.inverse() * _basis_was
	_basis_was = B
	_down = B.inverse() * (Vector3.DOWN * 9.8)
	_blow = B.inverse() * wind
	for i in _R.size():
		_R[i].a = ropes._ropes[i].la
		_R[i].b = ropes._ropes[i].lb
		_R[i].link = float(ropes._ropes[i].rest) * 1.002 / SEG          # (Stage 2.84: the hands take it in and pay it out)
	if once: return
	if ropes.moved_yards or _caps.is_empty():
		ropes.moved_yards = false
		_find_caps()
	for i in range(_S.size() - 1, -1, -1): if not is_instance_valid(_S[i].node): _S.remove_at(i)
	for s: Dictionary in sails:
		if s.mat == null or not is_instance_valid(s.sail): continue
		var e: Dictionary = s.skin_sim if s.has("skin_sim") else _sail_of(s)
		if not _S.any(func(o: Dictionary) -> bool: return is_same(o, e)): _S.append(e)
		var node: MeshInstance3D = s.sail
		e.fill = float(s.fill)
		e.flutter = float(s.flutter)
		e.set = node.scale.y > 0.3 and node.is_visible_in_tree()
		if s.has("picked") and not is_same(s.picked, e.picked):
			e.picked = s.picked
			e.new = true
		var x := model.global_transform.affine_inverse() * node.global_transform
		e.x = x
		e.inv = x.affine_inverse()
		# how its frame is thrown about: at its four corners, along the way it bellies
		var S: Dictionary = e.skin
		var n := (B * (x.basis[S.ax] as Vector3)).normalized() * float(S.fwd)
		var at: Array = []
		var push := PackedFloat32Array([0, 0, 0, 0])
		for c in 4:
			var q := Vector3.ZERO
			q[S.u] = S.o.x + (S.cell.x * (N - 1) if c % 2 == 1 else 0.0)
			q.y = S.o.y + (S.cell.y * (N - 1) if c > 1 else 0.0)
			at.append(B * (x * q))
		if (e.at as Array).size() == 4 and dt > 0.0:
			var vel: Array = []
			for c in 4: vel.append(((at[c] as Vector3) - (e.at[c] as Vector3)).dot(n) / dt)
			var easy := clampf(dt * 12.0, 0.0, 1.0)                              # (a hull has weight: what comes and goes from one picture to the next is not her)
			if (e.vel as Array).size() == 4: for c in 4: vel[c] = lerpf(e.vel[c], vel[c], easy)
			if (e.vel as Array).size() == 4: for c in 4: push[c] = clampf(-(float(vel[c]) - float(e.vel[c])) / dt, -6.0, 6.0) + _down.dot(x.basis[S.ax] * float(S.fwd)) * 0.12
			e.vel = vel
		e.at = at
		e.push = push


func _publish() -> void:
	if _tex:
		_img.set_data(_R.size(), (SEG + 1) * 2, false, Image.FORMAT_RGBAF, _bytes)
		_tex.update(_img)
		if ropes._mat:
			ropes._mat.set_shader_parameter("chains", _tex)
			ropes._mat.set_shader_parameter("chained", 1.0)
	for e: Dictionary in _S:
		if not e.has("told"): continue
		e.erase("told")
		e.shown = e.z
		(e.img as Image).set_data(N, N * 2, false, Image.FORMAT_RF, e.bytes)
		(e.tex as ImageTexture).update(e.img)


# ------------------------------------------------------------------ on the other processor
func _reckon() -> void:
	var t0 := Time.get_ticks_usec()
	for e: Dictionary in _S:
		if e.new:
			e.new = false
			_bounds(e)
	for k in _steps:
		_t += STEP
		for e: Dictionary in _S: if e.set: _sail_step(e)
		_ropes_step(k == 0)
	_write()
	took = (Time.get_ticks_usec() - t0) / 1000.0


## How far each weight of the skin may go either way before it is up against something. (As SailClear.held has it.)
func _bounds(e: Dictionary) -> void:
	var S: Dictionary = e.skin
	var lo: PackedFloat32Array = e.lo
	var hi: PackedFloat32Array = e.hi
	lo.fill(-99.0)
	hi.fill(99.0)
	var flat: float = maxf(S.cell.x, S.cell.y) * 0.55
	var u: int = S.u
	var ax: int = S.ax
	var fwd: float = S.fwd
	var rest: PackedFloat32Array = S.rest
	for p: Array in e.picked:
		var a := Vector2(p[1][u], p[1].y)
		var ba := Vector2(p[2][u], p[2].y) - a
		var l2 := maxf(ba.length_squared(), 1e-6)
		var side: float = p[4]
		var r: float = p[3]
		for j in N:
			for i in N:
				var q: Vector2 = S.o + S.cell * Vector2(i, j)
				var h := clampf((q - a).dot(ba) / l2, 0.0, 1.0)
				var off := q.distance_to(a + ba * h)
				var beyond := maxf(0.0, off - flat - r)
				if beyond > 2.0: continue
				var lim: float = lerpf(p[1][ax], p[2][ax], h) * fwd - side * (r - SailClear.STEEP * beyond)
				var k := j * N + i
				if (rest[k] * float(e.fill) - lim) * side > SailClear.PUSH * 1.5: continue
				if side > 0.0: hi[k] = minf(hi[k], lim)
				else: lo[k] = maxf(lo[k], lim)
	e.lo = lo
	e.hi = hi


func _sail_step(e: Dictionary) -> void:
	var S: Dictionary = e.skin
	var z: PackedFloat32Array = e.z
	var v: PackedFloat32Array = e.v
	var rest: PackedFloat32Array = S.rest
	var free: PackedFloat32Array = S.free
	var lo: PackedFloat32Array = e.lo
	var hi: PackedFloat32Array = e.hi
	var fill := move_toward(float(e.fill_was), float(e.fill), STEP * 1.5)
	var df := fill - float(e.fill_was)
	e.fill_was = fill
	var push: PackedFloat32Array = e.push
	var size: float = S.size
	var fl: float = float(e.flutter) * (3.5 + size * 0.5)
	var gust := _blow.length() * (0.30 + 0.035 * size)
	var t := _t + float(e.ph)
	var tight := 1.0 / (0.03 + 0.055 * size)
	var cu: float = S.cell.x
	var cw: float = S.cell.y
	var was := z.duplicate()
	for j in N:
		var w: float = S.o.y + cw * j
		var fj := float(j) / (N - 1)
		var pl := lerpf(push[0], push[2], fj)
		var pr := lerpf(push[1], push[3], fj)
		for i in N:
			var k := j * N + i
			var m := free[k]
			if m < 0.03:
				z[k] = 0.0
				continue
			var h := was[k]
			var lap := (was[k - 1] if i > 0 else h) + (was[k + 1] if i < N - 1 else h) + (was[k - N] if j > 0 else h) + (was[k + N] if j < N - 1 else h) - 4.0 * h
			var u: float = S.o.x + cu * i
			var a := 95.0 * lap - 13.0 * h * (1.0 + h * h * tight * tight * 0.6) - 1.7 * v[k] + lerpf(pl, pr, float(i) / (N - 1)) * m
			a += gust * m * sin(t * 1.9 + u * 0.35 - w * 0.22) * (0.6 + 0.4 * sin(t * 0.43))
			if fl > 0.05: a += fl * m * (sin(u * 0.85 + w * 0.55 - t * 7.0) + 0.6 * sin(u * 1.6 - w * 0.45 - t * 11.0)) * 3.0
			var s := v[k] + a * STEP
			h += s * STEP * minf(1.0, m * 3.0) - df * rest[k] * m
			var at := rest[k] * fill + h
			if at > hi[k]:
				h += hi[k] - at
				if s > 0.0: s *= -0.15
			elif at < lo[k]:
				h += lo[k] - at
				if s < 0.0: s *= -0.15
			z[k] = h
			v[k] = s
	e.z = z
	e.v = v


## How far this place of the sail's plane stands out just now (INF: no canvas there).
static func skin_at(e: Dictionary, q: Vector2) -> float:
	var S: Dictionary = e.skin
	var x: float = (q.x - S.o.x) / S.cell.x
	var y: float = (q.y - S.o.y) / S.cell.y
	if x < 0.0 or y < 0.0 or x > N - 1.0 or y > N - 1.0: return INF
	var i := mini(int(x), N - 2)
	var j := mini(int(y), N - 2)
	x -= i
	y -= j
	var k := j * N + i
	var is_in: PackedByteArray = S["in"]
	if is_in[k] * (1.0 - x) * (1.0 - y) + is_in[k + 1] * x * (1.0 - y) + is_in[k + N] * (1.0 - x) * y + is_in[k + N + 1] * x * y < 0.62: return INF
	var z: PackedFloat32Array = e.z
	var rest: PackedFloat32Array = S.rest
	var f: float = e.fill_was
	return lerpf(lerpf(z[k] + rest[k] * f, z[k + 1] + rest[k + 1] * f, x), lerpf(z[k + N] + rest[k + N] * f, z[k + N + 1] + rest[k + N + 1] * f, x), y)


## The skin's own part of that alone, for SailCloth.
static func stands_off(e: Dictionary, q: Vector2) -> float:
	var S: Dictionary = e.skin
	var x: float = clampf((q.x - S.o.x) / S.cell.x, 0.0, N - 1.001)
	var y: float = clampf((q.y - S.o.y) / S.cell.y, 0.0, N - 1.001)
	var i := int(x)
	var j := int(y)
	x -= i
	y -= j
	var k := j * N + i
	var z: PackedFloat32Array = e.get("shown", PackedFloat32Array())          # (the last that was handed over: the other is being worked on)
	return lerpf(lerpf(z[k], z[k + 1], x), lerpf(z[k + N], z[k + N + 1], x), y) if z.size() == N * N else 0.0


func _height(x: float, z: float) -> float:
	var i := roundi((x - float(_top[2])) / CELL)
	var j := roundi((z - float(_top[3])) / CELL)
	if i < 0 or j < 0 or i >= int(_top[0]) or j >= int(_top[1]): return -9.0
	var b: int = (_top[4] as PackedByteArray)[j * int(_top[0]) + i]
	return b * 0.05 + 0.03 if b > 0 else -9.0


## What a rope can come up against at all, where it hangs now.
func _neighbours(r: Dictionary) -> void:
	var a: Vector3 = r.a
	var b: Vector3 = r.b
	var p: PackedVector3Array = r.p
	var reach := 0.35 + maxf(p[SEG / 2].distance_to((a + b) * 0.5), 0.1)
	var near: Array = []
	var box := AABB(a, Vector3.ZERO).expand(b).grow(reach)
	for c: Array in _caps:
		if not box.grow(float(c[2])).intersects_segment(c[0], c[1]): continue
		var q := Geometry3D.get_closest_points_between_segments(a, b, c[0], c[1])
		if q[0].distance_to(q[1]) > reach + float(c[2]): continue
		near.append(c)
	r.near = near
	var cloth := {}
	for i in _S.size():
		var e: Dictionary = _S[i]
		if not e.set: continue
		var S: Dictionary = e.skin
		var inv: Transform3D = e.inv
		var sum := 0.0
		var n := 0
		for k in range(1, SEG):
			var l := inv * p[k]
			var y := skin_at(e, Vector2(l[S.u], l.y))
			if y == INF: continue
			sum += l[S.ax] * float(S.fwd) - y
			n += 1
		if n == 0: continue
		var m := sum / n
		if absf(m) > 1.6: continue
		var side: float = (r.cloth as Dictionary).get(i, 0.0)
		if side == 0.0 or absf(m) > 0.4: side = 1.0 if m >= 0.0 else -1.0
		cloth[i] = side
	r.cloth = cloth


func _ropes_step(first: bool) -> void:
	var n := _R.size()
	if n == 0: return
	for k in (n if once and _steps == 90 and _next == 0 else 3):
		_neighbours(_R[_next % n])
		_next = _next + 1
	var g := _down * STEP * STEP
	var force := _blow * AIR * STEP * STEP
	for r: Dictionary in _R:
		var p: PackedVector3Array = r.p
		var was: PackedVector3Array = r.was
		var link: float = r.link
		var gust := 0.65 + 0.35 * sin(_t * 0.7 + float(r.ph)) + 0.12 * sin(_t * 2.3 + float(r.ph) * 2.0)
		var f := g + force * gust
		p[0] = r.a
		p[SEG] = r.b
		for k in range(1, SEG):
			var q := p[k]
			var w := _turn * was[k] if first else was[k]
			was[k] = q
			p[k] = q + (q - w).limit_length(0.16) * 0.988 + f
		var full := (r.a as Vector3).distance_to(r.b)
		if full > link * SEG: link = full / SEG                              # (hauled taut)
		for it in 4:
			for k in SEG:
				var a := p[k]
				var b := p[k + 1]
				var d := b - a
				var l := d.length()
				if l <= link or l < 1e-5: continue
				d *= (l - link) / l
				if k == 0: p[k + 1] = b - d
				elif k == SEG - 1: p[k] = a + d
				else:
					p[k] = a + d * 0.5
					p[k + 1] = b - d * 0.5
		_come_up(r, p)
		r.p = p
		r.was = was


## Out of whatever it has got into.
func _come_up(r: Dictionary, p: PackedVector3Array) -> void:
	var a: Vector3 = r.a
	var b: Vector3 = r.b
	var rr: float = r.r
	for c: Array in r.near:
		var need: float = float(c[2]) + rr + 0.015
		for k in SEG:
			var q := Geometry3D.get_closest_points_between_segments(p[k], p[k + 1], c[0], c[1])
			var d := q[0] - q[1]
			var l := d.length()
			if l >= need: continue
			var ends := minf(q[0].distance_to(a), q[0].distance_to(b))
			if ends < need + 0.30: continue                               # (it is made fast there)
			var out := d / l if l > 0.004 else (p[k + 1] - p[k]).cross((c[1] as Vector3) - c[0]).normalized()
			if out.length_squared() < 0.5: continue
			out *= need - l
			var h := clampf(q[0].distance_to(p[k]) / maxf(0.001, p[k].distance_to(p[k + 1])), 0.0, 1.0)
			var ww := (1.0 - h) * (1.0 - h) + h * h
			if k > 0: p[k] += out * ((1.0 - h) / ww)
			if k < SEG - 1: p[k + 1] += out * (h / ww)
	for i: int in r.cloth:
		if i >= _S.size(): continue
		var e: Dictionary = _S[i]
		var S: Dictionary = e.skin
		var side: float = r.cloth[i]
		var inv: Transform3D = e.inv
		var way: Vector3 = (e.x as Transform3D).basis[S.ax] * float(S.fwd)
		for k in range(1, SEG):
			var l := inv * p[k]
			var y := skin_at(e, Vector2(l[S.u], l.y))
			if y == INF: continue
			var over := rr + 0.06 - (l[S.ax] * float(S.fwd) - y) * side
			if over > 0.0 and over < 1.5: p[k] += way * side * over
	if _top.is_empty(): return
	for k in range(1, SEG):
		var q := p[k]
		if q.y > 9.0: continue
		var h := _height(q.x, q.z)
		var over := h + rr - q.y
		if over <= 0.0: continue
		if over < 0.55 or q.distance_to(a) < 0.5 or q.distance_to(b) < 0.5:
			p[k].y += minf(over, 0.3)
			continue
		# beside a wall of hers: the shortest way out of it
		var best := over
		var to := Vector3(q.x, h + rr, q.z)
		for e: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			for s in range(1, 5):
				if s * CELL >= best: break
				if _height(q.x + e.x * s * CELL, q.z + e.y * s * CELL) + rr < q.y:
					best = s * CELL
					to = Vector3(q.x + e.x * s * CELL, q.y, q.z + e.y * s * CELL)
					break
		p[k] = q.move_toward(to, 0.25)


## Into the pictures the shaders read: the upper half is how it was, the lower how it is.
func _write() -> void:
	var n := _R.size()
	if n > 0:
		var half := n * (SEG + 1) * 16
		var out := PackedVector4Array()
		out.resize(n * (SEG + 1))
		strain = 0.0
		for i in n:
			var r: Dictionary = _R[i]
			var a: Vector3 = r.a
			var b: Vector3 = r.b
			var p: PackedVector3Array = r.p
			for k in SEG + 1:
				var o := p[k] - a.lerp(b, float(k) / SEG)                       # (from the straight line between its ends: those the shader has as they are)
				out[k * n + i] = Vector4(o.x, o.y, o.z, 0.0)
			strain += (p[SEG / 2] - (r.was as PackedVector3Array)[SEG / 2]).length()
		var now := out.to_byte_array()
		_bytes = (_bytes.slice(half) if _made_once and not once else now) + now
	for e: Dictionary in _S:
		var now := (e.z as PackedFloat32Array).to_byte_array()
		if not e.set:                                                          # (one that is not reckoned stands still, instead of going the last of its way over and over)
			if e.get("still", false): continue
			e.still = true
			e.bytes = now + now
			e.told = true
			continue
		e.still = false
		e.bytes = (e.bytes as PackedByteArray).slice(N * N * 4) + now
		e.told = true
	_made_once = true


var _made_once := false
