class_name Muster
extends Node3D
## Stage 2.14: to quarters. While a ship is in action more of her people are on deck: the handful who work her in quiet weather go to their battle stations, and some of
## those below (SHARE of them, never more than MOST; since Stage 2.16: at first it was all of them, and too many) come up, run to a place of their own and stand to: behind the
## guns first, then along the rails, and beside the oarsmen on a galley's benches. When it is over they go below again.
##
## The sailors and the first few of these (RIGS on the player's own ship) are whole people, with work to do: scripts/battle_stations.gd. The others are plain figures, each one
## mesh (CharacterRig.far_mesh), all of a kind drawn together, who move a little by themselves (shaders/crowd_many.gdshader). Nobody stands in anybody else, off the deck, or in
## the helmsman's way, or where a gun runs back.

const SHARE := 0.4
const MOST := 80
const RIGS := 20                    # whole people who come up on the player's ship at most, with the sailors and rowers no more than CROWD in all, but FEW at least
const CROWD := 38
const FEW := 10
const OTHERS := 4                   # .. and on anybody else's
const A_FRAME := 3
const RUN := 2.6                    # m/s
const GAPS := [0.95, 0.78, 0.68, 0.60, 0.54, 0.48]          # how far apart they stand: as far as the deck allows
const KINDS := 9
const SHADER := preload("res://shaders/crowd_many.gdshader")

static var _figures := {}           # region -> [{mesh, hip}], for everybody
static var _spots := {}             # ship, guns and how many -> places()
static var _mat: ShaderMaterial

var crew: Node3D                    # scripts/crew.gd
var region := "iberia"
var whole := false                  # the player's ship: the first of them are whole people
var called := false
var men: Array = []                 # {at, y, yaw, sit, kind, i, path, p, u, state}: the plain ones
var _lots: Array = []               # MultiMesh of each kind (standing, then sitting)
var _want := -1
var _pulling := false
var _coming: Array = []           # the posts of those not made yet
var _reach := PackedByteArray()       # where they can get to from the companionways (DeckSpace.within_reach)
var _still := false                 # everybody in his place: nothing to do
var _rng := RandomNumberGenerator.new()
var posts: Array = []               # the battle stations (BattleStations.posts) of the whole people
var _posted := false


## To quarters, or below again.
func call_up(on: bool) -> void:
	if on == called: return
	called = on
	_want = -1
	_posted = false
	_sorted = false
	_to_man = []
	_left = []


## How many of those below come up in a fight.
func _number() -> int:
	if crew.hands <= 0: return 0
	var n: int = int(crew.hands) - 1 - (crew.aloft.count() if crew.aloft else 0)                       # (the captain is always there)
	for m: Dictionary in crew.sailors + crew.rowers:
		if m.get("aboard", true) and not m.has("extra") and not m.get("ghost", false): n -= 1
	return 0 if n <= 0 else clampi(ceili(n * SHARE), mini(n, 5), MOST)


# ---- Stage 2.25: made ready beforehand
var _kept_posts: Array = []
var _kept_for := ""

## The posts for `own` sailors and those who come up to them: as worked out before, if nothing about her deck has changed since. True if they had to be worked out now.
func _find_posts(own: int, n: int) -> bool:
	var guns := ShipGuns.on(crew.get_parent())
	var k := "%s|%s|%d|%d|%d" % [crew.ship.get("type_id"), guns.layout() if guns else "", own, _rigs(n, own), crew.rowers.size()]
	var new_ := k != _kept_for
	if new_:
		_kept_for = k
		_reach = PackedByteArray()
		_kept_posts = BattleStations.posts(crew, own + _rigs(n, own), whole) if own + n > 0 else []
	posts = _kept_posts.map(func(q: Dictionary) -> Dictionary: return q.duplicate())
	return new_


## In quiet weather, a step at a time (scripts/crew.gd: stand_by): what the men look like, where everybody goes, and the whole people who are to come up, dressed and waiting
## below. All of it at the moment the drum beat to quarters stopped the game for a third of a second on the Santisima Trinidad. True when there is nothing left to do.
func stand_by() -> bool:
	if called or not crew.extra.is_empty(): return false
	if not _figures.has(region): _figures[region] = []
	if _figures[region].size() < KINDS * 2:
		_bake(region, _figures[region].size() / 2)
		return false
	if _lots.is_empty():
		_make_lots()
		return false
	var own := _own().size()
	var n := _number()
	if own + n <= 0: return true
	if _any_for == "":
		anywhere()
		return false
	if _find_posts(own, n): return false
	if crew.aloft and _clear_for != _kept_for:
		clear_places()
		return false
	if n <= 0: return true
	if not _worked_out(crew, n): return false
	return crew.dress_spare(posts.slice(own, own + _rigs(n, own)))


