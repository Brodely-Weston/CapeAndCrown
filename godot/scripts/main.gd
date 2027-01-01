extends Node3D
## Sea game loop: sail the coast, dock at ports, go ashore in Lisbon. Day and night follow the shared game clock
## (Game.minutes) and the weather (Weather autoload) is sampled where the ship is.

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
var fx: WeatherFX
var npcs: Node3D
var _env: Environment
var _cloud_mat: ShaderMaterial
var _lantern: OmniLight3D
var _sky_t := 0.0
var _flashing := false
var _shake := 0.0
var pause: CanvasLayer
var _veg := -1.0
var gunfx: CombatFX
var _hit_msg_t := 0.0
var _wreck_node: Node3D
var wrecks: WreckView            # Stage 2.63
var cine_focus = null           # Vector3 while the prologue's camera is away from the ship: terrain and weather follow it
var prologue: CanvasLayer
var boarding: Node3D            # Stage 1.31: boarding fights (scripts/boarding.gd)
var fleet_panel: CanvasLayer    # Stage 1.31: the Fleet screen (scripts/fleet_panel.gd)
var journal: CanvasLayer        # Stage 1.86: errands in hand, J (scripts/quest_panel.gd)
var mutiny: CanvasLayer         # Stage 1.90: the unpaid crew (scripts/mutiny.gd)
var crew_audio: Node3D          # ...life aboard, to be heard
var inspect: CanvasLayer        # ...what is known of a ship one has clicked on (scripts/inspect_panel.gd)
var ambush: CanvasLayer         # Stage 1.87: the corsair who waits for him on his first errand (scripts/ambush.gd)
var inventory: CanvasLayer      # Stage 1.89: the captain's belongings, P (scripts/inventory_panel.gd)
var wardrobe: CanvasLayer       # Stage 1.83: the captain's clothes, O (scripts/wardrobe_panel.gd)
var shipyard: CanvasLayer        # Stage 2.12: ships built to order (scripts/shipyard_panel.gd)
var battle: BattleView           # Stage 1.93: laying the guns, and the sign of a fight
var fittings_panel: CanvasLayer # Stage 1.73: a ship's component slots, I (scripts/fittings_panel.gd)
var captains_panel: CanvasLayer # Stage 2.39: the captains of the other ships (scripts/captains_panel.gd)
var record: CanvasLayer         # Stage 2.39: what he has learnt and is held to be, U (scripts/record_panel.gd)
var wildlife: Node3D            # Stage 2.39: dolphins, whales, birds (scripts/wildlife.gd)
var loot_view: Node3D           # Stage 2.39: what is left floating (scripts/loot_view.gd)
var lair_view: Node3D           # Stage 2.39: the pirate lairs (scripts/lair_view.gd)
var officers: CanvasLayer       # Stage 2.38: his officers, K (scripts/officers_panel.gd)
var helmsman: Helmsman          # ... and whoever has the helm while the captain is about the ship
var world_map: CanvasLayer      # Stage 1.65: the World Map, M (scripts/ui/world_map.gd)


var _prune_t := 0.0


func _ready() -> void:
	_setup_input()
	_prune_caches()
	if not Loading.active:
		_prewarm_fx.call_deferred()      # (else in warm_up(), behind the loading screen)
	_env = $WorldEnvironment.environment
	_make_clouds()
	var _tb := Time.get_ticks_msec()
	towns.land = terrain
	towns.ground_material = terrain._mat
	terrain.tree_ok = towns.tree_ok
	towns.build()
	if OS.has_environment("TW_PROFILE"): print("PROFILE towns %d ms" % (Time.get_ticks_msec() - _tb))
	hud.ship = ship
	ship.ran_aground.connect(func(): hud.message("Ran aground! The hull grinds against the shallows."))
	port_screen.ship = ship
	port_screen.set_sail.connect(_on_set_sail)
	port_screen.ship_selected.connect(_on_ship_selected)
	port_screen.go_ashore.connect(_on_go_ashore)
	RenderingServer.global_shader_parameter_set("cutaway_radius", 0.0)    # the town's see-through cone is off at sea
	fx = WeatherFX.new()
	add_child(fx)
	fx.setup(rig.cam, false)
	fx.splash_reach = 36.0
	fx.level = func(q: Vector2) -> float:                              # (Stage 2.76)
		if RainSplash.over(fx.ships_near, q): return NAN
		return maxf(World.height_at(q.x, q.y), World.wave_height(q.x, q.y))
	npcs = preload("res://scripts/npc_ships.gd").new()
	npcs.name = "NpcShips"
	add_child(npcs)
	npcs.camera = rig.cam
	towns.model_source = npcs._model
	if "--nonpc" in OS.get_cmdline_user_args():
		npcs.set_process(false)          # (Stage 1.55: for render comparisons without the random shipping)
	var sea := preload("res://scripts/sea_audio.gd").new()
	sea.name = "SeaAudio"
	sea.camera = rig.cam
	sea.ship = ship
	add_child(sea)
	var shores := preload("res://scripts/region_audio.gd").new()      # Stage 1.72
	shores.name = "RegionAudio"
	shores.camera = rig.cam
	add_child(shores)
	gunfx = CombatFX.new()
	gunfx.name = "CombatFX"
	add_child(gunfx)
	gunfx.camera = rig.cam
	Merchants.player = ship
	ship.rig_state = Game.rig                  # (as a save had it)
	Game.rig = 1.0
	Merchants.pirates_hunting.connect(_on_pirates_hunting)
	Merchants.ship_sunk.connect(_on_npc_sunk)
	Merchants.backup_called.connect(_on_backup_called)
	Merchants.pirates_fleeing.connect(func(f: Dictionary): hud.message("%s %s running for open sea!" % [Merchants.short_name(f), "are" if (f.ships as Array).size() > 1 else "is"]))
	Combat.player_hit.connect(_on_player_hit)
	Merchants.collision.connect(_on_collision)
	Merchants.impact.connect(_on_impact)
	ship.sank.connect(_on_sank)
	ship.struck.connect(_on_struck)
	hud.rescue_requested.connect(_rescue)
	pause = preload("res://scripts/ui/pause_menu.gd").new()
	pause.host = self
	add_child(pause)
	Settings.changed.connect(_apply_settings)
	Economy.supplies_low.connect(func(g: String, d: float): hud.message("%s is running low: %.1f days left." % [Economy.good_name(g), d]))
	Economy.supplies_out.connect(func(g: String, n: int):
		if n <= 0:
			hud.message("Out of %s! The crew is going %s." % [Economy.good_name(g).to_lower(), "hungry" if g == "food" else "thirsty"])
		else:
			hud.message("Out of %s! %d hand%s lost to %s." % [Economy.good_name(g).to_lower(), n, "" if n == 1 else "s", "hunger" if g == "food" else "thirst"]))
	Economy.wages_paid.connect(_on_wages)
	boarding = preload("res://scripts/boarding.gd").new()
	boarding.name = "Boarding"
	boarding.main = self
	boarding.ship = ship
	boarding.npcs = npcs
	boarding.hud = hud
	add_child(boarding)
	fleet_panel = preload("res://scripts/fleet_panel.gd").new()
	add_child(fleet_panel)
	world_map = preload("res://scripts/ui/world_map.gd").new()
	world_map.ship = ship
	add_child(world_map)
	fittings_panel = preload("res://scripts/fittings_panel.gd").new()
	fittings_panel.ship = ship
	add_child(fittings_panel)
	helmsman = Helmsman.new()                                       # Stage 2.38
	helmsman.ship = ship
	helmsman.told.connect(hud.message)
	helmsman.at_port.connect(_brought_in)                            # Stage 2.44
	add_child(helmsman)
	world_map.helmsman = helmsman
	officers = preload("res://scripts/officers_panel.gd").new()
	officers.ship = ship
	officers.helmsman = helmsman
	officers.port = func() -> Dictionary: return _current_port if ship.docked else {}
	add_child(officers)
	port_screen.open_officers.connect(func(): officers.open())
	officers.visibility_changed.connect(func(): if not officers.visible and port_screen.visible: port_screen.refresh_buttons())
	MouseLook.on(self, func() -> bool: return rig.first_person and off_helm() and not battle.aiming and not world_map.visible and cine_focus == null)
	wardrobe = preload("res://scripts/wardrobe_panel.gd").new()
	wardrobe.place = func() -> String: return "port" if ship.docked or port_screen.visible else ""
	add_child(wardrobe)
	wardrobe.changed.connect(func(): if ship.crew: ship.crew.redress())
	journal = preload("res://scripts/quest_panel.gd").new()
	journal.where = func() -> String: return String(_current_port.get("id", "")) if ship.docked else ""
	add_child(journal)
	port_screen.open_journal.connect(func(): journal.open())
	inventory = preload("res://scripts/inventory_panel.gd").new()          # Stage 1.89
	add_child(inventory)
	port_screen.open_belongings.connect(func(): inventory.open())
	journal.open_belongings.connect(func():
		journal.close()
		inventory.open())
	inventory.open_journal.connect(func():
		inventory.close()
		journal.open())
	inventory.open_clothes.connect(func():
		inventory.close()
		wardrobe.open())
	Captain.told.connect(hud.message)
	mutiny = preload("res://scripts/mutiny.gd").new()                # Stage 1.90
	mutiny.main = self
	mutiny.ship = ship
	add_child(mutiny)
	crew_audio = preload("res://scripts/crew_audio.gd").new()
	crew_audio.main = self
	crew_audio.ship = ship
	add_child(crew_audio)
	battle = BattleView.new()                                   # Stage 1.93
	battle.main = self
	add_child(battle)
	inspect = preload("res://scripts/inspect_panel.gd").new()
	inspect.main = self
	add_child(inspect)
	ambush = preload("res://scripts/ambush.gd").new()                # Stage 1.87
	ambush.name = "Ambush"
	ambush.main = self
	ambush.ship = ship
	add_child(ambush)
	Quests.told.connect(hud.message)
	# Stage 2.39
	for o in [Skills, Renown, Loot, Lairs, Captains]: o.told.connect(hud.message)
	wildlife = preload("res://scripts/wildlife.gd").new()
	wildlife.ship = ship
	wildlife.cam = rig.cam
	wildlife.npcs = npcs
	add_child(wildlife)
	loot_view = preload("res://scripts/loot_view.gd").new()
	loot_view.cam = rig.cam
	add_child(loot_view)
	lair_view = preload("res://scripts/lair_view.gd").new()
	add_child(lair_view)
	record = preload("res://scripts/record_panel.gd").new()
	add_child(record)
	captains_panel = preload("res://scripts/captains_panel.gd").new()
	captains_panel.port = func() -> Dictionary: return _current_port if ship.docked else {}
	add_child(captains_panel)
	port_screen.open_captains.connect(func(): captains_panel.open())
	fleet_panel.captains.connect(func():
		fleet_panel.close()
		captains_panel.open())
	captains_panel.visibility_changed.connect(func(): if not captains_panel.visible and port_screen.visible: port_screen.refresh_buttons())
	Economy.player_money_changed.connect(func(): if port_screen.visible: port_screen.refresh_buttons())
	port_screen.open_clothes.connect(func(): wardrobe.open())
	port_screen.open_fleet.connect(func(): fleet_panel.open())
	port_screen.open_fittings.connect(func(): fittings_panel.open())
	shipyard = preload("res://scripts/shipyard_panel.gd").new()                # Stage 2.12
	add_child(shipyard)
	shipyard.delivered.connect(func(_s: Dictionary): port_screen.refresh_buttons())
	port_screen.open_shipyard.connect(func(): shipyard.open(_current_port.id))
	_parse_debug_args()
	if _debug.has("port"):
		Game.port_id = String(_debug.port)        # e.g. --port=london --docked: start at another port
	var lisbon := World.port_by_id(Game.port_id)
	if lisbon.is_empty():
		lisbon = World.port_by_id("lisbon")
	_current_port = lisbon
	if _debug.has("ship"):
		ship.configure(_debug.ship)
	elif Game.ship_type != "":
		ship.configure(Game.ship_type)
	ship.dock_at_port(lisbon, _lay_at(lisbon))
	if _debug.has("pos"):
		var v: PackedStringArray = String(_debug.pos).split(",")
		ship.position = Vector3(float(v[0]), 0, float(v[1]))
		ship.heading = float(v[2]) if v.size() > 2 else ship.heading
	if _debug.has("wind"):
		World.wind_base = ship.heading + float(_debug.wind)
	_make_lantern()
	_place_wreck()
	wrecks = WreckView.new()
	wrecks.name = "Wrecks"
	add_child(wrecks)
	wrecks.setup(self, ship)
	Weather.focus = Vector2(ship.position.x, ship.position.z)
	if _debug.has("weather"):
		Weather.force(int(_debug.weather))
		if _debug.has("stormahead") and not Weather.cells.is_empty():
			# park the cell some way ahead of the bow, to look at it from outside
			var f := ship.forward()
			Weather.cells[0].pos = Weather.focus + Vector2(f.x, f.z) * float(_debug.stormahead)
			Weather.local = Weather.intensity_at(Weather.focus)
	World.storm = Weather.sea_state(Weather.local)
	_update_sky(0.0, true)
	if not Loading.active:
		terrain.update_around(ship.position, true)     # (else in load_steps(), with the bar moving)
	if _debug.has("undock"):
		ship.docked = false
		if _debug.has("sail"):
			ship.sail = int(_debug.sail)
			ship.sail_set = ship.sail / 3.0
		if _debug.has("order"):
			ship.sail = int(_debug.order)
		if _debug.has("row"):
			ship.toggle_oars()
	elif Game.arrival == "load" and not Game.pending_load.is_empty():
		_restore(Game.pending_load)
	elif Game.arrival == "prologue" or _debug.has("prologue"):
		_play_prologue()
	elif Game.arrival == "epilogue" or _debug.has("epilogue"):          # Stage 2.42: the first errand is done
		_play_prologue("free")
	elif Game.arrival == "scenario":
		# (Stage 1.35) a test scenario: docked in its capital, the port screen open, no introduction
		port_screen.open(lisbon, ship.type_id)
		hud.message("Test scenario: %s, 1502. %s ducats." % [Game.scenario, Game.gold])
	elif Game.arrival == "from_town" or _debug.has("docked"):
		port_screen.open(lisbon, ship.type_id)
		hud.message("Back aboard, Captain.")
	else:
		_start_at_sea(lisbon)
		hud.message("Welcome aboard, Captain. The year is 1502. Lisbon lies ahead — sail in and press F at the berth to dock.")
	Game.arrival = "at_sea"
	Game.pending_load = {}
	_apply_settings()


