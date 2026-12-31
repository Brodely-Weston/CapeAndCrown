class_name WreckView
extends Node3D
## Stage 2.63: the wrecks (scripts/wrecks.gd) as they are to be seen at sea: awash where they went down, raised by a ship with the tackle for it, and behind her on a rope. The rope is what steers a
## wreck: her bow follows it, and her stern her bow, so that she cuts the corners he sails, and carries her way when he stops.

const SEEN := 700.0
const FOUND := 240.0               # metres at which somebody cries out that there is a mast in the water
const CLOSE := 26.0                # from side to side, to get the cables round her
const TAKES := 14.0                # seconds
const MOST := 8

var main: Node
var ship: Node3D
var raising := {}                  # which, while they are at it
var progress := 0.0
var _nodes := {}                   # id -> Node3D
var _line: MeshInstance3D
var _t := 0.0
var _said := 0.0
var _greying := 0.0
var _way := 0.0                    # how fast the tow comes on


func setup(p_main: Node, p_ship: Node3D) -> void:
	main = p_main
	ship = p_ship
	Merchants.ship_settled.connect(_settled)
	refresh()


## Stage 2.68: a ship that has just gone down as far as she will IS the wreck: the very model that was seen sinking is kept, and only greys by and by. (A second one had stood ready where she was still
## going down.)
func _settled(s: Dictionary) -> void:
	var w := Wrecks.sunk(s)
	if w.is_empty(): return
	var v: Dictionary = main.npcs.hand_over(int(s.uid)) if main.get("npcs") else {}
	if not v.is_empty():
		var n: Node3D = v.node
		n.reparent(self)
		n.name = "Wreck_%d" % int(w.id)
		_nodes[w.id] = n
		n.set_meta("greying", 0.0)
		n.set_meta("coats", _grey(v.model, float(w.hurt), 0.0))
	refresh()


func _at() -> Vector2: return Vector2(ship.position.x, ship.position.z)


## What is to be drawn now.
func refresh() -> void:
	var here := _at()
	var near: Array = Game.wrecks.filter(func(w: Dictionary) -> bool: return (w.state in ["tow", "port"] or w.state == "down" and not w.own) and (w.pos as Vector2).distance_to(here) < SEEN)
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a.pos as Vector2).distance_to(here) - (500.0 if a.state == "tow" else 0.0) < (b.pos as Vector2).distance_to(here) - (500.0 if b.state == "tow" else 0.0))
	near = near.slice(0, MOST)
	var ids: Array = near.map(func(w: Dictionary) -> int: return w.id)
	for id: int in _nodes.keys():
		if not id in ids:
			_nodes[id].queue_free()
			_nodes.erase(id)
	for w: Dictionary in near:
		if _nodes.has(w.id): continue
		_nodes[w.id] = _build(w)
		break                                                         # (one at a time: refresh() comes round again in a moment)
	Merchants.wrecks = Merchants.wrecks.filter(func(e: Array) -> bool: return e.size() < 5)          # (the fifth: whose it is; the captain's own old ship is main.gd's)
	for w: Dictionary in near:
		if w.state != "tow": Merchants.wrecks.append([w.pos, w.heading, float(World.ships[w.type].length), float(World.ships[w.type].beam), w.id])


## A hull without her canvas and her colours, grey and stove in.
## whole: her masts stand yet, and what canvas she had is furled on her yards.
static func hulk(type: String, build: Dictionary, hurt: float, whole := false) -> Node3D:
	var m := (load(Ship.model_path(type)) as PackedScene).instantiate() as Node3D
	ToonMaterials.apply(m)
	Shipwright.dress(m, type, build)
	ShipGuns.wear(m, 0.0, 1.0)
	for n: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		var nm := String(n.name).to_lower()
		if whole and nm.begins_with("sail_"): n.scale.y = 0.12
		elif "sail" in nm or "flag" in nm or "pennant" in nm or "ensign" in nm or nm.begins_with("oar"): n.visible = false
	_grey(m, hurt, 1.0)
	for oar: Node3D in m.find_children("Oar_*", "", true, false): oar.visible = false
	if hurt > 0.55 and not whole:                                 # (a mast gone by the board)
		var pivots: Array = m.find_children("Pivot_*", "", true, false)
		for i in pivots.size(): if i % 2 == 1: (pivots[i] as Node3D).visible = false
	var out := Node3D.new()
	out.add_child(m)
	return out


