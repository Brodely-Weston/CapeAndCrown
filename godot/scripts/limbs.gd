class_name Limbs
extends RefCounted
## Stage 2.43: arms are solid. After somebody has been given his posture, and before it is handed to his skeleton, his elbows and hands are held against what may not be gone through: his own trunk
## and what he wears on it, the trunks of those beside him, and the things about him -- on the ship the masts, rails, guns and housings (a space of their own, in the ship's measure, so that it
## costs nothing when she rolls), in a town whatever is solid there. Two rays to an arm: from the shoulder to the elbow and from the elbow to the finger-tips. What is met stops it, and the arm is
## bent anew to where it was stopped. Only for those near enough to be looked at (REACH), and only so many a frame (MOST).
## (The body as a whole is kept clear by BodySpace, DeckSpace and Unstuck: where a man stands, and how he gets there.)

const REACH := 16.0               # metres from the eye
const MOST := 14                  # people a frame against the things about them
const SKIN := 0.045               # how far a wrist stays off what it meets,
const ELBOW := 0.055              # and an elbow
const TRUNK := 0.155              # half as wide as somebody else's trunk
const NOT_SOLID := ["Sail", "Shroud", "Oar", "Tiller", "Whip", "Wheel", "Rudder", "Flag", "Rope", "Pennant", "Banner", "Stay", "Rig", "Ratline", "Net", "Bonnet", "Helm", "Mark", "Water", "Foam"]

static var met := 0               # (tests) times something was met
static var _shapes := {}          # ship type -> her solid shape

var _space := RID()
var _hull := RID()
var _guns: Array[RID] = []
var _guns_for := ""
var _task := -1
var _type := ""
var _faces := PackedVector3Array()
var left := MOST


# ------------------------------------------------------------------ the ship's own space
## All of her that stands still, from a little under her decks to above their heads.
func setup(model: Node3D, type: String, low: float, high: float) -> void:
	_type = type
	_space = PhysicsServer3D.space_create()
	PhysicsServer3D.space_set_active(_space, true)
	if _shapes.has(type):
		_stand()
		return
	var lots: Array = []
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or _loose(mi, model): continue
		var x := Transform3D()
		var n: Node = mi
		while n != model and n != null:
			x = (n as Node3D).transform * x
			n = n.get_parent()
		if n == null: continue
		var box := x * mi.get_aabb()
		if box.end.y < low or box.position.y > high: continue
		for i in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(i)
			lots.append([x, a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX]])
	_task = WorkerThreadPool.add_task(func() -> void:
		var out := PackedVector3Array()
		for l: Array in lots:
			var v: PackedVector3Array = (l[0] as Transform3D) * (l[1] as PackedVector3Array)
			var ix: PackedInt32Array = l[2] if l[2] != null else PackedInt32Array(range(v.size()))
			for k in range(0, ix.size() - 2, 3):
				var p := v[ix[k]]
				var q := v[ix[k + 1]]
				var r := v[ix[k + 2]]
				if (p.y < low and q.y < low and r.y < low) or (p.y > high and q.y > high and r.y > high): continue
				out.push_back(p)
				out.push_back(q)
				out.push_back(r)
		_faces = out)


static func _loose(n: Node, model: Node) -> bool:
	while n != model and n != null:
		for w: String in NOT_SOLID: if String(n.name).begins_with(w): return true
		if n is Skeleton3D or n.name == "Person" or n is ShipRopes or (n.get_script() != null and String(n.get_script().resource_path).ends_with("/crew.gd")): return true
		n = n.get_parent()
	return false


