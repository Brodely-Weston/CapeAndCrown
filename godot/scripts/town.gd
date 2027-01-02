extends Node3D
## A town on foot. Stage 1.78: made from the town the open world has there (scripts/town_walk.gd) -- Lisbon first -- so
## its quay, lanes, houses, walls and hills are the ones seen from the sea, and every building is entered by its door;
## its roof (and any storey above you) is cut away while you're inside. The clock runs -- a day lasts 24 real minutes --
## with lanterns at night and townsfolk who follow their daily round.

const DOOR_NAMES := {"Captain": "Your house", "Chapel": "Convent Chapel of the Carmo", "Guard": "Guard tower", "Store": "Quay warehouse", "Timber": "Timber shed"}

## Lisbon's (another town's: data/town_names.json, scripts/town_names.gd). Per building: sign text, short map label, keeper title and what they say for now.
const BUILDINGS := {
	"Palace": {"sign": "Paço da Ribeira", "name": "Royal Palace (Paço da Ribeira)", "map": "Palace", "keeper": "Royal Chamberlain",
		"line": "[worried] Mind the plaster, Captain, it is hardly dry. His Majesty King Manuel keeps his bed at the Alcáçova until the last masons are gone, but it is in this hall that he will hear of distant shores. Come back when you have discoveries to report."},
	"Shipyard": {"sign": "Ribeira das Naus", "name": "Royal Shipyard", "map": "Shipyard", "keeper": "Master Shipwright",
		"line": "[smile] Every nau bound for the Indies is laid down on these slips. Tell me what she is to do, Captain, and I will tell you what wood to build her of."},
	"Foundry": {"sign": "Fundição de Artilharia", "name": "Gunfoundry (Fundição de Artilharia)", "map": "Guns", "keeper": "Master Gunfounder",
		"line": "[stern] Mind your sleeves, Captain, that one is still warm. Bronze is honest: it tells you before it bursts. Iron does not. Guns, balls, and an old piece made good again: that is what we do here."},
	"Guild": {"sign": "Casa da Índia", "name": "Trade House (Casa da Índia)", "map": "Trade", "keeper": "Factor of the Casa",
		"line": "[stern] All the pepper of the Indies passes through this house. Trade contracts and commissions will be offered at this desk."},
	"Market": {"sign": "Market", "name": "Market Square", "map": "Market", "keeper": "Market Trader",
		"line": "[happy] Bread! Cheese! Sardines, still looking at you! Whatever you mean to walk on, Captain, buy it before you walk. (Cargo is bought and sold from your ship.)"},
	"Tavern": {"sign": "Tavern", "name": "Tavern — The Anchor & Lantern", "map": "Tavern", "keeper": "Tavern Keeper",
		"line": "[smile] Sailors drink here between voyages. If there's work to be had, it's on the board there. And if there's talk, it's here at the counter."},
	"Inn": {"sign": "Inn", "name": "Inn", "map": "Inn", "keeper": "Innkeeper",
		"line": "[smile] A bed for the night, Captain? Clean straw, and nobody else in it. Or sit, and I'll bring you something hot."},
	"Church": {"sign": "Sé de Lisboa", "name": "Lisbon Cathedral (Sé)", "map": "Sé", "keeper": "Priest",
		"line": "[calm] Mariners light a candle here before sailing for the open sea. May God grant you fair winds."},
	"Outfitter": {"sign": "Outfitter", "name": "Outfitter", "map": "Shop", "keeper": "Outfitter",
		"line": "[smile] Compasses, quadrants and lanterns — equipment for your voyages will be sold here. For charts, ask at the chartmaker's by the Casa. If you'd change your clothes, Captain, there's a glass and a screen at the back.  (O)"},
	"Bank": {"sign": "Money Changer", "name": "Money Changer", "map": "Bank", "keeper": "Money Changer",
		"line": "[sly] Cruzados, ducats, dobras — I change them, I keep them, and I lend them to honest men."},
	"Apothecary": {"sign": "Botica", "name": "Apothecary (Botica)", "map": "Physic", "keeper": "Apothecary",
		"line": "[thoughtful] Wounds, fevers, fluxes and the melancholy. The first three I can sell you something for. A captain ought to carry linen and salve at the least: the surgeon is always ashore when he's wanted."},
	"Council": {"sign": "Casa da Câmara", "name": "Town Hall (Casa da Câmara)", "map": "Town Hall", "keeper": "Alderman",
		"line": "[thoughtful] The price of bread, the width of the streets, whose pig that was. That is what the town is governed by, Captain, not by charts. If you have a complaint, it is the third bench. If you have a gift, it is this desk."},
	"Hospital": {"sign": "Hospital de Todos os Santos", "name": "All Saints' Hospital", "map": "Hospital", "keeper": "Infirmarian",
		"line": "[calm] King João laid the first stone and King Manuel means to finish it: every sick man with a bed to himself, whoever he is. You look well enough. Keep it so, and bring your sailors home the same."},
	"Chartmaker": {"sign": "Mestre de Cartas", "name": "Chartmaker (Mestre de Cartas)", "map": "Charts", "keeper": "Chartmaker",
		"line": "[sly] Every pilot who comes home sits in that chair and tells me where he has been. I draw no coast that a Christian of my acquaintance hasn't seen: past Malabar, or the far side of Vera Cruz, you'll get sea monsters elsewhere, but not from me."},
}

@onready var player: CharacterBody3D = $Player
@onready var cam_rig := $CameraRig
@onready var hud := $HUD
@onready var sun: DirectionalLight3D = $Sun
@onready var env: Environment = $WorldEnvironment.environment

var visits: TownVisits           # Stage 2.55: doors, and good neighbours
var gifts: CanvasLayer
var _door := {}
var steps_: Footsteps
var town: TownWalk
var folk: Townsfolk
var ships: Array = []          # {node, phase}
var ship: Node3D
var exit_zone: Node3D
var _inside := ""
var _level := 0
var _near: Dictionary = {}
var _near_is_keeper := false
var _at_exit := false
var _t := 0.0
var _sky_t := 0.0
var sky: TownSky                 # Stage 2.68
var _flashing := false
var fx: WeatherFX
var shores: Node3D
var ready_to_play := false
var _arrived_by := ""
var _room := {}
var _was := {}                  # the room he was last in
var _indoors_light := 1.0
var _debug := {}
var _frame := 0
var _leaving := false
var pause: CanvasLayer
var prologue: CanvasLayer      # Stage 2.42: the scene of his first morning, while it plays (scripts/waking.gd; so named as in main.gd: there is no saving meanwhile)
var _first_morning := false
var _farewell := false         # the first errand is done: as the talk ends, the closing film (scripts/prologue.gd)
var record: CanvasLayer        # Stage 2.39: his record (U)
var journal: CanvasLayer       # Stage 1.86: errands in hand (J), and the tavern's request board (scripts/quest_panel.gd)
var _port := {}                # the port this town is (Stage 2.34)
var _board_at := Vector3.INF
var inventory: CanvasLayer      # Stage 1.89: his belongings, P
var shipyard: CanvasLayer       # Stage 2.12: ships built to order
var bank: CanvasLayer            # Stage 2.86: money changed, kept and lent
var yard: CanvasLayer           # Stage 2.44: ships, armour and sails, or guns and shot, across the counter
var fittings: CanvasLayer       # ... and what his ship has fitted
var big_map: CanvasLayer        # ... the whole town on a sheet (M)
var shop: CanvasLayer           # ...and what somebody has to sell
var _boards: Array[Vector3] = []
var _bed_at := Vector3.INF       # his own bed
var _at_bed := false
var _asleep := false
var _at_board := false
var _mark: Node3D              # Stage 1.87: the gold mark over the door an errand leads to
var wardrobe: CanvasLayer      # Stage 1.83: the captain's clothes, O; he can change them in the Outfitter's


