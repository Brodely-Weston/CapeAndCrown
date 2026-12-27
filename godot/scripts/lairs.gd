extends Node
## Stage 2.39: the pirates' lairs (autoload "Lairs"; data/lairs.json, placed by tools/world/place_lairs.gd): a handful of hidden anchorages on the coasts, there to be found
## (scripts/lair_view.gd draws them). Every corsair fleet belongs to one. It puts to sea from there, hunts off the ports it haunts as before (Merchants), helps itself to what is left floating
## of those it has sunk (Loot), and goes home with it, or to mend; there it rests a while and sails again. What it brings lies in the lair's store until there is enough of it, and then a
## smuggler takes it to a port near by: a stolen ship under some other nation's colours, to all appearance a small merchantman. Whoever comes close and knows what to look for sees that she isn't.

signal found(id: String)
signal told(text: String)

const LOOT_SIGHT := 900.0            # how far a corsair goes out of his way for goods in the water
const HOLD_ENOUGH := 0.35            # so much of his hold full, and he goes home
const CRUISE := 1500.0               # seconds at sea before he goes home for water and a rest, whatever he has
const REST := [45.0, 110.0]
const FENCE_AT := 40.0               # units in the store that are worth a voyage
const FENCE_REACH := 45000.0         # how far she goes to sell them
const TELL_AT := 420.0               # metres at which a smuggler can be told from an honest ship
const FOUND_AT := 700.0

var L := {}                          # id -> {name, at, face, shore, roads: Vector2, haunts, ships, blurb}
var store := {}                      # id -> {good: units}
var known := {}                      # id -> true: those the captain has found
var fence_t := {}                    # id -> seconds until the next one may sail
var _t := 0.0


## (Read before anything else is ready: Merchants asks where the corsairs live as it is made.)
func _init() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/lairs.json")) if FileAccess.file_exists("res://data/lairs.json") else {}
	for id: String in d:
		if id.begins_with("_"): continue
		var e: Dictionary = d[id]
		L[id] = {"id": id, "name": e.name, "at": _v(e.at), "face": float(e.face), "shore": _v(e.shore), "roads": _v(e.roads), "haunts": e.haunts, "ships": e.ships, "blurb": e.blurb}


func _ready() -> void:
	new_game()


static func _v(a: Array) -> Vector2: return Vector2(float(a[0]), float(a[1]))


func new_game() -> void:
	for f: Dictionary in Merchants.fleets: if f.has("quest"): f.remove = true             # (somebody else's errand)
	store = {}
	known = {}
	fence_t = {}
	for id: String in L:
		store[id] = {}
		fence_t[id] = randf_range(200.0, 700.0)
		if randf() < 0.5: _stock(id, randf_range(15.0, 45.0))             # (something is lying there already)


func save_state() -> Dictionary:
	return {"store": store, "known": known.keys()}


func load_state(d: Dictionary) -> void:
	new_game()
	for id: String in d.get("store", {}):
		if not L.has(id): continue
		store[id] = {}
		for g: String in d.store[id]: if Economy.goods.has(g): store[id][g] = float(d.store[id][g])
	for id in d.get("known", []): known[id] = true


## Goods such as come that way, from nowhere in particular.
func _stock(id: String, units: float) -> void:
	if Economy.order.is_empty(): return
	var near: Array = _ports_near(L[id].roads, 60000.0)
	for i in 3:
		var g: String = Economy.order[randi() % Economy.order.size()]
		if not near.is_empty() and randf() < 0.8:
			var p: Dictionary = near[randi() % mini(6, near.size())]
			var s: Array = p.sells.filter(func(x: String) -> bool: return not Economy.is_supply(x))
			if not s.is_empty(): g = s[randi() % s.size()]
		store[id][g] = float(store[id].get(g, 0.0)) + ceilf(units / 3.0)


func _ports_near(at: Vector2, reach: float) -> Array:
	var out: Array = []
	for p: Dictionary in World.ports:
		var d := Vector2(p.dock[0], p.dock[1]).distance_to(at)
		if d < reach: out.append([d, p])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out.map(func(e: Array) -> Dictionary: return e[1])


## The lair a corsair who hunts off this place belongs to.
func home_of(at: Vector2) -> String:
	var best := ""
	var bd := INF
	for id: String in L:
		var d := (L[id].roads as Vector2).distance_to(at)
		if d < bd:
			bd = d
			best = id
	return best


