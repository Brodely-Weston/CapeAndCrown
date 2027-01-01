extends CanvasLayer
## Stage 2.12: a ship built to order (Shipwright). On the left the hulls this yard lays down; in the middle the one he is looking at, turning
## slowly, as she would come off the slip, and her figures; on the right what she is to be built of, what goes into her, and the price.
## Underneath, what is on the slips. Opened from the port screen, and by the master shipwright ashore.

signal delivered(s: Dictionary)

const INK := UIKit.INK
const NAVY := UIKit.NAVY
const GOLD := UIKit.GOLD
const RED := Color(0.62, 0.16, 0.1)
const GREEN := Color(0.15, 0.42, 0.18)
const PIC := Vector2i(424, 262)

var port := "lisbon"
var type := ""
var build := {}
var use_hold := true
var _purse: Label
var _hulls: VBoxContainer
var _view: SubViewport
var _turn: Node3D
var _cam: Camera3D
var _model: Node3D
var _name: Label
var _about: Label
var _figures: GridContainer
var _parts: VBoxContainer
var _bill: GridContainer
var _hold: CheckBox
var _total: Label
var _given: LineEdit
var _order: Button
var _slips: VBoxContainer
var _said: Label
var _dressed := ""


func _ready() -> void:
	add_to_group("modal_ui")
	layer = 9
	visible = false
	UIKit.dim(self, 0.5)
	var p := UIKit.panel(1190.0)
	(p.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(16)
	add_child(p)
	var v := UIKit.vbox(p, 6)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	v.add_child(head)
	var t := UIKit.label(head, "A ship built to order", 25, NAVY)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_purse = UIKit.label(head, "", 17, INK)
	UIKit.button(head, "Close  (Esc)", close, 34.0).add_theme_font_size_override("font_size", 15)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	v.add_child(body)
	# --- the hulls
	var ls := _scroll(body, Vector2(158, 500))
	_hulls = UIKit.vbox(ls, 5)
	_hulls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# --- the ship
	var mid := UIKit.vbox(body, 4)
	mid.custom_minimum_size = Vector2(PIC.x, 0)
	var box := SubViewportContainer.new()
	box.custom_minimum_size = Vector2(PIC)
	mid.add_child(box)
	_view = SubViewport.new()
	_view.size = PIC
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	box.add_child(_view)
	_stage()
	_name = UIKit.label(mid, "", 20, NAVY)
	_about = _wrap(UIKit.label(mid, "", 12, INK), PIC.x)
	_figures = GridContainer.new()
	_figures.columns = 4
	_figures.add_theme_constant_override("h_separation", 18)
	_figures.add_theme_constant_override("v_separation", 0)
	mid.add_child(_figures)
	# --- what she is made of
	var rs := _scroll(body, Vector2(540, 500))
	rs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var right := UIKit.vbox(rs, 6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_parts = UIKit.vbox(right, 5)
	right.add_child(HSeparator.new())
	_bill = GridContainer.new()
	_bill.columns = 4
	_bill.add_theme_constant_override("h_separation", 22)
	_bill.add_theme_constant_override("v_separation", 0)
	right.add_child(_bill)
	_hold = CheckBox.new()
	_hold.text = "Use what I have in my hold"
	_hold.button_pressed = true
	for c in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]: _hold.add_theme_color_override(c, INK)
	_hold.add_theme_font_size_override("font_size", 14)
	_hold.toggled.connect(func(on: bool):
		use_hold = on
		refresh())
	right.add_child(_hold)
	# --- the order
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	v.add_child(foot)
	_total = UIKit.label(foot, "", 17, NAVY)
	_total.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.label(foot, "Her name", 15, INK)
	_given = LineEdit.new()
	_given.custom_minimum_size = Vector2(210, 36)
	_given.max_length = 24
	_given.placeholder_text = "(may be left empty)"
	foot.add_child(_given)
	_order = UIKit.button(foot, "Lay her down", _place, 38.0)
	_said = UIKit.label(v, "", 14, GREEN)
	_slips = UIKit.vbox(v, 3)
	Economy.player_money_changed.connect(func(): if visible: refresh())
	Game.day_changed.connect(func(_d: int): if visible: refresh())


func _scroll(parent: Node, size: Vector2) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.custom_minimum_size = size
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(s)
	return s


static func _wrap(l: Label, w: float) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(w, 0)
	return l


## A little sea-coloured room with the sun over the shoulder.
func _stage() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.36, 0.62, 0.72)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.82, 0.9)
	env.environment.ambient_light_energy = 0.42
	_view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.7, 0)
	sun.light_energy = 0.72
	sun.shadow_enabled = true
	_view.add_child(sun)
	_turn = Node3D.new()
	_view.add_child(_turn)
	_cam = Camera3D.new()
	_cam.fov = 28.0
	_view.add_child(_cam)