func _ready() -> void:
	get_viewport().use_occlusion_culling = true          # (Stage 2.26: a street hides the next)
	Merchants.player = null
	Game.at_sea = false
	Fleet.changed.connect(func(): if ship and is_instance_valid(ship) and ship.get_meta("type_id", "") == Game.ship_type:
		ShipGear.show(ship, Game.ship_type, Game.ship_build, ShipFittings.of(-1))
		ShipRopes.lie(ship, Game.ship_type, Ship.model_path(Game.ship_type)))          # (Stage 2.46: what is put on her in the yard is to be seen from the quay)
	_parse_debug_args()
	_setup_input()
	town = TownWalk.new()
	town.pid = Game.port_id if TownLayout.has(Game.port_id) else "lisbon"
	Game.port_id = town.pid
	add_child(town)
	folk = Townsfolk.new()
	add_child(folk)
	player.set_physics_process(false)
	_arrived_by = Game.arrival
	Game.arrival = "in_town"
	if _arrived_by == "start": Quests.start_story("first_errand")          # Stage 1.87 (before the town wakes: the tavern keeper is up for it)
	if not Loading.active:
		town.at_once = true
		Loading.run_now(load_steps())


## What must be standing before the town is seen (behind the loading screen).
func load_steps() -> Array:
	if ready_to_play: return []
	var s := town.steps()
	s.append(["Mooring the ships…", 2.0, _moor_ships])
	s.append(["Waking the townsfolk…", 4.0, _wake_folk])
	s.append(["Making ready…", 0.5, _begin])
	return s


## Stage 2.25: (behind the loading screen) one look all round from where he will stand, by day's and by night's light, so that every wall, shop front and
## lantern in the town has been drawn, with its texture and its shader, before he sees it.
func warm_up() -> void:
	if DisplayServer.get_name() == "headless" or get_viewport().disable_3d:
		for i in 3: await get_tree().process_frame
		return
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 95.0
	cam.far = 2000.0
	var from: Vector3 = player.global_position
	var mid := Vector3(town.plan.market.x, from.y, town.plan.market.y)
	cam.make_current()
	for at: Vector3 in [Vector3(from.x, town.ground_y(Vector2(from.x, from.z)) + 26.0, from.z), mid + Vector3(0, 24.0, 0)]:
		for k in 5:
			cam.global_position = at
			cam.global_rotation = Vector3(-0.35, TAU * k / 5.0, 0.0)
			await get_tree().process_frame
	cam_rig.cam.make_current()
	cam.queue_free()
	for i in 3: await get_tree().process_frame


## Stage 2.34: what there is to say of a house, in whatever town this is: {sign, name, map, keeper, line} ({}: nothing).
func about(key: String, role: String) -> Dictionary:
	if town.pid != "lisbon": return TownNames.of(town.pid, key, role)
	return BUILDINGS.get(role, {"name": DOOR_NAMES[role], "sign": "Carmo" if role == "Chapel" else ""} if DOOR_NAMES.has(role) else {})


func _wake_folk() -> float:
	if folk.people.is_empty():
		var titles := {}
		for k in BUILDINGS: titles[k] = about(k, k).keeper
		if about("Store", "Store").has("keeper"): titles["Store"] = about("Store", "Store").keeper
		folk.walk = town
		life = DockLife.new()
		add_child(life)
		life.setup(town, ships, ship)
		folk.life = life
		town.prune()
		folk.setup(town.folk_data, get_world_3d().navigation_map, titles)
	return folk.spawn_some(Game.minutes)


func _begin() -> void:
	_signs()
	_rented_before()
	var labels := {}
	for k in BUILDINGS: labels[k] = about(k, k).map
	labels["Captain"] = "Home"
	hud.minimap.setup(town.plan, labels)
	hud.minimap.ship_pos = Vector2(ship.position.x, ship.position.z)
	player.global_position = town.ship_at.spawn + Vector3(0, 0.1, 0)
	player.face(town.ship_at.face)
	cam_rig.target = player
	if cam_rig.first_person: cam_rig._apply_view()
	cam_rig.reset_view(town.ship_at.face)
	if _debug.has("walkfast"):
		folk.speed_mul = float(_debug.walkfast)
	var port := World.port_by_id(town.pid)
	_port = port
	var port_pos := Vector2(port.dock[0], port.dock[1]) if port.has("dock") else Weather.focus
	Weather.focus = port_pos
	fx = WeatherFX.new()
	add_child(fx)
	fx.setup(cam_rig.cam, true, port_pos)
	fx.level = func(q: Vector2) -> float:                              # (Stage 2.76: on the streets and the quay, and on the water of the harbour)
		if town.free_at(q): return town.ground_y(q)
		if RainSplash.over(fx.ships_near, q): return NAN
		return 0.04 if not town.plan.walkable(q) and town.plan.building_at(q) < 0 and town.plan.height(q) < -0.15 else NAN
	shores = preload("res://scripts/region_audio.gd").new()           # Stage 1.72: the harbour, gulls and bells
	shores.name = "RegionAudio"
	shores.camera = cam_rig.cam
	shores.ashore = true
	shores.port = port if port.has("dock") else World.port_by_id("lisbon")
	add_child(shores)
	if _debug.has("weather"):
		Weather.force(int(_debug.weather))
	steps_ = Footsteps.new()                                       # Stage 2.53
	add_child(steps_)
	steps_.surface = town.footing
	player.steps = steps_
	player.drag = func(at: Vector3) -> float:
		var e: Array = town.brush_at(at)
		return 1.0 if e.is_empty() else float(e[1])
	folk.steps = steps_
	player.climb_ok = func(from: Vector3, to: Vector3) -> bool:          # (in at no window, and through no roof)
		var n := town.plan.building_at(Vector2(to.x, to.z))
		return n < 0 or n == town.plan.building_at(Vector2(from.x, from.z))
	hud.banner(_port.name)
	if _arrived_by == "start" and not _debug.has("hidehud"):
		# a new game begins in the captain's own house in Lisbon (Stage 1.87)
		_at_home()
		_first_morning = true
	if _arrived_by == "load" and Game.pending_load.has("pos"):
		var lp: Array = Game.pending_load.pos
		var at := Vector3(float(lp[0]), float(lp[1]), float(lp[2]))
		# (a place that isn't in this town -- saved before it was rebuilt -- is left for the ship's side)
		if town.plan.walkable(Vector2(at.x, at.z)) and absf(at.y - town.ground_y(Vector2(at.x, at.z))) < 13.0:
			player.global_position = at
			player.face(float(Game.pending_load.get("facing", 0.0)))
			cam_rig.reset_view(player.facing())
		if OS.has_environment("TW_PROFILE"):
			print("TOWNLOAD at ", player.global_position, " facing ", player.facing())
			if OS.has_environment("TW_QUIT_ON_LOAD"):
				get_tree().quit.call_deferred()
	Game.pending_load = {}
	wardrobe = preload("res://scripts/wardrobe_panel.gd").new()
	wardrobe.place = func() -> String: return "outfitter" if not _room.is_empty() and _room.b.role == "Outfitter" else ("home" if not _room.is_empty() and _room.b.role == "Captain" else "")
	add_child(wardrobe)
	wardrobe.changed.connect(player.redress)
	journal = preload("res://scripts/quest_panel.gd").new()
	journal.where = func() -> String: return Game.port_id
	add_child(journal)
	inventory = preload("res://scripts/inventory_panel.gd").new()
	add_child(inventory)
	shop = preload("res://scripts/shop_panel.gd").new()
	add_child(shop)
	bank = preload("res://scripts/bank_panel.gd").new()              # Stage 2.86
	add_child(bank)
	yard = preload("res://scripts/yard_panel.gd").new()              # Stage 2.44
	add_child(yard)
	yard.ship_taken.connect(_take_ship)
	fittings = preload("res://scripts/fittings_panel.gd").new()
	add_child(fittings)
	yard.components.connect(func(): fittings.open())
	big_map = preload("res://scripts/town_map.gd").new()
	big_map.mini = hud.minimap
	add_child(big_map)
	hud.map_wanted.connect(func(): if ready_to_play and prologue == null: _open_map())
	shipyard = preload("res://scripts/shipyard_panel.gd").new()      # Stage 2.12
	add_child(shipyard)
	yard.order.connect(_yard)
	journal.open_belongings.connect(func():
		journal.close()
		inventory.open())
	inventory.open_journal.connect(func():
		inventory.close()
		journal.open())
	inventory.open_clothes.connect(func():
		inventory.close()
		wardrobe.open())
	visits = TownVisits.new(self)
	add_child(visits)
	gifts = preload("res://scripts/gift_panel.gd").new()
	add_child(gifts)
	Friends.told.connect(_told)
	Captain.told.connect(_told)
	for b in town.plan.buildings:
		if b.role == "Captain" and not b.fit.beds.is_empty(): _bed_at = b.at * (b.fit.beds[0].pos as Vector3)
	Quests.told.connect(_told)
	# Stage 2.39
	for o in [Skills, Renown, Captains]: o.told.connect(_told)
	record = preload("res://scripts/record_panel.gd").new()
	add_child(record)
	for b in town.plan.buildings:
		if b.role == "Tavern" and b.fit.has("board"): _boards.append(b.at * (b.fit.board.pos as Vector3))
	Quests.note("ashore", {"port": Game.port_id})
	_make_mark()
	pause = preload("res://scripts/ui/pause_menu.gd").new()
	pause.host = self
	add_child(pause)
	Settings.changed.connect(_apply_settings)
	_apply_settings()
	_apply_debug_positions()
	town.tend(player.global_position, true)
	_apply_time(true)
	player.headroom = town.headroom
	player.set_physics_process(true)
	ready_to_play = true
	if _first_morning: _wake_up()


