extends Node
## Gunnery (autoload "Combat"). Rebuilt in Stage 1.93. A ship fires the guns in her cannon slots and no others (scripts/guns.gd, data/guns.json): sets of 2 to 16, half of
## each on either side of a sailing ship, all of them in the bow of a galley (bergantim, fusta, war galley). Each set loads at its own pace. A battery fires at what
## lies inside its arc, one ball a gun.
## (Stage 2.23) Every set has an arc of its own, by where in the ship it stands, what gun it is and what is in it (Guns.arc()): only those the captain's line lies in are fired.
##
## How many balls strike is worked out for each set as it fires: chance() says how likely one ball is to, from the gun, the shot, the distance, the size of the target, how fast she
## crosses the muzzles, the sea and the crew; of n balls that share strike, give or take less than one. The same figure is what the player is shown before he fires (preview()).
##
## NPC ships fire on their fleet's foes (Merchants fleets carry `foes`: fleet ids or "player" -> seconds left): a
## pirate fleet in a fight takes its prey as foe, and anyone shot at takes the shooter as foe for a while, so
## merchants defend themselves and anyone fired on by the player fires back. The player fires by hand: he holds Shift, looks over one side and clicks (scripts/battle_view.gd).
##
## Shot does harm of four kinds: to the hull, to sails and rigging (`rig`, 1 whole .. RIG_LEAST: her speed), to the crew, and by fire (`burn`: seconds yet to burn).
##
## Nothing here draws; the sea scene's CombatFX turns the signals into smoke, flashes, balls in flight, splashes
## and splinters.

signal fired(muzzles: PackedVector3Array, dir: Vector3, by_player: bool)
signal ball(from: Vector3, to: Vector3, time: float, weight: float, burning: bool)
signal landed(at: Vector3, hit: bool, on_player: bool, damage: float)
signal struck(at: Vector3, hull: float, crew: int, rig: float, on_player: bool, by_player: bool)          # what a ball did
signal player_hit(damage: float, by: String)            # our ship was struck (by = fleet description)
signal fight(on: bool)                                  # we are in a fight, or out of it

const BALL_SPEED := 150.0     # m/s, for the flight time (balls fly lower and slower than reality: easy to see)
const FOE_MEMORY := 120.0     # seconds a ship that fired on a fleet stays its foe
const MERCHANT_RELOAD := 1.6  # merchantmen reload this much slower (thin crews, no trained gunners)
const RIG_LEAST := 0.35       # however torn her canvas, she keeps this much of her speed
const RIG_MEND := 1.0 / 240.0 # of her rigging made good in a second, once nobody is firing at her
const FIGHT_REACH := 650.0    # metres within which a foe means a fight
const FIGHT_LINGERS := 7.0

var shots: Array = []         # balls in flight
var player_reload := {}       # "port:0" (side and slot) -> seconds yet
var shot_kind := "iron"       # what the player has asked for (guns that can't fire it use their own ball)
var in_fight := false
var log_counts := {}          # for tests: "fired", "hits", "misses", "npc sunk by gunfire"
var _fight_t := 0.0
var _look_t := 0.0
var _burning: Array = []      # ships on fire, or with rigging to mend: their dictionaries
var _burn := 0.0              # our own: seconds yet to burn
var _hurt_t := 0.0            # since we were last fired on
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func new_game() -> void:
	player_reload = {}
	shots = []
	_burning = []
	_burn = 0.0
	shot_kind = "iron"
	in_fight = false
	_fight_t = 0.0


## The most guns this hull could have, and where: {"bow": n} for galleys, {"port": n, "starboard": n} for the rest ({} if she is not built for any).
static func batteries(type_id: String) -> Dictionary:
	var n := Guns.room(type_id)
	if n <= 0: return {}
	if Guns.is_galley(type_id): return {"bow": n}
	var b := Guns.bow_guns(type_id)
	if b > 0: return {"bow": b, "port": int(ceil((n - b) / 2.0)), "starboard": int(ceil((n - b) / 2.0))}
	return {"port": int(ceil(n / 2.0)), "starboard": int(ceil(n / 2.0))}