func _process(delta: float) -> void:
	var n := _number() if called else 0
	visible = float(crew.manning) > 0.0            # (while boarders fight on deck, they are the crew: scripts/boarding.gd)
	if not _coming.is_empty():                     # (Stage 2.20: whole people take a while to make: a few in every frame)
		if n < _want or crew.extra.size() >= _coming.size(): _coming = []
		else: crew.more_extra(_coming, doors(), A_FRAME if crew.spare.size() > 0 else 1)
	if n != _want:
		# (what they look like, made up one kind a frame, the first time men of that region are wanted)
		if not _figures.has(region): _figures[region] = []
		if n > 0 and _figures[region].size() < KINDS * 2:
			_bake(region, _figures[region].size() / 2)
			return
		if called and not _posted:
			_posted = true
			if _find_posts(_own().size(), n): return
		if n > 0 and not _worked_out(crew, n): return
		if called and not _sorted and not _send_own(): return
		_muster(n)
	_move(delta)


var _sorted := false
var _to_man: Array = []
var _left: Array = []

## The sailors take the first of the posts, each the one who is nearest: two posts in a frame (Stage 2.25). True when that is done.
func _send_own() -> bool:
	if _left.is_empty() and _to_man.is_empty():
		_left = posts.duplicate()
		_to_man = posts.slice(0, _own().size())
	var own := _own().filter(func(m: Dictionary) -> bool: return not m.has("fight"))
	for i in 2:
		if _to_man.is_empty(): break
		var p: Dictionary = _to_man.pop_front()
		var fit: String = Clothing.AT_QUARTERS.get(p.job, "sailor")          # (Stage 2.22: the gunner to the gun, if he hasn't far to go)
		var far := func(m: Dictionary) -> float: return (m.bp as Vector2).distance_to(p.at) + (0.0 if m.look.get("trade", "") == fit else 11.0)
		own.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return far.call(a) < far.call(b))
		for m: Dictionary in own:
			if crew.space.way(m.bp, p.at, [], crew._benches + crew._helm).is_empty(): continue
			own.erase(m)
			crew.man_post(m, p)
			_left = _left.filter(func(q: Dictionary) -> bool: return not is_same(q, p))
			break
	_sorted = _to_man.is_empty()
	return _sorted


func _muster(n: int) -> void:
	var had := _want
	_want = n
	_still = false
	if not called or int(crew.hands) == 0:
		for m: Dictionary in men: m.state = "down"
		_coming = []
		crew.dismiss_extra()
		return
	if n < had:                                   # men lost: nobody else has to move
		while men.size() + crew.extra.size() > n:
			if not men.is_empty(): men.pop_back()
			else: crew._lose(crew.extra.back())
		return
	var left: Array = _left if _sorted else posts.slice(_own().size())
	left = left.slice(0, n)
	crew.call_extra(left, doors(), A_FRAME if crew.spare.size() > 0 else 1)
	_coming = left if crew.extra.size() < left.size() else []
	var spots := places(crew, n - left.size())
	if _lots.is_empty(): _make_lots()
	# those already up keep their places if there are enough of them; men lost are missing from the end of the line
	while men.size() > spots.size(): men.pop_back()
	var d := doors()
	for i in spots.size():
		var s: Dictionary = spots[i]
		if i < men.size():
			men[i].state = "up"
			men[i].home = false
			men[i].path = null
			if (men[i].at as Vector2) != (s.at as Vector2):
				men[i].merge({"at": s.at, "yaw": s.yaw, "sit": s.sit, "path": null}, true)
			continue
		var from: Vector2 = d[0]
		for q: Vector2 in d:
			if q.distance_squared_to(s.at) < from.distance_squared_to(s.at): from = q
		var kind := _rng.randi() % KINDS
		if s.get("low", false) and kind % 3 == 1: kind += 1            # (no room for a pike there)
		men.append({"at": s.at, "yaw": s.yaw, "sit": s.sit, "kind": kind, "path": null, "p": from, "from": from, "u": _rng.randf() * 9.0, "face": 0.0, "state": "up", "out": false, "gun": _by_gun(s), "size": _rng.randf_range(0.94, 1.05), "wait": 0.0})
	_queue()


