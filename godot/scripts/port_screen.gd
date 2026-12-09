extends CanvasLayer
## Placeholder port screen. Trading, shipyard and tavern arrive in the next stage.
## Crew: who is aboard (by type, with their daily rations and what they do to the ship), and who can be signed on
## here today — novices on any quay, experienced and veteran sailors in a capital's tavern, slaves at the African
## markets (data/crew_types.json). There is no money yet: prices are shown but signing on is free.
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
var _crew_box: VBoxContainer
var _port: Dictionary = {}
var ship: Node3D               # the player's Ship (set by the sea scene)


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
	_crew_box = VBoxContainer.new()
	_crew_box.add_theme_constant_override("separation", 4)
	v.add_child(_crew_box)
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
	_refresh_crew()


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
	_port = port
	_refresh_crew()
	visible = true


## Rebuild the crew panel: aboard (with dismiss buttons) and on offer here today (with sign-on buttons).
func _refresh_crew() -> void:
	if _crew_box == null or ship == null or _port.is_empty():
		return
	for c in _crew_box.get_children():
		c.queue_free()
	var ink := Color(0.17, 0.12, 0.07)
	var e := CrewTypes.effect(ship.crew_mix, float(ship.stats.crew_max))
	var head := _label(_crew_box, 16, Color(0.09, 0.2, 0.32))
	head.text = "Crew  %d / %d   (need %d to sail)" % [ship.crew_count, int(ship.stats.crew_max), ship.crew_to_sail()]
	var eff := _label(_crew_box, 13, ink)
	eff.text = "Speed %+.1f%%   Reload %+.0f%%   Sail handling %+.0f%%   Turning %+.0f%%   ·   Rations a day: %.1f food, %.1f water" % [
		(float(e.speed) - 1.0) * 100.0, (float(e.reload) - 1.0) * 100.0, (float(e.sail) - 1.0) * 100.0, (float(e.turn) - 1.0) * 100.0, e.food, e.water]
	if not e.can_sail:
		eff.text = "Too few hands to sail!   " + eff.text
	for t in CrewTypes.order():
		var n := int(ship.crew_mix.get(t, 0))
		if n <= 0: continue
		var row := HBoxContainer.new()
		_crew_box.add_child(row)
		var l := _label(row, 13, ink)
		l.text = "  %d %s" % [n, String(CrewTypes.info(t).name).to_lower()]
		l.tooltip_text = CrewTypes.info(t).blurb
		l.custom_minimum_size = Vector2(260, 0)
		for k: int in [1, 5]:
			var b := Button.new()
			b.text = "Dismiss %d" % k
			b.disabled = n < k
			b.pressed.connect(func(): _dismiss(t, k))
			row.add_child(b)
	var offers := _offers()
	var sub := _label(_crew_box, 14, Color(0.6, 0.45, 0.15))
	sub.text = "Signing on here today (prices for later — free for now):" if not offers.is_empty() else "Nobody is looking for a berth here today."
	for o in offers:
		var row2 := HBoxContainer.new()
		_crew_box.add_child(row2)
		var l2 := _label(row2, 13, ink)
		var where: String = {"port": "on the quay", "tavern_large": "in the tavern", "market": "at the slave market"}.get(o.where, "")
		l2.text = "  %d %s %s  ·  %d ducats each" % [o.left, String(CrewTypes.info(o.type).name).to_lower(), where, o.price]
		l2.tooltip_text = CrewTypes.info(o.type).blurb
		l2.custom_minimum_size = Vector2(380, 0)
		var room: int = int(ship.stats.crew_max) - int(ship.crew_count)
		for k: int in [1, 5]:
			var b2 := Button.new()
			b2.text = "+%d" % k
			b2.disabled = int(o.left) < k or room < k
			b2.pressed.connect(func(): _sign_on(o.type, k))
			row2.add_child(b2)


## Today's offers here, less whoever the player has already taken today.
func _offers() -> Array:
	var day := int(Game.minutes / 1440.0)
	var taken: Dictionary = Game.crew_taken.get("%s:%d" % [_port.id, day], {})
	var out: Array = []
	for o in CrewTypes.market(_port, day):
		o["left"] = int(o.count) - int(taken.get(o.type, 0))
		if int(o.left) > 0: out.append(o)
	return out


func _sign_on(t: String, k: int) -> void:
	var key := "%s:%d" % [_port.id, int(Game.minutes / 1440.0)]
	var taken: Dictionary = Game.crew_taken.get(key, {})
	taken[t] = int(taken.get(t, 0)) + k
	Game.crew_taken[key] = taken
	var m: Dictionary = ship.crew_mix.duplicate()
	m[t] = int(m.get(t, 0)) + k
	ship.set_crew_mix(m)
	_refresh_crew()


func _dismiss(t: String, k: int) -> void:
	var m: Dictionary = ship.crew_mix.duplicate()
	m[t] = maxi(0, int(m.get(t, 0)) - k)
	if int(m[t]) == 0: m.erase(t)
	ship.set_crew_mix(m)
	_refresh_crew()


func close() -> void:
	visible = false
