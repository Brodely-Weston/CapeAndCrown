class_name People
## Stage 1.83: the shapes people are put together from: bodies, heads, hair, beards and clothes for a man, a woman and a
## child, read from data/people/*.bin (made by tools/people/build_people.py) one mesh at a time, as each is first worn,
## and shared by everybody who wears it. The colours are the wearer's (scripts/character_rig.gd), not the mesh's.

const DIR := "res://data/people/%s.bin"
const BONES := ["Hips", "Torso", "Head", "ArmL", "ArmR", "ForeL", "ForeR", "LegL", "LegR", "ShinL", "ShinR", "FootL", "FootR"]
const PARENT := [-1, 0, 1, 1, 1, 3, 4, 0, 0, 7, 8, 9, 10]
## Stage 2.38: beyond the wrists and the balls of the feet. The hand, two joints of the forefinger, two of the other three together, two of the thumb; the toes.
## They have no nodes of their own (CharacterRig.cloth_update turns the bones): right after the thirteen, left and right by turns.
const FINE := ["HandL", "HandR", "IdxL", "IdxR", "Idx2L", "Idx2R", "FngL", "FngR", "Fng2L", "Fng2R", "ThbL", "ThbR", "Thb2L", "Thb2R", "ToeL", "ToeR",
	"ShlL", "ShlR", "ElbL", "ElbR", "ThiL", "ThiR", "KneL", "KneR",                       # Stage 2.43: half way round each of the great joints, so that cloth and skin bend in two steps;
	"CapL", "CapR", "SkFL", "SkFR", "SkBL", "SkBR", "LoFL", "LoFR", "LoBL", "LoBR", "Nck"]       # and what hangs free: the sides of a cloak, a skirt before and behind, above and below the knee
const HALF := 16                 # where in FINE the first of those is, of the cloak's and of the skirt's
const CAPE := 24
const SKIRT := 26
const NECK := 34                 # (Stage 2.44) the neck, half way from the shoulders to the head
const FINE_PARENT := [5, 6, 13, 14, 15, 16, 13, 14, 19, 20, 13, 14, 23, 24, 11, 12, 1, 1, 3, 4, 0, 0, 7, 8, 1, 1, 0, 0, 0, 0, 39, 40, 41, 42, 1]
## The parts of a body, each a blend shape of the skin and of every garment that lies on it, in amounts from about -0.6 to 1 (Clothing.body); a head has
## "thin", "stout", "jaw", "nose", "long" and its expressions (tools/people/faces.py: EXPR). Which a mesh has: its entry's "mix".
const PARTS := ["shoulders", "chest", "belly", "hips", "arms", "legs", "neck"]

static var _kinds := {}          # man|woman|child -> {head: the file's header, data, meshes, far, skin}


static func kind(k: String) -> Dictionary:
	if not _kinds.has(k):
		var f := FileAccess.open(DIR % k, FileAccess.READ)
		var n := f.get_32()
		var h: Dictionary = JSON.parse_string(f.get_buffer(n).get_string_from_utf8())
		_kinds[k] = {"head": h, "data": f.get_buffer(f.get_length() - 4 - n), "meshes": {}, "far": {}, "skin": _bind(h)}
	return _kinds[k]


static func joint(k: String, name: String) -> Vector3:
	var j: Array = kind(k).head.joints[name]
	return Vector3(j[0], j[1], j[2])


static func has(k: String, name: String) -> bool:
	return kind(k).head.meshes.has(name)


