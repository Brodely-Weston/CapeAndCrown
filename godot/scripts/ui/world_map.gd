extends CanvasLayer
## Stage 1.65: the World Map (M at sea). The whole chart (assets/textures/world_map.png, the minimap's chart): drag
## with the mouse to move it, the wheel to zoom about the pointer -- from the whole world (zoomed all the way out) to
## the minimap's own scale (zoomed all the way in). East and west wrap round, as the world does. Ports are marked
## once he has been in them (Stage 1.88: Game.visited), or, as a ring, if he has them only from a map he bought (1.89: Game.charted; named as the scale allows), with our ship and her wreck, if she has one. C centres on the ship; M or Esc closes.
## The game runs on while it is open (the helm stays amidships, as with the fleet screen).

signal closed

const MARGIN := 36.0
const ZOOM_STEP := 1.25
const NAVY := Color(0.10, 0.16, 0.28)
const GOLD := Color(0.93, 0.78, 0.36)
const SEA := Color(0.16, 0.42, 0.66)
const HUD := preload("res://scripts/hud.gd")

var ship: Node3D                 # the player's ship (main.gd)
var helmsman: Node                # Stage 2.38: a port clicked on is where he is to make for (scripts/helmsman.gd)
var _down := Vector2.INF
var _panel: Control              # the framed map
var _map: Control                # where the chart is drawn (clips)
var _title: Label
var _foot: Label
var _center := Vector2.ZERO      # world x, z at the middle of the map
var _scale := 400.0              # metres per screen pixel
var _drag := false
var _mouse := Vector2(-1, -1)    # the pointer over the map (map-local), or (-1, -1)
var _chart: Texture2D
var _full_w := 0.0               # metres the chart covers
var _full_h := 0.0
var _fresh := false               # just opened: centre on the ship when laid out


func _ready() -> void:
	layer = 9
	visible = false
	_chart = load("res://assets/textures/world_map.png")
	_full_w = float(_chart.get_width()) * World.map_cell
	_full_h = float(_chart.get_height()) * World.map_cell
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	UIKit.dim(root, 0.55)
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.96, 0.91, 0.78)
	sb.border_color = Color(0.45, 0.33, 0.12)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14; sb.content_margin_right = 14; sb.content_margin_top = 8; sb.content_margin_bottom = 10
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.offset_left = MARGIN; _panel.offset_top = MARGIN; _panel.offset_right = -MARGIN; _panel.offset_bottom = -MARGIN
	root.add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_panel.add_child(v)
	_title = UIKit.label(v, "World Map", 24, NAVY)
	_map = Control.new()
	_map.clip_contents = true
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map.mouse_filter = Control.MOUSE_FILTER_STOP
	_map.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_map.draw.connect(_draw_map)
	_map.gui_input.connect(_on_map_input)
	_map.mouse_exited.connect(func():
		_mouse = Vector2(-1, -1)
		_map.queue_redraw())
	_map.resized.connect(func():
		if not _fresh and _map.size.x > 100.0:
			_scale = clampf(_scale, min_scale(), max_scale())
			_clamp())
	v.add_child(_map)
	_foot = UIKit.label(v, "", 14, Color(0.45, 0.33, 0.12))


## Zoomed all the way in: the minimap's scale (its span across its width).
func min_scale() -> float:
	return HUD.MINIMAP_SPAN / HUD.MINIMAP_PX


## Zoomed all the way out: the whole world in view.
func max_scale() -> float:
	var s := _map.size
	if s.x < 10.0 or s.y < 10.0:
		return 1000.0
	return maxf(_full_w / s.x, _full_h / s.y)


func toggle() -> void:
	if visible: close()
	else: open()


func open() -> void:
	visible = true
	_fresh = true                             # centred on the ship once the map has its size (_process)
	_map.queue_redraw()


func close() -> void:
	visible = false
	_drag = false
	closed.emit()


