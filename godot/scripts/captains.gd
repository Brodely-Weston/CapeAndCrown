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
const TERMS := [10, 20, 40, 0]       # days (Stage 2.68: 0: till he is called back)
const EVER := 1.0e12
const LIMITS := [0.25, 0.4, 0.6, 0.0]   # what share of her hull or of her hands may be lost before he makes for the nearest port (0: he uses his own judgement)
const LEAST_SENT := 200              # ducats: what he has made is sent home by letter of exchange when it comes to so much ..
const SENT_EVERY := 10.0             # .. and so many days have gone by
const TROPHY_SHARE := 0.6            # what a corsair's flag fetches anywhere but in a capital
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
## limit (Stage 2.68): one of LIMITS; lose: how many ducats a trader may lose before he gives it up (0: all of them).
func send(s: Dictionary, task: String, days: int, meet: String, stake := 0, haunt := [], limit := 0.0, lose := 0) -> bool:
	if why_not(s, task) != "": return false
	var cost := stake if task == "trade" else outfit(s, days if days > 0 else FED)
	if Game.gold < cost: return false
	Game.gold -= cost
	s.away = {"task": task, "until": clock + days * DAY if days > 0 else EVER, "limit": limit, "lose": lose, "hands": CrewTypes.count(s.mix), "call": "", "purse": 0.0, "sent": 0, "sent_at": clock, "fed": clock + days * DAY if days > 0 else clock + FED * DAY, "base": float(stake), "port": meet, "from": Game.port_id, "stake": stake, "sunk": 0, "fid": -1, "done": false, "haunt": [haunt[0], haunt[1].x, haunt[1].y] if not haunt.is_empty() else []}
	Fleet._sync(true)
	var goods := {}
	if task == "trade":
		for g: String in (s.cargo as Dictionary).keys():
			if Economy.is_supply(g) or g == "trophy": continue
			goods[g] = float(s.cargo[g])
			s.away.base += float(goods[g]) * float(Skills.basis.get(g, Economy.goods[g].base))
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


# ------------------------------------------------------------------ Stage 2.68: how much he may lose, and what he does about it
const FED := 10                      # days' bread a hunter with no term set lays in at a time

## The share of her hull or of her hands that is gone, whichever is the worse.
func losses(s: Dictionary) -> float:
	return maxf(1.0 - float(s.hp) / maxf(1.0, float(s.max_hp)), 1.0 - CrewTypes.count(s.mix) / maxf(1.0, float(s.away.get("hands", 1))))


func ever(s: Dictionary) -> bool: return s.has("away") and float(s.away.until) >= EVER


## What a trader has lost so far, with his goods at what he gave for them (less than nothing: he has gained).
func out_of_pocket(s: Dictionary, f: Dictionary) -> float:
	var worth := float(f.get("wallet", 0.0))
	for g: String in f.get("cargo", {}): worth += float(f.cargo[g]) * float((f.get("basis", {}) as Dictionary).get(g, Economy.goods[g].base))
	return float(s.away.get("base", s.away.stake)) - worth


## The port with a road she can lie in that is nearest to where she is, on the same water ({}: none).
func nearest_port(s: Dictionary) -> Dictionary:
	var pos: Vector2 = s.pos
	var near_: Array = World.ports.filter(func(p: Dictionary) -> bool: return p.has("dock") and p.has("town") and p.get("kind", "") != "village" and Merchants.roads(p).distance_to(pos) < 90000.0 and not Renown.refuses(String(p.get("nation", ""))))
	near_.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Merchants.roads(a).distance_squared_to(pos) < Merchants.roads(b).distance_squared_to(pos))
	for p: Dictionary in near_.slice(0, 5):
		if pos.distance_to(Merchants.roads(p)) < 300.0 or Merchants._leg(pos, Merchants.roads(p), 0.0).size() >= 2: return p
	return {}


## Enough: to the nearest port with her, from wherever she is.
func break_off(s: Dictionary, why := "") -> void:
	var f := fleet_of(s)
	var a: Dictionary = s.away
	if f.is_empty() or a.done or String(a.get("call", "")) != "": return
	if a.task == "trade" and f.state == "port": return                    # (she is in port as it is, and is seen to there: route())
	var p := nearest_port(s)
	if p.is_empty(): return
	a.call = p.id
	if a.task == "trade":
		var way := Merchants._leg(s.pos, Merchants.roads(p), 0.0)
		if way.size() < 2: way = PackedVector2Array([s.pos, Merchants.roads(p)])
		f.to = p.id
		f.final = ""
		f.stops = []
		f.path = way
	else:
		f.homeward = true
		Merchants._end_fight(f, "had enough")
		var way := next_way(f)
		if way.size() >= 2: f.path = way
	f.seg = 1
	f.trail = [s.pos]
	f.stuck = 0.0
	if why != "": told.emit("%s %s, and makes for %s." % [s.captain.name, why, p.name])
	Fleet.changed.emit()


