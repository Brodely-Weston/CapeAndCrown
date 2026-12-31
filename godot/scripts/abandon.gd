class_name Abandon
extends Node3D
## Stage 2.68: "Every man for himself!" The people of a ship that is going down run to her side, jump, and swim clear of her; her captain goes last. begin() takes over whoever is aboard and to be
## seen (the whole people of scripts/crew.gd and the plain ones scripts/muster.gd draws in a fight) and moves them from then on: along the deck (DeckSpace.way), over the rail in a leap, and through
## the water, where they swim off, turn and tread water. They are gone when nobody is looking, or a long way off.

const RUN := 3.1                   # m/s
const SWIM := 0.95
const MOST := 26
const LONG := 95.0                 # seconds after which they may go when out of sight ..
const LONGEST := 200.0             # .. and when they are gone in any case

const KINDS := 6

static var _drops: SphereMesh
static var _figures := {}          # region -> [{mesh, hip}]

var crew: Node3D
var deck: Node3D                   # her model: those still aboard go with her
var sea: Node3D                    # what they belong to once she is gone
var people: Array = []             # {m (whole) or lot.., at (Vector2 on deck), path, side, wait, state: "wait" "run" "leap" "swim", ...}
var t := 0.0
var keeps := false                 # the captain's own ship: put away by finish() only
var _size := Vector2(5, 18)


## Null if there is nobody to be seen aboard. sea: a node that outlasts the ship.
static func begin(p_crew: Node3D, p_sea: Node3D, beam: float, length: float) -> Abandon:
	if p_crew == null or not is_instance_valid(p_crew) or float(p_crew.manning) <= 0.0 or p_crew.space == null: return null
	var a := Abandon.new()
	a.crew = p_crew
	a.deck = p_crew.get_parent() as Node3D
	a.sea = p_sea
	a._size = Vector2(beam, length)
	p_sea.add_child(a)
	a._take()
	if a.people.is_empty():
		a.queue_free()
		return null
	return a


func _take() -> void:
	crew.set_process(false)
	if crew.aloft: crew.aloft.set_process(false)
	var all_: Array = [[crew.captain, true]]
	for m: Dictionary in crew.sailors + crew.rowers: all_.append([m, false])
	if not crew.mate.is_empty(): all_.append([crew.mate, false])
	for e: Array in all_:
		var m: Dictionary = e[0]
		if m.is_empty() or not is_instance_valid(m.get("node")) or not (m.node as Node3D).visible or m.get("ghost", false): continue
		if m.get("weapon") != null and is_instance_valid(m.weapon): (m.weapon as Node3D).visible = false
		if m.has("fight"): BattleStations.drop(m)
		if m.has("kit"): (m.kit.root as Node3D).visible = false
		TownPoses.put_away(m)
		var p := (m.node as Node3D).position
		_add({"m": m, "at": Vector2(p.x, p.z), "last": e[1], "phase": float(m.get("wphase", 0.0))})
	if not crew.parrot.is_empty() and is_instance_valid(crew.parrot.get("node")): (crew.parrot.node as Node3D).visible = false          # (he has flown)
	if crew.muster:
		crew.muster.set_process(false)
		for o: Dictionary in crew.muster.men:
			if o.out: _add({"o": o, "at": o.p, "last": false, "phase": float(o.u)})


