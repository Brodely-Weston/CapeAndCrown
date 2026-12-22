extends Node3D
## Lisbon's Ribeira district on foot. The town model (assets/towns/lisbon.glb, built by
## tools/blender/build_lisbon.py) is one seamless space: every building and townhouse is entered through an
## open doorway; its roof (and any storey above you) is cut away while you're inside. The clock runs —
## a day lasts 24 real minutes — with lanterns at night and townsfolk who follow their daily round.

const TOWN_GLB := preload("res://assets/towns/lisbon.glb")
const WATER_SHADER := preload("res://shaders/town_water.gdshader")
const Z := 1.2        # street level
const SH := 3.4       # storey height

## Per building: sign text, short map label, keeper title and what they say for now.
const BUILDINGS := {
	"Palace": {"sign": "Paço da Ribeira", "name": "Royal Palace", "map": "Palace", "keeper": "Royal Chamberlain",
		"line": "His Majesty King Manuel receives captains who return with news of distant shores. Come back when you have discoveries to report."},
	"Shipyard": {"sign": "Ribeira das Naus", "name": "Royal Shipyard", "map": "Shipyard", "keeper": "Master Shipwright",
		"line": "Every nau bound for the Indies is laid down on these slips. Buying, repairing and refitting ships will be done here."},
	"Guild": {"sign": "Casa da Índia", "name": "Trade House (Casa da Índia)", "map": "Trade", "keeper": "Factor of the Casa",
		"line": "All the pepper of the Indies passes through this house. Trade contracts and commissions will be offered at this desk."},
	"Market": {"sign": "Market", "name": "Market Hall", "map": "Market", "keeper": "Market Trader",
		"line": "Salt! Salted fish! Pepper and fine cloth! Buying and selling cargo opens here in the next stage, Captain."},
	"Tavern": {"sign": "Tavern", "name": "Tavern — The Anchor & Lantern", "map": "Tavern", "keeper": "Tavern Keeper",
		"line": "Sailors drink here between voyages. Soon you'll hire crew, meet officers and hear rumours at this counter."},
	"Inn": {"sign": "Inn", "name": "Inn", "map": "Inn", "keeper": "Innkeeper",
		"line": "A bed for the night, Captain? Resting and saving your voyage will be handled here."},
	"Church": {"sign": "Sé de Lisboa", "name": "Lisbon Cathedral (Sé)", "map": "Sé", "keeper": "Priest",
		"line": "Mariners light a candle here before sailing for the open sea. May God grant you fair winds."},
	"Outfitter": {"sign": "Outfitter", "name": "Outfitter", "map": "Shop", "keeper": "Outfitter",
		"line": "Charts, compasses, quadrants and lanterns — equipment for your voyages will be sold here."},
	"Bank": {"sign": "Money Changer", "name": "Money Changer", "map": "Bank", "keeper": "Money Changer",
		"line": "Cruzados, ducats, dobras — I'll hold your coin safely. Banking opens in a later stage."},
}
const NO_OUTLINE := ["Ground", "Water", "Quay", "Pier", "Backdrop", "CityWall"]


@onready var player: CharacterBody3D = $Player
@onready var cam_rig := $CameraRig
@onready var hud := $HUD
@onready var sun: DirectionalLight3D = $Sun
@onready var env: Environment = $WorldEnvironment.environment

var town: Node3D
var folk: Townsfolk
var zones: Array = []          # {key, node, roofs, levels: [{node, level}], floors, home}
var ships: Array = []          # {node, phase}
var ship: Node3D
var exit_zone: Node3D
var lamps: Array[OmniLight3D] = []
var room_lights: Array[OmniLight3D] = []
var _inside := ""
var _level := 0
var _near: Dictionary = {}
var _near_is_keeper := false
var _at_exit := false
var _t := 0.0
var _sky_t := 0.0
var _flashing := false
var fx: WeatherFX
var shores: Node3D
var _water_mats: Array = []
var _debug := {}
var _frame := 0
var _leaving := false
var pause: CanvasLayer


