extends Node
## Stage 1.31: the player's fleet (autoload "Fleet"). The flagship is the Ship the player commands (its state is
## in Game: ship_type, ship_hp, crew_mix, cargo); `ships` are the other ships of the fleet — prizes taken by
## boarding for now, hired ships later. Each is a Merchants ship dictionary (the same dictionary the traffic
## simulation sails, so they are drawn and steered like any other ship) with the player's data added:
## `mix` (crew by type), `crew` (head count), `cargo` (good -> units) and `name`.
##
## At sea they sail in line astern of the flagship as a Merchants fleet of role "escort" (merchants.gd); when the
## flagship docks or the captain goes ashore they anchor in the roads of that port. Each ship's crew draws wages
## (paid with the flagship's at midnight) and eats from that ship's own stores; with none left, hands are lost as
## on the flagship. Crew and cargo move between ships with transfer_crew / transfer_cargo (the Fleet screen);
## take_command makes one of them the flagship.

signal changed

const NEAR := 320.0             # ships this close to the flagship (or in port with her) can exchange crew and cargo

var ships: Array = []
var _escort_id := -1
var _sync_t := 0.0
var _starve := {}               # ship uid -> hours without food or water not yet counted


func _ready() -> void:
	Merchants.ship_sunk.connect(func(_f: Dictionary, s: Dictionary, _c: String): on_sunk(s))


func new_game() -> void:
	ships.clear()
	_drop_escort()
	changed.emit()


## The Merchants fleet that sails the player's ships, or {} if there is none.
func escort() -> Dictionary:
	if _escort_id < 0:
		return {}
	return Merchants.fleet_by_id(_escort_id)


func _drop_escort() -> void:
	var f := escort()
	if not f.is_empty():
		Merchants.fleets.erase(f)
	_escort_id = -1


## A new ship for the fleet, from a Merchants ship dictionary taken from its own fleet (a prize).
func add_ship(s: Dictionary, cargo := {}) -> void:
	for k in ["held", "_eff", "reload", "anchor", "launch", "blocker", "stall"]:
		s.erase(k)
	s.state = "sail"
	s.speed = 0.0
	s.throttle = 1.0
	s.steer = float(s.heading)
	s.avoid_t = 0.0
	s.laden = 1.0
	if not s.has("mix"):
		s.mix = {}
	s.crew = CrewTypes.count(s.mix)
	s.cargo = cargo.duplicate()
	s.name = s.given if s.get("given", "") != "" else World.ships[s.type].name
	s.fittings = ShipFittings.shape(s.type, Guns.fit_out(s))          # (a prize brings her guns: Stage 1.93)
	ships.append(s)
	_sync(true)
	changed.emit()


func remove_ship(s: Dictionary) -> void:
	ships.erase(s)
	var f := escort()
	if not f.is_empty():
		(f.ships as Array).erase(s)
		if (f.ships as Array).is_empty():
			_drop_escort()
	changed.emit()


func capacity(s: Dictionary) -> int:
	return int(World.ships[s.type].cargo)


func hold_used(s: Dictionary) -> float:
	var u := 0.0
	for g in s.cargo: u += float(s.cargo[g])
	return u


