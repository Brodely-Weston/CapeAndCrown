class_name Officers
## Stage 2.38: the officers under the captain (data/ship_officers.json): one man to each berth, hired in port, paid with the crew. They are not among the hands who are counted, and their skill
## (1 .. 5) is a thing of its own beside what the common sailors are worth (CrewTypes): it helps or hinders the ship as a whole. One who can steer may be given the helm (scripts/helmsman.gd).
## Who is aboard is Game.officers: role -> {id, role, name, region, skill, wage, seed}.

const HULL_MEND := 0.75            # the most of her hull a carpenter can make good at sea,
const RIG_MEND := 0.90             # and the boatswain of her rigging
const STAY := 6                    # days a man looking for a berth is to be found in the same port

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty(): _data = JSON.parse_string(FileAccess.get_file_as_string("res://data/ship_officers.json"))
	return _data


static func order() -> Array:
	return data().order


static func info(role: String) -> Dictionary:
	return data().roles[role]


static func skill_name(k: int) -> String:
	return data().skills[clampi(k, 1, 5) - 1]


## What his berth is called; by a Portuguese or a Castilian, in his own tongue too.
static func title(role: String, region := "") -> String:
	var i := info(role)
	return "%s (%s)" % [i.name, i.here] if region == "iberia" else String(i.name)


## Is there a berth of this kind in a ship of this type?
static func has_berth(role: String, type: String) -> bool:
	var st: Dictionary = World.ships.get(type, {})
	var i := info(role)
	return int(st.get("crew_max", 0)) >= int(i.least) and (not i.get("guns", false) or int(st.get("cannons", 0)) > 0 or ShipFittings.slots(type, "cannon") > 0)


static func aboard(role: String) -> Dictionary:
	return Game.officers.get(role, {})


## The sum of what they do in one respect (0 with nobody aboard). A man without his berth in this ship (she is too small for him, has no guns) does nothing.
static func effect(key: String) -> float:
	var sum := 0.0
	for role: String in Game.officers:
		var e: Dictionary = info(role).effects
		if e.has(key) and has_berth(role, Game.ship_type): sum += float(e[key][clampi(int(Game.officers[role].skill), 1, 5) - 1])
	return sum


## ... as a factor.
static func factor(key: String) -> float:
	return 1.0 + effect(key)


static func wages() -> int:
	var w := 0
	for role: String in Game.officers: w += int(Game.officers[role].wage)
	return w


## In a line: what a man of this skill does in that berth.
static func does(role: String, skill: int) -> String:
	var out: Array = []
	var e: Dictionary = info(role).effects
	for k: String in e:
		var v := float(e[k][clampi(skill, 1, 5) - 1])
		if v == 0.0: continue
		match k:
			"sail": out.append("sail handling %+d%%" % roundi(v * 100.0))
			"turn": out.append("turning %+d%%" % roundi(v * 100.0))
			"speed": out.append("speed %+d%%" % roundi(v * 100.0))
			"reload": out.append("reload time %+d%%" % roundi(v * 100.0))
			"rations": out.append("food and water used %+d%%" % roundi(v * 100.0))
			"sight": out.append("sights sails at %s km" % snappedf(v / 1000.0, 0.1))
			"hull": out.append("mends the hull %s%% a day at sea" % snappedf(v * 100.0, 0.1))
			"rig": out.append("mends the rigging %d%% a day at sea" % roundi(v * 100.0))
			"spare": out.append("%d%% of the fallen saved" % roundi(v * 100.0) if v > 0.0 else "%d%% more of the fallen lost" % roundi(-v * 100.0))
	if info(role).helm: out.append(["steers badly", "steers", "steers well", "steers very well", "steers as well as anyone alive"][clampi(skill, 1, 5) - 1])
	return ",  ".join(out) if not out.is_empty() else "neither helps nor hinders"


## Those looking for a berth in this port: the same men for some days, then others. The great ports have the most and the best; there is always one there who can steer, and a lookout.
static func market(port: Dictionary, day: int) -> Array:
	var rng := RandomNumberGenerator.new()
	var span := day / STAY
	rng.seed = hash("%s officers %d" % [port.id, span])
	var kind: String = port.get("kind", "port")
	var n: int = {"capital": 6, "port": 3}.get(kind, 1)
	var odds: Array = {"capital": [2, 4, 5, 3, 1], "port": [4, 5, 3, 1, 0]}.get(kind, [5, 4, 1, 0, 0])
	var region := String(Regions.of_nation(String(port.get("nation", ""))))
	var roles: Array = order().duplicate()
	for i in range(roles.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var r: String = roles[i]
		roles[i] = roles[j]
		roles[j] = r
	if kind == "capital":
		for first: String in ["scout", ["mate", "pilot"][rng.randi() % 2]]:
			roles.erase(first)
			roles.push_front(first)
	var out: Array = []
	for i in n:
		var role: String = roles[i % roles.size()]
		var total := 0
		for o: int in odds: total += o
		var at := rng.randi_range(1, total)
		var skill := 1
		for o: int in odds:
			at -= o
			if at <= 0: break
			skill += 1
		var who := _name(region, rng)
		var id := "%s:%d:%d" % [port.id, span, i]
		var worth := float(info(role).worth)
		var m := {"id": id, "role": role, "name": who, "region": region, "skill": skill, "fee": int(round(float(data().fee[skill - 1]) * worth / 10.0)) * 10,
			"wage": int(round(float(data().wage[skill - 1]) * worth)), "seed": rng.randi() % 100000}
		if not Game.officers.values().any(func(q: Dictionary) -> bool: return q.id == id): out.append(m)
	return out


static func _name(region: String, rng: RandomNumberGenerator) -> String:
	var l: Array = data().names.get(region, data().names.iberia)
	return "%s %s" % [l[0][rng.randi() % l[0].size()], l[1][rng.randi() % l[1].size()]]


## Signed on; whoever had the berth goes ashore. False if the purse won't bear it.
static func hire(m: Dictionary) -> bool:
	if Game.gold < int(m.fee): return false
	Game.gold -= int(m.fee)
	Game.officers[m.role] = m.duplicate()
	Economy.player_money_changed.emit()
	Game.officers_changed.emit()
	return true


static func dismiss(role: String) -> void:
	Game.officers.erase(role)
	Game.officers_changed.emit()


## Who would have the helm if the captain left it: the one who steers best (the pilot before the mate before the quartermaster, where they are as good). "" if there is nobody.
static func helm_role() -> String:
	var best := ""
	var top := -1.0
	for role: String in ["pilot", "mate", "quartermaster"]:
		if not Game.officers.has(role) or not has_berth(role, Game.ship_type): continue
		var w := float(Game.officers[role].skill) + (0.5 if role == "pilot" else 0.0)
		if w > top:
			top = w
			best = role
	return best


## A day's part (`days`) at sea: what the carpenter and the boatswain make good.
static func mend(ship: Node3D, days: float) -> void:
	var h := effect("hull")
	if h > 0.0 and ship.hp < ship.max_hp * HULL_MEND: ship.hp = minf(ship.max_hp * HULL_MEND, ship.hp + ship.max_hp * h * days)
	var r := effect("rig")
	if r > 0.0 and ship.rig_state < RIG_MEND: ship.rig_state = minf(RIG_MEND, ship.rig_state + r * days)


## Of so many who fell, how many are lost for good (the surgeon's doing).
static func lost(fallen: int) -> int:
	return maxi(0, roundi(fallen * (1.0 - effect("spare"))))
