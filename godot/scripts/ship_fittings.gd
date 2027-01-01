class_name ShipFittings
## Stage 1.73: a ship's components. Every ship type has a number of slots of each kind ("slots" in data/ships.json: armor,
## sail, cannon -- from her weight, class and guns); a component (data/components.json) fits a slot of its own kind. What a
## ship has fitted is a dictionary {kind: [component id, or "" for an empty slot, ...]}: Game.fittings for the flagship,
## `fittings` in the ship's own dictionary for the rest of the fleet. Components owned but not fitted lie in the fleet's
## stores (Game.components). They are fitted and taken out only in port. A lost ship takes hers with her.
##
## Guns (Stage 1.93) are the first real ones: scripts/guns.gd. The others so far (Stage 1.74: figureheads and special equipment) have models and pictures since Stage 2.63 (ShipGear), and the salvage tackle does what it says (Wrecks); for the rest they are PLACEHOLDERS: they carry the numbers they
## are meant to have ("effects"), which are shown, but nothing in the game reads them yet. A new game puts one of each in
## the stores (stock_placeholders), as there is nowhere to buy them.
## Ships are named as in the Fleet autoload: -1 is the flagship, 0.. the ships of Fleet.ships.

const FILE := "res://data/components.json"

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


static func kinds() -> Array:
	return data().kinds.keys()


static func kind_info(kind: String) -> Dictionary:
	return data().kinds[kind]


static func component(id: String) -> Dictionary:
	if data().components.has(id): return data().components[id]
	return ShipOutfit.component(id) if id.begins_with("fit:") else Guns.component(id)      # (Stage 1.93: sets of guns make themselves)


## How many slots of a kind a ship type has.
static func slots(type: String, kind: String) -> int:
	return int(World.ships.get(type, {}).get("slots", {}).get(kind, 0))


## "armor 1, sails 1, cannons 1", for menus.
static func slots_text(type: String) -> String:
	var out: Array = []
	for k in kinds():
		if slots(type, k) > 0: out.append("%s %d" % [String(kind_info(k).name).to_lower(), slots(type, k)])
	return ", ".join(out) if not out.is_empty() else "none"


## One effect in words: "+3% hull durability", or just "can raise wrecks" for something a component makes possible.
static func effect_text(stat: String, amount: float) -> String:
	var name: String = data().stats[stat].name
	return name if data().stats[stat].get("ability", false) else ("%+d%% %s" % [roundi(amount * 100.0), name] if absf(amount * 100.0 - roundf(amount * 100.0)) < 0.05 else "%+.1f%% %s" % [amount * 100.0, name])


## What a component does, in words.
static func effects_text(effects: Dictionary) -> String:
	var out: Array = []
	for s in effects: out.append(effect_text(s, float(effects[s])))
	return ", ".join(out)


## Everything ship i's components add up to: {stat: share of the ship's own, e.g. 0.03}. For the mechanics to read when
## they are built; now only shown.
static func total(i: int) -> Dictionary:
	var out := {}
	var f := of(i)
	for k in f:
		for id in f[k]:
			var e: Dictionary = component(id).get("effects", {})
			for s in e: out[s] = float(out.get(s, 0.0)) + float(e[s])
	return out


## Stage 2.44: what is in play of it so far: armour and sails (ShipOutfit). {max_hull: 0.07, sail_speed: -0.01}
static func real(f: Dictionary) -> Dictionary:
	var out := {"max_hull": 0.0, "sail_speed": 0.0}
	for k: String in ["armor", "sail"]:
		for id: String in f.get(k, []):
			var c := component(id)
			if not c.get("real", false): continue
			for s: String in c.effects: out[s] = float(out.get(s, 0.0)) + float(c.effects[s])
	return out


## The whole hull of a ship of this type, so built and so fitted.
static func hull(type: String, build: Dictionary, f: Dictionary) -> float:
	return float(roundi(float(Shipwright.stats(type, build).hull_hp) * (1.0 + float(real(f).max_hull))))


## Something has been put into ship i or taken out of her: her figures are brought into line; as much of her hull is whole as was before.
static func _refit(i: int, was: float) -> void:
	if i >= 0:
		Shipwright.fit_out(Fleet.ships[i])
		return
	var pl: Node3D = Merchants.player
	if pl != null and is_instance_valid(pl): pl.refit()
	elif Game.ship_hp > 0.0: Game.ship_hp *= hull(Game.ship_type, Game.ship_build, Game.fittings) / maxf(1.0, was)


static func _hull_now(i: int) -> float:
	return hull(Game.ship_type, Game.ship_build, of(-1)) if i < 0 else 0.0


## TEMPORARY: one of every placeholder into the stores, to try the screen with (Game.new_game).
static func stock_placeholders() -> void:
	for id in data().components:
		if component(id).get("placeholder", false): store(id)