func _setup_input() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"run": [KEY_SHIFT], "interact": [KEY_F], "clothes": [KEY_O], "journal": [KEY_J], "record": [KEY_U], "map": [KEY_M], "belongings": [KEY_P], "help": [KEY_H], "camera_reset": [KEY_C], "crouch": [KEY_X, KEY_CTRL], "jump": [KEY_SPACE], "first_person": [KEY_V], "cancel": [KEY_ESCAPE]
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			for k in keys[action]:
				var ev := InputEventKey.new()
				ev.physical_keycode = k
				InputMap.action_add_event(action, ev)


# ------------------------------------------------------------------ dressing the town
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
	OarBank.gather(s)
	var ropes := ShipRopes.new()
	s.add_child(ropes)
	ropes.setup(s, true)
	return s


## The player's ship alongside the quay, and the other ships in port where the open world has them.
var _moored := 0
var _berthed: Array = []         # Stage 2.62: those of the open world, and whoever else is in for the day (DockLife.guests)
var life: DockLife
func _moor_ships() -> float:
	var list: Array = _berthed
	if ship == null:
		var type_id := Game.ship_type if Game.ship_type != "" else "barca"
		var st: Dictionary = Shipwright.stats(type_id if World.ships.has(type_id) else "lightCaravel", Game.ship_build)
		var w: Dictionary = town.ship_at
		ship = _ship_model(type_id)
		Shipwright.dress(ship, type_id, Game.ship_build)
		ShipGear.show(ship, type_id, Game.ship_build, ShipFittings.of(-1))
		ShipRopes.lie(ship, type_id, Ship.model_path(type_id))
		ship.set_meta("type_id", type_id)
		ShipGuns.arm(ship, ShipFittings.of(-1))
		ShipGuns.wear(ship, Game.ship_hp / maxf(1.0, float(st.hull_hp)) if Game.ship_hp > 0.0 else 1.0, 1.0)
		var half := float(st.beam) * 0.5                    # (Stage 2.20: a galley's outrigger stands out beyond her sides)
		for oar: Node3D in ship.find_children("Oar_*", "", true, false):
			if not oar.find_child("Paddle_*", false, false): half = maxf(half, absf(oar.position.x) + 0.35)
		var c: Vector2 = w.p + w.n * (1.5 + half)
		ship.position = Vector3(c.x, -0.3, c.y)
		ship.rotation.y = atan2(-w.along.x, -w.along.y)
		ships.append({"node": ship, "phase": 0.0, "y": -0.3})
		exit_zone = Node3D.new()                   # the quay beside her: step aboard from there
		exit_zone.name = "Exit"
		var e: Vector2 = w.p - w.n * 1.6
		exit_zone.transform = Transform3D(Basis(Vector3(w.along.x, 0, w.along.y) * 5.0, Vector3.UP * 3.0, Vector3(-w.along.y, 0, w.along.x) * 2.4), Vector3(e.x, 1.6, e.y))
		add_child(exit_zone)
		if life == null:
			var lie: Array = [[Vector2(ship.position.x, ship.position.z), float(World.ships[type_id].length) if World.ships.has(type_id) else 20.0]]
			for m: Dictionary in town.plan.bp.moored:
				var to := DockLife.alongside(town.plan, town.plan.loc(m.pos), m.heading, World.ships[m.type])
				_berthed.append({"type": m.type, "nation": m.nation, "at": to, "heading": m.heading})
				lie.append([to, float(World.ships[m.type].length)])
			for m: Dictionary in DockLife.guests(town.plan, World.port_by_id(town.pid), lie): _berthed.append({"type": m.type, "nation": m.nation, "at": m.pos, "heading": m.heading})
		return 0.1
	var k := _moored
	if k >= list.size():
		_raised_wrecks()
		return 1.0
	_moored += 1
	var m: Dictionary = list[k]
	var at: Vector2 = m.at
	# (Stage 2.20) a very long ship of ours needs the berth next to hers as well: whoever lay there has shifted
	var off: Vector2 = at - Vector2(ship.position.x, ship.position.z)
	var way: Vector2 = town.ship_at.along
	if absf(off.dot(way)) < (float(World.ships[Game.ship_type].length if World.ships.has(Game.ship_type) else 20.0) + float(World.ships[m.type].length)) * 0.5 + 2.0 and absf(off.dot(town.ship_at.n)) < 12.0:
		return 0.99 * (k + 1) / list.size()
	var s := Harbours.moored(m.type, m.nation, at, m.heading, false)
	add_child(s)
	ships.append({"node": s, "phase": randf() * TAU, "y": s.position.y, "type": m.type})
	return 0.99 * (k + 1) / list.size()


## Stage 2.63: what he has raised and brought in, lying out in the roads.
func _raised_wrecks() -> void:
	var n: Vector2 = town.ship_at.n
	var along: Vector2 = town.ship_at.along
	var i := 0
	for w: Dictionary in Wrecks.in_port(town.pid):
		var at: Vector2 = town.ship_at.p + n * (46.0 + i * 16.0) + along * (18.0 - i * 30.0)
		var node := WreckView.hulk(w.type, w.build, float(w.hurt))
		add_child(node)
		node.position = Vector3(at.x, -0.3 - WreckView.depth(w.type, false), at.y)
		node.rotation = Vector3(-0.03, ship.rotation.y + 0.15, 0.07)
		i += 1


func _signs() -> void:
	for b in town.plan.buildings:
		if BUILDINGS.has(b.role) or b.role == "Chapel" or b.key == "Store" and town.pid != "lisbon":
			var text: String = about(b.key, b.role).get("sign", "")
			if text != "": town.sign_on(b, text, true)
		elif b.trade != "": town.sign_on(b, TownSigns.TRADE[b.trade] if town.plan.layout else TownRooms.TRADE_NAME[b.trade], false)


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
	if sky == null:
		sky = TownSky.new()
		add_child(sky)
	sky.update(get_viewport().get_camera_3d().global_position if get_viewport().get_camera_3d() else Vector3.ZERO, sun, L, w, fx.flash, fx.origin)
	town.water_mat.set_shader_parameter("chop", Weather.sea_state(w))
	env.fog_density = 0.0005 * (1.0 + 6.0 * Weather.rain_amount(w) + 1.5 * gloom)
	var night := clampf(1.0 - day + gloom * 0.35, 0.0, 1.0)
	for l in town.lamps:
		l.light_energy = night * 2.2
		l.visible = night > 0.05
	for g in town.glows: g.set_shader_parameter("emission", Color(1.0, 0.72, 0.36) * night)
	_indoors_light = night        # (by day the windows are light enough)


