extends Node
## Gunnery (autoload "Combat"). Every armed ship carries its guns (data/ships.json "cannons") in batteries: ships
## with sailing hulls carry them as broadsides, half to port and half to starboard, firing across the beam; galleys
## (bergantim, fusta, war galley) mount them in the bow, firing ahead. A battery fires when it is loaded and an
## enemy lies within range and inside its arc, one ball per gun. Each ball is decided as it leaves the muzzle — the
## nearer and bigger the target, the likelier a hit — and flies a short while before striking or splashing.
##
## NPC ships fire on their fleet's foes (Merchants fleets carry `foes`: fleet ids or "player" -> seconds left): a
## pirate fleet in a fight takes its prey as foe, and anyone shot at takes the shooter as foe for a while, so
## merchants defend themselves and anyone fired on by the player fires back. The player fires by hand: Q port,
## E starboard (either key fires the bow guns of a galley).
##
## Nothing here draws; the sea scene's CombatFX turns the signals into smoke, flashes, balls in flight, splashes
## and splinters.

signal fired(muzzles: PackedVector3Array, dir: Vector3, by_player: bool)
signal ball(from: Vector3, to: Vector3, time: float)
signal landed(at: Vector3, hit: bool, on_player: bool, damage: float)
signal player_hit(damage: float, by: String)            # our ship was struck (by = fleet description)

const RANGE := 210.0          # longest range a gun is fired at (m)
const RELOAD := 9.0           # seconds to reload a battery
const DAMAGE := 5.0           # hull points per ball that strikes
const BALL_SPEED := 150.0     # m/s, for the flight time (balls fly lower and slower than reality: easy to see)
const BROADSIDE_ARC := 0.75   # radians either side of the beam
const BOW_ARC := 0.45         # radians either side of the bow
const FOE_MEMORY := 120.0
const MERCHANT_RELOAD := 1.6  # merchantmen reload this much slower (thin crews, no trained gunners)     # seconds a ship that fired on a fleet stays its foe

var shots: Array = []         # balls in flight
var player_reload := {"port": 0.0, "starboard": 0.0, "bow": 0.0}
var log_counts := {}          # for tests: "fired", "hits", "misses", "npc sunk by gunfire"
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


## How a hull carries its guns: {"bow": n} for galleys, {"port": n, "starboard": n} for the rest.
static func batteries(type_id: String) -> Dictionary:
	var st: Dictionary = World.ships[type_id]
	var n := int(st.cannons)
	if n <= 0:
		return {}
	if String(st.get("hull", "")) == "galley":
		return {"bow": n}
	return {"port": int(ceil(n / 2.0)), "starboard": int(ceil(n / 2.0))}


## The direction a battery fires in, for a ship facing `heading`.
static func battery_dir(battery: String, heading: float) -> Vector2:
	var fwd := Vector2(-sin(heading), -cos(heading))
	# starboard: to her right. (Stage 1.70: this had been negated, so the "port" battery fired to starboard and the
	# "starboard" one to port -- Q and E each fired the other side's guns. heading grows turning to port, so her
	# right hand is the forward vector a quarter-turn clockwise seen from above: (-fwd.z, fwd.x).)
	var right := Vector2(-fwd.y, fwd.x)
	match battery:
		"bow": return fwd
		"starboard": return right
		_: return -right


## Fraction loaded (0..1) of one of the player's batteries.
func player_ready(battery: String) -> float:
	var full := RELOAD
	var ship: Node3D = Merchants.player
	if ship and is_instance_valid(ship):
		full *= float(ship.crew_reload)
	return clampf(1.0 - float(player_reload.get(battery, 0.0)) / full, 0.0, 1.0)


