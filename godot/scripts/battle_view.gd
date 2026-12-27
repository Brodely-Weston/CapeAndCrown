class_name BattleView
extends CanvasLayer
## Stage 1.93: a fight, as the captain commands it. Two blades clash at the top of the screen for as long as one lasts (Combat.in_fight). While Shift is held he lays his guns:
## the mouse turns his eyes without a button, the battery on the side he looks over shows what it can reach painted on the sea, coloured by how likely a ball is to strike there,
## and the panel says whom he has under his guns, how far off, how many balls in a hundred will strike and what harm they will do. The left button fires; the wheel, or 1 to 6,
## changes the shot. A galley's guns are in her bow, whichever way he looks. The sums are Combat's own (preview()): what is shown is what is reckoned with.

const INK := Color(0.96, 0.93, 0.85)
const GOLD := Color(0.90, 0.74, 0.38)
const GREEN := Color(0.45, 0.90, 0.45)
const RED := Color(1.0, 0.50, 0.42)
const STEPS := 24                     # of the picture on the water, outward
const TURN := 0.0032                  # radians for each pixel of the mouse

var main: Node
var aiming := false
var side := ""
var seen := {}                        # the last Combat.preview()
var _root: Control
var _blades: Control
var _t := 0.0
var _show := 0.0                      # how far the blades have come down, 0..1
var _panel: PanelContainer
var _title: Label
var _target: Label
var _odds: Label
var _guns: Label
var _shots: HBoxContainer
var _tiles := {}
var _mark: Control
var _fan: MeshInstance3D
var _mat: ShaderMaterial
var _dists: Array = []
var _look_t := 0.0
var _said_t := 0.0


func _ready() -> void:
	layer = 3
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_blades = Control.new()
	_blades.custom_minimum_size = Vector2(170, 92)
	_blades.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_blades.offset_left = -85
	_blades.offset_right = 85
	_blades.offset_bottom = 92
	_blades.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blades.draw.connect(_draw_blades)
	_root.add_child(_blades)
	_mark = Control.new()
	_mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark.draw.connect(_draw_mark)
	_root.add_child(_mark)
	_make_panel()
	_make_fan()
	Combat.struck.connect(_on_struck)


func _make_panel() -> void:
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.15, 0.24, 0.90)
	sb.border_color = Color(0.79, 0.65, 0.35)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_bottom = -118
	_panel.offset_top = -118
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	_panel.add_child(v)
	_title = _label(v, 15, GOLD)
	_target = _label(v, 16, INK)
	_odds = _label(v, 19, INK)
	_guns = _label(v, 13, Color(INK, 0.85))
	_shots = HBoxContainer.new()
	_shots.alignment = BoxContainer.ALIGNMENT_CENTER
	_shots.add_theme_constant_override("separation", 6)
	v.add_child(_shots)
	var i := 0
	for id: String in Guns.shots():
		i += 1
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(62, 62)
		_shots.add_child(p)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 0)
		p.add_child(box)
		var t := TextureRect.new()
		t.texture = Guns.icon("shot_" + id)
		t.custom_minimum_size = Vector2(40, 38)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		box.add_child(t)
		var l := _label(box, 11, INK)
		_tiles[id] = [p, l, t, i]
	var hint := _label(v, 11, Color(INK, 0.6))
	hint.text = "Left mouse button: fire   ·   wheel or 1–%d: shot   ·   mouse: look" % i
	_panel.visible = false