# ------------------------------------------------------------------ play
func _unhandled_input(event: InputEvent) -> void:
	if not ready_to_play or _asleep or shipyard.visible: return
	if prologue != null:
		if event.is_action_pressed("cancel"): pause.toggle()
		return
	if _leaving: return
	if big_map.visible:
		if event.is_action_pressed("cancel") or event.is_action_pressed("map"): big_map.close()
		elif event.is_action_pressed("camera_reset"): big_map.centre()
		return
	for own: CanvasLayer in [fittings, yard, bank]:
		if own.visible:
			if event.is_action_pressed("cancel") or event.is_action_pressed("interact"): own.close()
			return
	if gifts.visible:
		if event.is_action_pressed("cancel"): gifts.close()
		return
	if event.is_action_pressed("map") and not shop.visible and not wardrobe.visible:
		_open_map()
		return
	if record.visible:
		if event.is_action_pressed("cancel") or event.is_action_pressed("record"): record.close()
		return
	if event.is_action_pressed("record") and not _leaving and not shop.visible:
		for o: Node in [inventory, wardrobe, journal]: o.close()
		if hud.dialog_open():
			hud.hide_dialog()
			folk.hush()
		record.open()
		return
	if shop.visible or inventory.visible:
		if event.is_action_pressed("cancel") or event.is_action_pressed("interact") or (inventory.visible and event.is_action_pressed("belongings")):
			shop.close()
			inventory.close()
			return
		if shop.visible: return
	if event.is_action_pressed("clothes") and not _leaving:
		inventory.close()
		if hud.dialog_open():
			hud.hide_dialog()
			folk.hush()
		wardrobe.toggle()
		return
	if event.is_action_pressed("journal") and not _leaving and not wardrobe.visible:
		inventory.close()
		if hud.dialog_open():
			hud.hide_dialog()
			folk.hush()
		journal.toggle()
		return
	if event.is_action_pressed("belongings") and not _leaving and not wardrobe.visible:
		if hud.dialog_open():
			hud.hide_dialog()
			folk.hush()
		journal.close()
		inventory.open()
		return
	if journal.visible:
		if event.is_action_pressed("cancel") or event.is_action_pressed("interact"): journal.close()
		return
	if hud.dialog_open() and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_9:
		hud.choose(event.physical_keycode - KEY_1)
		return
	if wardrobe.visible:
		if event.is_action_pressed("cancel"): wardrobe.close()
		return
	if event.is_action_pressed("help"):
		hud.toggle_help()
	elif event.is_action_pressed("camera_reset"):
		cam_rig.reset_view(player.facing())
	elif event.is_action_pressed("first_person"):
		cam_rig.set_first_person(not cam_rig.first_person)
	elif event.is_action_pressed("cancel") and hud.dialog_open():
		hud.hide_dialog()
	elif event.is_action_pressed("cancel"):
		pause.toggle()
	elif event.is_action_pressed("interact"):
		_interact()


func _exit_tree() -> void:
	Captain.where = ""


func save_state() -> Dictionary:
	var p := player.global_position
	return {"scene": "town", "pos": [p.x, p.y, p.z], "facing": player.facing()}


func save_label() -> String:
	return "Ashore in %s" % World.port_by_id(Game.port_id).get("name", "Lisbon")


## News of an errand, ashore: on the banner, a line or two of it.
func _told(text: String) -> void:
	hud.banner("\n".join(text.split("\n").slice(0, 3)))


func notify(text: String) -> void:
	hud.banner(text)


func _apply_settings() -> void:
	Settings.apply_lighting(env, sun, 100.0)


func _interact() -> void:
	if hud.dialog_open():
		hud.hide_dialog()
		folk.hush()
	elif not _door.is_empty():
		visits.use(_door)
	elif _near_is_keeper and not Quests.scene_with(_near.key).is_empty():
		Quests.note("talk", {"who": _near.key})
		_scene(_near, Quests.scene_with(_near.key), "start")
	elif _near_is_keeper and Quests.business(Game.port_id, _near.key).any(func(o: Dictionary) -> bool: return Quests.step(o).has("says")):
		var q: Dictionary = Quests.business(Game.port_id, _near.key).filter(func(o: Dictionary) -> bool: return Quests.step(o).has("says"))[0]
		_say(_near, Quests.step(q).says, [[Quests.step(q).answer, _hand_to.bind(_near, q)], ["Not yet.", _good_day]] if Quests.why_not_hand(q, Game.port_id) == "" else [["Not all of it.", func() -> void: _say(_near, Quests.step(q).short, [["I'll see to it.", _good_day]])]])
	elif not _near.is_empty():
		Friends.talked(_near)
		var said: String = about(_near.get("post", _near.key), _near.key).line if _near_is_keeper else folk.line(_near, Game.minutes)
		_say(_near, said, _talk_of(_near))
		Quests.note("talk", {"who": _near.key if _near_is_keeper else String(_near.title)})
	elif _at_board:
		journal.open_board()
	elif _at_bed and _own_bed_no():
		hud.show_dialog("A rented bed", "A straw mattress, a wool blanket, and a roof that belongs to somebody else.", [[_night_text(), _sleep.bind(0, _rented.role)], ["Not yet.", _good_day]])
	elif _at_bed:
		hud.show_dialog("Your own bed", "Straw and wool, and it doesn't roll.", [[_night_text(), _sleep.bind(0, "")], ["Not yet.", _good_day]])
	elif _at_exit and not _leaving:
		_leaving = true
		Game.port_id = town.pid
		Game.arrival = "from_town"
		Game.travel("res://scenes/main.tscn", "Returning to your ship…")


## Stage 1.87: what somebody has to say in a story (data/quests.json: a step's "scene"), and what the captain may answer: each answer
## leads to another page, or ends it (""). A page marked `agree` settles the matter.
func _scene(p: Dictionary, q: Dictionary, page: String) -> void:
	if page == "":
		_good_day()
		return
	var s: Dictionary = Quests.step(q).scene[page]
	_say(p, s.says, (s.answers as Array).map(func(a: Array) -> Array: return [a[0], _scene.bind(p, q, a[1]) if a[1] != "" else _good_day]))
	if s.get("agree", false): Quests.note("agree", {"who": p.key})


## The captain in his own house, up and dressed, by his bed.
func _at_home() -> void:
	for b in town.plan.buildings:
		if b.role != "Captain": continue
		var at := Vector3(0, float(b.meta.levels[0]), 0.6)
		var bd := INF
		for v in b.fit.spots:
			var d: float = (v.pos as Vector3).distance_to(b.fit.beds[0].pos) if not b.fit.beds.is_empty() else 0.0
			if d < bd:
				bd = d
				at = v.pos
		player.global_position = b.at * (at + Vector3(0, 0.12, 0))
		var to_door: Vector2 = (b.step as Vector2) - Vector2(player.global_position.x, player.global_position.z)
		var yaw := atan2(-to_door.x, -to_door.y)
		player.face(yaw)
		cam_rig.reset_view(yaw)


## Stage 2.42: his first morning: he wakes, and finds the tavern keeper's letter on his table.
func _wake_up() -> void:
	_first_morning = false
	var w := Waking.new()
	w.town = self
	prologue = w
	add_child(w)
	hud.visible = false
	w.finished.connect(func(played: bool) -> void:
		prologue = null
		hud.visible = true
		if not played: hud.show_dialog("A letter", Waking.LETTER)          # (no bed, or no way to a table: he is simply up)
		hud.banner("%s\n%s" % [Quests.active[0].title, Quests.step(Quests.active[0]).text] if not Quests.active.is_empty() else ""))
	w.run()


## Stage 2.42: the first errand is done, and the world is open: a film of it, and back to where he stands.
func _to_the_world() -> void:
	_farewell = false
	_leaving = true
	var p := player.global_position
	Game.film_back = {"pos": [p.x, p.y, p.z], "facing": player.facing(), "minutes": Game.minutes, "port": town.pid}
	Game.port_id = town.pid
	Game.arrival = "epilogue"
	Game.travel("res://scenes/main.tscn", "Lisbon, 1502…")


func _make_mark() -> void:
	_mark = Node3D.new()
	_mark.visible = false
	add_child(_mark)
	var mi := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.42
	cone.bottom_radius = 0.0
	cone.height = 0.75
	cone.radial_segments = 4
	cone.rings = 1
	mi.mesh = cone
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.76, 0.18)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.66, 0.1)
	mat.emission_energy_multiplier = 0.55
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.add_child(mi)


func _own_bed_no() -> bool:
	if not _rented.is_empty() and int(Game.lodging.get("night", -9)) != TownVisits.night(): _rented = {}          # (that night is over)
	return not _rented.is_empty() and player.global_position.distance_to(_rented.pos) < player.global_position.distance_to(_bed_at)


