class_name Waking
extends Cine
## Stage 2.42: the first morning. After the prologue the captain lies asleep in his own bed; he wakes, sits up, gets to his feet and goes over to his table, where the tavern keeper's letter
## lies: it asks him to come, and that is his first errand (data/quests.json: first_errand). Then he is the player's. Played by the town (town.gd), in the house as it is furnished: the bed, the
## table and the way between them are looked up, and the camera finds its own places in the room.

signal finished(played: bool)

const LETTER := "To the captain of the barca at the Ribeira quay.\n\nSo it is true, and her papers are in your own name at last. Then I have work for you, if you want it: a small cargo for my cousin at Lagos, in the Algarve, and fair pay at the end of it.\n\nI would sooner tell you the rest across my counter than set it down here. Come to the Anchor & Lantern when you are up and dressed. I open early.\n\nYour friend,\nthe keeper of the Anchor & Lantern"

var town: Node3D                   # the scene (town.gd)
var b: Dictionary                  # his house
var _bed: Dictionary
var _p: CharacterBody3D
var _r: Dictionary
var _cam: Camera3D
var _t := 0.0
var _bed_side := Vector3.ZERO      # where he sits, on the edge of it; and which way he looks then
var _side_yaw := 0.0
var _up_at := Vector3.ZERO         # where he first stands
var _table_at := Vector3.ZERO      # where he stands at the table,
var _table_yaw := 0.0
var _letter_at := Vector3.ZERO     # and the letter
var _way := PackedVector3Array()
var _letter: Node3D
var _paper: Control
var _was_fp := false
var _was_fov := 0.0
var reading := false


## False if there is no such bed or table in the house (then the game simply begins). Asked once the furniture is solid.
func _ready() -> void:
	bars(true, 0.0)
	black(true)


func _prepare() -> bool:
	for q: Dictionary in town.town.plan.buildings: if q.role == "Captain": b = q
	if b.is_empty() or b.fit.beds.is_empty(): return false
	_bed = b.fit.beds[0]
	_p = town.player
	_r = _p.rig
	_cam = town.cam_rig.cam
	if not _find_places(): return false
	_was_fp = town.cam_rig.first_person
	_was_fov = _cam.fov
	if _was_fp: town.cam_rig.set_first_person(false)
	town.cam_rig.set_process(false)
	town.cam_rig.set_process_unhandled_input(false)
	_p.set_physics_process(false)
	_p.set_seen(true)
	_was_fov = _cam.fov
	_cam.near = 0.05
	_letter = HandProps.instance("letter")
	town.add_child(_letter)
	_letter.global_transform = Transform3D(Basis(Vector3.UP, _table_yaw + 0.25), _letter_at)
	_lie(0.0)
	return true


func _floor() -> float: return b.y + float(b.meta.levels[0])
func _world(v: Vector3) -> Vector3: return (b.at as Transform3D) * v
func _space() -> PhysicsDirectSpaceState3D: return town.get_world_3d().direct_space_state


## How high the first thing under this place is (above the floor), looked at from `from` over it.
func _top(at: Vector3, from := 1.9) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, _floor() + from, at.z), Vector3(at.x, _floor() - 0.5, at.z), 1)
	var hit := _space().intersect_ray(q)
	return float(hit.position.y) - _floor() if hit else 0.0


func _free(at: Vector3) -> bool:
	for d: Vector2 in [Vector2.ZERO, Vector2(0.24, 0), Vector2(-0.24, 0), Vector2(0, 0.24), Vector2(0, -0.24)]:
		if _top(at + Vector3(d.x, 0, d.y)) > 0.12: return false
	return true


