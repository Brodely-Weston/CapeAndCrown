extends Node
## Stage 2.39: what the world thinks of the captain (autoload "Renown"; data/renown.json, where every number is). fame: good fame everywhere, which will bring him ships and commissions.
## infamy: bad. rep: his standing with each nation, -100 .. 100.
##
## He gains by handing in battle trophies (what is left floating of the corsairs he or his ships sink: Loot) at the seat of government of any capital. He loses by attacking honest ships,
## if anybody lives to tell of it: another ship of any nation that was near enough to see it (not a corsair) makes for the nearest port, and once she is in, the attack is known. Sunk or
## taken before that, she tells nobody. A nation he has lost the goodwill of shuts its ports to him; one that holds him for a pirate as well hunts him.

signal changed
signal told(text: String)

var D: Dictionary
var fame := 0.0
var infamy := 0.0
var rep := {}
var incidents := {}              # id -> {nation, at: Vector2, sev: {fired, lost}, told: {fired, lost}, patrol, fresh: seconds, fleet, seen: {}}
var _next := 1
var _t := 0.0
var _hunt_cd := 60.0


func _init() -> void:
	D = JSON.parse_string(FileAccess.get_file_as_string("res://data/renown.json"))


func _ready() -> void:
	Game.day_changed.connect(_day)
	Merchants.ship_sunk.connect(func(f: Dictionary, s: Dictionary, _c: String):
		if not Skills.by_us(s): return
		if f.get("role", "") == "pirate" or f.has("smuggler"): beaten(s)
		else: attacked(f, s, "lost"))


func new_game() -> void:
	fame = 0.0
	infamy = 0.0
	rep = {}
	incidents = {}
	for f: Dictionary in Merchants.fleets:                          # (the sea's traffic goes on from one game to the next; what it knew of the last captain does not)
		for k in ["word", "haven", "hurry"]: f.erase(k)
		if f.get("sent", false): f.remove = true
	changed.emit()


func save_state() -> Dictionary:
	return {"fame": fame, "infamy": infamy, "rep": rep}


func load_state(d: Dictionary) -> void:
	new_game()
	fame = float(d.get("fame", 0.0))
	infamy = float(d.get("infamy", 0.0))
	for n: String in d.get("rep", {}): rep[n] = float(d.rep[n])
	changed.emit()


func _day(_d: int) -> void:
	infamy = maxf(0.0, infamy - float(D.decay.infamy))
	for n: String in rep.keys():
		var r := float(rep[n])
		rep[n] = minf(0.0, r + float(D.decay.bad)) if r < 0.0 else maxf(0.0, r - float(D.decay.good))
		if absf(rep[n]) < 0.01: rep.erase(n)
	changed.emit()


# ------------------------------------------------------------------ how he stands
func standing(nation: String) -> float:
	return float(rep.get(nation, 0.0))


func word(nation: String) -> String:
	var out := ""
	for w: Array in D.words: if standing(nation) >= float(w[0]): out = w[1]
	return out


func rank() -> String:
	var out := ""
	for r: Array in D.ranks: if fame >= float(r[0]): out = r[1]
	return out


## Fame wanted for the next rank (0 at the top).
func next_rank() -> float:
	for r: Array in D.ranks: if fame < float(r[0]): return float(r[0])
	return 0.0


## Ships he may have besides the flagship, and the fame at which there will be one more (0: never).
func fleet_limit() -> int:
	var n := 0
	for r: Array in D.fleet: if fame >= float(r[0]): n = int(r[1])
	return n


func next_ship_at() -> float:
	for r: Array in D.fleet: if fame < float(r[0]): return float(r[0])
	return 0.0


## Their ports are shut to him.
func refuses(nation: String) -> bool:
	return standing(nation) <= float(D.refuse)


## They hold him for a pirate.
func hunted(nation: String) -> bool:
	return refuses(nation) and infamy >= float(D.pirate_infamy)


func add_fame(x: float) -> void:
	fame = maxf(0.0, fame + x)
	changed.emit()


func add_infamy(x: float) -> void:
	infamy = clampf(infamy + x, 0.0, 100.0)
	changed.emit()