## Stage 2.76: whom he is looking for (picked out on the Social page): where he or she is just now, on both maps, and in words.
func _seek(p: Vector3) -> void:
	var m: Control = hud.minimap
	m.sought = Vector2.INF
	m.sought_text = ""
	if Friends.sought == "" or not Friends.sought.begins_with(Game.port_id + ":"): return
	var r: Dictionary = Friends.known.get(Friends.sought, {})
	var id := int(Friends.sought.get_slice(":", 1))
	for q: Dictionary in folk.people:
		if int(q.get("id", -1)) != id or q.name != r.get("name", "") or not is_instance_valid(q.node): continue
		var at: Vector3 = (q.node as Node3D).global_position
		m.sought = Vector2(at.x, at.z)
		var far := Vector2(at.x - p.x, at.z - p.z).length()
		var n := town.plan.building_at(m.sought)
		var place := ""
		if n >= 0:
			var b: Dictionary = town.plan.buildings[n]
			place = ", " + String(about(b.role, b.role).get("map", "indoors")).to_lower()
			if at.y - p.y > 1.8: place += ", upstairs"
		if far < 2.6 and absf(at.y - p.y) < 1.2:
			hud.banner("You have found %s." % q.name)
			Friends.sought = ""
			m.sought_text = ""
			return
		m.sought_text = "%s: %d m %s%s" % [q.name, roundi(far), ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][wrapi(roundi(atan2(at.z - p.z, at.x - p.x) / (PI / 4.0)), 0, 8)], place]
		return
	m.sought_text = "%s is not about at this hour" % r.get("name", "")


## Stage 2.76: out of wherever he has got stuck (the Esc menu): to the quay beside his ship, where one comes ashore.
func unstick() -> void:
	if _asleep or _leaving: return
	if hud.dialog_open(): _good_day()
	player.velocity = Vector3.ZERO
	player.global_position = town.ship_at.spawn + Vector3(0, 0.15, 0)
	player.forget()
	hud.banner("You find your way back to the quay.")


## The gold mark: over the door an errand leads to, or the quay beside the ship, and on the plan of the town.
func _show_mark(inside: String) -> void:
	var place := Quests.town_place()
	var at := Vector3.INF
	if place == "Ship": at = exit_zone.global_position + Vector3(0, 1.0, 0)
	elif place != "":
		for b in town.plan.buildings:
			if b.role == place:
				if inside != b.key: at = Vector3(b.step.x + b.az.x * 0.9, town.ground_y(b.step) + 3.95, b.step.y + b.az.y * 0.9)          # (clear of the sign)
				break
	if not _rented.is_empty() and inside == _rented.key: at = _rented.pos + Vector3(0, 1.5, 0)          # (Stage 2.65: the bed he has paid for)
	_mark.visible = at != Vector3.INF
	hud.minimap.goal = Vector2(at.x, at.z) if _mark.visible else Vector2.INF
	if _mark.visible:
		_mark.global_position = at + Vector3(0, 0.12 * sin(_t * 2.4), 0)
		_mark.rotation.y = _t * 1.1


## Stage 1.89: the shop somebody keeps, if he is at it ("" if none): data/items.json.
func shop_of(p: Dictionary) -> String:
	return shop_kind(p) if p.act == "work" and p.arrived else ""


## .. and what he sells, whether he is at it or not.
func shop_kind(p: Dictionary) -> String:
	if p.role == "keeper": return {"Market": "market", "Apothecary": "apothecary", "Chartmaker": "charts", "Bank": "jewels"}.get(p.key, "")
	if p.role == "post" and p.key == "Trade" and p.trade in ["mercer", "smith", "potter", "chandler"]: return p.trade          # Stage 2.55
	if p.title == "Baker": return "bakery"
	if p.role == "post" and p.key == "Market": return ["larder", "fish"][int(String(p.place).get_slice("_", 2)) % 2]
	return ""


const BED := {"Tavern": 8, "Inn": 6}
const MEAL := {"Tavern": 3, "Inn": 3}


## What the captain may say to somebody.
func _talk_of(p: Dictionary) -> Array:
	var out := _business(p)
	if not out.is_empty() and out[-1][1] == Callable(self, "_good_day"): out.pop_back()
	out.append_array(visits.after_hours(p))
	if prologue == null and Address.can_tell(p): out.append([Address.tells(), func(): _say(p, Address.tell(p), _talk_of(p))])          # Stage 2.84
	if prologue == null:                                        # Stage 2.55
		out.append(["I have something for you.", visits._present.bind(p)])
		var r := Friends.of(p)
		if not r.is_empty() and float(r.pts) >= 4.0 and (r.likes as Array).size() < 4: out.append(["What are you fond of?", func(): _say(p, Friends.ask(p), _talk_of(p))])
	return out + [["Good day to you.", _good_day]]


func _business(p: Dictionary) -> Array:
	if _near_is_keeper and p.key == "Tavern": return _tavern_talk(p)
	if _near_is_keeper and p.key == "Shipyard":
		var out: Array = [["Show me your ships.", _counter.bind(p, "yard", 0)], ["Have you armour, or sails?", _counter.bind(p, "yard", 1)]]
		if Shipwright.builds_at(Game.port_id): out.insert(0 if Shipwright.ready_at(Game.port_id) > 0 else 2, ["I want a ship built." if Shipwright.ready_at(Game.port_id) == 0 else "I've come for my ship.", _yard])
		for w: Dictionary in Wrecks.at_yard(Game.port_id): out.insert(0 if Wrecks.is_ready(w) else out.size(), ["Is she ready?" if not Wrecks.is_ready(w) else "I've come for the ship you were restoring.", _restored.bind(p, w)])
		for w: Dictionary in Wrecks.in_port(Game.port_id): out.append(["I have %s lying in the harbour." % Wrecks.text(w), _restore.bind(p, w)])
		return out + [["Good day to you.", _good_day]]
	if _near_is_keeper and p.key == "Foundry": return [["Show me your guns.", _counter.bind(p, "guns", 2)], ["Good day to you.", _good_day]]
	if _near_is_keeper and p.key == "Inn": return _lodging(p) + [["Good day to you.", _good_day]]
	if _near_is_keeper and p.key == "Palace" and Renown.takes_trophies(World.port_by_id(Game.port_id)):          # Stage 2.39
		var n := int(Quests.aboard("trophy") + 0.001)
		return ([["I have brought the flags of %d corsair%s." % [n, "" if n == 1 else "s"], _trophies.bind(p)]] if n > 0 else [["What do you pay for corsairs?", _bounty.bind(p)]]) + [["Good day to you.", _good_day]]
	if _near_is_keeper and p.key == "Bank" and not Money.barters(Game.port_id):          # Stage 2.86
		var out_: Array = [["I want to change some money.", _bank.bind(p, 0)]]
		if Money.bank_at(Game.port_id) != "": out_ += [["I have money to leave with you.", _bank.bind(p, 1)], ["I've come to pay what I owe." if Money.loans.has(_port.nation) else "I want to borrow.", _bank.bind(p, 2)]]
		if shop_of(p) != "": out_.append(["Show me your rings and crosses.", _shop.bind(p, shop_of(p))])
		return out_ + [["Good day to you.", _good_day]]
	var s := shop_of(p)
	if s != "": return [["Show me what you have.", _shop.bind(p, s)], ["Good day to you.", _good_day]]
	return []


## Stage 2.63: a wreck in the harbour, and whether he can make a ship of her again.
func _restore(p: Dictionary, w: Dictionary) -> void:
	var q := Wrecks.quote(w)
	var why := Wrecks.why_not_restore(w)
	if why != "" and why != "Not enough ducats.":
		_say(p, "[thoughtful] I've had a look at her from the slip. %s" % why, _talk_of(p))
		return
	var n: Dictionary = Wrecks.data().named.get(w.key, {})
	_say(p, "%sHer keel is sound, and so are half her frames. %d ducats and %d days, Captain, and she'll swim. A new one of her kind would be %d." % ["[surprised] Do you know what you have there? %s " % n.blurb if n.has("blurb") else "[calm] ", int(q.ducats), int(q.days), int(q["new"])],
		[["Do it.  (%d ducats)" % int(q.ducats), func():
			var done := Wrecks.restore(w)
			_say(p, "[happy] We'll have her on the slip by the next tide. Come back in %d days." % int(q.days) if done else "[sad] And with what would you pay me, Captain?", _talk_of(p))], ["Let me think about it.", func(): _say(p, "[calm] She won't get any wetter.", _talk_of(p))]])