func centre_on_ship() -> void:
	if ship and is_instance_valid(ship):
		_center = Vector2(ship.position.x, ship.position.z)
		_clamp()
		_map.queue_redraw()


## Zoom by `factor` (>1 out) keeping the world point under `at` (map-local) where it is.
func zoom(factor: float, at: Vector2) -> void:
	var before := to_world(at)
	_scale = clampf(_scale * factor, min_scale(), max_scale())
	_center += before - to_world(at)
	_clamp()
	_map.queue_redraw()


## (tests, screenshots) zoom to `k` times the closest scale, about the middle.
func set_zoom(k: float) -> void:
	_scale = clampf(min_scale() * k, min_scale(), max_scale())
	_clamp()
	_map.queue_redraw()


func scale_now() -> float:
	return _scale


func center_now() -> Vector2:
	return _center


func to_world(q: Vector2) -> Vector2:
	return _center + (q - _map.size * 0.5) * _scale


func to_screen(p: Vector2) -> Vector2:
	return _map.size * 0.5 + (p - _center) * _scale_inv()


func _scale_inv() -> float:
	return 1.0 / _scale


## Keep the chart on the map: north and south clamp to its edges; east and west wrap (World.wrap_w) when the world is
## wider than the map, else it sits in the middle.
func _clamp() -> void:
	var half := _map.size * 0.5 * _scale
	var top := World.z0
	var bottom := World.z0 + _full_h
	if half.y * 2.0 >= _full_h:
		_center.y = (top + bottom) * 0.5
	else:
		_center.y = clampf(_center.y, top + half.y, bottom - half.y)
	var ww := World.wrap_w if World.wrap_w > 0.0 else _full_w
	if half.x * 2.0 >= ww - 1.0 or World.wrap_w == 0.0 and half.x * 2.0 >= _full_w:
		_center.x = World.x0 + ww * 0.5
	elif World.wrap_w > 0.0:
		_center.x = World.x0 + fposmod(_center.x - World.x0, ww)
	else:
		_center.x = clampf(_center.x, World.x0 + half.x, World.x0 + _full_w - half.x)


## The copies of the world to draw side by side (east-west offsets, metres).
func _copies() -> Array:
	if World.wrap_w <= 0.0:
		return [0.0]
	var half_w := _map.size.x * 0.5 * _scale
	var out: Array = []
	for k in [-1, 0, 1]:
		var x0: float = World.x0 + float(k) * World.wrap_w
		if x0 + World.wrap_w >= _center.x - half_w and x0 <= _center.x + half_w:
			out.append(float(k) * World.wrap_w)
	return out


func _on_map_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_drag = mb.pressed
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed: _down = mb.position
				elif _down.distance_to(mb.position) < 5.0: _click(mb.position)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom(1.0 / ZOOM_STEP, mb.position)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom(ZOOM_STEP, mb.position)
		_map.accept_event()
	elif ev is InputEventMouseMotion:
		var mm := ev as InputEventMouseMotion
		_mouse = mm.position
		if _drag:
			_center -= mm.relative * _scale
			_clamp()
		_map.queue_redraw()
		_map.accept_event()
	elif ev is InputEventMagnifyGesture:
		zoom(1.0 / (ev as InputEventMagnifyGesture).factor, (ev as InputEventMagnifyGesture).position)
	elif ev is InputEventPanGesture:
		_center += (ev as InputEventPanGesture).delta * _scale * 8.0
		_clamp()
		_map.queue_redraw()


## The known port under the pointer, or {}.
func port_at(q: Vector2) -> Dictionary:
	var best := {}
	var bd := 14.0
	for off: float in _copies():
		for p in World.ports:
			if not Game.knows(p.id): continue
			var d := to_screen(Vector2(float(p.dock[0]) + off, float(p.dock[1]))).distance_to(q)
			if d < bd:
				bd = d
				best = p
	return best