func _stand() -> void:
	_hull = PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(_hull, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_add_shape(_hull, (_shapes[_type] as Shape3D).get_rid())
	PhysicsServer3D.body_set_space(_hull, _space)


## The guns she carries now, where they stand.
func guns(g: ShipGuns) -> void:
	var sig := g.layout() if g != null else ""
	if sig == _guns_for: return
	_guns_for = sig
	for b in _guns: PhysicsServer3D.free_rid(b)
	_guns.clear()
	if g == null: return
	for e: Dictionary in g._guns:
		if e.below or e.mesh == null: continue
		var key := "gun:" + String(e.kind)
		if not _shapes.has(key): _shapes[key] = (e.mesh as Mesh).create_trimesh_shape()
		var b := PhysicsServer3D.body_create()
		PhysicsServer3D.body_set_mode(b, PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_add_shape(b, (_shapes[key] as Shape3D).get_rid())
		PhysicsServer3D.body_set_state(b, PhysicsServer3D.BODY_STATE_TRANSFORM, e.rest)
		PhysicsServer3D.body_set_space(b, _space)
		_guns.append(b)


## Once a frame. Her space to ask, or null till it is ready.
func state() -> PhysicsDirectSpaceState3D:
	left = MOST
	if not _hull.is_valid():
		if _task < 0 or not WorkerThreadPool.is_task_completed(_task): return null
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if _faces.is_empty(): return null
		var s := ConcavePolygonShape3D.new()
		s.set_faces(_faces)
		s.backface_collision = true
		_faces = PackedVector3Array()
		_shapes[_type] = s
		_stand()
		return null
	return PhysicsServer3D.space_get_direct_state(_space)


func free_all() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	for b in _guns: PhysicsServer3D.free_rid(b)
	_guns.clear()
	if _hull.is_valid(): PhysicsServer3D.free_rid(_hull)
	if _space.is_valid(): PhysicsServer3D.free_rid(_space)
	_hull = RID()
	_space = RID()


# ------------------------------------------------------------------ an arm
## Hold his arms against what is about him. x: from his own node to the space `sp` is of; beside: where others stand, in that space ([[Vector3 at the feet, ...]]); free: hands that hold on to something
## that is itself solid ("L", "R", "LR") are left alone.
static func hold(m: Dictionary, sp: PhysicsDirectSpaceState3D, x: Transform3D, beside: Array = [], free := "", mask := 1) -> void:
	var P: Dictionary = m.parts
	var trunk: Transform3D = (P.Hips as Node3D).transform * (P.Torso as Node3D).transform
	var was: Array = m.get_or_add("held_off", [Vector3.ZERO, Vector3.ZERO])
	for e in 2:
		var s: String = "LR"[e]
		if free.contains(s):
			was[e] = Vector3.ZERO
			continue
		var arm: Node3D = P["Arm" + s]
		var up: Transform3D = trunk * arm.transform
		var elbow: Transform3D = up * (P["Fore" + s] as Node3D).transform
		var len: float = float(m.fore) * 0.86
		var wrist: Vector3 = elbow * Vector3(0, -len, 0)
		var tip: Vector3 = elbow * Vector3(0, -float(m.fore) * 1.08, 0)
		var S := x * up.origin
		var E := x * elbow.origin
		var W := x * wrist
		var T := x * tip
		var to := W
		var hit := false
		if sp != null:
			var q := PhysicsRayQueryParameters3D.create(S, E + (E - S).normalized() * 0.03, mask)
			var h := sp.intersect_ray(q)
			if h and (h.position as Vector3).distance_to(S) > 0.07:
				var n := _toward(h.normal, S - E)
				var by := maxf(0.0, (E - (h.position as Vector3)).dot(-n)) + ELBOW
				E += n * by                                                    # (the whole arm to that side)
				to += n * by
				T += n * by
				hit = true
			q = PhysicsRayQueryParameters3D.create(E.lerp(S, 0.05), T, mask)
			h = sp.intersect_ray(q)
			if h and (h.position as Vector3).distance_to(E) > 0.02:
				var n := _toward(h.normal, E - T)
				to += n * (maxf(0.0, (T - (h.position as Vector3)).dot(-n)) + SKIN * 0.5)
				hit = true
		for o: Vector3 in beside:
			for k in 2:
				var p := to if k == 0 else E
				if p.y < o.y + 0.75 or p.y > o.y + 1.5: continue
				var d := Vector2(p.x - o.x, p.z - o.z)
				var l := d.length()
				if l >= TRUNK or l < 0.001: continue
				d *= (TRUNK - l) / l
				to += Vector3(d.x, 0, d.y)
				hit = true
		var off := (to - W) if hit else Vector3.ZERO
		off = off.limit_length(0.42)
		if hit: met += 1
		was[e] = (was[e] as Vector3).lerp(off, 0.45)                     # (he comes up against it; he doesn't spring back)
		if (was[e] as Vector3).length_squared() < 0.00006: continue
		reach(m, s, x.affine_inverse() * (W + (was[e] as Vector3)), trunk)


static func _toward(n: Vector3, side: Vector3) -> Vector3:
	return n if n.dot(side) >= 0.0 else -n


## His wrist to that place (in his own measure), the elbow bent as much as it must be and kept to the side it was on.
static func reach(m: Dictionary, s: String, to: Vector3, trunk: Transform3D) -> void:
	var arm: Node3D = m.parts["Arm" + s]
	var a: float = (m.rest["Fore" + s] as Vector3).length()
	var d := (trunk.affine_inverse() * to - arm.position).normalized()
	var bent: Vector3 = arm.basis * Vector3(0, -a, 0)                     # (where the elbow is now)
	var out := bent - d * bent.dot(d)
	if out.length() < 0.004: out = arm.basis.z - d * arm.basis.z.dot(d)
	if out.length() < 0.004: return
	place(m, s, trunk.affine_inverse() * to, out.normalized())


## Stage 2.46: his wrist to that place in his trunk's space, his elbow the way `pole` points: or, if it or the arm on either side of it would then be in his own trunk, swung out about the line from shoulder to
## wrist only as far as it must to be clear. (Till then nothing had said where an elbow was to go, and those who had a hand at the chin or at work before them had half of the arm in the chest.)
static func place(m: Dictionary, s: String, to: Vector3, pole: Vector3) -> void:
	var arm: Node3D = m.parts["Arm" + s]
	var S: Vector3 = arm.position
	var d := to - S
	var a: float = (m.rest["Fore" + s] as Vector3).length()
	var b: float = float(m.fore) * 0.86
	var l := clampf(d.length(), absf(a - b) + 0.05, (a + b) * 0.997)
	if d.length() < 0.001: return
	d = d.normalized()
	var out := pole - d * pole.dot(d)
	if out.length() < 0.02: out = Vector3.BACK - d * d.z
	out = out.normalized()
	var c := (a * a + l * l - b * b) / (2.0 * l)
	var h := sqrt(maxf(0.0, a * a - c * c))
	if m.has("girth"):
		var least := _within(m, S, d * c + out * h, d * l)
		if least > 0.004:
			var best := out
			var away := d.cross(out) * (1.0 if d.cross(out).x * (-1.0 if s == "L" else 1.0) > 0.0 else -1.0)       # (outward first)
			for k: float in [0.25, 0.5, 0.75, 1.0, 1.3, 1.6, 1.9, -0.3, -0.7]:
				var o := out * cos(k) + away * sin(k)
				var v := _within(m, S, d * c + o * h, d * l) + 0.004 * absf(k)
				if v < least - 0.002:
					least = v
					best = o
			out = best
	var elbow := d * c + out * h
	var y := -elbow.normalized()
	var hand := d * l - elbow
	var z := out - y * out.dot(y)
	if z.length() < 0.001: return
	z = z.normalized()                                                    # (the hinge: the forearm closes toward -Z)
	arm.basis = Basis(y.cross(z), y, z)
	(m.parts["Fore" + s] as Node3D).basis = Basis(Quaternion(Vector3.DOWN, (arm.basis.inverse() * hand).normalized()))


const THICK := 0.030              # half as thick as an arm in its sleeve, about,

## How deep an arm is in his own trunk (m; 0: clear of it): at the elbow, above it and below it. S: his shoulder, e and w: elbow and wrist from there.
static func _within(m: Dictionary, S: Vector3, e: Vector3, w: Vector3) -> float:
	var g: Vector4 = m.girth
	var most := 0.0
	for p: Vector3 in [S + e * 0.5, S + e * 0.75, S + e, S + e.lerp(w, 0.33), S + e.lerp(w, 0.66), S + w]:
		if p.y > S.y + 0.02 or p.y < -0.30: continue
		var k := clampf(p.y / 0.12, 0.0, 1.0)
		var r := Vector2(lerpf(g.z, g.x, k), lerpf(g.w, g.y, k) + THICK)
		var u := Vector2(p.x / r.x, p.z / r.y)
		var q := u.length()
		if q < 1.0: most = maxf(most, (1.0 - q) * minf(r.x, r.y))
	return most


# ------------------------------------------------------------------ himself
## No arm through his own trunk, his coat or his skirts: elbows and wrists are kept outside of it all round.
static func own(m: Dictionary) -> void:
	if not m.has("girth"): return
	var P: Dictionary = m.parts
	var g: Vector4 = m.girth                                             # (half as wide and as deep, at the chest and at the hips)
	for e in 2:
		var s: String = "LR"[e]
		var arm: Node3D = P["Arm" + s]
		var fore: Transform3D = arm.transform * (P["Fore" + s] as Node3D).transform
		var w: Vector3 = fore * Vector3(0, -float(m.fore) * 0.86, 0)          # (from the waist up, in the trunk's own space)
		var S: Vector3 = arm.position
		var E: Vector3 = fore.origin - S
		if _within(m, S, E, w - S) < 0.006: continue
		if w.y <= S.y + 0.02 and w.y >= -0.30:
			var k := clampf(w.y / 0.12, 0.0, 1.0)
			var r := Vector2(lerpf(g.z, g.x, k), lerpf(g.w, g.y, k) + THICK * absf(w.z) / maxf(0.01, Vector2(w.x, w.z).length()))
			var u := Vector2(w.x / r.x, w.z / r.y)
			var l := u.length()
			if l < 1.0:                                                       # out by the nearer way, but never across him (from the very middle: to the front)
				u = u / l if l > 0.05 else Vector2(0, -1)
				w = Vector3(u.x * r.x, w.y, u.y * r.y)
		var pole := E - (w - S) * E.dot(w - S) / maxf(0.0001, (w - S).length_squared())
		if pole.length() < 0.01: pole = arm.basis.z
		place(m, s, w, pole.normalized())