func open(where := "lisbon") -> void:
	port = where
	var h := Shipwright.hulls(port)
	if not type in h:
		type = h[mini(1, h.size() - 1)]
		build = {}
	_said.text = ""
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	visible = true
	refresh()


func close() -> void:
	visible = false
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _model: _model.queue_free()                  # (a hull and her textures are a good deal to keep for nothing)
	_model = null
	_dressed = ""


func _unhandled_input(e: InputEvent) -> void:
	if visible and e.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if visible: _turn.rotation.y += delta * 0.28


func choose(t: String) -> void:
	type = t
	build = Shipwright.clean(type, build)
	refresh()


func pick(part: String, id: String) -> void:
	build[part] = id
	refresh()


func _show_ship() -> void:
	if _dressed != type:
		if _model:
			_turn.remove_child(_model)
			_model.queue_free()
		_model = (load(Ship.model_path(type)) as PackedScene).instantiate() as Node3D
		_turn.add_child(_model)
		ToonMaterials.apply(_model)
		var r := ShipRopes.new()
		_model.add_child(r)
		r.setup(_model, true)
		_dressed = type
		_turn.rotation.y = -0.9
		var L := float(World.ships[type].length)
		var top := 0.0
		for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
			if mi.is_visible_in_tree() and not mi is ShipRopes: top = maxf(top, (mi.global_transform * mi.get_aabb()).end.y)
		var d := maxf(L * 0.62 / tan(deg_to_rad(14.0)) * PIC.y / PIC.x, (top + L * 0.12) * 0.56 / tan(deg_to_rad(14.0))) * 1.02
		_cam.position = Vector3(0, top * 0.42 + d * 0.22, d)
		_cam.look_at(Vector3(0, top * 0.42, 0))
	Shipwright.dress(_model, type, build)


func refresh() -> void:
	_purse.text = "%d ducats" % Game.gold
	_show_ship()
	for box: Node in [_hulls, _figures, _parts, _bill, _slips]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	for id: String in Shipwright.hulls(port):
		var b := _toggle(_hulls, "%s\n%d t" % [World.ships[id].name, int(World.ships[id].tons)], id == type, func(): choose(id))
		b.icon = preload("res://scripts/port_screen.gd").ship_picture(id, true)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.custom_minimum_size = Vector2(140, 112)
	_show_figures()
	for p: String in Shipwright.parts(): _show_part(p)
	_show_bill()
	_show_slips()


func _toggle(parent: Node, text: String, on: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.button_pressed = on
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 13)
	if on:
		var sb := StyleBoxFlat.new()
		sb.bg_color = NAVY
		sb.border_color = Color(0.86, 0.66, 0.22)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(3)
		sb.set_content_margin_all(5)
		for k in ["pressed", "hover_pressed"]: b.add_theme_stylebox_override(k, sb)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _show_figures() -> void:
	var was: Dictionary = World.ships[type]
	var now := Shipwright.stats(type, build)
	_name.text = was.name
	var txt := Shipwright.build_text(type, build)
	_about.text = "%s ship  ·  crew %d–%d  ·  hold %d  ·  guns up to %d, %.1f t in all\n%s" % [World.ship_class_name(type), int(was.crew_min), int(was.crew_max), int(was.cargo), int(was.cannons), Guns.burden(type),
		("Built of " + txt + ".") if txt != "" else "Built as she commonly is."]
	for t in ["", "ordinary", "this one", ""]: UIKit.label(_figures, t, 12, GOLD)
	for r: Array in [["Hull durability", "hull_hp", "%.0f", 1.0, 1], ["Top speed, knots", "speed", "%.1f", 0.5, 1], ["Turning", "turn", "%.2f", 1.0, 1], ["Gathering way", "accel", "%.2f", 1.0, 1],
			["Sail handling", "sail_rate", "%.2f", 1.0, 1], ["Damage to rigging", "tear", "%.0f%%", 100.0, -1], ["Damage aground", "ground", "%.0f%%", 100.0, -1]]:
		var a := float(was.get(r[1], 1.0))
		var b := float(now.get(r[1], 1.0))
		UIKit.label(_figures, r[0], 14, INK)
		UIKit.label(_figures, r[2] % (a * r[3]), 14, INK)
		var better: float = signf(b - a) * r[4]
		var col: Color = INK if absf(b - a) < 0.0005 else (GREEN if better > 0.0 else RED)
		UIKit.label(_figures, r[2] % (b * r[3]), 14, col)
		UIKit.label(_figures, "" if absf(b - a) < 0.0005 else Shipwright.percent(b / a - 1.0), 14, col)


