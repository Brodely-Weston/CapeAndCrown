extends Node3D
## Third-person orbit camera that follows the ship. Drag with the mouse to orbit, wheel to zoom,
## C to reset. Keeps itself above water and terrain.
## Stage 1.28: V switches to the captain's own eyes (first person). Dragging then turns his head, independent of
## the ship's course; he stands on the deck and rides her roll and pitch (eased a little, as one's balance does).

@export var target_path: NodePath
var target: Ship
var yaw := 0.0
var pitch := 0.3
var dist := 70.0
var _cur_dist := 70.0
var _follow := 0.0
var focus_offset := Vector3(0, 7, 0)   # point on the ship to look at (ship-local)
var first_person := false
var aiming := false                     # the guns have the mouse (scripts/battle_view.gd)
var fp_yaw := 0.0                       # head turned from the bow (radians, + to port)
var fp_pitch := 0.0                     # + looks up
const FP_NEAR := 0.06
const TP_NEAR := 0.5

@onready var cam: Camera3D = $Camera3D


func _ready() -> void:
	target = get_node(target_path) as Ship
	_follow = target.heading


## Stage 1.71: the camera at its place behind the ship at once (as a scene opens: it had spent its first frame at the
## middle of the map, where the towns' streaming took it at its word and freed the ones just built).
func snap() -> void:
	_follow = target.heading
	_cur_dist = dist
	_process(0.0)


func set_first_person(on: bool) -> void:
	first_person = on
	cam.near = FP_NEAR if on else TP_NEAR
	if target.crew:
		target.crew.hide_pov(on)
	fp_yaw = 0.0
	fp_pitch = -0.05


func reset_view() -> void:
	fp_yaw = 0.0
	fp_pitch = -0.05
	yaw = 0.0
	pitch = 0.3
	dist = 70.0


func _unhandled_input(event: InputEvent) -> void:
	if aiming: return
	if UIKit.modal_open(get_tree()):
		return          # a menu or the port screen is up: its scrolling and dragging aren't for the camera
	if first_person:
		if event is InputEventMouseMotion and (event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)):
			fp_yaw = wrapf(fp_yaw - event.relative.x * 0.004, -PI, PI)
			fp_pitch = clampf(fp_pitch - event.relative.y * 0.004, -1.3, 1.3)
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_first_person(false)               # zooming out leaves his eyes
		return
	if event is InputEventMouseMotion and (event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)):
		yaw -= event.relative.x * 0.005
		pitch = clampf(pitch + event.relative.y * 0.004, 0.04, 1.35)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if dist <= 8.0:
				set_first_person(true)            # zooming all the way in puts you in his eyes
				return
			dist = maxf(8.0, dist * 0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = minf(450.0, dist * 1.1)


func _process(delta: float) -> void:
	if target == null:
		return
	if first_person and target.crew:
		cam.global_position = target.crew.eye_position()
		# his head turns where you look; his body goes with the ship, his balance takes out some of her motion
		var sr: Vector3 = target.rotation
		cam.global_basis = Basis.from_euler(Vector3(sr.x * 0.55 + fp_pitch, target.heading + fp_yaw, sr.z * 0.55))
		_follow = target.heading
		return
	_follow = lerp_angle(_follow, target.heading, minf(1.0, delta * 1.5))
	var a := _follow + yaw
	var focus := target.global_position + Basis(Vector3.UP, target.heading) * focus_offset
	var cp := cos(pitch)
	var d := dist
	while d > 8.0 and World.height_at(focus.x + sin(a) * d * cp, focus.z + cos(a) * d * cp) > focus.y + sin(pitch) * d - 4.0:
		d *= 0.9
	_cur_dist = lerpf(_cur_dist, d, minf(1.0, delta * 3.0))
	var pos := focus + Vector3(sin(a) * _cur_dist * cp, sin(pitch) * _cur_dist, cos(a) * _cur_dist * cp)
	pos.y = maxf(pos.y, maxf(World.height_at(pos.x, pos.z), 0.0) + 2.5)
	cam.global_position = pos
	cam.look_at(focus, Vector3.UP)