## Our own guns: side -> [{slot, kind, n}] ({}: none fitted).
func player_batteries() -> Dictionary:
	return Guns.batteries(Game.ship_type, ShipFittings.of(-1))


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


## The two ends of what these guns ({kind, look, turn, shot?}) can be trained over between them, as radians from battery_dir(). (0, 0): nothing.
static func reach_of_arc(pieces: Array, battery: String) -> Vector2:
	var out := Vector2(INF, -INF)
	for p: Dictionary in pieces:
		var a := Guns.arc(p, battery, p.get("shot", ""))
		out = Vector2(minf(out.x, a.x), maxf(out.y, a.y))
	return out if out.x <= out.y else Vector2.ZERO


## Does this set bear on a point that lies `to` from us? give: how much of a ship there is to either side of it, in radians.
static func bears(p: Dictionary, battery: String, heading: float, to: Vector2, give := 0.0) -> bool:
	var a := Guns.arc(p, battery, p.get("shot", ""))
	var x := battery_dir(battery, heading).angle_to(to)
	return x > a.x - give - 0.0001 and x < a.y + give + 0.0001


## How much of a ship L long, d metres off, there is to either side of her middle (radians, and not too much of it).
static func _breadth(L: float, d: float) -> float:
	return minf(atan2(L * 0.3, maxf(d, 1.0)), 0.25)


func _loads_in(p: Dictionary, ship: Node3D) -> float:
	return float(Guns.gun(p.kind).reload) * (float(ship.crew_reload) if ship and is_instance_valid(ship) else 1.0)


## Share of the guns on a side that are loaded, those that are loading counting for how far they have got (0..1).
func player_ready(battery: String) -> float:
	var n := 0.0
	var r := 0.0
	for p: Dictionary in player_batteries().get(battery, []):
		n += float(p.n)
		r += float(p.n) * clampf(1.0 - float(player_reload.get("%s:%d" % [battery, p.slot], 0.0)) / maxf(0.1, _loads_in(p, Merchants.player)), 0.0, 1.0)
	return r / n if n > 0.0 else 0.0


# ------------------------------------------------------------------ how likely a ball is to strike
## d: metres to her. L: her length. across: how fast she crosses the muzzles (m/s). skill: the gunners (1 good). wave: metres of sea.
static func chance(kind: String, shot: String, d: float, L := 22.0, across := 0.0, skill := 1.0, wave := 0.0) -> float:
	var g := Guns.gun(kind)
	var s := Guns.shot(shot)
	var x := d / (float(g.range) * float(s.range))
	if x > 1.0: return 0.0
	var far := 1.0 - 0.68 * pow(clampf((x - 0.2) / 0.8, 0.0, 1.0), 1.15)                 # (good to a fifth of its range, a third as good at the end of it)
	var size := clampf(0.62 + L / 58.0, 0.75, 1.22)
	var moving := 1.0 - clampf(absf(across) * 0.018, 0.0, 0.28)
	var sea := 1.0 - clampf((wave - 0.4) * 0.07, 0.0, 0.2)
	return clampf(float(g.accuracy) * float(s.accuracy) * far * size * moving * sea * skill, 0.04, 0.96)


## The furthest any of these guns reaches with this shot.
static func reach(pieces: Array, shot: String, lots := {}, endless := true) -> float:
	var r := 0.0
	for p: Dictionary in pieces:
		var f := Guns.fires(p.kind, shot, lots, endless)
		if f != "": r = maxf(r, float(Guns.gun(p.kind).range) * float(Guns.shot(f).range))
	return r


static func _across(me: Dictionary, e: Dictionary) -> float:
	var to := (e.pos as Vector2) - (me.pos as Vector2)
	if to.length() < 1.0: return 0.0
	var v := _way_of(e) - _way_of(me)
	return absf(v.dot(to.normalized().orthogonal()))


static func _way_of(u: Dictionary) -> Vector2:
	var h := float(u.get("heading", 0.0))
	return Vector2(-sin(h), -cos(h)) * float(u.get("speed", 0.0))


static func _wave_at(p: Vector2) -> float:
	var a := World.wave_amplitudes(p.x, p.y)
	return a.x + a.y


