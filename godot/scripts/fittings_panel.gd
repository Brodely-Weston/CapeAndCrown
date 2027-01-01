extends CanvasLayer
## Stage 1.73: a ship's components (I at sea, or "Ship components" in port). Pick a ship of the fleet: her weight and
## class, and her slots of each kind (armor, sails, cannons, figurehead, special equipment) as a row of tiles. Below, the stores: the components owned
## and not fitted. Click a slot to choose it; the stores then show what can go into it, with a button to fit it (and one
## to take out what is there). Looking is possible anywhere, changing only in port. Rules: scripts/ship_fittings.gd.

const INK := UIKit.INK
const NAVY := UIKit.NAVY
const GOLD := UIKit.GOLD
const RED := Color(0.62, 0.16, 0.1)
const TILE := Vector2(128, 56)

var ship: Node3D
var _pick: OptionButton
var _about: Label
var _rows: VBoxContainer
var _sum: Label
var _guns: Label                # Stage 1.93: what she fires, in a line
var _note: Label
var _stores: VBoxContainer
var _kind := ""                 # the chosen slot
var _slot := -1


func _ready() -> void:
	add_to_group("modal_ui")
	layer = 8
	visible = false
	UIKit.dim(self, 0.45)
	var p := UIKit.panel(960.0)
	add_child(p)
	var v := UIKit.vbox(p, 8)
	var head := HBoxContainer.new()
	v.add_child(head)
	UIKit.label(head, "Ship components", 26, NAVY).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.button(head, "Close  (I)", close, 36.0)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	v.add_child(line)
	_pick = OptionButton.new()
	_pick.custom_minimum_size = Vector2(280, 34)
	_pick.item_selected.connect(func(_i): _choose("", -1))
	line.add_child(_pick)
	_about = UIKit.label(line, "", 15, INK)
	v.add_child(HSeparator.new())
	_rows = UIKit.vbox(v, 6)
	_guns = UIKit.label(v, "", 15, NAVY)
	_guns.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sum = UIKit.label(v, "", 14, NAVY)
	_sum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(HSeparator.new())
	_note = UIKit.label(v, "", 14, RED)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 160)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_stores = UIKit.vbox(sc, 4)
	_stores.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Fleet.changed.connect(func(): if visible: refresh())


static func room_of(i: int) -> int:
	return Guns.room(ShipFittings.type_of(i))


func toggle() -> void:
	if visible: close()
	else: open()


func open() -> void:
	visible = true
	_kind = ""
	_slot = -1
	refresh(true)


func close() -> void:
	visible = false


func _choose(kind: String, slot: int) -> void:
	_kind = kind
	_slot = slot
	refresh()