func _ready() -> void:
	Merchants.player = null
	Game.at_sea = false
	_parse_debug_args()
	_setup_input()
	town = TOWN_GLB.instantiate()
	add_child(town)
	_prepare_model()
	_edge_walls()
	_moor_ships()
	_signs_and_lights()
	var spawn := town.find_child("Spawn_Pier", true, false) as Node3D
	player.global_position = spawn.global_position + Vector3(0, 0.1, 0)
	player.face(spawn.global_rotation.y)
	cam_rig.target = player
	cam_rig.reset_view(spawn.global_rotation.y)
	var nav := _bake_navigation()
	folk = Townsfolk.new()
	add_child(folk)
	var keeper_titles := {}
	for k in BUILDINGS:
		keeper_titles[k] = BUILDINGS[k].keeper
	folk.setup(town, nav, keeper_titles, Game.minutes)
	if _debug.has("walkfast"):
		folk.speed_mul = float(_debug.walkfast)
	var port := World.port_by_id(Game.port_id if Game.port_id != "" else "lisbon")
	var port_pos := Vector2(port.dock[0], port.dock[1]) if port.has("dock") else Weather.focus
	Weather.focus = port_pos
	fx = WeatherFX.new()
	add_child(fx)
	fx.setup(cam_rig.cam, true, port_pos)
	shores = preload("res://scripts/region_audio.gd").new()           # Stage 1.72: the harbour, gulls and bells
	shores.name = "RegionAudio"
	shores.camera = cam_rig.cam
	shores.ashore = true
	shores.port = port if port.has("dock") else World.port_by_id("lisbon")
	add_child(shores)
	if _debug.has("weather"):
		Weather.force(int(_debug.weather))
	hud.banner("Lisbon")
	if Game.arrival == "start" and not _debug.has("hidehud"):
		# a new game begins ashore in Lisbon, beside your ship
		hud.show_dialog("Lisbon, 1502", "Your %s lies alongside the middle pier. Explore the town, then walk to the end of the pier and press F to board her and put to sea." % String(World.ships[Game.ship_type if Game.ship_type != "" else "barca"].name).to_lower())
	if Game.arrival == "load" and Game.pending_load.has("pos"):
		var lp: Array = Game.pending_load.pos
		player.global_position = Vector3(float(lp[0]), float(lp[1]), float(lp[2]))
		player.face(float(Game.pending_load.get("facing", 0.0)))
		cam_rig.reset_view(player.facing())
		if OS.has_environment("TW_PROFILE"):
			print("TOWNLOAD at ", player.global_position, " facing ", player.facing())
			if OS.has_environment("TW_QUIT_ON_LOAD"):
				get_tree().quit.call_deferred()
	Game.arrival = "in_town"
	Game.pending_load = {}
	pause = preload("res://scripts/ui/pause_menu.gd").new()
	pause.host = self
	add_child(pause)
	Settings.changed.connect(_apply_settings)
	_apply_settings()
	Economy.wages_paid.connect(func(paid: int, owed: float):
		hud.banner(("Payday: %d ducats in wages." % paid) if owed <= 0.0 else "Payday: %d ducats owed to the crew!" % int(owed)))
	_apply_debug_positions()
	_apply_time(true)


func _setup_input() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"run": [KEY_SHIFT], "interact": [KEY_F], "help": [KEY_H], "camera_reset": [KEY_C], "cancel": [KEY_ESCAPE]
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			for k in keys[action]:
				var ev := InputEventKey.new()
				ev.physical_keycode = k
				InputMap.action_add_event(action, ev)


