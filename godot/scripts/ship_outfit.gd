class_name ShipOutfit
## Stage 2.44: armour and sails for a ship's slots, sold in the yards (data/ship_outfit.json). A piece is a component like a set of guns (ShipFittings), its id "fit:<what>:<state>": worn,
## used, sound or fine, as it came to the yard: that is how good it is, and it stays so. What lies in a yard changes every so many days: mostly cheap stuff, now and then something new, and
## very seldom something fine, which is dear even for what it is.

const FILE := "res://data/ship_outfit.json"

static var _data := {}
static var _made := {}


static func data() -> Dictionary:
	if _data.is_empty(): _data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


static func state_of(id: String) -> String: return id.get_slice(":", 2)


## As a ship component ({}: there is no such thing).
static func component(id: String) -> Dictionary:
	if _made.has(id): return _made[id]
	if not id.begins_with("fit:") or id.get_slice_count(":") != 3: return {}
	var g: Dictionary = data().goods.get(id.get_slice(":", 1), {})
	var s: Dictionary = data().states.get(state_of(id), {})
	if g.is_empty() or s.is_empty(): return {}
	var e := {}
	for k: String in g.effects: e[k] = snappedf(float(g.effects[k]) * (float(s.effect) if float(g.effects[k]) > 0.0 else 1.0), 0.0005)          # (what weighs her down weighs no less for being old)
	var adj: String = s.name[g.kind]
	var name: String = g.name if adj == "" else "%s %s" % [adj, String(g.name).left(1).to_lower() + String(g.name).substr(1)]
	_made[id] = {"kind": g.kind, "name": name, "effects": e, "blurb": "%s %s" % [g.blurb, s.says[g.kind]], "real": true}
	return _made[id]


## What it is worth, and what a yard asks for it.
static func value(id: String) -> int:
	var c := component(id)
	return 0 if c.is_empty() else roundi(float(data().goods[id.get_slice(":", 1)].price) * float(data().states[state_of(id)].price) / 5.0) * 5


static func price(id: String) -> int:
	return roundi(value(id) * float(data().states[state_of(id)].markup) / 5.0) * 5 if value(id) > 0 else 0


static func worth(id: String) -> int: return int(value(id) * float(data().sells_for))


## Is there a yard in this port?
static func yard(port: Dictionary) -> bool: return not (port.get("ships", []) as Array).is_empty()


static func round_() -> int: return Game.day / int(data().days)


## What a yard has out in a given round of days: component ids.
static func stock_at(port: Dictionary, round_no: int) -> Array:
	if not yard(port): return []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s %d armour and sails" % [port.id, round_no])
	var region := Regions.of_port(port)
	var kinds: Array = data().goods.keys().filter(func(k: String) -> bool: return (data().goods[k].regions as Array).is_empty() or region in data().goods[k].regions)
	var out: Array = []
	for i in int(data().stock.get(String(port.get("kind", "port")), 4)):
		var r := rng.randf()
		var st := "worn"
		for s: String in data().states:
			r -= float(data().states[s].chance)
			if r < 0.0:
				st = s
				break
		out.append("fit:%s:%s" % [kinds[rng.randi() % kinds.size()], st])
	return out


## What is left of it now ("" where he has bought it).
static func stock(port: Dictionary) -> Array:
	var out := stock_at(port, round_())
	var had: Array = Game.yard_sold.get(String(port.id), [-1, []])
	if int(had[0]) == round_():
		for i in had[1]: if int(i) < out.size(): out[int(i)] = ""
	return out


## Bought: into the fleet's stores, and straight into an empty slot of the ship he has, if there is one.
static func buy(port: Dictionary, i: int) -> bool:
	var s := stock(port)
	if i < 0 or i >= s.size() or s[i] == "" or Game.gold < price(s[i]): return false
	var had: Array = Game.yard_sold.get(String(port.id), [-1, []])
	Game.yard_sold[String(port.id)] = [round_(), (had[1] if int(had[0]) == round_() else []) + [i]]
	Game.gold -= price(s[i])
	ShipFittings.store(s[i])
	var kind: String = component(s[i]).kind
	var at: int = (ShipFittings.of(-1).get(kind, []) as Array).find("")
	if at >= 0: ShipFittings.fit(-1, kind, at, s[i])
	Economy.player_money_changed.emit()
	return true


static func sell(port: Dictionary, id: String) -> bool:
	if not yard(port) or component(id).is_empty() or int(Game.components.get(id, 0)) < 1: return false
	ShipFittings.store(id, -1)
	Game.gold += worth(id)
	Economy.player_money_changed.emit()
	return true