func _find_places() -> bool:
	var map: RID = town.get_world_3d().navigation_map
	var turn: Basis = (b.at as Transform3D).basis
	var foot := _world(_bed.pos)
	var into := turn * Vector3(sin(_bed.yaw), 0, cos(_bed.yaw))               # from the head of it to the foot
	var side := into.cross(Vector3.UP)
	# over the side that is clear, a little below the middle; else over the foot
	var edges: Array = []
	for e: float in [1.0, -1.0]:
		for back: float in [0.75, 0.95, 0.55, 1.15]: edges.append([foot - into * back + side * e * 0.30, side * e])
	edges.append([foot - into * 0.12, into])
	var from: Array = []
	for e: Array in edges:
		var stand: Vector3 = e[0] + e[1] * 0.62
		stand.y = _floor()
		if _free(stand) and _near(map, stand) < 0.35:
			from = e
			_up_at = stand
			break
	if from.is_empty(): return false
	_side_yaw = atan2(-from[1].x, -from[1].z)
	_bed_side = Vector3(from[0].x, foot.y - 0.50, from[0].z)
	# the end of the table that can be come at
	for name: String in ["table", "desk", "table_side"]:
		var found := false
		for it: Array in b.fit.items:
			if not String(it[0]).trim_prefix("t:iberia:").begins_with(name) or found: continue
			var mid := _world(it[1])
			var face := Basis(Vector3.UP, float(it[2]))
			var size: Dictionary = TownPlan.furn(it[0])
			var along := (turn * (face * Vector3.RIGHT)).normalized()
			var across := (turn * (face * Vector3.BACK)).normalized()
			var spots: Array = []
			if name == "table": spots = [[along, float(size.w) * 0.5], [-along, float(size.w) * 0.5]]
			else:
				mid += across * float(size.d) * 0.5
				spots = [[across, float(size.d) * 0.5]]
			var best := INF
			for s: Array in spots:
				var at: Vector3 = mid + s[0] * (float(s[1]) + 0.36)
				at.y = _floor()
				if not _free(at) or _near(map, at) > 0.35: continue
				var way := NavigationServer3D.map_get_path(map, _up_at, at, true)
				if way.size() < 2 or way[-1].distance_to(at) > 0.5: continue
				var long := 0.0
				for i in range(1, way.size()): long += way[i].distance_to(way[i - 1])
				if long < 0.8 or long > best: continue
				best = long
				_way = way
				_table_at = at
				_table_yaw = atan2(s[0].x, s[0].z)
				_letter_at = mid + s[0] * (float(s[1]) - 0.20)
				_letter_at.y = _floor() + _top(_letter_at) + 0.004
				found = true
		if found: return true
	return false


func _near(map: RID, at: Vector3) -> float:
	var q := NavigationServer3D.map_get_closest_point(map, at)
	return Vector2(q.x - at.x, q.z - at.z).length()


# ------------------------------------------------------------------ him
func _process(delta: float) -> void:
	_t += delta


func _settle(mood := "", delta := 0.016) -> void:
	CharacterRig.face_update(_r, delta, _t, mood, false)
	TownPoses.put_away(_r)
	CharacterRig.cloth_update(_r)


func _sleeping(stir := 0.0) -> void:
	Sleeper.pose(_r, _t, stir)          # (Stage 2.44)


func _lie(stir: float) -> void:
	_p.global_position = _world(_bed.pos)
	_r.node.rotation = Vector3(PI / 2.0, (b.at as Transform3D).basis.get_euler().y + float(_bed.yaw) + PI, 0.0)
	_sleeping(stir)
	_settle("sleep" if stir < 0.35 else "thoughtful")
	Sleeper.cover(_r, {"pos": _world(_bed.pos), "yaw": (b.at as Transform3D).basis.get_euler().y + float(_bed.yaw), "w": _bed.get("w", 1.0), "cover": _bed.get("cover", "bed_wool")}, true)


func _sitting() -> void:
	CharacterRig.sit_pose(_r, _t, 0.0)
	# the heels of his hands on the edge beside him, and his head still heavy
	(_r.parts.Head as Node3D).rotation = Vector3(-0.22 + 0.05 * sin(_t * 1.1), 0.12 * sin(_t * 0.6), 0)


