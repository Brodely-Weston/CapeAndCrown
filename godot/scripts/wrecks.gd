class_name Wrecks
## Stage 2.63: ships that went down, and what a captain with salvage tackle can do about them. (Stage 2.68: timber floats. A wreck lies awash where she foundered, in water of any depth, and stays there.) A wreck lies there until she is found; a ship with the tackle ("salvage", among her special
## equipment) that is no smaller than the wreck raises her and takes her in tow. She is no ship of the fleet: she has no crew, and goes where the rope goes. In port she is left lying in the
## harbour, for as long as he likes, or is taken in tow again when he sails. A shipyard that builds hulls of her size makes a ship of her again, for less than a new one costs, and in less time.
## All of them are in Game.wrecks: {id, key (one of the named ones, or ""), type, given, build, pos, heading, state, port, ready, known, hurt (0..1), day, own, fittings}.
##   state: "down" where she sank, "tow" behind the captain's ship, "port" in the harbour of `port`, "yard" on its slip till day `ready`.
## Drawn, raised and towed by scripts/wreck_view.gd.

const FILE := "res://data/wrecks.json"
const SIZES := [["small", 0.0], ["medium", 60.0], ["large", 150.0], ["massive", 500.0]]          # by tons
const KEPT := 24                   # nameless ships sunk in the course of the game that are remembered; the oldest go
const DEEP := -34.0                # the old wrecks one hears of in port lie in no deeper water than this
const SHARE := [0.40, 0.60]        # of what a new hull costs: hardly hurt .. hardly there
const TIME := 0.55                 # of the days one takes

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty(): _data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


## 0 small .. 3 massive.
static func rank(type: String) -> int:
	var t := float(World.ships.get(type, {}).get("tons", 0.0))
	for i in range(SIZES.size() - 1, -1, -1): if t >= float(SIZES[i][1]): return i
	return 0


static func size_name(type: String) -> String: return SIZES[rank(type)][0]


static func new_game() -> void:
	Game.wrecks = []
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for key: String in data().named:
		var n: Dictionary = data().named[key]
		if not World.ships.has(n.type): continue
		var at := _site(World.port_by_id(n.near), n.type, float(n.from), float(n.to), rng)
		if at != Vector2.INF: add(n.type, at, rng.randf_range(-PI, PI), {"key": key, "given": n.name, "build": n.get("build", {}), "hurt": 1.0, "day": -400})
	var ports: Array = World.ports.filter(func(p: Dictionary) -> bool: return p.has("dock") and not (p.get("ships", []) as Array).is_empty())
	for i in int(data().old) * 2:
		if Game.wrecks.size() >= int(data().old) + data().named.size() or ports.is_empty(): break
		var p: Dictionary = ports[rng.randi() % ports.size()]
		var kinds: Array = (p.ships as Array).filter(func(t: String) -> bool: return World.ships.has(t) and float(World.ships[t].length) > 8.0 and not World.ships[t].has("later"))
		if kinds.is_empty(): continue
		var type: String = kinds[rng.randi() % kinds.size()]
		var at := _site(p, type, 250.0, 1500.0, rng)
		if at != Vector2.INF: add(type, at, rng.randf_range(-PI, PI), {"hurt": rng.randf_range(0.3, 1.0), "day": -rng.randi_range(20, 900)})


## A place off a port where a ship may lie on the bottom.
static func _site(p: Dictionary, type: String, near: float, far: float, rng: RandomNumberGenerator) -> Vector2:
	if not p.has("dock"): return Vector2.INF
	var st: Dictionary = World.ships[type]
	for i in 60:
		var q := Vector2(p.dock[0], p.dock[1]) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(near, far)
		var h: float = World.height_at(q.x, q.y)
		if h > -5.0 or h < DEEP: continue
		var ok := true
		for a in 8:
			var e := q + Vector2.from_angle(a * TAU / 8.0) * (float(st.length) * 0.5 + 8.0)
			if World.height_at(e.x, e.y) > -4.0 or World.obstacle_at(e.x, e.y): ok = false; break
		if ok: return q
	return Vector2.INF


static func add(type: String, pos: Vector2, heading: float, more := {}) -> Dictionary:
	var id := 1
	for w: Dictionary in Game.wrecks: id = maxi(id, int(w.id) + 1)
	var w := {"id": id, "key": "", "type": type, "given": "", "build": {}, "pos": pos, "heading": heading, "state": "down", "port": "", "ready": 0, "known": false, "hurt": 0.6, "day": Game.day, "own": false, "fittings": {}}
	w.merge(more, true)
	Game.wrecks.append(w)
	return w


static func by_id(id: int) -> Dictionary:
	for w: Dictionary in Game.wrecks: if int(w.id) == id: return w
	return {}


