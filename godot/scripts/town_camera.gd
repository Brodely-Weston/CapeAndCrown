extends Node3D
## Third-person town camera. Drag to orbit, wheel to zoom, C to reset. Outdoors it pulls in so walls
## never come between it and the captain; indoors (roof cut away) it rises to look down into the room.

var target: Node3D
var yaw := 0.0
var pitch := 0.42
var dist := 11.0
var indoors := false
var room_height := 8.0       # wall height of the room we're in (camera rises above it)
var _cur_pitch := 0.42
var _cur_dist := 11.0
var _focus := Vector3.ZERO

@onready var cam: Camera3D = $Camera3D


func reset_view(facing := 0.0) -> void:
	yaw = facing
	pitch = 0.42
	dist = 11.0


func _unhandled_input(event: InputEvent) -> void:
	if UIKit.modal_open(get_tree()):
		return          # a menu or the port screen is up: its scrolling and dragging aren't for the camera
	if event is InputEventMouseMotion and (event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)):
		yaw -= event.relative.x * 0.005
		pitch = clampf(pitch + event.relative.y * 0.004, 0.05, 1.4)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist = maxf(3.0, dist * 0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = minf(45.0, dist * 1.1)


func _process(delta: float) -> void:
	if target == null:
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
