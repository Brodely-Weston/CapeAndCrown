extends Node
## Stage 2.39: the captains of the player's other ships (autoload "Captains"; data/captains.json, written by tools/data/build_captains.py). Every nation has one or two with a name and a story, to
## be found in their home ports; others are met with here and there. One can be given a ship of the fleet that has none, or join with his own, which leaves with him. A ship without a captain
## still follows, not so well sailed nor so well fought. nav: how she sails; gun: how she fights; trade: what he makes of a cargo.
##
## In port a captain may be sent off by himself: to trade with money he is given, or to hunt corsairs. Then his ship is a fleet of her own among the others in the sea's traffic (Merchants) and
## lives by the same rules -- she buys and sells at the real prices, meets weather, corsairs and patrols, far off in outline and near by in full -- until her time is up. She then makes for the
## port agreed on and waits for the captain-general there. She can be lost.

signal changed
signal told(text: String)

const STAY := 8                      # days a man looking for a ship is to be found in the same port
const DAY := 180.0                   # seconds of sailing to a day at sea, as orders are given (Settings.sea_clock at its usual 8)
const TERMS := [10, 20, 40]          # days
const CUT := 0.12                    # his share of a voyage's profit
const NO_CAPTAIN := 0.94             # how a ship sails without one
const HANDLED := [0.97, 0.985, 1.0, 1.015, 1.03]
const FOUGHT := [0.9, 0.97, 1.03, 1.09, 1.15]
const ROUND := 1500.0                # how far off the haunt he cruises,
const WATCH := 3000.0                # and how far from it he goes for a corsair
const BACK_AFTER := 40               # days till a named captain who has lost his ship is home again

var known := {}                      # id -> data/captains.json
var by_port := {}
var gone := {}                       # id -> day he is back
var clock := 0.0
var _t := 0.0


func _ready() -> void:
	for c: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/captains.json")).captains:
		known[c.id] = c
		(by_port.get_or_add(c.port, []) as Array).append(c.id)
	Merchants.ship_sunk.connect(_on_sunk)


func new_game() -> void:
	for f: Dictionary in Merchants.fleets.duplicate(): if f.has("venture"): Merchants.fleets.erase(f)
	gone = {}
	clock = 0.0


func save_state() -> Dictionary: return {"gone": gone, "clock": clock}


func load_state(d: Dictionary) -> void:
	new_game()
	clock = float(d.get("clock", 0.0))
	for k: String in d.get("gone", {}): gone[k] = int(d.gone[k])


# ------------------------------------------------------------------ who there is
static func woman(c: Dictionary) -> bool: return c.get("sex", "m") == "f"
static func she(c: Dictionary) -> String: return "she" if woman(c) else "he"
static func She(c: Dictionary) -> String: return "She" if woman(c) else "He"
static func her(c: Dictionary) -> String: return "her" if woman(c) else "him"
static func his(c: Dictionary) -> String: return "her" if woman(c) else "his"


func _worth(c: Dictionary) -> int: return int(c.nav) + int(c.trade) + int(c.gun)


func _finish(c: Dictionary) -> Dictionary:
	c = c.duplicate()
	for k in ["nav", "trade", "gun"]: c[k] = int(c[k])
	c.region = String(Regions.of_nation(c.nation))
	var w := _worth(c)
	c.fee = int(round(pow(float(w), 1.9) * 3.2 / 10.0)) * 10
	c.wage = 2 + w
	return c


## His own ship, if he has one: [type, what it costs to take her on with him], or [].
func own_ship(c: Dictionary) -> Array:
	if not known.has(c.id): return []
	var types := ["barca", "lightCaravel", "barinel"] if int(c.trade) >= int(c.gun) else ["fusta", "lightCaravel", "bergantim"]
	var t := Merchants.local_type(String(c.get("ship", types[absi(hash(c.id)) % 3])), c.nation, int(c.gun) > int(c.trade))
	return [t, int(round(float(World.ships[t].price) * 0.55 / 50.0)) * 50]


func serving(id: String) -> bool:
	return Fleet.ships.any(func(s: Dictionary) -> bool: return s.has("captain") and s.captain.id == id)


