extends CanvasLayer
## Stage 2.44: the whole town on one sheet (M ashore, or a click on the small plan), as the World Map is for the sea: drag to move it, the wheel to zoom about the pointer, from the whole
## town down to a street. The same plan as the small one (town_minimap.gd): every house as it stands, the shops and offices by name, the captain, his ship, and where the errand he follows leads.
## C centres on the captain; M or Esc closes.

const MARGIN := 36.0
const STEP := 1.25
const NAVY := Color(0.10, 0.16, 0.28)
const CLOSE := 7.0                 # pixels a metre, zoomed all the way in

var mini: Control                  # the small plan: whose ground, houses and names these are
var _map: Control
var _foot: Label
var _title: Label
var _c := Vector2.ZERO             # the middle of the map (metres, x east, z south)
var _s := 1.0                      # pixels a metre
var _drag := false
var _mouse := Vector2(-1, -1)
var _fresh := false
var _all := Rect2()                # what there is to see


func _ready() -> void:
	add_to_group("modal_ui")
	layer = 9
	visible = false
	UIKit.dim(self, 0.55)
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.96, 0.91, 0.78)
	sb.border_color = Color(0.45, 0.33, 0.12)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(12)
	p.add_theme_stylebox_override("panel", sb)
	add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.offset_left = MARGIN; p.offset_top = MARGIN; p.offset_right = -MARGIN; p.offset_bottom = -MARGIN
	var v := UIKit.vbox(p, 6)
	var head := HBoxContainer.new()
	v.add_child(head)
	_title = UIKit.label(head, "", 24, NAVY)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for b: Array in [["The whole town", whole], ["Where I am  (C)", centre], ["Close  (M)", close]]:
		var btn := UIKit.button(head, b[0], b[1], 34.0)
		btn.add_theme_font_size_override("font_size", 15)
		btn.focus_mode = Control.FOCUS_NONE
	_map = Control.new()
	_map.clip_contents = true
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_map.draw.connect(_draw_map)
	_map.gui_input.connect(_on_input)
	_map.mouse_exited.connect(func(): _mouse = Vector2(-1, -1))
	v.add_child(_map)
	_foot = UIKit.label(v, "Drag to move  ·  wheel to zoom  ·  C where I am  ·  M or Esc close          red arrow: you   ·   blue: your ship   ·   gold ring: the errand you follow", 14, Color(0.45, 0.33, 0.12))


func open(title: String) -> void:
	_title.text = title
	_all = Rect2()
	for q: Array in mini._polys:
		if (q[0] as PackedVector2Array).is_empty(): continue
		for c: Vector2 in q[0]: _all = _all.expand(c) if _all.has_area() else Rect2(c - Vector2(1, 1), Vector2(2, 2))
	for c: Vector2 in [mini.player_pos, mini.ship_pos]: if c != Vector2.INF: _all = _all.expand(c)
	_all = _all.grow(18.0)
	visible = true
	_fresh = true


func close() -> void:
	visible = false
	_drag = false


func _least() -> float: return minf(_map.size.x / _all.size.x, _map.size.y / _all.size.y)


func whole() -> void:
	_s = _least()
	_c = _all.get_center()


func centre() -> void:
	_s = maxf(_s, 3.0)
	_c = mini.player_pos
	_hold()


func zoom(k: float, at: Vector2) -> void:
	var was := to_town(at)
	_s = clampf(_s * k, _least(), CLOSE)
	_c += was - to_town(at)
	_hold()


func to_town(q: Vector2) -> Vector2: return _c + (q - _map.size * 0.5) / _s
func to_map(p: Vector2) -> Vector2: return (p - _c) * _s + _map.size * 0.5


## (the town is never dragged off the sheet)
func _hold() -> void:
	var half := _map.size * 0.5 / _s
	for i in 2: _c[i] = _all.get_center()[i] if half[i] * 2.0 >= _all.size[i] else clampf(_c[i], _all.position[i] + half[i], _all.end[i] - half[i])


func _on_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		if ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]: _drag = ev.pressed
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_UP: zoom(STEP, ev.position)
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom(1.0 / STEP, ev.position)
	elif ev is InputEventMouseMotion:
		_mouse = ev.position
		if _drag:
			_c -= ev.relative / _s
			_hold()


func _process(_d: float) -> void:
	if not visible: return
	if _fresh and _map.size.x > 100.0:
		_fresh = false
		whole()
	_map.queue_redraw()


