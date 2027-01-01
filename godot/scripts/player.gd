extends CharacterBody3D
## The captain on foot: life-size (about 1.7 m), walks relative to the camera. Shift to run.

const WALK := 3.2
const RUN := 6.5
const ACCEL := 12.0

var camera_yaw := 0.0          # set by the town camera every frame
var input_enabled := true
var rig: Dictionary
var _phase := 0.0
var _t := 0.0
var _speed := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var auto_move := Vector2.ZERO  # scripted input (testing)
var crouch := false            # Stage 2.48: he goes stooping (X, or Ctrl); under a low door or eave he does by himself
var stoop := 0.0               # how far (CharacterRig.LOW)
var headroom := Callable()     # (feet, way) -> how high it is there (TownWalk.headroom: roofs aren't solid)
var climb_ok := Callable()     # (from, to) -> may he climb there (town.gd: not in at a window)
var steps: Footsteps           # Stage 2.53
var drag := Callable()         # (at) -> how fast one gets on there: TownWalk.brush_at (Stage 2.53)
var climbing := {}             # Stage 2.54: {from, top, high, u} while he pulls himself up over an edge
var _air := 0.0                # seconds off the ground
var _leapt := false
const LEAP := 4.35             # m/s upward: about 0.95 m
var _cap: CapsuleShape3D
var _cs: CollisionShape3D