func market(port: Dictionary, day: int) -> Array:
	var out: Array = []
	for id: String in by_port.get(port.get("id", ""), []):
		if not serving(id) and int(gone.get(id, 0)) <= day: out.append(_finish(known[id]))
	var kind: String = port.get("kind", "port")
	var rng := RandomNumberGenerator.new()
	var span := day / STAY
	rng.seed = hash("%s captains %d" % [port.get("id", ""), span])
	var n: int = {"capital": 2, "port": 1}.get(kind, 1 if rng.randf() < 0.4 else 0)
	var region := String(Regions.of_nation(String(port.get("nation", ""))))
	for i in n:
		var id := "any:%s:%d:%d" % [port.id, span, i]
		var c := {"id": id, "nation": port.nation, "port": port.id, "name": Officers._name(region, rng), "nav": 1, "trade": 1, "gun": 1}
		for k in rng.randi_range(2, 7 if kind == "capital" else 5):
			var what: String = ["nav", "trade", "gun"][rng.randi() % 3]
			c[what] = mini(4, int(c[what]) + 1)
		c.bio = _story(c, rng)
		if not serving(id) and not gone.has(id): out.append(_finish(c))
	return out


func _story(c: Dictionary, rng: RandomNumberGenerator) -> String:
	var best := "nav"
	for k in ["trade", "gun"]: if int(c[k]) > int(c[best]): best = k
	var l: Array = {"nav": ["Has lost no ship yet, and mentions it.", "Was a pilot until the ship was sold under him.", "Knows this coast better than the people who live on it."],
		"trade": ["Used to sail for a merchant house that is no more.", "Counts everything twice, the crew included.", "Has friends in every warehouse between here and the next cape."],
		"gun": ["Fought corsairs for pay, and would again.", "Learnt gunnery in somebody else's war.", "Has a quick temper, and quicker gun crews."]}[best]
	return l[rng.randi() % l.size()]


# ------------------------------------------------------------------ signing on and paying off
## Into the ship s, which has no captain. False if it can't be.
func hire(c: Dictionary, s: Dictionary) -> bool:
	if Game.gold < int(c.fee) or s.has("captain") or serving(c.id): return false
	Game.gold -= int(c.fee)
	_give(s, c)
	Economy.player_money_changed.emit()
	return true


## With his own ship and her people.
func hire_with_ship(c: Dictionary) -> bool:
	var own := own_ship(c)
	if own.is_empty() or serving(c.id) or Fleet.ships.size() >= Renown.fleet_limit() or Game.gold < int(c.fee) + int(own[1]): return false
	Game.gold -= int(c.fee) + int(own[1])
	var s: Dictionary = Merchants._new_ship(own[0])
	var st: Dictionary = World.ships[own[0]]
	s.mix = CrewTypes.make_mix(ceili(maxf(float(st.crew_max) * 0.6, float(st.crew_max) * Ship.CREW_TO_SAIL)), "patrol" if int(c.gun) > int(c.trade) else "trade")
	s.owned = c.id
	var p := World.port_by_id(Game.port_id)
	if p.has("dock"): s.pos = Vector2(p.dock[0], p.dock[1])
	Fleet.add_ship(s, {"food": float(Economy.provision_need("food", 14.0, s.mix, {})), "water": float(Economy.provision_need("water", 14.0, s.mix, {}))})
	_give(s, c)
	Economy.player_money_changed.emit()
	return true


func _give(s: Dictionary, c: Dictionary) -> void:
	s.captain = c
	changed.emit()
	Fleet.changed.emit()


## Paid off. If the ship is his own, he takes her with him; what is ours aboard goes back to the flagship first, as far as there is room.
func dismiss(s: Dictionary) -> void:
	if not s.has("captain") or s.has("away"): return
	var c: Dictionary = s.captain
	s.erase("captain")
	if s.get("owned", "") == c.id:
		for g: String in (s.cargo as Dictionary).keys():
			if not Economy.is_supply(g): Fleet.transfer_cargo(Fleet.ships.find(s), -1, g, 1e9)
		Fleet.remove_ship(s)
		Merchants.forget_visual(int(s.uid))
	changed.emit()
	Fleet.changed.emit()