func _standing() -> void:
	CharacterRig.stand_pose(_r, _t, Vector3(0.08, 0, 0.12), Vector3(0.08, 0, -0.12), 0.2, 0.2)


## From one posture to another.
func _between(from: Callable, to: Callable, k: float) -> void:
	from.call()
	var was := {}
	for part: String in CharacterRig.PARTS: was[part] = (_r.parts[part] as Node3D).quaternion.normalized()
	var at: Vector3 = (_r.parts.Hips as Node3D).position
	to.call()
	for part: String in CharacterRig.PARTS:
		var n: Node3D = _r.parts[part]
		n.quaternion = (was[part] as Quaternion).slerp(n.quaternion.normalized(), k)
	(_r.parts.Hips as Node3D).position = at.lerp((_r.parts.Hips as Node3D).position, k)


func _rise(u: float) -> void:
	Sleeper.up(_r)                      # (he has thrown the blanket back)
	var k := ease_io(u)
	var q0 := Quaternion.from_euler(Vector3(PI / 2.0, (b.at as Transform3D).basis.get_euler().y + float(_bed.yaw) + PI, 0.0))
	var q1 := Quaternion.from_euler(Vector3(0.0, _side_yaw, 0.0))
	_p.global_position = _world(_bed.pos).lerp(_bed_side, ease_io(clampf(u * 1.15, 0.0, 1.0)))
	_r.node.quaternion = q0.slerp(q1, k)
	_between(_sleeping.bind(1.0), _sitting, ease_io(clampf(u * 1.25 - 0.1, 0.0, 1.0)))
	_settle("thoughtful")


func _get_up(u: float) -> void:
	var k := ease_io(u)
	_p.global_position = _bed_side.lerp(_up_at, k)
	_r.node.rotation = Vector3(0, _side_yaw, 0)
	_between(_sitting, _standing, k)
	(_r.parts.Torso as Node3D).rotation.x -= 0.55 * sin(PI * clampf(u, 0.0, 1.0))          # (his weight forward over his feet first)
	_settle()


func _walk() -> void:
	var pos := _up_at
	var i := 1
	var phase := 0.0
	var speed := 0.0
	while i < _way.size():
		await get_tree().process_frame
		if get_tree().paused: continue
		var dt := get_process_delta_time()
		if hurry: dt = 1.0
		speed = minf(1.25, speed + dt * 2.5)
		var left := speed * dt
		var go := left
		while left > 0.0 and i < _way.size():
			var to := Vector3(_way[i].x - pos.x, 0, _way[i].z - pos.z)
			if to.length() <= left:
				left -= to.length()
				pos = Vector3(_way[i].x, _floor(), _way[i].z)
				i += 1
			else:
				pos += to.normalized() * left
				left = 0.0
			if to.length() > 0.02: _r.node.rotation = Vector3(0, lerp_angle(_r.node.rotation.y, atan2(-to.x, -to.z), minf(1.0, dt * 7.0)), 0)
		_p.global_position = Vector3(pos.x, _floor(), pos.z)
		phase += CharacterRig.steps(_r, go, speed)
		CharacterRig.walk_pose(_r, phase, clampf(speed / 1.25, 0.0, 1.0), _t)
		_settle()
	_table_at = _p.global_position


func _reach_for(u: float) -> void:
	_r.node.rotation = Vector3(0, lerp_angle(_r.node.rotation.y, _table_yaw, minf(1.0, 0.12)), 0)
	var k := ease_io(u)
	var to: Vector3 = (_r.node as Node3D).global_transform.affine_inverse() * (_letter_at + Vector3(0, 0.03, 0))
	_standing()
	(_r.parts.Torso as Node3D).rotation.x -= 0.30 * k
	(_r.parts.Head as Node3D).rotation.x -= 0.25 * k
	TownPoses.hand(_r, "R", Vector3(0.24, 0.85, -0.10).lerp(to, k))
	CharacterRig.hand(_r, "R", "pinch")
	_settle()


