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
var no_zoom := false             # Stage 2.59: (main.gd) the World Map, a cutscene or a talk is on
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
	var y := look_yaw()
	first_person = on
	cam.near = FP_NEAR if on else (0.12 if on_foot else TP_NEAR)
	if target.crew:
		target.crew.hide_pov(on)
	fp_yaw = y if on_foot else 0.0
	if on_foot and not on: yaw = y
	fp_pitch = -0.05


## Stage 2.38: the captain has left the helm (or come back to it): the camera goes with him.
var on_foot := false
var foot_dist := 6.0
func board(on: bool) -> void:
	if on == on_foot: return
	on_foot = on
	_cur_dist = foot_dist if on else maxf(8.0, minf(dist, 30.0))
	if on:
		pitch = 0.28
		yaw = 0.0
	if not first_person: cam.near = 0.12 if on else TP_NEAR


## Which way he looks, or is looked at, against the ship's head: "forward" for his feet.
func look_yaw() -> float:
	return fp_yaw if first_person else wrapf(yaw + angle_difference(target.heading, _follow), -PI, PI)


func reset_view() -> void:
	fp_yaw = 0.0
	fp_pitch = -0.05
	yaw = 0.0
	pitch = 0.3
	if on_foot: foot_dist = 6.0
	else: dist = 70.0


func _unhandled_input(event: InputEvent) -> void:
	if aiming: return
	if UIKit.modal_open(get_tree()):
		return          # a menu or the port screen is up: its scrolling and dragging aren't for the camera
	if UIKit.wheel_taken(self, event, no_zoom): return
	if first_person:
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:          # (on his feet: MouseLook)
			fp_yaw = wrapf(fp_yaw - event.relative.x * 0.0026, -PI, PI)
			fp_pitch = clampf(fp_pitch - event.relative.y * 0.0026, -1.4, 1.4)
		elif event is InputEventMouseMotion and (event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)):
			fp_yaw = wrapf(fp_yaw - event.relative.x * 0.004, -PI, PI)
			fp_pitch = clampf(fp_pitch - event.relative.y * 0.004, -1.3, 1.3)
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_first_person(false)               # zooming out leaves his eyes
		return
	if event is InputEventMouseMotion and (event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)):
		yaw -= event.relative.x * 0.005
		pitch = clampf(pitch + event.relative.y * 0.004, 0.04, 1.35)
	elif event is InputEventMouseButton and event.pressed:
		if on_foot:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				if foot_dist <= 1.9: set_first_person(true)
				else: foot_dist = maxf(1.8, foot_dist * 0.9)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: foot_dist = minf(60.0, foot_dist * 1.1)
			return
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
	if on_foot and target.crew:
		_follow = target.heading
		var b := _follow + yaw
		var on := target.crew.captain.node as Node3D
		var head: Vector3 = on.global_position + Vector3(0, 1.45, 0)
		_cur_dist = lerpf(_cur_dist, foot_dist, minf(1.0, delta * 5.0))
		var where := head + Vector3(sin(b) * cos(pitch), sin(pitch), cos(b) * cos(pitch)) * _cur_dist
		where.y = maxf(where.y, 1.2)
		var abeam := absf((where - target.global_position).dot(target.left())) - target.beam * 0.42       # (seen from outboard: over her rail, not through it)
		if abeam > 0.0 and not target.crew.walk.aloft(): where.y = maxf(where.y, on.global_position.y + 1.6 + 1.1 * smoothstep(0.0, 1.0, abeam))
		cam.global_position = where
		cam.look_at(head, Vector3.UP)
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