func _draw_map() -> void:
	var size: Vector2 = _map.size
	var land := Color(0.62, 0.68, 0.48)
	_map.draw_rect(Rect2(Vector2.ZERO, size), land)
	if mini._tex == null: return
	var t := Transform2D(0.0, Vector2(_s, _s), 0.0, size * 0.5 - _c * _s)
	var r: Rect2 = mini._rect
	# (the sea goes on beyond the ground that was laid for the town)
	var sea := Color(0.36, 0.58, 0.70)
	if mini.sea_side != Vector2.ZERO:
		var o: Vector2 = mini.sea_side
		var far := 3000.0
		var a: Vector2 = mini.sea_at
		var n := Vector2(-o.y, o.x)
		_map.draw_colored_polygon(t * PackedVector2Array([a - n * far, a + n * far, a + n * far + o * far, a - n * far + o * far]), sea)
	_map.draw_texture_rect(mini._tex, Rect2(t * r.position, r.size * _s), false)
	for p: Array in mini._polys:
		for q: PackedVector2Array in mini.shown(p[0], t, size): _map.draw_colored_polygon(q, p[1])
	var font := ThemeDB.fallback_font
	var fs := clampi(int(11.0 + _s * 1.1), 12, 17)
	var taken: Array = []
	for p: Array in mini._polys:
		if p[2] == "": continue
		var c: Vector2 = t * (p[3] as Vector2)
		if not Rect2(Vector2.ZERO, size).grow(20.0).has_point(c): continue
		var w := font.get_string_size(p[2], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var box := Rect2(c + Vector2(-w * 0.5, -fs * 0.7), Vector2(w, fs * 1.15))
		for k in 5:                                      # (two names in one place: one above the other)
			if not taken.any(func(o: Rect2) -> bool: return o.intersects(box)): break
			box.position.y += fs * 1.15
		taken.append(box)
		var at := box.position + Vector2(0, fs * 0.95)
		_map.draw_string_outline(font, at, p[2], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(1, 0.97, 0.88, 0.9))
		_map.draw_string(font, at, p[2], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.15, 0.1, 0.05))
	if mini.ship_pos != Vector2.INF:
		var c: Vector2 = t * mini.ship_pos
		_map.draw_circle(c, 7.0, Color(1, 1, 1, 0.9))
		_map.draw_circle(c, 5.0, Color(0.1, 0.25, 0.5))
		_map.draw_string_outline(font, c + Vector2(10, 5), "Your ship", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(1, 0.97, 0.88, 0.9))
		_map.draw_string(font, c + Vector2(10, 5), "Your ship", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.1, 0.25, 0.5))
	if mini.goal != Vector2.INF:
		var c: Vector2 = (t * mini.goal).clamp(Vector2(16, 16), size - Vector2(16, 16))
		var rad := 13.0 + 2.0 * sin(Time.get_ticks_msec() / 260.0)
		_map.draw_arc(c, rad, 0.0, TAU, 32, Color(0.25, 0.14, 0.02, 0.8), 6.0, true)
		_map.draw_arc(c, rad, 0.0, TAU, 32, Color(1.0, 0.80, 0.2), 3.5, true)
	if mini.sought != Vector2.INF:
		var c: Vector2 = (t * mini.sought).clamp(Vector2(16, 16), size - Vector2(16, 16))
		var rad := 10.0 + 2.0 * sin(Time.get_ticks_msec() / 200.0)
		var green := Color(0.10, 0.45, 0.30)
		_map.draw_circle(c, 5.0, green)
		_map.draw_arc(c, rad, 0.0, TAU, 32, Color(1, 1, 1, 0.9), 5.0, true)
		_map.draw_arc(c, rad, 0.0, TAU, 32, green, 3.0, true)
		_map.draw_string_outline(font, c + Vector2(15, 5), mini.sought_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(1, 0.97, 0.88, 0.9))
		_map.draw_string(font, c + Vector2(15, 5), mini.sought_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, green)
	var p0: Vector2 = t * mini.player_pos
	var fwd := Vector2(-sin(mini.player_dir), -cos(mini.player_dir))
	var side := Vector2(fwd.y, -fwd.x)
	_map.draw_circle(p0, 14.0, Color(1, 1, 1, 0.35))
	_map.draw_colored_polygon(PackedVector2Array([p0 + fwd * 13, p0 - fwd * 8 + side * 8, p0 - fwd * 4, p0 - fwd * 8 - side * 8]), Color(0.85, 0.15, 0.1))
	# which way is north, and how far is a hundred metres
	_map.draw_string(font, Vector2(size.x * 0.5 - 5, 22), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, NAVY)
	var bar := 100.0 if _s < 3.0 else 20.0
	var y := size.y - 18.0
	_map.draw_line(Vector2(20, y), Vector2(20 + bar * _s, y), NAVY, 3.0)
	_map.draw_string(font, Vector2(22, y - 6), "%d m" % int(bar), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, NAVY)
