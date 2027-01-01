class_name MenuView
extends Node3D
## Stage 2.83: what is to be seen behind the start menu, live: a barca lying off Lisbon on a fair afternoon, her captain in the bow with a glass at his eye. It is the game's own sea, sky, land, town, ship and people
## (ocean.gd, town_sky.gd, terrain.gd, towns.gd, npc_ships.gd, character_rig.gd), so whatever is done to those is seen here too; only the glass is this scene's own -- nobody had one in 1502, nor for a hundred years.
## It is made ready behind the loading screen (load_steps, warm_up: main_menu.gd hands them on), and nothing of it goes into a game.

const HOUR := 17.0                  # the sun stands over the sea and lights the town
const TOWN_AT := 0.16               # the town lies so far to the right of the middle (radians): the menu is on the left
const OFF := 330.0                  # metres out from the quay
const UP := 15.0                    # seconds he looks through the glass...
const DOWN := 6.0                   # ...and then over it

var cam: Camera3D
var terrain: Node3D
var towns: Node3D
var npcs: Node3D
var ocean: MeshInstance3D
var sky: TownSky
var sun: DirectionalLight3D
var env: Environment
var ship := {}                      # as NpcShips makes them
var man := {}                       # the captain, as CharacterRig makes them
var glass: Node3D
var at := Vector2.ZERO              # where she lies
var heading := 0.0
var _stand := Vector3.ZERO          # where he stands, in the ship
var _view := Vector2.ZERO           # which way one looks
var _t := 0.0
var _up := 1.0
var _look := Vector3.ZERO
var _from := Vector3.ZERO
var _ready_done := false


func _ready() -> void:
	name = "MenuView"
	get_viewport().disable_3d = Loading.active                                 # (not drawn while it is being put together)
	towns = preload("res://scripts/towns.gd").new()
	add_child(towns)
	towns.build()                                                            # (which finds where her harbour is)
	var p := World.port_by_id("lisbon")
	var out := Vector2(p.out[0], p.out[1]).normalized()
	at = Vector2(p.ring[0], p.ring[1]) + out * OFF
	_view = ((Vector2(p.town[0], p.town[1]) - at).normalized()).rotated(-TOWN_AT)
	# her side to us, her bow to the right of the picture and a little this way
	var fwd := (_right() - _view * 0.42).normalized()
	heading = atan2(-fwd.x, -fwd.y)
	Weather.base_override = 0.10
	Weather.focus = at
	Weather.cells.clear()
	World.storm = 0.0
	Merchants.cine_focus = at
	RenderingServer.global_shader_parameter_set("cutaway_radius", 0.0)
	_scene()
	var bow := at + fwd * 5.0
	_from = Vector3(bow.x, 0.0, bow.y)
	cam.global_position = _from + Vector3(-_view.x, 0.25, -_view.y) * 12.0
	cam.look_at(_from + Vector3(0, 3, 0))
	World.update_height_window(Vector2(cam.global_position.x, cam.global_position.z), true)
	Settings.changed.connect(_lights)
	_lights()


## The sun, the air, the sea and the camera as the sea scene has them: taken out of that scene, not set again here.
func _scene() -> void:
	var packed: PackedScene = Loading.keep.get(Loading.SEA, null)
	if packed == null: packed = load(Loading.SEA)
	var st := packed.get_state()
	var of := {}
	for i in st.get_node_count():
		var n := String(st.get_node_name(i))
		if not n in ["WorldEnvironment", "Sun", "Ocean", "Camera3D"]: continue
		of[n] = {}
		for j in st.get_node_property_count(i): of[n][String(st.get_node_property_name(i, j))] = st.get_node_property_value(i, j)
	env = (of.WorldEnvironment.environment as Environment).duplicate(true)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	for k: String in of.Sun: sun.set(k, of.Sun[k])
	add_child(sun)
	ocean = MeshInstance3D.new()
	ocean.material_override = (of.Ocean.material_override as Material).duplicate()
	ocean.set_script(of.Ocean.script)
	add_child(ocean)
	cam = Camera3D.new()
	cam.near = 0.3
	cam.far = float(of.Camera3D.get("far", 6000.0))
	cam.fov = 42.0
	add_child(cam)
	cam.make_current()
	sky = TownSky.new()
	add_child(sky)
	terrain = preload("res://scripts/terrain.gd").new()
	add_child(terrain)
	npcs = preload("res://scripts/npc_ships.gd").new()
	add_child(npcs)
	npcs.camera = cam
	towns.land = terrain
	towns.ground_material = terrain._mat
	towns.model_source = npcs._model
	terrain.tree_ok = towns.tree_ok
	for pid in towns._towns.keys(): if pid != "lisbon": towns._towns.erase(pid)          # (none of the others can be seen from here)
	var surf := preload("res://scripts/sea_audio.gd").new()
	surf.camera = cam
	add_child(surf)