func near(at: Vector2, reach: float) -> String:
	var id := home_of(at)
	return id if id != "" and (L[id].roads as Vector2).distance_to(at) < reach else ""


# ------------------------------------------------------------------ the corsairs' comings and goings
static func units(g: Dictionary) -> float:
	var n := 0.0
	for k in g: n += float(g[k])
	return n


static func room(f: Dictionary) -> float:
	var c := 0.0
	for s: Dictionary in f.ships: if s.state != "sinking": c += float(World.ships[s.type].cargo) - units(s.get("cargo", {}))
	return maxf(0.0, c - units(f.get("booty", {})))


## Where a corsair (or a captain sent after corsairs) goes next, if there is something for him to do other than look for prey: his way there, or nothing. Merchants._patrol asks.
func errand(f: Dictionary) -> PackedVector2Array:
	var none := PackedVector2Array()
	var pos: Vector2 = Merchants.lead_pos(f)
	var pirate: bool = f.role == "pirate"
	if f.get("errand", "") == "loot":
		_pick_up(f, pos)
		f.errand = ""
	elif f.get("errand", "") == "home" and L.has(f.get("base", "")) and pos.distance_to(L[f.base].roads) < 160.0:
		_come_home(f)
		return none
	var k := Loot.nearest(pos, LOOT_SIGHT, func(it: Dictionary) -> bool: return not (f.get("left_be", {}) as Dictionary).has(it.id))
	if k >= 0 and room(f) >= 1.0:
		var way := Merchants._leg(pos, Loot.items[k].pos, 0.0)
		(f.get_or_add("left_be", {}) as Dictionary)[Loot.items[k].id] = true          # (once is enough: whatever he left there he had no room for)
		if way.size() >= 2:
			f.errand = "loot"
			f.rest = maxf(float(f.rest), 25.0)
			return way
	if not pirate or not L.has(f.get("base", "")): return none
	var lead: Dictionary = f.ships[0]
	var had := units(f.get("booty", {}))
	var hold := had + room(f)
	if had >= maxf(1.0, hold * HOLD_ENOUGH) or (had > 0.0 and k < 0) or float(lead.hp) < float(lead.max_hp) * 0.55 or float(f.get("cruise", 0.0)) > CRUISE:
		var way := Merchants._leg(pos, L[f.base].roads, 0.0)
		if way.size() >= 2:
			f.errand = "home"
			f.rest = 1e6                                      # (and touches nobody on the way)
			return way
	return none


func _pick_up(f: Dictionary, pos: Vector2) -> void:
	for i in 4:
		var k := Loot.nearest(pos, 90.0)
		if k < 0: return
		var got := Loot.take(k, room(f))
		if got.is_empty(): return
		var b: Dictionary = f.get_or_add("booty", {})
		for g: String in got: b[g] = float(b.get(g, 0.0)) + float(got[g])


func _come_home(f: Dictionary) -> void:
	var s: Dictionary = store[f.base]
	var b: Dictionary = f.get("booty", {})
	for g: String in b: if g != "trophy": s[g] = float(s.get(g, 0.0)) + float(b[g])
	f.booty = {}
	f.errand = ""
	f.cruise = 0.0
	f.left_be = {}
	f.linger = randf_range(REST[0], REST[1])
	f.rest = float(f.linger) + 20.0
	for sh: Dictionary in f.ships:
		if sh.state == "sinking": continue
		sh.hp = sh.max_hp
		sh.rig = 1.0
		sh.erase("_eff")