## Which of our batteries looks this way (a direction on the water).
func side_toward(dir: Vector2) -> String:
	var me := _player_unit()
	if me.is_empty(): return ""
	if Guns.is_galley(me.type): return "bow"
	if Guns.bow_guns(me.type) > 0:
		# (Stage 2.23: whichever has the greater weight of metal to bring to bear there)
		var beam := "starboard" if dir.dot(battery_dir("starboard", me.heading)) >= 0.0 else "port"
		var bat := player_batteries()
		var most := [0.0, 0.0]
		for i in 2:
			var side: String = ["bow", beam][i]
			for p: Dictionary in bat.get(side, []):
				if bears(p.merged({"shot": Guns.fires(p.kind, shot_kind, Game.shot)}), side, me.heading, dir): most[i] += float(Guns.gun(p.kind).damage) * float(p.n)
		if most[0] + most[1] == 0.0: return "bow" if absf(battery_dir("bow", me.heading).angle_to(dir)) < PI * 0.25 else beam
		return "bow" if most[0] >= most[1] else beam
	return "starboard" if dir.dot(battery_dir("starboard", me.heading)) >= 0.0 else "port"


## What would happen if we fired this side now, looking that way: {side, pieces: [{slot, kind, n, shot, left, reach}], loaded, guns, reach, target: {} or a unit, d, chance (of one ball, over the loaded
## guns), hits, damage, bearing: Vector2, arc: Vector2, on}. The target is the ship nearest to where he looks, in the arc and in reach.
## (Stage 2.23) bearing is where he looks, held within the arcs of the guns; a piece `bears` if that line lies in its own; on: how many guns do.
func preview(side: String, look: Vector2) -> Dictionary:
	var me := _player_unit()
	var out := {"side": side, "pieces": [], "loaded": 0, "guns": 0, "reach": 0.0, "target": {}, "d": 0.0, "chance": 0.0, "hits": 0.0, "damage": 0.0, "bearing": look, "beyond": {}, "arc": Vector2.ZERO, "on": 0, "far": 0.0}
	if me.is_empty(): return out
	var ship: Node3D = me.ref
	for p: Dictionary in player_batteries().get(side, []):
		var f := Guns.fires(p.kind, shot_kind, Game.shot)
		var left := float(player_reload.get("%s:%d" % [side, p.slot], 0.0))
		var r := 0.0 if f == "" else float(Guns.gun(p.kind).range) * float(Guns.shot(f).range) * Skills.factor("range")
		out.pieces.append({"slot": p.slot, "kind": p.kind, "n": p.n, "shot": f, "left": left, "reach": r, "loads_in": _loads_in(p, ship), "look": p.look, "turn": p.turn, "bears": false})
		out.guns += int(p.n)
		out.reach = maxf(out.reach, r)
	var mid := battery_dir(side, me.heading)
	var with_shot: Array = out.pieces.filter(func(p: Dictionary) -> bool: return p.shot != "")
	out.arc = reach_of_arc(with_shot if not with_shot.is_empty() else out.pieces, side)
	var off := clampf(mid.angle_to(look), out.arc.x, out.arc.y)
	out.bearing = mid.rotated(off)
	var on: Array = []
	for p: Dictionary in with_shot:
		p.bears = bears(p, side, me.heading, out.bearing)
		if not p.bears: continue
		on.append(p)
		out.on += int(p.n)
		if float(p.left) <= 0.0: out.loaded += int(p.n)
	var far := 0.0                                          # (how far those that bear can reach)
	for p: Dictionary in on: far = maxf(far, float(p.reach))
	out.far = far
	# whom he is looking at
	var best := INF
	var beyond := INF
	for f in Merchants.fleets:
		if f.get("role", "") == "escort": continue
		if (f.ships as Array).is_empty() or absf((f.ships[0].pos as Vector2).x - me.pos.x) > 1500.0: continue
		for s in f.ships:
			if s.state == "sinking" or s.state == "port" or f.state == "port": continue
			var to := (s.pos as Vector2) - (me.pos as Vector2)
			var d := to.length()
			if d > 700.0 or not _in_arc(me, side, s.pos, on, _breadth(s.L, d)): continue
			var a := absf((out.bearing as Vector2).angle_to(to)) + d * 0.0004
			if d > far:
				if a < beyond:
					beyond = a
					out.beyond = {"ref": s, "fleet": f, "pos": s.pos, "L": s.L, "heading": s.heading, "speed": s.speed, "d": d}
			elif a < best:
				best = a
				out.target = {"ref": s, "fleet": f, "pos": s.pos, "L": s.L, "heading": s.heading, "speed": s.speed}
	if not out.target.is_empty():
		out.d = (out.target.pos as Vector2).distance_to(me.pos)
		var across := _across(me, out.target)
		var wave := _wave_at(me.pos)
		var n := 0.0
		for p: Dictionary in on:
			if float(p.left) > 0.0 or not aimed_at(p, side, me, out.target): continue
			var c := chance(p.kind, p.shot, out.d / Skills.factor("range"), out.target.L, across, _skill(me), wave)
			n += float(p.n)
			out.hits += c * float(p.n)
			out.damage += c * float(p.n) * float(Guns.gun(p.kind).damage) * float(Guns.shot(p.shot).hull) * Skills.factor("damage")
		if n > 0.0: out.chance = out.hits / n
	return out


