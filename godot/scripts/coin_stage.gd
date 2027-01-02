class_name CoinStage
extends TextureRect
## Stage 2.86: a piece of money turning slowly before one's eyes (assets/coins; the captain's belongings, and the changer's counter). Dragged, it turns as one likes.

var _view: SubViewport
var _turn: Node3D
var _model: Node3D
var _path := ""
var _spin := 0.7
var _tip := 0.25
var _held := false


func _init(size_ := Vector2(286, 200)) -> void:
	custom_minimum_size = size_
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	tooltip_text = "Drag to turn it over."
	_view = SubViewport.new()
	_view.size = Vector2i(size_ * 2.0)
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	texture = _view.get_texture()
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	var sky := Sky.new()                                     # (for the metal to have something to shine with: a room, a window)
	var m := ProceduralSkyMaterial.new()
	m.sky_top_color = Color(0.95, 0.93, 0.88)
	m.sky_horizon_color = Color(0.62, 0.56, 0.48)
	m.ground_bottom_color = Color(0.16, 0.11, 0.07)
	m.ground_horizon_color = Color(0.5, 0.42, 0.33)
	sky.sky_material = m
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.ambient_light_energy = 1.25
	env.environment = e
	_view.add_child(env)
	for l: Array in [[Vector3(-0.7, 0.6, 0), 1.5, Color(1.0, 0.95, 0.86)], [Vector3(-0.2, -1.1, 0), 0.45, Color(0.82, 0.9, 1.0)]]:
		var sun := DirectionalLight3D.new()
		sun.rotation = l[0]
		sun.light_energy = l[1]
		sun.light_color = l[2]
		_view.add_child(sun)
	_turn = Node3D.new()
	_view.add_child(_turn)
	var cam := Camera3D.new()
	cam.fov = 26.0
	cam.position = Vector3(0, 0, 5.3)
	_view.add_child(cam)


func show_money(id: String) -> void:
	visible = true
	var p := Money.model(id)
	if p == _path: return
	clear()
	if not ResourceLoader.exists(p): return
	_path = p
	_model = (load(p) as PackedScene).instantiate()
	_turn.add_child(_model)
	_spin = -0.5
	_tip = 0.12 if Money.coin(id).shape.kind in ["coin", "square", "manilla", "ring", "clamring", "tajadera"] else 0.5          # (what lies is seen from above)
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE


func clear() -> void:
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _model: _model.queue_free()
	_model = null
	_path = ""


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT: _held = e.pressed
	if e is InputEventMouseMotion and _held:
		_spin += e.relative.x * 0.012
		_tip = clampf(_tip + e.relative.y * 0.008, -1.4, 1.4)
		accept_event()


func _process(delta: float) -> void:
	if _model == null or not is_visible_in_tree(): return
	if not _held: _spin += delta * 0.6
	_turn.basis = Basis(Vector3.RIGHT, _tip) * Basis(Vector3.UP, _spin)