func _read(u: float) -> void:
	_standing()
	(_r.parts.Head as Node3D).rotation = Vector3(-0.36, 0.05 * sin(_t * 1.6), 0)
	var c := Vector3(0, 0.98, -0.20).lerp(Vector3(0, 1.20, -0.33), ease_io(u))
	TownPoses.hand(_r, "L", c + Vector3(-0.115, -0.05, 0.0))
	TownPoses.hand(_r, "R", c + Vector3(0.115, -0.05, 0.0))
	CharacterRig.hand(_r, "LR", "pinch")
	TownPoses.before(_r, "letter_open", c, Vector3(-0.35, 0, 0))
	_settle("smile" if u >= 1.0 else "")


# ------------------------------------------------------------------ the camera
## Somewhere in the room from where `to` can be seen, about so far away and so high over the floor, as nearly as may be in the direction `want` from it.
func _vantage(to: Vector3, want: Vector3, far: float, high: float) -> Vector3:
	var best := to + want.normalized() * 1.2 + Vector3(0, 0.4, 0)
	var score := -INF
	for i in 24:
		var dir := Vector3(sin(i * TAU / 24.0), 0, cos(i * TAU / 24.0))
		for k: float in [1.0, 0.8, 0.62, 0.45]:
			var at := to + dir * far * k
			at.y = _floor() + high
			var l: Vector3 = (b.at as Transform3D).affine_inverse() * at
			var m: Array = b.meta.inner
			if l.x < float(m[0]) + 0.25 or l.x > float(m[2]) - 0.25 or -l.z < float(m[1]) + 0.25 or -l.z > float(m[3]) - 0.25: continue
			if _space().intersect_ray(PhysicsRayQueryParameters3D.create(to, at, 1)): continue
			var s := dir.dot(want.normalized()) * 1.2 + k
			for d: Vector3 in [Vector3(0, -0.45, 0), Vector3(0.3, -0.3, 0), Vector3(-0.3, -0.3, 0), Vector3(0, -0.3, 0.3), Vector3(0, -0.3, -0.3)]:          # (nothing before the rest of him either, if it can be had)
				if _space().intersect_ray(PhysicsRayQueryParameters3D.create(at, to + d, 1)): s -= 0.22
			if s > score:
				score = s
				best = at
	return best


func _look(at: Vector3, to: Vector3, fov := 45.0) -> void:
	_cam.fov = fov
	_cam.global_position = at
	_cam.look_at(to, Vector3.UP)


