extends Node3D
## Lisbon's Ribeira district on foot. The town model (assets/towns/lisbon.glb, built by
## tools/blender/build_lisbon.py) is one seamless space: every building is entered through an open
## doorway, and its roof is cut away while you're inside. Townsfolk, keepers and the moored ship are
## added here from marker empties in the model.

const TOWN_GLB := preload("res://assets/towns/lisbon.glb")
const SHIP_GLB := preload("res://assets/models/caravel.glb")
const WATER_SHADER := preload("res://shaders/town_water.gdshader")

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
const HOUSE_TINTS := [Color(1, 1, 1), Color(1, 0.94, 0.82), Color(0.98, 0.86, 0.78), Color(0.92, 0.95, 1.0), Color(1, 0.97, 0.88)]
const NO_OUTLINE := ["Ground", "Water", "Quay", "Pier", "Backdrop", "CityWall"]

@onready var player: CharacterBody3D = $Player
@onready var cam_rig := $CameraRig
@onready var hud := $HUD
@onready var sun: DirectionalLight3D = $Sun

var town: Node3D
var zones: Array = []        # {key, node, roofs: [GeometryInstance3D]}
var keepers: Array = []      # {key, rig, home_yaw}
var idlers: Array = []       # seated / standing / working townsfolk
var walkers: Array = []
var ship: Node3D
var exit_zone: Node3D
var _inside := ""
var _near_keeper: Dictionary = {}
var _at_exit := false
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _debug := {}
var _frame := 0
var _leaving := false