## The sailors who have nothing to do with the ship herself in a fight: the men at the halyards and the lookout stay where they are.
func _own() -> Array:
	return crew.sailors.filter(func(m: Dictionary) -> bool: return m.get("aboard", true) and not m.has("extra") and not keeps(crew, m.next_station if m.get("mode", "") == "walk" else m.station))


const KEEP := ["haul", "lookout"]

## Does whoever has this task keep to it in a fight? (Stage 2.28: not a lookout where a gun is worked: the great galley's stood between the gunners of
## her bow guns, who squeezed him out. He takes a place like the others.)
static func keeps(c: Node3D, st: Dictionary) -> bool:
	if not st.job in KEEP: return false
	if st.job != "lookout": return true
	var guns := ShipGuns.on(c.get_parent())
	if guns == null: return true
	for g: Dictionary in guns.on_deck:
		var q: Vector3 = (g.rest as Transform3D).affine_inverse() * Vector3(st.a.x, (g.rest as Transform3D).origin.y, st.a.y)
		if absf(q.x) < float(g.half) + 0.62 and q.z > -0.3 and q.z < float(g.back) + float(g.run) + 0.75: return false
	return true


func _rigs(n: int, own: int) -> int:
	return mini(n, clampi(CROWD - (mini(crew.rowers.size(), Oarsmen.WHOLE) if crew.rowers.size() >= 30 else int(crew.rowers.size())) - own, FEW, RIGS) if whole else OTHERS)


## Can those who come up get there?
func can_reach(p: Vector2) -> bool:
	var sp: DeckSpace = crew.space
	if _reach.is_empty() or _reach.size() != sp.nx * sp.nz: _reach = sp.within_reach(doors(), crew._benches + crew._helm)
	var c := sp.cell_of(sp.nearest(p))
	return sp.at_cell(c) > 0 and _reach[c.y * sp.nx + c.x] == 1


var _any: Array = []
var _any_for := ""

## (Stage 2.25: worked out once for as long as her guns stay as they are, not again for every man who asks.)
func anywhere() -> Array:
	var guns := ShipGuns.on(crew.get_parent())
	var k := "%s %d %d" % [guns.layout() if guns else "", crew.rowers.size(), crew.stations.filter(func(s: Dictionary) -> bool: return s.job != "arms").size()]
	if k != _any_for:
		_any_for = k
		var was: Array = posts
		posts = []
		_any = _stand(crew, 0.7, guns, [], false)
		posts = was
	return _any.duplicate()


var _clear: Array = []
var _clear_for := ""

## Those of them where he is in no gun crew's way (for the topmen: scripts/aloft.gd).
func clear_places() -> Array:
	if _clear_for != _kept_for:
		_clear_for = _kept_for
		var guns := ShipGuns.on(crew.get_parent())
		_clear = anywhere().filter(func(s: Dictionary) -> bool: return not BattleStations._in_the_way(guns, posts, s.at))
	return _clear


## Along the rails, for BattleStations: where a man may stand at the ship's side, from bow to stern.
func rail_places() -> Array:
	var out: Array = anywhere().filter(func(s: Dictionary) -> bool: return float(s.rail) < 0.75 and not s.low)
	var mid: float = crew.space.z0 + (crew.space.nz - 1) * crew.space.cell * 0.5
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return absf(a.at.y - mid) + 3.0 * absf(sin(a.at.y * 2.1)) < absf(b.at.y - mid) + 3.0 * absf(sin(b.at.y * 2.1)))
	return out


## They come up as fast as the companionways let them: all of them in a dozen seconds or so.
func _queue() -> void:
	var k := 0
	for m: Dictionary in men:
		if m.out: continue
		m.wait = k * clampf(12.0 / maxf(1.0, men.size()), 0.03, 0.5)
		k += 1