# ------------------------------------------------------------------ building the town
func _prepare_model() -> void:
	ToonMaterials.apply(town)
	for mi: MeshInstance3D in town.find_children("*", "MeshInstance3D", true, false):
		var nm := String(mi.name)
		if nm == "Water":
			var wm := ShaderMaterial.new()
			wm.shader = WATER_SHADER
			wm.set_shader_parameter("normal_tex", load("res://assets/textures/ocean_normal.png"))
			mi.material_override = wm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_water_mats.append(wm)
			continue
		for prefix in NO_OUTLINE:
			if nm.begins_with(prefix):
				for i in mi.mesh.get_surface_count():
					var m := mi.get_surface_override_material(i)
					if m and m.next_pass:
						m = m.duplicate()
						m.next_pass = null
						mi.set_surface_override_material(i, m)
		if nm.contains("_Ramp"):
			mi.create_trimesh_collision()        # walkable slope under the stair steps
			mi.visible = false
		elif nm.begins_with("Backdrop"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif not (nm.contains("_Roof") or nm.contains("Stairs")):
			mi.create_trimesh_collision()
	# rooms: roofs and upper storeys cut away while you're inside
	for z: Node3D in town.find_children("*_Zone", "", true, false):
		var key := String(z.name).trim_suffix("_Zone")
		var roofs: Array = []
		for mi: MeshInstance3D in town.find_children(key + "_Roof*", "MeshInstance3D", true, false):
			roofs.append(mi)
		var lv: Array = []
		var floors := 1
		for mi: MeshInstance3D in town.find_children(key + "_Level*", "MeshInstance3D", true, false):
			var n := int(String(mi.name).substr(key.length() + 6, 1))
			lv.append({"node": mi, "level": n})
			floors = maxi(floors, n + 1)
		var home := key.begins_with("Home")
		zones.append({"key": key, "node": z, "roofs": roofs, "levels": lv, "floors": floors, "home": home})
		var b := z.global_transform.basis
		var c := z.global_position
		var hx := absf(b.x.x) + absf(b.z.x)
		var hz := absf(b.x.z) + absf(b.z.z)
		hud.minimap.rects.append({"rect": Rect2(c.x - hx - 0.5, c.z - hz - 0.5, hx * 2 + 1, hz * 2 + 1),
			"color": Color(0.66, 0.60, 0.52) if home else Color(0.78, 0.45, 0.30), "label": "" if home else BUILDINGS.get(key, {}).get("map", "")})
	for r in [Rect2(-63, 65, 6, 60), Rect2(7, 65, 6, 60)]:
		hud.minimap.rects.append({"rect": r, "color": Color(0.55, 0.40, 0.25), "label": ""})
	hud.minimap.rects.append({"rect": Rect2(50, 65, 8, 76), "color": Color(0.62, 0.60, 0.56), "label": ""})
	hud.minimap.rects.append({"rect": Rect2(-49, 8, 88, 48), "color": Color(0.92, 0.89, 0.80), "label": ""})
	exit_zone = town.find_child("Exit_Pier", true, false)


## Invisible railings along the quay, the piers and the mole (from Edge_<n>_A/B markers).
func _edge_walls() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var k := 0
	while true:
		var a := town.find_child("Edge_%d_A" % k, true, false) as Node3D
		var b := town.find_child("Edge_%d_B" % k, true, false) as Node3D
		if a == null or b == null:
			break
		var pa := a.global_position
		var pb := b.global_position
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(Vector2(pb.x - pa.x, pb.z - pa.z).length() + 0.4, 4.0, 0.4)
		shape.shape = box
		shape.position = Vector3((pa.x + pb.x) * 0.5, Z + 1.8, (pa.z + pb.z) * 0.5)
		shape.rotation.y = -atan2(pb.z - pa.z, pb.x - pa.x)
		body.add_child(shape)
		k += 1


func _ship_model(type_id: String) -> Node3D:
	var s := (load(Ship.model_path(type_id)) as PackedScene).instantiate() as Node3D
	add_child(s)
	ToonMaterials.apply(s)
	for sail: Node3D in s.find_children("Sail_*", "", true, false):
		sail.scale.y = 0.12        # furled
	for sh: Node3D in s.find_children("Shrouds_*", "", true, false):
		sh.visible = true
	for oar: Node3D in s.find_children("Oar_*", "", true, false):
		# oars run in alongside the gunwale, blades aft, so they clear the pier
		var g := oar.find_child("OarGrip_*", false, false) as Node3D
		var side := -1.0 if String(oar.name).begins_with("Oar_L") else 1.0
		oar.rotation = Vector3(0.0, oar.rotation.y - side * PI * 0.5, (atan2(g.position.y, -g.position.x) if g else 0.3))
	var ropes := ShipRopes.new()
	s.add_child(ropes)
	ropes.setup(s, true)
	return s


## The player's ship alongside the middle pier, and the other ships in port.
func _moor_ships() -> void:
	var berth := town.find_child("Ship_Berth", true, false) as Node3D
	var type_id := Game.ship_type if Game.ship_type != "" else "barca"
	var st: Dictionary = World.ships.get(type_id, World.ships.lightCaravel)
	ship = _ship_model(type_id)
	ship.position = Vector3(berth.global_position.x + 1.1 + float(st.beam) * 0.5, -0.3, berth.global_position.z + float(st.length) * 0.5)
	ship.rotation.y = PI
	ships.append({"node": ship, "phase": 0.0, "y": -0.3})
	for m: Node3D in town.find_children("Moor_*", "", true, false):
		var tid := String(m.name).get_slice("_", 2)
		var s := _ship_model(tid)
		s.position = Vector3(m.global_position.x, -0.3, m.global_position.z)
		s.rotation.y = m.global_rotation.y
		ships.append({"node": s, "phase": randf() * TAU, "y": -0.3})


func _signs_and_lights() -> void:
	for key in BUILDINGS:
		var s := town.find_child(key + "_Sign", true, false) as Node3D
		var z := town.find_child(key + "_Zone", true, false) as Node3D
		if s == null or z == null:
			continue
		var out := s.global_position - z.global_position
		out.y = 0.0
		out = Vector3(signf(out.x), 0, 0) if absf(out.x) > absf(out.z) else Vector3(0, 0, signf(out.z))
		var l := Label3D.new()
		l.text = BUILDINGS[key].sign
		l.font_size = 72
		l.outline_size = 16
		l.pixel_size = 0.016
		l.modulate = Color(1, 0.96, 0.85)
		l.outline_modulate = Color(0.25, 0.14, 0.06)
		l.visibility_range_end = 140.0
		l.double_sided = false
		add_child(l)
		l.global_position = s.global_position - out * 0.85
		l.global_basis = Basis.looking_at(-out, Vector3.UP)
	for n: Node3D in town.find_children("*_Light_*", "", true, false):
		var o := OmniLight3D.new()
		var home := String(n.name).begins_with("Home")
		o.light_color = Color(1.0, 0.78, 0.52)
		o.omni_range = 7.0 if home else 15.0
		o.omni_attenuation = 1.2
		o.set_meta("base", 0.9 if home else 1.3)
		add_child(o)
		o.global_position = n.global_position
		room_lights.append(o)
	for n: Node3D in town.find_children("Lamp_*", "", true, false):
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.74, 0.42)
		o.omni_range = 8.0
		o.omni_attenuation = 1.5
		add_child(o)
		o.global_position = n.global_position
		lamps.append(o)


