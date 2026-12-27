extends Node3D
## Stage 2.39: the animals of the sea and the birds round the ship (data/wildlife.json says what lived where about 1502; models: tools/wildlife/build_wildlife.py). A few meetings at a time are
## kept going in the waters round her: a pod of dolphins that may come and play at her bow (or at any other ship's), a whale blowing, a shark's fin, a shoal with birds diving on it, seals
## watching from the water by the shore, gulls about the masts. When one is over or left behind, another is made up somewhere ahead by and by.
##
## None of it touches the rest of the game, and it is kept cheap: each animal is a place, a speed and a phase, all of a kind are drawn at once (a MultiMesh), and they swim and fly in the
## shader. How many there may be is a setting ("wildlife"), and if the picture comes slowly there are fewer.

const SEA_GROUPS := 4
const BIRD_GROUPS := 3
const MOST := 70                     # animals at a time (at the setting "Usual")
const ROOM := 48                     # of one kind
const SPAWN := [260.0, 620.0]        # metres off
const LOST := 950.0                  # left behind
const PUFFS := 160
const RINGS := 48
const G := 9.8
const FLIES := ["gull", "tern", "gannet", "booby", "albatross", "petrel", "shearwater", "frigatebird", "tropicbird", "pelican", "cormorant", "fish_eagle", "puffin", "puffin_sit", "gull_sit", "great_auk", "eider"]
const FISHY := ["blue_shark", "white_shark", "hammerhead", "whale_shark", "basking_shark", "tuna", "dorado", "salmon", "shoal_silver", "shoal_dark", "shoal_reef", "sunfish", "flying_fish"]
const CALLS := {"gull": ["gull_0", "gull_2", "gull_4", "gull_6"], "tern": ["tern_0", "tern_1", "tern_2", "tern_3"], "albatross": ["albatross"], "petrel": ["petrel"], "eagle": ["eagle", "eagle_1"],
	"seal": ["seal_0", "seal_1", "seal_2"], "walrus": ["walrus_0", "walrus_1"], "auk": ["auk_0", "auk_1"], "gannet": ["gannet_0", "gannet_1"], "penguin": ["penguin_0", "penguin_1"]}

var ship: Node3D
var cam: Camera3D
var quiet := false                   # (the prologue: nothing is made up)
var groups: Array = []
var D: Dictionary
var budget := 1.0                    # how many of the usual number there may be, by how fast the picture comes
var spent_us := 0.0                  # (tests: microseconds a frame)
var _kinds := {}                     # kind -> {mm, mi, n, mat, L}
var _puffs: Array = []               # [pos, vel, age, life, size, solid]
var _rings: Array = []               # [pos, age, life, size]
var _spray: MultiMesh
var _foam: MultiMesh
var _mats: Array = []
var _players: Array = []
var _heard := {}
var _t := 0.0
var _next := 3.0
var _slow := 0.0
var _rng := RandomNumberGenerator.new()
var _at := Vector2.ZERO
var _ships: Array = []               # ships near by: {p, v (velocity), h, L, B, ours}
var _ships_t := 0.0
var _volley := 0.0


func _ready() -> void:
	_rng.randomize()
	D = JSON.parse_string(FileAccess.get_file_as_string("res://data/wildlife.json"))
	_spray = _discs(PUFFS, false)
	_foam = _discs(RINGS, true)
	for i in 5:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Ambience"
		p.unit_size = 26.0
		p.max_distance = 520.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		_players.append(p)


func _discs(n: int, flat: bool) -> MultiMesh:
	var q: PrimitiveMesh = PlaneMesh.new() if flat else QuadMesh.new()
	q.size = Vector2.ONE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/spray.gdshader")
	m.set_shader_parameter("flat_", flat)
	m.render_priority = 2
	_mats.append(m)
	return _multi(q, m, n)[0]


func _multi(mesh: Mesh, mat: Material, n: int) -> Array:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	for i in n: mm.set_instance_color(i, Color.WHITE)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-1100, -60, -1100), Vector3(2200, 180, 2200))          # (the node goes along with the ship)
	add_child(mi)
	return [mm, mi]