## The gun he stands behind, if he does: he lends a hand when she is heaved out.
func _by_gun(s: Dictionary) -> Dictionary:
	var guns := ShipGuns.on(crew.get_parent())
	if guns == null or s.sit: return {}
	for g: Dictionary in guns._guns:
		if g.below or g.swivel: continue
		var q: Vector3 = (g.rest as Transform3D).affine_inverse() * Vector3(s.at.x, (g.rest as Transform3D).origin.y, s.at.y)
		if absf(q.x) < float(g.half) + 0.5 and q.z > 0.0 and q.z < float(g.back) + float(g.run) + 1.3:
			s.yaw = BattleStations._yaw(-(g.rest as Transform3D).basis.z)
			return g
	return {}


## What he does where he stands (crowd_many.gdshader): 1 heaving at a gun, 2 now and then shaking his sword, 3 ducking behind the rail.
static func _act(m: Dictionary) -> int:
	if m.sit: return 0
	if not (m.gun as Dictionary).is_empty() and ShipGuns.heave(ShipGuns.drill(m.gun)) > 0.0: return 1
	return [2, 0, 3][int(m.kind) % 3]


## Those of them who are in their places, as bodies (scripts/body_space.gd), for whoever has to pass between them (Crew._hurry).
func standing() -> Array:
	var out: Array = []
	for m: Dictionary in men:
		if not m.out or m.state != "up" or not m.path is Array or not (m.path as Array).is_empty(): continue
		m.bp = m.p
		m.br = 0.2
		m.bw = 0.0
		out.append(m)
	return out


## Where they come up from below: three places down the middle of her deck.
func doors() -> Array:
	var sp: DeckSpace = crew.space
	var L := (sp.nz - 1) * sp.cell
	var out: Array = []
	for f: float in [0.3, 0.52, 0.72]:
		var p := sp.nearest(Vector2(0.0, sp.z0 + L * f), 2, L)
		if sp.at(p) > 0: out.append(p)
	return out if not out.is_empty() else [Vector2.ZERO]


func _move(delta: float) -> void:
	if men.is_empty() and not _still:
		for l: MultiMesh in _lots: l.visible_instance_count = 0
		_still = true
	if _still:
		var pulling: bool = crew.oarsmen != null and bool(crew.ship.get("rowing"))
		if pulling or _pulling:                      # (Stage 2.20: those on the benches lend a hand at the oar)
			for m: Dictionary in men:
				if not m.sit or not m.has("lot"): continue
				var was: Color = (m.lot as MultiMesh).get_instance_custom_data(m.i)
				(m.lot as MultiMesh).set_instance_custom_data(m.i, Color(crew._row_phase, Oarsmen.PULL if pulling else 0.0, was.b, was.a))
			_pulling = pulling
		for m: Dictionary in men:                    # (only those by a gun have anything new to do)
			if (m.gun as Dictionary).is_empty() or not m.has("lot"): continue
			var a := _act(m)
			if a == int(m.act): continue
			m.act = a
			var was: Color = (m.lot as MultiMesh).get_instance_custom_data(m.i)
			(m.lot as MultiMesh).set_instance_custom_data(m.i, Color(was.r, -float(a), was.b, was.a))
		return
	_still = true
	var used: Array = []
	for l: MultiMesh in _lots: used.append(0)
	var paths := 2                        # (ways worked out in one frame)
	var gone := true
	var sp: DeckSpace = crew.space
	for m: Dictionary in men:
		var going := false
		if m.state == "up":
			gone = false
			m.wait = float(m.wait) - delta
			if float(m.wait) > 0.0 and not m.out:
				_still = false
				continue
			if m.path == null:
				if paths == 0:
					_still = false
					if not m.out: continue
				else:
					paths -= 1
					m.path = sp.way(m.p, m.at)
					m.path = m.path + [m.at]
			m.out = true
			if m.path != null and not (m.path as Array).is_empty():
				going = true
				_step(m, delta)
		elif m.out:
			gone = false
			if not m.get("home", false):
				m.home = true
				m.path = null
			if m.path == null and paths > 0:
				paths -= 1
				m.path = sp.way(m.p, m.from)
				if (m.path as Array).is_empty(): m.path = [m.from]
			if m.path != null:
				going = true
				_step(m, delta)
				if (m.path as Array).is_empty(): m.out = false
		if m.state != "up" or not m.out or going or m.path == null: _still = false
		if not m.out: continue
		var seated: bool = m.sit and not going and m.state == "up"
		var face: float = m.face if going else float(m.yaw)
		m.turn = lerp_angle(float(m.get("turn", face)), face, minf(1.0, delta * 7.0))
		var p: Vector2 = m.p
		var y := sp.height(p, crew.deck_height(p.y))
		var kind: int = int(m.kind) * 2 + (1 if seated else 0)
		var lot: MultiMesh = _lots[kind]
		var i: int = used[kind]
		if i >= lot.instance_count: continue
		used[kind] = i + 1
		lot.set_instance_transform(i, Transform3D(Basis(Vector3.UP, m.turn).scaled(Vector3.ONE * float(m.size)), Vector3(p.x, y, p.y)))
		m.run = move_toward(float(m.get("run", 0.0)), 1.0 if going else 0.0, delta * 5.0)
		if float(m.run) > 0.0 or absf(angle_difference(float(m.turn), face)) > 0.01: _still = false
		m.lot = lot
		m.i = i
		m.act = _act(m)
		lot.set_instance_custom_data(i, Color(float(m.u) * 3.4, m.run if float(m.run) > 0.0 else -float(m.act), _figures[region][kind].hip, float(m.size) * 900.0))
	for k in _lots.size(): (_lots[k] as MultiMesh).visible_instance_count = used[k]
	if gone and not called: men.clear()