func _ready() -> void:
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.26                           # (Stage 2.36: as broad as he is; was 0.32)
	cap.height = 1.75
	shape.shape = cap
	shape.position.y = 0.875
	add_child(shape)
	_cap = cap
	_cs = shape
	collision_mask = 1 | TownWalk.EDGE_LAYER | Townsfolk.BODY_LAYER | TownWalk.DOOR_LAYER   # (Stage 1.80: he bumps into people)
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(50)
	wall_min_slide_angle = 0.0                  # (Stage 1.85: met head-on he slides round people, and doesn't stop dead)
	rig = CharacterRig.spawn(Clothing.look_of_captain())
	add_child(rig.node)
	CharacterRig.shadows(rig, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1502
	CharacterRig.randomize_face(rig, rng, "calm")


## He has changed his clothes (scripts/wardrobe_panel.gd).
func redress() -> void:
	rig.look.wear = Game.clothes.duplicate(true)
	CharacterRig._dress(rig)
	CharacterRig.shadows(rig, true)
	if not _seen: set_seen(false)


## Stage 2.38: through his own eyes he is not seen, but his shadow is. (Stage 2.84: nothing of his head, that is: he sees the rest of himself if he looks down.)
var _seen := true
func set_seen(on: bool) -> void:
	_seen = on
	CharacterRig.headless(rig, not on)
	(rig.node as Node3D).position = Vector3.ZERO


## Where his eyes are over his feet, with the little rise and fall of his step.
func eye() -> Vector3:
	var go := clampf(_speed / WALK, 0.0, 1.0)
	var side := Vector3.RIGHT.rotated(Vector3.UP, camera_yaw) * cos(_phase) * 0.012 * go
	return Vector3(0, 1.56 * float(rig.scale) * CharacterRig.tall_at(stoop) - 0.022 * go * absf(cos(_phase)), 0) + side + Vector3(-sin(camera_yaw), 0, -cos(camera_yaw)) * 0.26 * stoop


func _physics_process(delta: float) -> void:
	_t += delta
	if not climbing.is_empty():
		_climb(delta)
		return
	var inp := Vector2.ZERO
	if input_enabled:
		inp = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if auto_move != Vector2.ZERO:
		inp = auto_move
	if input_enabled and InputMap.has_action("crouch") and Input.is_action_just_pressed("crouch"): crouch = not crouch
	if crouch and input_enabled and Input.is_action_pressed("run"): crouch = false
	var running := Captain.breath(stoop < 0.25 and Input.is_action_pressed("run") and inp.length() > 0.2 and _speed > 0.4, delta)      # (Stage 1.89: as long as he has breath)
	var dir := Vector3(inp.x, 0, inp.y).rotated(Vector3.UP, camera_yaw)
	_bend(dir, delta)
	var target := dir * (RUN if running else WALK * lerpf(1.0, 0.5, stoop)) * (float(drag.call(global_position)) if drag.is_valid() else 1.0)
	var hv := Vector3(velocity.x, 0, velocity.z).lerp(target, minf(1.0, ACCEL * delta))
	velocity.x = hv.x
	velocity.z = hv.z
	var hop := input_enabled and InputMap.has_action("jump") and Input.is_action_just_pressed("jump") or auto_jump
	auto_jump = false
	if is_on_floor():
		velocity.y = -0.5
		if hop:
			crouch = false
			if _up_onto(dir, Climbing.HIGH): return
			if stoop < 0.3:
				velocity.y = LEAP
				_leapt = true
				if steps: steps.tread(rig, global_position, true, 0.0, true, 0.3)
	else:
		velocity.y -= _gravity * delta
		if _leapt and dir.length() > 0.3 and velocity.y < 1.5 and _up_onto(dir, 1.25): return       # (catching hold of it in the air)
	var from := global_position
	var fell := -velocity.y
	move_and_slide()
	if is_on_floor():
		if _air > 0.25:
			stoop = maxf(stoop, clampf(fell * 0.07, 0.0, 0.5))             # (he gives at the knees)
			if steps: steps.tread(rig, global_position, true, 0.0, true)
		_air = 0.0
		_leapt = false
	else: _air += delta
	if is_on_floor() and dir.length() > 0.3 and (is_on_wall() or from.distance_to(global_position) < WALK * delta * 0.02):      # (or held by a lip too low to be a wall)
		_step_up(dir.normalized())
	_mind_where(from, dir, delta)
	# face the way we walk, animate legs by distance covered
	var flat := Vector3(velocity.x, 0, velocity.z)
	_speed = flat.length()
	if not _seen:
		rig.node.rotation.y = lerp_angle(rig.node.rotation.y, camera_yaw, minf(1.0, delta * 14.0))
		rig.node.position = Vector3(sin(camera_yaw), 0, cos(camera_yaw)) * 0.10          # (his eyes are at the front of his head, and his chest not under them)
	elif _speed > 0.2:
		rig.node.rotation.y = lerp_angle(rig.node.rotation.y, atan2(-flat.x, -flat.z), minf(1.0, delta * 10.0))
	var aloft := _air > (0.05 if _leapt else 0.22)
	var foot := Footsteps.foot(_phase)
	if not aloft: _phase += CharacterRig.steps(rig, _speed * delta, _speed)
	if steps and _air == 0.0 and _speed > 0.5 and Footsteps.foot(_phase) != foot: steps.tread(rig, global_position, _speed > WALK + 1.2, 0.0, true, stoop)
	CharacterRig.on_slope(rig, global_position, delta)
	var amount := clampf(_speed / WALK, 0.0, 1.0)
	CharacterRig.walk_pose(rig, _phase, amount, _t, _speed > WALK + 0.5)
	if aloft: TownPoses.leap(rig, velocity.y / LEAP, _t)
	CharacterRig.face_update(rig, delta, _t)
	Limbs.hold(rig, get_world_3d().direct_space_state, (rig.node as Node3D).global_transform)          # (Stage 2.43)
	CharacterRig.cloth_update(rig)


# ------------------------------------------------------------------ Stage 2.76: held fast
## Where he has stood with nothing touching him, the last of them last. Whoever is caught in a wall, or between a stair and the wall beside it, and gets nowhere though he walks,
## is put back to the last of them that is a step or two away.
var _stood: Array = []
var _since := 0.0
var _held := 0.0
var _held_at := Vector3.ZERO
var freed := 0                 # (tests)


func forget() -> void:
	_stood.clear()
	_held = 0.0
	climbing = {}


func _touched(at: Vector3, by := 0.06) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CapsuleShape3D.new()
	c.radius = maxf(0.05, _cap.radius - by)
	c.height = maxf(c.radius * 2.0, _cap.height - 0.36 - by)
	q.shape = c
	q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, _cs.position.y + 0.16, 0))
	q.collision_mask = 1
	q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _mind_where(from: Vector3, dir: Vector3, delta: float) -> void:
	_since += delta
	if _since > 0.3 and is_on_floor() and (_stood.is_empty() or (_stood[-1] as Vector3).distance_squared_to(global_position) > 0.2):
		_since = 0.0
		if not _touched(global_position, -0.02):
			_stood.append(global_position)
			if _stood.size() > 24: _stood.pop_front()
	if dir.length() < 0.3 or _held == 0.0 or global_position.distance_squared_to(_held_at) > 0.09:
		_held = 0.0001 if dir.length() >= 0.3 else 0.0
		_held_at = global_position
		return
	_held += delta
	if _held < 1.1: return
	_held = 0.0
	var deep := _touched(global_position)
	var ways := 0                                                        # (somebody who leans on a wall can still walk away from it)
	for k in 8:
		var way := Vector3.FORWARD.rotated(Vector3.UP, k * PI / 4.0)
		if not test_move(global_transform, way * 0.35) or _step_to(way) != Vector3.INF: ways += 1
	if not deep and ways > 1: return
	for k in range(_stood.size() - 1, -1, -1):
		if (_stood[k] as Vector3).distance_to(global_position) < 0.45 or _touched(_stood[k], 0.0): continue
		_put_down(_stood[k])
		_stood.resize(k)
		return
	for r: float in [0.35, 0.6, 0.9, 1.3]:                                # (nowhere he remembers: the nearest place with a floor and room for him)
		for y: float in [0.05, 0.35, 0.7]:
			for k in 12:
				var q := global_position + Vector3(0, y, 0) + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 12.0) * r
				if _touched(q, 0.0): continue
				var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3(0, 0.3, 0), q - Vector3(0, 1.2, 0), 1))
				if h.is_empty() or (h.normal as Vector3).y < 0.6 or _touched(h.position, 0.0): continue
				_put_down(h.position)
				return