## Has this set got that ship before its muzzles?
static func aimed_at(p: Dictionary, side: String, me: Dictionary, target: Dictionary) -> bool:
	if target.is_empty(): return true
	var to: Vector2 = (target.pos as Vector2) - (me.pos as Vector2)
	return bears(p, side, float(me.heading), to, _breadth(float(target.L), to.length()))


## How likely a ball from this side is to strike a ship of ordinary size at each of n distances out to `to` (for the picture on the water): over all its guns that have shot.
func chances_along(pieces: Array, to: float, n: int, L := 22.0) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in n:
		var d := to * (i + 0.5) / n
		var c := 0.0
		var k := 0.0
		for p: Dictionary in pieces:
			if p.shot == "": continue
			c += chance(p.kind, p.shot, d / Skills.factor("range"), L) * float(p.n)
			k += float(p.n)
		out.append(c / k if k > 0.0 else 0.0)
	return out


## Trained hands lay a gun better: our crew's own fighting worth, others' by what they are.
func _skill(me: Dictionary) -> float:
	if (me.get("ref") is Dictionary) and (me.ref as Dictionary).has("mix") and ((me.fleet as Dictionary).get("role", "") == "escort" or (me.fleet as Dictionary).has("venture")):
		return Captains.gunnery(me.ref)
	if me.get("player", false):
		return clampf(0.72 + 0.28 * float(CrewTypes.mix_factors((me.ref as Node3D).crew_mix).fight), 0.7, 1.15)
	return 0.78 if (me.fleet as Dictionary).get("role", "trade") == "trade" else 0.9