func wages() -> int:
	var w := 0
	for s: Dictionary in Fleet.ships: if s.has("captain"): w += int(s.captain.wage)
	return w


# ------------------------------------------------------------------ what he is worth to her
func handling(s: Dictionary) -> float:
	return HANDLED[clampi(int(s.captain.nav), 1, 5) - 1] if s.has("captain") else NO_CAPTAIN


func gunnery(s: Dictionary) -> float:
	var base := clampf(0.72 + 0.28 * float(CrewTypes.mix_factors(s.mix).fight), 0.7, 1.15)
	return base * (FOUGHT[clampi(int(s.captain.gun), 1, 5) - 1] if s.has("captain") else 0.85)


## What his goods fetch, after harbour dues, brokers and the rest, as a share of the price: the better he bargains, the more.
func bargain(f: Dictionary) -> float:
	return 0.80 + 0.03 * (int(f.ships[0].captain.trade) - 1)


# ------------------------------------------------------------------ orders of his own
## Why he can't be sent, or "".
func why_not(s: Dictionary, task: String) -> String:
	if s.state == "sinking" or s.has("away"): return "She is not here."
	if not s.has("captain"): return "She has no captain."
	if Game.at_sea or not Fleet.is_near(s): return "Orders are given in port."
	if CrewTypes.count(s.mix) < ceili(float(World.ships[s.type].crew_max) * Ship.CREW_TO_SAIL): return "She has too few hands."
	if float(s.hp) < float(s.max_hp) * 0.5: return "She needs mending first."
	if task == "hunt" and not armed(s): return "She has no guns."
	return ""


func armed(s: Dictionary) -> bool:
	return not Guns.batteries(s.type, s.get("fittings", {})).is_empty()


## The corsairs' haunts he could be sent to from here: [[name, Vector2, metres]], the nearest first.
func haunts(p: Dictionary) -> Array:
	var at := Merchants.roads(p)
	var out: Array = []
	var seen := {}
	for l: Array in Merchants._lairs:
		if seen.has(l[0]): continue
		seen[l[0]] = true
		var q := World.port_by_id(l[0])
		var d := (l[1] as Vector2).distance_to(at)
		if d < 60000.0 and Merchants.same_sea(p, q): out.append([q.name, l[1], d])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
	return out.slice(0, 6)


## Near enough to be told to wait there.
func near(p: Dictionary, q: Dictionary) -> bool:
	return Merchants.roads(p).distance_to(Merchants.roads(q)) < 40000.0


## Bread and water for so many days, for a cruise that earns nothing on the way.
func outfit(s: Dictionary, days: int) -> int:
	var r := Economy.daily_rations(s.mix)
	return ceili((float(r.food) * float(Economy.goods.food.base) + float(r.water) * float(Economy.goods.water.base)) * days)


## Off she goes. meet: the port where she is to be found afterwards. stake: ducats to trade with; haunt: [name, Vector2] to cruise off.
func send(s: Dictionary, task: String, days: int, meet: String, stake := 0, haunt := []) -> bool:
	if why_not(s, task) != "": return false
	var cost := stake if task == "trade" else outfit(s, days)
	if Game.gold < cost: return false
	Game.gold -= cost
	s.away = {"task": task, "until": clock + days * DAY, "port": meet, "from": Game.port_id, "stake": stake, "sunk": 0, "fid": -1, "done": false, "haunt": [haunt[0], haunt[1].x, haunt[1].y] if not haunt.is_empty() else []}
	Fleet._sync(true)
	var goods := {}
	if task == "trade":
		for g: String in (s.cargo as Dictionary).keys():
			if Economy.is_supply(g) or g == "trophy": continue
			goods[g] = float(s.cargo[g])
			s.cargo.erase(g)
	_launch(s, {"wallet": float(stake), "cargo": goods, "to": Game.port_id, "from": Game.port_id, "state": "port"})
	Economy.player_money_changed.emit()
	Fleet.changed.emit()
	changed.emit()
	return true