func _label(parent: Node, size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


func _make_fan() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/gun_range.gdshader")
	_mat.render_priority = 20
	_fan = MeshInstance3D.new()
	_fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fan.visible = false
	add_child(_fan)
	for k in 5:
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.fixed_size = true
		l.pixel_size = 0.0011
		l.font_size = 26
		l.outline_size = 9
		l.outline_modulate = Color(0.05, 0.08, 0.12)
		l.render_priority = 22
		l.outline_render_priority = 21
		l.visible = false
		add_child(l)
		_dists.append(l)


## Whether he may lay his guns now.
func _may() -> bool:
	if main.off_helm(): return false                  # (Stage 2.38: he is about the ship, and Shift is for his legs)
	var ship: Node3D = main.ship
	return main.cine_focus == null and not ship.docked and not ship.wrecked and not main.boarding.active and not get_tree().paused and not main.world_map.visible and not UIKit.modal_open(get_tree())


## True if the event was for the guns.
func input(event: InputEvent) -> bool:
	if not aiming: return false
	if event is InputEventMouseMotion:
		var rig: Node3D = main.rig
		if rig.first_person:
			rig.fp_yaw = wrapf(rig.fp_yaw - event.relative.x * TURN, -PI, PI)
			rig.fp_pitch = clampf(rig.fp_pitch - event.relative.y * TURN, -1.3, 1.3)
		else:
			rig.yaw = wrapf(rig.yaw - event.relative.x * TURN, -PI, PI)
			rig.pitch = clampf(rig.pitch + event.relative.y * TURN * 0.8, 0.04, 1.35)
		return true
	if event is InputEventMouseButton:
		if event.pressed:
			match event.button_index:
				MOUSE_BUTTON_LEFT: fire()
				MOUSE_BUTTON_WHEEL_UP: change_shot(-1)
				MOUSE_BUTTON_WHEEL_DOWN: change_shot(1)
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		var n: int = event.physical_keycode - KEY_1
		if n >= 0 and n < Guns.shots().size():
			choose_shot(Guns.shots()[n])
			return true
	return false


## The shot some gun aboard can fire.
func _usable() -> Array:
	var out := {}
	for p: Dictionary in Guns.sets(ShipFittings.of(-1)):
		for s: String in Guns.gun(p.kind).takes: out[s] = true
	return Guns.shots().filter(func(s: String) -> bool: return out.has(s))


func change_shot(by: int) -> void:
	var can := _usable().filter(func(s: String) -> bool: return int(Game.shot.get(s, 0)) > 0)
	if can.is_empty(): return
	var at := can.find(Combat.shot_kind)
	choose_shot(can[posmod(at + by, can.size())] if at >= 0 else can[0])


func choose_shot(id: String) -> void:
	if not id in _usable():
		main.hud.message("No gun of yours fires %s." % String(Guns.shot(id).name).to_lower())
		return
	if int(Game.shot.get(id, 0)) <= 0:
		main.hud.message("There is no %s in the magazine." % String(Guns.shot(id).name).to_lower())
		return
	Combat.shot_kind = id
	_look_t = 0.0


func fire() -> String:
	if side == "": return ""
	var r := Combat.player_fire(side, look())
	match r:
		"loading": _tell("The %s guns are still loading." % side)
		"boarding": _tell("Every hand is fighting on deck: no one to serve the guns.")
		"no bearing": _tell("None of these guns can be trained that far round.")
		"no guns": _tell("There are no guns in her slots. Founders sell them in port (Gunfounder), and they are fitted under Ship components (I).")
		"no shot": _tell("There is no shot left for these guns. Gunfounders sell it.")
	_look_t = 0.0
	return r


func _tell(text: String) -> void:
	main.hud.message(text)


## Which way he looks, on the water.
func look() -> Vector2:
	var f: Vector3 = -(main.rig.cam as Camera3D).global_basis.z
	var v := Vector2(f.x, f.z)
	return v.normalized() if v.length() > 0.01 else Vector2.UP


func _process(delta: float) -> void:
	_t += delta
	var fighting: bool = Combat.in_fight and not main.boarding.active and main.cine_focus == null and not main.ship.wrecked
	_show = move_toward(_show, 1.0 if fighting else 0.0, delta * 2.5)
	_blades.visible = _show > 0.0 and main.prologue == null
	if _blades.visible: _blades.queue_redraw()
	var want: bool = _may() and Input.is_action_pressed("aim")
	if want != aiming: _aim(want)
	if not aiming: return
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.1
		var dir := look()
		# (over the bow or the stern a little either way doesn't change sides)
		var now := Combat.side_toward(dir)
		var fwd := Combat.battery_dir("bow", main.ship.heading)
		if side == "" or side == "bow" or now == "bow" or absf(absf(fwd.angle_to(dir)) - PI * 0.5) < PI * 0.5 - 0.10: side = now
		seen = Combat.preview(side, dir)
		_fill()
		_paint()
	_place()
	_mark.queue_redraw()


func _aim(on: bool) -> void:
	aiming = on
	main.rig.aiming = on
	_panel.visible = on
	_mark.visible = on
	_fan.visible = false
	for l: Label3D in _dists: l.visible = false
	_look_t = 0.0
	if on: side = ""
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


## Stage 2.25: whatever comes up in front of him while he holds Shift -- a corsair's challenge, the pause menu, any screen at all, whether the game stands still for it or not --
## the mouse is his again at once. A node of its own, for this one stands still with the game.
class MouseBack extends Node:
	var view: Node
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		process_priority = 100
	func _process(_d: float) -> void: view.mouse_back()


func mouse_back() -> void:
	if aiming and (get_tree().paused or not _may()): _aim(false)
	elif not aiming and not main.off_helm() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if aiming: _aim(false)


func _exit_tree() -> void:
	if aiming and DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


static func side_name(s: String) -> String:
	return {"port": "Port battery", "starboard": "Starboard battery", "bow": "Bow guns"}.get(s, "")


func _fill() -> void:
	var pieces: Array = seen.pieces
	_title.text = side_name(side) + ("   —   %d guns, %d loaded" % [seen.guns, seen.loaded] + ("" if seen.on == seen.guns else ", %d bear" % seen.on) if seen.guns > 0 else "")
	_odds.modulate = Color.WHITE
	if pieces.is_empty():
		_target.text = "No guns are fitted."
		_odds.text = "Buy them of a gunfounder in port, and fit them under Ship components (I)."
		_odds.add_theme_font_size_override("font_size", 14)
	else:
		_odds.add_theme_font_size_override("font_size", 19)
		var T: Dictionary = seen.target
		if not T.is_empty():
			var s: Dictionary = T.ref
			_target.text = "%s   ·   %s   ·   %d m   ·   hull %d of %d%s%s" % [Merchants.short_name(T.fleet), World.ships[s.type].name, int(seen.d), maxi(0, int(ceil(float(s.hp)))), int(s.max_hp),
				"   ·   sails %d%%" % int(float(s.rig) * 100.0) if float(s.get("rig", 1.0)) < 0.97 else "", "   ·   on fire" if float(s.get("burn", 0.0)) > 0.0 else ""]
			if seen.loaded > 0:
				_odds.text = "%d%% to hit   ·   about %s of %d balls   ·   about %d damage" % [int(round(seen.chance * 100.0)), _about(seen.hits), seen.loaded, int(round(seen.damage))]
				_odds.add_theme_color_override("font_color", GREEN if seen.chance > 0.55 else (GOLD if seen.chance > 0.28 else RED))
			else:
				_odds.text = "Loading…" if seen.on > 0 else "None of these guns bears there"
				_odds.add_theme_color_override("font_color", INK)
		else:
			var B: Dictionary = seen.beyond
			_target.text = "%s is out of range: %d m off, and the guns that bear reach %d m." % [Merchants.short_name(B.fleet), int(B.d), int(seen.far)] if not B.is_empty() else "No ship under these guns."
			_odds.text = "Range %d m" % int(seen.far if seen.far > 0.0 else seen.reach) if seen.reach > 0.0 else "No shot for these guns"
			_odds.add_theme_color_override("font_color", INK if seen.reach > 0.0 else RED)
	_guns.text = "     ".join(pieces.map(func(p: Dictionary) -> String:
		var fired: String = String(Guns.shot(p.shot).name).to_lower() if p.shot != "" else "no shot"
		return "%d × %s  (%s, %d m, %s)  %s" % [p.n, Guns.gun(p.kind).name, fired, int(p.reach), Guns.arc_text(p, side, p.shot), "does not bear" if not p.bears else "ready" if float(p.left) <= 0.0 else "%d s" % int(ceil(float(p.left)))]))
	var can := _usable()
	for id: String in _tiles:
		var tile: Array = _tiles[id]
		var n := int(Game.shot.get(id, 0))
		(tile[0] as Control).visible = id in can
		(tile[1] as Label).text = "%d: %d" % [tile[3], n]
		(tile[2] as Control).modulate = Color(1, 1, 1, 1.0 if n > 0 else 0.3)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.86, 0.80, 0.66, 0.30 if id == Combat.shot_kind else 0.10)
		sb.border_color = GOLD if id == Combat.shot_kind else Color(INK, 0.25)
		sb.set_border_width_all(2 if id == Combat.shot_kind else 1)
		sb.set_corner_radius_all(5)
		sb.set_content_margin_all(3)
		(tile[0] as PanelContainer).add_theme_stylebox_override("panel", sb)
	_panel.reset_size()