# ------------------------------------------------------------------ the smugglers
## A smuggler out of this lair with these goods. beat: {c: Vector2, r} the water she keeps to (an errand's), else she makes for a port near by to sell them. {} if it can't be done.
func smuggler(id: String, goods: Dictionary, beat := {}, quest := -1) -> Dictionary:
	var ports := _ports_near(L[id].roads, FENCE_REACH).filter(func(p: Dictionary) -> bool: return p.get("kind", "") != "village" or randf() < 0.3)
	ports = ports.slice(0, 8)
	if ports.is_empty(): return {}
	var to: Dictionary = ports[randi() % ports.size()]
	var flag: Dictionary = ports[randi() % ports.size()]
	var types := ["barca", "lightCaravel", "barinel", "lightCaravel"]
	var stolen: Dictionary = ports[randi() % ports.size()]
	var t := Merchants.local_type(types[randi() % types.size()], stolen.nation)
	var from: Vector2 = L[id].roads
	if not beat.is_empty(): from = Merchants._sea_point_near(beat.c, float(beat.r) * 0.8)
	var way := Merchants._leg(from, Merchants.roads(to) if beat.is_empty() else Merchants._sea_point_near(beat.c, float(beat.r) * 0.8), 0.0)
	if way.size() < 2: return {}
	var f := Merchants._make_fleet("coastal", [to.id, to.id, way], 1)
	var sh := Merchants._new_ship(t)
	sh.laden = 0.92
	sh.crew = roundf(float(World.ships[t].crew_max) * 0.7)
	sh.mix = CrewTypes.make_mix(int(sh.crew), "pirate")
	f.ships = [sh]
	f.nation = flag.nation
	f.cargo = goods.duplicate()
	f.loaded_cap = Merchants.fleet_capacity(f)
	f.smuggler = id
	f.built = stolen.nation
	if not beat.is_empty(): f.beat = beat
	if quest >= 0: f.quest = quest
	Merchants._place_line(f, from, atan2(-(way[1].x - from.x), -(way[1].y - from.y)))
	Merchants.fleets.append(f)
	return f


## She has come to the end of her way (Merchants._enter_port). True if that is all there is to it.
func smuggler_there(f: Dictionary) -> bool:
	if f.has("beat"):
		var pos: Vector2 = Merchants.lead_pos(f)
		for i in 6:
			var way := Merchants._leg(pos, Merchants._sea_point_near(f.beat.c, float(f.beat.r) * 0.85), 0.0)
			if way.size() < 2 or pos.distance_to(way[-1]) < 200.0: continue
			f.path = way
			f.seg = 1
			f.trail = [pos]
			return true
		return true
	if f.get("homeward", false):
		f.remove = true
		return true
	return false


## Sold up: back to the lair, and out of the world.
func smuggler_sails(f: Dictionary) -> void:
	var way := Merchants._leg(Merchants.lead_pos(f), L[f.smuggler].roads, 0.0)
	if way.size() < 2:
		f.remove = true
		return
	f.homeward = true
	f.path = way
	f.seg = 1
	f.trail = [way[0]]
	f.state = "sail"
	f.ships[0].launch = 0.0


## What gives her away, to somebody near enough ("" if nothing, or he is too far off).
func suspicion(f: Dictionary, d: float) -> String:
	if not f.has("smuggler") or d > TELL_AT: return ""
	f.known = true
	return "She flies %s colours, but she is %s-built, her name is painted out, and there are too many men on her deck for a trader." % [
		Merchants.NATION_ADJ.get(f.nation, f.nation), Merchants.NATION_ADJ.get(f.built, f.built)] if f.built != f.nation else "Her name is painted out, she shows no papers when hailed, and there are too many men on her deck for a trader."


func _process(delta: float) -> void:
	_t += delta
	if _t < 1.0: return
	var dt := _t
	_t = 0.0
	if not Merchants.ready_done: return
	for id: String in L:
		fence_t[id] = float(fence_t[id]) - dt
		if float(fence_t[id]) > 0.0 or units(store[id]) < FENCE_AT: continue
		fence_t[id] = randf_range(500.0, 1100.0)
		if Merchants.fleets.any(func(f: Dictionary) -> bool: return f.get("smuggler", "") == id and not f.has("quest")): continue
		var load_ := {}
		var space := 34.0
		for g: String in store[id].keys():
			var n := minf(floorf(float(store[id][g])), space)
			if n < 1.0: continue
			load_[g] = n
			space -= n
		if smuggler(id, load_).is_empty(): continue
		for g: String in load_:
			store[id][g] = float(store[id][g]) - float(load_[g])
			if float(store[id][g]) < 1.0: store[id].erase(g)
	var pl := Merchants.player
	if pl == null or not is_instance_valid(pl) or not Game.at_sea: return
	var here := near(Vector2(pl.position.x, pl.position.z), FOUND_AT)
	if here != "" and not known.has(here):
		known[here] = true
		Skills.gain("adventure", float(Skills.D.xp.lair))
		found.emit(here)
		told.emit("A pirates' lair!  %s: %s\nIt is marked on your chart." % [L[here].name, L[here].blurb])
