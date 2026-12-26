class_name BodySpace
extends RefCounted
## Stage 1.80: the room a person takes up, for everyone who walks about (crews, boarders, townsfolk). A body is a
## Dictionary with bp (where, x and z), br (radius) and bw (how readily he is moved: 1 a man on his feet, 0 one who
## stays put: at the helm, on a bench, asleep, dead). No physics bodies: a few circles, compared with each other.
##   steer()    one step toward a goal, round whoever is in the way
##   relax()    any two who touch are moved apart, the one who can move making way
## Both ask `ok` (Callable(from, to, body) -> bool) before anybody is put anywhere.

const R := 0.27                   # a grown man: two pass shoulder to shoulder at a little over half a metre
const TUCK := 0.035               # Stage 2.30: he draws himself in this much to pass one who stays put (as DeckSpace.way() reckons he does: see its `need`)
const LOOK := 0.75                # how far ahead he watches
const TURNS: Array[float] = [0.45, 0.9, 1.35, 1.8]
const SHOVE := 1.1                # m/s: how fast one makes way for another


## Where a step of `step` metres toward `goal` takes `m`, round `others` (which may include him). Same place back if
## there is no way at all.
static func steer(m: Dictionary, goal: Vector2, step: float, others: Array, ok: Callable) -> Vector2:
	var p: Vector2 = m.bp
	var to := goal - p
	var d := to.length()
	if d < 0.001: return p
	var dir := to / d
	step = minf(step, d)
	var near: Array = []
	for o: Dictionary in others:
		if is_same(o, m): continue
		var q: Vector2 = o.bp
		if absf(q.x - p.x) < 1.6 and absf(q.y - p.y) < 1.6: near.append(o)
	var look := minf(LOOK, d)
	if near.is_empty() and ok.call(p, p + dir * step, m) and ok.call(p, p + dir * minf(0.2, d), m): return p + dir * step
	if _free(m, p, dir, look, near) and ok.call(p, p + dir * step, m) and ok.call(p, p + dir * minf(0.2, d), m):
		return p + dir * step
	# to whichever side he took last, or his right
	var side: float = m.get("bside", 1.0)
	for reach: float in [look, minf(look, 0.35)]:
		for a: float in TURNS:
			for s: float in [side, -side]:
				var v := dir.rotated(a * s)
				var q := p + v * step
				if not _free(m, p, v, reach, near): continue
				if not ok.call(p, q, m) or not ok.call(p, p + v * 0.2, m): continue
				m.bside = s
				return q
	return p


## Nobody within reach along `dir`. (Someone he already touches is no hindrance to walking away from him.)
static func _free(m: Dictionary, p: Vector2, dir: Vector2, reach: float, near: Array) -> bool:
	for o: Dictionary in near:
		var to: Vector2 = (o.bp as Vector2) - p
		var t := to.dot(dir)
		var need: float = float(m.br) + float(o.br) - (TUCK if float(o.bw) <= 0.0 else 0.0)
		var d := to.length()
		if t <= 0.0: continue
		if d < need and t < d * 0.2: continue
		if (to - dir * minf(t, reach)).length() < need: return false
	return true


## Move apart all who touch. `delta` limits how fast. `want` (m.bpush) is extra room a man who is held up asks for.
static func relax(list: Array, delta: float, ok: Callable) -> void:
	var n := list.size()
	for i in n:
		var a: Dictionary = list[i]
		var pa: Vector2 = a.bp
		for j in range(i + 1, n):
			var b: Dictionary = list[j]
			var pb: Vector2 = b.bp
			var need := float(a.br) + float(b.br) + maxf(a.get("bpush", 0.0), b.get("bpush", 0.0))
			if float(a.bw) <= 0.0 or float(b.bw) <= 0.0: need = float(a.br) + float(b.br) - TUCK          # (who can't move can't be asked to)
			if absf(pa.x - pb.x) >= need or absf(pa.y - pb.y) >= need: continue
			var d := pa.distance_to(pb)
			if d >= need: continue
			var wa: float = a.bw
			var wb: float = b.bw
			# one who is held up stays; the other makes way for him
			if a.get("bpush", 0.0) > 0.0 and wb > 0.0: wa *= 0.15
			if b.get("bpush", 0.0) > 0.0 and float(a.bw) > 0.0: wb *= 0.15
			if wa + wb <= 0.0: continue
			var away := (pa - pb) / d if d > 0.001 else Vector2.RIGHT.rotated(i * 2.4)
			var move := minf(need - d, SHOVE * delta)
			# (the room one asks for is for the other to give: he does not back off to make it himself)
			var real := clampf(minf(need, float(a.br) + float(b.br)) - d, 0.0, move)
			var ma := move if b.get("bpush", 0.0) > 0.0 else real
			var mb := move if a.get("bpush", 0.0) > 0.0 else real
			var left := move - _took(mb * wb / (wa + wb), _nudge(b, -away, mb * wb / (wa + wb), ok))
			left = minf(left, ma)
			left -= _took(left, _nudge(a, away, left, ok))
			if left > 0.0001: _nudge(b, -away, minf(left, mb), ok)
			pa = a.bp


static func _took(asked: float, left: float) -> float:
	return maxf(0.0, asked - left)


## Move him `by` metres toward `dir`, or as near that way as he can go; what is left over comes back.
static func _nudge(m: Dictionary, dir: Vector2, by: float, ok: Callable) -> float:
	if by <= 0.0: return 0.0
	if float(m.bw) <= 0.0: return by
	var p: Vector2 = m.bp
	for a: float in [0.0, 0.6, -0.6, 1.2, -1.2]:
		var q := p + dir.rotated(a) * by
		if ok.call(p, q, m):
			m.bp = q
			return by * (1.0 - cos(a))
	return by


## How many pairs overlap by more than `slack`, and the deepest (for the tests).
static func overlaps(list: Array, slack := 0.06) -> Vector2:
	var n := 0
	var worst := 0.0
	for i in list.size():
		for j in range(i + 1, list.size()):
			var o: float = float(list[i].br) + float(list[j].br) - (list[i].bp as Vector2).distance_to(list[j].bp)
			worst = maxf(worst, o)
			if o > slack: n += 1
	return Vector2(n, worst)