## The flagship (index -1) and the fleet's ships (0..) as uniform records for the Fleet screen:
## {name, type, crew (mix), cargo, cap, crew_max, crew_min, hp, max_hp, near}.
func roster() -> Array:
	var out: Array = []
	var pl: Node3D = Merchants.player
	var st: Dictionary = Shipwright.stats(Game.ship_type if World.ships.has(Game.ship_type) else "barca", Game.ship_build)
	out.append({"name": Game.ship_name if Game.ship_name != "" else st.name, "type": Game.ship_type, "build": Game.ship_build, "crew": Game.crew_mix, "cargo": Game.cargo, "fittings": ShipFittings.of(-1), "cap": Economy.hold_capacity(),
		"crew_max": int(st.crew_max), "crew_sail": int(ceil(float(st.crew_max) * Ship.CREW_TO_SAIL)),
		"hp": float(pl.hp) if pl else maxf(Game.ship_hp, 0.0), "max_hp": float(pl.max_hp) if pl else ShipFittings.hull(Game.ship_type, Game.ship_build, ShipFittings.of(-1)), "near": true, "flagship": true})
	for s in ships:
		var t: Dictionary = World.ships[s.type]
		out.append({"name": s.name, "type": s.type, "build": s.get("build", {}), "crew": s.mix, "cargo": s.cargo, "fittings": s.fittings, "cap": capacity(s), "crew_max": int(t.crew_max),
			"crew_sail": int(ceil(float(t.crew_max) * Ship.CREW_TO_SAIL)), "hp": float(s.hp), "max_hp": float(s.max_hp),
			"near": is_near(s), "flagship": false, "captain": s.get("captain", {}), "owned": s.has("owned"), "away": s.has("away"), "doing": Captains.doing(s), "sinking": s.state == "sinking"})
	return out


## Whether a ship of the fleet lies close enough to the flagship to exchange crew or cargo.
func is_near(s: Dictionary) -> bool:
	if s.state == "sinking" or s.has("away"):
		return false
	var pl: Node3D = Merchants.player
	if pl == null or not is_instance_valid(pl):
		return true                     # ashore: all lying in the same roads
	if pl.docked:
		return (s.pos as Vector2).distance_to(Vector2(pl.position.x, pl.position.z)) < 900.0
	return (s.pos as Vector2).distance_to(Vector2(pl.position.x, pl.position.z)) < NEAR


func _mix_of(i: int) -> Dictionary:
	return Game.crew_mix if i < 0 else (ships[i] as Dictionary).mix


func _set_mix(i: int, m: Dictionary) -> void:
	if i < 0:
		var pl: Node3D = Merchants.player
		if pl and is_instance_valid(pl):
			pl.set_crew_mix(m)
		else:
			Game.crew_mix = m
		return
	var s: Dictionary = ships[i]
	s.mix = m
	s.crew = CrewTypes.count(m)
	s.erase("_eff")


func _crew_max(i: int) -> int:
	return int(World.ships[Game.ship_type if i < 0 else ships[i].type].crew_max)


## Move hands of crew type `t` ("" = any, least skilled first) from ship a to ship b (-1 = flagship).
## Returns how many moved.
func transfer_crew(a: int, b: int, n: int, t := "") -> int:
	var ma := _mix_of(a).duplicate()
	var mb := _mix_of(b).duplicate()
	n = mini(n, _crew_max(b) - CrewTypes.count(mb))
	if t != "":
		n = mini(n, int(ma.get(t, 0)))
		if n <= 0: return 0
		ma[t] = int(ma[t]) - n
		if int(ma[t]) <= 0: ma.erase(t)
		mb[t] = int(mb.get(t, 0)) + n
	else:
		n = mini(n, CrewTypes.count(ma))
		if n <= 0: return 0
		var r := CrewTypes.move_hands(ma, mb, n, false)
		ma = r[0]
		mb = r[1]
	_set_mix(a, ma)
	_set_mix(b, mb)
	changed.emit()
	return n


## Move up to n units of good g from ship a to ship b (-1 = flagship). Returns how much moved.
func transfer_cargo(a: int, b: int, g: String, n: float) -> float:
	var ca: Dictionary = Game.cargo if a < 0 else ships[a].cargo
	var cb: Dictionary = Game.cargo if b < 0 else ships[b].cargo
	var free := (float(Economy.hold_capacity()) - Economy.hold_used()) if b < 0 else float(capacity(ships[b])) - hold_used(ships[b])
	var q := minf(minf(n, float(ca.get(g, 0.0))), maxf(0.0, free))
	if q <= 0.0:
		return 0.0
	ca[g] = float(ca[g]) - q
	if float(ca[g]) <= 0.0001: ca.erase(g)
	cb[g] = float(cb.get(g, 0.0)) + q
	changed.emit()
	return q