func refresh(reset := false) -> void:
	var roster := Fleet.roster()
	var at := 0 if reset else clampi(_pick.selected, 0, roster.size() - 1)
	_pick.clear()
	for r in roster:
		_pick.add_item(("★ " if r.flagship else "") + String(r.name))
	_pick.select(at)
	var i := at - 1                                  # (-1 the flagship: see Fleet)
	var type := ShipFittings.type_of(i)
	var f := ShipFittings.of(i)
	if _slot >= (f.get(_kind, []) as Array).size():
		_kind = ""
		_slot = -1
	var room := Guns.room(type)
	_about.text = "%s ship   ·   %d tons   ·   %s" % [World.ship_class_name(type), int(World.ships[type].tons), "%d of %d guns, in %d of %d cannon slots" % [Guns.count(f), room, (f.cannon as Array).size() - (f.cannon as Array).count(""), (f.cannon as Array).size()] if room > 0 else "not built to carry guns"]
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	for k in ShipFittings.kinds():
		_kind_row(k, f[k])
	var now := ShipFittings.real(f)
	for k: String in now.keys(): if absf(float(now[k])) < 0.0005: now.erase(k)
	var all := ShipFittings.total(i)
	for k: String in now: all[k] = float(all.get(k, 0.0)) - float(now[k])
	for k: String in all.keys(): if absf(float(all[k])) < 0.0005: all.erase(k)
	var sum := ShipFittings.effects_text(all)
	var dist := Combat.reach(Guns.sets(f), "")
	var bat := Guns.batteries(type, f)
	var told := func(side: String) -> String:                    # (those of one kind together, whatever slots they are in)
		var by := {}
		for p: Dictionary in bat.get(side, []): by[p.kind] = int(by.get(p.kind, 0)) + int(p.n)
		return ", ".join(by.keys().map(func(k: String) -> String: return "%d %s" % [by[k], Guns.gun(k).name]))
	_guns.text = ("Broadside: %s   ·   longest range %d m" % [told.call("bow") + " in the bow" if Guns.is_galley(type) else told.call("port") + " on each side", int(dist)]) if dist > 0.0 else ("No guns fitted: she can't fire a shot. Gunfounders sell them in port." if room > 0 else "")
	if Guns.bow_guns(type) > 0 and dist > 0.0:
		_guns.text = "Ahead: %s   ·   on each side: %s   ·   longest range %d m" % [told.call("bow"), told.call("port"), int(dist)]
	_sum.text = "\n".join((["Armour and sails: %s" % ShipFittings.effects_text(now)] if not now.is_empty() else []) + (["The rest: %s   (placeholders: no effect in play yet)" % sum] if sum != "" else [])) if sum != "" or not now.is_empty() else "Nothing fitted that changes her."
	_note.text = ShipFittings.why_not(i)
	_fill_stores(i, f)


func _kind_row(kind: String, fitted: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_rows.add_child(row)
	var info := ShipFittings.kind_info(kind)
	var used := fitted.size() - fitted.count("")
	var told := "%d of %d used" % [used, fitted.size()] if not fitted.is_empty() else "no slot"
	var over := false
	if kind == "cannon" and not fitted.is_empty():                # (two limits: the slots, and the guns in them all together)
		var room := Guns.room(ShipFittings.type_of(_pick.selected - 1))
		var have := Guns.count({"cannon": fitted})
		over = have >= room
		told = "%d of %d slots\n%d of %d guns\n%.1f of %.1f t" % [used, fitted.size(), have, room, Guns.weight({"cannon": fitted}), Guns.burden(ShipFittings.type_of(_pick.selected - 1))]
	var l := UIKit.label(row, "%s\n%s" % [info.name, told], 14, NAVY if not fitted.is_empty() else GOLD)
	l.custom_minimum_size = Vector2(132, TILE.y)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.tooltip_text = info.blurb
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	var tiles: Container = row
	if fitted.size() > 6:                                          # (Stage 2.24: a ship of the line has cannon slots for two rows)
		tiles = GridContainer.new()
		(tiles as GridContainer).columns = 6
		tiles.add_theme_constant_override("h_separation", 8)
		tiles.add_theme_constant_override("v_separation", 4)
		row.add_child(tiles)
	for n in fitted.size():
		var b := Button.new()
		b.custom_minimum_size = TILE if fitted.size() <= 6 else Vector2(TILE.x, 46)
		b.clip_text = true
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.toggle_mode = true
		b.button_pressed = kind == _kind and n == _slot
		b.add_theme_font_size_override("font_size", 13 if fitted[n] == "" or String(ShipFittings.component(fitted[n]).name).length() < 22 else 11)
		b.text = String(ShipFittings.component(fitted[n]).name) if fitted[n] != "" else "empty"
		var pic := Guns.component_icon(fitted[n])
		if pic:
			b.icon = pic
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", 46)
		b.tooltip_text = _describe(fitted[n]) + _arc_of(kind, n) if fitted[n] != "" else "An empty slot: %s" % String(info.name).to_lower()
		_dress(b, fitted[n] != "", b.button_pressed)
		b.pressed.connect(_choose.bind(kind, n))
		tiles.add_child(b)


## Stage 2.23: how far these guns can be trained from where they stand.
func _arc_of(kind: String, slot: int) -> String:
	if kind != "cannon": return ""
	var out: Array = []
	var bat := Guns.batteries(ShipFittings.type_of(_pick.selected - 1), ShipFittings.of(_pick.selected - 1))
	for side: String in ["bow", "port"]:
		for p: Dictionary in bat.get(side, []):
			if int(p.slot) == slot: out.append("%s: %s" % ["Ahead" if side == "bow" else "On each side", Guns.arc_text(p, side)])
	return "" if out.is_empty() else "\nArc of fire, with their own shot.  " + ".  ".join(out) + "."


static func _describe(id: String) -> String:
	var c := ShipFittings.component(id)
	if c.has("gun"):
		var does := Guns.make_effects(c.gun)
		return "%s%s.  %s.  %s" % [Guns.make_text(c.gun), " (%s)" % does if does != "" else "", Guns.figures(c.gun), c.blurb]
	var e := ShipFittings.effects_text(c.get("effects", {}))
	return (e + ".  " if e != "" else "") + String(c.get("blurb", ""))


## A slot's look: a hollow when empty, brass when filled, a heavy gold frame on the chosen one.
static func _dress(b: Button, full: bool, chosen: bool) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.86, 0.74, 0.48) if full else Color(0.88, 0.83, 0.71)
		if state.begins_with("hover"): sb.bg_color = sb.bg_color.lightened(0.25)
		if state == "focus": sb.draw_center = false
		sb.border_color = Color(0.78, 0.5, 0.05) if chosen else UIKit.EDGE
		sb.set_border_width_all(4 if chosen else 1)
		sb.set_corner_radius_all(6)
		sb.set_content_margin_all(6)
		b.add_theme_stylebox_override(state, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, INK if full else Color(INK, 0.5))