## The player fires a battery at what he looks at (`look`: a direction on the water; zero: straight out). Returns a status word:
## "fired", "loading", "no guns", "no shot", "no bearing", "boarding".
func player_fire(side: String, look := Vector2.ZERO) -> String:
	var ship: Node3D = Merchants.player
	if ship == null or not is_instance_valid(ship) or ship.wrecked or ship.docked:
		return "no guns"
	if bool(ship.get("held")):
		return "boarding"                 # (Stage 1.70) every hand is in the fight on deck: none at the guns
	var bat := player_batteries()
	if bat.is_empty(): return "no guns"
	var battery := "bow" if bat.has("bow") and not bat.has("port") else side
	var me := _player_unit()
	var pv := preview(battery, look if look != Vector2.ZERO else battery_dir(battery, me.heading))
	if pv.pieces.all(func(p: Dictionary) -> bool: return p.shot == ""): return "no shot"
	var on: Array = pv.pieces.filter(func(p: Dictionary) -> bool: return p.bears and aimed_at(p, battery, me, pv.target))
	if on.is_empty(): return "no bearing"
	var go: Array = on.filter(func(p: Dictionary) -> bool: return float(p.left) <= 0.0)
	if go.is_empty(): return "loading"
	for p: Dictionary in go:
		p.n = mini(int(p.n), int(Game.shot.get(p.shot, 0)))          # (the last of the shot goes to the first guns)
		Game.use_shot(p.shot, int(p.n))
		player_reload["%s:%d" % [battery, p.slot]] = p.loads_in
	_fire(me, battery, go.filter(func(p: Dictionary) -> bool: return int(p.n) > 0), pv.target, pv.bearing)
	return "fired"


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	for k in player_reload.keys():
		player_reload[k] = float(player_reload[k]) - delta
		if float(player_reload[k]) <= 0.0: player_reload.erase(k)
	var pl := _player_unit()
	_tend(delta, pl)
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.25
		_watch(pl)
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
						enemies.append({"ref": s, "fleet": of, "pos": s.pos, "L": s.L, "heading": s.heading, "speed": s.speed})
		if enemies.is_empty():
			continue
		for s in f.ships:
			if s.state == "sinking": continue
			if s.get("held", false): continue      # (Stage 1.70) lashed alongside in a boarding: her men are fighting, not firing
			var bat := Guns.batteries(s.type, Guns.fit_out(s))
			if bat.is_empty(): continue
			var rl: Dictionary = s.get("reload", {})
			s.reload = rl
			var me := {"ref": s, "fleet": f, "pos": s.pos, "heading": s.heading, "L": s.L, "B": s.B, "speed": s.speed, "type": s.type}
			for battery in bat:
				var ready: Array = []
				for p: Dictionary in bat[battery]:
					var key2 := "%s:%d" % [battery, p.slot]
					rl[key2] = maxf(0.0, float(rl.get(key2, _rng.randf_range(0.0, 3.0))) - delta)
					if float(rl[key2]) <= 0.0: ready.append(p)
				if ready.is_empty(): continue
				var best: Dictionary = {}
				var bd := INF
				var far := reach(ready, "") * Guns.HOLD_BACK
				for e in enemies:
					var d := (e.pos as Vector2).distance_to(s.pos)
					if d < far and d < bd and _in_arc(me, battery, e.pos, ready, _breadth(e.L, d)):
						bd = d
						best = e
				if best.is_empty(): continue
				var want := _their_shot(f, s, best, bd)
				var go: Array = []
				for p: Dictionary in ready:
					var sh := Guns.fires(p.kind, want, {}, true)
					if bd > float(Guns.gun(p.kind).range) * float(Guns.shot(sh).range) * Guns.HOLD_BACK: sh = Guns.fires(p.kind, "", {}, true)
					if bd > float(Guns.gun(p.kind).range) * float(Guns.shot(sh).range) * Guns.HOLD_BACK: continue
					if not bears(p.merged({"shot": sh}), battery, me.heading, (best.pos as Vector2) - (s.pos as Vector2), _breadth(best.L, bd)): continue
					go.append({"slot": p.slot, "kind": p.kind, "n": p.n, "shot": sh})
					# merchant crews are thin and no gunners: they load slowly
					rl["%s:%d" % [battery, p.slot]] = float(Guns.gun(p.kind).reload) * _rng.randf_range(0.95, 1.2) * (MERCHANT_RELOAD if f.get("role", "trade") == "trade" else 1.0) * float(Merchants.manning(s).reload)
				if not go.is_empty(): _fire(me, battery, go, best, (best.pos - s.pos).normalized())
	# balls in flight
	for k in range(shots.size() - 1, -1, -1):
		var sh: Dictionary = shots[k]
		sh.t = float(sh.t) + delta
		if float(sh.t) >= float(sh.T):
			shots.remove_at(k)
			_land(sh)


## What the sea's other gunners load: corsairs who mean to board cut her rigging, and close to sweep her deck; else each gun its own ball.
func _their_shot(f: Dictionary, s: Dictionary, e: Dictionary, d: float) -> String:
	if f.get("role", "") != "pirate": return ""
	var r := (int(s.get("uid", 0)) + int(Time.get_ticks_msec() / 9000)) % 5
	if d < 60.0 and f.get("boarders", false): return "hail"
	if r == 0 and float(e.get("speed", 0.0)) > 5.0: return "bar"
	return ""


