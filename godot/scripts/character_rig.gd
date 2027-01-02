class_name CharacterRig
## People, as they are seen and posed (rewritten in Stage 1.83). A person is put together from a "look" (Clothing.look): a body
## of a man, a woman or a child in his own build, a head, hair, perhaps a beard, and whatever he wears, each a mesh of
## its own (scripts/people.gd) shared with everybody else who has the same, all hung on one skeleton and drawn with one
## material holding his colours. wear() changes a garment at any time.
##
## They are posed as before, by turning a few joints (m.parts: Hips, Torso, Head, Arm*, Fore* from the elbow, Leg*, Shin* from
## the knee, Foot* from the ankle; L is his own left), which cloth_update() hands on to the skeleton: call it after posing, every frame.
## People face -Z. Arms hang along -Y from the shoulder; rotation.x > 0 swings a limb forward, while for the trunk and head
## it leans back / looks up. Lengths in m (hip_z, thigh, fore) are the body's own: his node is scaled to his height (m.scale).
## Faces are drawn by shaders/face.gdshader: different for everybody, with blinking and expressions.

const CREW_SCENE := preload("res://assets/models/crew.glb")          # what they hold: mop, hammer, crate; and the parrot
const PARTS := ["Hips", "Torso", "Head", "ArmL", "ArmR", "ForeL", "ForeR", "LegL", "LegR", "ShinL", "ShinR", "FootL", "FootR"]
const PERSON := preload("res://shaders/person.gdshader")
const PERSON_OUTLINE := preload("res://shaders/person_outline.gdshader")
const FACE := preload("res://shaders/face.gdshader")
const LAYERS := {"shirt": 1, "legs": 2, "feet": 3, "body": 4, "waist": 5, "over": 6, "neck": 7, "head": 8}
## Clothes that stand out so far that the arms must be held further out, by how much (tests/arms_test.gd); and steps are shorter in the narrow ones.
const CLEAR := {"sari": 0.24}
const NARROW := {"skirt": 0.62, "gown": 0.62, "high_skirt": 0.60, "wrap_robe": 0.55, "wrap_skirt": 0.55, "long_robe": 0.60, "side_robe": 0.58, "sari": 0.55, "long_tunic": 0.75, "kaftan": 0.80, "coat": 0.80}

const CLOAKS := ["rain_cape", "cloak", "mantle"]          # (arms kept before him, clear of these)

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
	var at := {"Hips": J.Hips, "Torso": Vector3.ZERO, "Head": J.Head - J.Torso, "ArmR": J.ArmR - J.Torso, "ForeR": Vector3(0, -(J.ForeR - J.ArmR).length(), 0), "LegR": J.LegR - J.Hips, "ShinR": J.ShinR - J.LegR, "FootR": J.Foot - J.ShinR}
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
	var fine_rest: Array[Transform3D] = []
	for i in People.FINE.size():                          # (Stage 2.38: hands and toes)
		sk.add_bone(People.FINE[i])
		var up: int = People.FINE_PARENT[i]
		sk.set_bone_parent(PARTS.size() + i, up)
		var over: String = PARTS[up] if up < PARTS.size() else People.FINE[up - PARTS.size()]
		var r := People.bind_pose(People.kind(k).head, over).affine_inverse() * People.bind_pose(People.kind(k).head, People.FINE[i])
		fine_rest.append(r)
		sk.set_bone_rest(PARTS.size() + i, r)
		sk.set_bone_pose(PARTS.size() + i, r)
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
	rest["Foot"] = J.Foot.y
	var m := {"node": node, "parts": parts, "rest": rest, "look": look, "sk": sk, "scale": scale, "phase": 0.0,
		"prefix": {"man": "M", "woman": "W", "boy": "B", "girl": "G"}[look.who],
		"hip_z": J.LegR.y, "thigh": (J.ShinR - J.LegR).length(), "fore": (J.HandR - J.ForeR).length() + 0.105 * float(People.kind(k).head.g),
		"g": float(People.kind(k).head.g), "hipx": J.LegR.x, "foot": Vector3(J.Foot.y, 0.050 * float(People.kind(k).head.g), 0.125 * float(People.kind(k).head.g)),
		"gait": {}, "cycle": 1.4, "going": 1.4, "clear": 0.28, "stride": 1.0, "mat": skin, "line": line, "face": face, "meshes": {},
		"blink_t": randf_range(0.5, 4.0), "blink_a": 1.0,
		"hands": EASY.duplicate(), "hands_now": PackedFloat32Array(), "fine_rest": fine_rest, "toe": Vector2.ZERO,
		"neck_at": J.Head - J.Torso, "neck_up": People.joint(k, "Skull") - J.Head, "bind_arm": [People.bind_pose(H, "ArmL").basis * Vector3.DOWN, People.bind_pose(H, "ArmR").basis * Vector3.DOWN],
		"bind_fore": [(People.bind_pose(H, "ArmL").basis.inverse() * People.bind_pose(H, "ForeL").basis).get_rotation_quaternion().inverse(), (People.bind_pose(H, "ArmR").basis.inverse() * People.bind_pose(H, "ForeR").basis).get_rotation_quaternion().inverse()],
		"hang": 0, "sway": PackedFloat32Array(), "sway_t": 0}
	_put(m, "skin", "skin")
	_put(m, "face", "head").material_override = face
	if String(look.get("beard", "")) != "": _put(m, "beard", "beard:" + look.beard)
	_dress(m)
	set_gait(m, "easy")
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
	m.hang = 0
	for s in L.wear:
		var g: Dictionary = L.wear[s]
		if not People.has(L.kind, g.id): continue
		var e := People.entry(L.kind, g.id)
		_put(m, s, g.id)
		for i in mini(4, g.col.size()): pal[LAYERS[s] * 4 + i] = g.col[i]
		if s == "legs" and g.id in ["skirt", "high_skirt", "wrap_skirt", "feather_skirt"]: cover[0] = Vector4(0.09, 9, 0, 0)
		cover[LAYERS[s]] = Vector4(e.covers[0], e.covers[1], e.covers[2], e.covers[3])
		match String(e.get("hang", "")):
			"skirt": m.hang = int(m.hang) | 1
			"soft":
				m.hang = int(m.hang) | (3 if float(e.covers[3]) > 0.0 else 5)
				if s == "over": cover[LAYERS[s]].x += 10.0          # (shaders/person.gdshaderinc: a sleeve under a cloak comes out of it)
		more = maxf(more, float(CLEAR.get(g.id, 0.0)))
		stride = minf(stride, NARROW.get(g.id, 1.0))
		if s == "head": hat = e.hat
	m.clear = clear + more
	# Stage 2.43: how far out from the middle of him his clothes come, for his own arms to stay clear of (Limbs.own)
	var thick := 0.012 + (0.012 if m.meshes.has("body") else 0.0) + (0.016 if m.meshes.has("over") and not L.wear.over.id in CLOAKS else 0.0)
	var j: Vector3 = m.rest.ArmR
	m.girth = Vector4(j.x - 0.020 + thick + 0.018 * B.chest, 0.092 * float(m.g) + thick + 0.024 * B.chest, j.x - 0.026 + thick + 0.022 * maxf(B.belly, B.hips), 0.094 * float(m.g) + thick + 0.045 * maxf(B.belly, 0.0))
	var sole := People.sole(L.kind, L.wear.feet.id if m.meshes.has("feet") else "skin")
	m.foot = Vector3(float(m.rest.Foot) - sole.x, sole.y, sole.z)
	m.stride = stride
	if m.meshes.has("hair"):
		(m.meshes.hair as Node).free()
		m.meshes.erase("hair")
	if hat != "full": _put(m, "hair", "hair:" + String(L.hair) + ("+" if hat == "brim" else ""))
	# Stage 2.68: his hair keeps under his hat and out of his collar, and so does his beard
	var worn: Array = []
	for s: String in ["shirt", "body", "over", "neck"]: if m.meshes.has(s): worn.append(String(L.wear[s].id))
	for s: String in ["hair", "beard"]: if m.meshes.has(s): (m.meshes[s] as MeshInstance3D).mesh = People.fitted(L.kind, ("hair:" + String(L.hair) + ("+" if hat == "brim" else "")) if s == "hair" else "beard:" + String(L.beard), String(L.wear.head.id) if hat == "brim" and s == "hair" else "", worn)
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