func _kind(k: String) -> Dictionary:
	if _kinds.has(k): return _kinds[k]
	var g: Node = (load("res://assets/wildlife/%s.glb" % k) as PackedScene).instantiate()
	var mesh: Mesh = (g.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	g.free()
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/wildlife.gdshader")
	var L: float = mesh.get_aabb().size.z
	m.set_shader_parameter("kind", 2 if k in FLIES else 1 if k in FISHY else 0)
	m.set_shader_parameter("size", 0.4 if k.begins_with("shoal") else L)
	m.set_shader_parameter("bend", 0.16 if k in FISHY else 0.12)
	m.render_priority = 1
	var r := _multi(mesh, m, ROOM)
	_kinds[k] = {"mm": r[0], "mi": r[1], "n": 0, "L": L, "mat": m, "idle": 0.0}
	return _kinds[k]


# ------------------------------------------------------------------ drawing
var _origin := Vector3.ZERO

## One animal, here. heading, pitch (up), roll; custom: phase, swimming, wings, water level.
func _put(k: String, p: Vector3, heading: float, pitch: float, roll: float, phase: float, swim: float, flap: float, level: float, size := 1.0) -> void:
	var K := _kind(k)
	if int(K.n) >= ROOM: return
	var b := Basis.from_euler(Vector3(pitch, heading, roll))
	if size != 1.0: b = b.scaled(Vector3.ONE * size)
	(K.mm as MultiMesh).set_instance_transform(K.n, Transform3D(b, p - _origin))
	(K.mm as MultiMesh).set_instance_custom_data(K.n, Color(fmod(phase, TAU), swim, flap, level))
	K.n += 1


func splash(p: Vector3, size: float, drops := 6) -> void:
	_rings.append([Vector3(p.x, 0.0, p.z), 0.0, 1.6 + size * 0.5, size * 2.6])
	if _rings.size() > RINGS: _rings.pop_front()
	for i in int(drops * lerpf(0.5, 1.0, budget)):
		if _puffs.size() >= PUFFS: return
		var a := _rng.randf() * TAU
		_puffs.append([p + Vector3(cos(a), 0.0, sin(a)) * size * 0.3, Vector3(cos(a) * size * 0.8, size * _rng.randf_range(1.2, 2.8), sin(a) * size * 0.8), 0.0, _rng.randf_range(0.5, 1.0), size * _rng.randf_range(0.35, 0.8), 0.85])


## A whale's breath: a plume that hangs a little and drifts off downwind.
func _blow(p: Vector3, h: float, slant := 0.0, heading := 0.0) -> void:
	var w := World.wind_at(p.x, p.z)
	var drift := Vector3(-sin(w.x), 0.0, -cos(w.x)) * w.y * 1.5
	for i in 12:
		if _puffs.size() >= PUFFS: return
		var up := _rng.randf_range(0.35, 1.0)
		var v := Vector3(_rng.randf_range(-0.1, 0.1), 1.0, _rng.randf_range(-0.1, 0.1)) + Vector3(-sin(heading), 0.0, -cos(heading)) * slant
		_puffs.append([p, v * sqrt(2.0 * G * h * up) * 0.62 + drift, 0.0, _rng.randf_range(1.4, 2.4), h * 0.22 * _rng.randf_range(0.7, 1.3), 0.5, 0.35])


func _sound(id: String, p: Vector3, db := 0.0, pitch := 1.0) -> void:
	if _t - float(_heard.get(id, -100.0)) < 0.6: return
	for a: AudioStreamPlayer3D in _players:
		if a.playing: continue
		var path := "res://assets/audio/region/%s.ogg" % id
		if not ResourceLoader.exists(path): return
		_heard[id] = _t
		a.stream = load(path)
		a.position = p - _origin
		a.volume_db = db
		a.pitch_scale = pitch * _rng.randf_range(0.93, 1.07)
		a.play()
		return


func _call(g: Dictionary, p: Vector3, db := -4.0) -> void:
	if g.e.has("call"): _sound(CALLS[g.e.call][_rng.randi() % CALLS[g.e.call].size()], p, db)


# ------------------------------------------------------------------ what is met with, and where
static func _within(x: float, bands: Array) -> bool:
	for b: Array in bands: if x >= float(b[0]) and x <= float(b[1]): return true
	return false


static func lives_at(e: Dictionary, lon: float, lat: float, coast: float) -> bool:
	if not _within(lat, e.lat): return false
	if e.has("coast") and (coast < float(e.coast[0]) or coast > float(e.coast[1])): return false
	if e.has("lon") and not _within(lon, e.lon) and not _within(lon + 360.0, e.lon) and not _within(lon - 360.0, e.lon): return false
	return true


## Everything that may be met with there: [id, weight].
func known_at(p: Vector2, list: String) -> Array:
	var lat := 36.0 - p.y / World.DEG
	var lon := World.wrap_x(p.x) / World.DEG - 20.0
	var coast: float = minf(World.coast_distance(p.x, p.y), 1499.0)
	if coast >= 1490.0: coast = 1e6
	var out: Array = []
	var night := Game.minutes < 330.0 or Game.minutes > 1200.0
	for id: String in D[list]:
		var e: Dictionary = D[list][id]
		if not lives_at(e, lon, lat, coast): continue
		if night and e.get("day", false): continue
		var w := float(e.w)
		if World.storm > 0.45: w *= 2.5 if e.get("storm", false) else (1.0 if e.act == "soar" else 0.35)
		elif e.get("storm", false): w *= 0.4
		out.append([id, w])
	return out


func _draw_one(l: Array) -> String:
	var sum := 0.0
	for x: Array in l: sum += float(x[1])
	var r := _rng.randf() * sum
	for x: Array in l:
		r -= float(x[1])
		if r <= 0.0: return x[0]
	return ""


func animals() -> int:
	var n := 0
	for g: Dictionary in groups: n += (g.m as Array).size()
	return n


func share() -> float:
	return {"none": 0.0, "few": 0.45}.get(String(Settings.data.get("wildlife", "usual")), 1.0) * budget


func _meet() -> void:
	var k := share()
	if k <= 0.0 or animals() >= MOST * k: return
	for list: String in ["sea", "birds"]:
		var have := groups.filter(func(g: Dictionary) -> bool: return g.list == list).size()
		if have >= ceili((SEA_GROUPS if list == "sea" else BIRD_GROUPS) * k): continue
		if _rng.randf() > (0.55 if list == "sea" else 0.4): continue
		var at := _somewhere()
		if at == Vector2.INF: continue
		var id := _draw_one(known_at(at, list).filter(func(x: Array) -> bool: return not groups.any(func(g: Dictionary) -> bool: return g.id == x[0])))
		if id != "": make(id, at, list)


## In the water ahead of her for choice, where it is deep enough.
func _somewhere() -> Vector2:
	for i in 8:
		var fast: bool = absf(ship.speed) > 3.0
		var a: float = ship.heading + (_rng.randfn(0.0, 0.8) if fast else _rng.randf() * TAU)
		var q := _at + Vector2(-sin(a), -cos(a)) * _rng.randf_range(SPAWN[0], SPAWN[1])
		if World.height_at(q.x, q.y) < -4.0: return q
	return Vector2.INF


## (Also for tests and pictures: this meeting, here.)
func make(id: String, at: Vector2, list := "sea") -> Dictionary:
	var e: Dictionary = D[list][id]
	var n := _rng.randi_range(int(e.n[0]), maxi(int(e.n[0]), roundi(int(e.n[1]) * lerpf(0.6, 1.0, share()))))
	var g := {"id": id, "e": e, "list": list, "act": e.act, "kind": e.kinds[_rng.randi() % e.kinds.size()], "p": at, "h": _rng.randf() * TAU, "t": 0.0, "life": _rng.randf_range(150.0, 320.0), "m": [], "look": 0.0, "say": _rng.randf_range(2.0, 9.0)}
	var L: float = _kind(g.kind).L
	for i in n:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * (2.0 + L * 1.6 * sqrt(float(n)))
		var o := Vector2(cos(a), sin(a)) * r
		g.m.append({"o": o, "p": at + o, "v": Vector2.ZERO, "ph": _rng.randf() * TAU, "k": _rng.randf_range(0.88, 1.12), "next": _rng.randf_range(0.5, 8.0), "s": "", "st": 0.0, "h": g.h, "y": 0.0})
	var act := String(e.act)
	if act in ["follow", "soar", "line"]:
		if act == "line":                                             # they come over from one side and go by
			var to: Vector2 = _at + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(20.0, 160.0) + Vector2(-sin(ship.heading), -cos(ship.heading)) * ship.speed * 25.0
			g.h = _head(to - at)
		for m: Dictionary in g.m:
			m.y = _rng.randf_range(4.0, 14.0)
			m.vy = 0.0
			m.roll = 0.0
	elif act == "shoal":
		g.divers = []
		if e.get("birds", false) and _rng.randf() < 0.75 and Game.minutes > 330.0 and Game.minutes < 1200.0:
			var lat := 36.0 - at.y / World.DEG
			for d: Dictionary in D.divers:
				if not _within(lat, d.lat): continue
				g.diver = d.kind
				break
			for i in _rng.randi_range(4, 7): g.divers.append({"a": _rng.randf() * TAU, "r": _rng.randf_range(7.0, 18.0), "alt": _rng.randf_range(9.0, 17.0), "s": "round", "st": 0.0, "next": _rng.randf_range(1.0, 8.0), "p": Vector3(at.x, 14.0, at.y), "ph": _rng.randf() * TAU})
	elif act == "whale":
		for m: Dictionary in g.m:
			m.s = "under"
			m.st = -_rng.randf_range(0.0, 6.0)
			m.wait = 2.0
			m.y = -9.0
	groups.append(g)
	return g


static func _head(d: Vector2) -> float: return atan2(-d.x, -d.y)
static func _fwd(h: float) -> Vector2: return Vector2(-sin(h), -cos(h))


# ------------------------------------------------------------------ every frame
func _process(delta: float) -> void:
	if ship == null or cam == null or delta <= 0.0: return
	var t0 := Time.get_ticks_usec()
	_t += delta
	var at := Vector2(ship.position.x, ship.position.z)
	if at.distance_to(_at) > 3000.0:                               # (a new place: none of these are here)
		groups.clear()
		_puffs.clear()
		_rings.clear()
	_at = at
	_origin = Vector3(at.x, 0.0, at.y)
	position = _origin
	for k: String in _kinds: _kinds[k].n = 0
	_slow = lerpf(_slow, delta, 0.02)
	if _t > 8.0 and DisplayServer.get_name() != "headless":
		if _slow > 1.0 / 38.0: budget = maxf(0.3, budget - delta * 0.05)
		elif _slow < 1.0 / 52.0: budget = minf(1.0, budget + delta * 0.02)
	_ships_t -= delta
	if _ships_t <= 0.0:
		_ships_t = 0.5
		_look_for_ships()
	else:
		for s: Dictionary in _ships: s.p += s.v * delta
		if not _ships.is_empty() and _ships[0].ours: _ships[0].merge(_us(), true)
	_next -= delta
	if _next <= 0.0:
		_next = _rng.randf_range(4.0, 9.0) if not ship.docked else 25.0
		if not quiet: _meet()
	var over: Array = []
	for g: Dictionary in groups:
		g.t = float(g.t) + delta
		var act := String(g.act)
		match act:
			"pod", "leapers": _pod(g, delta)
			"whale": _whales(g, delta)
			"shark": _sharks(g, delta)
			"drift": _drift(g, delta)
			"shoal": _shoal(g, delta)
			"flyers": _flyers(g, delta)
			"heads": _heads(g, delta)
			"follow", "soar", "line": _birds(g, delta)
		var gone: bool = (g.p as Vector2).distance_to(at) > LOST
		if gone or (float(g.t) > float(g.life) and (g.p as Vector2).distance_to(at) > (180.0 if act != "follow" else 0.0)) or quiet and not g.get("film", false): over.append(g)
	for g in over: groups.erase(g)
	_draw_spray(delta)
	for k: String in _kinds.keys():
		var K: Dictionary = _kinds[k]
		(K.mm as MultiMesh).visible_instance_count = K.n
		(K.mi as Node3D).visible = K.n > 0
		K.idle = 0.0 if K.n > 0 else float(K.idle) + delta
		if float(K.idle) > 90.0:                                    # (not seen for a while: the model is let go)
			(K.mi as Node).queue_free()
			_kinds.erase(k)
	spent_us = lerpf(spent_us, Time.get_ticks_usec() - t0, 0.05)


func set_light(level: float) -> void:
	for m: ShaderMaterial in _mats: m.set_shader_parameter("light_level", level)
	for k: String in _kinds: (_kinds[k].mat as ShaderMaterial).set_shader_parameter("light_level", level)


func _us() -> Dictionary:
	return {"p": _at, "v": _fwd(ship.heading) * ship.speed, "h": ship.heading, "L": float(ship.length), "B": float(ship.stats.beam), "ours": true}


func _look_for_ships() -> void:
	_ships = [_us()]
	for f: Dictionary in Merchants.fleets:
		if f.state != "sail" or f.get("abstract", false): continue
		if (Merchants.lead_pos(f) as Vector2).distance_to(_at) > 900.0: continue
		for s: Dictionary in f.ships:
			if s.state == "sail": _ships.append({"p": s.pos, "v": _fwd(s.heading) * float(s.speed), "h": float(s.heading), "L": float(s.L), "B": float(s.B), "ours": false})
	# out of the shallows, and a look round for whoever strays
	for g: Dictionary in groups:
		if g.list == "birds": continue
		for a in [0.0, 0.8, -0.8, 1.6, -1.6, 2.6]:
			var q: Vector2 = g.p + _fwd(float(g.h) + a) * 60.0
			if World.height_at(q.x, q.y) < (-1.2 if g.act in ["heads", "drift", "leapers"] else -3.0):
				g.h = float(g.h) + a
				break


func _nearest_ship(p: Vector2, reach: float, going := 0.0) -> Dictionary:
	var best := {}
	var bd := reach
	for s: Dictionary in _ships:
		var d := (s.p as Vector2).distance_to(p)
		if d < bd and (s.v as Vector2).length() >= going:
			bd = d
			best = s
	return best


func _level(p: Vector2) -> float: return World.wave_height(p.x, p.y)


# ------------------------------------------------------------------ dolphins, and what else goes in company and leaps
func _pod(g: Dictionary, dt: float) -> void:
	var e: Dictionary = g.e
	var v := float(e.speed)
	var L: float = _kind(g.kind).L
	g.look = float(g.look) - dt
	var host: Dictionary = g.get("host", {})
	if float(g.look) <= 0.0:
		g.look = 1.0
		if e.get("joins", false) and host.is_empty() and float(g.get("tired", 0.0)) < float(g.t):
			host = _nearest_ship(g.p, 330.0, 3.5)                    # a ship under way: let's see
			if not host.is_empty():
				g.host = host
				g.play = float(g.t) + _rng.randf_range(35.0, 80.0)
				if not g.get("sung", false):
					g.sung = true
					_sound("dolphins", Vector3(g.p.x, 0.0, g.p.y), -4.0)
		elif host.is_empty() and _rng.randf() < 0.07: g.h = float(g.h) + _rng.randf_range(-0.6, 0.6)
	if not host.is_empty():
		var s := {}
		for o: Dictionary in _ships: if o.ours == host.ours and (o.p as Vector2).distance_to(host.p) < 40.0: s = o
		if s.is_empty() or float(g.t) > float(g.play) or (s.v as Vector2).length() < 2.0:
			g.erase("host")                                           # enough of that: away they go
			g.tired = float(g.t) + 100.0
			g.h = float((s if not s.is_empty() else host).h) + (1.2 if _rng.randf() < 0.5 else -1.2)
			host = {}
		else:
			g.host = s
			host = s
			g.p = s.p
			g.h = s.h
	if host.is_empty():
		var shy := _nearest_ship(g.p, 45.0 + L * 4.0)
		if not shy.is_empty() and not e.get("joins", false): g.h = lerp_angle(float(g.h), _head(g.p - shy.p), minf(1.0, dt * 0.8))
		g.p = (g.p as Vector2) + _fwd(g.h) * v * dt
	var f := _fwd(g.h)
	var r := Vector2(-f.y, f.x)
	var i := 0
	for m: Dictionary in g.m:
		m.ph = float(m.ph) + dt * (5.0 + (m.v as Vector2).length() * 0.45) * float(m.k)
		var goal: Vector2
		var base := f * v
		if host.is_empty(): goal = g.p + f * float(m.o.y) * 1.3 + r * float(m.o.x)
		else:
			# about her bow, on both sides and across it, changing places now and then
			var slot := i + int(float(g.t) / 9.0 + i * 0.37)
			var side := 1.0 if slot % 2 == 0 else -1.0
			goal = host.p + f * (float(host.L) * 0.5 + 2.0 + 3.1 * float(slot % 4) - 0.35 * float(host.L) * float(slot % 5 == 4)) + r * side * (float(host.B) * 0.35 + 1.6 + 1.5 * float((slot / 2) % 3))
			base = host.v
		var want := base + ((goal - (m.p as Vector2)) * 0.7).limit_length(maxf(v, 9.0) if not host.is_empty() else v * 0.8)
		m.v = (m.v as Vector2).lerp(want, minf(1.0, dt * 1.6))
		m.p = (m.p as Vector2) + (m.v as Vector2) * dt
		var sp := (m.v as Vector2).length()
		if sp > 0.5: m.h = lerp_angle(float(m.h), _head(m.v), minf(1.0, dt * 3.0))
		var lv := _level(m.p)
		var y := 0.0
		var pitch := 0.0
		var roll := 0.0
		if m.s == "leap":
			m.st = float(m.st) + dt
			var t := float(m.st)
			var vy := float(m.vy)
			y = vy * t - 0.5 * G * t * t
			pitch = atan2(vy - G * t, maxf(3.0, sp))
			if e.get("spin", false): roll = t * 9.0 * (1.0 if i % 2 == 0 else -1.0)
			if y < -0.25 and t > 0.3:
				m.s = ""
				m.next = _rng.randf_range(3.0, 16.0) / maxf(0.05, float(e.leap))
				m.ph = PI
				splash(Vector3(m.p.x, lv, m.p.y), clampf(L * 0.36, 0.25, 2.2), 7)
				if (m.p as Vector2).distance_to(_at) < 140.0: _sound("splash_big" if L > 4.0 else "splash_%d" % (_rng.randi() % 2), Vector3(m.p.x, lv, m.p.y), -6.0 if L < 3.0 else 2.0)
			y += lv
		else:
			# rolling along just under the surface, the back out at every breath
			var w := 1.15 if L < 3.0 else 0.6
			var a := float(g.t) * w * float(m.k) + float(m.ph0 if m.has("ph0") else m.o.x * 3.0)
			y = lv + L * (0.13 * sin(a) - 0.12) * (1.0 if L < 3.0 else 0.7)
			pitch = atan2(L * 0.13 * cos(a) * w, maxf(2.0, sp)) * 1.6
			if e.has("blow") and sin(a) > 0.97 and float(g.t) - float(m.get("blew", -9.0)) > 5.0 and _rng.randf() < 0.4:
				m.blew = g.t
				_blow(Vector3(m.p.x, y + L * 0.1, m.p.y) + Vector3(_fwd(m.h).x, 0.0, _fwd(m.h).y) * L * 0.33, float(e.blow))
				if (m.p as Vector2).distance_to(_at) < 200.0: _sound("whale_blow", Vector3(m.p.x, 0.0, m.p.y), -10.0, 1.35)
			m.next = float(m.next) - dt * (2.2 if not host.is_empty() else 1.0)
			if float(m.next) <= 0.0:
				m.next = 2.0
				if float(e.leap) > 0.0 and sp > 3.0:
					m.s = "leap"
					m.st = 0.0
					m.vy = sqrt(2.0 * G * _rng.randf_range(0.45, 0.95) * clampf(L * 0.9, 0.5, 3.2))
					splash(Vector3(m.p.x, lv, m.p.y), clampf(L * 0.22, 0.2, 1.4), 4)
		_put(g.kind, Vector3(m.p.x, y, m.p.y), m.h, pitch, roll, m.ph, 1.0, 0.12, lv, m.k)
		i += 1


# ------------------------------------------------------------------ whales
func _whales(g: Dictionary, dt: float) -> void:
	var e: Dictionary = g.e
	var L: float = _kind(g.kind).L
	if _rng.randf() < dt * 0.05: g.h = float(g.h) + _rng.randf_range(-0.5, 0.5)
	g.p = (g.p as Vector2) + _fwd(g.h) * 2.6 * dt
	for m: Dictionary in g.m:
		m.st = float(m.st) + dt
		m.ph = float(m.ph) + dt * 1.1
		var st := float(m.st)
		var near := _nearest_ship(m.p, L * 1.4 + 16.0)
		var goal: Vector2 = g.p + (m.o as Vector2)
		if not near.is_empty(): goal = (m.p as Vector2) + ((m.p as Vector2) - (near.p as Vector2)).normalized() * 40.0
		var want := (_fwd(g.h) * 2.6 + (goal - (m.p as Vector2)) * 0.1).limit_length(6.0)
		m.v = (m.v as Vector2).lerp(want, minf(1.0, dt * 0.4))
		m.h = lerp_angle(float(m.h), _head(m.v), minf(1.0, dt * 0.5))
		m.p = (m.p as Vector2) + _fwd(m.h) * (m.v as Vector2).length() * dt * (0.4 if m.s in ["down", "breach"] else 1.0)
		var lv := _level(m.p)
		var y := -L
		var pitch := 0.0
		var roll := 0.0
		var swim := 0.6
		match String(m.s):
			"under":
				if st > float(m.wait):
					m.st = 0.0
					if _rng.randf() < float(e.breach) and near.is_empty():
						m.s = "breach"
						m.roll = 1.0 if _rng.randf() < 0.5 else -1.0
						splash(Vector3(m.p.x, lv, m.p.y), L * 0.12, 10)
					else:
						m.s = "up"
						m.n = _rng.randi_range(3, 6)
						m.blown = 0
			"up":
				# a breath every eleven seconds: up, blow, and the long back rolling through
				var a := st / 11.0 * TAU
				var rise := smoothstep(0.0, 3.0, st)
				y = lerpf(-0.35 * L, lv + L * (0.030 * -cos(a) - 0.032), rise)
				pitch = 0.10 * sin(a) + (1.0 - rise) * 0.3
				if int((st + 6.5) / 11.0) > int(m.blown):
					m.blown = int(m.blown) + 1
					var hd := _fwd(m.h) * L * 0.36
					_blow(Vector3(m.p.x + hd.x, lv + L * 0.05, m.p.y + hd.y), float(e.blow), 0.7 if g.kind == "sperm_whale" else 0.0, m.h)
					if (m.p as Vector2).distance_to(_at) < 420.0: _sound("whale_blow" if _rng.randf() < 0.5 else "whale_blow_1", Vector3(m.p.x, 1.0, m.p.y), 2.0, clampf(14.0 / L, 0.75, 1.2))
				if int(m.blown) >= int(m.n) and sin(a) < -0.9 or (not near.is_empty() and st > 4.0):
					m.s = "down"
					m.st = 0.0
					m.fluke = e.get("fluke", false)
			"down":
				# she arches, and the flukes come up last of all
				var t := st / 6.0
				pitch = -smoothstep(0.0, 0.55, t) * (1.05 if m.fluke else 0.35)
				y = lv - L * (0.02 + 0.11 * smoothstep(0.0, 0.5, t) + (0.62 if m.fluke else 0.4) * smoothstep(0.58, 1.0, t))
				swim = 0.4
				if m.fluke and t > 0.62 and not m.get("showed", false):
					m.showed = true
					var tl := _fwd(m.h) * -L * 0.25
					splash(Vector3(m.p.x + tl.x, lv, m.p.y + tl.y), L * 0.07, 5)
				if t >= 1.0:
					m.s = "under"
					m.st = 0.0
					m.showed = false
					m.wait = _rng.randf_range(16.0, 42.0)
			"breach":
				var t := st / 3.4
				y = lv + L * (-0.62 + 1.02 * sin(clampf(t, 0.0, 1.0) * PI) ** 0.8)
				pitch = lerpf(1.15, 0.1, smoothstep(0.35, 0.95, t))
				roll = float(m.roll) * smoothstep(0.2, 0.9, t) * 1.7
				swim = 0.2
				if t > 0.72 and not m.get("fell", false):
					m.fell = true
					for j in 4: splash(Vector3(m.p.x, lv, m.p.y) + Vector3(_fwd(m.h).x, 0.0, _fwd(m.h).y) * L * (j - 1.0) * 0.2, L * 0.17, 9)
					if (m.p as Vector2).distance_to(_at) < 520.0: _sound("splash_big", Vector3(m.p.x, 0.0, m.p.y), 9.0, 0.8)
				if t >= 1.0:
					m.s = "under"
					m.st = 0.0
					m.fell = false
					m.wait = _rng.randf_range(4.0, 20.0)
		if m.s != "under": _put(g.kind, Vector3(m.p.x, y, m.p.y), m.h, pitch, roll, m.ph, swim, 0.12, lv)


# ------------------------------------------------------------------ sharks, and whatever drifts along by itself
func _sharks(g: Dictionary, dt: float) -> void:
	var L: float = _kind(g.kind).L
	var slow: bool = g.e.get("slow", false)
	g.look = float(g.look) - dt
	if float(g.look) <= 0.0:
		g.look = 2.0
		var k := Loot.nearest(g.p, 420.0)                            # (what a sunk ship leaves draws them)
		if k >= 0 and not slow: g.at = Loot.items[k].pos
		elif g.has("at") and k < 0: g.erase("at")
	if g.has("at"): g.p = (g.p as Vector2).move_toward(g.at, 6.0 * dt)
	else: g.p = (g.p as Vector2) + _fwd(g.h) * (1.2 if slow else 2.2) * dt
	var i := 0
	for m: Dictionary in g.m:
		var v := 1.8 if slow else 3.6
		m.ph = float(m.ph) + dt * (2.0 if slow else 3.4)
		var a := float(g.t) * v / (9.0 + 5.0 * i) * (1.0 if i % 2 == 0 else -1.0) + float(i) * 2.0
		var goal: Vector2 = g.p + Vector2(cos(a), sin(a)) * (9.0 + 5.0 * i)
		var near := _nearest_ship(m.p, 14.0 + L)
		if not near.is_empty(): goal = (m.p as Vector2) + ((m.p as Vector2) - (near.p as Vector2)).normalized() * 30.0
		m.h = lerp_angle(float(m.h), _head(goal - (m.p as Vector2)), minf(1.0, dt * 0.9))
		m.p = (m.p as Vector2) + _fwd(m.h) * v * minf(1.6, 0.6 + goal.distance_to(m.p) * 0.06) * dt
		var lv := _level(m.p)
		# the fin out, and now and then not
		var y := lv - L * (0.125 + 0.12 * smoothstep(0.55, 0.9, sin(float(g.t) * 0.13 + i * 2.0)))
		_put(g.kind, Vector3(m.p.x, y, m.p.y), m.h, 0.0, 0.0, m.ph, 1.0, 0.0, lv, m.k)
		i += 1


func _drift(g: Dictionary, dt: float) -> void:
	var e: Dictionary = g.e
	var L: float = _kind(g.kind).L
	if _rng.randf() < dt * 0.08: g.h = float(g.h) + _rng.randf_range(-0.8, 0.8)
	g.p = (g.p as Vector2) + _fwd(g.h) * float(e.speed) * dt
	for m: Dictionary in g.m:
		var goal: Vector2 = g.p + (m.o as Vector2) * 1.6
		var near := _nearest_ship(m.p, float(e.get("shy", 12.0 + L)))
		m.down = move_toward(float(m.get("down", 0.0)), 1.0 if not near.is_empty() else 0.0, dt * (0.6 if not near.is_empty() else 0.12))
		if not near.is_empty(): goal = (m.p as Vector2) + ((m.p as Vector2) - (near.p as Vector2)).normalized() * 25.0
		m.h = lerp_angle(float(m.h), _head(goal - (m.p as Vector2)), minf(1.0, dt * 0.5))
		m.p = (m.p as Vector2) + _fwd(m.h) * float(e.speed) * clampf(goal.distance_to(m.p) * 0.2, 0.5, 1.6 + float(m.down)) * dt
		m.ph = float(m.ph) + dt * (1.6 if g.kind != "sunfish" else 0.9)
		var lv := _level(m.p)
		var y: float = lv - float(e.deep) - 0.12 * L * (0.5 + 0.5 * sin(float(g.t) * 0.35 * float(m.k) + float(m.o.x))) * (0.0 if e.get("side", false) else 1.0) - 3.5 * float(m.down)
		var pitch := -0.35 * float(m.down)
		var roll := 0.0
		if e.get("side", false): roll = 1.25 + 0.12 * sin(float(m.ph))
		if m.s == "leap":
			m.st = float(m.st) + dt
			var t := float(m.st)
			var vy := float(m.vy)
			y = lv + vy * t - 0.5 * G * t * t
			pitch = atan2(vy - G * t, 5.0)
			if y < lv - 0.3 and t > 0.3:
				m.s = ""
				splash(Vector3(m.p.x, lv, m.p.y), 1.5, 12)
				_sound("splash_big", Vector3(m.p.x, 0.0, m.p.y), 0.0, 1.3)
		elif e.has("leap") and _rng.randf() < dt * 0.05 * float(e.leap) and float(m.down) <= 0.0:
			m.s = "leap"
			m.st = 0.0
			m.vy = 6.2
			splash(Vector3(m.p.x, lv, m.p.y), 1.0, 6)
		_put(g.kind, Vector3(m.p.x, y, m.p.y), m.h, pitch, roll, m.ph, 0.5, 0.42 if g.kind in ["manta", "turtle"] else 0.1, lv, m.k)


# ------------------------------------------------------------------ a shoal, and the birds that fish it
func _shoal(g: Dictionary, dt: float) -> void:
	g.p = (g.p as Vector2) + _fwd(g.h) * 0.8 * dt
	var near := _nearest_ship(g.p, 26.0)
	if not near.is_empty(): g.p = (g.p as Vector2) + ((g.p as Vector2) - (near.p as Vector2)).normalized() * 4.0 * dt
	g.wide = move_toward(float(g.get("wide", 1.0)), 1.7 if not near.is_empty() else 1.0, dt * 0.5)
	var lv := _level(g.p)
	var i := 0
	for m: Dictionary in g.m:
		m.ph = float(m.ph) + dt * 9.0
		var q: Vector2 = g.p + (m.o as Vector2) * 0.5
		m.h = float(m.h) - dt * (0.34 + 0.06 * i)                       # (they swim the way it turns: tools/wildlife)
		_put(g.kind, Vector3(q.x, lv - 0.30 - 0.35 * i, q.y), m.h, 0.0, 0.0, m.ph, 1.0, 0.0, lv, float(g.wide) * float(m.k))
		i += 1
	if _rng.randf() < dt * 1.6:                                         # one breaks the surface
		var a := _rng.randf() * TAU
		var p := Vector3(g.p.x + cos(a) * 4.0, lv, g.p.y + sin(a) * 4.0)
		splash(p, 0.22, 2)
		if (g.p as Vector2).distance_to(_at) < 60.0 and _rng.randf() < 0.25: _sound("fish_leap", p, -8.0)
	for b: Dictionary in g.divers: _diver(g, b, dt, lv)


func _diver(g: Dictionary, b: Dictionary, dt: float, lv: float) -> void:
	var p: Vector3 = b.p
	var was := p
	b.st = float(b.st) + dt
	b.ph = float(b.ph) + dt * 7.0
	var flap := 0.5
	var fold := 0.0
	var pitch := 0.0
	match String(b.s):
		"round":
			b.a = float(b.a) + dt * 8.5 / float(b.r)
			var goal := Vector3(g.p.x + cos(b.a) * float(b.r), float(b.alt) + sin(float(g.t) * 0.7 + float(b.r)) * 1.5, g.p.y + sin(b.a) * float(b.r))
			p = p.move_toward(goal, 13.0 * dt)
			flap = 0.45 if sin(float(g.t) * 0.9 + float(b.r)) > -0.2 else 0.05
			b.next = float(b.next) - dt
			if float(b.next) <= 0.0:
				b.s = "dive"
				b.st = 0.0
				b.from = p
				b.to = Vector3(g.p.x + _rng.randf_range(-4.0, 4.0), lv - 0.6, g.p.y + _rng.randf_range(-4.0, 4.0))
		"dive":
			var T := sqrt(2.0 * float(b.alt) / G) * 0.95
			var t := clampf(float(b.st) / T, 0.0, 1.0)
			p = (b.from as Vector3).lerp(b.to, t)
			p.y = lerpf(b.from.y, b.to.y, t * t)
			fold = smoothstep(0.1, 0.7, t)
			flap = 0.0
			pitch = -1.25 * smoothstep(0.0, 0.4, t)
			if t >= 1.0:
				b.s = "under"
				b.st = 0.0
				splash(Vector3(p.x, lv, p.z), 0.6 if g.diver != "tern" else 0.35, 7)
				if (g.p as Vector2).distance_to(_at) < 170.0: _sound("splash_%d" % (_rng.randi() % 2), p, -5.0)
		"under":
			if float(b.st) > 1.3:
				b.s = "round"
				b.next = _rng.randf_range(4.0, 11.0)
				b.p = p + Vector3(0.0, 0.7, 0.0)
				if _rng.randf() < 0.3 and (g.p as Vector2).distance_to(_at) < 200.0: _sound(["gannet_0", "gannet_1"][_rng.randi() % 2] if g.diver != "tern" else "tern_%d" % (_rng.randi() % 4), p, -5.0)
			return
	b.p = p
	var d := p - was
	if String(b.s) != "dive" and Vector2(d.x, d.z).length() > 0.001: b.h = lerp_angle(float(b.get("h", 0.0)), _head(Vector2(d.x, d.z)), minf(1.0, dt * 6.0))
	_put(g.diver, p, b.get("h", 0.0), pitch if pitch != 0.0 else clampf(d.y / maxf(dt, 0.001) * 0.06, -0.5, 0.5), 0.0 if pitch != 0.0 else -0.35, b.ph, fold, flap, -1000.0, 1.15)


# ------------------------------------------------------------------ flying fish: out of the water before a ship's bow, and away
func _flyers(g: Dictionary, dt: float) -> void:
	var s := _nearest_ship(g.p, 260.0, 3.0)
	g.look = float(g.look) - dt
	if s.is_empty(): g.p = (g.p as Vector2) + _fwd(g.h) * 3.0 * dt
	else:
		g.p = (g.p as Vector2).move_toward((s.p as Vector2) + _fwd(s.h) * 30.0, ((s.v as Vector2).length() + 5.0) * dt)
		if float(g.look) <= 0.0 and (g.p as Vector2).distance_to(s.p) < 60.0:
			g.look = _rng.randf_range(6.0, 15.0)
			var side := 1.0 if _rng.randf() < 0.5 else -1.0
			var f := _fwd(s.h)
			var r := Vector2(-f.y, f.x) * side
			for m: Dictionary in g.m:
				if m.s != "": continue
				m.s = "wait"
				m.st = -_rng.randf_range(0.0, 1.3)
				m.p = (s.p as Vector2) + f * (float(s.L) * 0.5 + _rng.randf_range(2.0, 22.0)) + r * (float(s.B) * 0.5 + _rng.randf_range(1.5, 9.0))
				m.v = (f * _rng.randf_range(0.5, 1.1) + r * _rng.randf_range(0.6, 1.2)).normalized() * _rng.randf_range(13.0, 17.0) + (s.v as Vector2) * 0.25
				m.T = _rng.randf_range(1.8, 4.6)
				m.vy = _rng.randf_range(0.7, 1.7)
	for m: Dictionary in g.m:
		if m.s == "": continue
		m.st = float(m.st) + dt
		if float(m.st) < 0.0: continue
		var lv := _level(m.p)
		if m.s == "wait":
			m.s = "fly"
			splash(Vector3(m.p.x, lv, m.p.y), 0.22, 2)
		m.p = (m.p as Vector2) + (m.v as Vector2) * dt
		m.ph = float(m.ph) + dt * 40.0
		var t := float(m.st) / float(m.T)
		var y := lv + float(m.vy) * sin(minf(1.0, t) * PI) ** 0.7
		_put(g.kind, Vector3(m.p.x, y, m.p.y), _head(m.v), 0.25 * (0.5 - t), 0.0, m.ph, 0.5 if t < 0.2 else 0.0, 0.12, lv - 5.0, 1.35)
		if t >= 1.0:
			m.s = ""
			splash(Vector3(m.p.x, lv, m.p.y), 0.25, 3)


# ------------------------------------------------------------------ heads in the water: seals, otters, auks
func _heads(g: Dictionary, dt: float) -> void:
	var e: Dictionary = g.e
	var L: float = _kind(g.kind).L
	g.p = (g.p as Vector2) + _fwd(g.h) * 0.35 * dt
	g.say = float(g.say) - dt
	if float(g.say) <= 0.0:
		g.say = _rng.randf_range(9.0, 24.0)
		if (g.p as Vector2).distance_to(_at) < 230.0: _call(g, Vector3(g.p.x, 0.5, g.p.y), -3.0)
	for m: Dictionary in g.m:
		var near := _nearest_ship(m.p, 34.0 if not e.has("flies") else 45.0)
		m.st = float(m.st) + dt
		if m.s == "" and not near.is_empty():
			if e.has("flies"):                                             # up and off, all of them
				_put_up(g, near)
				return
			m.s = "gone"
			m.st = 0.0
			m.wait = _rng.randf_range(12.0, 24.0)
			splash(Vector3(m.p.x, _level(m.p), m.p.y), 0.3, 2)
		if m.s == "gone" and float(m.st) > float(m.wait):
			m.s = ""
			m.st = 0.0
			var a := _rng.randf() * TAU
			var q: Vector2 = g.p + Vector2(cos(a), sin(a)) * _rng.randf_range(2.0, 16.0)
			if World.height_at(q.x, q.y) < -1.2: m.p = q
		var dive := smoothstep(0.0, 1.5, float(m.st)) if m.s == "gone" else 1.0 - smoothstep(0.0, 2.0, float(m.st))
		if m.s == "gone" and dive >= 1.0: continue
		m.p = (m.p as Vector2) + _fwd(g.h) * 0.35 * dt
		m.ph = float(m.ph) + dt * 1.8
		var lv := _level(m.p)
		var bob := 0.03 * L * sin(float(m.ph))
		if e.get("sit", false):
			m.h = float(m.h) + dt * 0.25 * sin(float(g.t) * 0.3 + float(m.o.x))
			_put(g.kind, Vector3(m.p.x, lv + 0.07 * L + bob - dive * 1.2 * L, m.p.y), m.h, 0.12 - dive * 0.7, 0.05 * sin(float(m.ph) * 1.3), m.ph, 0.0, 0.0, -1000.0 if dive < 0.02 else lv, 1.2)
		elif e.get("back", false): _put(g.kind, Vector3(m.p.x, lv - 0.02 + bob - dive, m.p.y), float(m.o.x), 0.06, 0.0, m.ph, 0.15, 0.0, lv, m.k)
		else:                                                              # upright, looking at whoever is passing
			m.h = lerp_angle(float(m.h), _head(_at - (m.p as Vector2)), minf(1.0, dt * 0.7))
			_put(g.kind, Vector3(m.p.x, lv - 0.33 * L + bob - dive * 0.4 * L, m.p.y), m.h, 1.12, 0.0, m.ph, 0.25, 0.2, lv, m.k)


## Gulls at rest, disturbed: they are gulls flying now.
func _put_up(g: Dictionary, near: Dictionary) -> void:
	g.kind = g.e.flies
	g.act = "line"
	g.h = _head((g.p as Vector2) - (near.p as Vector2))
	g.e = D.birds.gulls
	for m: Dictionary in g.m:
		m.y = 0.3
		m.vy = 0.0
		m.roll = 0.0
		m.v = Vector2.ZERO
		splash(Vector3(m.p.x, 0.0, m.p.y), 0.25, 2)
	g.alt = _rng.randf_range(9.0, 16.0)
	_call(g, Vector3(g.p.x, 3.0, g.p.y), 0.0)


# ------------------------------------------------------------------ birds
func _birds(g: Dictionary, dt: float) -> void:
	var e: Dictionary = g.e
	var act := String(g.act)
	var f := _fwd(g.h)
	var r := Vector2(-f.y, f.x)
	if act == "line":
		g.p = (g.p as Vector2) + f * 11.5 * dt
		if not g.has("alt"): g.alt = _rng.randf_range(float(e.alt[0]), float(e.alt[1])) if e.has("alt") else 10.0
	else: g.p = _at
	g.say = float(g.say) - dt
	if float(g.say) <= 0.0:
		g.say = _rng.randf_range(6.0, 20.0)
		var m: Dictionary = g.m[_rng.randi() % g.m.size()]
		if (m.p as Vector2).distance_to(_at) < 220.0: _call(g, Vector3(m.p.x, m.y, m.p.y))
	var mast: float = clampf(float(ship.length) * 0.75, 9.0, 34.0)
	var i := 0
	for m: Dictionary in g.m:
		var goal: Vector2
		var gy: float
		var v := 11.0
		var beat := 6.5
		var steer := 1.3
		match act:
			"follow":
				# about her masts and over her wake, each to a place of its own for a few seconds
				m.next = float(m.next) - dt
				if float(m.next) <= 0.0 or not m.has("w"):
					m.next = _rng.randf_range(2.5, 6.5)
					m.w = Vector3(_rng.randf_range(-15.0, 15.0), _rng.randf_range(0.35, 1.2) * mast, _rng.randf_range(-9.0, 24.0))
				var F := _fwd(ship.heading)
				goal = _at - F * float(m.w.z) + Vector2(-F.y, F.x) * float(m.w.x) + _fwd(ship.heading) * ship.speed * 1.2
				gy = m.w.y
				v = clampf(goal.distance_to(m.p) * 0.6, 6.5, 17.0) + maxf(0.0, ship.speed * 0.35)
			"soar":
				var R: float = (28.0 if e.get("close", false) else 75.0) + 14.0 * i
				var w := 12.0 / R * (1.0 if i % 2 == 0 else -1.0)
				var a := float(g.t) * w + float(i) * 1.9 + float(m.k) * 9.0
				goal = _at + Vector2(cos(a) * R, sin(a * 1.31) * R * 0.8) + _fwd(ship.heading) * ship.speed * 1.5
				gy = 1.4 + 1.6 * (1.0 + sin(a * 3.0)) if e.get("low", false) else (26.0 + 8.0 * sin(a) + 3.0 * i if e.get("high", false) else 7.0 + 5.5 * sin(a * 2.6))
				v = clampf(goal.distance_to(m.p) * 0.5, 9.0, 18.0) + maxf(0.0, ship.speed * 0.3)
				steer = 0.9 if not e.get("low", false) else 1.6
				beat = 9.0 if g.kind == "petrel" else 4.0
			"line":
				var row := (i + 1) / 2
				goal = g.p - f * 2.6 * row + r * 2.1 * row * (1.0 if i % 2 == 0 else -1.0) + f * 6.0
				gy = float(g.alt) + 0.5 * sin(float(g.t) * 0.7 - row)
				v = clampf(9.0 + goal.distance_to(m.p) * 0.35, 6.0, 17.0)
				beat = {"pelican": 3.2, "puffin": 17.0, "cormorant": 8.0}.get(g.kind, 5.5)
		var want := (goal - (m.p as Vector2)).limit_length(1.0) * v
		m.v = (m.v as Vector2).lerp(want, minf(1.0, dt * steer))
		m.p = (m.p as Vector2) + (m.v as Vector2) * dt
		var climb := clampf((gy - float(m.y)) * 0.8, -4.0, 2.6)
		m.vy = lerpf(float(m.vy), climb, minf(1.0, dt * 2.0))
		m.y = maxf(0.45, float(m.y) + float(m.vy) * dt)
		var h := _head(m.v)
		var turn := wrapf(h - float(m.h), -PI, PI)
		m.h = float(m.h) + turn * minf(1.0, dt * 5.0)
		m.roll = lerpf(float(m.roll), clampf(turn * 2.2 + wrapf(_head(want) - h, -PI, PI) * 0.5, -0.9, 0.9), minf(1.0, dt * 2.5))
		# beating when he climbs, or when it is his turn to; else he glides
		var work := 1.0 if climb > 0.6 or act == "line" and (g.kind in ["puffin", "cormorant"] or sin(float(g.t) * 0.8 - i * 0.35) > -0.1) else (0.0 if act == "soar" else smoothstep(0.2, 0.7, sin(float(g.t) * 0.6 + float(m.k) * 40.0)))
		if g.kind == "petrel": work = 1.0
		m.work = lerpf(float(m.get("work", 1.0)), work, minf(1.0, dt * 3.0))
		m.ph = float(m.ph) + dt * beat * (0.85 + 0.15 * float(m.k))
		_put(g.kind, Vector3(m.p.x, m.y, m.p.y), m.h, clampf(float(m.vy) * 0.07, -0.5, 0.4), m.roll, m.ph, 0.0, 0.05 + 0.55 * float(m.work), -1000.0, 1.15 * float(m.k))
		i += 1


# ------------------------------------------------------------------ spray and foam
func _draw_spray(dt: float) -> void:
	var k := 0
	for i in range(_puffs.size() - 1, -1, -1):
		var q: Array = _puffs[i]
		q[2] = float(q[2]) + dt
		if q[2] >= q[3]:
			_puffs.remove_at(i)
			continue
		var fall: float = q[6] if q.size() > 6 else 1.0                       # (breath hangs in the air)
		q[1] = (q[1] as Vector3) * (1.0 - minf(1.0, dt * (1.4 if fall < 1.0 else 0.4))) - Vector3(0.0, G * fall * dt * (0.25 if fall < 1.0 else 1.0), 0.0)
		q[0] = (q[0] as Vector3) + (q[1] as Vector3) * dt
		var a: float = q[2] / q[3]
		_spray.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * float(q[4]) * (0.6 + 1.3 * a)), (q[0] as Vector3) - _origin))
		_spray.set_instance_custom_data(k, Color(float(q[5]) * (1.0 - a) * minf(1.0, a * 8.0), 0.0, 0.0, 0.0))
		k += 1
	_spray.visible_instance_count = k
	k = 0
	for i in range(_rings.size() - 1, -1, -1):
		var q: Array = _rings[i]
		q[1] = float(q[1]) + dt
		if q[1] >= q[2]:
			_rings.remove_at(i)
			continue
		var a: float = q[1] / q[2]
		var p: Vector3 = q[0]
		_foam.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * float(q[3]) * (0.35 + 0.9 * sqrt(a))), Vector3(p.x, _level(Vector2(p.x, p.z)) + 0.12, p.z) - _origin))
		_foam.set_instance_custom_data(k, Color(0.8 * (1.0 - a), smoothstep(0.1, 0.5, a), 0.0, 0.0))
		k += 1
	_foam.visible_instance_count = k