## Walkable areas for the townsfolk, baked from the town's collision (doors, stairs and railings included).
func _bake_navigation() -> RID:
	var t0 := Time.get_ticks_msec()
	var region := NavigationRegion3D.new()
	add_child(region)
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, 0.25)
	NavigationServer3D.map_set_cell_height(map, 0.2)
	var nm := NavigationMesh.new()
	nm.cell_size = 0.25
	nm.cell_height = 0.2
	nm.agent_radius = 0.25
	nm.agent_height = 1.6
	nm.agent_max_climb = 0.4
	nm.agent_max_slope = 40.0
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.filter_baking_aabb = AABB(Vector3(-118, 0.5, -90), Vector3(236, 12.5, 233))
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, self)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	region.navigation_mesh = nm
	if _debug.has("log"):
		print("navmesh baked in %d ms, %d polygons" % [Time.get_ticks_msec() - t0, nm.get_polygon_count()])
	return map


# ------------------------------------------------------------------ day and night
## Day/night from the shared game clock and the weather over this port (the same Weather the sea uses).
func _apply_time(force := false) -> void:
	var w := Weather.local
	var gloom := Weather.gloom(w)
	_sky_t -= 1.0
	var flashing := fx.flash > 0.01
	var sky_now := force or _sky_t <= 0.0 or flashing != _flashing
	if sky_now:
		_sky_t = 30.0                                                    # the sky is re-rendered only every ~30 frames
	_flashing = flashing
	var L := SkyCycle.apply(sun, env, Game.minutes, gloom, fx.flash, sky_now)
	var day: float = L.day
	fx.day = day
	for wm: ShaderMaterial in _water_mats:
		wm.set_shader_parameter("chop", Weather.sea_state(w))
	env.fog_density = 0.0005 * (1.0 + 6.0 * Weather.rain_amount(w) + 1.5 * gloom)
	var night := clampf(1.0 - day + gloom * 0.35, 0.0, 1.0)
	for l in lamps:
		l.light_energy = night * 1.7
		l.visible = night > 0.05
	for l in room_lights:
		l.light_energy = float(l.get_meta("base")) * (0.7 + night * 0.9)