## A new game's prologue film (scripts/prologue.gd), then ashore in Lisbon where the game begins.
## which = "free": the short film that ends the first errand, and back to where he stood in the town.
func _play_prologue(which := "") -> void:
	prologue = preload("res://scripts/prologue.gd").new()
	prologue.which = which
	prologue.main = self
	prologue.cam = rig.cam
	add_child(prologue)
	if _debug.has("pshot"):
		prologue._i = int(_debug.pshot) - 1
	prologue.finished.connect(func():
		if _debug.has("prologue") and _debug.has("quitat"):
			return
		if which == "free":
			var back: Dictionary = Game.film_back
			Game.film_back = {}
			Game.minutes = float(back.get("minutes", Game.minutes))
			Game.port_id = String(back.get("port", "lisbon"))
			Game.arrival = "load"
			Game.pending_load = back if back.has("pos") else {}
			Game.travel("res://scenes/town.tscn", "Lisbon, 1502…")
			return
		Game.arrival = "start"
		Game.travel("res://scenes/town.tscn", "Lisbon, 1502…"))
	if not Loading.active:
		prologue.start()                 # (else once the loading screen has the film's places ready: warm_up())


# ------------------------------------------------------------------ behind the loading screen (Stage 1.71)
const PRELOAD_HULLS := 14            # hull models read before the screen lifts (some 65 MB each): the nearest types
const PRELOAD_HULLS_FILM := 20


## What must be standing before the scene is seen: the ground, the towns, the hulls likely to be met first and the ships
## at the quays, round the ship -- or round every place the prologue goes.
func load_steps() -> Array:
	var places: Array = [Vector2(ship.position.x, ship.position.z)]
	if prologue:
		places.append_array(prologue.places())
	return [["Raising the coast…", 4.0, terrain.prime.bind(places)],
		["Building the towns…", 4.0, towns.prime.bind(places, false)],
		["Fitting out the ships…", 8.0, _preload_hulls.bind(places)],
		["Mooring them at the quays…", 1.0, towns.prime.bind(places, true)],
		["Making ready…", 0.1, rig.snap]]


var _hulls_wanted: Array = []
func _preload_hulls(places: Array) -> float:
	ShipGuns.ready_looks()
	if _hulls_wanted.is_empty():
		_hulls_wanted = hulls_near(places)
	return npcs.preload_models(_hulls_wanted)


## The hull types to have ready: the player's own fleet and those the film stages, then whatever lies or sails nearest.
func hulls_near(places: Array) -> Array:
	var out: Array = []
	for s in Fleet.ships:
		if not (s.type in out): out.append(s.type)
	if prologue:
		for t in prologue.hulls():
			if not (t in out): out.append(t)
	var near: Array = towns.moored_types(places)
	var reach: float = maxf(Settings.view("ships"), npcs.min_draw) + 1500.0
	for f in Merchants.fleets:
		var at: Vector2 = Merchants.lead_pos(f)
		var d := INF
		for q: Vector2 in places: d = minf(d, q.distance_to(at))
		if d < reach:
			for s in f.ships: near.append([d, s.type])
	near.sort_custom(func(a, b): return a[0] < b[0])
	for e in near:
		if out.size() >= (PRELOAD_HULLS_FILM if prologue else PRELOAD_HULLS): break
		if not (e[1] in out): out.append(e[1])
	return out


## A few frames drawn unseen: the traffic in sight put on the water, the effects' shaders made ready, every shot of the
## prologue looked at once.
func warm_up() -> void:
	npcs.sync_load = true
	for i in 3:
		await get_tree().process_frame
	for i in 80:                              # (Stage 2.25: her people ready for a fight)
		if ship.crew == null or ship.crew.stand_by(1.0, true): break
		if i % 4 == 3: await get_tree().process_frame
	await _prewarm_fx()
	if prologue:
		await prologue.warm_up()
	npcs.sync_load = false
	if prologue:
		prologue.start()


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
	if not Loading.active: terrain.update_around(ship.position, true)


