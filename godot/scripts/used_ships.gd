class_name UsedShips
## Stage 2.76: ships that somebody has had before, for sale in the yards: a few in every port that builds any, others every fortnight. Each is as she has come in: so much of her hull whole
## (it can be mended like any other), her armour and sails worm-eaten, patched, or now and then sound, and with what guns were left in her, or none. She costs less than a new one of her kind,
## the less the worse she is: a larger ship for a small purse, and the mending of her to be paid for later. The figures: data/ship_outfit.json, "used_ships".

static var at := {}                # the port whose yard is being looked at


static func D() -> Dictionary: return ShipOutfit.data().used_ships


static func round_() -> int: return Game.day / int(D().days)


## What ships of this yard and of its neighbours', the smaller the likelier.
static func _kinds(port: Dictionary) -> Array:
	var out: Array = (port.get("ships", []) as Array).filter(func(id: String) -> bool: return World.ships.has(id) and not World.ships[id].has("later"))
	var region := Regions.of_port(port)
	for p: Dictionary in World.ports:
		if p.id == port.id or Regions.of_port(p) != region: continue
		for id: String in p.get("ships", []): if not id in out and World.ships.has(id) and not World.ships[id].has("later"): out.append(id)
	return out


## [{type, hull (0..1 of her whole hull), fittings, says}] in a given round.
static func lots_at(port: Dictionary, round_no: int) -> Array:
	if not ShipOutfit.yard(port): return []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s %d ships that somebody has had" % [port.id, round_no])
	var kinds := _kinds(port)
	if kinds.is_empty(): return []
	var many: Array = D().stock.get(String(port.get("kind", "port")), [1, 2])
	var out: Array = []
	for i in rng.randi_range(int(many[0]), int(many[1])):
		var type: String = kinds[rng.randi() % kinds.size()]
		var other: String = kinds[rng.randi() % kinds.size()]
		if float(World.ships[other].tons) < float(World.ships[type].tons) and rng.randf() < 0.6: type = other
		var whole := snappedf(rng.randf_range(float(D().hull[0]), float(D().hull[1])), 0.01)
		var f: Dictionary = {}
		for k: String in ShipFittings.kinds():
			var a: Array = []
			a.resize(ShipFittings.slots(type, k))
			a.fill("")
			f[k] = a
		for k: String in ["armor", "sail"]:
			var goods: Array = ShipOutfit.data().goods.keys().filter(func(g: String) -> bool: return ShipOutfit.data().goods[g].kind == k and ((ShipOutfit.data().goods[g].regions as Array).is_empty() or Regions.of_port(port) in ShipOutfit.data().goods[g].regions))
			if goods.is_empty(): continue
			for j in (f[k] as Array).size():
				if rng.randf() > float(D().fitted): continue
				var r := rng.randf()
				f[k][j] = "fit:%s:%s" % [goods[rng.randi() % goods.size()], "worn" if r < 0.55 else ("used" if r < 0.85 else "sound")]
		if Guns.room(type) > 0 and not (f.cannon as Array).is_empty() and rng.randf() < float(D().armed):
			var full: Array = Guns.fit_out({"type": type, "uid": rng.randi() % 100000, "guns_new": true}).cannon
			for j in full.size():
				if full[j] == "" or rng.randf() < 0.35: continue                                    # (some of them were sold out of her)
				var g := Guns.parts(full[j])
				f.cannon[j] = Guns.set_id(Guns._as_kept(g[0], Guns._draw(rng, Guns.data().quality.old.metals), Guns.data().states.keys()[Guns._draw(rng, Guns.data().quality.old.states)]), int(g[1]))
		out.append({"type": type, "hull": whole, "fittings": f, "luck": rng.randf_range(0.92, 1.06), "says": (D().says as Array)[rng.randi() % (D().says as Array).size()]})
	return out


## What is left of them now ({}: he has bought it).
static func lots(port: Dictionary) -> Array:
	var out := lots_at(port, round_())
	var had: Array = Game.yard_sold.get("ship " + String(port.id), [-1, []])
	if int(had[0]) == round_():
		for i in had[1]: if int(i) < out.size(): out[int(i)] = {}
	return out


static func new_price(type: String) -> int: return int(Shipwright.quote(type, {}, false).total)


static func _fitted(f: Dictionary) -> Array:
	var out: Array = []
	for k: String in ["armor", "sail", "cannon"]: for id: String in f.get(k, []): if id != "": out.append(id)
	return out


## What is asked for her, and what she would cost new, fitted like that.
static func price(l: Dictionary) -> int:
	var sum := new_price(l.type) * (float(D().price[0]) + float(D().price[1]) * float(l.hull)) * float(l.luck)
	for id: String in _fitted(l.fittings): sum += (ShipOutfit.value(id) if id.begins_with("fit:") else Guns.price(id)) * float(D().fittings_price)
	return roundi(sum / 5.0) * 5


