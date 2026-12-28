class_name MateTactics
extends RefCounted
## Stage 2.44: what the officer at the helm does when an enemy comes for her and the captain is about the ship. A trader or a courier runs. An adventurer or a ship of war first weighs the enemy
## (Merchants.power_of, as the corsairs weigh their prey): from one a good deal stronger she runs too. With one of about her own strength or weaker he fights: with guns that reach and shot
## enough he stands off as far as his guns are still good and gives them the broadside; with short guns, little shot or none he lays her alongside, if our hands are the better, and
## boards; and if they are not, he runs after all. The captain has only to walk to the helm to take it all back.
## He has nothing but what the captain has: helm, sails, oars (Helmsman steers her), Combat.player_fire(), and boarding.

signal told(text: String)

const REACH := 750.0                    # metres within which an enemy is his affair
const RUNNERS := ["cargo", "courier"]
const MATCH := 1.2                      # up to this much stronger than we are is "about our match"
const TOO_MUCH := 1.9                   # already in a fight, he breaks it off only at this
const LOW := 150.0                      # metres: guns that reach no further are for close quarters
const ROUNDS := 4.0                     # broadsides there must be shot for, to call it a gun fight
const BOLDER := 1.05                    # our hands against theirs, before he boards
const WEIGH := 4.0                      # seconds from one weighing of it to the next

var ship: Ship
var mode := ""                          # "", "run", "guns", "board"
var why := ""                           # (as he says it)
var foe := {}                           # the ship he has his eye on (a Merchants ship), and her fleet
var foe_fleet := {}
var fired := 0                          # broadsides (tests)
var _enemies: Array = []                # [fleet, ship]
var _w := 0.0
var _side := 0.0


## The fleets that are after us, or that we have a fight with, near enough to matter.
func look() -> bool:
	_enemies.clear()
	var pos := _pos()
	var near := INF
	foe = {}
	for f: Dictionary in Merchants.fleets:
		if f.get("role", "") == "escort" or f.state == "port": continue
		var after: bool = (f.get("foes", {}) as Dictionary).has("player") or (f.get("target") is String and f.target == "player" and f.get("mode", "") in ["fight", "hunt"])
		if not after: continue
		for s: Dictionary in f.ships:
			if s.state == "sinking" or s.state == "port": continue
			var d := (s.pos as Vector2).distance_to(pos)
			if d > REACH: continue
			_enemies.append([f, s])
			if d < near:
				near = d
				foe = s
				foe_fleet = f
	if _enemies.is_empty():
		mode = ""
		_w = 0.0
	return not _enemies.is_empty()


func _pos() -> Vector2: return Vector2(ship.position.x, ship.position.z)


## Theirs against ours: over 1, they are the stronger.
func odds() -> float:
	var them: Array = []
	var seen := {}
	for e: Array in _enemies:
		if seen.has(e[0].id): continue
		seen[e[0].id] = true
		them.append_array(Merchants._units_of_fleet(e[0]))
	var us: Array = Merchants._player_units()
	var f := Fleet.escort()
	if not f.is_empty(): us.append_array(Merchants._units_of_fleet(f).filter(func(u: Dictionary) -> bool: return (u.pos as Vector2).distance_to(_pos()) < REACH))
	return Merchants.power_of(them) / maxf(0.01, Merchants.power_of(us))


## Our guns as they are now: {reach: metres, rounds: broadsides there is shot for}.
func guns() -> Dictionary:
	var bat: Dictionary = Combat.player_batteries()
	var reach := 0.0
	var need := {}
	for side: String in bat:
		if side == "starboard": continue                              # (the same again as to port; he fires one side at a time)
		for p: Dictionary in bat[side]:
			var k := Guns.fires(p.kind, Combat.shot_kind, Game.shot)
			if k == "": continue
			reach = maxf(reach, float(Guns.gun(p.kind).range) * float(Guns.shot(k).range) * Skills.factor("range"))
			need[k] = int(need.get(k, 0)) + int(p.n)
	var rounds := INF if not need.is_empty() else 0.0
	for k: String in need: rounds = minf(rounds, float(Game.shot.get(k, 0)) / float(need[k]))
	return {"reach": reach, "rounds": rounds}


## Our crew hand to hand against that of the ship he would board.
func hands() -> float:
	if foe.is_empty(): return 0.0
	var theirs := float(CrewTypes.melee_stats(foe.mix).strength) if foe.has("mix") else float(foe.get("crew", float(World.ships[foe.type].crew_max) * 0.6)) * 1.0
	return float(CrewTypes.melee_stats(Game.crew_mix).strength) / maxf(0.01, theirs)


## What he makes of it: [mode, why].
func weigh() -> Array:
	var cls := String(World.ships[ship.type_id].get("class", "adventure"))
	if cls in RUNNERS: return ["run", "She's built to carry, not to fight." if cls == "cargo" else "We've the legs of them, and nothing to gain."]
	var r := odds()
	if r > (TOO_MUCH if mode in ["guns", "board"] else MATCH): return ["run", "They're too strong for us."]
	if ship.hp < ship.max_hp * 0.3: return ["run", "She can't take much more of this."]
	var g := guns()
	if float(g.reach) > LOW and float(g.rounds) >= (1.0 if mode == "guns" else ROUNDS): return ["guns", "We're a match for them." if r > 0.8 else "They're the weaker."]
	if hands() >= (BOLDER if mode != "board" else 0.8): return ["board", "No guns to speak of, but our lads are the better." if float(g.reach) <= 0.0 else ("Our guns don't reach far enough to stand off." if float(g.reach) <= LOW else "We've too little shot left to stand off.")]
	return ["run", "No guns to keep them off with, and too few hands to board."]