func _setup_input() -> void:
	var keys := {
		"sail_up": [KEY_W, KEY_UP], "sail_down": [KEY_S, KEY_DOWN],
		"turn_left": [KEY_A, KEY_LEFT], "turn_right": [KEY_D, KEY_RIGHT],
		"interact": [KEY_F], "help": [KEY_H], "camera_reset": [KEY_C], "first_person": [KEY_V], "board": [KEY_B], "fleet": [KEY_G], "fittings": [KEY_I], "clothes": [KEY_O], "journal": [KEY_J], "belongings": [KEY_P], "map": [KEY_M], "inspect": [KEY_T], "oars": [KEY_R], "officers": [KEY_K], "record": [KEY_U], "helm": [KEY_E], "aim": [KEY_SHIFT], "pause": [KEY_ESCAPE]
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			for k in keys[action]:
				var ev := InputEventKey.new()
				ev.physical_keycode = k
				InputMap.action_add_event(action, ev)


func _unhandled_input(event: InputEvent) -> void:
	# Stage 1.65: the World Map takes M, Esc and C while it is open
	if world_map.visible:
		if event.is_action_pressed("map") or event.is_action_pressed("pause"):
			world_map.close()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("camera_reset"):
			world_map.centre_on_ship()
			get_viewport().set_input_as_handled()
		return
	if shipyard.visible: return
	if event.is_action_pressed("map") and not port_screen.visible and cine_focus == null:
		fleet_panel.close()
		fittings_panel.close()
		wardrobe.close()
		journal.close()
		inventory.close()
		world_map.open()
		get_viewport().set_input_as_handled()
		return
	for own: CanvasLayer in [captains_panel, record]:                 # (Stage 2.39)
		if own.visible:
			if event.is_action_pressed("pause") or (own == record and event.is_action_pressed("record")):
				own.close()
				get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("record") and cine_focus == null and not ship.wrecked and not boarding.active and not officers.visible:
		for o: CanvasLayer in [fleet_panel, fittings_panel, wardrobe, journal, inventory]: o.close()
		record.open()
		get_viewport().set_input_as_handled()
		return
	if officers.visible:                                             # (Stage 2.38)
		if event.is_action_pressed("pause") or event.is_action_pressed("officers"):
			officers.close()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("officers") and cine_focus == null and not ship.wrecked and not boarding.active and not shipyard.visible:
		fleet_panel.close()
		fittings_panel.close()
		wardrobe.close()
		journal.close()
		inventory.close()
		officers.open()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause") and fittings_panel.visible:
		fittings_panel.close()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause") and journal.visible:
		journal.close()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause") and inventory.visible:
		inventory.close()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause") and inspect.visible:
		inspect.close()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause") and wardrobe.visible:
		wardrobe.close()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		pause.toggle()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("help"):
		hud.toggle_help()
	elif event.is_action_pressed("camera_reset"):
		rig.reset_view()
	elif event.is_action_pressed("first_person") and not port_screen.visible and cine_focus == null:
		rig.set_first_person(not rig.first_person)
	elif event.is_action_pressed("fleet") and cine_focus == null:
		fittings_panel.close()
		wardrobe.close()
		journal.close()
		inventory.close()
		fleet_panel.toggle()
	elif event.is_action_pressed("fittings") and cine_focus == null and not ship.wrecked and not boarding.active:
		fleet_panel.close()
		wardrobe.close()
		journal.close()
		inventory.close()
		fittings_panel.toggle()
	elif event.is_action_pressed("clothes") and cine_focus == null and not ship.wrecked and not boarding.active:
		fleet_panel.close()
		fittings_panel.close()
		journal.close()
		inventory.close()
		wardrobe.toggle()
	elif event.is_action_pressed("journal") and cine_focus == null and not ship.wrecked and not boarding.active:
		fleet_panel.close()
		fittings_panel.close()
		wardrobe.close()
		inventory.close()
		journal.toggle()
	elif event.is_action_pressed("belongings") and cine_focus == null and not ship.wrecked and not boarding.active:
		fleet_panel.close()
		fittings_panel.close()
		wardrobe.close()
		journal.close()
		inventory.toggle()
	if port_screen.visible or fleet_panel.visible or fittings_panel.visible or wardrobe.visible or journal.visible or inventory.visible:
		return
	if off_helm() and not ship.wrecked and not boarding.active:
		if not inspect.input(event): _on_foot(event)
		return
	if event.is_action_pressed("helm") and not ship.docked and not ship.wrecked and not boarding.active and cine_focus == null:
		leave_helm()
		return
	if battle.input(event):
		get_viewport().set_input_as_handled()
		return
	if inspect.input(event): return
	if boarding.active:
		return                        # lashed alongside: the fight is in hand (see the boarding panel)
	if event.is_action_pressed("board") and not ship.docked and not ship.wrecked:
		var why: String = boarding.try_board()
		if why != "":
			hud.message(why)
		return
	if ship.wrecked:
		if event.is_action_pressed("interact"):
			_rescue()
		return
	if event.is_action_pressed("sail_up"):
		if ship.undermanned:
			hud.message("Too few hands to make sail: %d aboard, at least %d needed." % [ship.crew_count, ship.crew_to_sail()])
			return
		ship.sail = mini(3, ship.sail + 1)
		Quests.note("set_sail", {"sail": ship.sail})
	elif event.is_action_pressed("sail_down"):
		ship.sail = maxi(0, ship.sail - 1)
	elif event.is_action_pressed("interact") and not _near_port.is_empty():
		_enter_port(_near_port)
	elif event.is_action_pressed("interact") and wrecks.act(): return
	elif event.is_action_pressed("oars"):
		if ship.toggle_oars():
			hud.message("Oars out — row, row!" if ship.rowing else "Oars shipped.")
		elif ship.oar_speed <= 0.0:
			hud.message("This ship has no oars.")
		elif ship.undermanned:
			hud.message("Too few hands to man the oars: %d aboard, at least %d needed." % [ship.crew_count, ship.crew_to_sail()])


# ------------------------------------------------------------------ away from the helm (Stage 2.38)
## Is the captain about the ship, with somebody else (or nobody) at the helm?
func off_helm() -> bool:
	return ship.crew != null and ship.crew.walk != null and ship.crew.walk.on


## E: the captain leaves the helm to the best helmsman among his officers. With none aboard he can do so only while she lies with her sails furled.
func leave_helm() -> void:
	if ship.crew == null or ship.crew.walk == null:
		hud.message("There is nowhere to walk to in this boat, and nobody else to row her.")
		return
	var o := helmsman.who()
	if Combat.in_fight and o.is_empty():
		hud.message("Not now: she is in a fight, and nobody else aboard can handle her.")
		return
	if o.is_empty() and (ship.sail > 0 or ship.rowing or ship.sail_set > 0.05):
		hud.message("Nobody aboard can take the helm. Sign on a mate, a pilot or a quartermaster in port (K), or furl the sails (S) and let her lie.")
		return
	helmsman.take()
	ship.crew.walk.leave()
	rig.board(true)
	if o.is_empty(): hud.message("She lies to, with nobody at the helm.  WASD walk  ·  Shift hurry  ·  V his own eyes  ·  E back to the helm")
	else: hud.message("“I have her, Captain%s.”  (%s)      WASD walk  ·  Shift hurry  ·  V his own eyes  ·  E back to the helm" % [", for " + String(World.port_by_id(Game.destination).name) if Game.destination != "" else "", o.name])


## Back at the helm, at once or on his own feet.
func take_helm(at_once := false) -> void:
	if not off_helm(): return
	if not at_once:
		ship.crew.walk.call_back()
		return
	ship.crew.walk.stop()
	_at_helm_again()


## Stage 2.44: the mate has brought her to the port he was given, and lays her alongside there.
func _brought_in(p: Dictionary) -> void:
	if boarding.active or ship.docked or ship.wrecked: return
	var o := helmsman.who()
	Game.destination = ""
	take_helm(true)
	_enter_port(p)
	if ship.docked: hud.message("“%s, Captain. We're alongside, and the lines are ashore.”  (%s)" % [p.name, o.get("name", "the mate")])


func _at_helm_again() -> void:
	helmsman.give_back()
	rig.board(false)


func _on_foot(event: InputEvent) -> void:
	if event.is_action_pressed("helm"): take_helm()
	elif event.is_action_pressed("interact"):
		var walk: DeckWalk = ship.crew.walk
		if walk.mode == "top" or not walk.shrouds().is_empty():
			var said := walk.act()
			if said != "": hud.message(said)
		elif not _near_port.is_empty(): _enter_port(_near_port)


## Each frame while he is off the helm: where he is told to go, and the officer's hand on her; and back at once when she needs him.
func _tend_helm(delta: float) -> void:
	helmsman.watch(delta)
	if not off_helm():
		if helmsman.on: _at_helm_again()                       # (he has walked back to it)
		return
	var walk: DeckWalk = ship.crew.walk
	if ship.docked or ship.wrecked or boarding.active or port_screen.visible or cine_focus != null:
		take_helm(true)
		return
	if helmsman.on and helmsman.tactics.mode == "board" and boarding.candidate().get("why", "no") == "":          # (Stage 2.44: he fights her himself; once alongside, the captain leads them over)
		if boarding.try_board() == "": return
	var busy: bool = UIKit.modal_open(get_tree()) or world_map.visible
	walk.input = Vector2.ZERO if busy else Input.get_vector("turn_left", "turn_right", "sail_up", "sail_down")
	walk.run = Input.is_action_pressed("aim")
	walk.yaw = rig.look_yaw()
	helmsman.steer(delta)


## Stage 1.70: the effects drawn once, out of sight behind the loading card, as the sea scene opens. The first crash,
## grounding or broadside of a session otherwise had the card compile their materials' shaders there and then -- a
## freeze at the very moment it happened. Two frames of each (spray, grit, splinters, muzzle flash and smoke, a
## splash), then they are cleared away.
func _prewarm_fx() -> void:
	if DisplayServer.get_name() == "headless":
		return
	await get_tree().process_frame
	var cam: Camera3D = rig.cam
	var at := cam.global_position - cam.global_basis.z * 30.0
	var holder := Node3D.new()
	add_child(holder)
	if ship.crew and ship.crew.muster:                          # (Stage 2.25: the men of a fight, once)
		var x := 0.0
		for lot: MultiMesh in ship.crew.muster._lots:
			var one := MultiMeshInstance3D.new()
			one.multimesh = lot.duplicate()
			one.multimesh.instance_count = 1
			one.multimesh.set_instance_color(0, Color.WHITE)
			one.multimesh.set_instance_transform(0, Transform3D())
			holder.add_child(one)
			one.global_position = at + cam.global_basis.x * x
			x += 0.8
	ImpactFX.spawn(holder, at, 12.0)
	ImpactFX.spawn(holder, at + cam.global_basis.x * 4.0, 12.0, true)
	var made: Array = gunfx.rehearse(at, cam.global_basis.x)
	made.append_array(gunfx.rehearse(ship.position + Vector3(0, 2.5, 0) - ship.left() * ship.beam * 0.5, ship.left()))      # (and its light on her own planks)
	for i in 8:                                     # (Stage 1.90: long enough for the flash to fade and the smoke to spread, which are drawn otherwise)
		await get_tree().process_frame
	holder.queue_free()
	for n in made:
		if is_instance_valid(n): n.queue_free()


## Stage 1.69: the material and texture caches let go of what nothing uses any more -- the last game's ships and towns
## as a new one opens, the hulls left astern while at sea -- so memory does not grow with every game and every sea.
func _prune_caches() -> void:
	ToonMaterials.prune()
	TownLod.prune()


var _port_t := 0.0

func _process(delta: float) -> void:
	_prune_t += delta
	if _prune_t > 60.0:
		_prune_t = 0.0
		_prune_caches()
	_wrap_player()
	# Stage 1.65: the World Map gives way to a boarding, a wreck, or the port screen
	if fittings_panel.visible and (boarding.active or ship.wrecked):
		fittings_panel.close()
	if wardrobe.visible and (boarding.active or ship.wrecked):
		wardrobe.close()
	if journal.visible and (boarding.active or ship.wrecked):
		journal.close()
	if inventory.visible and (boarding.active or ship.wrecked): inventory.close()
	Captain.where = "" if cine_focus != null or prologue != null else ("port" if ship.docked else "sea")
	if world_map.visible and (boarding.active or ship.wrecked or port_screen.visible):
		world_map.close()
	if _debug.has("hold"):
		ship.turn_input = float(_debug.hold)
	elif not _debug.has("steer") and not helmsman.on:
		ship.turn_input = 0.0 if officers.visible or record.visible or captains_panel.visible or port_screen.visible or ship.wrecked or boarding.active or fleet_panel.visible or fittings_panel.visible or wardrobe.visible or journal.visible or inventory.visible or world_map.visible else Input.get_axis("turn_right", "turn_left")
	var cam: Camera3D = rig.cam
	rig.no_zoom = world_map.visible or cine_focus != null
	_update_clouds(cam.global_position)
	if rig.first_person and (port_screen.visible or cine_focus != null or ship.wrecked):
		rig.set_first_person(false)               # ashore, in a cutscene or abandoning ship: back to the orbit view
	var centre: Vector3 = ship.position if cine_focus == null else cine_focus
	Weather.focus = Vector2(centre.x, centre.z)
	World.storm = Weather.sea_state(Weather.local)
	# the wind sea runs with the local wind, swinging round slowly as the wind shifts
	var wnd := World.wind_at(centre.x, centre.z)
	var wv := Vector2(-sin(wnd.x), -cos(wnd.x))
	World.sea_wind = World.sea_wind.slerp(wv, 1.0 - exp(-delta * 0.08)).normalized()
	_update_sky(delta)
	ocean.follow(cam.global_position, sun.global_transform.basis.z)
	var hulls: Array = []
	hulls.append_array(ship.hull_masks())
	hulls.append_array(npcs.hull_masks(cam.global_position, 8 - hulls.size()))
	ocean.set_hulls(hulls)
	_stream_t -= delta
	if _stream_t <= 0.0:
		_stream_t = 0.4
		terrain.update_around(centre)
	# camera shake after a crash
	_shake = maxf(0.0, _shake - delta * 1.8)
	cam.h_offset = randf_range(-1.0, 1.0) * _shake * _shake * 1.2
	cam.v_offset = randf_range(-1.0, 1.0) * _shake * _shake * 0.8
	_port_t -= delta                          # (Stage 2.27: some hundreds of them: looked through five times a second)
	if ship.docked or ship.wrecked: _near_port = {}
	elif _port_t <= 0.0:
		_port_t = 0.2
		_near_port = World.port_alongside(Vector2(ship.position.x, ship.position.z), ship.heading, ship.length)          # (Stage 2.40: anywhere along the quay)
	_tend_helm(delta)
	var afoot: String = ship.crew.walk.prompt() if off_helm() else ""
	hud.set_prompt(afoot if afoot != "" else (("F  —  Dock at %s" % _near_port.name) if not _near_port.is_empty() else (wrecks.prompt() if wrecks.prompt() != "" else boarding.prompt())))
	wrecks.update(delta)
	hud.set_helm(helmsman.status() if helmsman.on else "")
	hud.set_weather("%s  ·  %s  %s  ·  %s" % [Game.date_text(), Game.clock_text(), Game.period(), Weather.kind_name(Weather.local)])
	# Stage 1.59: the sea clock runs while she is under way (docked, the port's slower day)
	Game.at_sea = not ship.docked and not ship.wrecked
	# the crew eats and drinks at sea (in port they are fed ashore)
	if not ship.docked and not ship.wrecked and not get_tree().paused:
		var lost := Economy.consume(delta * Game.rate(), ship.crew_mix)
		if lost > 0:
			ship.set_crew_mix(CrewTypes.trim(ship.crew_mix, lost))
		Officers.mend(ship, delta * Game.rate() / 1440.0)                 # (Stage 2.38)
	_debug_tick()


func _on_wages(paid: int, owed: float) -> void:
	if owed > 0.0:
		hud.message("Payday: %d ducats is all you have, and the crew is still owed %d. They will not wait for ever." % [paid, int(owed)])
	else:
		hud.message("Payday: %d ducats to the crew, and everyone is square." % paid)


func _enter_port(p: Dictionary) -> void:
	if Renown.refuses(p.nation):                      # Stage 2.39
		hud.message("%s is shut to you: %s will have nothing to do with you.  (Your record: U)" % [p.name, TownNames.the_realm(p.nation)])
		return
	_current_port = p
	ship.dock_at_port(p, Vector2(ship.position.x, ship.position.z))
	Game.berth = [p.id, ship.position.x, ship.position.z]
	if Game.arrears > 0.0:                # payday (Stage 1.90)
		Economy.pay_wages()
		if Game.arrears > 0.0:
			var before := ship.crew_count
			ship.set_crew_mix(Economy.settle_arrears(ship.crew_mix))
			if before > ship.crew_count:
				hud.message("%d unpaid hand%s left the ship at %s." % [before - ship.crew_count, "" if before - ship.crew_count == 1 else "s", p.name])
	if ship.hp < ship.max_hp - 0.5: hud.message("Her hull is at %d of %d. The shipwright can mend her: Harbour." % [int(ship.hp), int(ship.max_hp)])
	Game.port_id = p.id
	if not Wrecks.in_tow().is_empty():                                  # Stage 2.63
		hud.message("The harbour's boats take %s in charge, and moor her out in the roads. She may lie here as long as you please.%s" % [Wrecks.text(Wrecks.in_tow()), "  The shipyard here has a slip that would hold her." if Wrecks.yard_rank(p.id) >= Wrecks.rank(Wrecks.in_tow().type) else ""])
		wrecks.arrive(p)
	if Game.visit(p.id):
		hud.message("%s is marked on your chart." % p.name)
		Skills.new_port(p)
	Quests.note("dock", {"port": p.id})
	port_screen.open(p, ship.type_id)
	var due := Quests.business(p.id)
	if not due.is_empty(): hud.message("You have business in %s: %s.  (Tavern)" % [p.name, ", ".join(due.map(func(q: Dictionary) -> String: return q.title))])
	for q: Dictionary in Quests.active:                  # (Stage 2.35: somebody ashore is waiting for him)
		if String(Quests.step(q).get("who", "")) != "" and Quests.step(q).get("port", "") == p.id: hud.message("%s: %s." % [q.title, Quests.step(q).text])
	SaveGame.write(0, save_state(), save_label())        # autosave on docking


func _on_set_sail() -> void:
	Quests.note("sail", {"port": String(_current_port.get("id", ""))})
	ship.docked = false
	ship.sail = 0
	if ship.oar_speed > 0.0:
		hud.message("Cast off. Raise sail with W, or press R to row clear of the harbour.")
	else:
		hud.message("Cast off. Raise sail with W — the crew needs a moment to set it.")
	wrecks.leave(_current_port)


func _on_go_ashore() -> void:
	Merchants.player = null
	Game.ship_type = ship.type_id
	Game.port_id = _current_port.id
	SaveGame.write(0, {"scene": "town"}, "Ashore in %s" % _current_port.name)     # autosave on going ashore
	Game.travel(Game.TOWN_SCENES[_current_port.id], "Going ashore in %s…" % _current_port.name)


## Stage 2.40: where along this port's quay she was moored last (INF: nowhere yet, the usual berth).
func _lay_at(p: Dictionary) -> Vector2:
	return Vector2(float(Game.berth[1]), float(Game.berth[2])) if Game.berth.size() == 3 and Game.berth[0] == p.get("id", "") else Vector2.INF


func _on_ship_selected(id: String) -> void:
	var said := ShipTrade.take(id)
	if said.is_empty(): return
	id = Game.ship_type
	ship.configure(id)
	Game.ship_hp = ship.hp
	ship.dock_at_port(_current_port, _lay_at(_current_port))
	_make_lantern()
	for t: String in said: hud.message(t)


## Day/night from the shared game clock, greyed by the weather where the ship is; lightning flashes.
func _update_sky(delta: float, force := false) -> void:
	var w := Weather.local
	var gloom := Weather.gloom(w)
	_sky_t -= 1.0
	var flashing := fx.flash > 0.01
	var sky_now := force or _sky_t <= 0.0 or flashing != _flashing
	if sky_now:
		_sky_t = 20.0                 # the sky is re-rendered only every ~20 frames (and at each flash)
	_flashing = flashing
	var L := SkyCycle.apply(sun, _env, Game.minutes, gloom, fx.flash, sky_now, 35.0, 1.1)
	var day: float = L.day
	var rain := Weather.rain_amount(w)
	fx.day = day
	fx.splash_at = Vector3(ship.position.x, 0.0, ship.position.z)
	fx.ships_near = [[ship.get_node("Model"), ship.type_id]] if rain > 0.01 and ship.has_node("Model") else []
	if rain > 0.01: fx.ships_near.append_array(npcs.near(ship.position, 110.0))
	_env.fog_density = 0.0002 * (1.0 + 14.0 * rain + 3.0 * gloom)
	wildlife.set_light(lerpf(0.34, 1.0, day) * lerpf(1.0, 0.72, gloom))
	wildlife.quiet = cine_focus != null or prologue != null
	ocean.set_light(lerpf(0.34, 1.0, day) * lerpf(1.0, 0.62, gloom) + fx.flash * 0.6, L.horizon, day * (1.0 - gloom))
	var cc := Color(1, 1, 1).lerp(Color(0.36, 0.38, 0.42), gloom)
	_cloud_mat.set_shader_parameter("albedo", cc)
	_cloud_mat.set_shader_parameter("emission", Color(0.32, 0.36, 0.42) * lerpf(0.08, 1.0, day) * lerpf(1.0, 0.15, gloom) + Color(0.5, 0.55, 0.65) * fx.flash)
	if _lantern:
		var night := 1.0 - day
		var dark := clampf(night + gloom * 0.6, 0.0, 1.0)
		_lantern.visible = dark > 0.15
		_lantern.light_energy = dark * 2.2


## The stern lantern is lit after dark and in foul weather.
## Ships meeting: a bump, a hard knock, or a disaster, said in the log when it is our ship.
func _on_collision(a: String, b: String, closing: float, da: float, db: float, involves_player: bool) -> void:
	if not involves_player:
		return
	var other := b if a == "your ship" else a
	var ours := da if a == "your ship" else db
	var theirs := db if a == "your ship" else da
	if ours < 1.0 and theirs < 1.0:
		hud.message("Brushed against a %s." % other)
	elif closing < 7.0:
		hud.message("Collided with a %s! Hull damaged (−%d)." % [other, int(round(ours))])
	else:
		hud.message("Rammed a %s at speed! Timbers stove in (−%d); theirs took %d." % [other, int(round(ours)), int(round(theirs))])


func _exit_tree() -> void:
	# leaving the sea (ashore, a loaded game, the main menu): the traffic stops tracking our ship
	Game.at_sea = false
	Captain.where = ""
	if Merchants.player == ship:
		Merchants.player = null
	if not Loading.active:
		get_tree().paused = false


## Stage 2.76: (the Esc menu) off whatever she is caught on, to the nearest open water.
func unstick() -> void:
	if prologue != null or ship.wrecked or boarding.active: return
	var here := Vector2(ship.position.x, ship.position.z)
	var clear := func(q: Vector2) -> bool:
		for k in 8:
			var e := q + Vector2.from_angle(k * PI / 4.0) * (ship.length * 0.7 + 8.0)
			if World.height_at(e.x, e.y) > -2.5: return false
		return World.height_at(q.x, q.y) < -3.0
	for ring in range(1, 60):
		var r := ring * 25.0 + ring * ring * 1.5
		for k in 16:
			var q := here + Vector2.from_angle(k * TAU / 16.0) * r
			if not clear.call(q): continue
			ship.position = Vector3(q.x, 0.0, q.y)
			ship.speed = 0.0
			ship.docked = false
			hud.message("Your hands have warped her off into open water.")
			return
	hud.message("There is no open water anywhere near.")


## Saving: where we are and how the ship lies (the rest of the player's state is in Game).
func save_state() -> Dictionary:
	return {"scene": "sea", "pos": [ship.position.x, ship.position.z], "heading": ship.heading, "speed": ship.speed,
		"sail": ship.sail, "sail_set": ship.sail_set, "docked": ship.docked, "port": _current_port.get("id", "lisbon"),
		"wrecked": ship.wrecked}


func save_label() -> String:
	var where := "Docked at %s" % _current_port.get("name", "?") if ship.docked else "At sea near %s" % _nearest_settlement().get("name", "?")
	return "%s  ·  %s" % [where, ship.stats.name]


func notify(text: String) -> void:
	hud.message(text)


func _restore(st: Dictionary) -> void:
	var p := World.port_by_id(String(st.get("port", Game.port_id)))
	if not p.is_empty():
		_current_port = p
	if bool(st.get("docked", false)):
		ship.dock_at_port(_current_port, _lay_at(_current_port))
		port_screen.open(_current_port, ship.type_id)
	else:
		ship.docked = false
		var pos: Array = st.get("pos", [ship.position.x, ship.position.z])
		ship.position = Vector3(float(pos[0]), 0.0, float(pos[1]))
		ship.heading = float(st.get("heading", ship.heading))
		ship.rotation.y = ship.heading
		ship.speed = float(st.get("speed", 0.0))
		ship.sail = int(st.get("sail", 0))
		ship.sail_set = float(st.get("sail_set", 0.0))
		if not Loading.active: terrain.update_around(ship.position, true)
		if bool(st.get("wrecked", false)):
			ship.apply_damage(ship.hp + 1.0)
	hud.message("Game loaded.")


## Quality settings that live in this scene: shadows, ambient occlusion, glow, view distance, vegetation.
func _apply_settings() -> void:
	Settings.apply_lighting(_env, sun, 260.0)
	terrain.view_radius = Settings.view("terrain")
	terrain.tree_range = Settings.view("trees")
	if _veg >= 0.0 and (absf(_veg - Settings.vegetation()) > 0.001):
		terrain.rebuild(ship.position)
	_veg = Settings.vegetation()


## A pirate fleet has turned on us.
func _on_pirates_hunting(f: Dictionary) -> void:
	var n := 0
	for s in f.ships:
		if s.state != "sinking": n += 1
	hud.message("Pirates! %s %s bearing down on you!" % [Merchants.short_name(f), "is" if n == 1 else "are"])


func _on_player_hit(damage: float, by: String) -> void:
	_shake = maxf(_shake, 0.25)
	ship.jolt(-ship.left() * (1.0 if randf() < 0.5 else -1.0), 4.0)
	if Time.get_ticks_msec() / 1000.0 - _hit_msg_t > 4.0:
		_hit_msg_t = Time.get_ticks_msec() / 1000.0
		hud.message("Hit by %s! (−%d)" % [by if by != "" else "gunfire", int(round(damage))])


## A coastal patrol near us signalled its port, which sent help.
func _on_backup_called(patrol: Dictionary, help: Dictionary) -> void:
	if (Merchants.lead_pos(patrol) as Vector2).distance_to(Vector2(ship.position.x, ship.position.z)) > 1500.0:
		return
	hud.message("The %s patrol signals for help — %s puts out %s." % [World.port_by_id(patrol.from).name, World.port_by_id(patrol.from).name, Merchants.short_name(help).to_lower()])


## An NPC ship went down near us.
func _on_npc_sunk(f: Dictionary, s: Dictionary, cause: String) -> void:
	if (s.pos as Vector2).distance_to(Vector2(ship.position.x, ship.position.z)) > 900.0:
		return
	var role: String = f.get("role", "")
	var who := "A merchant %s" % World.ships[s.type].name.to_lower()
	if role == "pirate":
		who = ("The pirate galleon" if f.get("bounty", false) else "A corsair %s" % World.ships[s.type].name.to_lower())
	elif role == "patrol":
		who = "A patrol %s" % World.ships[s.type].name.to_lower()
	hud.message("%s goes down%s!" % [who, " under the guns" if cause == "gunfire" else ""])


## Hulls struck somewhere: splinters and spray where it happened (if it is near enough to see); a jolt and a
## shaking camera when one of them is ours.
func _on_impact(at: Vector2, _normal: Vector2, closing: float, involves_player: bool) -> void:
	var cam_pos: Vector3 = rig.cam.global_position
	if Vector2(cam_pos.x, cam_pos.z).distance_to(at) < 900.0:
		ImpactFX.spawn(self, Vector3(at.x, World.wave_height(at.x, at.y) + 0.8, at.y), closing)
	if involves_player:
		var away := Vector2(ship.position.x, ship.position.z) - at
		var push := Vector3(away.x, 0, away.y).normalized() if away.length() > 0.1 else -ship.forward()
		ship.jolt(push, closing * 2.0)
		_shake = maxf(_shake, clampf(closing / 8.0, 0.15, 1.2))


## Our hull struck land or a quay.
func _on_struck(at: Vector3, impact: float, damage: float) -> void:
	ImpactFX.spawn(self, Vector3(at.x, World.wave_height(at.x, at.z) + 0.6, at.z), impact, true)
	_shake = maxf(_shake, clampf(impact / 8.0, 0.1, 1.2))
	if damage >= 1.0 and not ship.wrecked:
		hud.message("Struck the shore! Planking sprung (−%d)." % int(round(damage)))


## Our ship foundered: she settles low in the water and lies there until the crew signal for rescue.
var _fled: Abandon
func _on_sank() -> void:
	ship.sail = 0
	ship.rowing = false
	var p := _nearest_settlement()
	hud.message("Your ship has sunk! Her hull is stove in and she settles low in the water.")
	hud.show_wreck(true, p.name)
	if ship.crew and _fled == null: _fled = Abandon.begin(ship.crew, self, ship.beam, ship.length)          # (Stage 2.68: her people take to the water)
	if _fled: _fled.keeps = true


func _nearest_settlement() -> Dictionary:
	var best: Dictionary = {}
	var bd := INF
	var here := Vector2(ship.position.x, ship.position.z)
	for p in World.ports:
		var d := Vector2(p.ring[0], p.ring[1]).distance_to(here)
		if d < bd:
			bd = d
			best = p
	return best


## Rescued: the crew are taken off and landed at the nearest port, the captain with only a rowboat to his name
## (Stage 1.62; was a barca) -- he rows himself until he can buy or recover a ship. The wreck is left where she
## lies (Game.wreck), to be recovered one day.
var _rescuing := false
func _rescue() -> void:
	if not ship.wrecked or _rescuing:
		return          # F pressed again while the rescue is fading in
	_rescuing = true
	var p := _nearest_settlement()
	Game.wreck = {"type": ship.type_id, "build": Game.ship_build, "given": Game.ship_name, "pos": Vector2(ship.position.x, ship.position.z), "heading": ship.heading, "port": p.id,
		"cargo": Game.cargo.duplicate(), "fittings": ShipFittings.of(-1)}      # her hold and her components go down with her (kept for salvage in a later stage)
	Wrecks.lost_own(Game.wreck)
	hud.show_wreck(false)
	hud.fade_through("A passing boat takes off the crew.\nThey are landed at %s." % p.name, func():
		_place_wreck()
		if _fled:
			if is_instance_valid(_fled): _fled.finish()
			_fled = null
			ship.crew = null
		Game.ship_hp = -1.0
		Game.crew_mix = {"novice": 1}        # the one place in a rowboat: the captain at the oars
		Game.ship_type = "rowboat"
		Game.ship_build = {}
		Game.ship_name = ""
		Game.ship_relic = ""
		Game.fittings = {}
		ship.configure("rowboat")
		Game.cargo = {}
		Quests.cargo_lost.call_deferred()
		Game.arrears = 0.0
		Game.unpaid = 0.0
		Game.promised = false
		_make_lantern()
		_current_port = p
		Game.port_id = p.id
		ship.dock_at_port(p)
		terrain.update_around(ship.position, true)
		rig.reset_view()
		port_screen.open(p, ship.type_id)
		Captain.hurt(25.0, 0.4)                      # (Stage 1.89: half drowned)
		hud.message("Rescued and landed at %s with nothing but a rowboat. Recover your ship or buy another." % p.name)
		_rescuing = false)


## Stage 1.31: the ship is taken (boarded and every hand lost). The captain is landed at the nearest port with a
## rowboat (Stage 1.62; was a barca), as after a wreck, but there is no wreck to recover: she sails on under other colours.
## `text` has a %s for the port's name.
func lose_ship(text: String) -> void:
	if _rescuing:
		return
	_rescuing = true
	var p := _nearest_settlement()
	hud.fade_through(text % p.name, func():
		Game.ship_hp = -1.0
		Game.crew_mix = {"novice": 1}        # the one place in a rowboat: the captain at the oars
		Game.ship_type = "rowboat"
		Game.ship_build = {}
		Game.ship_name = ""
		Game.ship_relic = ""
		Game.fittings = {}
		ship.configure("rowboat")
		Game.cargo = {}
		Quests.cargo_lost.call_deferred()
		Game.arrears = 0.0
		Game.unpaid = 0.0
		Game.promised = false
		_make_lantern()
		_current_port = p
		Game.port_id = p.id
		ship.dock_at_port(p)
		terrain.update_around(ship.position, true)
		rig.reset_view()
		port_screen.open(p, ship.type_id)
		hud.message("Landed at %s with nothing but a rowboat. Buy a ship when you can." % p.name)
		_rescuing = false)


## The player's abandoned wreck, lying low in the water where she foundered; merchant ships steer round her.
func _place_wreck() -> void:
	if _wreck_node:
		_wreck_node.queue_free()
		_wreck_node = null
	Merchants.wrecks.clear()
	if Game.wreck.is_empty():
		return
	var st: Dictionary = World.ships[Game.wreck.type]
	var pos: Vector2 = Game.wreck.pos
	var h: float = Game.wreck.heading
	Merchants.wrecks.append([pos, h, float(st.length), float(st.beam)])
	var m := (load(Ship.model_path(Game.wreck.type)) as PackedScene).instantiate() as Node3D
	ToonMaterials.apply(m)
	Shipwright.dress(m, Game.wreck.type, Game.wreck.get("build", {}))
	ShipGuns.wear(m, 0.0, 1.0)
	_wreck_node = Node3D.new()
	_wreck_node.name = "Wreck"
	_wreck_node.add_child(m)
	add_child(_wreck_node)
	var depth := clampf(float(st.beam) * 0.42 + float(st.length) * 0.03, 1.8, 4.2)
	_wreck_node.position = Vector3(pos.x, -0.3 - depth, pos.y)
	_wreck_node.rotation = Vector3(-0.07, h, 0.2)
	# her canvas is gone: furl what the model carries
	for n in m.find_children("*", "MeshInstance3D", true, false):
		var nm := String(n.name).to_lower()
		if "sail" in nm or "flag" in nm or "pennant" in nm:
			n.visible = false


func _make_lantern() -> void:
	if _lantern:
		_lantern.queue_free()
	_lantern = OmniLight3D.new()
	_lantern.light_color = Color(1.0, 0.72, 0.4)
	_lantern.omni_range = 16.0
	_lantern.shadow_enabled = false
	ship.add_child(_lantern)
	var stand := ship.find_child("HelmStand", true, false) as Node3D
	var p := Vector3(0, 4.0, ship.length * 0.45)
	if stand:
		p = ship.to_local(stand.global_position) + Vector3(0, 2.6, 1.0)
	_lantern.position = p


func _make_clouds() -> void:
	var mat := ToonMaterials.make(Color(1, 1, 1))
	mat.set_shader_parameter("emission", Color(0.32, 0.36, 0.42))
	mat.set_shader_parameter("shade_softness", 0.35)
	_cloud_mesh = SphereMesh.new()
	_cloud_mesh.radial_segments = 12
	_cloud_mesh.rings = 6
	_cloud_mat = mat


## Stage 1.44: clouds are made tile by tile round the camera (each 4 km tile from its own seed, so a tile always looks
## the same), and dropped when it moves away -- at the old density of 420 clouds per 18.75 x 14.25 km, the whole map
## made at the start was tens of thousands of clouds and a long wait. Each tile is drawn to 9 km (visibility range).
const CLOUD_TILE := 4000.0
const CLOUD_REACH := 3                     # tiles each side of the camera's
const CLOUDS_PER_TILE := 420.0 * CLOUD_TILE * CLOUD_TILE / (18750.0 * 14250.0)
## Stage 1.51: the world wraps round. When the player sails across the seam (165 W) he is moved round the globe by its
## whole circumference, back into the map's one turn of it, and everything that goes with him -- his escorts and
## prizes, the terrain already built round him, the camera and the clouds -- moves the same way. The seam lies in open
## sea and every lookup wraps, so nothing on screen changes.
func _wrap_player() -> void:
	if World.wrap_w == 0.0:
		return
	var x := ship.position.x
	var dx := 0.0
	if x < World.x0:
		dx = World.wrap_w
	elif x >= World.x0 + World.wrap_w:
		dx = -World.wrap_w
	if dx == 0.0:
		return
	if _debug.has("log"): print("WRAP the player moved %+.0f m round the world at z %.0f" % [dx, ship.position.z])
	ship.position.x += dx
	rig.cam.global_position.x += dx
	if cine_focus != null:
		cine_focus = cine_focus + Vector3(dx, 0, 0)
	terrain.shift(dx)
	Merchants.shift_player_side(dx)
	helmsman.shift(dx)
	$Wake._pts.clear()
	for key: Vector2i in _cloud_tiles.keys():
		if _cloud_tiles[key] != null: _cloud_tiles[key].queue_free()
	_cloud_tiles.clear()
	_cloud_at = Vector2i(1 << 30, 0)
	World.update_height_window(Vector2(rig.cam.global_position.x, rig.cam.global_position.z), true)
	ocean.follow(rig.cam.global_position, sun.global_transform.basis.z)


var _cloud_mesh: SphereMesh
var _cloud_tiles := {}                     # Vector2i -> MultiMeshInstance3D (or null where the tile has none)
var _cloud_at := Vector2i(1 << 30, 0)


func _update_clouds(p: Vector3) -> void:
	var at := Vector2i(int(floor(p.x / CLOUD_TILE)), int(floor(p.z / CLOUD_TILE)))
	if at == _cloud_at:
		return
	_cloud_at = at
	for key: Vector2i in _cloud_tiles.keys():
		if absi(key.x - at.x) > CLOUD_REACH + 1 or absi(key.y - at.y) > CLOUD_REACH + 1:
			if _cloud_tiles[key] != null: _cloud_tiles[key].queue_free()
			_cloud_tiles.erase(key)
	var wr := World.terrain_rect()
	for dz in range(-CLOUD_REACH, CLOUD_REACH + 1):
		for dx in range(-CLOUD_REACH, CLOUD_REACH + 1):
			var key := at + Vector2i(dx, dz)
			if not _cloud_tiles.has(key):
				_cloud_tiles[key] = _cloud_tile(key, wr)


func _cloud_tile(key: Vector2i, wr: Vector4) -> MultiMeshInstance3D:
	var x0 := key.x * CLOUD_TILE
	var z0 := key.y * CLOUD_TILE
	if x0 + CLOUD_TILE < wr.x or x0 > wr.x + wr.z or z0 + CLOUD_TILE < wr.y or z0 > wr.y + wr.w:
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(key.x * 7919 + 1502, key.y))
	var n := int(CLOUDS_PER_TILE + rng.randf())
	var origin := Vector3(x0 + CLOUD_TILE * 0.5, 0.0, z0 + CLOUD_TILE * 0.5)
	var xforms: Array = []
	for i in n:
		var c := Vector3(rng.randf_range(x0, x0 + CLOUD_TILE), rng.randf_range(420, 620), rng.randf_range(z0, z0 + CLOUD_TILE))
		for j in rng.randi_range(4, 7):
			var r := rng.randf_range(35, 75)
			var b := Basis().scaled(Vector3(r * 1.5, r * 0.6, r))
			xforms.append(Transform3D(b, c - origin + Vector3((j - 3) * 55 + rng.randf_range(-15, 15), rng.randf_range(0, 18), rng.randf_range(-30, 30))))
	if xforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _cloud_mesh
	mm.instance_count = xforms.size()
	for k in xforms.size():
		mm.set_instance_transform(k, xforms[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _cloud_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.position = origin
	mmi.visibility_range_end = 9000.0
	add_child(mmi)
	return mmi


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
	if _debug.has("time"):
		var hm: PackedStringArray = String(_debug.time).split(":")
		Game.minutes = float(hm[0]) * 60.0 + (float(hm[1]) if hm.size() > 1 else 0.0)
	if _debug.has("timescale"):
		Game.time_scale = float(_debug.timescale)
	if _debug.has("enginescale"):
		Engine.time_scale = float(_debug.enginescale)       # developer tool: run the whole game faster
	if _debug.has("fp"):
		# --fp=yaw,pitch: the captain's eyes, head turned by yaw (radians, + to port) and pitch
		var fpv: PackedStringArray = String(_debug.fp).split(",")
		rig.call_deferred("set_first_person", true)
		rig.set_deferred("fp_yaw", float(fpv[0]) if fpv.size() > 0 and fpv[0] != "" else 0.0)
		rig.set_deferred("fp_pitch", float(fpv[1]) if fpv.size() > 1 else -0.05)
	if _debug.has("hidehud"):
		hud.visible = false


func _debug_tick() -> void:
	if _debug.has("lookport"):
		# --lookport=id,yaw,pitch,dist[,along]: a fixed camera on a port's waterfront (yaw 0 = from the sea)
		var v: PackedStringArray = String(_debug.lookport).split(",")
		var pp := World.port_by_id(v[0])
		var tn := Vector2(pp.town[0], pp.town[1])
		var dk := Vector2(pp.dock[0], pp.dock[1])
		var o := (dk - tn).normalized()
		var f2 := tn.lerp(dk, 0.5) + Vector2(-o.y, o.x) * (float(v[4]) if v.size() > 4 else 0.0)
		var yaw := deg_to_rad(float(v[1]))
		var pitch := deg_to_rad(float(v[2]))
		var dir2 := o.rotated(yaw)
		var f3 := Vector3(f2.x, 2.0, f2.y)
		rig.set_process(false)
		cine_focus = f3
		rig.cam.global_position = f3 + Vector3(dir2.x * cos(pitch), sin(pitch), dir2.y * cos(pitch)) * float(v[3])
		rig.cam.look_at(f3, Vector3.UP)
		if _frame == 2: terrain.update_around(f3, true)
	if _debug.has("worldmap") and _frame == 4:
		port_screen.close()
		world_map.open()
	if _debug.has("worldmap") and _frame == 8:
		# --worldmap=<zoom: times the closest scale>[,<dx m>,<dz m>]: the World Map open (e.g. --worldmap=1, =999)
		var wv: PackedStringArray = String(_debug.worldmap).split(",")
		world_map.set_zoom(float(wv[0]))
		if wv.size() >= 3:
			world_map._center += Vector2(float(wv[1]), float(wv[2]))
			world_map._clamp()
	if _debug.has("porttab") and _frame == 3:
		# e.g. --porttab=1 (market) after buying a little, to show a laden hold
		if _debug.has("buysome"):
			Economy.player_buy(_current_port.id, "salt", 8)
			Economy.player_buy(_current_port.id, "pepper", 3)
		port_screen._tabs.current_tab = int(_debug.porttab)
	if _debug.has("boarddemo"):
		# --boarddemo=merchant|pirate[,frame]: a hostile ship laid alongside, and the boarding begun at that frame
		# (merchant: we board a coastal trader; pirate: a corsair fusta boards us)
		var bv: PackedStringArray = String(_debug.boarddemo).split(",")
		var at := int(bv[1]) if bv.size() > 1 else 20
		if _frame == 2:
			var here := Vector2(ship.position.x, ship.position.z)
			var bf: Dictionary = Merchants.debug_pirates_at("fusta", here + Vector2(12, 0), ship.heading, true) if bv[0] == "pirate" \
				else Merchants.debug_fleet_from("lisbon", "caravels", 1, true)
			var bs: Dictionary = bf.ships[0]
			var side := Vector2(cos(ship.heading), -sin(ship.heading))
			bs.pos = here + side * (ship.beam * 0.5 + float(bs.B) * 0.5 + 2.5)
			bs.heading = ship.heading
			bs.speed = 0.0
			bs.held = true
			bf.foes["player"] = 999.0
			bf.cargo = {"wine": 10.0}
			_debug["_bf"] = bf
		if _frame == at and _debug.has("_bf"):
			var bf2: Dictionary = _debug["_bf"]
			(bf2.ships[0] as Dictionary).erase("held")
			boarding.start(bv[0] != "pirate", bf2, bf2.ships[0])
	if _debug.has("fleetdemo") and _frame == 3:
		# --fleetdemo: a prize caravel with a thin crew and some wine joins the fleet, and the Fleet screen opens
		var df: Dictionary = Merchants.debug_fleet_from("lisbon", "caravels", 1, true)
		var dsh: Dictionary = df.ships[0]
		df.ships.erase(dsh)
		Merchants.fleets.erase(df)
		dsh.mix = {"veteran": 3, "experienced": 4}
		dsh.pos = Vector2(ship.position.x, ship.position.z) + Vector2(30, 30)
		Fleet.add_ship(dsh, {"wine": 14.0, "food": 3.0})
		Game.cargo["salt"] = 6.0
		fleet_panel.open()
	if _debug.has("wreck") and _frame == int(_debug.wreck):
		ship.apply_damage(ship.hp + 1.0)
	if _debug.has("savetown") and _frame == 20:
		SaveGame.write(4, {"scene": "town", "pos": [3.0, 1.2, -6.0], "facing": 1.0}, "Ashore in Lisbon")
		SaveGame.load_slot(4)
	if _debug.has("savetest"):
		# save at sea, load it back, and check we come back where we were
		if Game.debug_trips == 0 and _frame == 20:
			ship.docked = false
			ship.position = Vector3(ship.position.x - 300.0, 0.0, ship.position.z + 120.0)
			ship.heading = 1.1
			ship.sail = 2
			ship.set_crew_count(13)
			Game.minutes = 15.0 * 60.0
			print("SAVETEST saving at ", ship.position, " heading ", ship.heading, " crew ", ship.crew_mix, " ok=", SaveGame.write(5, save_state(), save_label()))
			print("SAVETEST header ", SaveGame.describe(SaveGame.peek(5)))
			Game.debug_trips = 1
			ship.position = Vector3.ZERO
			Game.minutes = 0.0
			SaveGame.load_slot(5)
		elif Game.debug_trips == 1 and _frame == 20:
			print("SAVETEST loaded at ", ship.position, " heading ", ship.heading, " sail ", ship.sail, " docked ", ship.docked, " crew ", ship.crew_mix, " time ", Game.clock_text())
			SaveGame.delete(5)
			get_tree().quit()
	if _debug.has("firespam") and _frame == 30:
		# hammer the fire keys (and other keys) the way an impatient player would
		for i in 200:
			for key in [KEY_Q, KEY_E, KEY_W, KEY_S, KEY_R, KEY_F]:
				var ev := InputEventKey.new()
				ev.physical_keycode = key
				ev.pressed = true
				Input.parse_input_event(ev)
				var up := InputEventKey.new()
				up.physical_keycode = key
				up.pressed = false
				Input.parse_input_event(up)
				if key == KEY_Q or key == KEY_E:
					var r := Combat.player_fire("port" if key == KEY_Q else "starboard")
					if r == "loading":
						hud.message("The %s guns are still loading." % ("port" if key == KEY_Q else "starboard"))
		print("FIRESPAM done, messages on screen: ", hud._log.get_child_count())
	if _debug.has("crewlog") and _frame % 120 == 0:
		var modes := []
		for m in ship.crew.sailors:
			if m.get("aboard", true): modes.append("%s/%s" % [m.job, m.get("mode", "work")])
		print("CREWLOG t=%.0f %s" % [Time.get_ticks_msec() / 1000.0 * Engine.time_scale, modes])
	if _debug.has("hplog") and _frame % 20 == 0:
		print("HP p=(%.0f,%.0f) t=%d hp=%.0f/%.0f wrecked=%s y=%.2f spd=%.1f type=%s port=%s shake=%.2f" % [ship.position.x, ship.position.z, _frame, ship.hp, ship.max_hp, ship.wrecked, ship.position.y, ship.speed, ship.type_id, _current_port.get("id", ""), _shake])
	if _debug.has("quitat") and _frame == int(_debug.quitat):
		get_tree().quit()
	if _debug.has("crew") and _frame == 2:
		# --crew=N hands aboard (or N% with a trailing %)
		var cs: String = _debug.crew
		ship.set_crew_count(int(float(cs.trim_suffix("%")) * float(ship.stats.crew_max) / 100.0) if cs.ends_with("%") else int(cs))
		print("CREW ", ship.crew_count, "/", ship.stats.crew_max, " shown ", ship.crew.sailors.filter(func(m): return m.get("aboard", true)).size(), "/", ship.crew.sailors.size(), " sailors, ", ship.crew.rowers.filter(func(m): return m.get("aboard", true)).size(), "/", ship.crew.rowers.size(), " rowers")
	if _debug.has("crewkind") and _frame == 1:
		# dress our own crew as corsairs (or merchants), to look at them up close: --crewkind=pirate|merchant
		var o := {"rowers": true}
		if _debug.crewkind == "pirate":
			o.merge({"region": "maghreb", "captain": "corsair_captain", "parrot": true})
		else:
			o.region = _debug.crewkind if Clothing.data().regions.has(_debug.crewkind) else "iberia"
		var model: Node3D = ship.crew.get_parent()
		ship.crew.queue_free()
		ship.crew = preload("res://scripts/crew.gd").new()
		model.add_child(ship.crew)
		ship.crew.setup(ship, o)
		ship.set_crew_count(ship.crew_count)
	if _debug.has("pirate") and _frame == int(_debug.get("pirateat", "2")):
		# --pirate=kind[,dist[,bearing]]: corsairs that many metres off (bearing from our bow, radians), after us
		var pa := String(_debug.pirate).split(",")
		var dist := float(pa[1]) if pa.size() > 1 else 260.0
		var brg := float(pa[2]) if pa.size() > 2 else PI * 0.5
		var hh := ship.heading + brg
		var at := Vector2(ship.position.x, ship.position.z) + Vector2(-sin(hh), -cos(hh)) * dist
		var ph := ship.heading + (float(pa[3]) if pa.size() > 3 else 0.0)
		var pf := Merchants.debug_pirates_at(pa[0], at, ph, not _debug.has("pirateidle"))
		print("PIRATES ", pa[0], " at ", at, " id ", pf.get("id", -1))
	if _debug.has("fire") and _frame >= int(_debug.fire) and _frame % 60 == int(_debug.fire) % 60:
		print("FIRE port ", Combat.player_fire("port"), " starboard ", Combat.player_fire("starboard"))
	if _debug.has("combatlog") and _frame % 60 == 0:
		var line := "COMBAT t=%d hp=%.0f shots=%s" % [_frame, ship.hp, str(Combat.log_counts)]
		for f in Merchants.fleets:
			if f.get("role", "") == "pirate" and f.mode != "prowl":
				var hps := []
				for sh in f.ships: hps.append("%s %.0f %s" % [sh.type, sh.hp, sh.state])
				line += " | %s %s d=%.0f %s" % [f.kind, f.mode, (Merchants.lead_pos(f) as Vector2).distance_to(Vector2(ship.position.x, ship.position.z)), hps]
		print(line)
	if _debug.has("rescue") and _frame == int(_debug.rescue):
		_rescue()
	if _debug.has("crashfx") and _frame == int(_debug.get("frames", "90")) - int(_debug.get("fxlead", "3")):
		# a crash effect off the bow, to look at: --crashfx=closing speed (m/s)
		var f := ship.forward()
		var at := ship.position + f * (ship.length * 0.5 + 3.0)
		ImpactFX.spawn(self, Vector3(at.x, 0.8, at.z), float(_debug.crashfx), _debug.has("crashland"))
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
	if _debug.has("fleet") and _frame == 2:
		# a merchant fleet weighing anchor next to us: --fleet=kind[,ships]  (--fleetport: leave it at anchor)
		var fa: PackedStringArray = String(_debug.fleet).split(",")
		var df: Dictionary = Merchants.debug_fleet_from(_current_port.id, fa[0], int(fa[1]) if fa.size() > 1 else 0, not _debug.has("fleetport"))
		if not df.is_empty() and _debug.has("fleetahead"):
			for k in int(_debug.fleetahead):
				Merchants._process(0.25)
		if not df.is_empty() and _debug.has("fleetfollow"):
			# park our ship abeam of the fleet's middle, to look at it
			var poses: Array = Merchants.ship_poses(df)
			var mid: Vector2 = poses[poses.size() / 2][0]
			var hd: float = poses[poses.size() / 2][1]
			var abeam := Vector2(-cos(hd), sin(hd)) * float(_debug.fleetfollow)
			ship.position = Vector3(mid.x + abeam.x, 0.0, mid.y + abeam.y)
			ship.heading = hd
			ship.rotation.y = hd
		if not df.is_empty() and _debug.has("ram"):
			# bear down on the fleet leader's beam at full speed: --ram=distance
			var lp3: Vector2 = Merchants.lead_pos(df)
			var lh3: float = Merchants.lead_heading(df)
			var side := Vector2(-cos(lh3), sin(lh3))
			var st := lp3 + side * float(_debug.ram)
			ship.position = Vector3(st.x, 0.0, st.y)
			ship.heading = atan2(side.x, side.y)
			ship.rotation.y = ship.heading
			ship.docked = false
			ship.sail = 3
			ship.sail_set = 1.0
			ship.speed = ship.max_speed * 0.8
		if not df.is_empty() and _debug.has("blockfleet"):
			# put our ship square across the fleet leader's bows, to watch it go round
			var lp: Vector2 = Merchants.lead_pos(df)
			var lh: float = Merchants.lead_heading(df)
			var fw := Vector2(-sin(lh), -cos(lh))
			var at := lp + fw * float(_debug.blockfleet)
			ship.position = Vector3(at.x, 0.0, at.y)
			ship.heading = lh + PI / 2.0
			ship.rotation.y = ship.heading
	if _debug.has("npclog") and _frame % 120 == 1:
		print("MERCHANTS fleets=%d arrivals=%d collisions=%d sunk=%d" % [Merchants.fleets.size(), Merchants.arrivals, Merchants.collisions, Merchants.sunk])
		for f in Merchants.fleets:
			var lp2: Vector2 = Merchants.lead_pos(f)
			print("FLEET %2d %-9s %-9s %d ships %-5s %-10s -> %-10s lead=(%.0f,%.0f) seg=%d/%d spd=%.1f scatter=%.0f blocked=%.1f detours=%d" % [f.id, f.nation, f.kind, (f.ships as Array).size(), f.state, f.from, f.to, lp2.x, lp2.y, f.seg, (f.path as PackedVector2Array).size(), float(f.ships[0].speed), f.scatter, f.blocked, f.detours])
	if _debug.has("berthcheck") and _frame == 5:
		# every port: a berth for the largest hull, clear water, near its docking ring
		for p in World.ports:
			var b: Dictionary = World.find_berth(p, 40.0, 9.0)
			var ring := Vector2(p.ring[0], p.ring[1])
			print("BERTH %-10s %-8s blocked=%s ring_dist=%.0f" % [p.id, p.get("kind", "?"), World.hull_blocked(b.pos, b.heading, 40.0, 9.0), (b.pos as Vector2).distance_to(ring)])
		get_tree().quit()
	if _debug.has("steer"):
		var f := _frame / 60.0
		ship.turn_input = 1.0 if f > 10.0 and f < 11.0 else 0.0

	if _debug.has("bolt") and _frame == int(_debug.get("frames", "90")) and not Weather.cells.is_empty():
		Weather.lightning.emit(Weather.cells[0].pos + Vector2(420, 60), 1.0)
	if _debug.has("shot") and _frame == int(_debug.get("frames", "90")):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_debug.shot)
		print("SHOT ", _debug.shot, " speed=", ship.speed, " pos=", ship.position)
		# Stage 1.55: what the frame cost the renderer (for the LOD comparisons)
		print("RENDER primitives %d, draw calls %d, objects %d" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
		get_tree().quit()
