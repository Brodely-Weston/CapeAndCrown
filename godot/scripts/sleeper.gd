class_name Sleeper
## Stage 2.44: somebody asleep in his bed. He lies on the mattress, not in it: his back on it, his shoulders a little raised and his neck bent, so that his head rests on the pillow; and he
## is under the blanket: it is drawn up over him in a cloth of its own, laid over the shape of him, with the sheet turned down at his chest. (He had lain at the height of the mattress by the
## middle of his body, half sunk in it, the flat blanket through him and the pillow round his head.)
## A bed: {pos: on the mattress, under his feet; yaw: from its head to its foot; w: how wide his share of it is; cover: what blanket is on it}.

const BACK := 0.088                 # from the middle of him to his back
const COLOURS := {"bed": Color(0.24, 0.38, 0.60), "bed_red": Color(0.60, 0.16, 0.14), "bed_wool": Color(0.76, 0.68, 0.54), "bed_double": Color(0.55, 0.13, 0.14)}
const LINEN := Color(0.93, 0.90, 0.82)
const PILLOW := 1.67                # from under the feet of a grown man to the middle of the pillow
const NX := 14
const NZ := 30
const FLAT := 0.066                 # how high over the mattress the made bed's own blanket is: this one lies over it

static var _mats := {}


## The posture (his node lies along the bed: rotation.x = PI / 2). stir: 0 fast asleep .. 1 about to rise.
static func pose(p: Dictionary, t: float, stir := 0.0) -> void:
	var g := float(p.get("scale", 1.0))
	CharacterRig.pose(p, Vector3(-0.02, 0, 0.17), Vector3(-0.02, 0, -0.17), 0.0, 0.0, Vector3(-0.11 + sin(t * 0.8) * 0.012, 0, 0), Vector3(-0.30, 0.22 - 0.4 * stir, 0.0), 0.0, -0.05, -0.08, 0.12, 0.10, false)
	var hips: Node3D = p.parts.Hips
	hips.position.z -= BACK * (1.0 if p.look.kind != "child" else 0.72)
	hips.position.y += PILLOW / maxf(0.5, g) - People.joint(p.look.kind, "HeadC").y          # (however tall he is, it is his head that goes on the pillow)
	CharacterRig.hand(p, "LR", "flat")


## The blanket over him, made the first time (call it when he has been put in his posture). He sleeps in his shirt: what else he wears is put by, hat and all (a wide skirt would come through
## the blanket). dressed: he has lain down as he was.
static func cover(p: Dictionary, bed: Dictionary, dressed := false) -> void:
	if p.has("cover") and is_instance_valid(p.cover): return
	if not dressed:
		p.put_by = []
		for s: String in ["head", "neck", "over", "waist", "body", "feet", "legs"]:
			if p.meshes.has(s) and (p.meshes[s] as Node3D).visible and (p.meshes.has("shirt") or s != "body"):
				(p.meshes[s] as Node3D).visible = false
				p.put_by.append(s)
	var node: Node3D = p.node
	var place := Transform3D(Basis(Vector3.UP, float(bed.yaw)), bed.pos)
	var mi := MeshInstance3D.new()
	mi.mesh = _drape(p, place, float(bed.get("w", 1.0)))
	mi.set_surface_override_material(0, _material(COLOURS.get(String(bed.get("cover", "")), COLOURS.bed_wool)))
	mi.set_surface_override_material(1, _material(LINEN))
	node.add_child(mi)
	mi.global_transform = place
	p.cover = mi


## He is up: the bed is made.
static func up(p: Dictionary) -> void:
	if p.has("cover"):
		if is_instance_valid(p.cover): (p.cover as Node).queue_free()
		p.erase("cover")
	for s: String in p.get("put_by", []): if p.meshes.has(s): (p.meshes[s] as Node3D).visible = true
	p.erase("put_by")


static func _material(c: Color) -> Material:
	if not _mats.has(c): _mats[c] = ToonMaterials.make(c, false, true)
	return _mats[c]