# ------------------------------------------------------------------ fire, and torn canvas
func _tend(delta: float, pl: Dictionary) -> void:
	for i in range(_burning.size() - 1, -1, -1):
		var s: Dictionary = _burning[i]
		if s.state == "sinking":
			s.erase("burn")
			_burning.remove_at(i)
			continue
		if float(s.get("burn", 0.0)) > 0.0:
			s.burn = float(s.burn) - delta
			Merchants.damage_ship(s, (0.25 + float(s.max_hp) * 0.0035) * delta, "fire")
			if s.state == "sinking" and s.has("our_shot"): log_counts["burnt"] = int(log_counts.get("burnt", 0)) + 1
		elif Time.get_ticks_msec() - int(s.get("fired_on", 0)) > 20000:
			s.rig = minf(1.0, float(s.get("rig", 1.0)) + delta * RIG_MEND)
			if float(s.rig) >= 1.0:
				s.erase("rig")
				s.erase("burn")
				_burning.remove_at(i)
	if pl.is_empty(): return
	var ship: Node3D = pl.ref
	_hurt_t += delta
	if _burn > 0.0:
		_burn -= delta
		ship.apply_damage((0.25 + float(ship.max_hp) * 0.0035) * delta)
	elif float(ship.rig_state) < 1.0 and _hurt_t > 20.0:
		ship.rig_state = minf(1.0, float(ship.rig_state) + delta * RIG_MEND)


func player_burning() -> bool:
	return _burn > 0.0


## Is anybody after us, or have we fired on somebody, near enough to matter?
func _watch(pl: Dictionary) -> void:
	var near := false
	if not pl.is_empty() and not bool((pl.ref as Node3D).get("held")):
		for f in Merchants.fleets:
			var after: bool = (f.get("foes", {}) as Dictionary).has("player") or (f.get("target") is String and f.target == "player" and f.get("mode", "") in ["fight", "hunt"])
			if not after or f.state == "port": continue
			for s in f.ships:
				if s.state != "sinking" and (s.pos as Vector2).distance_to(pl.pos) < FIGHT_REACH: near = true
			if near: break
	_fight_t = FIGHT_LINGERS if near else _fight_t - 0.25
	if pl.is_empty(): _fight_t = 0.0
	var on := _fight_t > 0.0
	if on != in_fight:
		in_fight = on
		fight.emit(on)


func _player_unit() -> Dictionary:
	var ship: Node3D = Merchants.player
	if ship == null or not is_instance_valid(ship) or ship.wrecked or ship.docked:
		return {}
	return {"ref": ship, "fleet": {}, "pos": Vector2(ship.position.x, ship.position.z), "heading": ship.heading,
		"L": ship.length, "B": ship.beam, "speed": absf(ship.speed), "type": ship.type_id, "player": true}


func _in_arc(me: Dictionary, battery: String, at: Vector2, pieces: Array, give := 0.0) -> bool:
	var to := (at - (me.pos as Vector2))
	if to.length() < 1.0:
		return false
	for p: Dictionary in pieces: if bears(p, battery, float(me.heading), to, give): return true
	return false