## Shift command to fleet ship i: she becomes the flagship (where she lies), the old flagship joins the fleet.
func take_command(i: int) -> bool:
	var pl: Node3D = Merchants.player
	if pl == null or not is_instance_valid(pl) or i < 0 or i >= ships.size():
		return false
	var s: Dictionary = ships[i]
	if not is_near(s) or (s.has("owned") and s.has("captain") and s.owned == s.captain.id):          # (Stage 2.39: she is his own ship)
		return false
	var old_type: String = Game.ship_type
	var old := {"type": old_type, "build": Game.ship_build, "given": Game.ship_name, "relic": Game.ship_relic, "hp": float(pl.hp), "max_hp": float(pl.max_hp), "mix": Game.crew_mix.duplicate(),
		"cargo": Game.cargo.duplicate(), "fittings": ShipFittings.of(-1), "pos": Vector2(pl.position.x, pl.position.z), "heading": float(pl.heading)}
	var new_pos: Vector2 = s.pos
	var new_heading: float = s.heading
	# the new flagship
	Game.ship_type = s.type
	Game.ship_build = s.get("build", {})
	Game.ship_name = s.get("given", "")
	Game.ship_relic = String(s.get("relic", ""))
	Game.ship_hp = float(s.hp)
	Game.crew_mix = (s.mix as Dictionary).duplicate()
	Game.cargo = (s.cargo as Dictionary).duplicate()
	Game.fittings = s.fittings
	pl.configure(s.type)
	pl.hp = float(s.hp)
	Game.ship_hp = pl.hp
	if not pl.docked:
		pl.position = Vector3(new_pos.x, pl.position.y, new_pos.y)
		pl.heading = new_heading
		pl.rotation.y = new_heading
		pl.speed = 0.0
	# the old flagship takes her place in the fleet
	var o: Dictionary = Merchants._new_ship(old.type)
	o.build = old.build
	o.given = old.given
	if old.relic != "": o.relic = old.relic
	o.fittings = old.fittings
	Shipwright.fit_out(o)
	o.hp = old.hp
	o.max_hp = old.max_hp
	o.pos = old.pos if not pl.docked else new_pos
	o.heading = old.heading
	o.mix = old.mix
	o.fittings = old.fittings
	if s.has("captain"): o.captain = s.captain               # (he moves across: Stage 2.39)
	remove_ship(s)
	add_ship(o, old.cargo)
	Merchants.forget_visual(int(s.uid))
	return true


func daily_wages() -> int:
	var w := 0
	for s in ships:
		if s.state != "sinking":
			w += Economy.daily_wages(s.mix)
	return w + Captains.wages()


## Sunk in action: off the fleet's books.
func on_sunk(s: Dictionary) -> void:
	if ships.has(s):
		ships.erase(s)
		changed.emit()


func _process(delta: float) -> void:
	if ships.is_empty():
		if _escort_id >= 0:
			_drop_escort()
		return
	_sync_t -= delta
	if _sync_t <= 0.0:
		_sync_t = 0.5
		_sync(false)
	var pl: Node3D = Merchants.player
	if pl and is_instance_valid(pl) and not pl.docked and not pl.wrecked and not get_tree().paused:
		_eat(delta * Game.rate())


## Provisions: each ship eats from her own stores; with none left, hands are lost (Economy.STARVE_SHARE an hour).
func _eat(minutes: float) -> void:
	for s in ships:
		if s.state == "sinking" or s.has("away") or CrewTypes.count(s.mix) <= 0:
			continue
		var r := Economy.daily_rations(s.mix)
		var out := false
		for g in ["food", "water"]:
			var left := float(s.cargo.get(g, 0.0)) - float(r[g]) * minutes / 1440.0
			s.cargo[g] = maxf(0.0, left)
			if left <= 0.0:
				out = true
				s.cargo.erase(g)
		if not out:
			_starve.erase(s.uid)
			continue
		var acc := float(_starve.get(s.uid, 0.0)) + minutes * CrewTypes.count(s.mix) * Economy.STARVE_SHARE / 60.0
		var lost := int(floor(acc))
		_starve[s.uid] = acc - lost
		if lost > 0:
			s.mix = CrewTypes.trim(s.mix, lost)
			s.crew = CrewTypes.count(s.mix)
			s.erase("_eff")
			changed.emit()