## Her fleet in the sea's traffic: when she is sent off, and again after a game is loaded (d: Captains.snapshot).
func _launch(s: Dictionary, d: Dictionary) -> void:
	var a: Dictionary = s.away
	var p := World.port_by_id(d.to)
	var here := Merchants.roads(p)
	var f: Dictionary
	s.laden = 1.0
	if a.task == "trade":
		f = Merchants._make_fleet("coastal", [d.from, d.to, PackedVector2Array([here, here])], 1)
		f.basis = d.get("basis", {})
		if f.basis.is_empty(): for g: String in d.cargo: f.basis[g] = float(Skills.basis.get(g, Economy.goods[g].base))
		f.cargo = d.cargo
		f.wallet = float(d.wallet)
		f.spent = 0
		for g: String in d.cargo: f.spent += int(float(d.cargo[g]) * float(f.basis.get(g, 0.0)))
	else:
		var home := Vector2(float(a.haunt[1]), float(a.haunt[2]))
		f = {"id": Merchants._next_id, "kind": Merchants.PATROL_KINDS.keys()[0], "from": d.from, "to": d.from, "path": PackedVector2Array([here, here]), "seg": 1, "state": "sail", "wait": 0.0,
			"trail": [], "scatter": 0.0, "blocked": 0.0, "stuck": 0.0, "detours": 0, "role": "patrol", "foes": {}, "mode": "patrol", "target": null, "home": home, "think": 1.0, "rest": 0.0,
			"hunt_t": 0.0, "orbit": 1.0, "leg": randi() % 5, "reinforce": false, "called": true, "booty": d.get("booty", {})}
		Merchants._next_id += 1
	f.nation = "Portugal"
	f.ships = [s]
	f.venture = true
	f.label = "%s, in your service" % s.captain.name
	a.fid = f.id
	Merchants.fleets.append(f)
	s.throttle = 1.0
	if a.task == "trade" and d.state == "port":
		f.state = "port"
		f.to = d.to
		f.wait = 6.0
		if not s.has("anchor") or d.has("pos"):
			var kept: Dictionary = f.cargo
			f.cargo = {}
			Merchants._enter_port(f, true)
			f.cargo = kept
			f.wait = 6.0
		f.loaded_cap = Merchants.fleet_capacity(f)
		return
	var pos: Vector2 = s.pos
	if d.has("pos"): pos = Vector2(float(d.pos[0]), float(d.pos[1]))
	elif World.height_at(pos.x, pos.y) > -1.4: pos = here
	s.pos = pos
	s.state = "sail"
	s.launch = 0.0
	var way := Merchants._leg(pos, here if a.task == "trade" else f.home, 0.0)
	if way.size() < 2: way = PackedVector2Array([pos, pos + Vector2(1, 0)])
	f.path = way
	f.trail = [pos]
	f.loaded_cap = Merchants.fleet_capacity(f)


func fleet_of(s: Dictionary) -> Dictionary:
	return Merchants.fleet_by_id(int(s.away.fid)) if s.has("away") else {}


## For a save: how things stand with her.
func snapshot(s: Dictionary) -> Dictionary:
	var a: Dictionary = (s.away as Dictionary).duplicate()
	var f := fleet_of(s)
	if not f.is_empty():
		a.at = {"wallet": float(f.get("wallet", 0.0)), "cargo": f.get("cargo", {}), "basis": f.get("basis", {}), "booty": f.get("booty", {}), "from": f.from, "to": f.to, "state": f.state, "pos": [s.pos.x, s.pos.y]}
	a.fid = -1
	return a


func _ship(f: Dictionary) -> Dictionary: return f.ships[0]


func time_up(a: Dictionary) -> bool: return clock >= float(a.until)


## Called back, to this port or the one that was agreed on.
func recall(s: Dictionary, meet := "") -> void:
	if not s.has("away"): return
	s.away.until = 0.0
	if meet != "" and meet != s.away.port:
		s.away.port = meet
		s.away.done = false
		var f := fleet_of(s)
		if not f.is_empty():
			f.linger = 0.0
			f.wait = minf(float(f.wait), 5.0)
	Fleet.changed.emit()