static func in_tow() -> Dictionary:
	for w: Dictionary in Game.wrecks: if w.state == "tow": return w
	return {}


static func in_port(port: String) -> Array: return Game.wrecks.filter(func(w: Dictionary) -> bool: return w.state == "port" and w.port == port)


static func at_yard(port: String) -> Array: return Game.wrecks.filter(func(w: Dictionary) -> bool: return w.state == "yard" and w.port == port)


## "the wreck of a nau", "the wreck of the Santa Maria".
static func text(w: Dictionary) -> String:
	if String(w.given) != "": return "the wreck of the %s" % w.given
	var n := String(World.ships[w.type].name).to_lower()
	return "the wreck of %s %s" % ["an" if n[0] in "aeiou" else "a", n]


# ------------------------------------------------------------------ going down
## Whether a ship that founders there stays afloat, awash. Close in by a harbour, where she would lie in the way, she goes to the bottom, and that is the last of her.
static func floats(at: Vector2) -> bool:
	if World.height_at(at.x, at.y) > -3.0: return false
	for p: Dictionary in World.ports: if p.has("dock") and Vector2(p.dock[0], p.dock[1]).distance_to(at) < 160.0: return false
	return true


## A ship has gone down as far as she will (Merchants.ship_settled): the wreck ({}: nothing is left of her).
static func sunk(s: Dictionary) -> Dictionary:
	if not s.get("floats", false): return {}
	var made := add(s.type, s.pos, float(s.heading), {"given": String(s.get("given", "")), "build": s.get("build", {}), "hurt": randf_range(0.45, 1.0), "whole": true, "known": true, "fittings": {}})
	var old: Array = Game.wrecks.filter(func(w: Dictionary) -> bool: return w.state == "down" and w.key == "" and not w.own and int(w.day) >= 0)
	if old.size() > KEPT: Game.wrecks.erase(old[0])
	return made


## The captain's own ship is left where she foundered (Game.wreck: main.gd _rescue).
static func lost_own(g: Dictionary) -> void:
	for w: Dictionary in Game.wrecks.duplicate(): if w.own and w.state == "down": w.own = false
	add(g.type, g.pos, float(g.heading), {"given": String(g.get("given", "")), "build": g.get("build", {}), "own": true, "known": true, "hurt": 0.8, "fittings": g.get("fittings", {})})


# ------------------------------------------------------------------ raising her
static func has_tackle() -> bool: return float(ShipFittings.total(-1).get("salvage", 0.0)) > 0.0


## Why the captain's ship can't raise her ("" if she can).
static func why_not_raise(w: Dictionary) -> String:
	if not has_tackle(): return "It would take salvage tackle to raise her: special equipment, for a ship of 150 tons or more."
	if rank(Game.ship_type) < rank(w.type): return "She is a %s ship, and yours is %s: the wreck would pull you under, not you her up." % [size_name(w.type), size_name(Game.ship_type)]
	if not in_tow().is_empty(): return "You have a wreck in tow already."
	return ""


static func raised(w: Dictionary) -> void:
	w.state = "tow"
	w.known = true
	if w.own: Game.wreck = {}
	Quests.note("raise", {"ship": w.type, "key": w.key})


## What is left of the way she makes with that behind her.
static func drag(w: Dictionary) -> float:
	if w.is_empty(): return 1.0
	return clampf(1.0 - 0.26 - 0.40 * float(World.ships[w.type].tons) / maxf(1.0, float(World.ships[Game.ship_type].tons)), 0.32, 0.72)


static func rope(w: Dictionary) -> float: return 12.0 + float(World.ships[w.type].length) * 0.30


# ------------------------------------------------------------------ in port
static func moored(w: Dictionary, port: String) -> void:
	w.state = "port"
	w.port = port


## Out of the harbour with him again. (One at a time.)
static func take_out(w: Dictionary) -> String:
	if rank(Game.ship_type) < rank(w.type): return "Your %s is too small a ship to tow her." % World.ships[Game.ship_type].name.to_lower()
	if not has_tackle(): return "Without salvage tackle aboard you have nothing to tow her by."
	for o: Dictionary in in_port(w.port): o.erase("goes")
	w["goes"] = true
	return ""


## The largest hull they have a slip for in that port: 0 .. 3, or -1 where there is no yard.
static func yard_rank(port: String) -> int:
	var best := -1
	for t: String in World.port_by_id(port).get("ships", []):
		if World.ships.has(t) and not World.ships[t].has("later"): best = maxi(best, rank(t))
	return best