func _lights() -> void:
	Settings.apply_lighting(env, sun, 90.0)


## What takes time, for the loading screen.
func load_steps() -> Array:
	var here: Array = [at]
	return [["Raising the coast…", 3.0, terrain.prime.bind(here)], ["Building the town…", 3.0, towns.prime.bind(here, false)], ["Fitting out a barca…", 1.5, _hulls], ["Mooring the ships…", 1.0, towns.prime.bind(here, true)],
		["Calling the captain…", 0.5, _people]]


var _wanted: Array = []
func _hulls() -> float:
	if _wanted.is_empty():
		_wanted = ["barca"]
		for m: Array in towns.moored_types([at]): if not m[1] in _wanted and _wanted.size() < 6: _wanted.append(m[1])
	return npcs.preload_models(_wanted)


func _people() -> void:
	for r: Node3D in towns.rings: if is_instance_valid(r): r.visible = false          # (no mark on the water where one may moor)
	npcs.sync_load = true
	ship = npcs._make_ship("barca", "Portugal")
	npcs._pose_ship(ship, at, heading, false, 0.0, _wind(), 0.0, cam.global_position)
	npcs._man(ship, {"role": "trade", "ships": [{"uid": 1, "crew": 9}]}, 1, 0.0)
	npcs.sync_load = false
	var crew: Node3D = ship.get("crew")
	if crew and not crew.captain.is_empty(): (crew.captain.node as Node3D).visible = false          # (he is in the bow)
	_stand = _in_the_bow(crew)
	if crew:                                                                  # (and nobody else)
		for m: Dictionary in crew.sailors:
			if (m.node as Node3D).position.distance_to(_stand) < 1.6 or m.get("station") and (m.station.a as Vector2).distance_to(Vector2(_stand.x, _stand.z)) < 1.6:
				m.aboard = false                                      # (so that no other trades places with him)
				(m.node as Node3D).visible = false
		crew.stations = crew.stations.filter(func(st: Dictionary) -> bool: return (st.a as Vector2).distance_to(Vector2(_stand.x, _stand.z)) > 1.6 and (st.b as Vector2).distance_to(Vector2(_stand.x, _stand.z)) > 1.6)
	man = CharacterRig.spawn(Clothing.look_of_captain())
	(ship.model as Node3D).add_child(man.node)
	(man.node as Node3D).position = _stand
	CharacterRig.shadows(man, true)
	glass = _make_glass()
	add_child(glass)
	_ready_done = true
	_process(0.0)


## As far forward as somebody can stand upright, amidships.
func _in_the_bow(crew: Node3D) -> Vector3:
	var deck := DeckSpace.of("barca")
	for j in deck.nz:
		var best := Vector2.INF
		for i in deck.nx:
			var q := deck.point(Vector2i(i, j))
			if deck.at(q) == 2 and deck.over(q) == 0 and absf(q.x) < absf(best.x): best = q
		if absf(best.x) < 0.45:
			best.y += 0.15
			return Vector3(best.x, deck.height(best, crew.deck_height(best.y) if crew else 1.0), best.y)
	return Vector3(0, 1, -3)


## Three brass tubes, one drawn out of the other, the widest bound in leather. It lies along -Z, the eye's end at the origin.
func _make_glass() -> Node3D:
	var g := Node3D.new()
	var brass := ToonMaterials.make(Color("c79a3c"), false, true)
	brass.set_shader_parameter("specular_amount", 0.5)
	var hide := ToonMaterials.make(Color("5a2f1e"), false, true)
	var lens := ToonMaterials.make(Color("27404f"))
	for t: Array in [[0.0, 0.035, 0.021, 0.021, brass], [0.03, 0.17, 0.0165, 0.0165, brass], [0.16, 0.30, 0.0195, 0.0195, brass], [0.29, 0.53, 0.0235, 0.0245, hide], [0.155, 0.17, 0.022, 0.022, brass], [0.285, 0.305, 0.0265, 0.0265, brass],
			[0.515, 0.555, 0.0285, 0.0285, brass], [0.5551, 0.5556, 0.024, 0.024, lens]]:
		var c := CylinderMesh.new()
		c.bottom_radius = t[2]
		c.top_radius = t[3]
		c.height = t[1] - t[0]
		c.radial_segments = 18
		c.rings = 0
		var mi := MeshInstance3D.new()
		mi.mesh = c
		mi.material_override = t[4]
		mi.rotation.x = -PI / 2.0
		mi.position.z = -(t[0] + t[1]) * 0.5
		g.add_child(mi)
	return g