## The sole of a shoe (or a bare foot: "skin") as it was made: how high over the ground, how far back the heel and how far forward the ball of the foot, from the middle of the ankle.
static func sole(k: String, name: String) -> Vector3:
	var K := kind(k)
	var had: Dictionary = K.get_or_add("soles", {})
	if not had.has(name):
		var low := 0.03
		var back := 0.0
		var fore := 0.0
		var an := joint(k, "Foot")
		for v: Vector3 in (mesh(k, name).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array): low = minf(low, v.y)
		for v: Vector3 in (mesh(k, name).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			if v.y > low + 0.006: continue
			back = maxf(back, v.z - an.z)
			fore = maxf(fore, an.z - v.z)
		had[name] = Vector3(low, back, fore)
	return had[name]


## A garment's own entry: slot, label, hat ("", "brim", "full"), covers.
static func entry(k: String, name: String) -> Dictionary:
	return kind(k).head.meshes.get(name, {})


## Where each bone lies in the posture the meshes were made in (arms held a little out), limbs along -y.
static func bind_pose(h: Dictionary, bone: String) -> Transform3D:
	var at := func(n: String) -> Vector3: return Vector3(h.joints[n][0], h.joints[n][1], h.joints[n][2])
	var side := -1.0 if bone.ends_with("L") else 1.0
	var flip := Vector3(side, 1, 1)
	match bone.trim_suffix("L").trim_suffix("R") if bone != "Torso" else bone:
		"Arm": return Transform3D(Basis(Quaternion(Vector3.DOWN, ((at.call("ForeR") - at.call("ArmR")) * flip).normalized())), at.call("ArmR") * flip)
		"Fore": return Transform3D(Basis(Quaternion(Vector3.DOWN, ((at.call("HandR") - at.call("ForeR")) * flip).normalized())), at.call("ForeR") * flip)
		"Leg": return Transform3D(Basis(), at.call("LegR") * flip)
		"Shin": return Transform3D(Basis(), at.call("ShinR") * flip)
		"Foot": return Transform3D(Basis(), at.call("Foot") * flip)
		"Toe": return Transform3D(Basis(), at.call("ToeR") * flip)
		"Nck": return Transform3D(Basis(), at.call("Head"))
		"Shl", "Cap": return Transform3D(Basis(), at.call("ArmR") * flip)
		"Elb": return Transform3D(bind_pose(h, "Arm" + ("L" if side < 0.0 else "R")).basis, at.call("ForeR") * flip)
		"Thi", "SkF", "SkB": return Transform3D(Basis(), at.call("LegR") * flip)
		"Kne", "LoF", "LoB": return Transform3D(Basis(), at.call("ShinR") * flip)
		"Hand", "Idx", "Idx2", "Fng", "Fng2", "Thb", "Thb2": return Transform3D(bind_pose(h, "Fore" + ("L" if side < 0.0 else "R")).basis, at.call(bone.trim_suffix("L").trim_suffix("R") + "R") * flip)
	return Transform3D(Basis(), at.call(bone))


static func _bind(h: Dictionary) -> Skin:
	var s := Skin.new()
	for i in BONES.size(): s.add_bind(i, bind_pose(h, BONES[i]).affine_inverse())
	for i in FINE.size(): s.add_bind(BONES.size() + i, bind_pose(h, FINE[i]).affine_inverse())
	return s


static func _raw(k: String, name: String) -> PackedByteArray:
	var K := kind(k)
	var e: Dictionary = K.head.meshes[name]
	return (K.data as PackedByteArray).slice(int(e.at), int(e.at) + int(e.size)).decompress(int(e.raw), FileAccess.COMPRESSION_DEFLATE)


## The mesh, with its blend shapes.
static func mesh(k: String, name: String) -> ArrayMesh:
	var K := kind(k)
	if K.meshes.has(name): return K.meshes[name]
	var e: Dictionary = K.head.meshes[name]
	var b := _raw(k, name)
	var n := int(e.nv)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var o := 0
	a[Mesh.ARRAY_VERTEX] = b.slice(o, o + n * 12).to_vector3_array(); o += n * 12
	a[Mesh.ARRAY_NORMAL] = b.slice(o, o + n * 12).to_vector3_array(); o += n * 12
	a[Mesh.ARRAY_TEX_UV] = b.slice(o, o + n * 8).to_vector2_array(); o += n * 8
	a[Mesh.ARRAY_TEX_UV2] = b.slice(o, o + n * 8).to_vector2_array(); o += n * 8
	a[Mesh.ARRAY_BONES] = b.slice(o, o + n * 16).to_int32_array(); o += n * 16
	a[Mesh.ARRAY_WEIGHTS] = b.slice(o, o + n * 16).to_float32_array(); o += n * 16
	var m := ArrayMesh.new()
	m.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var base: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var shapes: Array[Array] = []
	for i in int(e.nm):
		m.add_blend_shape(e.mix[i])
		var s := []
		s.resize(Mesh.ARRAY_MAX)
		var at := b.slice(o, o + n * 12).to_vector3_array(); o += n * 12      # (how far each point moves)
		for j in n: at[j] += base[j]
		s[Mesh.ARRAY_VERTEX] = at
		s[Mesh.ARRAY_NORMAL] = a[Mesh.ARRAY_NORMAL]      # (a zero can't be stored: no change of normals)
		shapes.append(s)
	a[Mesh.ARRAY_INDEX] = b.slice(o, o + int(e.nf) * 12).to_int32_array(); o += int(e.nf) * 12
	var lods := {}
	if int(e.get("nl", 0)) > 0: lods[0.006] = b.slice(o, o + int(e.nl) * 12).to_int32_array()      # (a lighter one, taken up where 6 mm is less than a pixel)
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, shapes, lods)
	m.custom_aabb = AABB(Vector3(-1.0, -0.4, -1.0), Vector3(2.0, 2.6, 2.0))
	K.meshes[name] = m
	return m


## The same from some way off: [points, normals, [palette row, bone] of each, corners].
static func far(k: String, name: String) -> Array:
	var K := kind(k)
	if K.far.has(name): return K.far[name]
	var e: Dictionary = K.head.meshes[name]
	var b := _raw(k, name)
	var n := int(e.fv)
	var o := b.size() - n * 32 - int(e.ff) * 12
	var out := [b.slice(o, o + n * 12).to_vector3_array(), b.slice(o + n * 12, o + n * 24).to_vector3_array(), b.slice(o + n * 24, o + n * 32).to_vector2_array(), b.slice(o + n * 32).to_int32_array()]
	K.far[name] = out
	return out
