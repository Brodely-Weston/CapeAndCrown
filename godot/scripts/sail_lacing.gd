class_name SailLacing
## Stage 2.65: what holds a square sail to its yard and to its ropes: a line rove round the yard and through the head of the canvas all along it, and at
## each lower corner an iron ring in the canvas, to which the sheet is made fast. (The head of the sail had hung a hand's breadth under the yard with nothing between the two.)
## Put on whenever a ship is dressed (ToonMaterials.apply). Yard and lashings swing with Pivot_Sq<name>; what is at the corners goes with the sail when it is taken in.

const ROPE := Color(0.50, 0.41, 0.27)
const IRON := Color(0.16, 0.15, 0.15)
const EVERY := 0.42                 # metres from one turn round the yard to the next

static var _made := {}               # sail mesh -> [lashings, corners]


static func lace(root: Node) -> void:
	for piv: Node3D in root.find_children("Pivot_Sq*", "Node3D", true, false):
		if piv.has_meta("laced"): continue
		var n := String(piv.name).substr(6)
		var sail := piv.find_child("Sail_" + n, false, false) as MeshInstance3D
		var yard := piv.find_child("Yard_" + n, false, false) as MeshInstance3D
		if sail == null or yard == null: continue
		piv.set_meta("laced", true)
		if not _made.has(sail.mesh): _made[sail.mesh] = _make(sail, yard)
		var two: Array = _made[sail.mesh]
		for i in 2:
			if two[i] == null: continue
			var mi := MeshInstance3D.new()
			mi.name = ["Lacing", "Grommets"][i]
			mi.mesh = two[i]
			mi.material_override = HandProps._material()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 140.0
			(yard if i == 0 else sail).add_child(mi)


## From the points along the top of a sail in its mesh, from side to side, and its lower corners.
static func _make(sail: MeshInstance3D, yard: MeshInstance3D) -> Array:
	var v: PackedVector3Array = sail.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var bb := sail.mesh.get_aabb()
	var top := bb.end.y
	var head := {}
	for p in v: if p.y > top - 0.02: head[snappedf(p.x, 0.01)] = p
	var xs := head.keys()
	xs.sort()
	if xs.size() < 3: return [null, null]
	# how thick the yard is, along it (from its own mesh: ends and middle)
	var yb := yard.mesh.get_aabb()
	var half := yb.size.x * 0.5
	var w := half * 2.0 - 0.6
	var r0 := 0.07 + 0.004 * w
	var r1 := 0.04 + 0.002 * w
	var at := yard.transform.affine_inverse() * sail.transform          # (from the sail to the yard, as she was built)
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0: float = xs[0] + 0.06
	var x1: float = xs[-1] - 0.06
	var turns := maxi(4, roundi((x1 - x0) / EVERY))
	var last := Vector3.ZERO
	for i in turns + 1:
		var x := lerpf(x0, x1, float(i) / turns)
		var c: Vector3 = at * Vector3(x, top - 0.05, 0.0)
		c.z = (at * _on(head, xs, x)).z
		var r := lerpf(r0, r1, clampf(absf(c.x) / half, 0.0, 1.0)) + 0.012
		# up before the yard, over it and down behind, to the hole in the canvas
		var ring: Array = [c]
		for k in 9:
			var a := lerpf(-1.05, PI + 1.05, k / 8.0)
			ring.append(Vector3(c.x + 0.012 * (k - 4), sin(a) * r, -cos(a) * r))
		ring.append(c)
		HandProps._tube(s, ring, 0.013, ROPE.darkened(0.08 * (i % 2)), 5)
		if i > 0: HandProps._tube(s, [last, c], 0.010, ROPE, 4)
		last = c
	var lash := s.commit()
	# the corners, in the sail's own measure
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e: Node in sail.get_children():
		if not String(e.name).begins_with("Clew"): continue
		var c: Vector3 = (e as Node3D).position
		var ring: Array = []
		for k in 13: ring.append(c + Vector3(-signf(c.x) * 0.03, 0.03, 0) + Vector3(cos(k * TAU / 12.0) * 0.062, sin(k * TAU / 12.0) * 0.062, 0.0))
		HandProps._tube(t, ring, 0.017, IRON, 5)
	return [lash, t.commit()]


static func _on(head: Dictionary, xs: Array, x: float) -> Vector3:
	for i in xs.size() - 1:
		if x <= xs[i + 1]: return (head[xs[i]] as Vector3).lerp(head[xs[i + 1]], clampf(inverse_lerp(xs[i], xs[i + 1], x), 0.0, 1.0))
	return head[xs[-1]]