static func _about(x: float) -> String:
	return "%d" % int(round(x)) if absf(x - roundf(x)) < 0.25 or x > 6.0 else "%d or %d" % [int(floor(x)), int(ceil(x))]


# ------------------------------------------------------------------ the picture on the water
func _paint() -> void:
	var r: float = seen.reach
	_fan.visible = r > 0.0
	if r <= 0.0: return
	var arc: Vector2 = seen.arc
	var key := "%s %d %.3f %.3f" % [side, int(r), arc.x, arc.y]
	var from: float = (float(main.ship.length) * 0.42 if side == "bow" else float(main.ship.beam) * 0.55)
	if _fan.get_meta("key", "") != key:
		_fan.set_meta("key", key)
		# (a sector, looking down -Z, its narrow end at the ship's side)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var nr := 14
		var na := 28
		for i in nr + 1:
			for j in na + 1:
				var u := float(i) / nr
				var a := lerpf(arc.x, arc.y, float(j) / na)
				var d := lerpf(from, r, u)
				st.set_uv(Vector2(d / r, float(j) / na * 2.0 - 1.0))
				st.add_vertex(Vector3(sin(a) * d, 0, -cos(a) * d))
		for i in nr:
			for j in na:
				var k := i * (na + 1) + j
				for q in [k, k + 1, k + na + 1, k + 1, k + na + 2, k + na + 1]: st.add_index(q)
		_fan.mesh = st.commit()
		_fan.material_override = _mat
	_chart(r, arc)
	_mat.set_shader_parameter("rings", r / 50.0)
	_mat.set_shader_parameter("ready", Combat.player_ready(side))
	var mid := Combat.battery_dir(side, main.ship.heading)
	_mat.set_shader_parameter("aim", clampf(inverse_lerp(arc.x, arc.y, mid.angle_to(seen.bearing)) * 2.0 - 1.0, -1.0, 1.0))