## Those who were below come up by the companionways, and over the side after the rest: plain figures, all of a kind drawn together (shaders/crowd_many.gdshader), with nothing in their hands. (Made
## up one kind a frame, the first time people of that part of the world are wanted.)
func _from_below() -> void:
	var region: String = crew.opts.get("region", "iberia")
	if not _figures.has(region): _figures[region] = []
	var F: Array = _figures[region]
	if F.size() < KINDS:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(region) + F.size() * 77
		var m := CharacterRig.spawn(Clothing.look(region, "man", ["sailor", "novice", "sailor", "gunner", "sailor", "novice"][F.size() % 6], rng))
		CharacterRig.pose(m, Vector3(0.5, 0, -0.35), Vector3(0.5, 0, 0.35), 0.0, 0.0, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0, 0.0, 0.5, 0.5)
		F.append(Muster._figure(m))
		(m.node as Node).free()
		return
	_below = false
	for f: Dictionary in F:
		var lot := MultiMesh.new()
		lot.transform_format = MultiMesh.TRANSFORM_3D
		lot.use_custom_data = true
		lot.use_colors = true
		lot.mesh = f.mesh
		lot.instance_count = MOST
		for i in MOST: lot.set_instance_color(i, Color.WHITE)
		lot.visible_instance_count = 0
		var n := MultiMeshInstance3D.new()
		n.multimesh = lot
		n.top_level = true
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		n.global_transform = Transform3D(Basis(), crew.global_position)
		n.custom_aabb = AABB(Vector3(-90, -20, -90), Vector3(180, 50, 180))
		_lots.append(n)
	for p: Dictionary in people: if p.has("o"): p.o.kind = int(p.o.kind) % KINDS
	if crew.muster: crew.muster.visible = false
	var doors := _doors()
	var n := clampi(int((int(crew.hands) - people.size()) * 0.3), 0, MOST - people.size())
	for i in n: _add({"o": {"kind": randi() % KINDS, "size": randf_range(0.94, 1.05), "turn": randf() * TAU}, "at": doors[randi() % doors.size()], "last": false, "phase": randf() * 9.0, "below": true, "late": 1.0 + i * 0.55})


func _doors() -> Array:
	var sp: DeckSpace = crew.space
	var L := (sp.nz - 1) * sp.cell
	var out: Array = []
	for f: float in [0.3, 0.52, 0.72]:
		var p := sp.nearest(Vector2(0.0, sp.z0 + L * f), 2, L)
		if sp.at(p) > 0: out.append(p)
	return out if not out.is_empty() else [Vector2.ZERO]


func _add(p: Dictionary) -> void:
	p.state = "wait"
	p.path = []
	p.off = randf() * 9.0
	p.wait = (9.0 + randf() * 2.0) if p.last else 0.4 + randf() * 6.5
	if p.has("late"): p.wait = p.late
	p.pace = randf_range(0.85, 1.12)
	p.pos = Vector3.ZERO
	p.turn = 0.0
	people.append(p)


## The nearest place at her side to go over from: [on deck, which side].
func _way_out(p: Dictionary) -> void:
	var sp: DeckSpace = crew.space
	var best := INF
	var to := Vector2.ZERO
	var side := 1.0
	for k in range(-6, 7):
		var z: float = p.at.y + k * 0.8
		for e: float in [-1.0, 1.0]:
			var x := NAN
			var u := 0.0
			while u < _size.x * 0.5 + 0.6:
				if sp.at(Vector2(e * u, z)) == 2: x = e * u
				u += 0.2
			if is_nan(x): continue
			var d := Vector2(x, z).distance_to(p.at) + randf() * 1.6 + (0.0 if signf(p.at.x) == e or absf(p.at.x) < 0.4 else 1.5)
			if d < best:
				best = d
				to = Vector2(x, z)
				side = e
	p.side = side
	p.path = sp.way(p.at, to) if best < INF else []
	if (p.path as Array).is_empty(): p.path = [p.at]


func _show(p: Dictionary, x: Transform3D, swing: float) -> void:
	if p.has("m"):
		var n: Node3D = p.m.node
		n.global_transform = x * Transform3D(Basis.from_scale(Vector3.ONE * float(p.m.scale)), Vector3.ZERO)
		return
	p.x = x
	p.swing = swing