# ------------------------------------------------------------------ play
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("help"):
		hud.toggle_help()
	elif event.is_action_pressed("camera_reset"):
		cam_rig.reset_view(player.facing())
	elif event.is_action_pressed("cancel") and hud.dialog_open():
		hud.hide_dialog()
	elif event.is_action_pressed("cancel"):
		pause.toggle()
	elif event.is_action_pressed("interact"):
		_interact()


func save_state() -> Dictionary:
	var p := player.global_position
	return {"scene": "town", "pos": [p.x, p.y, p.z], "facing": player.facing()}


func save_label() -> String:
	return "Ashore in %s" % World.port_by_id(Game.port_id).get("name", "Lisbon")


func notify(text: String) -> void:
	hud.banner(text)


func _apply_settings() -> void:
	Settings.apply_lighting(env, sun, 100.0)


func _interact() -> void:
	if hud.dialog_open():
		hud.hide_dialog()
	elif not _near.is_empty():
		folk.talk(_near)
		if _near_is_keeper:
			hud.show_dialog("%s — %s" % [_near.name, _near.title], BUILDINGS[_near.key].line)
		else:
			hud.show_dialog("%s — %s" % [_near.name, _near.title], folk.line(_near, Game.minutes))
	elif _at_exit and not _leaving:
		_leaving = true
		Game.port_id = "lisbon"
		Game.arrival = "from_town"
		Game.travel("res://scenes/main.tscn", "Returning to your ship…")