func _put_down(at: Vector3) -> void:
	global_position = at + Vector3(0, 0.03, 0)
	velocity = Vector3.ZERO
	freed += 1


# ------------------------------------------------------------------ Stage 2.54: jumping and climbing
var auto_jump := false         # (tests)

## Up onto what is before him, if it is something one can get up on. True if he has begun.
func _up_onto(dir: Vector3, high: float) -> bool:
	var ahead := dir.normalized() if dir.length() > 0.3 else Vector3(-sin(facing()), 0, -cos(facing()))
	var e := Climbing.find(get_world_3d().direct_space_state, global_position, ahead, high)
	if e.is_empty() or climb_ok.is_valid() and not climb_ok.call(global_position, e.top): return false
	climbing = {"from": global_position, "top": e.top, "high": e.high, "u": 0.0}
	velocity = Vector3.ZERO
	_leapt = false
	_air = 0.0
	return true


func _climb(delta: float) -> void:
	var c := climbing
	c.u = minf(1.0, float(c.u) + delta / Climbing.lasts(c.high))
	global_position = Climbing.along(c.from, c.top, c.u)
	var to: Vector3 = c.top - c.from
	if _seen: rig.node.rotation.y = lerp_angle(rig.node.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 14.0))
	else: rig.node.rotation.y = camera_yaw
	_speed = 0.0
	TownPoses.climb(rig, c.u, c.high, global_position.y - (c.from as Vector3).y)
	CharacterRig.face_update(rig, delta, _t)
	CharacterRig.cloth_update(rig)
	if float(c.u) >= 1.0:
		global_position = c.top + Vector3(0, 0.01, 0)
		climbing = {}
		stoop = maxf(stoop, 0.25)
		if steps: steps.tread(rig, global_position, false, 0.0, true)