func _restored(p: Dictionary, w: Dictionary) -> void:
	var no := Wrecks.why_not_fetch(w)
	if no != "":
		_say(p, "[calm] %s" % no, _talk_of(p))
		return
	var s := Wrecks.fetch(w)
	_say(p, "[happy] There she lies, Captain, and you'd never think it of her. %s She is yours, with hands enough aboard to work her." % ("The %s, as she was." % s.given if String(s.get("given", "")) != "" else "As good as new, and I've seen new ones that were worse."), _talk_of(p))


## Stage 2.39: battle trophies, handed in where they are paid for.
func _trophies(p: Dictionary) -> void:
	var n := Renown.hand_in(World.port_by_id(Game.port_id))
	_say(p, "[happy] The Crown is obliged to you, Captain. %d ducats, and your name will be read out before the council." % (n * int(Renown.D.trophy.ducats)), [["At your service.", _good_day]])


func _bounty(p: Dictionary) -> void:
	_say(p, "[calm] Bring me the flag of a corsair you have sunk or taken, and it is worth %d ducats here, and the goodwill of the Crown, which is worth more." % int(Renown.D.trophy.ducats), [["I will remember it.", _good_day]])


## Stage 2.44: ships, armour and sails, or guns and shot: which side of his house he is asked for.
func _counter(p: Dictionary, what: String, tab: int) -> void:
	_good_day()
	yard.share = Friends.share(p)
	yard.open(what, _port, about(p.post, p.key).name, "%s — %s" % [p.name, p.title])
	yard._tabs.current_tab = tab


## He has changed his ship in the yard: she is brought round to the quay in place of the old one.
func _take_ship(id: String) -> void:
	var was := Game.gold
	var said := ShipTrade.take(id)
	if said.is_empty(): return
	id = Game.ship_type
	var off_ := roundi(maxi(0, was - Game.gold) * (1.0 - yard.share))          # (Stage 2.55: a friend's price)
	if off_ > 0:
		Game.gold += off_
		Economy.player_money_changed.emit()
	for i in range(ships.size() - 1, -1, -1): if ships[i].node == ship: ships.remove_at(i)
	ship.queue_free()
	exit_zone.queue_free()
	ship = null
	town._berth()                                            # (Stage 2.65: a taller or a lower one lies elsewhere)
	_moor_ships()
	hud.minimap.ship_pos = Vector2(ship.position.x, ship.position.z)
	var was_own: Array = life.decks.filter(func(d: Dictionary) -> bool: return d.own and not d.shut)
	var way: Vector2 = town.ship_at.along                    # (a long one wants the next berth too: whoever lay there has shifted)
	for s in ships:
		if s.node == ship: continue
		var off := Vector2(s.node.position.x - ship.position.x, s.node.position.z - ship.position.z)
		var long := float(World.ships.get(s.get("type", ""), {}).get("length", 20.0))
		s.node.visible = absf(off.dot(way)) >= (float(World.ships[id].length) + long) * 0.5 + 2.0 or absf(off.dot(town.ship_at.n)) >= 12.0
	folk.move_aboard(was_own, life.add(ships.filter(func(s: Dictionary) -> bool: return s.node == ship)[0], ship), ships.filter(func(s: Dictionary) -> bool: return not s.node.visible))
	hud.banner("%s\nShe lies at the quay.%s" % [said[0], "  %d ducats off, for a friend." % off_ if off_ > 0 else ""])


func _open_map() -> void:
	inventory.close()
	journal.close()
	if hud.dialog_open(): _good_day()
	big_map.open("%s" % _port.name)


func _yard() -> void:
	_good_day()
	shipyard.open(Game.port_id)


func _shop(p: Dictionary, s: String) -> void:
	_good_day()
	shop.open(s, "%s — %s" % [p.name, p.title], Friends.share(p))


## Stage 2.86: money changed, kept and lent.
func _bank(p: Dictionary, part: int) -> void:
	_good_day()
	bank.open(_port, "%s — %s" % [p.name, p.title], part)


## What a small thing costs, in words: of money, or where they have none, of what they owe him.
func _sum(n: int) -> String: return "%d ducats" % n if not Money.barters(Game.port_id) else "%d ducats' worth of what we owe you" % n


## A meal and a bed, at the tavern or the inn.
func _lodging(p: Dictionary) -> Array:
	var bed := _asks(BED[p.key], p)
	return [["%s.  (%s)" % [about(p.get("post", p.key), p.key).get("meal", "Something hot, and a cup of wine"), _sum(_asks(MEAL[p.key], p))], _dine.bind(p)]] + _bed_for(p, bed)


## Stage 2.65: a bed is taken for the night, at the counter, once it is time for one (or when he has been up long enough); and then he goes to it, and lies down in it.
const BEDTIME := [1050.0, 330.0]     # from 17:30 to 05:30
var _rented := {}                    # {key, pos, role}

func _bed_for(p: Dictionary, price: int) -> Array:
	if not _rented.is_empty() and _rented.key == p.post: return [["Which bed was mine?", func() -> void: _say(p, _which_bed(), _talk_of(p))]]
	if folk.homes.get(p.post, {}).get("guest", []).is_empty(): return [["%s  (%s, and breakfast)" % [_night_text(), _sum(price)], _sleep.bind(price, p.key)]]          # (no bed to spare: on the bench by the fire)
	if not TownVisits.between(BEDTIME) and Captain.tired < 780.0:
		return [["Have you a bed?", func() -> void: _say(p, "[smile] For the night, Captain, and gladly. But the straw is airing and the day is young. Come back when the lamps are lit.", _talk_of(p))]]
	return [["%s  (%s, and breakfast)" % [_night_text(), _sum(price)], _rent.bind(p, price)]]


func _rent(p: Dictionary, price: int) -> void:
	if Money.purse(Game.port_id) < price:
		_say(p, "[stern] The bed is paid for beforehand, Captain. It always is." if not Money.barters(Game.port_id) else "[calm] What would we do with that? Bring something off your ship that we can use, and there is a bed for you.", _talk_of(p))
		return
	Money.pay(Game.port_id, price)
	var beds: Array = folk.homes[p.post].guest
	_rented = {"key": p.post, "role": p.key, "pos": beds[Game.day % beds.size()].pos, "port": Game.port_id}
	Game.lodging = {"port": Game.port_id, "key": p.post, "role": p.key, "n": Game.day % beds.size(), "night": TownVisits.night()}
	_say(p, "[smile] " + _which_bed(), _talk_of(p))


func _which_bed() -> String:
	var up := false
	for b in town.plan.buildings: if b.key == _rented.key: up = (_rented.pos as Vector3).y > b.y + 1.8
	return "%s, Captain. The one with the clean blanket is yours till morning." % ("Up the stairs" if up else "Through there, on this floor")


## Paid for before he went back to his ship, or before the game was put by.
func _rented_before() -> void:
	var l: Dictionary = Game.lodging
	if l.is_empty() or l.get("port", "") != Game.port_id or int(l.get("night", -9)) != TownVisits.night(): return
	var beds: Array = folk.homes.get(l.key, {}).get("guest", [])
	if not beds.is_empty(): _rented = {"key": l.key, "role": l.role, "pos": beds[int(l.n) % beds.size()].pos, "port": l.port}


## (Stage 2.55: a ducat less for somebody he likes)
func _asks(n: int, p: Dictionary) -> int: return n - 1 if Friends.good(p) else n


func _dine(p: Dictionary) -> void:
	var meal := _asks(MEAL[p.key], p)
	if Money.purse(Game.port_id) < meal:
		_say(p, "[stern] On credit? No, Captain." if not Money.barters(Game.port_id) else "[calm] You can't eat that little round thing, Captain, and nor can I. Bring something off your ship that we can use.", _talk_of(p))
		return
	Money.pay(Game.port_id, meal)
	Game.pass_time(30.0)
	Captain.dine()
	_say(p, "[happy] There. Pottage with a bone in it, bread, and the red. You looked as if you could use it.", _talk_of(p))


func _night_text() -> String:
	var m: float = Captain.night()
	return "A bed till morning." if m != 480.0 else "A bed for a few hours."


