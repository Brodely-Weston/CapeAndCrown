class_name CharacterRig
## People, as they are seen and posed (rewritten in Stage 1.83). A person is put together from a "look" (Clothing.look): a body
## of a man, a woman or a child in his own build, a head, hair, perhaps a beard, and whatever he wears, each a mesh of
## its own (scripts/people.gd) shared with everybody else who has the same, all hung on one skeleton and drawn with one
## material holding his colours. wear() changes a garment at any time.
##
## They are posed as before, by turning a few joints (m.parts: Hips, Torso, Head, Arm*, Fore* from the elbow, Leg*, Shin* from
## the knee; L is his own left), which cloth_update() hands on to the skeleton: call it after posing, every frame.
## People face -Z. Arms hang along -Y from the shoulder; rotation.x > 0 swings a limb forward, while for the trunk and head
## it leans back / looks up. Lengths in m (hip_z, thigh, fore) are the body's own: his node is scaled to his height (m.scale).
## Faces are drawn by shaders/face.gdshader: different for everybody, with blinking and expressions.

const CREW_SCENE := preload("res://assets/models/crew.glb")          # what they hold: mop, hammer, crate; and the parrot
const PARTS := ["Hips", "Torso", "Head", "ArmL", "ArmR", "ForeL", "ForeR", "LegL", "LegR", "ShinL", "ShinR"]
const PERSON := preload("res://shaders/person.gdshader")
const PERSON_OUTLINE := preload("res://shaders/person_outline.gdshader")
const FACE := preload("res://shaders/face.gdshader")
const LAYERS := {"shirt": 1, "legs": 2, "feet": 3, "body": 4, "waist": 5, "over": 6, "neck": 7, "head": 8}
## Clothes that stand out so far that the arms must be held further out, by how much (tests/arms_test.gd); and steps are shorter in the narrow ones.
const CLEAR := {}
const NARROW := {"skirt": 0.62, "gown": 0.62, "high_skirt": 0.60, "wrap_robe": 0.55, "wrap_skirt": 0.55, "long_robe": 0.60, "side_robe": 0.58, "sari": 0.55, "long_tunic": 0.75, "kaftan": 0.80, "coat": 0.80}

static var _crowd: ShaderMaterial