func _ready() -> void:
	_rng.seed = 1502
	_setup_input()
	sun.rotation_degrees = Vector3(-50.0, 35.0, 0.0)
	town = TOWN_GLB.instantiate()
	add_child(town)
	_prepare_model()
	_place_houses()
	_edge_walls()
	_moor_ship()
	_populate()
	_signs_and_lights()
	var spawn := town.find_child("Spawn_Pier", true, false) as Node3D
	player.global_position = spawn.global_position + Vector3(0, 0.1, 0)
	player.face(spawn.global_rotation.y)
	cam_rig.target = player
	cam_rig.reset_view(spawn.global_rotation.y)
	hud.set_place("Lisbon", "Ribeira district  ·  1502")
	hud.banner("Lisbon")
	_parse_debug_args()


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
			continue
		for prefix in NO_OUTLINE:
			if nm.begins_with(prefix):
				for i in mi.mesh.get_surface_count():
					var m := mi.get_surface_override_material(i)
					if m and m.next_pass:
						m = m.duplicate()
						m.next_pass = null
						mi.set_surface_override_material(i, m)
		if nm.begins_with("Backdrop"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif not nm.contains("_Roof"):
			mi.create_trimesh_collision()
	# building zones and their roofs
	for key in BUILDINGS:
		var z := town.find_child(key + "_Zone", true, false) as Node3D
		if z == null:
			continue
		var roofs: Array = []
		for mi: MeshInstance3D in town.find_children(key + "_Roof*", "MeshInstance3D", true, false):
			roofs.append(mi)
		zones.append({"key": key, "node": z, "roofs": roofs})
		var b := z.global_transform.basis
		var c := z.global_position
		var hx := b.x.length()
		var hz := b.z.length()
		hud.minimap.rects.append({"rect": Rect2(c.x - hx, c.z - hz, hx * 2, hz * 2), "color": Color(0.78, 0.45, 0.30), "label": BUILDINGS[key].map})
	hud.minimap.rects.append({"rect": Rect2(7, 65, 6, 45), "color": Color(0.55, 0.40, 0.25), "label": ""})
	hud.minimap.rects.append({"rect": Rect2(-49, 8, 88, 48), "color": Color(0.92, 0.89, 0.80), "label": ""})
	exit_zone = town.find_child("Exit_Pier", true, false)


## Filler houses from props.glb at the Fill_<Prop>_<n> markers, with box collision.
func _place_houses() -> void:
	var groups := {}
	var tints := {}
	var body := StaticBody3D.new()
	add_child(body)
	for n: Node3D in town.find_children("Fill_*", "", true, false):
		var parts := String(n.name).split("_")
		var prop := "_".join(parts.slice(1, parts.size() - 1))
		if Props.mesh(prop) == null:
			continue
		var xf := n.global_transform.orthonormalized() * Props.local_transform(prop)
		if not groups.has(prop):
			groups[prop] = []
			tints[prop] = []
		groups[prop].append(xf)
		tints[prop].append((HOUSE_TINTS[_rng.randi() % HOUSE_TINTS.size()] as Color).srgb_to_linear())
		var aabb := Props.mesh(prop).get_aabb()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(aabb.size.x - 0.9, aabb.size.y, aabb.size.z - 0.9)    # ignore the roof overhang
		shape.shape = box
		shape.transform = xf * Transform3D(Basis(), aabb.get_center())
		body.add_child(shape)
		var c := xf * aabb.get_center()
		var corners := [xf * aabb.position, xf * (aabb.position + Vector3(aabb.size.x, 0, aabb.size.z))]
		var r := Rect2(Vector2(corners[0].x, corners[0].z), Vector2.ZERO).expand(Vector2(corners[1].x, corners[1].z))
		hud.minimap.rects.append({"rect": r.grow(-0.4), "color": Color(0.66, 0.60, 0.52), "label": ""})
	for prop in groups:
		add_child(Props.multimesh(prop, groups[prop], tints[prop]))


## Invisible railings: the quay edge, both sides and the end of the pier, and the open corners by the river.
func _edge_walls() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var segs := [
		[Vector2(-116, 65.2), Vector2(7.0, 65.2)], [Vector2(13.0, 65.2), Vector2(116, 65.2)],
		[Vector2(6.8, 65.2), Vector2(6.8, 110.2)], [Vector2(13.2, 65.2), Vector2(13.2, 110.2)], [Vector2(6.8, 110.2), Vector2(13.2, 110.2)],
		[Vector2(-113.5, 66), Vector2(-113.5, 57)], [Vector2(113.5, 66), Vector2(113.5, 57)],
	]
	for s in segs:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3((b - a).length() + 0.4, 4.0, 0.4)
		shape.shape = box
		var mid := (a + b) * 0.5
		shape.position = Vector3(mid.x, 3.0, mid.y)
		shape.rotation.y = -atan2(b.y - a.y, b.x - a.x)
		body.add_child(shape)


## The player's ship lies alongside the pier, sails furled, gently rising and falling.
func _moor_ship() -> void:
	var berth := town.find_child("Ship_Berth", true, false) as Node3D
	ship = SHIP_GLB.instantiate()
	add_child(ship)
	ToonMaterials.apply(ship)
	var type_id := Game.ship_type if Game.ship_type != "" else "lightCaravel"
	var st: Dictionary = World.ships.get(type_id, World.ships.lightCaravel)
	var sx := float(st.beam) / 5.0
	var sz := float(st.length) / 18.0
	ship.scale = Vector3(sx, minf(1.35, (sx + sz) * 0.5), sz)
	ship.position = Vector3(13.0 + 1.1 + float(st.beam) * 0.5, -0.3, berth.global_position.z + 2.0)
	ship.rotation.y = PI         # bow toward the river
	for n in ["Sail_Main", "Sail_Mizzen"]:
		var s := ship.find_child(n, true, false) as Node3D
		if s:
			s.scale.y = 0.12


func _populate() -> void:
	# shopkeepers
	for k: Node3D in town.find_children("*_Keeper", "", true, false):
		var key := String(k.name).trim_suffix("_Keeper")
		var m := _person(k.global_position, k.global_rotation.y, key == "Palace")
		m["key"] = key
		m["home_yaw"] = k.global_rotation.y
		keepers.append(m)
		_blocker(k.global_position)
	# seated, standing and working townsfolk
	for p: Node3D in town.find_children("*_Patron_*", "", true, false):
		var pose := String(p.name).get_slice("_", 3)
		var m := _person(p.global_position, p.global_rotation.y)
		m["pose"] = pose
		m["talk"] = _rng.randf()
		if pose == "work":
			CharacterRig.attach(m, "Hammer", "ArmR", Vector3(0, -0.6, -0.02), Vector3(-1.2, 0, 0))
		if pose == "sit":
			m.node.position += Basis(Vector3.UP, p.global_rotation.y) * Vector3(0, 0, 0.1)
		else:
			_blocker(p.global_position)
		idlers.append(m)
	# walkers on the looped routes
	var routes := {}
	for w: Node3D in town.find_children("Walk_*", "", true, false):
		var parts := String(w.name).split("_")
		var r := parts[1]
		if not routes.has(r):
			routes[r] = {}
		routes[r][int(parts[2])] = w.global_position
	for r in routes:
		var pts: Array = []
		for i in routes[r].size():
			pts.append(routes[r][i])
		for j in 3:
			var m := _person(pts[0], 0.0)
			m["route"] = pts
			m["seg"] = (j * pts.size()) / 3
			m.node.global_position = pts[m.seg]
			m["speed"] = _rng.randf_range(1.0, 1.5)
			m["carry"] = _rng.randf() < 0.3
			if m.carry:
				CharacterRig.attach(m, "Crate_Small", "Torso", Vector3(0, 0.22, -0.18), Vector3.ZERO)
			walkers.append(m)


func _person(pos: Vector3, yaw: float, noble := false) -> Dictionary:
	var m := CharacterRig.spawn("Captain" if noble else "Sailor", "C" if noble else "S")
	add_child(m.node)
	m.node.global_position = pos
	m.node.rotation.y = yaw
	if not noble:
		CharacterRig.dress(m, _rng, 0.3)
	else:
		var hat := m.node.find_child("C_Hat", true, false) as Node3D
		if hat:
			hat.visible = false
	m["phase"] = _rng.randf() * TAU
	return m


func _blocker(pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.3
	cyl.height = 1.6
	shape.shape = cyl
	shape.position.y = 0.8
	body.add_child(shape)
	add_child(body)
	body.global_position = pos


func _signs_and_lights() -> void:
	for key in BUILDINGS:
		var s := town.find_child(key + "_Sign", true, false) as Node3D
		var z := town.find_child(key + "_Zone", true, false) as Node3D
		if s == null or z == null:
			continue
		# a painted signboard flat against the facade, above the main door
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
		o.light_color = Color(1.0, 0.80, 0.56)
		o.light_energy = 1.4
		o.omni_range = 15.0
		o.omni_attenuation = 1.2
		o.shadow_enabled = false
		add_child(o)
		o.global_position = n.global_position


# ------------------------------------------------------------------ play
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("help"):
		hud.toggle_help()
	elif event.is_action_pressed("camera_reset"):
		cam_rig.reset_view(player.facing())
	elif event.is_action_pressed("cancel") and hud.dialog_open():
		hud.hide_dialog()
	elif event.is_action_pressed("interact"):
		_interact()


func _interact() -> void:
	if hud.dialog_open():
		hud.hide_dialog()
	elif not _near_keeper.is_empty():
		var info: Dictionary = BUILDINGS[_near_keeper.key]
		hud.show_dialog(info.keeper, info.line)
		_near_keeper["talking"] = 4.0
	elif _at_exit and not _leaving:
		_leaving = true
		Game.port_id = "lisbon"
		Game.arrival = "from_town"
		Game.travel("res://scenes/main.tscn", "Returning to your ship…")


func _process(delta: float) -> void:
	_t += delta
	cam_rig.yaw = cam_rig.yaw          # (camera input handled by the rig)
	player.camera_yaw = cam_rig.yaw
	player.input_enabled = not hud.dialog_open() and not _leaving
	var p: Vector3 = player.global_position
	# which building are we in?
	var inside := ""
	for z in zones:
		var local: Vector3 = (z.node as Node3D).global_transform.affine_inverse() * (p + Vector3(0, 1.0, 0))
		if absf(local.x) <= 1.0 and absf(local.z) <= 1.0 and absf(local.y) <= 1.0:
			inside = z.key
			break
	if inside != _inside:
		for z in zones:
			var cut: bool = z.key == inside
			for r: GeometryInstance3D in z.roofs:
				r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if cut else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if inside != "":
			hud.banner(BUILDINGS[inside].name)
		_inside = inside
	cam_rig.indoors = inside != ""
	if inside != "":
		for z in zones:
			if z.key == inside:
				cam_rig.room_height = (z.node as Node3D).global_transform.basis.y.length() * 2.0
	# nearby keeper / pier exit
	_near_keeper = {}
	for k in keepers:
		if (k.node as Node3D).global_position.distance_to(p) < 3.6:
			_near_keeper = k
			break
	var el: Vector3 = exit_zone.global_transform.affine_inverse() * p
	_at_exit = absf(el.x) <= 1.0 and absf(el.z) <= 1.0
	if not _near_keeper.is_empty():
		hud.set_prompt("F  —  Talk to the %s" % BUILDINGS[_near_keeper.key].keeper)
	elif _at_exit:
		hud.set_prompt("F  —  Board your ship")
	else:
		hud.set_prompt("")
	hud.minimap.player_pos = Vector2(p.x, p.z)
	hud.minimap.player_dir = player.facing()
	_animate_people(delta)
	ship.position.y = -0.3 + sin(_t * 0.7) * 0.06
	ship.rotation.z = sin(_t * 0.55) * 0.012
	ship.rotation.x = sin(_t * 0.43 + 1.0) * 0.006
	_debug_tick()


func _animate_people(delta: float) -> void:
	var pp: Vector3 = player.global_position
	for k in keepers:
		var node: Node3D = k.node
		var talking: float = k.get("talking", 0.0)
		var yaw: float = k.home_yaw
		if talking > 0.0 or node.global_position.distance_to(pp) < 4.0:
			var d := pp - node.global_position
			yaw = atan2(-d.x, -d.z)
		k["talking"] = maxf(0.0, talking - delta)
		node.rotation.y = lerp_angle(node.rotation.y, yaw, minf(1.0, delta * 4.0))
		var g := sin(_t * 3.0) * 0.3 if talking > 0.0 else 0.0
		CharacterRig.pose(k, Vector3(0.1 + g, 0, 0.12), Vector3(0.1 - g * 0.5, 0, -0.12), 0, 0, Vector3.ZERO, Vector3(0, sin(_t * 0.5 + k.phase) * 0.2, 0), sin(_t * 1.6 + k.phase) * 0.01)
	for m in idlers:
		var t: float = _t + m.phase * 3.0
		match m.pose:
			"sit":
				CharacterRig.sit_pose(m, t, float(m.talk > 0.5))
			"stand":
				var g := sin(t * 1.7) * 0.25
				CharacterRig.pose(m, Vector3(0.3 + g, 0, 0.15), Vector3(0.1, 0, -0.08), 0, 0, Vector3(0, sin(t * 0.3) * 0.2, 0), Vector3(-0.05, sin(t * 0.4) * 0.3, 0), sin(t * 1.5) * 0.01)
			"work":
				var hit := pow(maxf(0.0, sin(t * 4.0)), 3.0)
				CharacterRig.pose(m, Vector3(1.0, 0, 0.25), Vector3(1.0 + hit * 1.1, 0, -0.1), 0.2, -0.05, Vector3(0.3, 0, 0), Vector3(0.35, 0, 0), -0.06)
	for w in walkers:
		var node: Node3D = w.node
		var pts: Array = w.route
		var nxt: Vector3 = pts[(int(w.seg) + 1) % pts.size()]
		var to := nxt - node.global_position
		to.y = 0.0
		var step: float = w.speed * delta
		if to.length() <= step:
			w.seg = (int(w.seg) + 1) % pts.size()
			node.global_position = Vector3(nxt.x, node.global_position.y, nxt.z)
		else:
			node.global_position += to.normalized() * step
			node.rotation.y = lerp_angle(node.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 5.0))
		w.phase += step * 2.4
		CharacterRig.walk_pose(w, w.phase, 0.8, _t)
		if w.carry:
			(w.parts.ArmL as Node3D).rotation = Vector3(1.05, 0, 0.32)
			(w.parts.ArmR as Node3D).rotation = Vector3(1.05, 0, -0.32)


# ------------------------------------------------------------------ developer tools
#   godot --path godot res://scenes/town.tscn -- --at=-81,-40 --cam=0.6,0.9,12 --frames=90 --shot=res://shot.png
# --at uses the Blender town plan (x east, y north); --walk=x,y holds the move keys; --face=deg.
func _parse_debug_args() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_debug[kv[0]] = kv[1] if kv.size() > 1 else ""
	if _debug.has("at"):
		var v: PackedStringArray = String(_debug.at).split(",")
		player.global_position = Vector3(float(v[0]), 1.3, -float(v[1]))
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
	if _debug.has("talk"):
		_near_keeper = keepers[0] if not keepers.is_empty() else {}


func _debug_tick() -> void:
	_frame += 1
	if _debug.has("log") and _frame % 30 == 0:
		var p: Vector3 = player.global_position
		print("t=%.1f pos=(%.2f, %.2f, %.2f) plan=(%.1f, %.1f) inside=%s floor=%s exit=%s keeper=%s" % [_frame / 60.0, p.x, p.y, p.z, p.x, -p.z, _inside, player.is_on_floor(), _at_exit, _near_keeper.get("key", "")])
	if _debug.has("talkshot") and _frame == int(_debug.get("frames", "90")) - 5:
		_interact()
	if _debug.has("shot") and _frame == int(_debug.get("frames", "90")):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_debug.shot)
		print("SHOT ", _debug.shot)
		get_tree().quit()
	if _debug.has("dumpkeeper") and _frame == 60:
		for k in keepers:
			if k.key == "Tavern":
				print("KEEPER ", k.node.global_transform, " hips ", k.parts.Hips.global_transform.basis, " torso ", k.parts.Torso.global_transform.basis)
	if _debug.has("roundtrip") and _frame == 60:
		print("ROUNDTRIP in town: keepers=%d townsfolk=%d walkers=%d ship=%s" % [keepers.size(), idlers.size(), walkers.size(), Game.ship_type])
		player.global_position = exit_zone.global_position + Vector3(0, 0.1, 0)
	if _debug.has("roundtrip") and _frame == 62:
		_interact()
	if _debug.has("quit") and _frame >= int(_debug.quit):
		get_tree().quit()