## The player fires a battery: "port" / "starboard" (a galley fires her bow guns on either). Returns a status word:
## "fired", "loading", "no guns".
func player_fire(side: String) -> String:
	var ship: Node3D = Merchants.player
	if ship == null or not is_instance_valid(ship) or ship.wrecked or ship.docked:
		return "no guns"
	if bool(ship.get("held")):
		return "boarding"                 # (Stage 1.70) every hand is in the fight on deck: none at the guns
	var bat := batteries(ship.type_id)
	if bat.is_empty():
		return "no guns"
	var battery := "bow" if bat.has("bow") else side
	if float(player_reload[battery]) > 0.0:
		return "loading"
	player_reload[battery] = RELOAD * float(ship.crew_reload)
	var me := _player_unit()
	# aim: the nearest ship of anyone's inside the arc and range; otherwise the balls fly out to full range
	var best: Dictionary = {}
	var bd := INF
	for f in Merchants.fleets:
		for s in f.ships:
			if s.state == "sinking": continue
			var d := (s.pos as Vector2).distance_to(me.pos)
			if d < RANGE and d < bd and _in_arc(me, battery, s.pos):
				bd = d
				best = {"ref": s, "fleet": f, "pos": s.pos, "L": s.L}
	_fire(me, battery, int(bat[battery]), best)
	return "fired"


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	for k in player_reload:
		player_reload[k] = maxf(0.0, float(player_reload[k]) - delta)
	var pl := _player_unit()
	# NPC gunnery: every fleet with foes looks for one to fire on
	for f in Merchants.fleets:
		var foes: Dictionary = f.get("foes", {})
		if foes.is_empty():
			continue
		for key in foes.keys():
			foes[key] = float(foes[key]) - delta
			if float(foes[key]) <= 0.0: foes.erase(key)
		var enemies: Array = []
		for key in foes:
			if key is String and key == "player":
				if not pl.is_empty(): enemies.append(pl)
			else:
				var of := Merchants.fleet_by_id(int(key))
				if of.is_empty(): continue
				for s in of.ships:
					if s.state == "sail" or s.state == "anchor":
						enemies.append({"ref": s, "fleet": of, "pos": s.pos, "L": s.L})
		if enemies.is_empty():
			continue
		for s in f.ships:
			if s.state == "sinking": continue
			if s.get("held", false): continue      # (Stage 1.70) lashed alongside in a boarding: her men are fighting, not firing
			var rl: Dictionary = s.get("reload", {})
			s.reload = rl
			var me := {"ref": s, "fleet": f, "pos": s.pos, "heading": s.heading, "L": s.L, "B": s.B, "speed": s.speed, "type": s.type}
			var bat := batteries(s.type)
			for battery in bat:
				rl[battery] = maxf(0.0, float(rl.get(battery, _rng.randf_range(0.0, 3.0))) - delta)
				if float(rl[battery]) > 0.0: continue
				var best: Dictionary = {}
				var bd := INF
				for e in enemies:
					var d := (e.pos as Vector2).distance_to(s.pos)
					if d < RANGE * 0.92 and d < bd and _in_arc(me, battery, e.pos):
						bd = d
						best = e
				if best.is_empty(): continue
				# merchant crews are thin and no gunners: they load slowly
				rl[battery] = RELOAD * _rng.randf_range(0.9, 1.25) * (MERCHANT_RELOAD if f.get("role", "trade") == "trade" else 1.0) * float(Merchants.manning(s).reload)
				_fire(me, battery, int(bat[battery]), best)
	# balls in flight
	for k in range(shots.size() - 1, -1, -1):
		var sh: Dictionary = shots[k]
		sh.t = float(sh.t) + delta
		if float(sh.t) >= float(sh.T):
			shots.remove_at(k)
			_land(sh)


func _player_unit() -> Dictionary:
	var ship: Node3D = Merchants.player
	if ship == null or not is_instance_valid(ship) or ship.wrecked or ship.docked:
		return {}
	return {"ref": ship, "fleet": {}, "pos": Vector2(ship.position.x, ship.position.z), "heading": ship.heading,
		"L": ship.length, "B": ship.beam, "speed": absf(ship.speed), "type": ship.type_id, "player": true}


func _in_arc(me: Dictionary, battery: String, at: Vector2) -> bool:
	var to := (at - (me.pos as Vector2))
	if to.length() < 1.0:
		return false
	var dir := battery_dir(battery, float(me.heading))
	var ang := absf(dir.angle_to(to))
	return ang < (BOW_ARC if battery == "bow" else BROADSIDE_ARC)