func _step(m: Dictionary, delta: float) -> void:
	var left := RUN * delta
	while left > 0.0 and not (m.path as Array).is_empty():
		var to: Vector2 = m.path[0]
		var d := (m.p as Vector2).distance_to(to)
		if d > 0.001: m.face = atan2(-(to.x - m.p.x), -(to.y - m.p.y))
		if d <= left:
			m.p = to
			left -= d
			m.path.pop_front()
		else:
			m.p = (m.p as Vector2).move_toward(to, left)
			left = 0.0
	m.u = float(m.u) + delta * RUN


# ------------------------------------------------------------------ places
## The places for n men, worked out a little in every frame, the first time a ship like this is called to quarters: true when it is done.
static func _worked_out(c: Node3D, n: int) -> bool:
	var guns := ShipGuns.on(c.get_parent())
	var key := _key(c, guns)
	if not _spots.has(key):
		_spots[key] = {"by_gap": [], "seats": _seats(c)}
		return false
	var kept: Dictionary = _spots[key]
	var i: int = kept.by_gap.size()
	if i == GAPS.size() or (i > 0 and kept.by_gap[-1].size() + kept.seats.size() >= n): return true
	kept.by_gap.append(_stand(c, GAPS[i], guns, kept.seats, i == GAPS.size() - 1))
	return false


static func _key(c: Node3D, guns: ShipGuns) -> String:
	return "%s %s %d %d %d" % [c.ship.get("type_id"), guns.layout() if guns else "", c.stations.filter(func(s: Dictionary) -> bool: return s.job != "arms").size(), c.rowers.size(), c.muster.posts.size() if c.muster else 0]


## Places for n men on this ship's deck, the best first: {at, yaw, sit}. Fewer if there is no more room.
static func places(c: Node3D, n: int) -> Array:
	var sp: DeckSpace = c.space
	var guns := ShipGuns.on(c.get_parent())
	var key := _key(c, guns)
	if not _spots.has(key): _spots[key] = {"by_gap": [], "seats": _seats(c)}
	var kept: Dictionary = _spots[key]
	var seats: Array = kept.seats
	for i in GAPS.size():
		if kept.by_gap.size() == i: kept.by_gap.append(_stand(c, GAPS[i], guns, seats, i == GAPS.size() - 1))
		var stand: Array = kept.by_gap[i]
		if stand.size() + seats.size() >= n or i == GAPS.size() - 1:
			# (on a galley two of every three go to the benches, as long as there are any)
			var k := mini(seats.size(), maxi(n - stand.size(), n * 2 / 3))
			var out: Array = seats.slice(0, k) + stand.slice(0, n - k)
			if out.size() < n: out += _between(c, out, n - out.size())
			return out
	return []