## Stage 2.84: seen through his own eyes: all of him but his head, which only throws its shadow. (Call it again when he has changed his clothes.)
static func headless(m: Dictionary, on: bool) -> void:
	for s: String in m.meshes:
		if s in ["face", "hair", "beard", "head", "neck"]:
			(m.meshes[s] as MeshInstance3D).visible = not on or s in ["face", "hair", "head"]
			if on: (m.meshes[s] as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	if not on: shadows(m, true)
	for mat: ShaderMaterial in [m.mat, m.line]: mat.set_shader_parameter("no_head", 1.0 if on else 0.0)


## The whole person as he stands now as one mesh in one material (shaders/crowd.gdshader): for people some way off.
static func far_mesh(m: Dictionary) -> MeshInstance3D:
	var L: Dictionary = m.look
	var h: Dictionary = People.kind(L.kind).head
	var limb := [0.0, 0.0, 0.0, 3.0, 4.0, 3.0, 4.0, 1.0, 2.0, 1.0, 2.0, 1.0, 2.0]
	var x: Array[Transform3D] = []
	var joint := PackedFloat32Array()
	var B: Dictionary = L.body
	var thick := func(k: String) -> float: return 1.0 + (0.18 if k != "belly" else 0.30) * float(B[k])
	var wide := [lerpf(thick.call("hips"), thick.call("belly"), 0.3), lerpf(thick.call("chest"), thick.call("belly"), 0.5), 1.0, thick.call("arms"), thick.call("arms"), thick.call("arms"), thick.call("arms"), thick.call("legs"), thick.call("legs"), thick.call("legs"), thick.call("legs"), 1.0, 1.0]
	for i in PARTS.size():
		var t := Transform3D()
		var n: Node = m.parts[PARTS[i]]
		while n != m.node:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		var fat: float = wide[i]
		x.append(t * Transform3D(Basis.from_scale(Vector3(fat, 1.0, fat)), Vector3.ZERO) * People.bind_pose(h, PARTS[i]).affine_inverse())
		joint.append(t.origin.y if i in [3, 4, 7, 8] else 0.0)
	for i in [5, 6, 9, 10, 11, 12]: joint[i] = joint[People.PARENT[i]]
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
			var own: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()          # (Stage 2.46: scripts/hand_props.gd)
			for q in (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
				c.append(own[q] if not own.is_empty() else (col if col is Color else Color(0.5, 0.4, 0.3)))
				u.append(Vector2.ZERO)
			for q: int in (arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else range((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())): idx.append(base + q)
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


## Elbows: rotation.x > 0 bends the forearm forward/up (0 = straight arm). Unless ground is false (in the air, lying down) he is then let down, or lifted, until
## his feet are on the floor, and his soles laid flat on it: `lift` is only for those who are off it.
static func pose(m: Dictionary, arm_l: Vector3, arm_r: Vector3, leg_l := 0.0, leg_r := 0.0, torso := Vector3.ZERO, head := Vector3.ZERO, lift := 0.0, knee_l := 0.0, knee_r := 0.0, elbow_l := 0.15, elbow_r := 0.15, ground := true) -> void:
	var P: Dictionary = m.parts
	arms(m, arm_l, arm_r, elbow_l, elbow_r)
	P.LegL.rotation = Vector3(leg_l, 0, -0.03)
	P.LegR.rotation = Vector3(leg_r, 0, 0.03)
	P.ShinL.rotation = Vector3(knee_l, 0, 0)            # negative bends the knee
	P.ShinR.rotation = Vector3(knee_r, 0, 0)
	P.Torso.rotation = torso
	P.Head.rotation = head
	P.Hips.rotation = Vector3.ZERO
	P.Hips.position = m.rest.Hips + Vector3(0, lift, 0)
	if ground: _ground(m)
	else:
		P.FootL.rotation = Vector3(-0.35, 0, 0)
		P.FootR.rotation = Vector3(-0.35, 0, 0)


# ------------------------------------------------------------------ hands (Stage 2.38)
## What a hand is doing: [how far the fingers are closed 0 .. 1 (a fist), the forefinger, the thumb over them, turned about the forearm (radians: + palm down, when the arm
## is held out before him), the wrist bent toward the palm (radians), and toward the thumb]; first his left, then his right. Every posture that sets the arms lets the hands
## go easy again; whoever holds something says so after that. They get there by themselves in a moment (cloth_update).
const EASY := [0.22, 0.14, 0.15, 0.0, 0.06, 0.0, 0.22, 0.14, 0.15, 0.0, 0.06, 0.0]
const HANDS := {
	"easy": [0.22, 0.14, 0.15, 0.0, 0.06, 0.0], "flat": [0.03, 0.02, 0.0, 0.0, 0.0, 0.0], "fist": [0.92, 0.92, 0.85, 0.0, 0.0, 0.0],
	"grip": [0.74, 0.70, 0.75, 0.0, 0.0, 0.16],                    # round a handle
	"rope": [0.80, 0.78, 0.70, 0.55, 0.0, 0.0],                    # hauling
	"oar": [0.72, 0.72, 0.60, 1.45, 0.10, 0.0],                    # over the loom, from above
	"rung": [0.66, 0.64, 0.45, 1.25, -0.10, 0.0],                  # a ratline, a rail
	"under": [0.32, 0.30, 0.05, -0.9, 0.0, 0.0],                   # carrying from below, palm up
	"side": [0.16, 0.12, 0.0, 0.0, -0.12, 0.0],                    # against the side of a box
	"top": [0.12, 0.10, 0.10, 1.4, -0.35, 0.0],                    # laid on a table, a rail, a sill
	"chin": [0.80, 0.42, 0.25, 0.35, 0.10, 0.0],                    # his chin on it, the forefinger along the cheek
	"point": [0.90, 0.0, 0.70, 0.7, 0.0, 0.0], "pinch": [0.42, 0.52, 0.75, 0.5, 0.10, 0.0], "cup": [0.38, 0.34, 0.35, 0.0, 0.0, 0.0],
	"brow": [0.08, 0.05, 0.10, 1.5, 0.25, 0.0], "hip": [0.30, 0.28, 0.10, 1.1, 0.35, 0.0], "wave": [0.05, 0.03, 0.0, -0.4, -0.15, 0.0],
}


## His hand (s: "L" or "R", or "LR" for both) does this.
static func hand(m: Dictionary, s: String, what: String, turn := INF) -> void:
	var h: Array = HANDS[what]
	var to: Array = m.hands
	for c in s:
		var o := 0 if c == "L" else 6
		for i in 6: to[o + i] = h[i]
		if turn != INF: to[o + 3] = turn


## Stage 2.68: his hand (s) closed round a bar: a tiller, the loom of an oar, a whipstaff, the rim of a wheel. at: where on it (the middle of the bar), along: the way it runs, both in the world; r: half as thick
## as it is. The forearm is turned till the bar lies across the palm, the wrist gives the rest, the bar lies in the hand and not in the wrist, and the fingers close as far as it lets them.
## prefer: how he would rather have his hand turned (as in HANDS: 1.4 from above, 0 from the side, -0.9 from below). pole: which way his elbow goes.
static func wrap(m: Dictionary, s: String, at: Vector3, along: Vector3, r: float, prefer := 1.2, pole := Vector3.ZERO) -> void:
	var arm: Node3D = m.parts["Arm" + s]
	var trunk := arm.get_parent() as Node3D
	var e := -1.0 if s == "L" else 1.0
	if pole == Vector3.ZERO: pole = Vector3(0.30 * e, -1.0, 0.25)
	var to := trunk.to_local(at)
	var size: float = m.scale
	along = along.normalized()
	Limbs.place(m, s, to, pole)
	var turn := prefer
	var bend := 0.0
	for k in 2:
		var F: Basis = ((m.parts["Fore" + s] as Node3D).global_transform.basis).orthonormalized()
		var a := F.inverse() * along
		var flat := Vector2(a.x, a.z)
		if flat.length() > 0.25:                                      # (a bar that runs straight on from his forearm is held as it comes)
			var t := atan2(a.x, a.z)
			turn = e * t
			for o: float in [turn - TAU, turn - PI, turn + PI, turn + TAU]: if absf(o - prefer) < absf(turn - prefer): turn = o
			turn = clampf(turn, -1.5, 1.9)
			var z := Basis(Vector3.UP, e * turn) * Vector3.BACK
			bend = clampf(-asin(clampf(a.y * (1.0 if a.dot(z) >= 0.0 else -1.0), -1.0, 1.0)), -0.55, 0.55)
		var palm := F * (Basis(Vector3.UP, e * turn) * Vector3(-e, 0, 0))      # (which way it looks)
		Limbs.place(m, s, trunk.to_local(at - palm * (r + 0.016) * size), pole)
	var shut := clampf(1.04 - r * 7.5, 0.45, 0.94)
	var h: Array = m.hands
	var o_ := 0 if s == "L" else 6
	h[o_] = shut
	h[o_ + 1] = shut * 0.97
	h[o_ + 2] = clampf(shut * 0.95, 0.4, 0.9)
	h[o_ + 3] = turn
	h[o_ + 4] = 0.0
	h[o_ + 5] = bend


## The bones of the hands and toes, from what was asked of them. Nothing is done for hands that are where they should be.
static func _fine(m: Dictionary) -> void:
	var sk: Skeleton3D = m.sk
	var now: PackedFloat32Array = m.hands_now
	var to: Array = m.hands
	var P: Dictionary = m.parts
	var N := PARTS.size()
	var rest: Array = m.fine_rest
	var fresh := now.is_empty()
	if fresh: now.resize(12)
	for e in 2:
		var o := e * 6
		var moved := fresh
		for i in 6:
			var d := float(to[o + i]) - now[o + i]
			if absf(d) > 0.012:
				now[o + i] += d if fresh else d * 0.22
				moved = true
		if not moved and absf(now[o + 3]) < 0.02: continue
		var s := -1.0 if e == 0 else 1.0                      # (which way the palm is: a right hand's to the left)
		var twist := -s * now[o + 3]
		if absf(now[o + 3]) >= 0.02:                          # half of the turn is made by the forearm
			var f: Transform3D = (P[PARTS[5 + e]] as Node3D).transform
			sk.set_bone_pose_rotation(5 + e, (f.basis * Basis(Vector3.UP, -twist * 0.5)).get_rotation_quaternion())
		if not moved: continue
		sk.set_bone_pose_rotation(N + e, Quaternion(Vector3.UP, -twist * 0.5) * Quaternion(Vector3.BACK, -s * now[o + 4]) * Quaternion(Vector3.RIGHT, now[o + 5]))
		var a := now[o]
		var b := now[o + 1]
		var t := now[o + 2]
		sk.set_bone_pose_rotation(N + 2 + e, Quaternion(Vector3.BACK, -s * b * 1.35) * Quaternion(Vector3.RIGHT, 0.05 * (1.0 - b)))
		sk.set_bone_pose_rotation(N + 4 + e, Quaternion(Vector3.BACK, -s * b * 1.75))
		sk.set_bone_pose_rotation(N + 6 + e, Quaternion(Vector3.BACK, -s * a * 1.40) * Quaternion(Vector3.RIGHT, -0.04 * (1.0 - a)))
		sk.set_bone_pose_rotation(N + 8 + e, Quaternion(Vector3.BACK, -s * a * 1.80))
		sk.set_bone_pose_rotation(N + 10 + e, Quaternion(Vector3.UP, s * t * 0.75) * Quaternion(Vector3.BACK, -s * t * 0.75))
		sk.set_bone_pose_rotation(N + 12 + e, Quaternion(Vector3.BACK, -s * t * 0.85))
	m.hands_now = now
	# the toes stay on the ground when the heel has left it
	var was: Vector2 = m.toe
	var toe := Vector2.ZERO
	for e in 2:
		var s: String = "LR"[e]
		var sole := (P["Hips"] as Node3D).rotation.x + (P["Leg" + s] as Node3D).rotation.x + (P["Shin" + s] as Node3D).rotation.x + (P["Foot" + s] as Node3D).rotation.x
		toe[e] = clampf(-wrapf(sole, -PI, PI) - 0.10, 0.0, 0.85)
		if absf(toe[e] - was[e]) > 0.02: sk.set_bone_pose_rotation(N + 14 + e, Quaternion(Vector3.RIGHT, toe[e]))
		else: toe[e] = was[e]
	m.toe = toe


## Stage 2.87: on a ladder, after walk_pose(): leaning to it, his hands on the treads before his chest. much: less of it as he comes to the top, where there is nothing left to hold.
static func rungs(m: Dictionary, phase: float, much := 1.0) -> void:
	if much < 0.05: return
	var k := sin(phase)
	arms(m, Vector3((1.15 + 0.35 * k) * much, 0, 0.10), Vector3((1.15 - 0.35 * k) * much, 0, -0.10), 0.35 - 0.22 * k * much, 0.35 + 0.22 * k * much)
	if much > 0.5: hand(m, "LR", "rung")
	m.parts.Torso.rotation.x = -0.16 * much


static func arms(m: Dictionary, arm_l: Vector3, arm_r: Vector3, elbow_l := 0.15, elbow_r := 0.15) -> void:
	var P: Dictionary = m.parts
	for i in 12: m.hands[i] = EASY[i]
	if m.has("grips"):                                        # (a tool or a weapon in it, and it is closed)
		for s: String in m.grips:
			for it: Variant in m.grips[s]:
				if is_instance_valid(it) and (it as Node3D).visible: hand(m, s, "grip")
	P.ArmL.rotation = _hold(m, arm_l, -1.0, elbow_l)
	P.ArmR.rotation = _hold(m, arm_r, 1.0, elbow_r)
	P.ForeL.rotation = Vector3(elbow_l, 0, 0)
	P.ForeR.rotation = Vector3(elbow_r, 0, 0)


## Height of the leg joints above the ground for a thigh angle a (forward from straight down) and a knee bend b.
static func hip_height(m: Dictionary, a: float, b: float) -> float:
	var thigh: float = m.thigh
	var shin: float = float(m.hip_z) - thigh
	return thigh * cos(a) + shin * cos(a + b)


# ------------------------------------------------------------------ feet on the floor (Stage 1.92)
## How far below his ankle the lowest point of his sole is, the foot turned up by `pitch` (toes up > 0): the heel, or the ball of the foot.
static func _sole(m: Dictionary, pitch: float) -> float:
	var f: Vector3 = m.foot                    # (ankle's height, heel behind it, ball before it)
	return f.x * cos(pitch) + maxf(f.y * sin(pitch), -f.z * sin(pitch))


## Let him down until whatever is lowest -- a sole, or a knee -- is on the ground, soles flat as far as the ankles allow; a foot that hangs a little above it is set down.
static func _ground(m: Dictionary) -> void:
	var P: Dictionary = m.parts
	var low := INF
	var hang := [0.0, 0.0]
	for i in 2:
		var s: String = "LR"[i]
		var leg: Transform3D = (P.Hips as Node3D).transform * (P["Leg" + s] as Node3D).transform
		var shin: Transform3D = leg * (P["Shin" + s] as Node3D).transform
		var lean: float = (P["Leg" + s] as Node3D).rotation.x + (P["Shin" + s] as Node3D).rotation.x
		var turn := clampf(-lean, -0.95, 0.7)
		(P["Foot" + s] as Node3D).rotation = Vector3(turn, 0, 0)
		hang[i] = minf((shin * (m.rest["Foot" + s] as Vector3)).y - _sole(m, lean + turn), shin.origin.y - 0.055 * float(m.g))
		low = minf(low, hang[i])
	P.Hips.position.y -= low
	for i in 2:
		var d: float = hang[i] - low
		if d < 0.004 or d > 0.09: continue
		var s: String = "LR"[i]
		var shin: Transform3D = (P.Hips as Node3D).transform * (P["Leg" + s] as Node3D).transform * (P["Shin" + s] as Node3D).transform
		var foot: Transform3D = shin * (P["Foot" + s] as Node3D).transform
		_reach(m, i, foot.origin - Vector3(0, d * (1.0 - smoothstep(0.03, 0.09, d)), 0), foot.basis.get_euler().x, 0.0)


## Leg i (0 his left) so bent and turned that its ankle is at `to`, and the foot turned up by `pitch` and outward by `out`, as seen from where he stands,
## wherever his hips are. As far as the leg reaches.
static func _reach(m: Dictionary, i: int, to: Vector3, pitch: float, out: float) -> void:
	var P: Dictionary = m.parts
	var s: String = "LR"[i]
	var side := -1.0 if i == 0 else 1.0
	var hips: Transform3D = (P.Hips as Node3D).transform
	var d: Vector3 = hips.affine_inverse() * to - (P["Leg" + s] as Node3D).position
	var turn := Basis(Vector3.UP, -side * out * 0.6)              # (knees point the way the feet do, more or less)
	d = turn.inverse() * d
	var T: Vector3 = m.rest["Shin" + s]
	var S: Vector3 = m.rest["Foot" + s]
	var A := T.y * S.y + T.z * S.z
	var B := T.z * S.y - T.y * S.z
	var r := sqrt(A * A + B * B)
	var e := clampf((d.length_squared() - T.length_squared() - S.length_squared()) * 0.5 / r, -0.95, 0.99985)
	var k := atan2(B, A) - acos(e)
	var v := T + Vector3(0, S.y * cos(k) - S.z * sin(k), S.y * sin(k) + S.z * cos(k))
	var rz := asin(clampf(d.x / Vector2(v.x, v.y).length(), -0.7, 0.7)) - atan2(v.x, -v.y)
	var y := v.x * sin(rz) + v.y * cos(rz)
	var rx := wrapf(atan2(d.z, d.y) - atan2(v.z, y), -PI, PI)
	(P["Leg" + s] as Node3D).basis = turn * Basis(Vector3.RIGHT, rx) * Basis(Vector3.BACK, rz)
	(P["Shin" + s] as Node3D).basis = Basis(Vector3.RIGHT, k)
	var above: Basis = hips.basis * (P["Leg" + s] as Node3D).basis * (P["Shin" + s] as Node3D).basis
	(P["Foot" + s] as Node3D).basis = above.inverse() * Basis(Vector3.UP, -side * out) * Basis(Vector3.RIGHT, pitch)


## Ways of walking. pace: how fast, against others; step: how long the steps, against others at that speed; lift: how high the feet; drop: how much he sinks at the knees;
## sway, roll, twist: his hips from side to side, dipping, and turning; arm, elbow, out: the swing of the arms, their bend, how far out they are held; lean, nod: trunk and head
## forward; wide, toe: how far apart the feet, how far turned out; strut: chest from side to side; hold: what he does with his arms instead ("front", "skirt").
const GAITS := {
	"easy": {},
	"brisk": {"pace": 1.14, "step": 1.06, "arm": 0.46, "elbow": 0.45, "lean": 0.07, "lift": 1.15, "twist": 0.10},
	"stroll": {"pace": 0.80, "step": 0.96, "arm": 0.24, "elbow": 0.12, "lean": -0.02, "sway": 0.022, "roll": 0.05, "toe": 0.20},
	"swagger": {"pace": 0.94, "step": 0.97, "arm": 0.36, "elbow": 0.42, "out": 0.17, "lean": 0.0, "sway": 0.042, "roll": 0.075, "wide": 1.5, "toe": 0.28, "strut": 0.09, "drop": 0.022},
	"stately": {"pace": 0.76, "step": 0.90, "lean": -0.05, "nod": 0.03, "sway": 0.012, "roll": 0.02, "twist": 0.03, "toe": 0.24, "drop": 0.008, "arm": 0.17, "elbow": 0.24},
	"demure": {"pace": 0.88, "step": 0.88, "arm": 0.16, "lean": 0.01, "sway": 0.020, "roll": 0.055, "wide": 0.72, "toe": 0.06, "drop": 0.010, "hold": "front"},
	"graceful": {"pace": 0.92, "step": 0.97, "arm": 0.30, "elbow": 0.22, "out": 0.05, "lean": -0.01, "sway": 0.030, "roll": 0.085, "twist": 0.12, "wide": 0.62, "toe": 0.10, "drop": 0.010},
	"skirts": {"pace": 1.02, "step": 0.94, "arm": 0.26, "elbow": 0.25, "sway": 0.022, "roll": 0.06, "wide": 0.75, "hold": "skirt"},
	"shuffle": {"pace": 0.62, "step": 0.72, "lift": 0.35, "arm": 0.12, "elbow": 0.55, "lean": 0.20, "nod": -0.12, "sway": 0.020, "roll": 0.03, "wide": 1.2, "toe": 0.26, "drop": 0.045},
	"weary": {"pace": 0.76, "step": 0.90, "lift": 0.6, "arm": 0.20, "elbow": 0.06, "lean": 0.13, "nod": 0.18, "sway": 0.026, "roll": 0.05, "drop": 0.035, "toe": 0.18},
	"march": {"pace": 1.0, "step": 1.05, "arm": 0.30, "elbow": 0.04, "lean": -0.03, "sway": 0.006, "roll": 0.015, "twist": 0.05, "wide": 0.9, "toe": 0.16, "drop": 0.014, "lift": 1.25},
	"laden": {"pace": 0.86, "step": 0.84, "lean": -0.08, "sway": 0.028, "roll": 0.04, "twist": 0.02, "wide": 1.45, "toe": 0.24, "drop": 0.040},
	"skip": {"pace": 1.08, "step": 1.10, "arm": 0.62, "elbow": 0.55, "out": 0.10, "lean": 0.03, "lift": 1.9, "sway": 0.016, "roll": 0.05, "strut": 0.10, "drop": 0.030},
	"scamper": {"pace": 1.18, "step": 0.86, "arm": 0.48, "elbow": 0.95, "out": 0.08, "lean": 0.11, "lift": 1.4, "drop": 0.030},
}
const GAIT := {"pace": 1.0, "step": 1.0, "lift": 1.0, "drop": 0.022, "sway": 0.018, "roll": 0.04, "twist": 0.08, "arm": 0.36, "elbow": 0.25, "out": 0.0, "lean": 0.03, "nod": 0.0, "wide": 1.0, "toe": 0.12, "strut": 0.0, "hold": ""}


## Give him a way of walking, a little his own (rng).
static func set_gait(m: Dictionary, name: String, rng: RandomNumberGenerator = null) -> void:
	var g := GAIT.duplicate()
	g.merge(GAITS[name], true)
	if rng:
		for k in ["pace", "step"]: g[k] *= rng.randf_range(0.95, 1.05)
		for k in ["lift", "arm", "sway", "roll", "twist", "toe", "wide"]: g[k] *= rng.randf_range(0.82, 1.18)
		g.lean += rng.randf_range(-0.015, 0.02)
	g["name"] = name
	m["gait"] = g


## He has gone `dist` metres at `speed` (m/s): how much further on in his step that brings him (add it to his phase; two steps are TAU). The faster the longer the
## steps, as people do; and the longer the legs.
static func steps(m: Dictionary, dist: float, speed: float) -> float:
	var leg: float = float(m.hip_z) * float(m.scale)
	var c: float = 1.05 * sqrt(clampf(speed, 0.02, 8.0) * leg / 0.87) * float(m.gait.step) * float(m.stride)
	c = minf(c, 0.98 * leg / _down(speed)) * (1.0 - 0.38 * float(m.get("stoop", 0.0)))      # (bent low: short steps)
	var was: float = m.cycle
	m.cycle = lerpf(was, c, 0.25) if absf(c - was) < 0.6 * was else c            # (metres to two steps)
	m.going = speed
	return dist / float(m.cycle) * TAU


## The rise of the ground he walks on, from how he has come up or down of late (stairs count as the slope they make): for his feet, and how he leans.
static func on_slope(m: Dictionary, at: Vector3, delta: float) -> void:
	var was: Vector3 = m.get("was_at", at)
	m["was_at"] = at
	var far_ := Vector2(at.x - was.x, at.z - was.z).length()
	var s := 0.0
	if far_ > 0.0005 and far_ < 0.6: s = clampf((at.y - was.y) / far_, -0.7, 0.7)
	m["slope"] = lerpf(float(m.get("slope", 0.0)), s, minf(1.0, delta * (7.0 if far_ > 0.0005 else 3.0)))


## The share of a step for which a foot is on the ground: three fifths walking, a good third at a run.
static func _down(speed: float) -> float:
	return lerpf(0.60, 0.36, pow(clampf((speed - 2.0) / 3.5, 0.0, 1.0), 0.45))


## Where a foot is in the step, u = 0..1 from its landing: [how far forward of the hips the ankle is, its height over the floor, how far the toes are up].
## On the floor for the share `on` of it, passing under him exactly as fast as he goes: the heel first, then flat, then rolled off the ball of the foot; and then swung forward.
static func _tread(m: Dictionary, u: float, c: float, on: float, lift: float, roll: float) -> Vector3:
	var f: Vector3 = m.foot
	var front := c * on * 0.38 + 0.02
	var land := 0.30 * roll
	var off := -0.85 * roll
	if u < on:
		var z := front - c * u
		var p := 0.0
		if u < on * 0.16: p = land * (1.0 - smoothstep(0.0, on * 0.16, u))
		elif u > on * 0.52: p = off * pow((u - on * 0.52) / (on * 0.48), 1.6)
		if p >= 0.0: return Vector3(z - f.y + f.y * cos(p) - f.x * sin(p), f.x * cos(p) + f.y * sin(p), p)
		return Vector3(z + f.z - f.z * cos(p) - f.x * sin(p), f.x * cos(p) - f.z * sin(p), p)
	var v := (u - on) / (1.0 - on)
	var from := _tread(m, on - 0.0001, c, on, lift, roll)
	var to := _tread(m, 0.0, c, on, lift, roll)
	var h := -c * (1.0 - on) * 0.55                                          # (leaves and comes down at the pace of the floor, nearly)
	var v2 := v * v
	var v3 := v2 * v
	var x := from.x * (2 * v3 - 3 * v2 + 1) + h * (v3 - 2 * v2 + v) + to.x * (3 * v2 - 2 * v3) + h * (v3 - v2)
	var pitch := lerpf(from.z, to.z, smoothstep(0.0, 0.85, v))
	var y := lerpf(from.y, to.y, smoothstep(0.0, 1.0, v)) + lift * sin(PI * pow(v, 0.8))
	return Vector3(x, maxf(y, _sole(m, pitch) + minf(lift, 0.03) * 0.5 * sin(PI * v)), pitch)


## Walk/run cycle. phase advances with distance travelled (steps() says by how much); amount 0 = standing, 1 = under way. The feet lead: each is set down, stays where it is while
## he passes over it, and is swung forward again; the hips ride as high as the legs allow, and the legs are bent to fit.
static func walk_pose(m: Dictionary, phase: float, amount: float, t: float, run := false) -> void:
	var P: Dictionary = m.parts
	var G: Dictionary = m.gait
	if amount < 0.02:
		_stand(m, t, 0.0, phase)
		arms(m, Vector3(0.02, 0, 0), Vector3(0.02, 0, 0), 0.17, 0.17)
		if float(m.get("stoop", 0.0)) > 0.0: _bow(m, m.stoop, 0.0)
		return
	var v: float = m.going
	var fast := clampf((v - 2.0) / 3.5, 0.0, 1.0)                    # 0 walking .. 1 running
	var on := _down(v)
	var c: float = float(m.cycle) / float(m.scale)
	var small := clampf(c / 1.1, 0.0, 1.0)
	var go := smoothstep(0.0, 0.35, amount)
	var lift := lerpf(0.035, 0.13, fast) * float(G.lift) * small * float(m.g)
	var roll := lerpf(1.0, 0.75, fast) * small * minf(1.0, float(G.lift) + 0.2)
	var u := fposmod(phase / TAU - 0.25, 1.0)
	var beat := sin(u * TAU)                                          # > 0 while he stands on the left
	var swing := cos(u * TAU)                                         # > 0 while the left foot is forward
	var calm := 1.0 - 0.45 * fast
	var hips: Node3D = P.Hips
	hips.rotation = Vector3(-0.06 * fast, -float(G.twist) * swing * small, -float(G.roll) * beat * calm * small)
	hips.position = m.rest.Hips
	var slope: float = clampf(m.get("slope", 0.0), -0.6, 0.6)
	var x: float = m.hipx * lerpf(float(G.wide), 0.55, fast)
	var way := float(G.sway) * calm * small + (float(m.hipx) - x) * 0.25
	var feet: Array = []
	for i in 2:
		var q := _tread(m, fposmod(u + 0.5 * i, 1.0), c, on, lift, roll)
		if go < 1.0: q = q.lerp(Vector3(0.0, (m.foot as Vector3).x, 0.0), 1.0 - go)
		feet.append([Vector3((-1.0 if i == 0 else 1.0) * lerpf(m.hipx, x, go), q.y + q.x * slope, -q.x), q.z + atan(slope) * 0.8])
	# as high as the legs allow: the longer reach of the two decides, and he never quite straightens up
	var lim: float = (m.rest.ShinR as Vector3).length() + (m.rest.FootR as Vector3).length() - 0.004
	var top: float = float(m.hip_z) - lerpf(float(G.drop), 0.055, fast)
	var high := top
	for i in 2:
		var at: Vector3 = feet[i][0]
		var hip: Vector3 = hips.transform * (P["LegL" if i == 0 else "LegR"] as Node3D).position
		var dx := at.x - hip.x + way * beat
		var dz := at.z - hip.z
		var h: float = at.y + sqrt(maxf(lim * lim - dx * dx - dz * dz, 0.09)) - (hip.y - float(m.hip_z))
		var w := clampf(0.5 + 0.5 * (h - high) / 0.05, 0.0, 1.0)       # (the lower of the two, without a corner)
		high = lerpf(h, high, w) - 0.05 * w * (1.0 - w)
	high += 0.035 * fast * cos(2.0 * TAU * (u - on * 0.5 - 0.25)) * small            # a runner's spring
	hips.position += Vector3(-way * beat, high - float(m.hip_z), 0)
	var low: float = m.get("stoop", 0.0)
	if low > 0.0: _lower(m, low)
	for i in 2: _reach(m, i, feet[i][0], feet[i][1], float(G.toe) * (1.0 - 0.6 * fast))
	# above the hips
	var lean: float = lerpf(float(G.lean), 0.20, fast) * small + slope * 0.35
	P.Torso.rotation = Vector3(-lean, float(G.twist) * swing * small * 1.9 + float(G.strut) * swing * 0.5, float(G.roll) * beat * calm * small * 0.8 - float(G.strut) * 0.5 * beat)
	P.Head.rotation = Vector3(lean * 0.6 - float(G.nod), -float(G.twist) * swing * small * 0.9, float(G.strut) * 0.3 * beat)
	var a := lerpf(float(G.arm), 0.72, fast) * small
	var e := lerpf(float(G.elbow), 1.45, fast)
	var out := float(G.out)
	var al := Vector3(-swing * a + 0.04, 0, -out)
	var ar := Vector3(swing * a + 0.04, 0, out)
	var el := e + 0.35 * a * maxf(0.0, -swing)
	var er := e + 0.35 * a * maxf(0.0, swing)
	if fast < 0.35:
		match ("front" if m.look.wear.get("over", {}).get("id", "") in CLOAKS else G.hold):
			"front": al = Vector3(0.20, 0, 0.35); ar = Vector3(0.20, 0, -0.35); el = 1.02 + 0.02 * beat; er = 1.08 + 0.02 * beat
			"skirt": al = Vector3(0.16 + 0.04 * swing, 0, -0.12); el = 0.42
	arms(m, al, ar, el, er)
	if low > 0.0: _bow(m, low, swing * small)


# ------------------------------------------------------------------ stooping (Stage 2.48)
## m.stoop: how far down he is bent, 0 (upright) .. 1 (as low as he can still walk), for low doors and eaves: his knees bend, his seat goes back over his heels, his trunk comes forward and his face
## stays up. The feet are set as for any step (_reach), so nothing slides. How high he is then: tall_at().
const LOW := [[0.0, 1.0], [0.25, 0.97], [0.375, 0.945], [0.5, 0.91], [0.625, 0.87], [0.75, 0.815], [0.875, 0.755], [1.0, 0.68]]            # [stoop, his height against his height upright] (tests/stoop_test.gd measures it)

static func _lower(m: Dictionary, k: float) -> void:
	var g: float = m.hip_z
	(m.parts.Hips as Node3D).position += Vector3(0, -g * (0.10 * k + 0.24 * k * k), g * (0.17 * k + 0.05 * k * k))
	(m.parts.Hips as Node3D).rotation.x -= 0.42 * k


static func _bow(m: Dictionary, k: float, swing: float, arms_too := true) -> void:
	var P: Dictionary = m.parts
	P.Torso.rotation.x -= 0.62 * k + 0.26 * k * k
	P.Head.rotation.x += 0.72 * k + 0.34 * k * k
	if not arms_too: return
	# (his hands hang before him, or go to his knees)
	var a := Vector3(0.62 * k, 0, 0.10 * k)
	var h := clampf(k * 1.6, 0.0, 1.0)
	P.ArmL.rotation = (P.ArmL.rotation as Vector3).lerp(_hold(m, a + Vector3(-swing * 0.22, 0, 0), -1.0, 0.7), h)
	P.ArmR.rotation = (P.ArmR.rotation as Vector3).lerp(_hold(m, Vector3(a.x + swing * 0.22, 0, -a.z), 1.0, 0.7), h)
	P.ForeL.rotation = (P.ForeL.rotation as Vector3).lerp(Vector3(0.7, 0, 0), h)
	P.ForeR.rotation = (P.ForeR.rotation as Vector3).lerp(Vector3(0.7, 0, 0), h)


## How high he is, bent so far, against how tall he is.
static func tall_at(k: float) -> float:
	for i in range(1, LOW.size()):
		if k <= float(LOW[i][0]): return lerpf(LOW[i - 1][1], LOW[i][1], inverse_lerp(LOW[i - 1][0], LOW[i][0], k))
	return LOW[-1][1]


## How far he must bend to have his head this far (metres) from the floor or lower. 1.0 if it takes more than he can.
static func stoop_for(m: Dictionary, clear: float) -> float:
	var r := clear / maxf(0.4, float(m.look.tall) + (0.06 if m.look.wear.has("head") else 0.0))
	for i in range(1, LOW.size()):
		if r >= float(LOW[i][1]): return lerpf(LOW[i - 1][0], LOW[i][0], clampf(inverse_lerp(LOW[i - 1][1], LOW[i][1], r), 0.0, 1.0))
	return 1.0


## Standing: both feet on the floor where they are, a little turned out, his weight now on the one and now on the other; and he breathes, from the waist up. bend: his knees.
static func _stand(m: Dictionary, t: float, bend := 0.0, own := 0.0) -> void:
	var P: Dictionary = m.parts
	var hips: Node3D = P.Hips
	var w := clampf(sin(t * 0.23 + own * 1.7) * 2.2, -1.0, 1.0)              # (a few seconds on each)
	w = w * (1.5 - 0.5 * w * w)
	hips.rotation = Vector3(0, 0.05 * w, 0.045 * w)
	hips.position = m.rest.Hips + Vector3(0.024 * w, -0.013 - bend, 0)
	if float(m.get("stoop", 0.0)) > 0.0: _lower(m, m.stoop)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var ease_ := maxf(0.0, -w * side)                                     # the foot he isn't on is a little forward
		_reach(m, i, Vector3(side * float(m.hipx) * (1.02 + 0.12 * ease_), (m.foot as Vector3).x, -0.05 * ease_ * float(m.g)), 0.0, 0.16 + 0.12 * ease_)
	var air := sin(t * 1.5 + own)
	P.Torso.rotation = Vector3(0.012 * air, -0.04 * w, -0.055 * w)
	P.Head.rotation = Vector3(-0.012 * air, 0, 0.015 * w)


## Standing with something for the arms to do, and the trunk and head turned as told.
static func stand_pose(m: Dictionary, t: float, arm_l: Vector3, arm_r: Vector3, elbow_l: float, elbow_r: float, torso := Vector3.ZERO, head := Vector3.ZERO, bend := 0.0) -> void:
	_stand(m, t, bend, float(m.get("id", 0)))
	m.parts.Torso.rotation += torso
	m.parts.Head.rotation += head
	arms(m, arm_l, arm_r, elbow_l, elbow_r)
	if float(m.get("stoop", 0.0)) > 0.0: _bow(m, m.stoop, 0.0, false)


## Seated on a bench (seat top ~0.49 m): thighs level, hands resting on the lap (talk gestures with them), the feet on the floor if they reach it.
static func sit_pose(m: Dictionary, t: float, talk := 0.0) -> void:
	var gest := maxf(0.0, sin(t * 2.3)) * 0.9 * talk
	var P: Dictionary = m.parts
	pose(m, Vector3(0.3, 0, 0.18), Vector3(0.3 + gest * 0.3, 0, -0.18), 1.5, 1.5, Vector3(0.05 + 0.012 * sin(t * 1.5), 0, 0),
		Vector3(-0.05 + sin(t * 0.7) * 0.05, sin(t * 0.4) * 0.3, 0), 0.51 / float(m.scale) - float(m.hip_z), -1.5, -1.5, 1.05, 1.05 + gest, false)
	if P.Hips.position.y + (m.rest.LegR as Vector3).y < (m.rest.FootR as Vector3).length() + (m.foot as Vector3).x + 0.09:
		for i in 2: _reach(m, i, Vector3((-1.0 if i == 0 else 1.0) * float(m.hipx) * 1.25, (m.foot as Vector3).x, -float(m.thigh) * (0.98 if i == 0 else 0.86)), 0.0, 0.14)


## Down on one knee (right knee on the ground), e.g. hammering low; hit 0..1 swings the right arm.
static func kneel_pose(m: Dictionary, hit: float) -> void:
	pose(m, Vector3(0.5, 0, 0.3), Vector3(0.45 + hit * 0.7, 0, -0.1), 1.45, -0.12, Vector3(-0.3, 0, 0), Vector3(-0.3, 0, 0), 0.0, -1.45, -1.42, 0.7, 0.5 + hit * 1.1)


## Squatting on the heels (children at play, looking at something on the ground).
static func crouch_pose(m: Dictionary, t: float) -> void:
	pose(m, Vector3(0.45 + sin(t * 2.0) * 0.1, 0, 0.2), Vector3(0.5, 0, -0.2), 1.35, 1.35, Vector3(-0.45, 0, 0), Vector3(-0.2, sin(t * 0.8) * 0.3, 0),
		0.0, -2.35, -2.35, 0.8 + sin(t * 2.0) * 0.3, 0.9)


static func attach(m: Dictionary, prop: String, part: String, offset: Vector3, rot: Vector3) -> Node3D:
	var inst: Node = CREW_SCENE.instantiate()
	var p := inst.find_child(prop, true, false) as Node3D
	p.get_parent().remove_child(p)
	inst.free()
	p.owner = null
	m.parts[part].add_child(p)
	if part.begins_with("Fore") or part.begins_with("Arm"): (m.get_or_add("grips", {}).get_or_add(part.right(1), []) as Array).append(p)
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


## The same face as somebody else's (his picture: scripts/portraits.gd).
static func copy_face(from: Dictionary, to: Dictionary) -> void:
	for k in ["lips", "pupil_scale", "sparkle", "blush", "freckles", "mole", "iris", "eye_top", "eye_color"]: to.face.set_shader_parameter(k, from.face.get_shader_parameter(k))
	to["archetype"] = from.get("archetype", "")
	to["expr"] = (from.get("expr", {}) as Dictionary).duplicate()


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


## Animate a face: blinking, glancing about, and a mood — "" neutral, "smile", "happy" (^ ^ eyes), "surprised", "angry", "stern", "sad", "worried",
## "thoughtful", "sly", "sleep" (eyes shut) — which comes over it in a moment, not at once (delta 0: at once). talking moves the mouth.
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
		"happy": x.happy = 1.0; x.smile = 1.1; x.brow_up = 0.45; x.open = 0.50
		"smile": x.smile = 1.4; x.brow_up = float(x.get("brow_up", 0.0)) + 0.15
		"surprised": x.tall = float(x.get("tall", 0.0)) + 1.0; x.brow_up = 1.3; x.open = 0.6; x.smile = -0.2
		"angry": x.brow_in = 1.4; x.smile = -1.3; x.brow_up = -0.5; x.tall = float(x.get("tall", 0.0)) - 0.3
		"stern": x.brow_in = maxf(0.6, x.get("brow_in", 0.0)); x.smile = -0.35; x.brow_up = -0.25
		"sad": x.brow_in = -1.35; x.smile = -1.45; x.brow_up = 0.3; b = maxf(b, 0.24)
		"worried": x.brow_in = -1.2; x.smile = -0.7; x.brow_up = 0.8; x.open = 0.12; x.tall = float(x.get("tall", 0.0)) + 0.35
		"thoughtful": x.brow_in = 0.25; x.brow_up = 0.45; x.smile = -0.2; b = maxf(b, 0.18)
		"sly": x.smile = 1.3; x.brow_in = 0.6; x.brow_up = 0.35; b = maxf(b, 0.34)
		"sleep": x.open = 0.0
	var was: Dictionary = m.get_or_add("face_now", {})
	var ease_ := 1.0 if delta <= 0.0 else minf(1.0, delta * 9.0)
	for k in ["happy", "smile", "tall", "tilt", "brow_up", "brow_in", "open"]:
		was[k] = lerpf(float(was.get(k, x.get(k, 0.0))), x.get(k, 0.0), ease_)
		x[k] = was[k]
	if m.has("gape"):                                                    # (Stage 2.54: a yawn: TownPoses)
		x["open"] = maxf(float(x.open), 0.95 * float(m.gape))
		x["smile"] = lerpf(float(x.smile), -0.5, m.gape)
		b = maxf(b, 0.95 * float(m.gape))
		m.erase("gape")
	x["blink"] = b * (1.0 - float(x.happy))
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
## Stage 2.16: whatever posture he has just been given, he comes into it from the one before in a moment, not at once. Call after posing, before cloth_update.
static func ease_in(m: Dictionary, delta: float, rate: float) -> void:
	var was: Dictionary = m.get_or_add("pose_was", {})
	var fresh: bool = was.is_empty() or float(m.get("pose_t", 0.0)) < Time.get_ticks_msec() - 400.0
	m["pose_t"] = float(Time.get_ticks_msec())
	var k := 1.0 - exp(-delta * rate)
	for p: String in PARTS:
		var n: Node3D = m.parts[p]
		var q := n.quaternion.normalized()
		if not fresh: n.quaternion = (was[p] as Quaternion).slerp(q, k)
		was[p] = n.quaternion
	if not fresh: m.parts.Hips.position = (was.hips as Vector3).lerp(m.parts.Hips.position, k)
	was["hips"] = m.parts.Hips.position


## Hand the joints' posture on to the skeleton his clothes hang on. Call after posing, every frame.
static func cloth_update(m: Dictionary) -> void:
	Limbs.own(m)
	var sk: Skeleton3D = m.sk
	# Stage 2.44: the neck. It turns half as far as the head, from the shoulders, and the head the rest of the way from the top of it: bent over him in a curve, where it had been hinged at the collar
	var head: Node3D = m.parts.Head
	var q := head.quaternion.normalized()
	var half := Quaternion.IDENTITY.slerp(q, 0.5)
	head.position = (m.neck_at as Vector3) + half * (m.neck_up as Vector3) - q * (m.neck_up as Vector3)
	sk.set_bone_pose_rotation(PARTS.size() + People.NECK, half)
	for i in PARTS.size(): sk.set_bone_pose(i, (m.parts[PARTS[i]] as Node3D).transform)
	_fine(m)
	_halves(m)
	if int(m.hang) != 0: _hanging(m)


# ------------------------------------------------------------------ cloth (Stage 2.43)
## The bones between the bones: half way from the trunk to the arm, from arm to forearm, hip to thigh, thigh to shin. What lies at a joint goes with these, and is neither
## pulled out flat nor folded in on itself, however far the limb is turned.
static func _halves(m: Dictionary) -> void:
	var sk: Skeleton3D = m.sk
	var P: Dictionary = m.parts
	var N := PARTS.size() + People.HALF
	for e in 2:
		var s: String = "LR"[e]
		var side := -1.0 if e == 0 else 1.0
		var d0: Vector3 = m.bind_arm[e]
		var d1: Vector3 = -(P["Arm" + s] as Node3D).basis.y
		var mid := d0 + d1
		mid += Vector3(side * 0.5, 0.0, -0.8) * maxf(0.0, 1.0 - mid.length()) * 0.8          # (round by the front and the outside, when the arm is all the way over)
		sk.set_bone_pose_rotation(N + e, Quaternion(d0, mid.normalized()))
		sk.set_bone_pose_rotation(N + 2 + e, Quaternion.IDENTITY.slerp((P["Fore" + s] as Node3D).quaternion.normalized() * (m.bind_fore[e] as Quaternion), 0.5))
		sk.set_bone_pose_rotation(N + 4 + e, Quaternion.IDENTITY.slerp((P["Leg" + s] as Node3D).quaternion.normalized(), 0.5))
		sk.set_bone_pose_rotation(N + 6 + e, Quaternion.IDENTITY.slerp((P["Shin" + s] as Node3D).quaternion.normalized(), 0.5))


const STIFF := 95.0             # how quickly hanging cloth comes to where it hangs,
const DAMP := 11.0              # and how soon it is still there

## What hangs free: a skirt, the tails of a coat, a cloak. It falls straight down, whichever way he bends; a leg pushes it out before or behind; and it comes after, and swings a little past.
## In four panels, right and left, before and behind, each with a joint at the knee. A cloak's sides go back out of the way of an arm that is lifted, or ride up on it if it is closed in front.
static func _hanging(m: Dictionary) -> void:
	var sk: Skeleton3D = m.sk
	var P: Dictionary = m.parts
	var N := PARTS.size() + People.SKIRT
	var hips: Basis = (P.Hips as Node3D).basis
	var a := [0.0, 0.0]                                    # how far forward each thigh is, and each shin, from straight down along his own trunk
	var b := [0.0, 0.0]
	var out := [0.0, 0.0]
	for e in 2:
		var s: String = "LR"[e]
		var leg: Basis = (P["Leg" + s] as Node3D).basis
		var d := -leg.y
		a[e] = atan2(-d.z, maxf(-d.y, 0.02))
		out[e] = atan2(d.x, maxf(Vector2(d.y, d.z).length(), 0.2))
		var q := -(leg * (P["Shin" + s] as Node3D).basis).y
		b[e] = atan2(-q.z, -q.y)
	var fall := atan2(-hips.y.z, hips.y.y) if hips.y.y > 0.3 else 0.0          # (straight down, as his hips see it)
	var now: PackedFloat32Array = m.sway
	var fresh := now.is_empty()
	if fresh: now.resize(16)
	var ms := Time.get_ticks_msec()
	var dt := clampf((ms - int(m.sway_t)) * 0.001, 0.0, 0.05)
	if ms - int(m.sway_t) > 400: fresh = true
	m.sway_t = ms
	for e in 2:
		var own: float = a[e]
		var other: float = a[1 - e]
		var front := maxf(maxf(fall, own), other * 0.6)
		var back := minf(minf(fall, own), other * 0.6)
		back += 0.42 * maxf(0.0, own - 0.3) + 0.16 * maxf(0.0, other - 0.3)          # (a knee drawn up takes the back of it along some of the way: cloth goes round him in one piece)
		if minf(own, other) > 0.7: back = minf(own, other) * 0.86          # (seated: it lies under his thighs)
		var low_f := maxf(fall, float(b[e])) if front < 0.5 else maxf(fall, minf(float(b[e]), 0.3))
		var low_b := minf(minf(fall, float(b[e])), float(b[1 - e]) * 0.45)
		if low_b < -1.5: low_b = -1.5
		var want := [front, back, low_f - front, low_b - back]
		for k in 4:
			var i := e + k * 2
			var x: float = now[i]
			var v: float = now[8 + i]
			if fresh:
				x = want[k]
				v = 0.0
			else:
				v += ((float(want[k]) - x) * STIFF - v * DAMP) * dt
				x += v * dt
				# a leg is not waited for
				if k == 0 and x < own - 0.03: x = own - 0.03
				elif k == 1 and x > maxf(own, back) + 0.03: x = maxf(own, back) + 0.03
			now[i] = x
			now[8 + i] = v
			sk.set_bone_pose_rotation(N + i, Quaternion(Vector3.RIGHT, x) if k > 1 else Quaternion(Vector3.BACK, float(out[e])) * Quaternion(Vector3.RIGHT, x))
	m.sway = now
	if int(m.hang) < 2: return
	var C := PARTS.size() + People.CAPE
	for e in 2:
		var side := -1.0 if e == 0 else 1.0
		var d1: Vector3 = -(P["Arm" + "LR"[e]] as Node3D).basis.y
		var up := acos(clampf(-d1.y, -1.0, 1.0))
		if int(m.hang) & 4: sk.set_bone_pose_rotation(C + e, Quaternion.IDENTITY.slerp(Quaternion(Vector3.DOWN, (Vector3.DOWN + d1 + Vector3(side * 0.6, 0.0, 0.0)).normalized()), 0.75 * smoothstep(0.35, 1.4, up)))
		else: sk.set_bone_pose_rotation(C + e, Quaternion(Vector3.UP, -side * 0.62 * smoothstep(0.35, 1.3, up)) * Quaternion(Vector3.BACK, side * 0.18 * smoothstep(0.35, 1.3, up)))