## A person with this look (see Clothing.look). The returned node has no parent yet.
static func spawn(look: Dictionary) -> Dictionary:
	var k: String = look.kind
	var J := {}
	for n in ["Hips", "Torso", "Head", "ArmR", "ForeR", "HandR", "LegR", "ShinR", "Foot"]: J[n] = People.joint(k, n)
	var node := Node3D.new()
	node.name = "Person"
	var parts := {}
	var rest := {}
	var left := Vector3(-1, 1, 1)
	var at := {"Hips": J.Hips, "Torso": Vector3.ZERO, "Head": J.Head - J.Torso, "ArmR": J.ArmR - J.Torso, "ForeR": Vector3(0, -(J.ForeR - J.ArmR).length(), 0), "LegR": J.LegR - J.Hips, "ShinR": J.ShinR - J.LegR}
	for i in PARTS.size():
		var p: String = PARTS[i]
		var n := Node3D.new()
		n.name = p
		(node if People.PARENT[i] < 0 else parts[PARTS[People.PARENT[i]]]).add_child(n)
		n.position = at[p] if at.has(p) else at[p.trim_suffix("L") + "R"] * left
		parts[p] = n
		rest[p] = n.position
	var sk := Skeleton3D.new()
	sk.name = "Skeleton"
	for i in PARTS.size():
		sk.add_bone(PARTS[i])
		if People.PARENT[i] >= 0: sk.set_bone_parent(i, People.PARENT[i])
		sk.set_bone_rest(i, Transform3D(Basis(), rest[PARTS[i]]))
	node.add_child(sk)
	var scale: float = float(look.tall) / float(People.kind(k).head.height)
	node.scale = Vector3.ONE * scale
	var skin := ShaderMaterial.new()
	skin.shader = PERSON
	var H: Dictionary = People.kind(k).head
	skin.set_shader_parameter("neck", H.neck)
	var line := ShaderMaterial.new()
	line.shader = PERSON_OUTLINE
	line.set_shader_parameter("neck", H.neck)
	skin.next_pass = line
	var face := ShaderMaterial.new()
	face.shader = FACE
	var _face_line := ShaderMaterial.new()
	_face_line.shader = PERSON_OUTLINE
	_face_line.set_shader_parameter("face", true)
	_face_line.set_shader_parameter("neck_y", H.neck_y)
	_face_line.set_shader_parameter("skin", as_seen([look.skin])[0])
	_face_line.set_shader_parameter("cover", [Vector4(0, 9, 0, 0), Vector4(0, 9, 0, 0), Vector4(0, 9, 0, 0), Vector4(0, 9, 0, 0), Vector4(0, 9, 0, 0), Vector4(0, 9, 0, 0), Vector4(0, 9, 0, 0), Vector4(0, 9, 0, 0), Vector4(0, 9, 0, 0)])
	face.next_pass = _face_line
	var m := {"node": node, "parts": parts, "rest": rest, "look": look, "sk": sk, "scale": scale, "phase": 0.0,
		"prefix": {"man": "M", "woman": "W", "boy": "B", "girl": "G"}[look.who],
		"hip_z": J.LegR.y, "thigh": (J.ShinR - J.LegR).length(), "fore": (J.HandR - J.ForeR).length() + 0.105 * float(People.kind(k).head.g),
		"clear": 0.28, "stride": 1.0, "mat": skin, "line": line, "face": face, "meshes": {},
		"blink_t": randf_range(0.5, 4.0), "blink_a": 1.0}
	_put(m, "skin", "skin")
	_put(m, "face", "head").material_override = face
	if String(look.get("beard", "")) != "": _put(m, "beard", "beard:" + look.beard)
	_dress(m)
	return m


## One mesh of his, in his build.
static func _put(m: Dictionary, what: String, mesh: String) -> MeshInstance3D:
	var L: Dictionary = m.look
	var mi := MeshInstance3D.new()
	mi.name = what.capitalize()
	mi.mesh = People.mesh(L.kind, mesh)
	mi.skin = People.kind(L.kind).skin
	mi.material_override = m.mat
	m.sk.add_child(mi)
	mi.skeleton = NodePath("..")
	var B: Dictionary = L.get_or_add("body", Clothing.body(L.fat, L.fit))
	var to := {"thin": maxf(-B.neck, 0.0), "stout": maxf(B.neck, 0.0), "jaw": L.jaw, "nose": L.nose, "long": L.long}
	to.merge(B)
	for i in mi.get_blend_shape_count(): mi.set_blend_shape_value(i, to.get(String(mi.mesh.get_blend_shape_name(i)), 0.0))
	m.meshes[what] = mi
	return mi