func _process(delta: float) -> void:
	if not is_instance_valid(crew):
		queue_free()
		return
	t += delta
	if _below and is_same(crew.get_parent(), deck): _from_below()
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else Vector3.ZERO
	var aboard := is_instance_valid(deck) and deck.is_inside_tree() and is_same(crew.get_parent(), deck)
	for i in range(people.size() - 1, -1, -1):
		var p: Dictionary = people[i]
		if p.has("m") and not is_instance_valid(p.m.node):
			people.remove_at(i)
			continue
		if not aboard and p.state in ["wait", "run"]:                   # (she has gone from under him)
			p.pos = _here(p) if p.has("was") else crew.global_position
			_splash(p.pos)
			_swim(p, Vector3(cos(p.off), 0, sin(p.off)))
		match String(p.state):
			"wait": _wait(p, delta)
			"run": _run(p, delta)
			"leap": _leap(p, delta)
			"swim": _paddle(p, delta)
		if p.has("m") and eye.distance_squared_to(p.m.node.global_position) < 2500.0:
			CharacterRig.cloth_update(p.m)
			CharacterRig.face_update(p.m, delta, t + float(p.off), "stern", fmod(t + float(p.off), 3.0) < 1.0)
		if p.state == "swim" and (t > LONGEST or t > LONG and (cam == null or not cam.is_position_in_frustum(p.pos) or eye.distance_to(p.pos) > 160.0)):
			if p.has("m"): (p.m.node as Node3D).visible = false
			people.remove_at(i)
	_plain()
	if people.is_empty() and not keeps:
		crew.queue_free()
		queue_free()


func _here(p: Dictionary) -> Vector3: return p.was


## On her deck, where he is, turned `turn` in her own space.
func _stand(p: Dictionary, swing: float) -> void:
	var y: float = crew.space.height(p.at, crew.deck_height(p.at.y))
	var x := deck.global_transform.orthonormalized() * Transform3D(Basis(Vector3.UP, p.turn), Vector3(p.at.x, y, p.at.y))
	p.was = x.origin
	_show(p, x, swing)


func _wait(p: Dictionary, delta: float) -> void:
	p.wait = float(p.wait) - delta
	if p.get("below", false) and float(p.wait) > 0.0: return
	if p.has("m"):
		var s := sin(t * 7.0 + float(p.off))
		if p.last: CharacterRig.stand_pose(p.m, t, Vector3(2.2 + s * 0.35, 0, -0.35), Vector3(0.3, 0, 0.3), 0.3, 0.4, Vector3(0, sin(t * 1.3) * 0.4, 0))          # (waving them to the side)
		else: CharacterRig.stand_pose(p.m, t, Vector3(0.7 + s * 0.2, 0, -0.5), Vector3(0.7 - s * 0.2, 0, 0.5), 0.9, 0.9, Vector3(0, sin(t * 2.1 + float(p.off)) * 0.5, 0), Vector3(0, sin(t * 3.0 + float(p.off)) * 0.6, 0))
	if not p.has("began"):
		p.began = true
		p.turn = (p.m.node as Node3D).rotation.y if p.has("m") else float(p.o.get("turn", 0.0))
	_stand(p, 0.0)
	if float(p.wait) <= 0.0:
		_way_out(p)
		p.state = "run"


func _run(p: Dictionary, delta: float) -> void:
	var left := RUN * float(p.pace) * delta
	while left > 0.0 and not (p.path as Array).is_empty():
		var to: Vector2 = p.path[0]
		var d := (p.at as Vector2).distance_to(to)
		if d > 0.01: p.turn = lerp_angle(float(p.turn), atan2(-(to.x - p.at.x), -(to.y - p.at.y)), minf(1.0, delta * 9.0))
		var go := minf(d, left)
		p.at = (p.at as Vector2).move_toward(to, go)
		left -= go
		if p.has("m"): p.phase = float(p.phase) + CharacterRig.steps(p.m, go, RUN)
		else: p.phase = float(p.phase) + go
		if d <= go + 0.0001: p.path.pop_front()
	if p.has("m"): CharacterRig.walk_pose(p.m, p.phase, 1.0, t + float(p.off), true)
	_stand(p, 1.0)
	if not (p.path as Array).is_empty(): return
	# over the side: from where he stands to the water well clear of her
	p.state = "leap"
	p.u = 0.0
	p.from = p.was
	var out := (deck.global_transform.basis * Vector3(p.side, 0, 0)).normalized()
	out.y = 0.0
	var far := maxf(0.0, _size.x * 0.5 - absf(p.at.x)) + randf_range(1.0, 2.0)
	p.to = (p.was as Vector3) + out * far + deck.global_transform.basis.z.normalized() * randf_range(-0.6, 0.6)
	p.out = out
	p.up = 0.9 + maxf(0.0, _rail(p) - 0.5)
	p.turn = atan2(-out.x, -out.z)


