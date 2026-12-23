class_name CaptainView
extends SubViewportContainer
## Stage 1.89: the captain as he looks now, in a small world of his own (drag to turn him round); and garment(), a small picture of one
## thing he wears, on a tailor's dummy. Nothing of it exists but while it is shown.

const FRAME := {"head": [1.62, 0.52], "neck": [1.40, 0.46], "shirt": [1.17, 0.86], "body": [1.02, 1.10], "over": [1.02, 1.16], "waist": [0.98, 0.52], "legs": [0.60, 1.10], "feet": [0.13, 0.46]}
static var _pictures := {}             # garment and colours -> its picture

var _view: SubViewport
var _figure := {}
var _yaw := 0.35
var _t := 0.0


func _init(px := Vector2(300, 400)) -> void:
	custom_minimum_size = px
	stretch = true
	tooltip_text = "Drag to turn him round"
	_view = _world(26.0, Vector3(0, 0.98, -4.3))
	add_child(_view)
	gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT: _yaw += e.relative.x * 0.012)


static func _world(fov: float, at: Vector3, clear := false) -> SubViewport:
	var v := SubViewport.new()
	v.own_world_3d = true
	v.transparent_bg = clear
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.80, 0.74, 0.60)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.92, 0.90, 0.92)
	env.environment.ambient_light_energy = 0.6
	if not clear: v.add_child(env)
	else:
		env.environment.background_mode = Environment.BG_CLEAR_COLOR
		v.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 152, 0)
	sun.light_energy = 0.8
	v.add_child(sun)
	var cam := Camera3D.new()
	cam.name = "Cam"
	cam.fov = fov
	cam.position = at
	cam.rotation = Vector3(0, PI, 0)
	v.add_child(cam)
	return v


func open() -> void:
	close()
	_yaw = 0.35
	_figure = CharacterRig.spawn(Clothing.look_of_captain())
	var rng := RandomNumberGenerator.new()
	rng.seed = 1502                                    # (the captain's own face: player.gd)
	CharacterRig.randomize_face(_figure, rng, "calm")
	_view.add_child(_figure.node)
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE


func close() -> void:
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if not _figure.is_empty(): _figure.node.queue_free()
	_figure = {}


func _process(delta: float) -> void:
	if _figure.is_empty(): return
	_t += delta
	_figure.node.rotation.y = _yaw
	CharacterRig.walk_pose(_figure, 0.0, 0.0, _t)
	CharacterRig.face_update(_figure, delta, _t)
	CharacterRig.cloth_update(_figure)


static func key(g: Dictionary) -> String:
	return "%s %s" % [g.id, g.col]


## The picture of a garment ({id, col}), if it has been made.
static func picture(g: Dictionary) -> Texture2D:
	return _pictures.get(key(g))


## Make the pictures there aren't yet, one a frame, and say so after each.
func take_pictures(wear: Dictionary, after: Callable) -> void:
	if DisplayServer.get_name() == "headless": return
	var v: SubViewport = null
	for slot: String in wear:
		var g: Dictionary = wear[slot]
		if _pictures.has(key(g)): continue
		if v == null:
			v = _world(20.0, Vector3(0, 1.0, -4.0), true)
			v.size = Vector2i(132, 132)
			add_child(v)
		var look := Clothing.look_of_captain()
		look.wear = {slot: g}
		look.skin = Color("c9b896")
		look.hair_col = Color("a8946e")
		look.hair = "crop"
		var dummy: Dictionary = CharacterRig.spawn(look)
		v.add_child(dummy.node)
		dummy.node.rotation.y = 0.3
		CharacterRig.walk_pose(dummy, 0.0, 0.0, 0.0)
		CharacterRig.cloth_update(dummy)
		var f: Array = FRAME.get(slot, [1.0, 1.8])
		var cam: Camera3D = v.get_node("Cam")
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = f[1]
		cam.position = Vector3(0, f[0], -4.0)
		v.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		if not is_inside_tree(): return
		_pictures[key(g)] = ImageTexture.create_from_image(v.get_texture().get_image())
		dummy.node.queue_free()
		after.call()
		await get_tree().process_frame
	if v: v.queue_free()