func _process(delta: float) -> void:
	_t += delta
	player.camera_yaw = cam_rig.yaw
	player.input_enabled = not hud.dialog_open() and not _leaving
	var p: Vector3 = player.global_position
	# which room are we in, and on which storey?
	var inside := ""
	var zone: Dictionary = {}
	for z in zones:
		var local: Vector3 = (z.node as Node3D).global_transform.affine_inverse() * (p + Vector3(0, 1.0, 0))
		if absf(local.x) <= 1.0 and absf(local.z) <= 1.0 and absf(local.y) <= 1.0:
			inside = z.key
			zone = z
			break
	var level := 0
	if not zone.is_empty():
		level = clampi(int(floor((p.y - Z + 0.9) / SH)), 0, int(zone.floors) - 1)
	if inside != _inside or level != _level:
		for z in zones:
			var here: bool = z.key == inside
			for r: GeometryInstance3D in z.roofs:
				r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if here else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			for lv in z.levels:
				var hidden: bool = here and int(lv.level) > level
				(lv.node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if hidden else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if inside != _inside and inside != "":
			if zone.home:
				hud.banner(folk.home_label(inside))
			elif inside in BUILDINGS:
				var open: bool = folk.keeper_present(inside) or inside == "Market" or inside == "Shipyard"
				hud.banner(BUILDINGS[inside].name if open else "%s  ·  closed for now" % BUILDINGS[inside].name)
		_inside = inside
		_level = level
	cam_rig.indoors = inside != ""
	if inside != "":
		var zn: Node3D = zone.node
		cam_rig.room_height = zn.global_position.y + zn.global_transform.basis.y.length() - p.y
	# the cutaway cone keeps walls from hiding the captain indoors
	var cam_pos: Vector3 = cam_rig.cam.global_position
	RenderingServer.global_shader_parameter_set("cutaway_center", p + Vector3(0, 1.45, 0))
	RenderingServer.global_shader_parameter_set("cutaway_camera", cam_pos)
	RenderingServer.global_shader_parameter_set("cutaway_radius", 2.4 if inside != "" else 0.0)
	# townsfolk, someone to talk to, the way back to the ship
	folk.update(delta, Game.minutes, p)
	_near = folk.nearest(p, 2.4)
	_near_is_keeper = not _near.is_empty() and _near.role == "keeper" and _near.act == "work" and _near.arrived
	if _near.is_empty():
		# shopkeepers stand behind counters: allow a longer reach to them
		for q in folk.people:
			if q.role == "keeper" and q.act == "work" and q.arrived and (q.node as Node3D).global_position.distance_to(p) < 3.6:
				_near = q
				_near_is_keeper = true
				break
	var el: Vector3 = exit_zone.global_transform.affine_inverse() * p
	_at_exit = absf(el.x) <= 1.0 and absf(el.z) <= 1.0
	if not _near.is_empty():
		hud.set_prompt("F  —  Talk to %s (%s)" % [_near.name, _near.title])
	elif _at_exit:
		hud.set_prompt("F  —  Board your ship")
	else:
		hud.set_prompt("")
	hud.set_place("Lisbon", "Ribeira district  ·  %s  ·  %s  %s  ·  %s" % [Game.date_text(), Game.clock_text(), Game.period(), Weather.kind_name(Weather.local)])
	fx.indoors = inside != ""
	shores.indoors = inside != ""
	hud.minimap.player_pos = Vector2(p.x, p.z)
	hud.minimap.player_dir = player.facing()
	for s in ships:
		var n: Node3D = s.node
		n.position.y = float(s.y) + sin(_t * 0.7 + float(s.phase)) * 0.06
		n.rotation.z = sin(_t * 0.55 + float(s.phase)) * 0.012
	_apply_time()
	_debug_tick()


# ------------------------------------------------------------------ developer tools
#   godot --path godot res://scenes/town.tscn -- --at=-81,-40 --cam=0.6,0.9,12 --time=21:30 --frames=90 --shot=res://shot.png
# --at uses the Blender town plan (x east, y north)[, height]; --walk=x,y holds the move keys; --face=deg;
# --time=HH:MM sets the clock; --timescale=N speeds it up.
func _parse_debug_args() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_debug[kv[0]] = kv[1] if kv.size() > 1 else ""
	if _debug.has("time"):
		var hm: PackedStringArray = String(_debug.time).split(":")
		Game.minutes = float(hm[0]) * 60.0 + (float(hm[1]) if hm.size() > 1 else 0.0)
	if _debug.has("timescale"):
		Game.time_scale = float(_debug.timescale)


func _apply_debug_positions() -> void:
	if _debug.has("at"):
		var v: PackedStringArray = String(_debug.at).split(",")
		player.global_position = Vector3(float(v[0]), (float(v[2]) if v.size() > 2 else Z) + 0.1, -float(v[1]))
	if _debug.has("face"):
		player.face(deg_to_rad(float(_debug.face)))
	if _debug.has("cam"):
		var c: PackedStringArray = String(_debug.cam).split(",")
		cam_rig.yaw = float(c[0]); cam_rig.pitch = float(c[1]); cam_rig.dist = float(c[2])
	if _debug.has("walk"):
		var w: PackedStringArray = String(_debug.walk).split(",")
		player.auto_move = Vector2(float(w[0]), float(w[1]))
	if _debug.has("hidehud"):
		hud.visible = false
	if _debug.has("zones"):
		for z in zones:
			if int(z.floors) > 2:
				print("ZONE3 %s at %s" % [z.key, (z.node as Node3D).global_position])
	if _debug.has("kids"):
		for q in folk.people:
			if q.role == "child":
				var qp: Vector3 = (q.node as Node3D).global_position
				var meshes: Array = (q.node as Node3D).find_children("*", "MeshInstance3D", true, false)
				var vis := 0
				for mi in meshes:
					if (mi as MeshInstance3D).is_visible_in_tree(): vis += 1
				print("  node %s visible=%s scale=%s basis=%s meshes=%d visible=%d" % [q.node.name, q.node.visible, q.node.scale, q.node.global_transform.basis, meshes.size(), vis])
				print("KID %s %s at (%.1f, %.1f) plan, target (%.1f, %.1f) arrived=%s" % [q.name, q.act, qp.x, -qp.z, q.target.pos.x, -q.target.pos.z, q.arrived])
	if _debug.has("who"):
		for q in folk.people:
			if q.home == _debug.who:
				print("RESIDENT %s (%s) act=%s at %s bed %s" % [q.name, q.title, q.act, (q.node as Node3D).global_position, q.bed.pos])


func _debug_tick() -> void:
	_frame += 1
	if _debug.has("log") and _frame % 60 == 0:
		var p: Vector3 = player.global_position
		var walking := 0
		var acts := {}
		for q in folk.people:
			acts[q.act] = acts.get(q.act, 0) + 1
			if not q.arrived: walking += 1
			elif q.act == "sleep" and (q.node as Node3D).global_position.distance_to(q.bed.pos) > 0.1: walking += 1000
		print("%s pos=(%.1f, %.2f, %.1f) inside=%s L%d floor=%s | people %s walking=%d trips=%d stuck=%d" % [Game.clock_text(), p.x, p.y, -p.z, _inside, _level, player.is_on_floor(), acts, walking, folk.trips, folk.teleports])
	if _debug.has("talkshot") and _frame == int(_debug.get("frames", "90")) - 5:
		_interact()
	if _debug.has("roundtrip") and _frame == 60:
		print("ROUNDTRIP in town: people=%d ships=%d ship=%s" % [folk.people.size(), ships.size(), Game.ship_type])
		player.global_position = exit_zone.global_position + Vector3(0, 0.1, 0)
		hud.hide_dialog()
	if _debug.has("roundtrip") and _frame == 62:
		_interact()
	if _debug.has("shot") and _frame == int(_debug.get("frames", "90")):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_debug.shot)
		print("SHOT ", _debug.shot)
		get_tree().quit()
	if _debug.has("quit") and _frame >= int(_debug.quit):
		if _debug.has("log"):
			for q in folk.people:
				if not q.arrived:
					var qp: Vector3 = (q.node as Node3D).global_position
					print("  still walking: %s %s at (%.1f,%.2f,%.1f) -> (%.1f,%.2f,%.1f) step %d/%d" % [q.name, q.act, qp.x, qp.y, -qp.z, q.target.pos.x, q.target.pos.y, -q.target.pos.z, q.pi, q.path.size()])
		get_tree().quit()