## How high the side stands over the deck where he goes over it.
func _rail(p: Dictionary) -> float:
	var y: float = crew.space.height(p.at, crew.deck_height(p.at.y))
	var ways := DockLife.ways(String(crew.ship.get("type_id")))
	var best := 0.8
	var bd := 3.0
	for g: Array in ways.get("L" if float(p.side) < 0.0 else "R", []):
		if absf(float(g[0]) - p.at.y) < bd:
			bd = absf(float(g[0]) - p.at.y)
			best = float(g[4]) - y
	return clampf(best, 0.0, 1.6)


func _leap(p: Dictionary, delta: float) -> void:
	var a: Vector3 = p.from
	var b: Vector3 = p.to
	b.y = World.wave_height(b.x, b.z) - 1.1
	var T := 0.55 + sqrt(maxf(0.0, a.y - b.y) * 0.11)
	p.u = float(p.u) + delta / T
	var u: float = minf(1.0, p.u)
	var q := a.lerp(b, u)
	q.y = lerpf(a.y, b.y, u * u) + float(p.up) * 4.0 * u * (1.0 - u) * 0.8
	p.pos = q
	if p.has("m"):
		var s := sin(t * 11.0)
		CharacterRig.pose(p.m, Vector3(1.9 + s * 0.3, 0, -0.7), Vector3(1.9 - s * 0.3, 0, 0.7), 0.7 + s * 0.2, 0.2 - s * 0.2, Vector3(-0.12, 0, 0), Vector3.ZERO, 0.0, -0.8, -0.5, 0.3, 0.3, false)
	_show(p, Transform3D(Basis(Vector3.UP, p.turn) * Basis(Vector3.RIGHT, -0.25 * u), q), 0.8)
	p.phase = float(p.phase) + delta * 5.0
	if u < 1.0: return
	_splash(q)
	_swim(p, p.out)


func _swim(p: Dictionary, out: Vector3) -> void:
	p.state = "swim"
	p.age = 0.0
	p.go = Vector2(out.x, out.z).normalized().rotated(randf_range(-0.7, 0.7))
	p.far = randf_range(13.0, 34.0)
	p.gone = 0.0
	p.lie = 0.0
	p.pos = Vector3(p.pos.x, 0.0, p.pos.z)


