class_name SaveGame
## Saving and loading (user://saves/slot_N.json). A save holds the player's state: where they are (at sea —
## position, heading, way and sail; or ashore in a town), their ship, hull, crew, the wreck of a lost ship, the
## time of day, the day's crew market and the play time. NPC traffic and the weather are not saved: the sea
## fills with fresh fleets and weather on loading. Slot 0 is the autosave (written on docking and going ashore).

const DIR := "user://saves"
const SLOTS := 6              # 0 = autosave, 1..5 manual
const VERSION := 2


static func path(slot: int) -> String:
	return "%s/slot_%d.json" % [DIR, slot]


static func exists(slot: int) -> bool:
	return FileAccess.file_exists(path(slot))


## The save's header (or {} if the slot is empty): {saved_at, label, play_time, scene}.
static func peek(slot: int) -> Dictionary:
	if not exists(slot):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path(slot)))
	return d if d is Dictionary else {}


## The newest save (for "Continue"), or -1.
static func latest() -> int:
	var best := -1
	var t := -1.0
	for s in SLOTS:
		var h := peek(s)
		if not h.is_empty() and float(h.get("saved_at", 0)) > t:
			t = float(h.saved_at)
			best = s
	return best


## Write a save. `scene_state` comes from the active scene: {"scene": "sea"|"town", ...its own fields}.
static func write(slot: int, scene_state: Dictionary, label: String) -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
	var wreck := {}
	if not Game.wreck.is_empty():
		wreck = Game.wreck.duplicate()
		var wp: Vector2 = wreck.pos
		wreck.pos = [wp.x, wp.y]
	var d := {
		"version": VERSION, "saved_at": Time.get_unix_time_from_system(), "label": label, "play_time": Game.play_time,
		"scene": scene_state.get("scene", "sea"), "state": scene_state,
		"game": {"ship_type": Game.ship_type, "ship_build": Game.ship_build, "ship_name": Game.ship_name, "captain_name": Game.captain_name, "ship_relic": Game.ship_relic, "yard": Game.yard, "ship_hp": Game.ship_hp, "crew_mix": Game.crew_mix, "lodging": Game.lodging, "crew_taken": Game.crew_taken,
			"wreck": wreck, "wrecks": Wrecks.save_state(), "port_id": Game.port_id, "berth": Game.berth, "visited": Game.visited.keys(), "charted": Game.charted.keys(), "minutes": Game.minutes, "day": Game.day,
			"gold": Game.gold, "cargo": Game.cargo, "arrears": Game.arrears, "unpaid": Game.unpaid, "unpaid_since": Game.unpaid_since, "promised": Game.promised,
			"fittings": ShipFittings.of(-1), "components": Game.components, "old_guns": Game.old_guns, "yard_sold": Game.yard_sold, "officers": Game.officers, "destination": Game.destination, "shot": Game.shot, "shot_kind": Combat.shot_kind, "rig": Merchants.player.rig_state if is_instance_valid(Merchants.player) else 1.0, "clothes": Clothing.save_state()},
		"economy": Economy.save_state(),
		"fleet": Fleet.save_state(),
		"inventory": Inventory.save_state(), "captain": Captain.save_state(),
		"quests": Quests.save_state(),
		"skills": Skills.save_state(), "renown": Renown.save_state(), "lairs": Lairs.save_state(), "captains": Captains.save_state(), "friends": Friends.save_state(), "money": Money.save_state(),          # Stage 2.39
	}
	var f := FileAccess.open(path(slot), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d, "\t"))
	return true