## Dress him in look.wear: the meshes he hasn't on yet, his colours, what covers what, and hair or no hair under the hat.
static func _dress(m: Dictionary) -> void:
	var L: Dictionary = m.look
	for s in LAYERS:
		if m.meshes.has(s):
			(m.meshes[s] as Node).free()
			m.meshes.erase(s)
	var pal := PackedColorArray()
	pal.resize(44)
	pal.fill(Color(0.5, 0.5, 0.5))
	for i in 4: pal[i] = L.skin
	pal[36] = L.hair_col
	pal[40] = (L.hair_col as Color).darkened(0.12)
	var cover := []
	for i in 9: cover.append(Vector4(0, 9, 0, 0))
	var B: Dictionary = L.body
	var clear: float = 0.28 + 0.08 * maxf(B.belly, 0.0) + 0.04 * maxf(B.hips, 0.0)
	var stride: float = 1.0
	var hat := ""
	var more := 0.0
	for s in L.wear:
		var g: Dictionary = L.wear[s]
		if not People.has(L.kind, g.id): continue
		var e := People.entry(L.kind, g.id)
		_put(m, s, g.id)
		for i in mini(4, g.col.size()): pal[LAYERS[s] * 4 + i] = g.col[i]
		cover[LAYERS[s]] = Vector4(e.covers[0], e.covers[1], e.covers[2], e.covers[3])
		more = maxf(more, float(CLEAR.get(g.id, 0.0)))
		stride = minf(stride, NARROW.get(g.id, 1.0))
		if s == "head": hat = e.hat
	m.clear = clear + more
	m.stride = stride
	if m.meshes.has("hair"):
		(m.meshes.hair as Node).free()
		m.meshes.erase("hair")
	if hat != "full": _put(m, "hair", "hair:" + String(L.hair) + ("+" if hat == "brim" else ""))
	for mat in [m.mat, m.line]: (mat as ShaderMaterial).set_shader_parameter("pal", as_seen(pal))
	m["pal"] = pal
	for mat in [m.mat, m.line]: (mat as ShaderMaterial).set_shader_parameter("cover", cover)
	for mat in [m.face, (m.face as ShaderMaterial).next_pass]: (mat as ShaderMaterial).set_shader_parameter("capped", 90.0 if hat == "" else 50.0)
	(m.face as ShaderMaterial).set_shader_parameter("skin", as_seen([L.skin])[0])
	(m.face as ShaderMaterial).set_shader_parameter("brow_color", as_seen([(L.hair_col as Color).darkened(0.35)])[0])


## Colours as bare numbers: given a Color, the engine would turn it to linear light itself, and the shaders for people
## (shaders/screen_colour.gdshaderinc) do that at the end.
static func as_seen(cols: Variant) -> PackedVector4Array:
	var out := PackedVector4Array()
	for c: Color in cols: out.append(Vector4(c.r, c.g, c.b, 1.0))
	return out


## Put a garment on him, or (an empty one) take off what he has in that slot.
static func wear(m: Dictionary, slot: String, garment: Dictionary) -> void:
	if garment.is_empty(): m.look.wear.erase(slot)
	else: m.look.wear[slot] = garment
	_dress(m)