## Four times a second, with an enemy about: the heading he wants, how much sail, and whether he should look out for them as for any other ship ([heading, sail 0-3, keep clear, oars]).
func orders(delta: float) -> Array:
	_w -= delta
	if _w <= 0.0 or mode == "":
		_w = WEIGH
		var was := mode
		var o := weigh()
		mode = o[0]
		why = o[1]
		if mode != was:
			told.emit({"run": "“%s I'm running for it, Captain! All sail!”", "guns": "“%s I'll stand off and give them the guns!”", "board": "“%s I'll lay her alongside. Stand by to board!”"}[mode] % why)
	var pos := _pos()
	var fp: Vector2 = foe.pos
	var to := fp - pos
	var d := maxf(1.0, to.length())
	var at := atan2(-to.x, -to.y)
	if mode != "board": _shoot(to)
	match mode:
		"run":
			var away := Vector2.ZERO
			for e: Array in _enemies:
				var off: Vector2 = pos - (e[1].pos as Vector2)
				away += off.normalized() / maxf(40.0, off.length())
			# to a harbour whose patrols will have something to say, if there is one near and they are not between us and it
			var n: Array = Regions.nearest_port(pos)
			if not n.is_empty() and float(n[1]) < 3000.0 and float(n[1]) > 150.0:
				var home := (Merchants.roads(n[0]) - pos).normalized()
				if home.dot(away.normalized()) > -0.2: away = away.normalized() + home * 0.8
			return [atan2(-away.x, -away.y), 3, true, true]
		"guns":
			var bat: Dictionary = Combat.player_batteries()
			var ours := float(guns().reach)
			var theirs := Combat.reach(Guns.sets(Guns.fit_out(foe)), "")
			var want := clampf(ours * 0.55, 45.0, 160.0)                     # (close enough to hit, not so close as to be boarded)
			if theirs > 0.0 and theirs + 12.0 < ours * 0.8: want = maxf(want, theirs + 12.0)          # (beyond theirs, if ours will still serve)
			if d > want * 1.7: return [at, 3, true, true]
			if bat.has("bow") and not bat.has("port"):                       # a galley points her guns at them, and backs off no further than she must
				return [at, 0 if d < want else 2, true, d > want]
			# broadside on, on whichever side she is already; edging in or out
			var off := angle_difference(ship.heading, at)
			if _side == 0.0 or absf(off) > 0.5 and absf(off) < 2.6: _side = signf(off) if off != 0.0 else 1.0
			var edge := clampf((d - want) / want, -0.6, 0.8) * 0.9
			return [wrapf(at - _side * (PI * 0.5 - edge), -PI, PI), 2 if ship.speed > 5.0 or ship.sail > 2 else 3, true, false]
		_:
			var fh := float(foe.heading)
			var fwd := Vector2(-sin(fh), -cos(fh))
			var perp := Vector2(-fwd.y, fwd.x)
			var sgn := 1.0 if (-to).dot(perp) >= 0.0 else -1.0
			var beam := (float(foe.B) + ship.beam) * 0.5
			var v := fwd * float(foe.speed)
			var spot := fp + perp * sgn * (beam + 2.5)
			if d > 70.0 + ship.length:
				_shoot(to)
				var lead := clampf(d / maxf(ship.speed, 4.0), 0.0, 30.0)
				var aim := spot + v * lead * 0.6 - pos
				return [atan2(-aim.x, -aim.y), 3, false, true]
			# the last of it: slowly, and side by side
			var gap := d - beam
			var s := spot + v * 2.0 - pos
			var h := atan2(-s.x, -s.y)
			if s.length() < 14.0: h = fh if absf(angle_difference(ship.heading, fh)) < PI * 0.5 else wrapf(fh + PI, -PI, PI)
			var fast := float(foe.speed) + clampf(gap * 0.12, 1.2, 6.0)
			return [h, 0 if ship.speed > fast + 0.8 else (1 if ship.speed > fast - 1.5 else 2), false, ship.speed < fast - 1.0]


## Whichever side bears, once enough of it is loaded and the shot is worth its powder.
func _shoot(to: Vector2) -> void:
	if ship.held: return
	var bat: Dictionary = Combat.player_batteries()
	for side: String in bat:
		var e: Dictionary = foe
		var best := INF
		for x: Array in _enemies:                                    # the nearest that lies before these guns
			var off: Vector2 = (x[1].pos as Vector2) - _pos()
			if absf(Combat.battery_dir(side, ship.heading).angle_to(off)) < 0.8 and off.length() < best:
				best = off.length()
				e = x[1]
		if best == INF: continue
		var dir: Vector2 = (e.pos as Vector2) - _pos()
		var p := Combat.preview(side, dir)
		if p.target.is_empty() or not _enemies.any(func(x: Array) -> bool: return is_same(x[1], p.target.ref)): continue      # (never into somebody who has nothing to do with it)
		if int(p.on) <= 0 or float(p.loaded) < float(p.on) * 0.6 or float(p.chance) < 0.28: continue
		if Combat.player_fire(side, dir) == "fired": fired += 1