## A ship type's fittings put in order: a list of the right length for every kind. Anything that has no place there (a
## save from before a ship's slots were changed) goes to the stores; ids that no longer exist are dropped.
static func shape(type: String, f: Dictionary) -> Dictionary:
	var out := {}
	for k in kinds():
		var a: Array = []
		a.resize(slots(type, k))
		a.fill("")
		out[k] = a
	for k in f:
		var old: Array = f[k]
		for i in old.size():
			var id := String(old[i])
			var c := component(id)
			if c.is_empty(): continue
			if c.kind == k and i < (out[k] as Array).size(): out[k][i] = id
			else: store(id)
	return out


static func type_of(i: int) -> String:
	return Game.ship_type if i < 0 else String(Fleet.ships[i].type)


## What ship i has fitted.
static func of(i: int) -> Dictionary:
	if i >= 0:
		return Fleet.ships[i].fittings
	Game.fittings = shape(Game.ship_type, Game.fittings)
	return Game.fittings


## Into the stores (n < 0: out of them).
static func store(id: String, n := 1) -> void:
	var have := int(Game.components.get(id, 0)) + n
	if have > 0: Game.components[id] = have
	else: Game.components.erase(id)


## Why ship i's components can't be changed now ("" if they can).
static func why_not(i: int) -> String:
	var pl: Node3D = Merchants.player
	if pl != null and is_instance_valid(pl) and not pl.docked:
		return "Components can be fitted and taken out only in port."
	if i >= 0 and not Fleet.is_near(Fleet.ships[i]):
		return "She isn't in this port."
	return ""


## How many guns too many ship i would have with this set in that slot (Stage 1.93: her slots are one limit, the guns in them all together another).
static func guns_over(i: int, slot: int, id: String) -> int:
	var n := Guns.count(of(i)) + int(component(id).get("guns", 0))
	var a: Array = of(i).get("cannon", [])
	if slot >= 0 and slot < a.size() and a[slot] != "": n -= int(component(a[slot]).get("guns", 0))
	return n - Guns.room(type_of(i))


## Stage 2.81: why this set of guns can't go into that slot of ship i ("" if it can): too many, of a later day than she, one of them too heavy for her, or all of them together.
static func cant_mount(i: int, slot: int, id: String) -> String:
	var type := type_of(i)
	var kind: String = Guns.parts(id)[0]
	if kind == "": return ""
	var no := Guns.unfit(type, kind)
	if no != "": return no
	var many := guns_over(i, slot, id)
	if many > 0: return "%d too many: she may carry %d guns in all." % [many, Guns.room(type)]
	var over := tons_over(i, slot, id)
	return "" if over < 0.005 else "%s too heavy: she can bear %.1f t of guns in all." % [Guns.heavy(over * 1000.0), Guns.burden(type)]


## How many tonnes of guns too much ship i would have with this set in that slot (below nothing: so much to spare).
static func tons_over(i: int, slot: int, id: String) -> float:
	var t := Guns.weight(of(i)) + Guns.weight({"cannon": [id]})
	var a: Array = of(i).get("cannon", [])
	if slot >= 0 and slot < a.size(): t -= Guns.weight({"cannon": [a[slot]]})
	return t - Guns.burden(type_of(i))


## Put a component from the stores into a slot; what was there goes back to the stores. False if it can't be done.
static func fit(i: int, kind: String, slot: int, id: String) -> bool:
	if why_not(i) != "" or component(id).get("kind", "") != kind or int(Game.components.get(id, 0)) < 1:
		return false
	if kind == "cannon" and cant_mount(i, slot, id) != "": return false
	var was := _hull_now(i)          # (before of(): it makes a new list of them)
	var a: Array = of(i).get(kind, [])
	if slot < 0 or slot >= a.size():
		return false
	store(id, -1)
	if a[slot] != "": store(a[slot])
	a[slot] = id
	_refit(i, was)
	Fleet.changed.emit()
	return true


## Take a component out of a slot, back to the stores.
static func unfit(i: int, kind: String, slot: int) -> bool:
	if why_not(i) != "":
		return false
	var was := _hull_now(i)
	var a: Array = of(i).get(kind, [])
	if slot < 0 or slot >= a.size() or a[slot] == "":
		return false
	store(a[slot])
	a[slot] = ""
	_refit(i, was)
	Fleet.changed.emit()
	return true


## Everything out of ship i, into the stores (she is being given up at a yard).
static func strip(i: int) -> void:
	var was := _hull_now(i)          # (before of(): it makes a new list of them)
	var f := of(i)
	for k in f:
		for n in (f[k] as Array).size():
			if f[k][n] != "": store(f[k][n])
			f[k][n] = ""
	_refit(i, was)
	Fleet.changed.emit()
