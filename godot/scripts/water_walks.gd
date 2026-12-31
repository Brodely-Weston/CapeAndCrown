class_name WaterWalks
## Stage 2.71: the quarters that stand in the water (Palembang, Brunei, Jolo): walks of boards on piles, out from the shore, and houses on posts either side of them, all level with one another. For the game a
## walk is a landing stage like any other (TownPlan.jetties, marked by a sixth entry), so that everybody who can go out on one of those can go out on these.

const HALF := 1.32
const RISE := 0.18               # over TownPlan.DECK, as a landing stage


## The walks of a finished plan, taken out of its streets; into plan.jetties.
static func read(plan: TownPlan, spec: Dictionary) -> void:
	for s: Array in spec.streets:
		if s[1] != "boardwalk": continue
		var l := plan._spec_line(s[3])
		var d := (l[-1] - l[0]).normalized()
		# (it begins where the ground ends)
		var a := l[0]
		for k in 14:
			var w := a + plan.origin
			if World.height_at(w.x, w.y) < plan.DECK - 0.3: break
			a += d
		var n := maxi(2, int(a.distance_to(l[-1]) / 4.0))
		var pts: Array = []
		var dirs: Array = []
		for i in n + 1:
			pts.append(a.lerp(l[-1], float(i) / n))
			dirs.append(d)
		plan.jetties.append([pts, dirs, HALF, plan.DECK + RISE, 1.0e6, "walk"])


## The walk this house stands on (INF: it stands on land), by the height of its boards.
static func under(plan: TownPlan, b: Dictionary) -> float:
	for j: Array in plan.jetties:
		if j.size() < 6: continue
		var w: Vector2 = (b.c as Vector2) + plan.origin
		if World.height_at(w.x, w.y) > 0.75: continue
		var q: Vector2 = b.step
		if q.distance_to(Geometry2D.get_closest_point_to_segment(q, j[0][0], j[0][-1])) < 2.6: return j[3]
	return INF


## The boards, the piles under them and the posts of the houses; for the town on foot and for the one seen from the sea.
static func mesh(plan: TownPlan) -> ArrayMesh:
	var walks: Array = plan.jetties.filter(func(j: Array) -> bool: return j.size() > 5)
	if walks.is_empty(): return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	var top: Color = Harbours.TIMBER.top
	var dark: Color = Harbours.TIMBER.face
	var foot := func(q: Vector2) -> float: return minf(World.height_at(q.x + plan.origin.x, q.y + plan.origin.y), 0.4) - 0.6
	for j: Array in walks:
		var a: Vector2 = j[0][0]
		var b: Vector2 = j[0][-1]
		var d := (b - a).normalized()
		var s := d.orthogonal()
		var y: float = j[3]
		var L := a.distance_to(b)
		var u := -0.2
		while u < L:
			var c := a + d * (u + 0.12)
			var l := HALF + rng.randf_range(-0.04, 0.05)
			QuayWorks._beam(st, Vector3(c.x - s.x * l, y - 0.03, c.y - s.y * l), Vector3(c.x + s.x * l, y - 0.03, c.y + s.y * l), 0.225, 0.06, top * rng.randf_range(0.84, 1.10))
			u += 0.24
		for i in 4:                                              # the slope up on to it
			var c := a - d * (0.32 + i * 0.36)
			var h := lerpf(y, plan.DECK - 0.02, (i + 0.5) / 4.0) - 0.03
			QuayWorks._beam(st, Vector3(c.x - s.x * HALF, h, c.y - s.y * HALF), Vector3(c.x + s.x * HALF, h, c.y + s.y * HALF), 0.34, 0.06, top * rng.randf_range(0.84, 1.10))
		for e: float in [-1.0, 1.0]: QuayWorks._beam(st, Vector3(a.x + s.x * e, y - 0.16, a.y + s.y * e), Vector3(b.x + s.x * e, y - 0.16, b.y + s.y * e), 0.14, 0.18, dark)
		u = 1.0
		while u < L + 0.5:
			for e: float in [-1.0, 1.0]:
				var q := a + d * minf(u, L - 0.1) + s * e * (HALF + 0.06)
				var up := y + (0.62 if int(u / 3.0) % 3 == 0 else -0.02)
				var lo: float = foot.call(q)
				HandProps._box(st, Vector3(q.x, (lo + up) * 0.5, q.y), Vector3(0.17, up - lo, 0.17), dark * rng.randf_range(0.8, 1.05))
			u += 3.0
	for b: Dictionary in plan.buildings:
		if not b.get("afloat", false): continue
		var h: Vector2 = (b.he as Vector2) - Vector2(0.7, 0.6)
		for i in 4:
			for k in 3:
				var q: Vector2 = (b.c as Vector2) + (b.ax as Vector2) * lerpf(-h.x, h.x, i / 3.0) + (b.az as Vector2) * lerpf(-h.y, h.y, k / 2.0)
				var lo: float = foot.call(q)
				HandProps._box(st, Vector3(q.x, (lo + b.y + 0.4) * 0.5, q.y), Vector3(0.2, b.y + 0.4 - lo, 0.2), dark * rng.randf_range(0.8, 1.05))
		# a few boards from the walk to its steps
		var q0: Vector2 = b.step
		var az: Vector2 = b.az
		var ax: Vector2 = b.ax
		for i in 6:
			var c := q0 + az * (i * 0.24 - 0.5)
			QuayWorks._beam(st, Vector3(c.x - ax.x * 0.75, b.y - 0.035, c.y - ax.y * 0.75), Vector3(c.x + ax.x * 0.75, b.y - 0.035, c.y + ax.y * 0.75), 0.22, 0.05, top * rng.randf_range(0.84, 1.10))
	return st.commit()


## What is stood on between a walk and a door: [corner, corner, corner, corner].
static func planks(b: Dictionary) -> Array:
	var q: Vector2 = b.step
	var o: Array = []
	for e: Vector2 in [Vector2(-0.75, -0.9), Vector2(0.75, -0.9), Vector2(0.75, 1.2), Vector2(-0.75, 1.2)]:
		var w := q + (b.ax as Vector2) * e.x + (b.az as Vector2) * e.y
		o.append(Vector3(w.x, b.y, w.y))
	return o