## What the sea does to paint and planks: materials of her own, so far gone (0 .. 1) towards grey. Returns [[material, as it was, as it will be]..] for _greyer().
static func _grey(m: Node3D, hurt: float, far: float) -> Array:
	var grey := {}
	var coats: Array = []
	var how := Color(0.58, 0.64, 0.58).lerp(Color(0.40, 0.47, 0.40), hurt)
	for n: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		if n.mesh == null or not n.visible: continue
		for i in n.mesh.get_surface_count():
			var src := n.get_active_material(i) as ShaderMaterial
			if src == null or src.get_shader_parameter("albedo") == null: continue
			if not grey.has(src):
				var d := src.duplicate() as ShaderMaterial
				var c: Variant = src.get_shader_parameter("albedo")
				var was: Color = c if c is Color else (Color(c.x, c.y, c.z, c.w) if c is Vector4 else Color.WHITE)
				coats.append([d, was, was * how])
				d.set_shader_parameter("albedo", was.lerp(was * how, far))
				grey[src] = d
			if n.material_override: n.material_override = grey[src]
			else: n.set_surface_override_material(i, grey[src])
	return coats


func _build(w: Dictionary) -> Node3D:
	var n := hulk(w.type, w.build, float(w.hurt), w.get("whole", false))
	n.name = "Wreck_%d" % int(w.id)
	add_child(n)
	_pose(w, n, 1.0)
	return n


## How far down she lies: awash, or, raised, with her deck just out of the water.
static func depth(type: String, down: bool) -> float:
	var st: Dictionary = World.ships[type]
	var d := clampf(float(st.beam) * 0.42 + float(st.length) * 0.03, 1.0, 4.2)
	return d if down else d * 0.36


func _pose(w: Dictionary, n: Node3D, delta: float) -> void:
	var up := smoothstep(0.35, 1.0, progress) if not raising.is_empty() and raising.id == w.id else (0.0 if w.state == "down" else 1.0)
	var p: Vector2 = w.pos
	var wave: float = World.wave_height(p.x, p.y) * lerpf(0.35, 0.8, up)          # (Stage 2.68: awash, she still lifts to the swell)
	var y := -0.3 - lerpf(depth(w.type, true), depth(w.type, false), up) + wave
	n.position = Vector3(p.x, lerpf(n.position.y, y, minf(1.0, delta * 2.0)) if n.position != Vector3.ZERO else y, p.y)
	var to := Vector3(-0.07 * (1.0 - up * 0.6) + 0.008 * sin(_t * 0.5 + p.x), float(w.heading), lerpf(0.20 + 0.014 * sin(_t * 0.62 + p.y), 0.11 + 0.02 * sin(_t * 0.7), up))
	if delta >= 1.0 or w.state == "tow": n.rotation = to
	else: n.rotation = Vector3(lerpf(n.rotation.x, to.x, minf(1.0, delta * 1.5)), lerp_angle(n.rotation.y, to.y, minf(1.0, delta * 1.5)), lerpf(n.rotation.z, to.z, minf(1.0, delta * 1.5)))
	if n.has_meta("greying") and _greying <= 0.0:
		var g: float = minf(1.0, float(n.get_meta("greying")) + 0.5 / 40.0)
		for e: Array in n.get_meta("coats"): (e[0] as ShaderMaterial).set_shader_parameter("albedo", (e[1] as Color).lerp(e[2], g))
		n.set_meta("greying", g)
		if g >= 1.0:
			n.remove_meta("greying")
			n.remove_meta("coats")


func update(delta: float) -> void:
	_t += delta
	_said -= delta
	_greying = _greying - delta if _greying > 0.0 else 0.5
	var tow := Wrecks.in_tow()
	ship.set("tow_drag", Wrecks.drag(tow))
	if fmod(_t, 0.7) < delta: _look()
	if not tow.is_empty() and not ship.docked and not get_tree().paused: _haul(tow, delta)
	for id: int in _nodes:
		var w := Wrecks.by_id(id)
		if not w.is_empty(): _pose(w, _nodes[id], delta)
	_rope(tow)
	_raise(delta)


func _look() -> void:
	refresh()
	if ship.docked or ship.wrecked: return
	for w: Dictionary in Game.wrecks:
		if w.state == "down" and not w.known and (w.pos as Vector2).distance_to(_at()) < FOUND:
			w.known = true
			main.hud.message("“A mast in the water!” There is a wreck close by, a %s one. She is marked on your chart." % Wrecks.size_name(w.type))


## The wreck he could get at from where he lies ({}: none).
func at_hand() -> Dictionary:
	for w: Dictionary in Game.wrecks:
		if w.state != "down": continue
		var st: Dictionary = World.ships[w.type]
		if _at().distance_to(w.pos) < CLOSE + (float(st.length) + float(ship.length)) * 0.35: return w
	return {}