static func _stand(c: Node3D, gap: float, guns: ShipGuns, seats: Array, anywhere: bool) -> Array:
	var sp: DeckSpace = c.space
	var keep: Array = []                    # [place, how near]
	for h: Dictionary in c._helm: keep.append([h.bp, 0.62])
	keep.append([Vector2(c._stand_home.x, c._stand_home.z), 0.75])
	for m: Dictionary in c.rowers: keep.append([m.bp, 0.62])
	for s: Dictionary in seats: keep.append([s.at, 0.46])
	var taken: Array = c.muster.posts if c.muster else []
	for p: Dictionary in taken: keep.append([p.at, 0.62])
	for p: Vector2 in _lanes(c): keep.append([p, 0.56])
	var by_gun: Array = []
	if guns:
		for f: Array in guns.footprints(): by_gun.append((f[0] as Transform2D).affine_inverse() * Vector2(0.0, float(f[2]) * 0.6))
	var out: Array = []
	var row := 0
	var z := sp.z0
	while z <= sp.z0 + (sp.nz - 1) * sp.cell:
		var x0 := -floorf((sp.nx - 1) * sp.cell * 0.5 / gap) * gap + (gap * 0.5 if row % 2 == 1 else 0.0)
		var x := x0
		while x <= (sp.nx - 1) * sp.cell * 0.5:
			# (a little out of the straight; put back on the deck if that took him off it)
			var p := Vector2(x + 0.10 * gap * sin(x * 12.9 + z * 7.3), z + 0.10 * gap * sin(x * 5.1 - z * 11.7))
			if sp.at(p) >= (1 if anywhere else 2) and not BattleStations._in_the_way(guns, taken, p) and sp.over(p) < 2 and (anywhere or _room(sp, p)) and not keep.any(func(k: Array) -> bool: return (k[0] as Vector2).distance_to(p) < float(k[1])):
				var side := 1.0 if p.x > 0.0 else -1.0
				var rail := 9.0                          # how far to where the deck ends, his side
				for k in 12:
					if sp.at(p + Vector2(side * k * 0.2, 0.0)) == 0:
						rail = k * 0.2
						break
				var gun := 9.0
				for g: Vector2 in by_gun: gun = minf(gun, g.distance_to(p))
				var score := minf(rail, 2.6) + (-3.0 if gun < 1.25 else 0.0) + 0.15 * sin(x * 3.0 + z * 4.0)
				# (facing outboard, or as near to it as leaves him room for his hands and what is in them)
				var yaw := -side * PI * 0.5 + 0.5 * sin(x * 9.0 + z * 3.0)
				for turn: float in [0.0, 0.7, -0.7, 1.3, -1.3, 1.9, -1.9, 2.6, PI]:
					var ahead := Vector2(0.0, -0.55).rotated(-(yaw + turn))
					if sp.at(p + ahead) == 0 or sp.at(p + ahead * 0.6 + ahead.orthogonal() * -0.45) == 0: continue
					yaw += turn
					break
				out.append({"at": p, "rail": rail, "low": sp.over(p) > 0, "yaw": yaw, "sit": false, "score": score})
			x += gap
		z += gap * 0.866
		row += 1
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.score) < float(b.score))
	return out


## Where the sailors work, and the way there and back of those who go to and fro.
static func _lanes(c: Node3D) -> Array:
	var out: Array = []
	if c.aloft: out.append_array(c.aloft.feet())
	for s: Dictionary in c.stations:
		if s.job == "arms" or ((c.to_quarters or c.planning) and not keeps(c, s)): continue
		var a: Vector2 = s.a
		var b: Vector2 = s.b
		var lane: Array = [a] + (c.space.way(a, b) if a.distance_to(b) > 0.3 else []) + [b]
		for i in lane.size() - 1:
			for k in int((lane[i] as Vector2).distance_to(lane[i + 1]) / 0.4) + 1: out.append((lane[i] as Vector2).move_toward(lane[i + 1], k * 0.4))
		out.append(b)
	return out


static func _room(sp: DeckSpace, p: Vector2) -> bool:
	for a in 6:
		if sp.at(p + Vector2(0.2, 0.0).rotated(a * TAU / 6.0)) == 0: return false
	return true