## Stage 2.23: every set of guns can be trained so far and no further. The chart of the water, WAYS across by STEPS out: how likely a ball is to strike there, over the guns that bear, and what
## share of them do; and the ends of each set's own arc.
const WAYS := 48
var _map: ImageTexture

func _chart(r: float, arc: Vector2) -> void:
	var L: float = float(seen.target.L) if not seen.target.is_empty() else 22.0
	var guns: Array = seen.pieces.filter(func(p: Dictionary) -> bool: return p.shot != "")
	var arcs: Array = guns.map(func(p: Dictionary) -> Vector2: return Guns.arc(p, side, p.shot))
	var all := 0.0
	for p: Dictionary in guns: all += float(p.n)
	var rows := {}                                    # which sets bear -> [chances outward, share of the guns]
	var im := Image.create(STEPS, WAYS, false, Image.FORMAT_RGF)
	for j in WAYS:
		var a := lerpf(arc.x, arc.y, (j + 0.5) / WAYS)
		var who := 0
		for i in guns.size(): if a >= arcs[i].x and a <= arcs[i].y: who |= 1 << i
		if not rows.has(who):
			var on: Array = range(guns.size()).filter(func(i: int) -> bool: return who & (1 << i)).map(func(i: int) -> Dictionary: return guns[i])
			var n := 0.0
			for p: Dictionary in on: n += float(p.n)
			rows[who] = [Combat.chances_along(on, r, STEPS, L), n / maxf(1.0, all)]
		var row: Array = rows[who]
		for i in STEPS: im.set_pixel(i, j, Color((row[0] as PackedFloat32Array)[i], row[1], 0.0))
	if _map == null: _map = ImageTexture.create_from_image(im)
	else: _map.update(im)
	_mat.set_shader_parameter("chart", _map)
	var ends := PackedFloat32Array()
	for a: Vector2 in arcs:
		for x: float in [a.x, a.y]: ends.append(inverse_lerp(arc.x, arc.y, x) * 2.0 - 1.0)
	ends.resize(24)
	_mat.set_shader_parameter("ends", ends)
	_mat.set_shader_parameter("ends_n", mini(guns.size() * 2, 24))