## Restore Game from a save and go to its scene. Returns false if the slot is empty or unreadable.
static func load_slot(slot: int) -> bool:
	var d := peek(slot)
	if d.is_empty() or not d.has("game"):
		return false
	var g: Dictionary = d.game
	Game.ship_type = String(g.get("ship_type", ""))
	Game.ship_build = g.get("ship_build", {})
	Game.captain_name = String(g.get("captain_name", ""))
	Game.ship_name = String(g.get("ship_name", ""))
	Game.ship_relic = String(g.get("ship_relic", ""))
	Game.yard = g.get("yard", [])
	Game.ship_hp = float(g.get("ship_hp", -1.0))
	Game.lodging = g.get("lodging", {})
	Game.crew_mix = _ints(g.get("crew_mix", {}))
	Game.crew_taken = g.get("crew_taken", {})
	Game.port_id = String(g.get("port_id", "lisbon"))
	Game.berth = g.get("berth", [])
	Game.visited = {}
	for id in g.get("visited", ["lisbon", Game.port_id]): Game.visit(String(id))
	Game.charted = {}
	Game.chart(g.get("charted", []))
	Game.minutes = float(g.get("minutes", 480.0))
	Game.day = int(g.get("day", 0))
	Game.gold = int(g.get("gold", Economy.START_GOLD))
	Game.arrears = float(g.get("arrears", 0.0))
	Game.unpaid = float(g.get("unpaid", 0.0))
	Game.unpaid_since = int(g.get("unpaid_since", 0))
	Game.promised = bool(g.get("promised", false))
	Game.cargo = {}
	var cg: Dictionary = g.get("cargo", {})
	for k in cg:
		Game.cargo[k] = float(cg[k])
	if not g.has("cargo"):           # a save from before the economy (1.20): a fresh purse and provisions
		var keep_gold := Game.gold
		Economy.new_game()
		Game.gold = keep_gold
	Game.components = _ints(g.get("components", {}))
	Game.old_guns = g.get("old_guns", {})
	Game.yard_sold = g.get("yard_sold", {})
	Game.officers = {}
	for r: String in g.get("officers", {}):                 # (Stage 2.38)
		if not Officers.data().roles.has(r): continue
		var o: Dictionary = g.officers[r]
		for k: String in ["skill", "wage", "fee", "seed"]: o[k] = int(o.get(k, 1))
		Game.officers[r] = o
	Game.destination = String(g.get("destination", ""))
	Game.fittings = g.get("fittings", {})
	Combat.new_game()
	Game.shot = _ints(g.get("shot", {}))
	Combat.shot_kind = String(g.get("shot_kind", "iron"))
	Game.rig = float(g.get("rig", 1.0))
	Clothing.load_state(g.get("clothes", {}))
	ShipFittings.of(-1)              # (put in order: see ShipFittings.shape)
	Economy.load_state(d.get("economy", {}))
	Skills.load_state(d.get("skills", {}))                  # (Stage 2.39)
	Renown.load_state(d.get("renown", {}))
	Loot.new_game()
	Lairs.load_state(d.get("lairs", {}))
	Captains.load_state(d.get("captains", {}))
	Friends.load_state(d.get("friends", {}))
	Money.load_state(d.get("money", {}))
	Fleet.load_state(d.get("fleet", []))
	Inventory.load_state(d.get("inventory", {}))
	Captain.load_state(d.get("captain", {}))
	Quests.load_state(d.get("quests", {}))
	Game.play_time = float(d.get("play_time", 0.0))
	Game.wreck = {}
	Wrecks.load_state(g.get("wrecks", []))
	var w: Dictionary = g.get("wreck", {})
	if not w.is_empty():
		Game.wreck = w.duplicate()
		Game.wreck.pos = Vector2(float(w.pos[0]), float(w.pos[1]))
	Game.pending_load = d.get("state", {})
	Game.arrival = "load"
	if String(d.get("scene", "sea")) == "town" and Game.has_town(Game.port_id):
		Game.travel(Game.TOWN_SCENES[Game.port_id], "Loading…")
	else:
		Game.travel("res://scenes/main.tscn", "Loading…")
	return true


static func delete(slot: int) -> void:
	if exists(slot):
		DirAccess.remove_absolute(path(slot))


## JSON numbers come back as floats: crew counts are whole hands.
static func _ints(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d: out[k] = int(d[k])
	return out


static func slot_name(slot: int) -> String:
	return "Autosave" if slot == 0 else "Slot %d" % slot


static func describe(h: Dictionary) -> String:
	if h.is_empty():
		return "— empty —"
	var when := Time.get_datetime_string_from_unix_time(int(h.get("saved_at", 0)) + _tz_bias(), true)
	var pt := int(h.get("play_time", 0.0))
	return "%s   ·   %s   ·   played %d:%02d" % [h.get("label", "?"), when, pt / 3600, (pt / 60) % 60]


static func _tz_bias() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60
