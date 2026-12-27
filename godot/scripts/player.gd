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


func _ready() -> void:
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.26                           # (Stage 2.36: as broad as he is; was 0.32)
	cap.height = 1.75
	shape.shape = cap
	shape.position.y = 0.875
	add_child(shape)
	collision_mask = 1 | TownWalk.EDGE_LAYER | Townsfolk.BODY_LAYER   # (Stage 1.80: he bumps into people)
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


## Stage 2.38: through his own eyes he is not seen, but his shadow is.
var _seen := true
func set_seen(on: bool) -> void:
	_seen = on
	if on: CharacterRig.shadows(rig, true)
	else:
		for g: GeometryInstance3D in rig.node.find_children("*", "GeometryInstance3D", true, false): g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## Where his eyes are over his feet, with the little rise and fall of his step.
func eye() -> Vector3:
	var go := clampf(_speed / WALK, 0.0, 1.0)
	var side := Vector3.RIGHT.rotated(Vector3.UP, camera_yaw) * cos(_phase) * 0.012 * go
	return Vector3(0, 1.56 * float(rig.scale) - 0.022 * go * absf(cos(_phase)), 0) + side


func _physics_process(delta: float) -> void:
	_t += delta
	var inp := Vector2.ZERO
	if input_enabled:
		inp = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if auto_move != Vector2.ZERO:
		inp = auto_move
	var running := Captain.breath(Input.is_action_pressed("run") and inp.length() > 0.2 and _speed > 0.4, delta)      # (Stage 1.89: as long as he has breath)
	var dir := Vector3(inp.x, 0, inp.y).rotated(Vector3.UP, camera_yaw)
	var target := dir * (RUN if running else WALK)
	var hv := Vector3(velocity.x, 0, velocity.z).lerp(target, minf(1.0, ACCEL * delta))
	velocity.x = hv.x
	velocity.z = hv.z
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= _gravity * delta
	move_and_slide()
	if is_on_floor() and is_on_wall() and dir.length() > 0.3:
		_step_up(dir.normalized())
	# face the way we walk, animate legs by distance covered
	var flat := Vector3(velocity.x, 0, velocity.z)
	_speed = flat.length()
	if not _seen: rig.node.rotation.y = lerp_angle(rig.node.rotation.y, camera_yaw, minf(1.0, delta * 14.0))
	elif _speed > 0.2:
		rig.node.rotation.y = lerp_angle(rig.node.rotation.y, atan2(-flat.x, -flat.z), minf(1.0, delta * 10.0))
	_phase += CharacterRig.steps(rig, _speed * delta, _speed)
	CharacterRig.on_slope(rig, global_position, delta)
	var amount := clampf(_speed / WALK, 0.0, 1.0)
	CharacterRig.walk_pose(rig, _phase, amount, _t, _speed > WALK + 0.5)
	CharacterRig.face_update(rig, delta, _t)
	Limbs.hold(rig, get_world_3d().direct_space_state, (rig.node as Node3D).global_transform)          # (Stage 2.43)
	CharacterRig.cloth_update(rig)


## Stage 1.78: up onto a doorstep, a kerb or the side of a bottom stair (what a foot is lifted over without a thought).
const STEP := 0.32
func _step_up(dir: Vector3) -> void:
	var t := global_transform
	if test_move(t, Vector3.UP * STEP): return
	t.origin.y += STEP
	var ahead := dir * 0.16
	if test_move(t, ahead): return
	t.origin += ahead
	var hit := KinematicCollision3D.new()
	if test_move(t, Vector3.DOWN * (STEP + 0.05), hit) and hit.get_normal().y > 0.7 and hit.get_travel().y > -STEP + 0.02:
		global_position = t.origin + hit.get_travel()


func facing() -> float:
	return rig.node.rotation.y


func face(angle: float) -> void:
	rig.node.rotation.y = angle