func _place() -> void:
	if not _fan.visible: return
	var ship: Node3D = main.ship
	var mid := Combat.battery_dir(side, ship.heading)
	_fan.position = Vector3(ship.position.x, 0.9, ship.position.z)
	_fan.rotation = Vector3(0, atan2(-mid.x, -mid.y), 0)
	var r: float = seen.reach
	var edge: Vector2 = (seen.bearing as Vector2).rotated(0.10 if mid.angle_to(seen.bearing) < 0.0 else -0.10)        # (beside the line he looks along)
	var on: Array = seen.pieces.filter(func(p: Dictionary) -> bool: return p.bears)
	var c := Combat.chances_along(on if not on.is_empty() else seen.pieces, r, STEPS, float(seen.target.L) if not seen.target.is_empty() else 22.0) if _look_t > 0.095 else PackedFloat32Array()
	var cam: Camera3D = main.rig.cam
	var before := Vector2(-999, -999)
	for k in _dists.size():
		var l: Label3D = _dists[k]
		var d := 50.0 * (k + 1)
		var last := k == _dists.size() - 1
		if last: d = r
		l.visible = d <= r and (last or r - d > 22.0)
		l.position = Vector3(ship.position.x + edge.x * d, 2.5, ship.position.z + edge.y * d)
		if l.visible:                                    # (not on top of one another, seen from low down)
			var at := cam.unproject_position(l.position)
			if cam.is_position_behind(l.position) or at.distance_to(before) < 24.0: l.visible = false
			else: before = at
		if not c.is_empty(): l.text = "%d m  %d%%" % [int(d), int(round(c[clampi(int(d / r * STEPS), 0, STEPS - 1)] * 100.0))]


## Brackets round the ship under his guns, or a grey ring on one out of reach.
func _draw_mark() -> void:
	if not aiming or seen.is_empty(): return
	var cam: Camera3D = main.rig.cam
	var T: Dictionary = seen.target if not seen.target.is_empty() else seen.beyond
	if T.is_empty(): return
	var s: Dictionary = T.ref
	var L := float(s.L)
	var at := Vector3(s.pos.x, L * 0.30, s.pos.y)
	if cam.is_position_behind(at): return
	var c := cam.unproject_position(at)
	var r := clampf(c.distance_to(cam.unproject_position(at + cam.global_basis.x * L * 0.62)), 22.0, 260.0)
	var col := Color(0.7, 0.7, 0.7, 0.8) if seen.target.is_empty() else (GREEN if seen.chance > 0.55 else (GOLD if seen.chance > 0.28 else RED))
	for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p: Vector2 = c + q * r
		_mark.draw_line(p, p - Vector2(q.x * r * 0.35, 0), col, 3.0, true)
		_mark.draw_line(p, p - Vector2(0, q.y * r * 0.35), col, 3.0, true)
	if not seen.target.is_empty():
		var w := r * 1.4
		var hp := clampf(float(s.hp) / float(s.max_hp), 0.0, 1.0)
		var o := c + Vector2(-w * 0.5, -r - 12.0)
		_mark.draw_rect(Rect2(o, Vector2(w, 6)), Color(0, 0, 0, 0.6))
		_mark.draw_rect(Rect2(o, Vector2(w * hp, 6)), RED.lerp(GREEN, hp))


# ------------------------------------------------------------------ what a ball did, over the place it struck
func _on_struck(at: Vector3, hull: float, crew: int, rig: float, on_player: bool, by_player: bool) -> void:
	if not (on_player or by_player) or DisplayServer.get_name() == "headless": return
	if main.rig.cam.global_position.distance_to(at) > 700.0: return
	var l := Label3D.new()
	l.text = "−%d" % maxi(1, int(round(hull))) if hull >= 0.5 else ""
	if crew > 0: l.text += "  %d hand%s" % [crew, "" if crew == 1 else "s"]
	if rig > 0.02: l.text += "  sails"
	if l.text == "": l.queue_free(); return
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0013
	l.font_size = 30
	l.outline_size = 10
	l.outline_modulate = Color(0.1, 0.05, 0.03)
	l.modulate = RED if on_player else Color(1.0, 0.92, 0.6)
	add_child(l)
	l.global_position = at + Vector3(randf_range(-2, 2), 4.0, randf_range(-2, 2))
	var tw := l.create_tween()
	tw.tween_property(l, "global_position", l.global_position + Vector3(0, 6.0, 0), 1.6)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.6).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 1.6).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)