static func shadows(m: Dictionary, on: bool) -> void:
	for s in m.meshes: (m.meshes[s] as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on and not s in ["face", "beard", "neck", "waist"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The whole person as he stands now as one mesh in one material (shaders/crowd.gdshader): for people some way off.
static func far_mesh(m: Dictionary) -> MeshInstance3D:
	var L: Dictionary = m.look
	var h: Dictionary = People.kind(L.kind).head
	var limb := [0.0, 0.0, 0.0, 3.0, 4.0, 3.0, 4.0, 1.0, 2.0, 1.0, 2.0]
	var x: Array[Transform3D] = []
	var joint := PackedFloat32Array()
	var B: Dictionary = L.body
	var thick := func(k: String) -> float: return 1.0 + (0.18 if k != "belly" else 0.30) * float(B[k])
	var wide := [lerpf(thick.call("hips"), thick.call("belly"), 0.3), lerpf(thick.call("chest"), thick.call("belly"), 0.5), 1.0, thick.call("arms"), thick.call("arms"), thick.call("arms"), thick.call("arms"), thick.call("legs"), thick.call("legs"), thick.call("legs"), thick.call("legs")]
	for i in PARTS.size():
		var t := Transform3D()
		var n: Node = m.parts[PARTS[i]]
		while n != m.node:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		var fat: float = wide[i]
		x.append(t * Transform3D(Basis.from_scale(Vector3(fat, 1.0, fat)), Vector3.ZERO) * People.bind_pose(h, PARTS[i]).affine_inverse())
		joint.append(t.origin.y if i in [3, 4, 7, 8] else 0.0)
	for i in [5, 6, 9, 10]: joint[i] = joint[People.PARENT[i]]
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var idx := PackedInt32Array()
	for s in m.meshes:
		var name: String = "head" if s == "face" else (s if s == "skin" else ("beard:" + L.beard if s == "beard" else ("hair:" + L.hair + ("+" if People.entry(L.kind, L.wear.get("head", {}).get("id", "")).get("hat", "") == "brim" else "") if s == "hair" else L.wear[s].id)))
		var f := People.far(L.kind, name)
		var base := v.size()
		var fv: PackedVector3Array = f[0]
		var fn: PackedVector3Array = f[1]
		var fc: PackedVector2Array = f[2]
		for i in fv.size():
			var b := int(fc[i].y)
			v.append(x[b] * fv[i])
			nn.append(x[b].basis * fn[i])
			c.append(m.pal[int(fc[i].x)])
			u.append(Vector2(limb[b], joint[b]))
		for q in f[3] as PackedInt32Array: idx.append(base + q)
	for mi: MeshInstance3D in (m.parts.Hips as Node3D).find_children("*", "MeshInstance3D", true, false):      # what he carries
		if mi.mesh == null or not mi.visible: continue
		var t := Transform3D()
		var n: Node = mi
		while n != m.node:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		for i in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(i)
			var mat := mi.get_active_material(i) as ShaderMaterial
			var col = mat.get_shader_parameter("albedo") if mat else null
			var base := v.size()
			v.append_array(t * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array))
			nn.append_array(Transform3D(t.basis.orthonormalized(), Vector3.ZERO) * (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array))
			for q in (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
				c.append((col if col is Color else Color(0.5, 0.4, 0.3)))
				u.append(Vector2.ZERO)
			for q in arr[Mesh.ARRAY_INDEX] as PackedInt32Array: idx.append(base + q)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = nn
	out[Mesh.ARRAY_COLOR] = c
	out[Mesh.ARRAY_TEX_UV] = u
	out[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	if _crowd == null:
		_crowd = ShaderMaterial.new()
		_crowd.shader = preload("res://shaders/crowd.gdshader")
	am.surface_set_material(0, _crowd)
	var far := MeshInstance3D.new()
	far.mesh = am
	return far


## An arm as asked for, but never nearer the body than his clothes allow (m.clear: how far out it hangs, in radians): the less so the higher it is raised. What
## is asked for beyond that -- hands folded before him, in his lap -- is done by turning the forearm in instead, so that no sleeve goes into the coat.
static func _hold(m: Dictionary, a: Vector3, side: float, elbow: float) -> Vector3:
	var out: float = side * a.z + 0.16
	var bend := clampf((elbow - 0.3) / 0.9, 0.0, 1.0)
	var need: float = (float(m.clear) + 0.10 * bend) * (1.0 - smoothstep(0.5, 1.4, absf(a.x)))
	if out < need:
		a.y += side * minf(maxf(-side * a.z, 0.0) * 1.5, 0.75) * bend
		out = need
	return Vector3(a.x, a.y, side * out)


## Elbows: rotation.x > 0 bends the forearm forward/up (0 = straight arm).
static func pose(m: Dictionary, arm_l: Vector3, arm_r: Vector3, leg_l := 0.0, leg_r := 0.0, torso := Vector3.ZERO, head := Vector3.ZERO, bob := 0.0, knee_l := 0.0, knee_r := 0.0, elbow_l := 0.15, elbow_r := 0.15) -> void:
	var P: Dictionary = m.parts
	P.ArmL.rotation = _hold(m, arm_l, -1.0, elbow_l)
	P.ArmR.rotation = _hold(m, arm_r, 1.0, elbow_r)
	P.LegL.rotation = Vector3(leg_l, 0, 0)
	P.LegR.rotation = Vector3(leg_r, 0, 0)
	P.ShinL.rotation = Vector3(knee_l, 0, 0)            # negative bends the knee
	P.ShinR.rotation = Vector3(knee_r, 0, 0)
	P.ForeL.rotation = Vector3(elbow_l, 0, 0)
	P.ForeR.rotation = Vector3(elbow_r, 0, 0)
	P.Torso.rotation = torso
	P.Head.rotation = head
	P.Hips.position = m.rest.Hips + Vector3(0, bob, 0)


## Height of the leg joints above the ground for a thigh angle a (forward from straight down) and a knee bend b.
static func hip_height(m: Dictionary, a: float, b: float) -> float:
	var thigh: float = m.thigh
	var shin: float = float(m.hip_z) - thigh
	return thigh * cos(a) + shin * cos(a + b)


## Walk/run cycle. phase advances with distance travelled; amount 0 = standing, 1 = full stride.
## Each knee bends while its leg swings forward and straightens as the foot lands.
static func walk_pose(m: Dictionary, phase: float, amount: float, t: float, run := false) -> void:
	var s := sin(phase)
	var c := cos(phase)
	var k: float = m.stride
	var stride := (0.75 if run else 0.5) * amount * k
	var arm := (0.6 if run else 0.35) * amount
	var breathe := sin(t * 1.7) * 0.012 * (1.0 - amount)
	var lean := (0.12 if run else 0.03) * amount
	var bend := (1.1 if run else 0.65) * amount * k
	pose(m, Vector3(-s * arm, 0, 0), Vector3(s * arm, 0, 0),
		s * stride, -s * stride, Vector3(-lean, 0, 0), Vector3(lean * 0.5, 0, 0), absf(c) * 0.04 * amount * k + breathe - 0.03 * amount,
		-bend * maxf(0.0, c) - 0.08 * amount, -bend * maxf(0.0, -c) - 0.08 * amount,
		(1.3 if run else 0.25) * amount + 0.15 + 0.3 * amount * maxf(0.0, -s), (1.3 if run else 0.25) * amount + 0.15 + 0.3 * amount * maxf(0.0, s))


## Seated on a bench (seat top ~0.49 m): thighs level, knees bent, hands resting on the lap (talk gestures with them).
static func sit_pose(m: Dictionary, t: float, talk := 0.0) -> void:
	var gest := maxf(0.0, sin(t * 2.3)) * 0.9 * talk
	pose(m, Vector3(0.3, 0, 0.18), Vector3(0.3 + gest * 0.3, 0, -0.18), 1.5, 1.5, Vector3(0.05, 0, 0),
		Vector3(-0.05 + sin(t * 0.7) * 0.05, sin(t * 0.4) * 0.3, 0), 0.51 / float(m.scale) - float(m.hip_z), -1.5, -1.5, 1.05, 1.05 + gest)


## Down on one knee (right knee on the ground), e.g. hammering low; hit 0..1 swings the right arm.
static func kneel_pose(m: Dictionary, hit: float) -> void:
	# between the planted front foot and the back knee resting on the ground
	var h := (hip_height(m, 1.45, -1.45) + float(m.thigh) * cos(0.12) + 0.05) * 0.5
	pose(m, Vector3(0.5, 0, 0.3), Vector3(0.45 + hit * 0.7, 0, -0.1), 1.45, -0.12, Vector3(-0.3, 0, 0), Vector3(-0.3, 0, 0),
		h - float(m.hip_z), -1.45, -1.42, 0.7, 0.5 + hit * 1.1)


## Squatting on the heels (children at play, looking at something on the ground).
static func crouch_pose(m: Dictionary, t: float) -> void:
	var h := hip_height(m, 1.35, -2.35) + 0.02
	pose(m, Vector3(0.45 + sin(t * 2.0) * 0.1, 0, 0.2), Vector3(0.5, 0, -0.2), 1.35, 1.35, Vector3(-0.45, 0, 0), Vector3(-0.2, sin(t * 0.8) * 0.3, 0),
		h - float(m.hip_z), -2.35, -2.35, 0.8 + sin(t * 2.0) * 0.3, 0.9)


static func attach(m: Dictionary, prop: String, part: String, offset: Vector3, rot: Vector3) -> Node3D:
	var inst: Node = CREW_SCENE.instantiate()
	var p := inst.find_child(prop, true, false) as Node3D
	p.get_parent().remove_child(p)
	inst.free()
	p.owner = null
	m.parts[part].add_child(p)
	ToonMaterials.apply(p)
	p.position = offset
	p.rotation = rot
	return p


# ------------------------------------------------------------------ faces
const ARCHETYPES := {
	"M": ["calm", "calm", "stern", "cheerful", "sleepy", "cool", "stern"],
	"W": ["gentle", "gentle", "calm", "cheerful", "cool", "sleepy"],
	"B": ["genki", "cheerful", "calm", "cool"],
	"G": ["genki", "gentle", "cheerful", "calm"],
}


## Give a character a face of their own, built from common anime looks: genki (bright wide eyes, a ready grin), gentle (soft
## drooping eyes, long lashes), cool (narrow, upturned), stern (heavy, angled brows), sleepy (half-lidded), cheerful or calm; now and
## then freckles or a beauty mark. archetype "" picks one to suit. The features are the head's own (tools/people/faces.py), and
## `expr` is how his differ from the usual: amounts of the head's blend shapes.
static func randomize_face(m: Dictionary, rng: RandomNumberGenerator, archetype := "") -> void:
	var f: ShaderMaterial = m.face
	if f == null:
		return
	var k: String = m.prefix
	var female := k == "W" or k == "G"
	var child := k == "B" or k == "G"
	if archetype == "":
		var pool: Array = ARCHETYPES.get(k, ["calm"])
		archetype = pool[rng.randi() % pool.size()]
	var x := {"wide": rng.randf_range(-0.8, 0.8), "tall": rng.randf_range(-0.6, 0.6), "tilt": rng.randf_range(-0.4, 0.4), "lash": rng.randf_range(-0.1, 0.6) if female else (-0.6 if child else rng.randf_range(-0.6, 0.3)),
		"brow_up": rng.randf_range(-0.35, 0.35), "brow_in": 0.0, "thick": rng.randf_range(-0.3, 0.5) if female else rng.randf_range(-0.4, 1.0), "lid": 0.0, "smile": 0.0, "open": 0.0}
	var p := {"lips": rng.randf_range(0.0, 0.12) if k == "M" else (0.2 if child else rng.randf_range(0.30, 0.65)), "pupil_scale": rng.randf_range(0.88, 1.12), "sparkle": 0.0, "blush": 0.42 if female or child else 0.14,
		"freckles": 1.0 if rng.randf() < (0.25 if child else 0.12) else 0.0, "mole": (1.0 if rng.randf() < 0.5 else -1.0) if rng.randf() < 0.07 else 0.0}
	var iris := rng.randf_range(0.94, 1.05)
	match archetype:
		"genki": x.tall += 0.5; iris *= 1.04; p.sparkle = 1.0; p.blush = 0.42; x.smile = 0.7; x.open = 0.35 if rng.randf() < 0.3 else 0.0
		"cheerful": p.sparkle = 1.0 if rng.randf() < 0.5 else 0.0; x.smile = 0.6
		"gentle": x.tilt -= 0.8; x.lash += 0.3; p.blush = 0.38; x.smile = 0.4; x.brow_in = -0.35
		"cool": x.tilt += 0.9; x.tall -= 0.7; x.thick -= 0.4; p.blush = 0.06
		"stern": x.tilt += 0.6; x.tall -= 0.9; x.thick += 0.6; x.brow_in = 0.55; p.blush = 0.0; x.smile = -0.5 if rng.randf() < 0.4 else 0.0
		"sleepy": x.lid = rng.randf_range(0.22, 0.32)
		_: x.smile = 0.35 if rng.randf() < 0.6 else 0.0
	for key in p:
		f.set_shader_parameter(key, p[key])
	f.set_shader_parameter("iris", (Vector2(0.0094, 0.0110) if k == "M" else (Vector2(0.0121, 0.0150) if child else Vector2(0.0118, 0.0146))) * iris)
	f.set_shader_parameter("eye_top", (0.0108 if k == "M" else (0.0156 if child else 0.0152)) * (1.0 + 0.12 * float(x.tall)))
	f.set_shader_parameter("eye_color", as_seen([m.look.eye])[0])
	m["archetype"] = archetype
	m["expr"] = x
	_express(m, x)


## Bring the face to these amounts of its blend shapes (what has not changed is left alone).
static func _express(m: Dictionary, x: Dictionary) -> void:
	var mi: MeshInstance3D = m.meshes.get("face")
	if mi == null: return
	var was: Dictionary = m.get_or_add("expr_now", {})
	for i in range(6, mi.get_blend_shape_count()):
		var key := String(mi.mesh.get_blend_shape_name(i))
		var v: float = x.get(key, 0.0)
		if absf(v - float(was.get(key, 0.0))) > 0.004:
			mi.set_blend_shape_value(i, v)
			was[key] = v


## Animate a face: blinking, glancing about, and a mood — "" neutral, "smile", "happy" (^ ^ eyes), "surprised", "angry",
## "stern", "sad", "sleep" (eyes shut). talking moves the mouth.
static func face_update(m: Dictionary, delta: float, t: float, mood := "", talking := false) -> void:
	var f: ShaderMaterial = m.face
	if f == null or m.get("is_far", false):
		return
	m.blink_t -= delta
	if m.blink_t <= 0.0:
		m.blink_t = randf_range(2.0, 6.0) * (0.5 if randf() < 0.2 else 1.0)      # sometimes a double blink
		m.blink_a = 0.0
		var to := Vector2(randf_range(-0.0030, 0.0030), randf_range(-0.0010, 0.0008)) if randf() < 0.5 else Vector2.ZERO      # and the eyes turn with it
		if to != m.get("look_at", Vector2.ZERO):
			m["look_at"] = to
			f.set_shader_parameter("look", to)
	m.blink_a += delta
	var x: Dictionary = (m.get("expr", {}) as Dictionary).duplicate()
	var b: float = x.get("lid", 0.0)
	if mood == "sleep":
		b = 1.0
	elif m.blink_a < 0.16:
		b = maxf(b, 1.0 - absf(m.blink_a / 0.08 - 1.0))
	match mood:
		"happy": x.happy = 1.0; x.smile = 1.0; b = 0.0
		"smile": x.smile = 1.0
		"surprised": x.tall = float(x.get("tall", 0.0)) + 1.0; x.brow_up = 1.0; x.open = 0.45; x.smile = -0.2
		"angry": x.brow_in = 1.0; x.smile = -0.8; x.brow_up = -0.4
		"stern": x.brow_in = maxf(0.5, x.get("brow_in", 0.0))
		"sad": x.brow_in = -1.0; x.smile = -0.8; x.brow_up = 0.2
		"sleep": x.open = 0.0
	x["blink"] = b
	if talking:
		x["open"] = clampf(0.12 + 0.6 * absf(sin(t * 11.0)) * (0.6 + 0.4 * sin(t * 3.7)), 0.0, 1.0)
	_express(m, x)


## Seen from far off (or near again): one simple mesh in the place of all of his. Made the first time it is wanted.
static func set_far(m: Dictionary, on: bool) -> void:
	if m.get("is_far", false) == on: return
	m["is_far"] = on
	if on and not m.has("far"):
		m["far"] = far_mesh(m)
		(m.node as Node3D).add_child(m.far)
	if m.has("far"): (m.far as MeshInstance3D).visible = on
	(m.sk as Node3D).visible = not on
	(m.parts.Hips as Node3D).visible = not on


# ------------------------------------------------------------------ the skeleton
## Hand the joints' posture on to the skeleton his clothes hang on. Call after posing, every frame.
static func cloth_update(m: Dictionary) -> void:
	var sk: Skeleton3D = m.sk
	for i in PARTS.size(): sk.set_bone_pose(i, (m.parts[PARTS[i]] as Node3D).transform)