## He sleeps; the town goes on without him. price: ducats; at: whose house ("" his own).
func _sleep(price: int, at: String) -> void:
	if price > 0 and Money.purse(Game.port_id) < price: return
	_good_day()
	_asleep = true
	if price > 0: Money.pay(Game.port_id, price)
	var mins := Captain.night()
	hud.fade_through("You sleep like a stone." if Captain.tired > 720.0 else "You sleep.", func():
		Captain.sleep(mins)
		if at != "": Captain.dine()
		if at != "":
			_rented = {}
			Game.lodging = {}
		for p in folk.people: folk._set_activity(p, folk._activity(p, Game.minutes), true)
		_apply_time(true), func():
		_asleep = false
		Quests.note("rest", {"at": at})
		hud.banner("%s, %s" % [Game.date_text(), Game.clock_text()]))


## Stage 1.86: what may be asked of the tavern keeper.
func _tavern_talk(p: Dictionary) -> Array:
	var out: Array = []
	for q: Dictionary in Quests.business(Game.port_id) + Quests.business(Game.port_id, "Tavern"):          # (Stage 2.44: the letter is for his own hand)
		if Quests.why_not_hand(q, Game.port_id) == "": out.append([Quests.step(q).answer if Quests.step(q).has("answer") else "About “%s”: %s." % [q.title, "here are the goods" if Quests.step(q).has("goods") else "it is done"], _settle.bind(p, q)])
	out.append(["Have you heard any rumours?", _rumour.bind(p)])
	var open := Quests.open_rumors(Game.port_id)
	if not open.is_empty(): out.append(["That matter you told me of…  (%s)" % open[0].title, _offer.bind(p, open[0])])
	out.append(["What's on the board?", _to_the_board])
	out.append(["Do you know of any wrecks hereabouts?", func():                 # Stage 2.63
		var a := Wrecks.hearsay(Game.port_id)
		_say(p, "[sly] " + a if a != "" else "[thoughtful] None but those I've told you of, Captain. Ask me again when there has been a gale.", _tavern_talk(p))])
	out.append_array(_lodging(p))
	out.append(["What have you that I can carry off?", _shop.bind(p, "tavern")])
	out.append(["Good day to you.", _good_day])
	return out


func _say(p: Dictionary, text: String, options: Array, mood := "") -> void:
	text = Address.say(p, text)                                 # (Stage 2.84: what this one calls him)
	var m := Moods.split(text)                                  # (Stage 1.92: said with a face to it)
	if mood == "": mood = m[0]
	folk.talk(p, m[1], mood)
	hud.show_dialog("%s — %s" % [p.name, p.title], m[1], options, p, Moods.of(p, mood))


## Stage 2.35: what somebody in particular has been waiting for, put into his hands.
func _hand_to(p: Dictionary, q: Dictionary) -> void:
	var thanks: String = Quests.step(q).thanks
	Quests.hand(q, Game.port_id)
	_say(p, thanks, [["Good day to you.", _good_day]])


func _settle(p: Dictionary, q: Dictionary) -> void:
	Quests.hand(q, Game.port_id)
	if q.get("id", "") == "first_errand":                  # (Stage 2.42)
		_farewell = true
		_say(p, String(q.done), [["Then I'd best see what's out there.", _good_day]], "happy")
		return
	_say(p, String(q.done) if String(q.done) != "" else "Well done, Captain.", _tavern_talk(p), q.get("done_mood", "") if q.get("done_mood", "") != "" else "happy")


func _rumour(p: Dictionary) -> void:
	var a := Quests.ask(Game.port_id)
	if (a.quest as Dictionary).is_empty(): _say(p, a.text, _tavern_talk(p), a.mood)
	else: _offer(p, a.quest)


func _offer(p: Dictionary, q: Dictionary) -> void:
	_say(p, "%s\n\n(%d ducats, within %d days)" % [q.text, int(q.pay), int(q.days)],
		[["I'll look into it.", _take_up.bind(p, q)], ["Not for me.", _turn_down.bind(p, q)], ["Let me think about it.", func(): _say(p, "[calm] It will keep a few days.", _tavern_talk(p))]], q.get("mood", ""))


func _take_up(p: Dictionary, q: Dictionary) -> void:
	var why := Quests.accept(q)
	_say(p, "[smile] Good. It's in your journal, Captain. Mind how you go." if why == "" else "[thoughtful] " + why + " Come back when you're ready: it will keep a few days.", _tavern_talk(p))


func _turn_down(p: Dictionary, q: Dictionary) -> void:
	Quests.decline(q)
	_say(p, "[thoughtful] As you like. Somebody will.", _tavern_talk(p))


func _to_the_board() -> void:
	hud.hide_dialog()
	folk.hush()
	journal.open_board()


func _good_day() -> void:
	hud.hide_dialog()
	folk.hush()


## What a building is called as one goes in.
func place_name(b: Dictionary) -> String:
	if BUILDINGS.has(b.role):
		var open: bool = folk.keeper_present(b.role, b.key) or b.role == "Shipyard"
		return about(b.key, b.role).name if open else "%s  ·  closed for now" % about(b.key, b.role).name
	if DOOR_NAMES.has(b.role): return about(b.key, b.role).name
	var home := folk.home_label(b.key)
	return "%s  ·  %s" % [TownRooms.TRADE_NAME[b.trade], home] if b.trade != "" else home


