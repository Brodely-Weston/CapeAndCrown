extends Node3D
## Sea game loop: a new game starts at sea off Lisbon; sail the coast, dock at ports, go ashore in Lisbon.

@onready var ship: Ship = $PlayerShip
@onready var rig := $CameraRig
@onready var terrain := $Terrain
@onready var towns := $Towns
@onready var ocean := $Ocean
@onready var sun: DirectionalLight3D = $Sun
@onready var hud := $HUD
@onready var port_screen := $PortScreen

var _near_port: Dictionary = {}
var _current_port: Dictionary = {}
var _stream_t := 0.0
var _debug := {}
var _frame := 0


func _ready() -> void:
	_setup_input()
	sun.rotation_degrees = Vector3(-46.0, 35.0, 0.0)
	_make_clouds()
	towns.build()
	hud.ship = ship
	ship.ran_aground.connect(func(): hud.message("Ran aground! The hull grinds against the shallows."))
	port_screen.set_sail.connect(_on_set_sail)
	port_screen.ship_selected.connect(_on_ship_selected)
	port_screen.go_ashore.connect(_on_go_ashore)
	RenderingServer.global_shader_parameter_set("cutaway_radius", 0.0)    # the town's see-through cone is off at sea
	RenderingServer.global_shader_parameter_set("daylight", 1.0)
	var lisbon := World.port_by_id(Game.port_id)
	if lisbon.is_empty():
		lisbon = World.port_by_id("lisbon")
	_current_port = lisbon
	_parse_debug_args()
	if _debug.has("ship"):
		ship.configure(_debug.ship)
	elif Game.ship_type != "":
		ship.configure(Game.ship_type)
	ship.dock_at_port(lisbon)
	if _debug.has("pos"):
		var v: PackedStringArray = String(_debug.pos).split(",")
		ship.position = Vector3(float(v[0]), 0, float(v[1]))
		ship.heading = float(v[2]) if v.size() > 2 else ship.heading
	if _debug.has("wind"):
		World.wind_base = ship.heading + float(_debug.wind)
	terrain.update_around(ship.position, true)
	if _debug.has("undock"):
		ship.docked = false
		if _debug.has("sail"):
			ship.sail = int(_debug.sail)
			ship.sail_set = ship.sail / 3.0
		if _debug.has("order"):
			ship.sail = int(_debug.order)
		if _debug.has("row"):
			ship.toggle_oars()
	elif Game.arrival == "from_town" or _debug.has("docked"):
		port_screen.open(lisbon, ship.type_id)
		hud.message("Back aboard, Captain.")
	else:
		_start_at_sea(lisbon)
		hud.message("Welcome aboard, Captain. The year is 1502. Lisbon lies ahead — sail in and press F at the berth to dock.")
	Game.arrival = "at_sea"


## New game: lying a couple of hundred metres off the port, sails furled, bow toward the berth.
func _start_at_sea(p: Dictionary) -> void:
	var ring := Vector2(p.ring[0], p.ring[1])
	var out := Vector2(p.out[0], p.out[1])
	var pos := ring + out * 230.0
	var d := -out
	ship.position = Vector3(pos.x, 0.0, pos.y)
	ship.heading = atan2(-d.x, -d.y)
	ship.rotation = Vector3(0, ship.heading, 0)
	ship.docked = false
	ship.sail = 0
	ship.sail_set = 0.0
	terrain.update_around(ship.position, true)