## In port, however he got there: what can be sold of what he has taken, her hull mended and her people made up again, as far as the money goes. True when she is fit to go on.
func _put_right(s: Dictionary, f: Dictionary, port: String) -> bool:
	var a: Dictionary = s.away
	var p := World.port_by_id(port)
	var hunts: bool = a.task == "hunt"
	if hunts:
		var b: Dictionary = f.get("booty", {})
		var flags := int(float(b.get("trophy", 0.0)))
		if flags > 0:
			var full: bool = Renown.takes_trophies(p)
			a.purse = float(a.get("purse", 0.0)) + flags * float(Renown.D.trophy.ducats) * (1.0 if full else TROPHY_SHARE)
			Renown.add_fame(float(Renown.D.trophy.fame) * flags * (1.0 if full else 0.5))
			a["flags"] = int(a.get("flags", 0)) + flags
			b.erase("trophy")
		for g: String in b.keys():
			if Economy.is_supply(g): b.erase(g)
			elif Economy.trades(port, g):
				a.purse = float(a.get("purse", 0.0)) + Economy.give(port, g, int(float(b[g]))) * bargain(f)
				b.erase(g)
	var money: float = float(a.get("purse", 0.0)) if hunts else float(f.get("wallet", 0.0))
	# (a trader keeps what he has to trade with: only what he has made, and half of what he may lose, goes to the yard; the rest his own people see to, if it takes a little longer)
	var kept := 0.0 if hunts or a.done else clampf(float(a.get("base", a.stake)) - (float(a.lose) * 0.5 if int(a.get("lose", 0)) > 0 else float(a.get("base", a.stake)) * 0.3), 0.0, money)
	money -= kept
	var was := money
	var lack := float(s.max_hp) - float(s.hp)
	if lack > 1.0:
		var c := Economy.repair_cost(s.type, lack)
		if money >= c:
			money -= c
			s.hp = s.max_hp
		else:                                                         # (what he can pay for; and her own carpenters do what they can)
			var some := Economy.repair_worth(s.type, int(money), lack)
			if some > 0.0:
				money -= Economy.repair_cost(s.type, some)
				s.hp = float(s.hp) + some
			s.hp = minf(float(s.max_hp), float(s.hp) + float(s.max_hp) * 0.05)
	var short := int(a.get("hands", 0)) - CrewTypes.count(s.mix)
	if short > 0:
		var fee := maxf(1.0, float(CrewTypes.info("novice").get("price", 60)))
		var n := mini(short, maxi(int(money / fee), 1))               # (one will always come for his bread)
		money = maxf(0.0, money - n * fee)
		s.mix["novice"] = int(s.mix.get("novice", 0)) + n
		s.erase("_eff")
	if hunts: a.purse = money
	else: f.wallet = money + kept
	if absf(was - money) > 0.5 or lack > 1.0: Fleet.changed.emit()
	return losses(s) < maxf(0.12, float(a.get("limit", 0.0)) * 0.6)


## What he has made beyond what he was given goes home by letter of exchange, when it is worth the postage.
func _remit(s: Dictionary, f: Dictionary) -> void:
	var a: Dictionary = s.away
	if not ever(s) or clock - float(a.get("sent_at", 0.0)) < SENT_EVERY * DAY: return
	var made := float(a.get("purse", 0.0)) - outfit(s, FED) if a.task == "hunt" else float(f.get("wallet", 0.0)) - float(a.base)
	if made < LEAST_SENT: return
	var ours := int(made * (1.0 - CUT))
	if a.task == "hunt": a.purse = float(a.purse) - made
	else: f.wallet = float(f.wallet) - made
	a.sent = int(a.get("sent", 0)) + ours
	a.sent_at = clock
	Game.gold += ours
	Skills.profit(ours, float(Skills.D.xp.venture))
	Economy.player_money_changed.emit()
	told.emit("A letter of exchange from %s: %d ducats, %s." % [s.captain.name, ours, "for what was taken off the corsairs" if a.task == "hunt" else "made in trade"])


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
	var fit := _put_right(s, f, f.to)
	if fit: a.call = ""
	# (Stage 2.68) and has he lost more than he was allowed to?
	var lost := out_of_pocket(s, f)
	if int(a.get("lose", 0)) > 0 and lost >= float(a.lose) and not time_up(a):
		a.until = 0.0
		told.emit("%s has lost %d ducats, and gives up trading as you wished. You will find %s in %s." % [s.captain.name, int(lost), her(s.captain), World.port_by_id(a.port).name])
	if not fit and not time_up(a): return []                          # (he lies there till she is)
	_remit(s, f)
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
	return _ship(f).has("away") and not _ship(f).away.done and not time_up(_ship(f).away) and String(_ship(f).away.get("call", "")) == ""