func _process(delta: float) -> void:
	if not ready_to_play: return
	_t += delta
	player.camera_yaw = cam_rig.yaw
	if _farewell and not hud.dialog_open() and not _leaving: _to_the_world()
	Captain.where = "ashore"
	player.input_enabled = not hud.dialog_open() and not record.visible and not _asleep and not shop.visible and not shipyard.visible and not bank.visible and not yard.visible and not fittings.visible and not big_map.visible and not inventory.visible and not _leaving and not wardrobe.visible and not journal.visible and not gifts.visible
	var p: Vector3 = player.global_position
	# which building are we in, and on which storey?
	_room = town.room_of_player(p)
	cam_rig.busy = not player.input_enabled
	town.show_room(_room, cam_rig.first_person or prologue != null)          # (a scene is played in the whole room)
	var inside: String = _room.b.key if not _room.is_empty() else ""
	if inside != _inside:
		if _inside != "" and not _was.is_empty(): Quests.note("leave", {"place": _was.b.role})
		_was = _room
		_inside = inside
		if inside != "":
			hud.banner(place_name(_room.b))
			Quests.note("enter", {"place": _room.b.role})
	_level = _room.level if inside != "" else 0
	town.tend(p)
	if player.auto_move != Vector2.ZERO: town.at_door(p, 2.0)                                   # (a walk by itself, in a test or a scene: nobody to press F)
	town.doors(delta, p if prologue == null else Vector3(0, -1000, 0), _indoors_light)          # (nobody has opened it yet)
	cam_rig.indoors = inside != ""
	if inside != "":
		var lv: Array = _room.b.meta.levels
		var top: float = lv[_level + 1] if _level + 1 < lv.size() else float(_room.b.meta.height)
		cam_rig.room_height = _room.b.y + top - p.y
	# the cutaway cone keeps walls from hiding the captain indoors
	var cam_pos: Vector3 = cam_rig.cam.global_position
	RenderingServer.global_shader_parameter_set("cutaway_center", p + Vector3(0, 1.45, 0))
	RenderingServer.global_shader_parameter_set("greenery_player", Vector4(p.x, p.y, p.z, 1.0))
	RenderingServer.global_shader_parameter_set("cutaway_camera", cam_pos)
	RenderingServer.global_shader_parameter_set("cutaway_radius", 2.4 if inside != "" and not cam_rig.first_person and prologue == null else 0.0)
	# townsfolk, someone to talk to, the way back to the ship
	_show_mark(inside)
	folk.update(delta, Game.minutes, p, _room.b.n if inside != "" else -1, _level)
	_near = folk.nearest(p, 2.4)
	_near_is_keeper = not _near.is_empty() and _near.role == "keeper" and _near.act == "work" and _near.arrived
	if not _near.is_empty() and not _near_is_keeper and _near.role in ["serve", "post", "shopper"]:          # (Stage 2.67: at a counter it is the keeper one has come for, not the girl who passes with a jug, unless she stands much nearer)
		var by: float = (_near.node as Node3D).global_position.distance_to(p) + 0.9
		for q in folk.people:
			if q.role == "keeper" and q.act == "work" and q.arrived and (q.node as Node3D).global_position.distance_to(p) < minf(by, 3.0): _near = q; _near_is_keeper = true; break
	if _near.is_empty():
		# shopkeepers stand behind counters: allow a longer reach to them
		for q in folk.people:
			if (q.role == "keeper" or shop_of(q) != "") and q.act == "work" and q.arrived and (q.node as Node3D).global_position.distance_to(p) < 3.6:
				_near = q
				_near_is_keeper = q.role == "keeper"
				break
	if not _near.is_empty():                                   # (not through a wall)
		var theirs := town.room_at((_near.node as Node3D).global_position)
		if (theirs.b.key if not theirs.is_empty() else "") != inside:
			_near = {}
			_near_is_keeper = false
	var el: Vector3 = exit_zone.global_transform.affine_inverse() * p
	_at_exit = absf(el.x) <= 1.0 and absf(el.z) <= 1.0
	for v: Vector3 in _boards: if v.distance_to(p) < _board_at.distance_to(p): _board_at = v
	_at_board = p.distance_to(_board_at) < 1.5 and not _near_is_keeper
	_at_bed = p.distance_to(_bed_at) < 1.9 or not _rented.is_empty() and p.distance_to(_rented.pos) < 1.9
	if _at_bed and not _near.is_empty() and (_near.act == "sleep" or (_near.node as Node3D).global_position.distance_to(p) > minf(p.distance_to(_bed_at), p.distance_to(_rented.pos) if not _rented.is_empty() else INF)): _near = {}                    # (Stage 2.65: whoever sleeps in the next bed is left alone)
	_at_bed = _at_bed and _near.is_empty()
	if _at_board and not _near.is_empty() and p.distance_to(_near.node.global_position) > 1.2: _near = {}      # (the board before somebody who only stands by)
	# Stage 2.55: a door, if it is that he looks at, and not at somebody
	_door = town.door_before(p, player.facing()) if prologue == null else {}
	if not _door.is_empty() and visits.prompt(_door) == "": _door = {}
	if not _door.is_empty() and (not _near.is_empty() or _at_board or _at_exit):
		var ahead := Vector2(-sin(player.facing()), -cos(player.facing()))
		var other: Vector3 = _near.node.global_position if not _near.is_empty() else (_board_at if _at_board else exit_zone.global_position)
		var to_o := Vector2(other.x - p.x, other.z - p.z)
		var to_d: Vector2 = (_door.sill as Vector2) - Vector2(p.x, p.z)
		if to_o.normalized().dot(ahead) - to_o.length() * 0.12 > to_d.normalized().dot(ahead) - to_d.length() * 0.12: _door = {}
	if not _door.is_empty():
		hud.set_prompt(visits.prompt(_door))
	elif not _near.is_empty():
		hud.set_prompt(("F  —  Buy from %s (%s)" if shop_of(_near) != "" else "F  —  Talk to %s (%s)") % [_near.name, _near.title])
	elif _at_bed:
		hud.set_prompt("F  —  Sleep      O  —  Change your clothes" if not _own_bed_no() else "F  —  Lie down")
	elif _at_exit:
		hud.set_prompt("F  —  Board your ship")
	elif _at_board:
		hud.set_prompt("F  —  Read the request board")
	elif inside != "" and _room.b.role in ["Outfitter", "Captain"]:
		hud.set_prompt("O  —  Change your clothes")
	else:
		hud.set_prompt("")
	hud.set_place(_port.name, TownNames.realm(_port.nation) + "  ·  %s  ·  %s  %s  ·  %s" % [Game.date_text(), Game.clock_text(), Game.period(), Weather.kind_name(Weather.local)])
	fx.indoors = inside != ""
	fx.splash_at = p + Vector3(-cam_rig.cam.global_basis.z.x, 0, -cam_rig.cam.global_basis.z.z).normalized() * 5.0
	if Weather.rain_amount(Weather.local) > 0.01: fx.ships_near = ships.filter(func(s: Dictionary) -> bool: return is_instance_valid(s.node) and (s.node as Node3D).position.distance_squared_to(p) < 6400.0).map(func(s: Dictionary) -> Array: return [s.node, s.get("type", Game.ship_type)])
	shores.indoors = inside != ""
	# Stage 1.82: the bustle of the harbour is heard at the harbour; and a full tavern in the tavern
	shores.near_quay = 1.0 - smoothstep(3.0, 24.0, maxf(0.0, town.plan.quay_at(Vector2(p.x, p.z))[0] - town.plan.quay_w)) if not town.plan.quay.is_empty() else 1.0
	shores.tavern = folk.company(_room.b.role) if inside != "" and _room.b.role in ["Tavern", "Inn"] else 0.0
	hud.minimap.player_pos = Vector2(p.x, p.z)
	_seek(p)
	hud.minimap.player_dir = player.facing()
	for s in ships:
		var n: Node3D = s.node
		n.position.y = float(s.y) + sin(_t * 0.7 + float(s.phase)) * 0.06
		n.rotation.z = sin(_t * 0.55 + float(s.phase)) * 0.012
	if life: life.update(p)
	_apply_time()
	_debug_tick()


# ------------------------------------------------------------------ developer tools
#   godot --path godot res://scenes/town.tscn -- --at=-81,-40 --cam=0.6,0.9,12 --time=21:30 --frames=90 --shot=res://shot.png
# --at=x,z in the town's own metres (x east, z south)[, height]; --walk=x,y holds the move keys; --face=deg;
# --time=HH:MM sets the clock; --timescale=N speeds it up.
func _parse_debug_args() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_debug[kv[0]] = kv[1] if kv.size() > 1 else ""
	if _debug.has("port"): Game.port_id = _debug.port          # --port=lagos
	if _debug.has("time"):
		var hm: PackedStringArray = String(_debug.time).split(":")
		Game.minutes = float(hm[0]) * 60.0 + (float(hm[1]) if hm.size() > 1 else 0.0)
	if _debug.has("timescale"):
		Game.time_scale = float(_debug.timescale)


func _apply_debug_positions() -> void:
	if _debug.has("at"):
		var v: PackedStringArray = String(_debug.at).split(",")
		player.global_position = Vector3(float(v[0]), (float(v[2]) if v.size() > 2 else town.ground_y(Vector2(float(v[0]), float(v[1])))) + 0.25, float(v[1]))
	if _debug.has("in"):                        # --in=Tavern[,level]: inside a building
		var v: PackedStringArray = String(_debug["in"]).split(",")
		for b in town.plan.buildings:
			if b.key == v[0]:
				player.global_position = b.at * Vector3(0, float(b.meta.levels[int(v[1]) if v.size() > 1 else 0]) + 0.15, 0.6 if b.meta.type != "church" else 6.0)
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
	if _debug.has("kids"):
		for q in folk.people:
			if q.role == "child":
				var qp: Vector3 = (q.node as Node3D).global_position
				var meshes: Array = (q.node as Node3D).find_children("*", "MeshInstance3D", true, false)
				var vis := 0
				for mi in meshes:
					if (mi as MeshInstance3D).is_visible_in_tree(): vis += 1
				print("  node %s visible=%s scale=%s basis=%s meshes=%d visible=%d" % [q.node.name, q.node.visible, q.node.scale, q.node.global_transform.basis, meshes.size(), vis])
				print("KID %s %s at (%.1f, %.1f) plan, target (%.1f, %.1f) arrived=%s" % [q.name, q.act, qp.x, qp.z, q.target.pos.x, q.target.pos.z, q.arrived])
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
		print("%s pos=(%.1f, %.2f, %.1f) inside=%s L%d floor=%s | people %s walking=%d trips=%d stuck=%d" % [Game.clock_text(), p.x, p.y, p.z, _inside, _level, player.is_on_floor(), acts, walking, folk.trips, folk.teleports])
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
					print("  still walking: %s %s at (%.1f,%.2f,%.1f) -> (%.1f,%.2f,%.1f) step %d/%d" % [q.name, q.act, qp.x, qp.y, qp.z, q.target.pos.x, q.target.pos.y, q.target.pos.z, q.pi, q.path.size()])
		get_tree().quit()
