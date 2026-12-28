class_name ShipTrade
## Stage 2.44 (till then in main.gd): another hull from the yard for the one he has, whether he is aboard or stands in the yard ashore: what changes in Game. Whoever draws the ship (Ship.configure,
## town.gd) does so afterwards. Free, while the ships are tried.

## What was said of it, for the log.
static func take(id: String) -> Array:
	var said: Array = []
	if id == Game.ship_type or not World.ships.has(id): return said
	if World.ships[Game.ship_type].has("later"): _hand_back()
	ShipFittings.strip(-1)                       # the yard takes the old hull; what was fitted to her is ours still
	Game.ship_type = id
	Game.ship_build = {}
	Game.ship_name = ""
	Game.ship_hp = -1.0
	Game.crew_mix = CrewTypes.make_mix(int(World.ships[id].crew_max), "start")
	Game.fittings = ShipFittings.shape(id, {})
	if World.ships[id].has("later"): said.append(_fit_out_for_trial(id))
	Game.ship_hp = ShipFittings.hull(id, Game.ship_build, Game.fittings)
	said.push_front("Now commanding: %s (%s)" % [World.ships[id].name, World.ship_class_name(id)])
	return said


## ... and what was lent with her stays with her when she is given up: her guns, and food and water beyond what the hands of any other ship will want.
static func _hand_back() -> void:
	var own: Dictionary = ShipFittings.of(-1)
	if own.cannon == Guns.fit_out({"type": Game.ship_type, "uid": 1502, "guns_new": true}).cannon:
		for i in (own.cannon as Array).size(): own.cannon[i] = ""
	for g: String in ["food", "water"]: Game.cargo[g] = minf(Economy.carried(g), 2.0)


## Stage 2.20, TEMPORARY, while the ships of later than 1502 are tried (tools/data/build_ship_stats.py: LATER): one that is taken comes with all her guns, shot for them, a full crew, and
## food and water for thirty days, so that she can put to sea at once.
static func _fit_out_for_trial(id: String) -> String:
	var own: Dictionary = ShipFittings.of(-1)
	if Guns.count(own) == 0: own.cannon = Guns.fit_out({"type": id, "uid": 1502, "guns_new": true}).cannon
	for s: Dictionary in Guns.sets(own):
		var ball := Guns.fires(s.kind, "", {}, true)
		if ball != "": Game.shot[ball] = maxi(int(Game.shot.get(ball, 0)), 300)
	Game.shot["iron"] = maxi(int(Game.shot.get("iron", 0)), 300)
	var short: int = int(World.ships[id].crew_max) - CrewTypes.count(Game.crew_mix)
	if short > 0: Game.crew_mix["experienced"] = int(Game.crew_mix.get("experienced", 0)) + short
	var eats := Economy.daily_rations(Game.crew_mix)
	for g: String in ["food", "water"]:
		var more: float = float(eats[g]) * 30.0 - Economy.carried(g)
		if more > 0.0: Game.cargo[g] = Economy.carried(g) + ceilf(minf(more, maxf(0.0, Economy.hold_capacity() - Economy.hold_used())))
	return "She is lent to you to try: armed, manned and stored for thirty days."