## One battery fires: one ball per gun of `pieces` ({kind, n, shot}) at `target` (a unit dict, or empty to fire down the bearing).
func _fire(me: Dictionary, battery: String, pieces: Array, target: Dictionary, bearing: Vector2) -> void:
	var heading := float(me.heading)
	var fwd := Vector2(-sin(heading), -cos(heading))
	var dir := battery_dir(battery, heading)
	var pos: Vector2 = me.pos
	var L := float(me.L)
	var B := float(me.B)
	var by_player: bool = me.get("player", false)
	var muzzles := PackedVector3Array()
	var deck := 1.4 + B * 0.12
	var guns := 0
	for p: Dictionary in pieces: guns += int(p.n)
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
	# (Stage 1.94) a ship whose guns are to be seen fires from their mouths, and they run back
	var aboard := ShipGuns.of("player" if by_player else int((me.ref as Dictionary).get("uid", -1)))
	if aboard:
		var q := 0
		for p: Dictionary in pieces:
			for k in int(p.n):
				var at := aboard.muzzle(battery, int(p.slot), k)
				if at.is_finite(): muzzles[q] = at
				q += 1
			if int(p.n) > 0: aboard.kick(battery, int(p.slot), float(player_reload.get("%s:%d" % [battery, p.slot], 9.0)) if by_player else float(((me.ref as Dictionary).get("reload", {}) as Dictionary).get("%s:%d" % [battery, p.slot], 9.0)))
	fired.emit(muzzles, Vector3(dir.x, 0, dir.y), by_player)
	log_counts.fired = int(log_counts.get("fired", 0)) + guns
	var shooter_key = "player" if by_player else int((me.fleet as Dictionary).get("id", -1))
	var across := _across(me, target) if not target.is_empty() else 0.0
	var wave := _wave_at(pos)
	var g := -1
	for p: Dictionary in pieces:
		var G := Guns.gun(p.kind)
		var S := Guns.shot(p.shot)
		var by := Skills.factor("range") if by_player else 1.0                     # (Stage 2.39)
		var far := float(G.range) * float(S.range) * by
		var n := int(p.n)
		var d0 := (target.pos as Vector2).distance_to(pos) if not target.is_empty() else INF
		var c := chance(p.kind, p.shot, d0 / by, float(target.L), across, _skill(me), wave) if d0 <= far else 0.0
		# (that share of them, no more and no less: only the odd one is left to luck)
		var good := clampi(int(floor(c * n + _rng.randf())), 0, n)
		var strikes: Array = []
		for k in n: strikes.append(k < good)
		for k in range(n - 1, 0, -1):
			var j := _rng.randi_range(0, k)
			var x = strikes[k]; strikes[k] = strikes[j]; strikes[j] = x
		for k in n:
			g += 1
			var from := muzzles[g]
			var sh := {"t": -_rng.randf_range(0.0, 0.35), "from": from, "by_player": by_player, "shooter": shooter_key, "kind": p.kind, "shot": p.shot,
				"shooter_name": "" if by_player else Merchants.short_name(me.fleet)}
			if target.is_empty() or d0 > far:
				var to2 := Vector2(from.x, from.z) + bearing.rotated(_rng.randf_range(-0.03, 0.03)) * far * _rng.randf_range(0.93, 1.0)
				sh.merge({"hit": false, "to": Vector3(to2.x, 0, to2.y), "target": null})
			else:
				var tpos: Vector2 = target.pos
				var miss := Vector2.ZERO
				if not strikes[k]:
					# over her, or short, or past one end of her
					miss = bearing * _rng.randf_range(-0.09, 0.14) * d0 + bearing.orthogonal() * _rng.randf_range(-0.05, 0.05) * d0
					if miss.length() < float(target.L) * 0.5 + 3.0: miss = miss.normalized() * (float(target.L) * 0.5 + _rng.randf_range(3.0, 10.0))
				sh.merge({"hit": strikes[k], "target": target.ref, "target_fleet": target.fleet, "miss": miss,
					"to": Vector3(tpos.x + miss.x, 0, tpos.y + miss.y), "local": _rng.randf_range(-0.35, 0.35)})
			sh.T = (Vector2(from.x, from.z).distance_to(Vector2(sh.to.x, sh.to.z))) / BALL_SPEED
			shots.append(sh)
			ball.emit(from, sh.to, float(sh.T) - float(sh.t), float(G.lb), float(S.burn) > 0.0)


