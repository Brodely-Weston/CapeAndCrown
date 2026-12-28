class_name ShipStage
extends TextureRect
## Stage 2.46: a ship turning slowly before one's eyes, in a panel: as she is built, armoured and rigged. (In the yard's store: what a piece will look like on her, before it is bought.)

var _view: SubViewport
var _turn: Node3D
var _cam: Camera3D
var _model: Node3D
var _type := ""
var _t := 0.0
var _hull := 0.0                 # 0: all of her in the picture; 1: her side, close to
var _hull_to := 0.0
var _all := [Vector3.ZERO, Vector3.ZERO]
var _near := [Vector3.ZERO, Vector3.ZERO]


func _init(size_ := Vector2i(420, 300)) -> void:
	custom_minimum_size = size_
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	process_mode = Node.PROCESS_MODE_ALWAYS
	_view = SubViewport.new()
	_view.size = size_ * 2
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	texture = _view.get_texture()
	light(_view)
	_turn = Node3D.new()
	_view.add_child(_turn)
	_cam = Camera3D.new()
	_cam.fov = 28.0
	_cam.far = 2000.0
	_view.add_child(_cam)


static func light(v: Node) -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.36, 0.62, 0.72)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.82, 0.9)
	env.environment.ambient_light_energy = 0.42
	v.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.7, 0)
	sun.light_energy = 0.72
	sun.shadow_enabled = true
	v.add_child(sun)


## This ship, so built, with these fittings; near: her side is what one wants to see.
func show_ship(type: String, build: Dictionary, f: Dictionary, near: bool) -> void:
	_hull_to = 1.0 if near else 0.0
	if _type != type:
		if _model:
			_turn.remove_child(_model)
			_model.queue_free()
		_model = (load(Ship.model_path(type)) as PackedScene).instantiate() as Node3D
		_turn.add_child(_model)
		ToonMaterials.apply(_model)
		var r := ShipRopes.new()
		_model.add_child(r)
		r.setup(_model, true)
		_type = type
		_turn.rotation.y = -0.9
		_hull = _hull_to
		var L := float(World.ships[type].length)
		var top := 0.0
		for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
			if mi.is_visible_in_tree() and not mi is ShipRopes: top = maxf(top, (mi.global_transform * mi.get_aabb()).end.y)
		top *= 1.12                                          # (room for a topsail)
		var k := custom_minimum_size.y / custom_minimum_size.x
		var d := maxf(L * 0.62 / tan(deg_to_rad(14.0)) * k, (top + L * 0.12) * 0.56 / tan(deg_to_rad(14.0))) * 1.02
		_all = [Vector3(0, top * 0.42 + d * 0.22, d), Vector3(0, top * 0.42, 0)]
		var h := float(ShipGear.side(type).get("mid", 1.0)) if not ShipGear.side(type).is_empty() else 1.0
		_near = [Vector3(0, L * 0.16 + h, L * 1.30), Vector3(0, h * 0.7 + L * 0.03, 0)]
	Shipwright.dress(_model, type, build)
	ShipGear.show(_model, type, build, f)
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE


## Put away (a hull and her textures are a good deal to keep for nothing).
func clear() -> void:
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _model: _model.queue_free()
	_model = null
	_type = ""


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		if _model: clear()
		return
	if _model == null: return
	_t += delta
	if _hull_to > 0.5: _turn.rotation.y = lerp_angle(_turn.rotation.y, PI * 0.5 + 0.55 * sin(_t * 0.45), minf(1.0, delta * 2.0))          # (her side, to and fro)
	else: _turn.rotation.y += delta * 0.28
	_hull = move_toward(_hull, _hull_to, delta * 1.6)
	var k := smoothstep(0.0, 1.0, _hull)
	_cam.position = (_all[0] as Vector3).lerp(_near[0], k)
	_cam.look_at((_all[1] as Vector3).lerp(_near[1], k))