## (Merchants._depart.) A trader's next voyage: [from, to, path, offshore]. The better he knows his business the more he compares. [] while there is nothing for it but to wait.
func route(f: Dictionary) -> Array:
	var s := _ship(f)
	if not s.has("away"): return []
	var a: Dictionary = s.away
	if a.done: return []
	# mended where he lies, out of what he has made
	var gone_ := float(s.max_hp) - float(s.hp)
	if gone_ > 1.0:
		var c := Economy.repair_cost(s.type, gone_)
		if float(f.wallet) >= c:
			f.wallet = float(f.wallet) - c
			s.hp = s.max_hp
	if time_up(a):
		if f.to != a.port:
			var home := Merchants.route_path(f.to, a.port, false)
			if home.size() >= 2: return [f.to, a.port, home, false]
			told.emit("%s cannot reach %s, and waits for you in %s." % [s.captain.name, World.port_by_id(a.port).name, World.port_by_id(f.to).name])
			a.port = f.to
		_there(s)
		return []
	var rl := Merchants._fleet_range(f)
	var best: Array = []
	var top := -INF
	var kinds: Array = Merchants.KINDS.keys().filter(func(k: String) -> bool: return not Merchants.KINDS[k].get("long_haul", false))
	kinds.shuffle()
	kinds.push_front("coastal")
	var looked := 0
	for k: String in kinds:
		if looked >= 1 + int(s.captain.trade) * 2: break
		for i in 2:
			var r: Array = Merchants._pick_route(k, f.to, rl[0], rl[1])
			if r.is_empty(): break
			looked += 1
			var gain := 0.0
			for g: String in Economy.order:
				if Economy.is_supply(g) or Economy.stock(f.to, g) < 5.0: continue
				gain = maxf(gain, float(Economy.sell_price(r[1], g)) / maxf(1.0, float(Economy.buy_price(f.to, g))) - 1.0)
			var score := gain / (900.0 + Merchants._path_len(r[2]))
			if score > top:
				top = score
				best = r
	return best


## Whether he may go where the wind takes him, if he finds nothing better.
func at_large(f: Dictionary) -> bool:
	return _ship(f).has("away") and not _ship(f).away.done and not time_up(_ship(f).away)


## (Merchants._patrol.) A hunter's way back when his time is up, his hold is full or his ship has had enough; nothing while he goes on cruising.
func next_way(f: Dictionary) -> PackedVector2Array:
	var s := _ship(f)
	if not s.has("away"): return PackedVector2Array()
	var a: Dictionary = s.away
	var pos: Vector2 = s.pos
	if a.done: return PackedVector2Array([pos, pos + Vector2(0.5, 0.0)])
	var held := Lairs.units(f.get("booty", {}))
	if not f.get("homeward", false) and not time_up(a) and float(s.hp) > float(s.max_hp) * 0.45 and Lairs.room(f) >= 2.0 and (held <= 0.0 or Lairs.room(f) > held * 0.3): return PackedVector2Array()
	f.homeward = true
	var goal := Merchants.roads(World.port_by_id(a.port))
	if pos.distance_to(goal) < 220.0:
		_there(s)
		f.linger = 1e9
		return PackedVector2Array([pos, pos + Vector2(0.5, 0.0)])
	return Merchants._leg(pos, goal, 0.0)


## Is this corsair one he will go for? Not with his ship half shot away, nor against odds he thinks bad.
func fancies(f: Dictionary, o: Dictionary) -> bool:
	var s := _ship(f)
	if not s.has("away") or f.get("homeward", false) or float(s.hp) < float(s.max_hp) * 0.55: return false
	return Merchants.pirate_odds(f, Merchants._units_of_fleet(o)) * float(FOUGHT[int(s.captain.gun) - 1]) > 0.95


func _there(s: Dictionary) -> void:
	s.away.done = true
	if not _meet(s): told.emit("%s is back from %s, and waits for you in %s." % [s.captain.name, "trading" if s.away.task == "trade" else "the hunt", World.port_by_id(s.away.port).name])
	Fleet.changed.emit()