func prompt() -> String:
	if ship.docked or ship.wrecked: return ""
	if not raising.is_empty(): return "Raising %s  …  %d%%" % [Wrecks.text(raising), int(progress * 100.0)]
	var w := at_hand()
	if not w.is_empty() and Wrecks.in_tow().is_empty(): return "F  —  Raise %s" % Wrecks.text(w)
	if not Wrecks.in_tow().is_empty() and absf(ship.speed) < 1.2: return "F  —  Cast off the tow"
	return ""


## F, with nothing nearer to do. True if it was for a wreck.
func act() -> bool:
	if prompt() == "" or not raising.is_empty(): return false
	var w := at_hand()
	if w.is_empty() or not Wrecks.in_tow().is_empty():
		var t := Wrecks.in_tow()
		if t.is_empty(): return false
		t.state = "down"
		t.own = false
		main.hud.message("The rope is let go. She fills, and lies awash where she is.")
		refresh()
		return true
	var no := Wrecks.why_not_raise(w)
	if no == "" and absf(ship.speed) > 3.0: no = "Too fast: take the way off her first (S)."
	if no != "":
		main.hud.message(no)
		return true
	raising = w
	progress = 0.0
	main.hud.message("The sheerlegs are swung out, and the cables go down.")
	return true


func _raise(delta: float) -> void:
	if raising.is_empty() or get_tree().paused: return
	if ship.docked or ship.wrecked or at_hand().get("id", -1) != raising.id or absf(ship.speed) > 4.5 or Combat.in_fight:
		main.hud.message("The cables are let go, and she slides back.")
		raising = {}
		progress = 0.0
		return
	progress += delta / TAKES
	if progress < 1.0: return
	var w := raising
	raising = {}
	progress = 0.0
	var own: bool = w.own
	Wrecks.raised(w)
	if own: main._place_wreck()
	refresh()
	var n: Dictionary = Wrecks.data().named.get(w.key, {})
	main.hud.message("She's up, and holds enough air to float. %sTow her to a port with a yard for a %s ship." % [String(n.found) + " " if n.has("found") else "", Wrecks.size_name(w.type)])


# ------------------------------------------------------------------ in tow
func _stern() -> Vector2:
	var f: Vector3 = ship.forward()
	return _at() - Vector2(f.x, f.z) * float(ship.length) * 0.5


func _haul(w: Dictionary, delta: float) -> void:
	var L := float(World.ships[w.type].length)
	var pos: Vector2 = w.pos
	var way := Vector2(-sin(float(w.heading)), -cos(float(w.heading)))
	var bow := pos + way * L * 0.5
	var from := _stern()
	var R := Wrecks.rope(w)
	if bow.distance_to(from) > R * 6.0:                                   # (he has been put somewhere else altogether)
		behind(w)
		return
	_way = move_toward(_way, 0.0, delta * 0.35)
	var on := bow + way * _way * delta                                    # what way she has on her
	var to := on - from
	if to.length() > R:
		var pull := from + to.normalized() * R
		_way = maxf(_way, minf((pull - bow).length() / maxf(delta, 0.001), float(ship.speed) + 0.5))
		on = pull
	var hold := float(ship.length) * 0.5 + 3.0
	if on.distance_to(_at()) < hold + 1.0: on = _at() + (on - _at()).normalized() * (hold + 1.0)          # (not into him)
	var new_way := (on - pos).normalized()
	var c := on - new_way * L * 0.5
	var room := apart(c, new_way, L)                                      # (side by side, when he comes round on her: fended off)
	var least := (float(ship.beam) + float(World.ships[w.type].beam)) * 0.5 + 1.0
	if room[0] < least: c += (room[1] as Vector2) * (least - float(room[0]))
	if World.height_at(c.x, c.y) > -1.6 or World.obstacle_at(on.x, on.y):
		_way = 0.0
		if bow.distance_to(from) > R * 1.15: ship.speed = move_toward(ship.speed, 0.0, delta * 9.0)
		if _said <= 0.0:
			_said = 12.0
			main.hud.message("The tow has taken the ground! Wear round and pull her off the way she went on.")
		if bow.distance_to(from) > R * 2.2: c = c.lerp(from, 0.02)
		else: return
	w.pos = c
	w.heading = atan2(-new_way.x, -new_way.y)


## How near her middle line comes to his, and which way is away from him.
func apart(c: Vector2, way: Vector2, L: float) -> Array:
	var f: Vector3 = ship.forward()
	var a := _at() - Vector2(f.x, f.z) * float(ship.length) * 0.44
	var b := _at() + Vector2(f.x, f.z) * float(ship.length) * 0.44
	var p := Geometry2D.get_closest_points_between_segments(a, b, c - way * L * 0.44, c + way * L * 0.44)
	var off := p[1] - p[0]
	return [off.length(), off.normalized() if off.length() > 0.05 else (c - _at()).normalized()]