## (Merchants._patrol.) A hunter's way back when his time is up, his hold is full or his ship has had enough; nothing while he goes on cruising.
func next_way(f: Dictionary) -> PackedVector2Array:
	var s := _ship(f)
	if not s.has("away"): return PackedVector2Array()
	var a: Dictionary = s.away
	var pos: Vector2 = s.pos
	if a.done: return PackedVector2Array([pos, pos + Vector2(0.5, 0.0)])
	var held := Lairs.units(f.get("booty", {}))
	# (Stage 2.68: with time in hand he only puts in at the nearest port, to be mended and to sell what he has taken, and goes back to it. His hold had stayed full, and he at home)
	if not time_up(a):
		var hungry: bool = clock >= float(a.get("fed", INF))
		if String(a.get("call", "")) == "" and (hungry or float(s.hp) <= float(s.max_hp) * 0.45 or Lairs.room(f) < 2.0 or held > 0.0 and Lairs.room(f) <= held * 0.3): a.call = String(nearest_port(s).get("id", ""))
		if String(a.get("call", "")) != "":
			f.homeward = true
			var q := Merchants.roads(World.port_by_id(a.call))
			if pos.distance_to(q) >= 220.0:
				var to_ := Merchants._leg(pos, q, 0.0)
				return to_ if to_.size() >= 2 else PackedVector2Array([pos, q])
			f.linger = 45.0
			if not _put_right(s, f, a.call): return PackedVector2Array([pos, pos + Vector2(0.5, 0.0)])
			if hungry:
				var bill := outfit(s, FED)
				if float(a.get("purse", 0.0)) >= bill: a.purse = float(a.purse) - bill
				elif Game.gold >= bill:
					Game.gold -= bill
					Economy.player_money_changed.emit()
				else:
					a.until = 0.0
					told.emit("%s has no money for bread, and comes home." % s.captain.name)
				a.fed = clock + FED * DAY
			_remit(s, f)
			a.call = ""
			f.homeward = false
			return PackedVector2Array([pos, pos + Vector2(0.5, 0.0)])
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
		if int(a.get("sent", 0)) > 0: a.stake = mini(int(a.stake), int(float(f.get("wallet", 0.0))))          # (what was made has been sent home already, but for the last of it)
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
		var purse := float(a.get("purse", 0.0))
		var his_ := int(purse * CUT)
		Game.gold += int(purse) - his_
		line = "%s is back from off %s: %s.%s" % [s.captain.name, a.haunt[0], "no corsair sunk" if n == 0 else "one corsair sunk" if n == 1 else "%d corsairs sunk" % n, " In the hold: %s." % Loot.text(b) if not b.is_empty() else ""]
		if int(purse) - his_ > 0: line += " What %s sold on the way comes to %d ducats, less %s share." % [she(c), int(purse) - his_, his(c)]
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
	var call_ := String(a.get("call", ""))
	if call_ != "": return "%s, and makes for %s to be put right" % ["has had losses" if losses(s) > 0.2 else "has a full hold" if a.task == "hunt" else "has had enough", World.port_by_id(call_).name]
	if ever(s):
		var g := fleet_of(s)
		var sent := " (%d ducats sent home)" % int(a.sent) if int(a.get("sent", 0)) > 0 else ""
		if a.task == "hunt": return "hunting corsairs off %s till called back%s" % [a.haunt[0], sent]
		return "trading till called back%s%s" % ["" if g.is_empty() else (", in %s" if g.state == "port" else ", bound for %s") % World.port_by_id(g.to).name, sent]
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
		var a: Dictionary = s.away
		if not a.done and float(a.get("limit", 0.0)) > 0.0 and String(a.get("call", "")) == "" and losses(s) >= float(a.limit) and fleet_of(s).get("mode", "") != "fight":
			break_off(s, "has lost %d%% of %s" % [roundi(losses(s) * 100.0), "the hull" if 1.0 - float(s.hp) / maxf(1.0, float(s.max_hp)) >= losses(s) - 0.001 else "the hands"])
		_meet(s)