## Laid over him: what sticks up under it (his trunk, arms, legs, the tips of his feet) as round pieces, the cloth over the highest of them, drawn smooth between, and hanging a little down the sides.
static func _drape(p: Dictionary, place: Transform3D, w: float) -> ArrayMesh:
	var P: Dictionary = p.parts
	var inv := place.affine_inverse()
	var at := func(part: String, off := Vector3.ZERO) -> Vector3: return inv * ((P[part] as Node3D).global_transform * off)
	var k := 0.72 if p.look.kind == "child" else 1.0
	var limbs: Array = []            # [a, b, radius at a, at b]
	for s: String in ["L", "R"]:
		limbs.append([at.call("Leg" + s), at.call("Shin" + s), 0.105 * k, 0.075 * k])
		limbs.append([at.call("Shin" + s), at.call("Foot" + s), 0.075 * k, 0.065 * k])
		limbs.append([at.call("Foot" + s), at.call("Foot" + s, Vector3(0, -0.055, -0.185) * k), 0.065 * k, 0.062 * k])
		limbs.append([at.call("Arm" + s), at.call("Fore" + s), 0.075 * k, 0.062 * k])
		limbs.append([at.call("Fore" + s), at.call("Fore" + s, Vector3(0, -0.36, 0) * k), 0.062 * k, 0.05 * k])
	var hips: Vector3 = at.call("Hips")
	var chest: Vector3 = at.call("Torso", Vector3(0, 0.24, 0) * k)
	for x: float in [-0.07, 0.07]: limbs.append([hips + Vector3(x, 0, 0.16) * k, chest + Vector3(x, 0, 0), 0.125 * k, 0.13 * k])
	var top := chest.z - 0.04 * k                     # (up to under his arms)
	var end := 0.05
	for l: Array in limbs: end = maxf(end, (l[1] as Vector3).z + 0.10)
	end = clampf(end, 0.06, 0.12)                   # (to the foot of the bed, however short he is)
	var hw := w * 0.5 - 0.005
	var H := PackedFloat32Array()
	H.resize((NX + 1) * (NZ + 1))
	for j in NZ + 1:
		for i in NX + 1:
			var q := Vector2(lerpf(-hw, hw, float(i) / NX), lerpf(top, end, float(j) / NZ))
			var h := FLAT
			for l: Array in limbs:
				var a := Vector2(l[0].x, l[0].z)
				var ab := Vector2(l[1].x, l[1].z) - a
				var u := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
				var r := lerpf(l[2], l[3], u) + 0.016
				var d := q.distance_to(a + ab * u)
				if d < r: h = maxf(h, lerpf(l[0].y, l[1].y, u) + sqrt(r * r - d * d))
			H[j * (NX + 1) + i] = h
	# (cloth hangs between what it lies on: never under it)
	for pass_ in 14:
		var N := H.duplicate()
		for j in range(0, NZ + 1):
			for i in range(1, NX):
				var c := j * (NX + 1) + i
				var up_ := H[c - NX - 1] if j > 0 else H[c]
				var dn := H[c + NX + 1] if j < NZ else H[c]
				N[c] = maxf(H[c], (H[c - 1] + H[c + 1] + up_ + dn) * 0.25 - 0.0008)
		H = N
	var out := ArrayMesh.new()
	for part in 2:                                    # the blanket; and the sheet, turned down over its edge
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rows := NZ if part == 0 else 3
		var lift := 0.0 if part == 0 else 0.012
		var cols := NX + 2
		for j in rows + 1:
			for i in cols + 1:
				var e := clampi(i - 1, 0, NX)
				var h := H[j * (NX + 1) + e] + lift
				var x := lerpf(-hw, hw, float(e) / NX)
				if i == 0 or i == cols:
					h = -0.10 - lift
					x += signf(x) * (0.018 + lift)
				if part == 1 and j == rows: h -= lift * 0.9
				var z := lerpf(top, end, float(j) / NZ)
				st.set_uv(Vector2(x * 2.0, z * 2.0))
				st.add_vertex(Vector3(x, h, z))
		# (and its ends: the foot of it hangs down too, the head of it lies on him)
		var n := (rows + 1) * (cols + 1)
		for i in cols + 1:
			var e := clampi(i - 1, 0, NX)
			var x := lerpf(-hw, hw, float(e) / NX) + (signf(float(i) - 1.0) * 0.018 if i == 0 or i == cols else 0.0)
			if part == 0: st.add_vertex(Vector3(x, -0.10, end + 0.03))
			else: st.add_vertex(Vector3(x, maxf(FLAT * 0.4, H[e] - 0.05) if i > 0 and i < cols else -0.10, top - 0.022))
		for j in rows:
			for i in cols:
				var a := j * (cols + 1) + i
				for v: int in [a, a + 1, a + cols + 1, a + 1, a + cols + 2, a + cols + 1]: st.add_index(v)
		for i in cols:
			if part == 0:
				var a := rows * (cols + 1) + i
				for v: int in [a, a + 1, n + i, a + 1, n + i + 1, n + i]: st.add_index(v)
			else:
				for v: int in [n + i, n + i + 1, i, n + i + 1, i + 1, i]: st.add_index(v)
		st.generate_normals()
		st.commit(out)
	return out