## If we are in the port where she waits: she is of the fleet again, and he gives his account.
func _meet(s: Dictionary) -> bool:
	var pl := Merchants.player
	if not s.has("away") or not s.away.done or Game.port_id != s.away.port or (pl != null and is_instance_valid(pl) and not pl.docked): return false
	var a: Dictionary = s.away
	var f := fleet_of(s)
	s.erase("away")
	Merchants.fleets.erase(f)
	var c: Dictionary = s.captain
	var line := ""
	if a.task == "trade":
		var made := int(float(f.get("wallet", 0.0))) - int(a.stake)
		var cut := int(maxf(0.0, made * CUT))
		Game.gold += int(float(f.get("wallet", 0.0))) - cut
		for g: String in f.get("cargo", {}): s.cargo[g] = float(s.cargo.get(g, 0.0)) + floorf(float(f.cargo[g]))
		Skills.profit(made - cut, float(Skills.D.xp.venture))
		line = "%s has traded %d ducats into %d.%s" % [s.captain.name, int(a.stake), int(a.stake) + made, " Of that, %d is %s share." % [cut, his(c)] if cut > 0 else "" if made >= 0 else " %s is sorry about it." % (She(c))]
	else:
		var b: Dictionary = f.get("booty", {})
		for g: String in b: s.cargo[g] = float(s.cargo.get(g, 0.0)) + float(b[g])
		var n := int(a.sunk)
		line = "%s is back from off %s: %s.%s" % [s.captain.name, a.haunt[0], "no corsair sunk" if n == 0 else "one corsair sunk" if n == 1 else "%d corsairs sunk" % n, " In the hold: %s." % Loot.text(b) if not b.is_empty() else ""]
	Economy.player_money_changed.emit()
	told.emit(line)
	s.state = "sail"
	s.laden = 1.0
	Fleet._sync(true)
	Fleet.changed.emit()
	changed.emit()
	return true


func _on_sunk(f: Dictionary, s: Dictionary, _cause: String) -> void:
	if f.get("role", "") == "pirate" and Skills.by_us(s):
		var by: Dictionary = Merchants.fleet_by_id(int(f.target)) if f.get("target") is int else {}
		if not by.has("venture"):
			for o: Dictionary in Merchants.fleets: if o.has("venture") and o.get("target") is int and int(o.target) == int(f.id): by = o
		if by.has("venture") and _ship(by).has("away"): _ship(by).away.sunk = int(_ship(by).away.sunk) + 1
	if not s.has("captain"): return
	var c: Dictionary = s.captain
	if known.has(c.id):
		gone[c.id] = Game.day + BACK_AFTER
		told.emit("%s was picked up by fishermen%s." % [c.name, ", but the ship is lost" if not s.has("away") else ". The ship, and all that was in her, is lost"])
	else:
		gone[c.id] = 1 << 30
		told.emit("%s went down with the ship." % c.name)


## In a line: what he is about.
func doing(s: Dictionary) -> String:
	if not s.has("away"): return "sails with you"
	var a: Dictionary = s.away
	var meet: String = World.port_by_id(a.port).name
	if a.done: return "waits for you in %s" % meet
	if time_up(a): return "on the way to %s" % meet
	var d := ceili((float(a.until) - clock) / DAY)
	var f := fleet_of(s)
	if a.task == "trade":
		var where := "" if f.is_empty() else ("in %s" if f.state == "port" else "bound for %s") % World.port_by_id(f.to).name
		return "trading, %s; %d days more, then %s" % [where, d, meet]
	return "hunting corsairs off %s; %d days more, then %s" % [a.haunt[0], d, meet]


func _process(delta: float) -> void:
	if not Merchants.ready_done: return
	clock += delta
	_t += delta
	if _t < 1.0: return
	_t = 0.0
	for s: Dictionary in Fleet.ships.duplicate():
		if s.state == "sinking": continue
		s.handled = handling(s)
		if not s.has("away"): continue
		if fleet_of(s).is_empty():                    # (after a load)
			var d: Dictionary = s.away.get("at", {"wallet": float(s.away.stake), "cargo": {}, "to": s.away.port, "from": s.away.from, "state": "port"})
			s.away.erase("at")
			_launch(s, d)
			if s.away.done: fleet_of(s).linger = 1e9
		_meet(s)