## Stage 2.48: as low as it is where he stands and where he is going, or as he was told.
func _bend(dir: Vector3, delta: float) -> void:
	var way := dir.normalized() if dir.length() > 0.2 else Vector3.ZERO
	var clear := _clear(way)
	if headroom.is_valid(): clear = minf(clear, headroom.call(global_position, way))
	if _duck > 0.0:
		_duck -= delta
		clear = minf(clear, _duck_to)
	var to := maxf(1.0 if crouch else 0.0, CharacterRig.stoop_for(rig, clear - 0.04) if clear < 1.9 else 0.0)
	stoop = move_toward(stoop, to, delta * (4.5 if to > stoop else 2.6))
	rig["stoop"] = stoop
	# (what is solid of him is as high as that, or, under something, no higher than he is)
	var h := 1.75 * CharacterRig.tall_at(stoop)
	if clear < 1.9: h = minf(h, maxf(clear - 0.04, float(rig.look.tall) * CharacterRig.tall_at(stoop)))
	if absf(h - _cap.height) > 0.001:
		_cap.height = h
		_cs.position.y = h * 0.5


## How high it is between floor and whatever is solid: over him, and on his way as far as nothing stands in it.
func _clear(way: Vector3) -> float:
	var sp := get_world_3d().direct_space_state
	var p := global_position
	var out := INF
	var at: Array = [Vector3.ZERO]
	if stoop > 0.0: at.append_array([Vector3(0.2, 0, 0), Vector3(-0.2, 0, 0), Vector3(0, 0, 0.2), Vector3(0, 0, -0.2)])       # (before he stands up again)
	if way != Vector3.ZERO:
		var q := p + Vector3(0, 0.75, 0)
		if not sp.intersect_ray(PhysicsRayQueryParameters3D.create(q, q + way * 0.8, 1)):
			at.append_array([way * 0.4, way * 0.75])
			for y: float in [1.77, 1.70, 1.62, 1.54, 1.46, 1.38, 1.30, 1.22]:                # (a lintel, a beam: thin things)
				q.y = p.y + y
				if sp.intersect_ray(PhysicsRayQueryParameters3D.create(q, q + way * 0.8, 1)): out = y - 0.07
	for o: Vector3 in at:
		var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + o + Vector3(0, 0.6, 0), p + o + Vector3(0, 1.9, 0), 1))
		if h and h.position.y - p.y > 1.08: out = minf(out, h.position.y - p.y)
	return out


## Stage 1.78: up onto a doorstep, a kerb or the side of a bottom stair (what a foot is lifted over without a thought).
## Where only his head is in the way of it (the top step under a low lintel) he ducks for it (Stage 2.48).
const STEP := 0.32
var _duck := 0.0
var _duck_to := 0.0
func _step_up(dir: Vector3) -> void:
	var up := _step_to(dir)
	if up != Vector3.INF:
		global_position = up
		return
	var h := _cap.height
	for low: float in [1.5, 1.2]:
		if low > h - 0.05: continue
		_cap.height = low
		_cs.position.y = low * 0.5
		if _step_to(dir) == Vector3.INF: continue
		_duck = 0.6
		_duck_to = low
		break
	_cap.height = h
	_cs.position.y = h * 0.5


func _step_to(dir: Vector3) -> Vector3:
	var hit := KinematicCollision3D.new()
	for lift: float in [STEP, 0.23]:
		if test_move(global_transform, Vector3.UP * lift): continue
		for far: float in [0.16, 0.28]:                           # (further where the treads are narrow and the next but one is in the way)
			var t := global_transform.translated(Vector3.UP * lift)
			if test_move(t, dir * far): break
			t.origin += dir * far
			if test_move(t, Vector3.DOWN * (lift + 0.05), hit) and hit.get_normal().y > 0.7 and hit.get_travel().y > -lift + 0.02: return t.origin + hit.get_travel()
	return Vector3.INF


func facing() -> float:
	return rig.node.rotation.y


func face(angle: float) -> void:
	rig.node.rotation.y = angle