## A port clicked on is made the destination; the same one again, and it isn't.
func _click(q: Vector2) -> void:
	var p := port_at(q)
	if p.is_empty() or helmsman == null: return
	helmsman.set_destination("" if Game.destination == p.id else String(p.id))
	_map.queue_redraw()


## The way she is to go, and a ring round the port at the end of it.
func _draw_destination(area: Rect2) -> void:
	var p := World.port_by_id(Game.destination)
	if p.is_empty(): return
	var gold := Color(0.35, 1.0, 0.75)
	var way: PackedVector2Array = helmsman.path if helmsman else PackedVector2Array()
	for off: float in _copies():
		if way.size() > 1 and ship:
			var line := PackedVector2Array([to_screen(Vector2(ship.position.x + off, ship.position.z))])
			for i in range(helmsman.at, way.size()): line.append(to_screen(way[i] + Vector2(off, 0.0)))
			if line.size() > 1:
				_map.draw_polyline(line, Color(0.05, 0.08, 0.14, 0.7), 4.0)
				_map.draw_polyline(line, gold, 2.0)
		var q := to_screen(Vector2(float(p.dock[0]) + off, float(p.dock[1])))
		if not area.grow(20.0).has_point(q): continue
		_map.draw_arc(q, 13.0, 0.0, TAU, 24, Color(0.05, 0.08, 0.14), 4.5)
		_map.draw_arc(q, 13.0, 0.0, TAU, 24, gold, 2.5)


func _process(_delta: float) -> void:
	if not visible:
		return
	if _fresh and _map.size.x > 100.0 and _map.size.y > 100.0:
		_fresh = false
		if ship and is_instance_valid(ship):
			_center = Vector2(ship.position.x, ship.position.z)
		_scale = clampf(min_scale() * 3.0, min_scale(), max_scale())
		_clamp()
	_map.queue_redraw()                           # the ship moves on


