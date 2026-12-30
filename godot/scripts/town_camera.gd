extends Node3D
## Third-person town camera. Drag to orbit, wheel to zoom, C to reset. Outdoors it pulls in so walls
## never come between it and the captain; indoors (roof cut away) it rises to look down into the room.
## Stage 2.38: V (or the wheel, all the way in) sees the town with the captain's own eyes; the mouse then turns his head.

var target: Node3D
var yaw := 0.0
var pitch := 0.42
var dist := 11.0
var indoors := false
var room_height := 8.0       # wall height of the room we're in (camera rises above it)
var _cur_pitch := 0.42
var _cur_dist := 11.0
var _focus := Vector3.ZERO

static var first_person := false     # (kept from one visit to the next)
var busy := false                    # he is talking, asleep, at a counter: the mouse is for the buttons
var fp_pitch := -0.04                # + looks up
var _eye_y := INF
const FP_FOV := 72.0

@onready var cam: Camera3D = $Camera3D
@onready var _fov: float = cam.fov
@onready var _near: float = cam.near


func _ready() -> void:
	MouseLook.on(self, func() -> bool: return first_person and not busy)


func set_first_person(on: bool) -> void:
	first_person = on
	fp_pitch = -0.04
	if target: yaw = target.facing() if on else yaw
	_apply_view()


func _apply_view() -> void:
	cam.fov = FP_FOV if first_person else _fov
	cam.near = 0.05 if first_person else _near
	_eye_y = INF
	if not first_person:
		dist = maxf(dist, 5.0)
		_cur_dist = 1.0
	if target: target.set_seen(not first_person)


func reset_view(facing := 0.0) -> void:
	yaw = facing
	fp_pitch = -0.04
	pitch = 0.42
	dist = 11.0


func _unhandled_input(event: InputEvent) -> void:
	if UIKit.modal_open(get_tree()):
		return          # a menu or the port screen is up: its scrolling and dragging aren't for the camera
	if UIKit.wheel_taken(self, event, busy): return
	if first_person:
		if event is InputEventMouseMotion and not busy and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)):
			yaw = wrapf(yaw - event.relative.x * 0.0026, -PI, PI)
			fp_pitch = clampf(fp_pitch - event.relative.y * 0.0026, -1.35, 1.35)
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN: set_first_person(false)
		return
	if event is InputEventMouseMotion and (event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)):
		yaw -= event.relative.x * 0.005
		pitch = clampf(pitch + event.relative.y * 0.004, 0.05, 1.4)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if dist <= 3.05:
				set_first_person(true)
				return
			dist = maxf(3.0, dist * 0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = minf(45.0, dist * 1.1)


func _process(delta: float) -> void:
	if target == null:
		return
	if first_person:
		var at := target.global_position
		_eye_y = at.y if _eye_y == INF or absf(_eye_y - at.y) > 1.0 else lerpf(_eye_y, at.y, minf(1.0, delta * 14.0))       # (up the steps without a jolt)
		var eye: Vector3 = Vector3(at.x, _eye_y, at.z) + target.eye() + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.07
		cam.global_transform = Transform3D(Basis.from_euler(Vector3(fp_pitch, yaw, 0)), eye)
		_focus = Vector3.ZERO
		return
	var goal := target.global_position + Vector3(0, 1.45, 0)
	_focus = goal if _focus == Vector3.ZERO else _focus.lerp(goal, minf(1.0, delta * 10.0))
	var want_pitch := maxf(pitch, 0.95) if indoors else pitch
	var want_dist := dist
	if indoors:
		# high enough to look over the room's walls with the roof cut away
		want_dist = maxf(clampf(dist, 8.0, 14.0), (minf(room_height, 6.5) + 0.5) / sin(want_pitch))
	_cur_pitch = lerpf(_cur_pitch, want_pitch, minf(1.0, delta * 4.0))
	var cp := cos(_cur_pitch)
	var dir := Vector3(sin(yaw) * cp, sin(_cur_pitch), cos(yaw) * cp)
	var d := want_dist
	if not indoors:
		# keep a clear line of sight to the captain (walls, houses)
		var q := PhysicsRayQueryParameters3D.create(_focus, _focus + dir * (want_dist + 0.5), 1)      # (not the town's unseen edge)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			d = maxf(1.2, _focus.distance_to(hit.position) - 0.5)
	_cur_dist = lerpf(_cur_dist, d, minf(1.0, delta * (12.0 if d < _cur_dist else 3.0)))
	cam.global_position = _focus + dir * _cur_dist
	cam.look_at(_focus, Vector3.UP)