# ------------------------------------------------------------------ two blades
const BEAT := 1.5                     # seconds from one clash to the next

func _draw_blades() -> void:
	var u := fposmod(_t, BEAT) / BEAT                                  # 0: they meet
	# back slowly, and in with a rush
	var open := 0.0
	if u < 0.12: open = sin(u / 0.12 * PI * 0.5) * 0.30
	elif u < 0.72: open = lerpf(0.30, 1.0, smoothstep(0.12, 0.72, u))
	else: open = 1.0 - pow((u - 0.72) / 0.28, 2.4)
	var y := lerpf(-70.0, 0.0, smoothstep(0.0, 1.0, _show))
	var fade := Color(1, 1, 1, _show)
	for sg: float in [-1.0, 1.0]:
		var ang := sg * (0.62 + 0.50 * open)
		_blades.draw_set_transform(Vector2(85.0 + sg * (34.0 + 10.0 * open), 82.0 + y), -ang, Vector2(sg, 1.0))
		_cutlass(fade)
	_blades.draw_set_transform(Vector2.ZERO)
	if u < 0.20:
		var k := 1.0 - u / 0.20
		var c := Vector2(85.0, 34.0 + y)
		for i in 9:
			var a := i * TAU / 9.0 + 0.3
			var r := 6.0 + (1.0 - k) * 26.0
			_blades.draw_line(c + Vector2.from_angle(a) * r * 0.45, c + Vector2.from_angle(a) * r, Color(1.0, 0.85, 0.35, k * _show), 2.0, true)
		_blades.draw_circle(c, 5.0 * k + 1.0, Color(1.0, 0.97, 0.8, k * _show))


## A cutlass standing on its pommel, edge to the left (toward the other).
func _cutlass(fade: Color) -> void:
	var back := PackedVector2Array([Vector2(3.5, -14), Vector2(5.0, -30), Vector2(4.5, -46), Vector2(1.5, -60), Vector2(-5.0, -73)])
	var edge := PackedVector2Array([Vector2(-6.5, -58), Vector2(-5.0, -44), Vector2(-3.8, -30), Vector2(-3.5, -14)])
	var blade := back.duplicate()
	blade.append_array(edge)
	var rim := blade.duplicate()
	rim.append(blade[0])
	_blades.draw_polyline(rim, Color(0.05, 0.07, 0.10) * fade, 4.0, true)
	_blades.draw_colored_polygon(blade, Color(0.80, 0.84, 0.88) * fade)
	_blades.draw_polyline(PackedVector2Array([Vector2(1.6, -15), Vector2(2.4, -32), Vector2(1.4, -48), Vector2(-1.8, -61)]), Color(0.55, 0.60, 0.67) * fade, 2.0, true)
	_blades.draw_polyline(PackedVector2Array([Vector2(-3.5, -14), Vector2(-3.8, -30), Vector2(-5.0, -44), Vector2(-6.5, -58), Vector2(-5.0, -73)]), Color(0.98, 0.99, 1.0) * fade, 1.3, true)
	# grip, shell guard and pommel
	_blades.draw_line(Vector2(0, -12), Vector2(0, 4), Color(0.05, 0.07, 0.10) * fade, 8.0, true)
	_blades.draw_line(Vector2(0, -12), Vector2(0, 4), Color(0.36, 0.20, 0.11) * fade, 5.0, true)
	var guard := PackedVector2Array([Vector2(7, -14), Vector2(-8, -14), Vector2(-11, -6), Vector2(-8, 3), Vector2(0, 6)])
	_blades.draw_polyline(guard, Color(0.05, 0.07, 0.10) * fade, 6.0, true)
	_blades.draw_polyline(guard, Color(0.88, 0.68, 0.26) * fade, 3.2, true)
	_blades.draw_circle(Vector2(0, 6), 4.2, Color(0.05, 0.07, 0.10) * fade)
	_blades.draw_circle(Vector2(0, 6), 2.9, Color(0.88, 0.68, 0.26) * fade)
