class_name Portraits
extends PanelContainer
## Stage 1.92: the picture beside what somebody says: he himself, head and shoulders, in his own clothes and with the look that goes with his words. Taken once for each
## person and mood, in a small world of its own, and kept while the town is; nothing of that world exists between times.

const SIZE := Vector2(184, 220)
const KEEP := 60                       # pictures

var _shown: TextureRect
var _have := {}                        # "id mood" -> picture, the last used last
var _wanted := ""
var _busy := false
var _next: Array = []
var taken := 0                         # (tests)


func _init() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.80, 0.72, 0.56)
	sb.border_color = Color(0.46, 0.33, 0.17)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(3)
	add_theme_stylebox_override("panel", sb)
	custom_minimum_size = SIZE
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shown = TextureRect.new()
	_shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shown)


static func key(p: Dictionary, mood: String) -> String:
	return "%s %s" % [p.get("id", -1), mood]


## Show him saying something in this mood ({}: nobody).
func show_person(p: Dictionary, mood: String) -> void:
	visible = not p.is_empty()
	if p.is_empty(): return
	var k := key(p, mood)
	_wanted = k
	if _have.has(k):
		var had: Texture2D = _have[k]
		_have.erase(k)
		_have[k] = had
		_shown.texture = had
		return
	# till it is ready: another of him, or nobody rather than somebody else
	_shown.texture = null
	for other: String in _have:
		if other.begins_with("%s " % p.get("id", -1)): _shown.texture = _have[other]
	if DisplayServer.get_name() == "headless": return
	_next = [p, mood]
	if not _busy: _take()


func _take() -> void:
	_busy = true
	while not _next.is_empty():
		var p: Dictionary = _next[0]
		var mood: String = _next[1]
		_next = []
		var v := CaptainView._world(17.0, Vector3.ZERO)
		v.size = Vector2i(SIZE * 2.0)
		add_child(v)
		var m := sitter(p, mood)
		v.add_child(m.node)
		frame(v.get_node("Cam"), m)
		v.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		if not is_inside_tree(): return
		var pic := ImageTexture.create_from_image(v.get_texture().get_image())
		taken += 1
		v.queue_free()
		_have[key(p, mood)] = pic
		while _have.size() > KEEP: _have.erase(_have.keys()[0])
		if _wanted == key(p, mood): _shown.texture = pic
		await get_tree().process_frame
	_busy = false


## Him again, to sit for it: turned a little toward the words, his eyes on whoever looks.
static func sitter(p: Dictionary, mood: String) -> Dictionary:
	var m := CharacterRig.spawn((p.look as Dictionary).duplicate(true))
	CharacterRig.copy_face(p, m)
	m.node.rotation.y = -0.42
	var tilt: Vector3 = {"happy": Vector3(0.05, 0, 0.05), "sad": Vector3(-0.13, 0, -0.03), "worried": Vector3(-0.05, 0, -0.06), "surprised": Vector3(0.04, 0, 0), "thoughtful": Vector3(0.05, -0.10, 0.07),
		"sly": Vector3(-0.05, 0, 0.07), "stern": Vector3(-0.05, 0, 0), "angry": Vector3(-0.08, 0, 0)}.get(mood, Vector3(0, 0, 0.02))
	CharacterRig.stand_pose(m, 0.0, Vector3(0.05, 0, 0.1), Vector3(0.05, 0, -0.1), 0.2, 0.2, Vector3.ZERO, Vector3(tilt.x, 0.20 + tilt.y, tilt.z))
	m.blink_t = 9.0
	CharacterRig.face_update(m, 0.0, 0.0, mood)
	CharacterRig.cloth_update(m)
	return m


## Head and shoulders, whoever he is and whatever he has on his head.
static func frame(cam: Camera3D, m: Dictionary) -> void:
	var h: float = People.joint(m.look.kind, "HeadC").y * float(m.scale)
	var g: float = float(m.g) * float(m.scale)
	var hat := 0.035 if m.meshes.has("head") else 0.0
	cam.position = Vector3(0, h + (hat - 0.04) * g, -1.74 * g * (1.0 + hat))
	cam.rotation = Vector3(0, PI, 0)