func _wind() -> Vector2: return Vector2(heading + 0.9, 0.7)


## A few frames of it, not yet seen.
func warm_up() -> void:
	get_viewport().disable_3d = false
	for i in 6: await get_tree().process_frame


func _process(delta: float) -> void:
	_t += delta
	if cam == null: return
	Weather.focus = at
	World.storm = 0.0
	_picture()
	var w := Weather.local
	var L := SkyCycle.apply(sun, env, HOUR * 60.0, Weather.gloom(w), 0.0, true, 35.0, 1.1)
	sky.update(cam.global_position, sun, L, w, 0.0, Vector2.ZERO, HOUR * 60.0)
	env.fog_density = 0.0002
	ocean.set_light(lerpf(0.34, 1.0, L.day), L.horizon, L.day, 0.0, Color(1.0, 0.97, 0.9).lerp(Color(1.0, 0.72, 0.45), L.dusk))
	ocean.follow(cam.global_position, sun.global_transform.basis.z)
	if not _ready_done: return
	npcs._pose_ship(ship, at, heading, false, 0.0, _wind(), delta, cam.global_position)
	var f := Vector3(-sin(heading), 0.0, -cos(heading))
	var hulls: Array = Ship.masks("barca", ship.model, ship.node, f, float(ship.length), float(ship.beam), float(ship.gun))
	hulls.append_array(npcs.hull_masks(cam.global_position, 8 - hulls.size()))
	ocean.set_hulls(hulls)
	_pose_man(delta)


## The camera hangs a little way off her bow and goes slowly to and fro.
func _picture() -> void:
	var r := Vector3(_right().x, 0.0, _right().y)
	var v := Vector3(_view.x, 0.0, _view.y)
	var eye := _from - v * (8.2 + 0.7 * sin(_t * 0.061)) + r * (0.3 + 1.3 * sin(_t * 0.083)) + Vector3.UP * (3.3 + 0.3 * sin(_t * 0.11 + 1.0))
	cam.global_position = eye
	cam.look_at(_from - r * 2.9 + Vector3.UP * 3.0, Vector3.UP)


func _right() -> Vector2: return Vector2(-_view.y, _view.x)


func _pose_man(delta: float) -> void:
	var round := fmod(_t, UP + DOWN)
	_up = move_toward(_up, 1.0 if round < UP else 0.0, delta / 1.1)
	var k := smoothstep(0.0, 1.0, _up)
	var n: Node3D = man.node
	n.rotation.y = 0.30 * sin(_t * 0.13) * k + 0.45 * sin(_t * 0.31) * (1.0 - k) - 0.12
	CharacterRig.stand_pose(man, _t, Vector3(0.9, 0, 0.1), Vector3(1.2, 0, -0.1), 1.2, 1.9, Vector3(-0.03, 0, 0), Vector3(0.05 * (1.0 - k), 0.25 * sin(_t * 0.5) * (1.0 - k), 0))
	var head: Node3D = man.parts.Head
	var s: float = man.scale
	# at his right eye, and level with the horizon; or before his chest, its far end in his left hand
	var b := n.global_transform.basis.orthonormalized()
	var level := Vector3(-b.z.x, 0.0, -b.z.z).normalized()
	var eye := head.global_transform * EYE
	var held := n.global_transform * Vector3(0.13, 1.08, -0.27)
	var dir := (level + Vector3.UP * 0.03).lerp((b * Vector3(-0.75, 0.45, -0.55)).normalized(), 1.0 - k).normalized()
	glass.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP).scaled(Vector3.ONE * s), eye.lerp(held, 1.0 - k))
	var g := glass.global_transform
	CharacterRig.wrap(man, "R", g * Vector3(0, 0, -0.10), dir, 0.019, 0.2)
	CharacterRig.wrap(man, "L", g * Vector3(0, 0, -0.40), dir, 0.025, -0.3)
	CharacterRig.face_update(man, delta, _t, "stern" if k > 0.5 else "")
	CharacterRig.cloth_update(man)


const EYE := Vector3(0.031, 0.10, -0.115)


func _exit_tree() -> void:
	get_viewport().disable_3d = false
	Weather.base_override = -1.0
	Weather._seeded = false                                                   # (the game has weather of its own)
	Merchants.cine_focus = Vector2.INF
	if World.berth_hook.get_object() == towns: World.berth_hook = Callable()