## The components in store: all of them, or what fits the chosen slot.
func _fill_stores(i: int, f: Dictionary) -> void:
	for c in _stores.get_children():
		_stores.remove_child(c)
		c.queue_free()
	var can := ShipFittings.why_not(i) == ""
	var head := HBoxContainer.new()
	_stores.add_child(head)
	var chosen := _slot >= 0
	UIKit.label(head, "In store" + (" — for %s slot %d" % [String(ShipFittings.kind_info(_kind).name).to_lower(), _slot + 1] if chosen else ""), 16, GOLD).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if chosen and f[_kind][_slot] != "":
		var out := UIKit.button(head, "Take out the %s" % String(ShipFittings.component(f[_kind][_slot]).name).to_lower(), func(): ShipFittings.unfit(i, _kind, _slot), 30.0)
		out.add_theme_font_size_override("font_size", 14)
		out.disabled = not can
	var any := false
	for id in Game.components:
		var c := ShipFittings.component(id)
		if c.is_empty() or (chosen and c.kind != _kind): continue
		any = true
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_stores.add_child(row)
		var pic := Guns.component_icon(id)
		if pic:
			var t := TextureRect.new()
			t.texture = pic
			t.custom_minimum_size = Vector2(54, 40)
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(t)
		var l := UIKit.label(row, "%s   (%s)   ·   %s" % [c.name, "%d set%s" % [int(Game.components[id]), "" if int(Game.components[id]) == 1 else "s"] if c.has("gun") else str(int(Game.components[id])), _describe(id)], 14, INK)
		l.tooltip_text = _describe(id)
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if chosen:
			var b := UIKit.button(row, "Fit", func(): ShipFittings.fit(i, _kind, _slot, id), 30.0)
			b.add_theme_font_size_override("font_size", 14)
			b.custom_minimum_size.x = 80.0
			b.disabled = not can
			if _kind == "cannon":
				var no := ShipFittings.cant_mount(i, _slot, id)
				if no != "":
					b.disabled = true
					b.text = "%d too many" % ShipFittings.guns_over(i, _slot, id) if "too many" in no else ("Too heavy" if "heavy" in no else "Too late")
					b.tooltip_text = no
	if not any:
		UIKit.label(_stores, "Nothing in store%s." % (" that fits this slot" if chosen else ""), 14, INK)
	elif not chosen:
		UIKit.label(_stores, "Choose a slot above to fit one of these.", 14, INK)