func _draw_map() -> void:
	var s := _map.size
	_map.draw_rect(Rect2(Vector2.ZERO, s), SEA)
	var inv := _scale_inv()
	var area := Rect2(Vector2.ZERO, s)
	# (Stage 1.66) beyond the chart's north edge (84.8 N), the polar ice -- not open sea
	var top := to_screen(Vector2(_center.x, World.z0)).y
	if top > 0.0:
		_map.draw_rect(Rect2(0.0, 0.0, s.x, top + 1.0), Color(0.92, 0.94, 0.97))
	# (Stage 1.68) ...and beyond its south edge (70 S), Antarctica's ice
	var bottom := to_screen(Vector2(_center.x, World.z0 + _full_h)).y
	if bottom < s.y:
		_map.draw_rect(Rect2(0.0, bottom - 1.0, s.x, s.y - bottom + 1.0), Color(0.92, 0.94, 0.97))
	for off: float in _copies():
		var tl := to_screen(Vector2(World.x0 + off, World.z0))
		_map.draw_texture_rect(_chart, Rect2(tl, Vector2(_full_w, _full_h) * inv), false)
	var font := ThemeDB.fallback_font
	# ports: capitals named from a middling scale, the rest once well in
	var name_cap := _scale < 260.0
	var name_all := _scale < 90.0
	for off: float in _copies():
		for p in World.ports:
			if not Game.knows(p.id): continue
			var been: bool = Game.visited.has(p.id)
			var q := to_screen(Vector2(float(p.dock[0]) + off, float(p.dock[1])))
			if not area.grow(40.0).has_point(q):
				continue
			var cap: bool = p.get("kind", "") == "capital"
			var r := (4.0 if cap else 2.6) if _scale < 260.0 else (2.6 if cap else 1.6)
			if been:
				_map.draw_circle(q, r + 1.0, Color(0.1, 0.08, 0.05))
				_map.draw_circle(q, r, Color(1, 0.88, 0.45) if cap else Color(0.95, 0.85, 0.65))
			else:                         # known by hearsay: a ring
				_map.draw_arc(q, r + 0.6, 0.0, TAU, 18, Color(0.1, 0.08, 0.05), 3.4)
				_map.draw_arc(q, r + 0.6, 0.0, TAU, 18, Color(1, 0.93, 0.7), 1.6)
			if (cap and name_cap) or name_all:
				var fs := 14 if cap else 12
				_map.draw_string_outline(font, q + Vector2(7, 5), String(p.name), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(0.05, 0.08, 0.14))
				_map.draw_string(font, q + Vector2(7, 5), String(p.name), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE if been else Color(0.86, 0.88, 0.80))
	# the pirates' lairs we have found, and what floats that we know of (Stage 2.39)
	for id: String in Lairs.known:
		for off: float in _copies():
			var lq := to_screen((Lairs.L[id].at as Vector2) + Vector2(off, 0.0))
			if not area.has_point(lq): continue
			_map.draw_circle(lq, 6.0, Color(0.1, 0.05, 0.05))
			_map.draw_line(lq + Vector2(-3, -3), lq + Vector2(3, 3), Color(0.95, 0.35, 0.28), 2.0)
			_map.draw_line(lq + Vector2(-3, 3), lq + Vector2(3, -3), Color(0.95, 0.35, 0.28), 2.0)
			_map.draw_string_outline(font, lq + Vector2(9, 5), Lairs.L[id].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0.05, 0.08, 0.14))
			_map.draw_string(font, lq + Vector2(9, 5), Lairs.L[id].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.72, 0.62))
	# captains of ours who are away (Stage 2.39)
	for sh: Dictionary in Fleet.ships:
		if not sh.has("away") or sh.state == "sinking": continue
		for off: float in _copies():
			var cq := to_screen((sh.pos as Vector2) + Vector2(off, 0.0))
			if not area.has_point(cq): continue
			_map.draw_circle(cq, 4.5, Color(0.08, 0.1, 0.14))
			_map.draw_circle(cq, 3.0, Color(0.55, 0.95, 0.6))
			var who: String = sh.captain.name if sh.has("captain") else sh.name
			_map.draw_string_outline(font, cq + Vector2(8, 4), who, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0.05, 0.08, 0.14))
			_map.draw_string(font, cq + Vector2(8, 4), who, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.75, 1.0, 0.78))
	# where our errands lead (Stage 1.86)
	var at := {}                                 # (several in one place: their names one above another)
	for e: Dictionary in Quests.places():
		at[e.pos] = int(at.get(e.pos, 0)) + 1
		var up := Vector2(12, -10 - 15 * (int(at[e.pos]) - 1))
		for off: float in _copies():
			var eq := to_screen((e.pos as Vector2) + Vector2(off, 0.0))
			if not area.has_point(eq): continue
			if not e.tracked:                         # (Stage 2.44: a small mark for the others; the ring is for the one he follows)
				var dq := eq + Vector2(9, -7 - 15 * (int(at[e.pos]) - 1))
				_map.draw_colored_polygon(PackedVector2Array([dq + Vector2(0, -5), dq + Vector2(4, 0), dq + Vector2(0, 5), dq + Vector2(-4, 0)]), Color(0.1, 0.08, 0.05))
				_map.draw_string_outline(font, dq + Vector2(7, 4), String(e.title), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0.05, 0.08, 0.14))
				_map.draw_string(font, dq + Vector2(7, 4), String(e.title), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.86, 0.84, 0.76))
				continue
			var er := maxf(10.0, eq.distance_to(to_screen((e.pos as Vector2) + Vector2(off + float(e.radius), 0.0))))          # (a search as wide as it is: Stage 2.39)
			_map.draw_arc(eq, er, 0.0, TAU, 40, Color(0.1, 0.08, 0.05), 4.5)
			_map.draw_arc(eq, er, 0.0, TAU, 40, Color(1.0, 0.8, 0.25), 2.5)
			_map.draw_string_outline(font, eq + up, String(e.title), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0.05, 0.08, 0.14))
			_map.draw_string(font, eq + up, String(e.title), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.88, 0.5))
	# the wreck, if she lies somewhere
	if not Game.wreck.is_empty():
		var wp: Vector2 = Game.wreck.pos
		for off: float in _copies():
			var wq := to_screen(wp + Vector2(off, 0.0))
			if area.has_point(wq):
				_map.draw_line(wq + Vector2(-6, -6), wq + Vector2(6, 6), Color(0.9, 0.2, 0.15), 3.0)
				_map.draw_line(wq + Vector2(-6, 6), wq + Vector2(6, -6), Color(0.9, 0.2, 0.15), 3.0)
	for w: Dictionary in Game.wrecks:                 # Stage 2.63: and those he knows of, on the bottom, in a harbour or at a yard
		if not w.known or w.own or w.state == "tow": continue
		for off: float in _copies():
			var kq := to_screen((w.pos as Vector2) + Vector2(off, 0.0))
			if not area.has_point(kq): continue
			_map.draw_line(kq + Vector2(-5, -5), kq + Vector2(5, 5), Color(0.42, 0.28, 0.10), 2.5)
			_map.draw_line(kq + Vector2(-5, 5), kq + Vector2(5, -5), Color(0.42, 0.28, 0.10), 2.5)
			if String(w.given) != "":
				_map.draw_string_outline(font, kq + Vector2(8, 4), String(w.given), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0.05, 0.08, 0.14))
				_map.draw_string(font, kq + Vector2(8, 4), String(w.given), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.92, 0.86, 0.70))
	_draw_destination(area)
	# our ship
	if ship and is_instance_valid(ship):
		var h: float = ship.heading
		var f := Vector2(-sin(h), -cos(h))
		var rt := Vector2(-f.y, f.x)
		for off: float in _copies():
			var c := to_screen(Vector2(ship.position.x + off, ship.position.z))
			if not area.grow(20.0).has_point(c):
				continue
			_map.draw_circle(c, 13.0, Color(1, 1, 1, 0.18))
			var tri := PackedVector2Array([c + f * 12, c - f * 8 + rt * 7, c - f * 3, c - f * 8 - rt * 7])
			_map.draw_colored_polygon(tri, Color.WHITE)
			tri.append(tri[0])
			_map.draw_polyline(tri, Color(0.05, 0.08, 0.14), 1.5)
	_map.draw_rect(area, Color(0.45, 0.33, 0.12), false, 2.0)
	# where the pointer is, and the scale
	var where := ""
	if _mouse.x >= 0.0:
		var w := to_world(_mouse)
		var lon := wrapf(w.x / World.DEG - 20.0, -180.0, 180.0)
		var lat := 36.0 - w.y / World.DEG
		var under := port_at(_mouse)
		if not under.is_empty() and helmsman: where = "%s: click to %s   ·   " % [under.name, "make for it no longer" if Game.destination == under.id else "make for it"]
		else: where = "%.2f°%s  %.2f°%s   ·   " % [absf(lat), "N" if lat >= 0 else "S", absf(lon), "W" if lon < 0 else "E"]
	var deg := _scale * 100.0 / World.DEG
	var at_min := _scale <= min_scale() * 1.001
	var at_max := _scale >= max_scale() * 0.999
	_foot.text = "%s100 px ≈ %s°%s   ·   Drag to move · Wheel to zoom · C: centre on your ship · M or Esc: close   ·   Ports visited: %d%s" % [
		where, str(snappedf(deg, 0.1)) if deg < 10.0 else str(int(round(deg))), "  (closest: the minimap's scale)" if at_min else ("  (the whole world)" if at_max else ""), Game.visited.size(), "" if Game.charted.is_empty() else "   (rings: known from maps)"]