func add_standing(nation: String, x: float) -> void:
	if nation in ["", "Corsairs"]: return
	var was := hunted(nation)
	var shut := refuses(nation)
	rep[nation] = clampf(standing(nation) + x, -100.0, 100.0)
	if hunted(nation) and not was: told.emit("You are a pirate to %s now. Its ships will attack you on sight." % TownNames.the_realm(nation))
	elif refuses(nation) and not shut: told.emit("The ports of %s are shut to you." % TownNames.the_realm(nation))
	elif shut and not refuses(nation): told.emit("The ports of %s are open to you again." % TownNames.the_realm(nation))
	changed.emit()


## A corsair or a smuggler the fewer: a little fame, and the thanks of whoever's coast it is. (So a captain can win his way back into the good graces of a nation that has shut its ports to him.)
func beaten(s: Dictionary) -> void:
	add_fame(float(D.pirate_sunk.fame))
	var near: Array = Regions.nearest_port(s.pos)
	if not near.is_empty(): add_standing(near[0].nation, float(D.pirate_sunk.standing))


# ------------------------------------------------------------------ battle trophies
func office(p: Dictionary) -> String:
	return D.offices.get(Regions.of_port(p), D.offices[""])


func takes_trophies(p: Dictionary) -> bool:
	return p.get("kind", "") == "capital" and not refuses(String(p.nation))


## All the trophies aboard the fleet handed in here. How many.
func hand_in(p: Dictionary) -> int:
	var n := int(Quests.aboard("trophy") + 0.001)
	if n <= 0 or not takes_trophies(p): return 0
	Quests._unload("trophy", n)
	Game.gold += int(D.trophy.ducats) * n
	add_fame(float(D.trophy.fame) * n)
	add_infamy(float(D.trophy.infamy) * n)
	add_standing(p.nation, float(D.trophy.standing) * n)
	Economy.player_money_changed.emit()
	Quests.note("trophies", {"port": p.id, "n": n})
	return n


# ------------------------------------------------------------------ attacks, and who saw them
static func honest(f: Dictionary) -> bool:
	return f.get("role", "") in ["trade", "patrol"] and not f.has("smuggler") and not f.has("venture")


## He (or a ship of his) has fired on, sunk or taken a ship of this fleet.
func attacked(f: Dictionary, s: Dictionary, what: String) -> void:
	if f.is_empty() or not honest(f): return
	var i := {}
	for k in incidents: if incidents[k].fleet == f.id: i = incidents[k]
	if i.is_empty():
		if f.get("target") is String and f.target == "player" and f.get("mode", "") in ["hunt", "fight"]: return          # (she came for us)
		i = {"id": _next, "fleet": f.id, "nation": f.nation, "sev": {"fired": 0, "lost": 0}, "told": {"fired": 0, "lost": 0}, "patrol": f.role == "patrol", "seen": {}, "at": Vector2.ZERO, "fresh": 0.0}
		incidents[_next] = i
		_next += 1
	i.sev[what] = 1 if what == "fired" else int(i.sev.lost) + 1
	i.at = s.pos if s.has("pos") else Merchants.lead_pos(f)
	i.fresh = 25.0
	_look_about(i, f)


## Everyone within sight of it, now.
func _look_about(i: Dictionary, victim: Dictionary) -> void:
	var sight := Merchants.SIGHT * lerpf(1.0, float(D.sight_storm), clampf(World.storm, 0.0, 1.0))
	if Game.minutes < 330.0 or Game.minutes > 1200.0: sight *= float(D.sight_night)
	for o: Dictionary in Merchants.fleets:
		if not honest(o) or i.seen.has(o.id): continue
		var eyes: Array = o.ships.filter(func(s: Dictionary) -> bool: return s.state != "sinking" and not s.get("held", false))
		if is_same(o, victim) and eyes.size() < 2 and int(i.sev.lost) == 0: continue            # (alone: nobody saw it but she)
		if not eyes.any(func(s: Dictionary) -> bool: return (s.pos as Vector2).distance_to(i.at) <= sight): continue
		i.seen[o.id] = true
		var had: bool = o.has("word")
		(o.get_or_add("word", {}) as Dictionary)[i.id] = true
		if o.state == "port":
			o.tell_in = 12.0
			continue
		if not had: _send(o)