static func value(l: Dictionary) -> int:
	var sum := new_price(l.type)
	for id: String in _fitted(l.fittings): sum += ShipOutfit.value(id) if id.begins_with("fit:") else Guns.price(id)
	return sum


## What the yard allows him for the ship he has, as part of the price.
static func allowed(l: Dictionary) -> int:
	var whole := clampf(Game.ship_hp / maxf(1.0, ShipFittings.hull(Game.ship_type, Game.ship_build, ShipFittings.of(-1))), 0.1, 1.0) if Game.ship_hp > 0.0 else 1.0
	return mini(roundi(float(Shipwright.quote(Game.ship_type, Game.ship_build, false).total) * float(D().part_exchange) * whole / 5.0) * 5, roundi(price(l) * 0.8 / 5.0) * 5)


static func _sold(port: Dictionary, i: int) -> void:
	var k := "ship " + String(port.id)
	var had: Array = Game.yard_sold.get(k, [-1, []])
	Game.yard_sold[k] = [round_(), (had[1] if int(had[0]) == round_() else []) + [i]]


static func lot(port: Dictionary, i: int) -> Dictionary:
	var a := lots(port)
	return a[i] if i >= 0 and i < a.size() else {}


## In place of the ship he has: his own hands go over to her, as many as she has room for, and his cargo. -> what was said of it ([]: not done).
static func take(port: Dictionary, i: int) -> Array:
	var l := lot(port, i)
	if l.is_empty(): return []
	var cost := price(l) - allowed(l)
	if Game.gold < cost: return []
	var hands: Dictionary = Game.crew_mix.duplicate()
	_sold(port, i)
	Game.gold -= cost
	ShipFittings.strip(-1)
	Game.ship_type = l.type
	Game.ship_build = {}
	Game.ship_name = ""
	Game.ship_relic = ""
	Game.fittings = ShipFittings.shape(l.type, l.fittings)
	Game.ship_hp = ShipFittings.hull(l.type, {}, Game.fittings) * float(l.hull)
	var over := CrewTypes.count(hands) - int(World.ships[l.type].crew_max)
	for k: String in hands.keys():
		var go := mini(maxi(0, over), int(hands[k]))
		hands[k] = int(hands[k]) - go
		over -= go
	Game.crew_mix = hands
	Economy.player_money_changed.emit()
	var need := int(World.ships[l.type].crew_max)
	return ["Now commanding: %s (%s)" % [World.ships[l.type].name, World.ship_class_name(l.type)], "Her hull is at %d%%: the yard can mend her. You have %d hands of the %d she has room for." % [roundi(float(l.hull) * 100.0), CrewTypes.count(hands), need]]


## Besides it: she joins his fleet. "" or why not.
static func join(port: Dictionary, i: int) -> String:
	var l := lot(port, i)
	if l.is_empty(): return "She is sold."
	var no := ShipTrade.why_not_join(l.type)
	if no != "": return no
	if Game.gold < price(l): return "Not enough ducats."
	_sold(port, i)
	Game.gold -= price(l)
	var s: Dictionary = Merchants._new_ship(l.type)
	s.build = {}
	s.given = ""
	s.fittings = ShipFittings.shape(l.type, l.fittings)
	s.mix = {"novice": ceili(float(World.ships[l.type].crew_max) * Ship.CREW_TO_SAIL)}
	if port.has("dock"): s.pos = Vector2(port.dock[0], port.dock[1])
	Shipwright.fit_out(s)
	s.hp = float(s.max_hp) * float(l.hull)
	Fleet.add_ship(s, {"food": float(Economy.provision_need("food", 21.0, s.mix, {})), "water": float(Economy.provision_need("water", 21.0, s.mix, {}))})
	Economy.player_money_changed.emit()
	return ""


## All that is to be known of her.
static func words(l: Dictionary) -> String:
	var out: Array = [String(l.says)]
	out.append("Hull: %d%% of what it was (%d of %d)" % [roundi(float(l.hull) * 100.0), roundi(float(l.hull) * ShipFittings.hull(l.type, {}, l.fittings)), roundi(ShipFittings.hull(l.type, {}, l.fittings))])
	for k: Array in [["armor", "Armour"], ["sail", "Sails"], ["cannon", "Guns"]]:
		var a: Array = (l.fittings.get(k[0], []) as Array).filter(func(id: String) -> bool: return id != "").map(func(id: String) -> String: return String(ShipFittings.component(id).name))
		if ShipFittings.slots(l.type, k[0]) > 0: out.append("%s: %s" % [k[1], ", ".join(a) if not a.is_empty() else ("her plain canvas" if k[0] == "sail" else "none")])
	out.append("New, and fitted like that, she would be %d ducats." % value(l))
	return "\n".join(out)
