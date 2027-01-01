class_name ToonMaterials
## Converts imported glTF materials (from Blender) into Cape & Crown's cel-shaded materials.
## Blender material names decide the treatment: sails/foliage are double-sided, flags wave,
## ropes/sails/flags/foliage skip the outline, glass glows, metals get a highlight, plaster takes tints.

const TOON := preload("res://shaders/toon.gdshader")
const GLASS := preload("res://shaders/glass.gdshader")
const TOON_SAIL := preload("res://shaders/toon_sail.gdshader")
const TOON_DOUBLE := preload("res://shaders/toon_double.gdshader")
const SAIL_WEAR := "res://assets/textures/sail_wear.png"
const FLAG := preload("res://shaders/flag.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")
const FACE := preload("res://shaders/face.gdshader")
## Starting face for each model's face material (townsfolk are re-randomised by CharacterRig).
const FACE_DEFAULTS := {
	"CrewFace": [Color(0.95, 0.82, 0.70), Color(0.35, 0.55, 0.75), Color(0.40, 0.25, 0.14)],
	"CaptFace": [Color(0.97, 0.87, 0.78), Color(0.30, 0.60, 0.95), Color(0.15, 0.20, 0.42)],
}

static var _cache := {}
static var _outline: ShaderMaterial
static var _outline_char: ShaderMaterial


static func outline_material() -> ShaderMaterial:
	if _outline == null:
		_outline = ShaderMaterial.new()
		_outline.shader = OUTLINE
	return _outline


## Outline for characters: exempt from the town's see-through cutaway.
static func character_outline_material() -> ShaderMaterial:
	if _outline_char == null:
		_outline_char = ShaderMaterial.new()
		_outline_char.shader = OUTLINE
		_outline_char.set_shader_parameter("no_cutaway", true)
	return _outline_char


static func apply(root: Node) -> void:
	for what in ["Broken_*", "GunOpen_*"]:      # (a detailed ship's shot-away parts: ShipGuns.wear; her ports' raised lids: ShipGuns.fit)
		for b: Node3D in root.find_children(what, "Node3D", true, false): b.visible = false
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			mi.set_surface_override_material(i, convert_material(mesh.surface_get_material(i)))
		_dress_flag(mi)
	SailLacing.lace(root)                       # (Stage 2.65)


## Portuguese flags of c. 1500 (tools/flags/build_flags.py): the king's arms at the main masthead, the Cross of
## the Order of Christ as the stern ensign, and Order of Christ pennants. Chosen by the flag mesh's name.
const FLAG_TEXTURES := {
	"Flag": preload("res://assets/textures/flags/royal_arms.png"),
	"Ensign": preload("res://assets/textures/flags/order_of_christ.png"),
	"Pennant": preload("res://assets/textures/flags/pennant.png"),
}
static var _flag_mats := {}

static func _dress_flag(mi: MeshInstance3D) -> void:
	var nm := String(mi.name)
	var kind := ""
	if nm == "Flag" or nm == "Ensign":
		kind = nm
	elif nm.begins_with("Pennant"):
		kind = "Pennant"
	if kind == "":
		return
	var base := mi.get_surface_override_material(0)
	if base == null:
		return
	if not _flag_mats.has(kind):
		var m := base.duplicate() as ShaderMaterial
		m.set_shader_parameter("albedo_texture", FLAG_TEXTURES[kind])
		m.set_shader_parameter("use_texture", true)
		m.set_shader_parameter("albedo", Color(1, 1, 1))
		_flag_mats[kind] = m
	mi.set_surface_override_material(0, _flag_mats[kind])


## Stage 1.69: let go of the conversions of materials nothing else uses any more (each ship model's or town's, once
## the last of them has gone): the cache would otherwise keep every texture of every hull ever seen, so each new game,
## and each new sea sailed, cost memory for good. Called as the sea scene opens and every minute at sea.
static func prune() -> int:
	# (how many references a key that no one else holds has here is measured, not assumed: a probe put in for the
	# purpose, held once more by its own variable)
	var probe := RefCounted.new()
	_cache[probe] = null
	var base := 0
	for k in _cache.keys():
		if is_same(k, probe): base = k.get_reference_count() - 1
	var gone := 0
	for k in _cache.keys():
		if is_same(k, probe) or not (k is RefCounted): continue
		if k.get_reference_count() <= base + 1:      # (+1: the imported scene's own hold, which goes with it)
			_cache.erase(k)
			gone += 1
	_cache.erase(probe)
	return gone


## Stage 2.84: in the houses the boards of a window lay in the very plane of its glass and of the sill, a chest's foot in that of the floor, and so on by the hundred; which of two such was seen changed from
## pixel to pixel as one moved. Now each stuff stands out from the next by a millimetre or so: walls and floors not at all, then stone, dressed stone, wood, and whatever is put on or in those. (Metres.)
static func grow_of(name: String) -> float:
	if name.begins_with("Floor"): return 0.0007
	for w: String in ["Plaster", "Limewash", "Daub", "Clay", "Adobe", "Slab", "Pav", "Cobble", "Earth", "Mud", "Water"]: if name.begins_with(w): return 0.0
	for w: String in ["Stone", "Brick", "Ablaq", "Ashlar", "Rubble", "Tarred", "LacquerWall", "Thatch", "Tile", "Coral"]: if name.begins_with(w): return 0.0012
	if name.begins_with("Boards"): return 0.0030
	if name.begins_with("Trim"): return 0.0024
	if name.begins_with("Wood"): return 0.0036 + 0.0001 * (absi(name.hash()) % 5)
	return 0.0050 + 0.0011 * (absi(name.hash()) % 5)