## {ducats, days, new: what a new hull of that kind would cost, goods}
static func quote(w: Dictionary) -> Dictionary:
	var fresh := maxi(int(Shipwright.quote(w.type, w.build, false).total), int(World.ships[w.type].price))
	var n: Dictionary = data().named.get(w.key, {})
	var share: float = float(n.share) if n.has("share") else lerpf(SHARE[0], SHARE[1], clampf(float(w.hurt), 0.0, 1.0))
	return {"ducats": int(roundf(fresh * share / 10.0)) * 10, "days": maxi(2, roundi(Shipwright.days(w.type, w.build) * TIME * (1.3 if w.key != "" else 1.0))), "new": fresh, "goods": n.get("goods", {})}


static func why_not_restore(w: Dictionary) -> String:
	var port: String = w.port
	if yard_rank(port) < 0: return "There is no shipyard here."
	if yard_rank(port) < rank(w.type): return "She is a %s ship, and they have no slip here for more than a %s one." % [size_name(w.type), SIZES[yard_rank(port)][0]]
	if not at_yard(port).is_empty(): return "They have another wreck on the slip. One at a time."
	var q := quote(w)
	for g: String in q.goods: if Economy.sellable(g) < int(q.goods[g]): return "The yard wants %d %s for her, and has none." % [int(q.goods[g]), Economy.good_name(g).to_lower()]
	if Game.gold < int(q.ducats): return "Not enough ducats."
	return ""


static func restore(w: Dictionary) -> bool:
	if w.state != "port" or why_not_restore(w) != "": return false
	var q := quote(w)
	for g: String in q.goods: Economy._set_cargo(g, float(Game.cargo.get(g, 0.0)) - float(q.goods[g]))
	Game.gold -= int(q.ducats)
	w.state = "yard"
	w.erase("goes")
	w.ready = Game.day + int(q.days)
	Economy.player_money_changed.emit()
	return true


static func is_ready(w: Dictionary) -> bool: return w.state == "yard" and Game.day >= int(w.ready)


static func why_not_fetch(w: Dictionary) -> String:
	if not is_ready(w): return "She wants %d more day%s." % [int(w.ready) - Game.day, "" if int(w.ready) - Game.day == 1 else "s"]
	if Fleet.ships.size() >= Renown.fleet_limit(): return "No more captains will follow you yet: she waits here till there is a place for her in your fleet."
	return ""


## A ship again: into the fleet, with hands enough to work her and their bread for three weeks. ({} if not)
static func fetch(w: Dictionary) -> Dictionary:
	if why_not_fetch(w) != "": return {}
	Game.wrecks.erase(w)
	var s: Dictionary = Merchants._new_ship(w.type)
	s.build = w.build
	s.given = w.given
	s.fittings = ShipFittings.shape(w.type, w.get("fittings", {}))
	if w.key != "" and data().named.get(w.key, {}).get("relic", false): s.relic = w.key
	s.mix = {"novice": ceili(float(World.ships[w.type].crew_max) * Ship.CREW_TO_SAIL)}
	var d := World.port_by_id(w.port)
	if d.has("dock"): s.pos = Vector2(d.dock[0], d.dock[1])
	Shipwright.fit_out(s)
	Fleet.add_ship(s, {"food": float(Economy.provision_need("food", 21.0, s.mix, {})), "water": float(Economy.provision_need("water", 21.0, s.mix, {}))})
	return s


# ------------------------------------------------------------------ what is told of them
## A wreck near that port that he doesn't know of yet; asked for in its tavern. It goes on his chart. "" if nobody knows of any.
static func hearsay(port: String) -> String:
	var p := World.port_by_id(port)
	if not p.has("dock"): return ""
	var here := Vector2(p.dock[0], p.dock[1])
	var best := {}
	for w: Dictionary in Game.wrecks:
		if w.state != "down" or w.known: continue
		if (w.pos as Vector2).distance_to(here) < 6000.0 and (best.is_empty() or (w.pos as Vector2).distance_to(here) < (best.pos as Vector2).distance_to(here)): best = w
	if best.is_empty(): return ""
	best.known = true
	var to: Vector2 = best.pos - here
	var way: String = ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][posmod(roundi(to.angle() / (PI / 4.0)), 8)]
	var n: Dictionary = data().named.get(best.key, {})
	return "%s lies to the %s of the harbour, and at low water her masts still show.%s I'll put a cross on your chart." % [text(best).left(1).to_upper() + text(best).substr(1), way, " " + String(n.blurb) if n.has("blurb") else ""]


static func save_state() -> Array:
	return Game.wrecks.map(func(w: Dictionary) -> Dictionary:
		var d: Dictionary = w.duplicate()
		d.pos = [w.pos.x, w.pos.y]
		return d)


static func load_state(a: Array) -> void:
	Game.wrecks = []
	for d: Dictionary in a:
		if not World.ships.has(String(d.get("type", ""))): continue
		d.pos = Vector2(float(d.pos[0]), float(d.pos[1]))
		for k: String in ["id", "ready", "day"]: d[k] = int(d[k])
		Game.wrecks.append(d)