## One battery fires: one ball per gun at `target` (a unit dict, or empty to fire blind down the bearing).
func _fire(me: Dictionary, battery: String, guns: int, target: Dictionary) -> void:
	var heading := float(me.heading)
	var fwd := Vector2(-sin(heading), -cos(heading))
	var dir := battery_dir(battery, heading)
	var pos: Vector2 = me.pos
	var L := float(me.L)
	var B := float(me.B)
	var by_player: bool = me.get("player", false)
	var muzzles := PackedVector3Array()
	var deck := 1.4 + B * 0.12
	for g in guns:
		var m := pos
		if battery == "bow":
			# across the bow battery (the guns on the forward deck): never wider than her bow
			var spread := minf(0.45, B * 0.42 / maxf(1.0, guns - 1.0))
			m += fwd * (L * 0.48 - absf(g - (guns - 1) * 0.5) * 0.15) + Vector2(-fwd.y, fwd.x) * ((g - (guns - 1) * 0.5) * spread)
		else:
			var t := 0.0 if guns == 1 else (float(g) / (guns - 1) - 0.5)
			m += fwd * (t * L * 0.6) + dir * (B * 0.5)
		muzzles.append(Vector3(m.x, deck, m.y))
	fired.emit(muzzles, Vector3(dir.x, 0, dir.y), by_player)
	log_counts.fired = int(log_counts.get("fired", 0)) + guns
	var shooter_key = "player" if by_player else int((me.fleet as Dictionary).get("id", -1))
	for g in guns:
		var from := muzzles[g]
		var sh := {"t": -_rng.randf_range(0.0, 0.35), "from": from, "by_player": by_player, "shooter": shooter_key,
			"shooter_name": "" if by_player else Merchants.short_name(me.fleet)}
		if target.is_empty():
			var reach := RANGE * _rng.randf_range(0.8, 1.05)
			var to2 := Vector2(from.x, from.z) + dir * reach + fwd * _rng.randf_range(-12.0, 12.0)
			sh.merge({"hit": false, "to": Vector3(to2.x, 0, to2.y), "target": null})
		else:
			var tpos: Vector2 = target.pos
			var d := tpos.distance_to(Vector2(from.x, from.z))
			var size := clampf(float(target.L) / 22.0, 0.6, 1.3)
			var steady := 0.8 if float(me.get("speed", 0.0)) > 8.0 else 1.0
			var p := clampf(0.95 - d / RANGE * 0.75, 0.1, 0.85) * size * steady
			var hit := _rng.randf() < p
			var miss := Vector2.ZERO
			if not hit:
				miss = Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(float(target.L) * 0.5 + 4.0, float(target.L) * 0.5 + 22.0)
			sh.merge({"hit": hit, "target": target.ref, "target_fleet": target.fleet, "miss": miss,
				"to": Vector3(tpos.x + miss.x, 0, tpos.y + miss.y), "local": _rng.randf_range(-0.35, 0.35)})
		sh.T = (Vector2(from.x, from.z).distance_to(Vector2(sh.to.x, sh.to.z))) / BALL_SPEED
		shots.append(sh)
		ball.emit(from, sh.to, float(sh.T) - float(sh.t))


func _land(sh: Dictionary) -> void:
	var tref = sh.target
	var at: Vector3 = sh.to
	if not sh.hit or tref == null:
		landed.emit(Vector3(at.x, 0.0, at.z), false, false, 0.0)
		log_counts.misses = int(log_counts.get("misses", 0)) + 1
		_provoke(sh)
		return
	var dmg := DAMAGE * _rng.randf_range(0.7, 1.3)
	log_counts.hits = int(log_counts.get("hits", 0)) + 1
	if tref is Dictionary:
		var s: Dictionary = tref
		if s.state == "sinking":
			landed.emit(Vector3(at.x, 0.0, at.z), false, false, 0.0)
			return
		var fwd := Vector2(-sin(s.heading), -cos(s.heading))
		var p := (s.pos as Vector2) + fwd * float(sh.local) * float(s.L)
		if sh.by_player: s.our_shot = Time.get_ticks_msec()          # (whose doing it was, should she sink: Quests)
		Merchants.damage_ship(s, dmg, "gunfire")
		landed.emit(Vector3(p.x, 1.2, p.y), true, false, dmg)
	elif is_instance_valid(tref):
		var shp: Node3D = tref
		var fwd3: Vector3 = shp.forward()
		var p3: Vector3 = shp.position + fwd3 * float(sh.local) * float(shp.length)
		landed.emit(Vector3(p3.x, 1.2, p3.z), true, true, dmg)
		player_hit.emit(dmg, String(sh.shooter_name))
		shp.apply_damage(dmg)
	_provoke(sh)


## Being fired on makes the shooter a foe of the fleet aimed at.
func _provoke(sh: Dictionary) -> void:
	var tf = sh.get("target_fleet", null)
	if tf is Dictionary and not (tf as Dictionary).is_empty():
		var foes: Dictionary = tf.get("foes", {})
		tf.foes = foes
		foes[sh.shooter] = maxf(float(foes.get(sh.shooter, 0.0)), FOE_MEMORY)
		if sh.shooter is String and sh.shooter == "player":
			Merchants.provoked_by_player(tf)