## Through the water till he is well clear of her; then upright, looking back.
func _paddle(p: Dictionary, delta: float) -> void:
	p.age = float(p.age) + delta
	var going: bool = float(p.gone) < float(p.far)
	var on := SWIM * float(p.pace) * (1.0 if going else 0.06)
	p.pos += Vector3(p.go.x, 0, p.go.y) * on * delta
	p.gone = float(p.gone) + on * delta
	p.lie = move_toward(float(p.lie), 1.0 if going else 0.0, delta * 0.8)
	var face: Vector2 = p.go if going else -p.go
	p.turn = lerp_angle(float(p.turn), atan2(-face.x, -face.y), minf(1.0, delta * 1.5))
	var lie: float = p.lie
	var beat: float = t * (3.4 if going else 2.2) + float(p.off)
	var k := 0.5 + 0.5 * sin(beat)
	var w := World.wave_height(p.pos.x, p.pos.z)
	var rise := smoothstep(0.0, 0.9, float(p.age))                        # (up again, spluttering)
	var tall := 1.62 * (float(p.m.scale) if p.has("m") else 1.05 * float(p.o.size))
	var tip := lerpf(0.12, 1.12, lie)
	# his chin at the water: his feet as far below and behind as he leans
	var y := w + 0.05 * sin(beat) - (tall - 0.16) * cos(tip) - 0.10 * lie - (1.0 - rise) * 0.9
	var back := Vector3(sin(float(p.turn)), 0, cos(float(p.turn))) * tall * 0.5 * sin(tip)
	if p.has("m"):
		var a := lerpf(2.75, 1.25, k) if lie > 0.4 else 1.15 + 0.2 * k
		var z := lerpf(0.12, 1.0, sin(k * PI)) if lie > 0.4 else 0.5 + 0.7 * k
		var j := 0.5 + 0.5 * sin(beat + 1.4)
		CharacterRig.pose(p.m, Vector3(a, 0, -z), Vector3(a, 0, z), 0.75 * j, 0.75 * (1.0 - j) if lie < 0.4 else 0.75 * j, Vector3.ZERO, Vector3(0.85 * lie, 0, 0), 0.0, -1.3 * j, -1.3 * j, lerpf(0.1, 1.1, k), lerpf(0.1, 1.1, k), false)
	p.phase = float(p.phase) + delta * 4.5
	_show(p, Transform3D(Basis(Vector3.UP, p.turn) * Basis(Vector3.RIGHT, -tip), Vector3(p.pos.x, y, p.pos.z) + back), 0.9)


func _plain() -> void:
	if _lots.is_empty(): return
	var F: Array = _figures[crew.opts.get("region", "iberia")]
	var used: Array = []
	for l in _lots: used.append(0)
	for p: Dictionary in people:
		if not p.has("o") or not p.has("x"): continue
		var kind: int = p.o.kind
		var lot: MultiMesh = _lots[kind].multimesh
		if used[kind] >= lot.instance_count: continue
		var x: Transform3D = p.x
		x.origin -= (_lots[kind] as Node3D).global_position
		x.basis = x.basis * Basis.from_scale(Vector3.ONE * float(p.o.size))
		lot.set_instance_transform(used[kind], x)
		lot.set_instance_custom_data(used[kind], Color(float(p.phase) * 3.4 if p.state == "run" else float(p.phase), maxf(0.0, float(p.swing)), F[kind].hip, float(p.o.size) * 900.0))
		used[kind] += 1
	for k in _lots.size(): (_lots[k].multimesh as MultiMesh).visible_instance_count = used[k]


var _lots: Array = []
var _below := true


## She is about to be taken away: they stay.
func leave_ship() -> void:
	if is_instance_valid(crew) and is_instance_valid(sea) and is_same(crew.get_parent(), deck): crew.reparent(sea)


## At once, all of them (the player is put ashore).
func finish() -> void:
	if is_instance_valid(crew): crew.queue_free()
	queue_free()


func _splash(at: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(at) > 90000.0: return
	if _drops == null:
		_drops = SphereMesh.new()
		_drops.radius = 0.09
		_drops.height = 0.18
		_drops.radial_segments = 6
		_drops.rings = 3
		var wet := StandardMaterial3D.new()
		wet.vertex_color_use_as_albedo = true
		wet.albedo_color = Color(0.94, 0.98, 1.0)
		wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wet.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_drops.material = wet
	var p := CPUParticles3D.new()
	p.amount = 22
	p.lifetime = 0.9
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 34.0
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 4.6
	p.gravity = Vector3(0, -9.8, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.35
	p.mesh = _drops
	p.emitting = true
	add_child(p)
	p.global_position = Vector3(at.x, World.wave_height(at.x, at.z) + 0.1, at.z)
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)
