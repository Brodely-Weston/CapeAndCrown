class_name ShipCounter
extends VBoxContainer
## The hulls a yard has to show (Stage 1.92; till 2.44 a part of scripts/port_screen.gd): a picture of each to choose from, and the chosen one by herself beside them. On the port screen's tab,
## and in the shipyard of a town one can walk in (scripts/yard_panel.gd).

signal selected(id: String)
signal joined(id: String)            # Stage 2.59: ... or taken besides the one he has

const INK := Color(0.17, 0.12, 0.07)
const NAVY := Color(0.09, 0.2, 0.32)
const GOLD := Color(0.6, 0.45, 0.15)
const GREEN := Color(0.15, 0.42, 0.18)
const RED := Color(0.62, 0.16, 0.1)

var _ship_buttons: Array = []    # by class and size
var _ship_rows: VBoxContainer     # (Stage 1.35) rebuilt for each port's shipyard
var _yard_head: Label
var _ship_info: Label
var _ship_pic: TextureRect        # (Stage 1.92) the hull being looked at: her picture, name, figures, and the button to take her
var _ship_name: Label
var _ship_take: Button
var _ship_join: Button
var _said: Label
var _port := {}
var _looking_at := ""


func _init() -> void:
	add_theme_constant_override("separation", 6)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_yard_head = _label(self, 14, INK)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 14)
	halves.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(halves)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	halves.add_child(sc)
	_ship_rows = VBoxContainer.new()
	_ship_rows.add_theme_constant_override("separation", 6)
	_ship_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_ship_rows)
	var one := VBoxContainer.new()
	one.custom_minimum_size = Vector2(352, 0)
	one.add_theme_constant_override("separation", 5)
	halves.add_child(one)
	_ship_pic = TextureRect.new()
	_ship_pic.custom_minimum_size = Vector2(352, 220)
	_ship_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ship_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_ship_pic.clip_contents = true
	one.add_child(_ship_pic)
	_ship_name = _label(one, 19, NAVY)
	_ship_info = _label(one, 13, INK)
	_ship_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ship_info.custom_minimum_size = Vector2(352, 0)
	var room := Control.new()
	room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	one.add_child(room)
	_ship_take = Button.new()
	_ship_take.custom_minimum_size = Vector2(0, 40)
	_ship_take.add_theme_font_size_override("font_size", 16)
	_ship_take.pressed.connect(func(): if _looking_at != "": select(_looking_at))
	one.add_child(_ship_take)
	_ship_join = Button.new()
	_ship_join.custom_minimum_size = Vector2(0, 40)
	_ship_join.add_theme_font_size_override("font_size", 16)
	_ship_join.pressed.connect(join)
	one.add_child(_ship_join)
	_said = _label(one, 13, GREEN)
	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_said.custom_minimum_size = Vector2(352, 0)