## Keep the escort fleet in step with the player: one Merchants fleet holding every ship of ours, anchored in the
## roads while the flagship is in port (or her captain ashore), following her at sea.
func _sync(force: bool) -> void:
	var with_us: Array = ships.filter(func(s: Dictionary) -> bool: return not s.has("away"))          # (Stage 2.39: those sent off by themselves are fleets of their own)
	if with_us.is_empty():
		_drop_escort()
		return
	var f := escort()
	if f.is_empty():
		f = Merchants.make_escort(with_us)
		_escort_id = int(f.id)
		force = true
	for s in with_us:
		if not (f.ships as Array).has(s):
			(f.ships as Array).append(s)
	for s in (f.ships as Array).duplicate():
		if not with_us.has(s) and s.state != "sinking":
			(f.ships as Array).erase(s)
	var pl: Node3D = Merchants.player
	var in_port: bool = pl == null or not is_instance_valid(pl) or pl.docked
	var port := World.port_by_id(Game.port_id)
	if in_port:
		if f.state != "port" or force:
			Merchants.escort_anchor(f, port, force or _far(f, port))
	elif f.state == "port":
		Merchants.escort_sail(f)
	# hostile to whoever is hostile to the flagship
	var foes: Dictionary = f.foes
	for o in Merchants.fleets:
		if o == f: continue
		var hostile: bool = (o.get("foes", {}) as Dictionary).has("player") or (o.get("target") is String and o.get("target") == "player")
		if hostile:
			foes[o.id] = 15.0


func _far(f: Dictionary, port: Dictionary) -> bool:
	if port.is_empty():
		return false
	var dock := Vector2(port.dock[0], port.dock[1])
	for s in f.ships:
		if (s.pos as Vector2).distance_to(dock) > 2500.0:
			return true
	return false


## For saves: the fleet's ships without the simulation's working state.
func save_state() -> Array:
	var out: Array = []
	for s in ships:
		if s.state == "sinking": continue
		var p: Vector2 = s.pos
		out.append({"type": s.type, "build": s.get("build", {}), "given": s.get("given", ""), "hp": float(s.hp), "mix": s.mix, "cargo": s.cargo, "fittings": s.fittings, "pos": [p.x, p.y], "heading": float(s.heading)})
		for k in ["captain", "owned", "relic"]: if s.has(k): out[-1][k] = s[k]
		if s.has("away"): out[-1].away = Captains.snapshot(s)
	return out


func load_state(arr: Array) -> void:
	new_game()
	for d in arr:
		if not World.ships.has(String(d.get("type", ""))):
			continue
		var s: Dictionary = Merchants._new_ship(String(d.type))
		s.build = d.get("build", {})
		s.given = String(d.get("given", ""))
		s.fittings = d.get("fittings", {})
		Shipwright.fit_out(s)
		s.hp = float(d.get("hp", s.max_hp))
		var p: Array = d.get("pos", [0.0, 0.0])
		s.pos = Vector2(float(p[0]), float(p[1]))
		s.heading = float(d.get("heading", 0.0))
		var m := {}
		var dm: Dictionary = d.get("mix", {})
		for k in dm: m[k] = int(dm[k])
		s.mix = m
		s.fittings = d.get("fittings", {})
		if d.has("relic"): s.relic = d.relic
		if d.has("owned"): s.owned = d.owned
		if d.has("captain"):
			s.captain = d.captain
			for k in ["nav", "trade", "gun", "fee", "wage"]: s.captain[k] = int(s.captain[k])
		if d.has("away"): s.away = d.away
		var c := {}
		var dc: Dictionary = d.get("cargo", {})
		for k in dc: c[k] = float(dc[k])
		add_ship(s, c)