## In a boat too full for that they sit down between the others, wherever there is room for one more.
static func _between(c: Node3D, there: Array, n: int) -> Array:
	var sp: DeckSpace = c.space
	var taken: Array = there.map(func(s: Dictionary) -> Vector2: return s.at)
	for m: Dictionary in c.rowers: taken.append(m.bp)
	for h: Dictionary in c._helm: taken.append(h.bp)
	taken.append(Vector2(c._stand_home.x, c._stand_home.z))
	taken.append_array(_lanes(c))
	if c.muster: for p: Dictionary in c.muster.posts: taken.append(p.at)
	for m: Dictionary in c.sailors:                  # (those who found no post stay where they were)
		if not m.has("fight"): taken.append((m.next_station if m.get("mode", "") == "walk" else m.station).a)
		if not m.has("fight"): taken.append(m.bp)
	var ahead := PI                                 # which way the others sit
	if not c.rowers.is_empty(): ahead = c.rowers[0].node.rotation.y
	elif c.get_parent().find_child("Paddle_*", true, false): ahead = 0.0
	var out: Array = []
	for gap: float in [0.55, 0.46, 0.41]:
		for j in sp.nz:
			for i in sp.nx:
				if out.size() >= n: return out
				if sp.at_cell(Vector2i(i, j)) == 0: continue
				var p := sp.point(Vector2i(i, j))
				if taken.any(func(q: Vector2) -> bool: return q.distance_to(p) < gap): continue
				taken.append(p)
				out.append({"at": p, "yaw": ahead, "sit": true})
	return out


## Beside each oarsman, on the same bench: inboard of him, and outboard where the bench is long enough.
static func _seats(c: Node3D) -> Array:
	var sp: DeckSpace = c.space
	var out: Array = []
	var benches: Array = c.rowers.filter(func(m: Dictionary) -> bool: return not m.get("ghost", false)).map(func(m: Dictionary) -> Dictionary: return {"bp": m.bp, "side": m.side, "yaw": m.node.rotation.y})
	var taken: Array = [] if c.rowers.is_empty() else benches.map(func(m: Dictionary) -> Vector2: return m.bp)
	taken.append_array(_lanes(c))
	if c.muster: for p: Dictionary in c.muster.posts: taken.append(p.at)
	var ks := [-0.5, 0.5, -1.0, 1.0]
	if benches.is_empty():                       # (other ships show nobody at the oars in quiet weather)
		ks.push_front(0.0)
		for seat: Node3D in c.get_parent().find_children("Rower_*", "", true, false):
			var tag := String(seat.name).substr(6)
			var oar := c.get_parent().find_child("Oar_" + tag, true, false)
			var at: Vector3 = c._model_pos(seat)
			benches.append({"bp": Vector2(at.x, at.z), "side": -1.0 if tag.begins_with("L") else 1.0, "yaw": 0.0 if oar and oar.find_child("Paddle_" + tag, true, false) else PI})
	for k: float in ks:
		for m: Dictionary in benches:
			var p: Vector2 = m.bp + Vector2(k * float(m.side), 0.0)
			if (sp.at(p) == 0 and k != 0.0) or taken.any(func(q: Vector2) -> bool: return q.distance_to(p) < 0.46): continue
			if signf(p.x) != signf(float(m.side)) and absf(p.x) > 0.05: continue
			taken.append(p)
			out.append({"at": p, "yaw": m.yaw, "sit": true})
	return out


# ------------------------------------------------------------------ what they look like
func _make_lots() -> void:
	for f: Dictionary in _figures[region]:
		var lot := MultiMesh.new()
		lot.transform_format = MultiMesh.TRANSFORM_3D
		lot.use_custom_data = true
		lot.use_colors = true               # (white: without them one of the engine's renderers paints them black)
		lot.mesh = f.mesh
		lot.instance_count = 72
		for i in lot.instance_count: lot.set_instance_color(i, Color.WHITE)
		lot.visible_instance_count = 0
		var n := MultiMeshInstance3D.new()
		n.multimesh = lot
		if not whole: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.custom_aabb = AABB(Vector3(-12, -2, -30), Vector3(24, 14, 60))
		add_child(n)
		_lots.append(lot)