func _land(sh: Dictionary) -> void:
	var tref = sh.target
	var at: Vector3 = sh.to
	if not sh.hit or tref == null:
		landed.emit(Vector3(at.x, 0.0, at.z), false, false, 0.0)
		log_counts.misses = int(log_counts.get("misses", 0)) + 1
		_provoke(sh)
		return
	var S := Guns.shot(sh.shot)
	var weight: float = float(Guns.gun(sh.kind).damage) * _rng.randf_range(0.85, 1.15)
	if sh.by_player: weight *= Skills.factor("damage")
	var dmg: float = weight * float(S.hull)
	log_counts.hits = int(log_counts.get("hits", 0)) + 1
	if tref is Dictionary:
		var s: Dictionary = tref
		if s.state == "sinking":
			landed.emit(Vector3(at.x, 0.0, at.z), false, false, 0.0)
			return
		var fwd := Vector2(-sin(s.heading), -cos(s.heading))
		var p := (s.pos as Vector2) + fwd * float(sh.local) * float(s.L)
		if sh.by_player or _ours(sh.shooter): s.our_shot = Time.get_ticks_msec()          # (whose doing it was, should she sink: Quests)
		s.fired_on = Time.get_ticks_msec()
		var torn := weight * float(S.rig) * float(s.get("tear", 1.0)) / (float(s.max_hp) * 0.55)
		var men := _men(weight * float(S.crew) * 0.45)
		if men > 0:
			if not s.has("mix"): s.mix = CrewTypes.make_mix(int(s.get("crew", float(World.ships[s.type].crew_max) * 0.6)), "patrol", _rng)
			men = mini(men, CrewTypes.count(s.mix))
			s.mix = CrewTypes.trim(s.mix, men)
			s.crew = CrewTypes.count(s.mix)
			s.erase("_eff")
		s.rig = maxf(RIG_LEAST, float(s.get("rig", 1.0)) - torn)
		if float(S.burn) > 0.0: s.burn = minf(45.0, maxf(0.0, float(s.get("burn", 0.0))) + float(S.burn))
		if not _burning.any(func(o: Dictionary) -> bool: return is_same(o, s)): _burning.append(s)
		Merchants.damage_ship(s, dmg, "gunfire")
		landed.emit(Vector3(p.x, 1.2, p.y), true, false, dmg)
		struck.emit(Vector3(p.x, 1.2, p.y), dmg, men, torn, false, sh.by_player)
	elif is_instance_valid(tref):
		var shp: Node3D = tref
		var fwd3: Vector3 = shp.forward()
		var p3: Vector3 = shp.position + fwd3 * float(sh.local) * float(shp.length)
		_hurt_t = 0.0
		var torn := weight * float(S.rig) * float(shp.stats.get("tear", 1.0)) / (float(shp.max_hp) * 0.55)
		shp.rig_state = maxf(RIG_LEAST, float(shp.rig_state) - torn)
		if float(S.burn) > 0.0: _burn = minf(45.0, maxf(0.0, _burn) + float(S.burn))
		var men := mini(_men(weight * float(S.crew) * 0.45), maxi(0, int(shp.crew_count) - 1))
		if men > 0: men = mini(Officers.lost(men), maxi(0, int(shp.crew_count) - 1))            # (Stage 2.38: some of them the surgeon saves)
		if men > 0: shp.set_crew_mix(CrewTypes.trim(shp.crew_mix, men))
		landed.emit(Vector3(p3.x, 1.2, p3.z), true, true, dmg)
		struck.emit(Vector3(p3.x, 1.2, p3.z), dmg, men, torn, true, false)
		player_hit.emit(dmg, String(sh.shooter_name))
		shp.apply_damage(dmg)
	_provoke(sh)


## Stage 2.39: a ball from one of the captain's other ships.
func _ours(shooter) -> bool:
	if shooter is String: return shooter == "player"
	var f := Merchants.fleet_by_id(int(shooter))
	return not f.is_empty() and (f.role == "escort" or f.has("venture"))


## So many men, the odd part of one left to luck.
func _men(x: float) -> int:
	return int(floor(x + _rng.randf()))


## Being fired on makes the shooter a foe of the fleet aimed at.
func _provoke(sh: Dictionary) -> void:
	var tf = sh.get("target_fleet", null)
	if tf is Dictionary and not (tf as Dictionary).is_empty():
		var foes: Dictionary = tf.get("foes", {})
		tf.foes = foes
		foes[sh.shooter] = maxf(float(foes.get(sh.shooter, 0.0)), FOE_MEMORY)
		if _ours(sh.shooter): Renown.attacked(tf, sh.target if sh.target is Dictionary else {}, "fired")
		if sh.shooter is String and sh.shooter == "player":
			Merchants.provoked_by_player(tf)