func _setup_input() -> void:
	var keys := {
		"sail_up": [KEY_W, KEY_UP], "sail_down": [KEY_S, KEY_DOWN],
		"turn_left": [KEY_A, KEY_LEFT], "turn_right": [KEY_D, KEY_RIGHT],
		"interact": [KEY_F], "help": [KEY_H], "camera_reset": [KEY_C], "oars": [KEY_R]
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			for k in keys[action]:
				var ev := InputEventKey.new()
				ev.physical_keycode = k
				InputMap.action_add_event(action, ev)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("help"):
		hud.toggle_help()
	elif event.is_action_pressed("camera_reset"):
		rig.reset_view()
	if port_screen.visible:
		return
	if event.is_action_pressed("sail_up"):
		ship.sail = mini(3, ship.sail + 1)
	elif event.is_action_pressed("sail_down"):
		ship.sail = maxi(0, ship.sail - 1)
	elif event.is_action_pressed("interact") and not _near_port.is_empty():
		_enter_port(_near_port)
	elif event.is_action_pressed("oars"):
		if ship.toggle_oars():
			hud.message("Oars out — row, row!" if ship.rowing else "Oars shipped.")
		elif ship.oar_speed <= 0.0:
			hud.message("This ship has no oars.")


func _process(delta: float) -> void:
	if _debug.has("hold"):
		ship.turn_input = float(_debug.hold)
	elif not _debug.has("steer"):
		ship.turn_input = 0.0 if port_screen.visible else Input.get_axis("turn_right", "turn_left")
	var cam: Camera3D = rig.cam
	ocean.follow(cam.global_position, sun.global_transform.basis.z)
	_stream_t -= delta
	if _stream_t <= 0.0:
		_stream_t = 0.4
		terrain.update_around(ship.position)
	_near_port = {}
	if not ship.docked:
		for p in World.ports:
			if Vector2(p.ring[0], p.ring[1]).distance_to(Vector2(ship.position.x, ship.position.z)) < 70.0:
				_near_port = p
				break
	hud.set_prompt("" if _near_port.is_empty() else "F  —  Dock at %s" % _near_port.name)
	_debug_tick()


func _enter_port(p: Dictionary) -> void:
	_current_port = p
	ship.dock_at_port(p)
	port_screen.open(p, ship.type_id)


func _on_set_sail() -> void:
	ship.docked = false
	ship.sail = 0
	if ship.oar_speed > 0.0:
		hud.message("Cast off. Raise sail with W, or press R to row clear of the harbour.")
	else:
		hud.message("Cast off. Raise sail with W — the crew needs a moment to set it.")


func _on_go_ashore() -> void:
	Game.ship_type = ship.type_id
	Game.port_id = _current_port.id
	Game.travel(Game.TOWN_SCENES[_current_port.id], "Going ashore in %s…" % _current_port.name)


func _on_ship_selected(id: String) -> void:
	ship.configure(id)
	Game.ship_type = id
	ship.dock_at_port(_current_port)
	hud.message("Now commanding: %s%s" % [ship.stats.name, " (stand-in model)" if ship.placeholder else ""])


func _make_clouds() -> void:
	var mat := ToonMaterials.make(Color(1, 1, 1))
	mat.set_shader_parameter("emission", Color(0.32, 0.36, 0.42))
	mat.set_shader_parameter("shade_softness", 0.35)
	var sphere := SphereMesh.new()
	sphere.radial_segments = 12
	sphere.rings = 6
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = sphere
	var rng := RandomNumberGenerator.new()
	rng.seed = 1502
	var xforms := []
	for i in 140:
		var c := Vector3(rng.randf_range(0, 7500), rng.randf_range(420, 620), rng.randf_range(-2700, 3000))
		for j in rng.randi_range(4, 7):
			var r := rng.randf_range(35, 75)
			var b := Basis().scaled(Vector3(r * 1.5, r * 0.6, r))
			xforms.append(Transform3D(b, c + Vector3((j - 3) * 55 + rng.randf_range(-15, 15), rng.randf_range(0, 18), rng.randf_range(-30, 30))))
	mm.instance_count = xforms.size()
	for k in xforms.size():
		mm.set_instance_transform(k, xforms[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


# ---------------------------------------------------------------- developer tools
# Optional command-line flags (after "--") used for automated screenshots, e.g.:
#   godot --path godot -- --undock --sail=3 --cam=2.4,0.25,60 --frames=120 --shot=res://shot.png
func _parse_debug_args() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_debug[kv[0]] = kv[1] if kv.size() > 1 else ""
	if _debug.has("cam"):
		var c: PackedStringArray = String(_debug.cam).split(",")
		rig.yaw = float(c[0]); rig.pitch = float(c[1]); rig.dist = float(c[2])
	if _debug.has("focus"):
		var fo: PackedStringArray = String(_debug.focus).split(",")
		rig.focus_offset = Vector3(float(fo[0]), float(fo[1]), float(fo[2]))
	if _debug.has("storm"):
		World.storm = float(_debug.storm)
	if _debug.has("hidehud"):
		hud.visible = false


func _debug_tick() -> void:
	_frame += 1
	if _debug.has("log") and _frame % 60 == 0:
		print("t=%ds speed=%.1fkn sail_set=%.2f eff=%.2f stamina=%.2f helm=%.2f rudder=%.2f yaw=%.3f hdg=%.1f" % [_frame / 60, ship.speed * 0.5, ship.sail_set, ship.efficiency, ship.stamina, ship.helm, ship.rudder, ship.yaw_rate, rad_to_deg(ship.heading)])
	if _debug.has("roundtrip") and _frame == 30:
		if Game.debug_trips == 0:
			Game.debug_trips = 1
			_on_go_ashore()
		else:
			print("ROUNDTRIP back at sea: docked=%s port_screen=%s type=%s" % [ship.docked, port_screen.visible, ship.type_id])
			get_tree().quit()
	if _debug.has("steer"):
		var f := _frame / 60.0
		ship.turn_input = 1.0 if f > 10.0 and f < 11.0 else 0.0

	if _debug.has("shot") and _frame == int(_debug.get("frames", "90")):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_debug.shot)
		print("SHOT ", _debug.shot, " speed=", ship.speed, " pos=", ship.position)
		get_tree().quit()