## The k-th of the KINDS men of that part of the world as he stands to arms, and the same man seated.
static func _bake(where: String, k: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(where) + k * 31
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
	var m := CharacterRig.spawn(Clothing.look(where, "man", ["soldier", "sailor", "gunner", "sailor", "soldier", "novice", "soldier", "sailor", "sailor"][k % 9], rng))
	stand_to(m, k, 0.0)
	var arm := give_arms(m, k)
	_figures[where].append(_figure(m, arm))
	if arm: arm.visible = false
	sit(m)
	_figures[where].append(_figure(m))
	(m.node as Node).free()


static func _figure(m: Dictionary, arm: Node3D = null) -> Dictionary:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
	var far := CharacterRig.far_mesh(m)
	var mesh := far.mesh as ArrayMesh
	mesh.surface_set_material(0, _mat)
	var out := ArrayMesh.new()                    # (at his own height, not the skeleton's)
	var arr := mesh.surface_get_arrays(0)
	var s: float = m.scale
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in v.size(): v[i] *= s
	var u: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	for i in u.size(): u[i].y *= s
	if arm:                                       # (what he holds goes with his right hand, upright: limb 5, and in the second pair where that hand is)
		var joint := 0.0
		for q in u: if int(q.x + 0.5) == 4: joint = q.y
		var n := 0
		for b: MeshInstance3D in arm.get_children(): n += (b.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var at: Vector3 = arm.position
		var p: Node = arm.get_parent()
		while p != m.node:
			at = (p as Node3D).transform * at
			p = p.get_parent()
		var u2 := PackedVector2Array()
		u2.resize(u.size())
		for i in range(u.size() - n, u.size()):
			u[i] = Vector2(5.0, joint)
			u2[i] = Vector2(at.y, at.z) * s
		arr[Mesh.ARRAY_TEX_UV2] = u2
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = u
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	out.surface_set_material(0, _mat)
	far.free()
	return {"mesh": out, "hip": float(m.hip_z) * s}


## How he waits: hand on his weapon, or arms crossed, or at his side. t: seconds, for the whole people, who move a little.
static func stand_to(m: Dictionary, k: int, t: float) -> void:
	match k % 3:
		0: CharacterRig.stand_pose(m, t, Vector3(0.12, 0, 0.10), Vector3(0.55, 0, -0.10), 0.3, 1.1, Vector3(0, 0.10 * sin(t * 0.4), 0), Vector3(0, 0.35 * sin(t * 0.33), 0))
		1: CharacterRig.stand_pose(m, t, Vector3(0.10, 0, 0.08), Vector3(0.75, 0, -0.05), 0.25, 0.85, Vector3.ZERO, Vector3(0, 0.45 * sin(t * 0.27 + 1.0), 0))
		2: CharacterRig.stand_pose(m, t, Vector3(0.35, 0, 0.12), Vector3(0.30, 0, -0.12), 0.8, 0.7, Vector3(-0.05, 0, 0), Vector3(-0.05, 0.3 * sin(t * 0.45 + 2.0), 0))


static func sit(m: Dictionary) -> void:
	CharacterRig.sit_pose(m, 0.0)


## A sword, or a half-pike held upright (short enough to go under an awning); nothing for the gunners' mates.
static func give_arms(m: Dictionary, k: int) -> Node3D:
	if k % 3 == 2: return null
	var root := Node3D.new()
	(m.parts.ForeR as Node3D).add_child(root)
	root.position = Vector3(0, -float(m.fore) * 0.88, 0.0)
	(m.get_or_add("grips", {}).get_or_add("R", []) as Array).append(root)
	var steel := _toon(Color(0.74, 0.77, 0.80))
	var wood := _toon(Color(0.36, 0.23, 0.13))
	var add := func(size: Vector3, at: Vector3, mat: Material) -> void:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = size
		mi.mesh = b
		mi.position = at
		mi.material_override = mat
		root.add_child(mi)
	if k % 3 == 0:
		_upright(root, m, 0.18)
		add.call(Vector3(0.010, 0.62, 0.034), Vector3(0, 0.40, 0), steel)
		add.call(Vector3(0.025, 0.025, 0.14), Vector3(0, 0.08, 0), wood)
		add.call(Vector3(0.03, 0.14, 0.03), Vector3.ZERO, wood)
	else:
		_upright(root, m, 0.0)
		add.call(Vector3(0.034, 1.72, 0.034), Vector3(0, 0.02, 0), wood)
		add.call(Vector3(0.05, 0.22, 0.016), Vector3(0, 0.98, 0), steel)
	return root


static var _toons := {}
static func _toon(c: Color) -> ShaderMaterial:
	if not _toons.has(c): _toons[c] = ToonMaterials.make(c)
	return _toons[c]


## What he holds stands upright, whatever his arm does (or leans a little forward).
static func _upright(what: Node3D, m: Dictionary, lean: float) -> void:
	var up := Basis()
	var n: Node = what.get_parent()
	while n != m.node:
		up = (n as Node3D).basis * up
		n = n.get_parent()
	what.basis = up.inverse() * Basis(Vector3.RIGHT, -lean)