# ------------------------------------------------------------------ the scene
func run() -> void:
	while Loading.active: await get_tree().process_frame
	for i in 3: await get_tree().physics_frame
	if not _prepare():
		finished.emit(false)
		queue_free()
		return
	town.cam_rig.set_process(false)
	_cam.make_current()
	var into: Vector3 = (b.at as Transform3D).basis * Vector3(sin(_bed.yaw), 0, cos(_bed.yaw))
	var side := Vector3(-sin(_side_yaw), 0, -cos(_side_yaw))
	var head := _world(_bed.pos) - into * 1.45 + Vector3(0, 0.12, 0)
	# asleep, seen from beside the bed
	var a0 := head + side * 1.25 + into * 0.75 + Vector3(0, 0.85, 0)
	var a1 := head + side * 0.95 + into * 0.45 + Vector3(0, 0.62, 0)
	_look(a0, head)
	say("Lisbon. An early morning in March.", 4.2)
	fade(0.0, 1.4)
	await over(4.6, func(u: float) -> void:
		_lie(0.0)
		_look(a0.lerp(a1, ease_io(u)), head, 42.0))
	await over(1.6, func(u: float) -> void:
		_lie(u)
		_look(a1, head, 42.0))
	# he sits up, and gets to his feet
	var mid := _bed_side + Vector3(0, 0.95, 0)
	var v := _vantage(mid, side + into * 0.6, 3.6, 1.55)
	await over(2.4, func(u: float) -> void:
		_rise(u)
		_look(v, mid, 44.0))
	say("Somebody has been in already: there is a letter on the table.", 4.4)
	await over(1.6, func(_u: float) -> void:
		_r.node.rotation = Vector3(0, _side_yaw, 0)
		_sitting()
		_settle()
		_look(v, mid, 44.0))
	await over(1.5, func(u: float) -> void:
		_get_up(u)
		_look(v, mid.lerp(_up_at + Vector3(0, 1.1, 0), ease_io(u)), 44.0))
	# over to the table: the letter before us, and he coming to it
	var past := (_letter_at - _table_at)
	past.y = 0.0
	var w := _vantage(_letter_at + Vector3(0, 0.45, 0), past + side * 0.3, 2.3, 1.5)
	var going := [true]
	var follow := func() -> void:
		while going[0]:
			await get_tree().process_frame
			if going[0]: _look(w, _letter_at.lerp(_p.global_position + Vector3(0, 1.25, 0), 0.62), 54.0)
	follow.call()
	await _walk()
	going[0] = false
	var from := _letter_at.lerp(_p.global_position + Vector3(0, 1.25, 0), 0.62)
	await over(1.3, func(u: float) -> void:
		_reach_for(u)
		_look(w, from.lerp(_letter_at + Vector3(0, 0.1, 0), ease_io(u)), lerpf(54.0, 38.0, ease_io(u))))
	_letter.visible = false
	# he reads it: over his shoulder, near enough
	var chest := _table_at + Vector3(0, 1.28, 0)
	var ahead := Vector3(-sin(_table_yaw), 0, -cos(_table_yaw))
	var x := _vantage(chest, ahead * 0.9 + ahead.cross(Vector3.UP) * 0.8, 1.7, 1.45)
	await over(1.4, func(u: float) -> void:
		_read(u)
		_look(x, chest, 40.0))
	if not skipped: _show_letter()                        # (Stage 2.45: he who has seen it all before has read it too)
	while reading:
		_read(1.0)
		await get_tree().process_frame
	await fade(1.0, 0.0 if hurry else 0.5)
	_give_back()
	await fade(0.0, 0.0 if hurry else 0.7)
	queue_free()


func _show_letter() -> void:
	reading = true
	bars(false, 0.4)
	_hint.visible = false
	var c := CenterContainer.new()
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.95, 0.89, 0.74)
	sb.border_color = Color(0.60, 0.46, 0.28)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(38)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 18
	p.add_theme_stylebox_override("panel", sb)
	c.add_child(p)
	var v := UIKit.vbox(p, 18)
	var l := UIKit.label(v, LETTER, 20, Color(0.24, 0.16, 0.10))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(560, 0)
	UIKit.button(v, "Fold the letter away   (F)", close_letter, 42.0).focus_mode = Control.FOCUS_NONE
	c.modulate.a = 0.0
	create_tween().tween_property(c, "modulate:a", 1.0, 0.5)
	_paper = c


func close_letter() -> void:
	if not reading: return
	reading = false
	_paper.queue_free()
	_paper = null


func _input(event: InputEvent) -> void:
	if reading:
		if event is InputEventKey and event.is_pressed() and not event.echo:
			get_viewport().set_input_as_handled()
			if event.physical_keycode in [KEY_F, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE, KEY_1]: close_letter()
		return
	super(event)


## He is the player's now: at his table, the letter read.
func _give_back() -> void:
	bars(false, 0.0)
	hold_keys = false
	TownPoses.put_away(_r)
	TownPoses.put_away(_r)
	_letter.queue_free()
	_p.global_position = _table_at + Vector3(0, 0.12, 0)
	_p.velocity = Vector3.ZERO
	_p.face(_table_yaw)
	_cam.fov = _was_fov
	_cam.near = town.cam_rig._near
	town.cam_rig.set_process(true)
	town.cam_rig.set_process_unhandled_input(true)
	_p.set_physics_process(true)
	town.cam_rig.reset_view(_table_yaw)
	if _was_fp: town.cam_rig.set_first_person(true)
	finished.emit(true)