static func convert_material(src: Material) -> Material:
	if src == null:
		return null
	if _cache.has(src):
		return _cache[src]
	var name := src.resource_name
	var m := ShaderMaterial.new()
	m.resource_name = name
	var outline := true
	if name.begins_with("Flag") or name.begins_with("Pennant"):
		m.shader = FLAG
		m.set_shader_parameter("phase", randf() * TAU)
		outline = false
	elif name.begins_with("Sail_"):
		m.shader = TOON_SAIL
		m.set_shader_parameter("wear_map", load(SAIL_WEAR))
		m.set_shader_parameter("wrap", 0.4)
		m.set_shader_parameter("phase", randf() * 20.0)
		outline = false
	elif name.begins_with("Sail") or name.begins_with("Canvas"):
		m.shader = TOON_DOUBLE
		m.set_shader_parameter("wrap", 0.4)
		outline = false
	elif name.begins_with("Foliage"):
		m.shader = TOON_DOUBLE
		m.set_shader_parameter("shade_softness", 0.55)
		m.set_shader_parameter("wrap", 0.35)
		m.set_shader_parameter("rim_amount", 0.25)
		outline = false
	else:
		m.shader = TOON
	if (name.begins_with("Window") or name.begins_with("Glaze")) and "/towns/" in src.resource_path:          # (Stage 2.68: one sees through them)
		m.shader = GLASS
		m.set_shader_parameter("leaded", name.begins_with("Glaze"))
		outline = false
	elif name.begins_with("Window"):
		m.set_shader_parameter("sky_lit", true)
		outline = false
	if name.begins_with("Rope") or name.begins_with("Glass") or name.begins_with("Bark") or name.begins_with("Rock") \
			or name.begins_with("Iron") or name.begins_with("Dark") or name.begins_with("Shutter") or name.begins_with("Door"):
		outline = false
	if name.ends_with("Face"):
		m.shader = FACE                                   # procedural, animatable anime face
		var d: Array = FACE_DEFAULTS.get(name, [Color(0.95, 0.82, 0.70), Color(0.40, 0.30, 0.22), Color(0.30, 0.18, 0.11)])
		m.set_shader_parameter("skin", d[0])
		m.set_shader_parameter("eye_color", d[1])
		m.set_shader_parameter("brow_color", (d[2] as Color).darkened(0.4))
		m.set_shader_parameter("shade_softness", 0.4)
		m.set_shader_parameter("wrap", 0.55)
		m.set_shader_parameter("rim_amount", 0.08)
	var character := name.begins_with("Crew") or name.begins_with("Capt") or name.begins_with("Town")
	if character:
		m.set_shader_parameter("no_cutaway", true)
	if character and not name.ends_with("Face"):
		m.set_shader_parameter("shade_softness", 0.06)
		m.set_shader_parameter("wrap", 0.2)
		m.set_shader_parameter("rim_amount", 0.22)
	if name.begins_with("Plaster"):
		m.set_shader_parameter("tint_strength", 1.0)
	if src is BaseMaterial3D and not name.ends_with("Face"):
		var b := src as BaseMaterial3D
		m.set_shader_parameter("albedo", b.albedo_color)
		if b.albedo_texture:
			m.set_shader_parameter("albedo_texture", b.albedo_texture)
			m.set_shader_parameter("use_texture", true)
		if b.normal_enabled and b.normal_texture:
			m.set_shader_parameter("normal_map", b.normal_texture)
			m.set_shader_parameter("use_normal_map", true)
			m.set_shader_parameter("normal_strength", clampf(b.normal_scale, 0.2, 1.5))
		if b.emission_enabled:
			m.set_shader_parameter("emission", b.emission * b.emission_energy_multiplier)
		if b.metallic > 0.3:
			m.set_shader_parameter("specular_amount", 0.7)
	if outline:
		m.next_pass = character_outline_material() if character else outline_material()
	if "/towns/" in src.resource_path and m.shader in [TOON, TOON_DOUBLE]: m.set_shader_parameter("grow", grow_of(name))          # (Stage 2.84)
	_cache[src] = m
	return m


## Stage 2.29: a colour as it must be written into a mesh to be drawn as that colour. The Compatibility renderer takes the colours in a mesh
## for sRGB, Forward+ (the game's own) for linear light.
static func in_mesh(c: Color) -> Color:
	return c if RenderingServer.get_current_rendering_method() == "gl_compatibility" else c.srgb_to_linear()


## A plain toon material (for procedural meshes).
static func make(color: Color, vertex_colors := false, with_outline := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TOON
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("use_vertex_color", vertex_colors)
	if with_outline:
		m.next_pass = outline_material()
	return m