func _label(parent: Node, size_: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l


func _button(parent: Node, text: String, cb: Callable, disabled := false, tip := "") -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = disabled
	b.tooltip_text = tip
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


## The Ships tab (Stage 1.35): only the hulls this port's own shipyard builds (data/ports.json "ships", set by
## tools/data/shipyards.py), plus any test-only extras (the tubeboat while World.ships says it isn't hidden).
## Free for now -- a handling test until the shipyard proper comes. Grouped by class, smallest first.
func build(port: Dictionary) -> void:
	for c in _ship_rows.get_children():
		c.queue_free()
	_ship_buttons.clear()
	_port = port
	_said.text = ""
	var here: Array = port.get("ships", [])
	_yard_head.text = "The shipyard of %s builds the new hulls below. Look them over; any of them may be taken in place of your own ship, or besides it (free for now, while testing)." % port.name
	var s := _ship_rows
	var chosen := StyleBoxFlat.new()
	chosen.bg_color = NAVY
	chosen.border_color = Color(0.86, 0.66, 0.22)
	chosen.set_border_width_all(3)
	chosen.set_corner_radius_all(3)
	chosen.set_content_margin_all(4)
	_used(chosen)
	# one row per class (data/ship_classes.json order), each from the smallest hull to the largest
	for cls in World.ship_classes:
		var ids: Array = []
		for id in World.ships:
			var st: Dictionary = World.ships[id]
			if String(st.get("class", "adventure")) != cls:
				continue
			var test_extra: bool = id == "tubeboat" and not st.get("hidden", false)   # offered everywhere while unhidden
			if st.has("later"): test_extra = port.id == "lisbon"          # (Stage 2.20: ships of later than 1502, at Lisbon only while they are tried)
			if not (id in here) and not test_extra:
				continue                 # not built in this port's yard
			ids.append(id)
		if ids.is_empty(): continue
		ids.sort_custom(func(ia: String, ib: String) -> bool:
			var wa: Dictionary = World.ships[ia]
			var wb: Dictionary = World.ships[ib]
			if float(wa.tons) != float(wb.tons): return float(wa.tons) < float(wb.tons)
			if float(wa.length) != float(wb.length): return float(wa.length) < float(wb.length)
			return String(wa.name) < String(wb.name))
		var cls_head := _label(s, 15, NAVY)
		cls_head.text = String(World.ship_classes[cls].name)
		var cls_sub := _label(s, 12, GOLD)
		cls_sub.text = String(World.ship_classes[cls].get("blurb", ""))
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 6)
		row.add_theme_constant_override("v_separation", 6)
		s.add_child(row)
		for id in ids:
			var st: Dictionary = World.ships[id]
			var sbtn := Button.new()
			sbtn.toggle_mode = true
			sbtn.set_meta("id", id)
			sbtn.custom_minimum_size = PortScreen.CARD
			sbtn.add_theme_font_size_override("font_size", 13)
			sbtn.text = "%s\n%d t%s%s" % [st.name, int(st.tons), "  ·  oars" if float(st.oar_speed) > 0 else "", "  ·  %d" % int(st.later) if st.has("later") else ""]
			sbtn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			sbtn.icon = PortScreen.ship_picture(id, true)
			sbtn.expand_icon = true
			sbtn.add_theme_stylebox_override("pressed", chosen)
			sbtn.add_theme_stylebox_override("hover_pressed", chosen)
			sbtn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sbtn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			sbtn.alignment = HORIZONTAL_ALIGNMENT_CENTER
			sbtn.pressed.connect(func(): look_at_ship(id))
			row.add_child(sbtn)
			_ship_buttons.append(sbtn)


## Stage 2.76: before the new hulls, what somebody has had before (UsedShips).
func _used(chosen: StyleBoxFlat) -> void:
	UsedShips.at = _port
	var lots := UsedShips.lots(_port)
	if lots.is_empty(): return
	var head := _label(_ship_rows, 15, NAVY)
	head.text = "Second-hand"
	var sub := _label(_ship_rows, 12, GOLD)
	sub.text = "As they have come in, with what is still in them. Others come and go every fortnight."
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	_ship_rows.add_child(row)
	for i in lots.size():
		var l: Dictionary = lots[i]
		if l.is_empty(): continue
		var id := "used:%d" % i
		var b := Button.new()
		b.toggle_mode = true
		b.set_meta("id", id)
		b.custom_minimum_size = PortScreen.CARD
		b.add_theme_font_size_override("font_size", 13)
		b.text = "%s\nhull %d%%  ·  %d d." % [World.ships[l.type].name, roundi(float(l.hull) * 100.0), UsedShips.price(l)]
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.icon = PortScreen.ship_picture(l.type, true)
		b.expand_icon = true
		b.add_theme_stylebox_override("pressed", chosen)
		b.add_theme_stylebox_override("hover_pressed", chosen)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.pressed.connect(func(): look_at_ship(id))
		row.add_child(b)
		_ship_buttons.append(b)


func _look_at_used(id: String) -> void:
	var l := UsedShips.lot(_port, int(id.get_slice(":", 1)))
	var st: Dictionary = World.ships[l.type]
	var fits := float(st.cargo) + 0.001 >= _kept()
	var asked := UsedShips.price(l)
	var off := UsedShips.allowed(l)
	_ship_pic.texture = PortScreen.ship_picture(l.type)
	_ship_name.text = "%s, second-hand  —  %d ducats" % [st.name, asked]
	_ship_info.text = "%s  ·  %d m long, %d tons, hold %d\n%s" % [World.ship_class_name(l.type), int(st.length), int(st.tons), int(st.cargo), UsedShips.words(l)]
	var own := String(World.ships[Game.ship_type].name).to_lower()
	_ship_take.text = "Your cargo won't fit in her hold" if not fits else ("Buy her and give your %s in part exchange: %d ducats" % [own, asked - off])
	_ship_take.disabled = not fits or Game.gold < asked - off
	_ship_take.tooltip_text = "The yard allows you %d ducats for your %s. What is fitted to her stays yours." % [off, own]
	var no := ShipTrade.why_not_join(l.type)
	if no == "" and Game.gold < asked: no = "Not enough ducats."
	_ship_join.text = "Buy her for your fleet: %d ducats   (%d of %d ships)" % [asked, Fleet.ships.size(), Renown.fleet_limit()]
	_ship_join.disabled = no != ""
	_ship_join.tooltip_text = no if no != "" else "She sails with you besides your %s, with hands enough to work her." % own