func _show_part(p: String) -> void:
	var info: Dictionary = Shipwright.data().parts[p]
	var head := HBoxContainer.new()
	_parts.add_child(head)
	UIKit.label(head, info.name, 17, NAVY).custom_minimum_size = Vector2(96, 0)
	if not Shipwright.can(type, p):
		UIKit.label(_parts, "She sails under mats: there is no choosing the cloth." if Shipwright.data().layouts.has(type) else "There is no choice of this in such a craft.", 12, INK)
		return
	var row := HFlowContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(row)
	var now := String(build.get(p, Shipwright.ordinary(p)))
	for id: String in info.options:
		_toggle(row, info.options[id].name, id == now, func(): pick(p, id)).tooltip_text = "%s\n%s" % [info.options[id].blurb, _worth(info.options[id])]
	var o := Shipwright.option(p, now)
	_wrap(UIKit.label(_parts, o.blurb, 12, INK), 500)
	if o.effects.is_empty():
		UIKit.label(_parts, _worth(o), 13, GOLD)
		return
	for good: bool in [true, false]:                      # (what it is good for, and what it costs her)
		var e := {}
		for s: String in o.effects:
			if (float(o.effects[s]) * float(Shipwright.data().stats[s][1]) > 0.0) == good: e[s] = o.effects[s]
		if not e.is_empty(): _wrap(UIKit.label(_parts, Shipwright._sentence(Shipwright.effects_text(e)), 13, GREEN if good else RED), 500)


static func _worth(o: Dictionary) -> String:
	return Shipwright._sentence(Shipwright.effects_text(o.effects))


func _show_bill() -> void:
	var need := Shipwright.bill(type, build)
	var have := Shipwright.from_hold(type, build)
	for t in ["What goes into her", "needed", "in your hold", "from the yard"]: UIKit.label(_bill, t, 13, GOLD)
	for g: String in need:
		var mine := int(have.get(g, 0))
		var rest := int(need[g]) - (mine if use_hold else 0)
		UIKit.label(_bill, "%s %s" % [Economy.goods[g].get("icon", ""), Economy.good_name(g)], 14, INK)
		UIKit.label(_bill, str(int(need[g])), 14, INK)
		UIKit.label(_bill, str(mine) if mine > 0 else "—", 14, GREEN if mine > 0 else INK)
		UIKit.label(_bill, "%d for %d ducats" % [rest, rest * Shipwright.yard_price(g)] if rest > 0 else "—", 14, INK)
	var q := Shipwright.quote(type, build, use_hold)
	_total.text = "%d ducats   (work %d, materials %d)   ·   %d days on the slip" % [int(q.total), int(q.work), int(q.goods), Shipwright.days(type, build)]
	var why := Shipwright.why_not(port, type, build, use_hold)
	_order.disabled = why != ""
	_order.tooltip_text = why
	_total.add_theme_color_override("font_color", RED if why == "Not enough ducats." else NAVY)


func _show_slips() -> void:
	var list := Shipwright.orders(port)
	if list.is_empty():
		UIKit.label(_slips, "Both slips are empty.", 14, GOLD)
	for o: Dictionary in list:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_slips.add_child(row)
		var txt := Shipwright.build_text(o.type, o.build)
		var l := UIKit.label(row, "%s%s%s   —   %s" % [("“%s”, a " % o.name) if o.name != "" else "", String(World.ships[o.type].name).to_lower() if o.name != "" else World.ships[o.type].name, " of " + txt if txt != "" else "",
			"afloat and ready for you" if Shipwright.is_ready(o) else "ready in %d day%s" % [int(o.ready) - Game.day, "" if int(o.ready) - Game.day == 1 else "s"]], 15, GREEN if Shipwright.is_ready(o) else INK)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if Shipwright.is_ready(o): UIKit.button(row, "Take her over", _fetch.bind(o), 32.0).add_theme_font_size_override("font_size", 15)


func _place() -> void:
	var nm: String = World.ships[type].name
	if Shipwright.order(port, type, build, _given.text, use_hold):
		_said.text = "Her keel is laid. Come back for the %s in %d days." % [nm.to_lower(), int(Game.yard[-1].ready) - Game.day]
		_given.text = ""
	refresh()


func _fetch(o: Dictionary) -> void:
	var s := Shipwright.deliver(o)
	if s.is_empty():
		if Fleet.ships.size() >= Renown.fleet_limit(): _said.text = "You have %d ships besides your flagship: with your name as it stands, no more captains will follow you. She will wait for you here." % Fleet.ships.size()
		return
	_said.text = "She is yours, and lies in the roads with %d hands aboard: she sails with your fleet. To shift your flag to her, or move crew and cargo, go aboard and open your fleet (G)." % CrewTypes.count(s.mix)
	delivered.emit(s)
	refresh()