## She makes for the nearest port to tell of it.
func _send(o: Dictionary) -> void:
	if o.get("mode", "") in ["hunt", "fight", "flee"]: return          # (when she is out of it: Merchants._patrol)
	var way := way_to_tell(o)
	if way.size() < 2: return
	o.path = way
	o.seg = 1
	o.trail = [way[0]]
	o.progress_d = INF
	o.progress_t = 0.0
	if o.role == "trade":
		o.to = o.haven
		o.final = ""
		o.stops = []
	o.hurry = float(D.witness_hurry)
	told.emit("%s has seen it, and makes for %s to tell of it." % [_who(o), World.port_by_id(o.haven).name])


func _who(o: Dictionary) -> String:
	return "A %s %s" % [Merchants.NATION_ADJ.get(o.nation, o.nation), "patrol" if o.role == "patrol" else String(World.ships[o.ships[0].type].name).to_lower()]


## The way from where she is to the nearest port she can reach.
func way_to_tell(o: Dictionary) -> PackedVector2Array:
	var pos: Vector2 = Merchants.lead_pos(o)
	var list: Array = []
	for r: Array in Merchants._port_roads: list.append([(r[1] as Vector2).distance_to(pos), r])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for e: Array in list.slice(0, 5):
		var leg := Merchants._leg(pos, e[1][1], 0.0)
		if leg.size() < 2: continue
		o.haven = e[1][0]
		return leg
	return PackedVector2Array()


## She is in, and tells what she saw.
func deliver(o: Dictionary, port_id: String) -> void:
	var w: Dictionary = o.get("word", {})
	o.erase("word")
	o.erase("hurry")
	for id in w:
		var i: Dictionary = incidents.get(id, {})
		if i.is_empty(): continue
		var much := float(D.patrol) if i.patrol else 1.0
		var ds := 0.0
		var di := 0.0
		for k: String in ["fired", "lost"]:
			var n := int(i.sev[k]) - int(i.told[k])
			ds += float(D[k][0]) * n * much
			di += float(D[k][1]) * n * much
			i.told[k] = i.sev[k]
		if ds == 0.0: continue
		add_infamy(di)
		told.emit("Word of your attack has reached %s: your name suffers with %s." % [World.port_by_id(port_id).name, TownNames.the_realm(i.nation)])
		add_standing(i.nation, ds)


func _process(delta: float) -> void:
	_t += delta
	_hunt_cd -= delta
	if _t < 1.0: return
	var dt := _t
	_t = 0.0
	if incidents.is_empty() and rep.is_empty(): return
	for id in incidents.keys():
		var i: Dictionary = incidents[id]
		var f := Merchants.fleet_by_id(int(i.fleet))
		if float(i.fresh) > 0.0:
			i.fresh = float(i.fresh) - dt
			if not f.is_empty(): i.at = Merchants.lead_pos(f)
			_look_about(i, f)
		elif not Merchants.fleets.any(func(o: Dictionary) -> bool: return (o.get("word", {}) as Dictionary).has(id)): incidents.erase(id)
	for o: Dictionary in Merchants.fleets:
		if o.has("word") and o.has("tell_in") and o.state == "port":
			o.tell_in = float(o.tell_in) - dt
			if float(o.tell_in) <= 0.0:
				o.erase("tell_in")
				deliver(o, o.to)
	_hunters()


## The war fleets sent out after a pirate.
func _hunters() -> void:
	var pl := Merchants.player
	if _hunt_cd > 0.0 or pl == null or not is_instance_valid(pl) or not Game.at_sea or infamy < float(D.pirate_infamy): return
	_hunt_cd = 10.0
	var at := Vector2(pl.position.x, pl.position.z)
	var best := {}
	var bd := float(D.hunters.within)
	for id: String in Merchants._patrol_ports():
		var p := World.port_by_id(id)
		if not hunted(p.nation): continue
		var d := Merchants.roads(p).distance_to(at)
		if d < bd:
			bd = d
			best = p
	if best.is_empty() or Merchants.fleets.any(func(f: Dictionary) -> bool: return f.get("sent", false)): return
	_hunt_cd = float(D.hunters.every)
	var f := Merchants._new_patrol(best.id, "heavy_capital" if best.get("kind", "") == "capital" else "heavy_port", true)
	if f.is_empty(): return
	f.sent = true
	f.target = "player"
	Merchants.fleets.append(f)
	told.emit("%s has sent a war fleet out after you." % best.name)