## Straight behind him, at the end of the rope.
func behind(w: Dictionary) -> void:
	var f: Vector3 = ship.forward()
	w.pos = _at() - Vector2(f.x, f.z) * (float(ship.length) * 0.5 + Wrecks.rope(w) * 0.96 + float(World.ships[w.type].length) * 0.5)
	w.heading = ship.heading
	_way = 0.0


func _rope(w: Dictionary) -> void:
	if w.is_empty() or not _nodes.has(w.id) or ship.docked:
		if _line: _line.visible = false
		return
	if _line == null:
		_line = MeshInstance3D.new()
		_line.name = "TowRope"
		_line.material_override = ToonMaterials.make(Color(0.70, 0.59, 0.42), false, true)
		add_child(_line)
	_line.visible = true
	var st: Dictionary = World.ships[w.type]
	var f: Vector3 = ship.forward()
	var up := clampf(float(ship.beam) * 0.22, 0.6, 2.6)
	var a: Vector3 = ship.position + Vector3(0, up + 0.3, 0) - f * float(ship.length) * 0.46
	var n: Node3D = _nodes[w.id]
	var b := n.position - n.basis.z * float(st.length) * 0.44 + Vector3(0, clampf(float(st.beam) * 0.24, 0.5, 2.4), 0)
	var slack := clampf(1.0 - a.distance_to(b) / (Wrecks.rope(w) + 3.0), 0.0, 0.6)
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var path: Array = []
	for i in 13:
		var u := i / 12.0
		var q := a.lerp(b, u)
		q.y = maxf(q.y - sin(u * PI) * (0.5 + slack * 6.0), World.wave_height(q.x, q.z) - 0.12)
		path.append(q)
	HandProps._tube(s, path, 0.065, Color.WHITE, 5)
	_line.mesh = s.commit()


# ------------------------------------------------------------------ in and out of port
## He has come alongside at that port: the wreck is brought to a berth of her own out in the harbour.
func arrive(port: Dictionary) -> void:
	var w := Wrecks.in_tow()
	if w.is_empty(): return
	Wrecks.moored(w, port.id)
	var L := float(World.ships[w.type].length)
	var here := _at()
	var best := Vector2.INF
	for r: float in [55.0, 70.0, 90.0, 115.0, 145.0, 180.0]:
		for k in 16:
			var q := here + Vector2.from_angle(k * TAU / 16.0) * (r + float(ship.length) * 0.5)
			if clear(q, ship.heading, L, float(World.ships[w.type].beam)):
				best = q
				break
		if best != Vector2.INF: break
	if best != Vector2.INF: w.pos = best
	w.heading = ship.heading
	refresh()


## Water all about a hull lying there.
static func clear(at: Vector2, heading: float, L: float, B: float) -> bool:
	for q: Vector2 in World.hull_points(at, heading, L + 6.0, B + 5.0): if World.height_at(q.x, q.y) > -1.8 or World.obstacle_at(q.x, q.y): return false
	return World.height_at(at.x, at.y) < -1.8


## Out to sea again, with the wreck he has asked for. A ship and what she tows are three times as long as a ship: she is taken so far out by the harbour's boats that all of it lies in open water,
## the wreck straight behind her, before the sails are his to set.
func leave(port: Dictionary) -> void:
	var goes: Array = Wrecks.in_port(port.id).filter(func(w: Dictionary) -> bool: return w.has("goes"))
	if goes.is_empty(): return
	var w: Dictionary = goes[0]
	w.erase("goes")
	w.state = "tow"
	w.port = ""
	var st: Dictionary = World.ships[w.type]
	var back := float(ship.length) * 0.5 + Wrecks.rope(w) * 0.96 + float(st.length) * 0.5
	var best := []
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.4, -2.4, PI]:
		var h: float = ship.heading + turn
		var f := Vector2(-sin(h), -cos(h))
		for k in 34:
			var q := _at() + f * k * 6.0
			if World.height_at(q.x, q.y) > -1.8 or k > 0 and World.obstacle_at(q.x, q.y) and k > 4: break
			if not clear(q, h, float(ship.length), float(ship.beam)) or not clear(q - f * back, h, float(st.length), float(st.beam)) or not clear(q - f * back * 0.5, h, 8.0, 2.0) or not clear(q + f * 30.0, h, 20.0, 5.0): continue
			if best.is_empty() or k * 6.0 + absf(turn) * 12.0 < float(best[0]): best = [k * 6.0 + absf(turn) * 12.0, q, h]
			break
	if not best.is_empty():
		ship.position.x = best[1].x
		ship.position.z = best[1].y
		ship.heading = wrapf(best[2], -PI, PI)
		ship.rotation.y = ship.heading
	behind(w)
	refresh()
	main.hud.message("The harbour's boats warp you out, with %s behind you on the rope." % Wrecks.text(w))
