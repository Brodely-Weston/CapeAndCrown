class_name Unstuck
extends RefCounted
## Stage 2.43: what somebody does who walks and does not get on (crews: crew.gd; townsfolk.gd; the captain on his way back to the helm: deck_walk.gd). Whoever has meant to walk for three
## seconds and is where he was -- in both directions, however his legs may have gone -- is up against something his way did not reckon with. He stops, takes a step back if there is room, looks
## to his right and his left, goes a little way to whichever side is clear, and finds his way afresh from there. If two such tries have not got him on, he is put down at a safe place where
## he was going, so that nobody walks against a gun for the rest of the voyage.
## What he is about is in m.un; positions are m.bp, as in BodySpace, and `ok` is the same Callable(from, to, body) -> bool.

const PATIENCE := 3.0             # seconds in one place
const SAME := 0.15                # metres: no more than this is one place
const TRIES := 2
const FREE := 1.6                 # metres from where he was caught: he has got past it
const BACK := 0.45
const ASIDE := 0.9
const SLOW := 0.7                 # m/s, backing and stepping aside

static var caught := 0            # (tests) times somebody was, and how often he had to be put down elsewhere
static var jumped := 0


static func _of(m: Dictionary) -> Dictionary:
	if not m.has("un"): m.un = {"at": m.bp, "t": 0.0, "tries": 0, "where": Vector2.INF, "phase": "", "p_t": 0.0, "dir": Vector2.ZERO, "left": 0.0}
	return m.un


## Is he in the middle of getting himself free? (Then step(), and not his ordinary walk.)
static func busy(m: Dictionary) -> bool:
	return m.has("un") and String(m.un.phase) != ""


static func reset(m: Dictionary) -> void:
	m.erase("un")


## Each frame he means to be walking, after he has moved (or not). True once he has been in one place too long.
static func watch(m: Dictionary, delta: float) -> bool:
	var u := _of(m)
	if (u.where as Vector2) != Vector2.INF and (m.bp as Vector2).distance_to(u.where) > FREE:
		u.where = Vector2.INF
		u.tries = 0
	if (m.bp as Vector2).distance_to(u.at) > SAME:
		u.at = m.bp
		u.t = 0.0
		return false
	u.t = float(u.t) + delta
	if float(u.t) < PATIENCE: return false
	u.t = 0.0
	u.tries = int(u.tries) + 1
	if (u.where as Vector2) == Vector2.INF: u.where = m.bp
	caught += 1
	return true


## He has been caught: true if he is to try to get round it himself, false if he has tried often enough (jump()).
static func begin(m: Dictionary, goal: Vector2) -> bool:
	var u := _of(m)
	if int(u.tries) > TRIES: return false
	u.phase = "stop"
	u.p_t = 0.4
	u.dir = (goal - (m.bp as Vector2)).normalized() if goal.distance_to(m.bp) > 0.01 else Vector2(0, -1)
	return true


## One frame of getting free. Returns {went: metres (less than 0: backwards), face: which way he is to look, done: whether it is over and he should look for his way afresh}.
static func step(m: Dictionary, delta: float, others: Array, ok: Callable) -> Dictionary:
	var u := _of(m)
	var out := {"went": 0.0, "face": u.dir, "done": false}
	u.p_t = float(u.p_t) - delta
	match String(u.phase):
		"stop":
			if float(u.p_t) <= 0.0:
				u.phase = "back"
				u.left = BACK
		"back":
			var by := minf(SLOW * delta, float(u.left))
			if by > 0.0001 and _go(m, -(u.dir as Vector2), by, others, ok):
				u.left = float(u.left) - by
				out.went = -by
			else:                                                          # (far enough, or no room for more)
				var side := _clear_side(m, u.dir, others, ok)
				if side == Vector2.ZERO:
					_end(u, out)
					return out
				u.phase = "turn"
				u.p_t = 0.45
				u.dir = side
				out.face = side
		"turn":
			if float(u.p_t) <= 0.0:
				u.phase = "aside"
				u.left = ASIDE
		"aside":
			var by := minf(SLOW * delta, float(u.left))
			if by > 0.0001 and _go(m, u.dir, by, others, ok):
				u.left = float(u.left) - by
				out.went = by
			else: _end(u, out)
	return out


static func _end(u: Dictionary, out: Dictionary) -> void:
	u.phase = ""
	u.t = 0.0
	out.done = true


static func _go(m: Dictionary, dir: Vector2, by: float, others: Array, ok: Callable) -> bool:
	var p: Vector2 = m.bp
	var q := p + dir * by
	if not ok.call(p, q, m) or not ok.call(p, p + dir * maxf(by, 0.12), m) or _touches(m, q, others): return false
	m.bp = q
	return true


static func _touches(m: Dictionary, q: Vector2, others: Array) -> bool:
	for o: Dictionary in others:
		if is_same(o, m): continue
		var d := (o.bp as Vector2).distance_to(q)
		if d < float(m.br) + float(o.br) - BodySpace.TUCK and d < (o.bp as Vector2).distance_to(m.bp): return true
	return false


## To his right or his left, whichever way he can go furthest (ZERO: neither). The one that also gets him forward, if there is nothing between them.
static func _clear_side(m: Dictionary, dir: Vector2, others: Array, ok: Callable) -> Vector2:
	var best := Vector2.ZERO
	var most := 0.25
	for a: float in [1.1, -1.1, 1.57, -1.57, 2.2, -2.2]:
		var v := dir.rotated(a)
		var p: Vector2 = m.bp
		var far := 0.0
		while far < ASIDE:
			var q := p + v * 0.1
			if not ok.call(p, q, m) or _touches(m, q, others): break
			p = q
			far += 0.1
		far -= absf(a) * 0.08
		if far > most:
			most = far
			best = v
	return best


## The place to put him down: as near where he is going as there is room, or failing that somewhere along the way (`along`: points, the last the goal). `good`: Callable(Vector2) -> bool.
static func landing(m: Dictionary, along: Array, others: Array, good: Callable) -> Vector2:
	for i in range(along.size() - 1, -1, -1):
		var g: Vector2 = along[i]
		for r: float in [0.0, 0.3, 0.6, 0.9, 1.3]:
			for k in (1 if r == 0.0 else 10):
				var q := g + Vector2.from_angle(k * TAU / 10.0) * r
				if not good.call(q): continue
				if others.any(func(o: Dictionary) -> bool: return not is_same(o, m) and (o.bp as Vector2).distance_to(q) < float(m.br) + float(o.br)): continue
				jumped += 1
				return q
	return Vector2.INF