func refresh() -> void:
	if _looking_at.begins_with("used:") and UsedShips.lot(_port, int(_looking_at.get_slice(":", 1))).is_empty(): _looking_at = Game.ship_type
	var used := _kept()
	for b in _ship_buttons:
		var id: String = b.get_meta("id")
		var type: String = id if World.ships.has(id) else UsedShips.lot(_port, int(id.get_slice(":", 1))).get("type", "")
		if type == "":
			b.visible = false
			continue
		var fits := float(World.ships[type].cargo) + 0.001 >= used
		b.modulate = Color(1, 1, 1, 1.0 if fits else 0.55)
		b.tooltip_text = "" if fits else "Your cargo (%d units) won't fit in her hold." % int(ceil(used))
	look_at_ship(_looking_at if World.ships.has(_looking_at) or _looking_at.begins_with("used:") else Game.ship_type)


## What has to go into another hull: all that is aboard; but the stores lent with a ship that is only being tried (Stage 2.20) stay with her (main.gd: _hand_back).
func _kept() -> float:
	var used := Economy.hold_used()
	if World.ships[Game.ship_type].has("later"):
		for g: String in ["food", "water"]: used -= maxf(0.0, Economy.carried(g) - 2.0)
	return used


## Show this hull, without taking her yet.
func look_at_ship(id: String) -> void:
	if not World.ships.has(id) and not id.begins_with("used:"): return
	_looking_at = id
	for b in _ship_buttons: b.set_pressed_no_signal(b.get_meta("id") == id)
	_ship_take.tooltip_text = ""
	if id.begins_with("used:"): return _look_at_used(id)
	var st: Dictionary = World.ships[id]
	var yours := id == Game.ship_type
	var fits := float(st.cargo) + 0.001 >= _kept()
	_ship_pic.texture = PortScreen.ship_picture(id)
	_ship_name.text = "%s%s" % [st.name, "  —  your ship" if yours else ""]
	var told := World.ship_summary(id)
	_ship_info.text = "%s\n%d m long, %.1f in the beam, %d tons\n%s" % ["Class: " + World.ship_class_name(id) + ("  ·  " + String(st.origin) if st.has("origin") else ""), int(st.length), float(st.beam), int(st.tons), told.substr(told.find("\n") + 1)]
	if st.has("later"): _ship_info.text += "\nA ship of a later day (%d), to be had at Lisbon only while she is tried: free, with her guns, shot, crew and stores." % int(st.later)
	_ship_take.text = "This is the ship you have" if yours else ("Trade in your %s for her" % String(World.ships[Game.ship_type].name).to_lower() if fits else "Your cargo won't fit in her hold")
	_ship_take.disabled = yours or not fits
	var no := ShipTrade.why_not_join(id)
	_ship_join.text = "Add her to your fleet   (%d of %d ships)" % [Fleet.ships.size(), Renown.fleet_limit()]
	_ship_join.disabled = no != ""
	_ship_join.tooltip_text = no if no != "" else "She sails with you besides your %s." % String(World.ships[Game.ship_type].name).to_lower()


func join() -> void:
	var id := _looking_at
	var old := id.begins_with("used:")
	var type: String = UsedShips.lot(_port, int(id.get_slice(":", 1))).get("type", "") if old else id
	if type == "": return
	var no := UsedShips.join(_port, int(id.get_slice(":", 1))) if old else ShipTrade.join(id, _port)
	id = type
	_said.text = no if no != "" else "The %s is yours, and lies in the roads with %d hands aboard: she sails with your fleet (G at sea: move crew and cargo, or shift your flag to her)." % [String(World.ships[id].name).to_lower(), CrewTypes.count(Fleet.ships[-1].mix)]
	_said.add_theme_color_override("font_color", GREEN if no == "" else RED)
	if no == "": joined.emit(id)
	refresh()


func select(id: String) -> void:
	selected.emit(id)
	if id.begins_with("used:"): id = Game.ship_type
	_looking_at = id
	refresh()
	look_at_ship(id)
