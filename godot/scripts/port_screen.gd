extends CanvasLayer
## Placeholder port screen. Trading, shipyard and tavern arrive in the next stage.
## Includes a temporary "handling test" to try each hull type (stand-in model for now).

signal set_sail
signal ship_selected(type_id: String)
signal go_ashore

var _title: Label
var _nation: Label
var _ship_info: Label
var _blurb: Label
var _ships_row: HFlowContainer
var _ashore: Button


func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.08, 0.14, 0.4)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.96, 0.92, 0.82)
	sb.border_color = Color(0.54, 0.41, 0.23)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 36; sb.content_margin_right = 36; sb.content_margin_top = 26; sb.content_margin_bottom = 26
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(620, 0)
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	_title = _label(v, 40, Color(0.09, 0.2, 0.32))
	_nation = _label(v, 14, Color(0.6, 0.45, 0.15))
	_blurb = _label(v, 17, Color(0.17, 0.12, 0.07))
	_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ashore = Button.new()
	_ashore.custom_minimum_size = Vector2(0, 48)
	_ashore.add_theme_font_size_override("font_size", 20)
	_ashore.pressed.connect(func(): close(); go_ashore.emit())
	v.add_child(_ashore)
	v.add_child(HSeparator.new())
	_label(v, 14, Color(0.17, 0.12, 0.07)).text = "Handling test — try any hull type:"
	_ships_row = HFlowContainer.new()
	_ships_row.add_theme_constant_override("h_separation", 6)
	_ships_row.add_theme_constant_override("v_separation", 6)
	v.add_child(_ships_row)
	for id in World.ships:
		var b := Button.new()
		var st: Dictionary = World.ships[id]
		b.text = "%s  ·  %s%s" % [st.name, World.ship_class_name(id), "  (oars)" if float(st.oar_speed) > 0 else ""]
		b.tooltip_text = World.ship_summary(id)
		b.toggle_mode = true
		b.set_meta("id", id)
		b.pressed.connect(func(): _select(id))
		_ships_row.add_child(b)
	_ship_info = _label(v, 14, Color(0.17, 0.12, 0.07))
	var btn := Button.new()
	btn.text = "⚓  Set Sail"
	btn.custom_minimum_size = Vector2(0, 48)
	btn.add_theme_font_size_override("font_size", 20)
	btn.pressed.connect(func(): close(); set_sail.emit())
	v.add_child(btn)
	visible = false


func _label(parent: Node, size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l


func _select(id: String) -> void:
	for b in _ships_row.get_children():
		b.button_pressed = b.get_meta("id") == id
	_ship_info.text = World.ship_summary(id)
	ship_selected.emit(id)


func open(port: Dictionary, current_type: String) -> void:
	_title.text = port.name
	var kind: String = port.get("kind", "port")
	_nation.text = "%s  ·  %s" % [String(port.nation).to_upper(), {"capital": "capital city", "port": "port town", "village": "fishing village"}.get(kind, kind).to_upper()]
	_blurb.text = port.blurb
	var walkable: bool = Game.has_town(port.id)
	_ashore.disabled = not walkable
	_ashore.text = "Go Ashore" if walkable else "Go Ashore  (this town isn't built yet)"
	for b in _ships_row.get_children():
		b.button_pressed = b.get_meta("id") == current_type
	_ship_info.text = World.ship_summary(current_type) if World.ships.has(current_type) else ""
	visible = true


func close() -> void:
	visible = false
