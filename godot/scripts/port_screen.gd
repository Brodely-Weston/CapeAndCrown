extends CanvasLayer
## The port screen, shown while docked (Stage 1.21: tabs). Across the top: the port, your purse, your hold and
## your daily wages. Tabs:
##   Harbour     — the town, and going ashore where the town is built
##   Market      — buy and sell trade goods from the port's own stock (prices follow the stock; Economy autoload)
##   Provisions  — food and water for the voyage (eaten at sea; a unit of either keeps one hand for 100 days)
##   Crew        — who is aboard, their wages, and who can be signed on here today (data/crew_types.json)
##   Tavern      — business here, the request board, rumours (Stage 1.86, Quests autoload)
##   Ships       — a temporary handling test to try each hull type (shipyard trading comes later)

signal set_sail
signal ship_selected(type_id: String)
signal go_ashore
signal open_fleet
signal open_fittings
signal open_shipyard
signal open_officers
signal open_captains
signal open_clothes
signal open_journal
signal open_belongings

const INK := Color(0.17, 0.12, 0.07)
const NAVY := Color(0.09, 0.2, 0.32)
const GOLD := Color(0.6, 0.45, 0.15)
const GREEN := Color(0.15, 0.42, 0.18)
const RED := Color(0.62, 0.16, 0.1)
const PROVISION_DAYS := [10, 20, 40]     # the provisioning buttons (Stage 1.59: voyages last weeks now)

var ship: Node3D               # the player's Ship (set by the sea scene)
var _port: Dictionary = {}
var _title: Label
var _nation: Label
var _purse: Label
var _tabs: TabContainer
var _blurb: Label
var _ashore: Button
var _fleet_btn: Button
var _trophy_btn: Button                 # Stage 2.39: battle trophies, at a capital
var _order_btn: Button
var _market: GridContainer
var _prov: VBoxContainer
var _crew_box: VBoxContainer
var _ship_buttons: Array = []    # the Ships tab's buttons, by class and size
var _ship_rows: VBoxContainer     # (Stage 1.35) rebuilt for each port's shipyard
var _yard_head: Label
var _ship_info: Label
var _ship_pic: TextureRect        # (Stage 1.92) the hull being looked at: her picture, name, figures, and the button to take her
var _ship_name: Label
var _ship_take: Button
var _looking_at := ""
var _quests: QuestView
var _quest_note: Label
var _yard: VBoxContainer
var _founder: VBoxContainer      # Stage 1.93: guns and shot
var _errand: Label               # Stage 1.87: what the story asks of him now, under the tabs


func _ready() -> void:
	add_to_group("modal_ui")
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.08, 0.14, 0.4)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.96, 0.92, 0.82)
	sb.border_color = Color(0.54, 0.41, 0.23)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 28; sb.content_margin_right = 28; sb.content_margin_top = 18; sb.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(900, 0)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(names)
	_title = _label(names, 34, NAVY)
	_nation = _label(names, 13, GOLD)
	_purse = _label(head, 15, INK)
	_purse.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_purse.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tabs = TabContainer.new()
	_tabs.custom_minimum_size = Vector2(0, 430)
	var page := StyleBoxFlat.new()
	page.bg_color = Color(0.99, 0.96, 0.88)
	page.border_color = Color(0.54, 0.41, 0.23)
	page.set_border_width_all(1)
	page.set_corner_radius_all(6)
	page.content_margin_left = 14; page.content_margin_right = 14; page.content_margin_top = 10; page.content_margin_bottom = 10
	_tabs.add_theme_stylebox_override("panel", page)
	_tabs.add_theme_font_size_override("font_size", 16)
	v.add_child(_tabs)
	# --- harbour
	var h := _page("Harbour")
	_blurb = _label(h, 17, INK)
	_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ashore = Button.new()
	_ashore.custom_minimum_size = Vector2(0, 46)
	_ashore.add_theme_font_size_override("font_size", 19)
	_ashore.pressed.connect(func(): close(); go_ashore.emit())
	h.add_child(_ashore)
	_yard = VBoxContainer.new()                       # Stage 1.90: the shipwright
	_yard.add_theme_constant_override("separation", 4)
	h.add_child(_yard)
	_order_btn = Button.new()                          # Stage 2.12: ships built to order
	_order_btn.custom_minimum_size = Vector2(0, 40)
	_order_btn.add_theme_font_size_override("font_size", 17)
	_order_btn.pressed.connect(func(): open_shipyard.emit())
	h.add_child(_order_btn)
	_fleet_btn = Button.new()
	_fleet_btn.custom_minimum_size = Vector2(0, 40)
	_fleet_btn.add_theme_font_size_override("font_size", 17)
	_fleet_btn.pressed.connect(func(): open_fleet.emit())
	h.add_child(_fleet_btn)
	var fit := Button.new()
	fit.text = "Ship components  —  armor, sails, cannons, figurehead, equipment"
	fit.custom_minimum_size = Vector2(0, 40)
	fit.add_theme_font_size_override("font_size", 17)
	fit.pressed.connect(func(): open_fittings.emit())
	h.add_child(fit)
	var off := Button.new()                          # Stage 2.38
	off.text = "Officers  —  sign on a mate, a pilot, a lookout; set a destination"
	off.custom_minimum_size = Vector2(0, 40)
	off.add_theme_font_size_override("font_size", 17)
	off.pressed.connect(func(): open_officers.emit())
	h.add_child(off)
	var caps := Button.new()                          # Stage 2.39
	caps.text = "Captains  —  sign one on for another ship; send him trading, or after corsairs"
	caps.custom_minimum_size = Vector2(0, 40)
	caps.add_theme_font_size_override("font_size", 17)
	caps.pressed.connect(func(): open_captains.emit())
	h.add_child(caps)
	_trophy_btn = Button.new()
	_trophy_btn.custom_minimum_size = Vector2(0, 40)
	_trophy_btn.add_theme_font_size_override("font_size", 17)
	_trophy_btn.pressed.connect(func():
		var n := Renown.hand_in(_port)
		if n > 0: Renown.told.emit("%d battle troph%s handed in: %d ducats, and your name goes round." % [n, "y" if n == 1 else "ies", int(Renown.D.trophy.ducats) * n])
		refresh_buttons())
	h.add_child(_trophy_btn)
	var dress := Button.new()
	dress.text = "The captain's clothes  —  change from his sea chest"
	dress.custom_minimum_size = Vector2(0, 40)
	dress.add_theme_font_size_override("font_size", 17)
	dress.pressed.connect(func(): open_clothes.emit())
	h.add_child(dress)
	var papers := Button.new()
	papers.text = "The captain's belongings  —  food, physic, charts and letters  (P)"
	papers.custom_minimum_size = Vector2(0, 40)
	papers.add_theme_font_size_override("font_size", 17)
	papers.pressed.connect(func(): open_belongings.emit())
	h.add_child(papers)
	# --- market
	var m := _page("Market", true)
	_label(m, 13, GOLD).text = "Prices follow each port's stock: what a town makes is plentiful and cheap, what it wants is scarce and dear. Every unit you buy costs a little more, every unit you sell fetches a little less. Everyday goods are traded everywhere; specialties (★) only where they are made or wanted."
	(m.get_child(m.get_child_count() - 1) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_market = GridContainer.new()
	_market.columns = 7
	_market.add_theme_constant_override("h_separation", 10)
	_market.add_theme_constant_override("v_separation", 3)
	m.add_child(_market)
	# --- provisions
	_prov = _page("Provisions")
	# --- crew
	_crew_box = _page("Crew", true)
	# --- ships (Stage 1.92: a picture of each to choose from, and the chosen one by herself beside them)
	var s := _page("Ships")
	_yard_head = _label(s, 14, INK)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 14)
	halves.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.add_child(halves)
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
	_ship_take.pressed.connect(func(): if _looking_at != "": _select(_looking_at))
	one.add_child(_ship_take)
	# --- the tavern
	var tv := _page("Tavern", true)
	var th := HBoxContainer.new()
	tv.add_child(th)
	_quest_note = _label(th, 14, RED)
	_quest_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(th, "Your journal  (J)", func(): open_journal.emit())
	_quests = QuestView.new()
	_quests.parts = ["business", "rumors", "board"]
	_quests.say.connect(func(t: String): _quest_note.text = t)
	tv.add_child(_quests)
	_errand = _label(v, 14, NAVY)
	_errand.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_errand.custom_minimum_size = Vector2(840, 0)
	Quests.changed.connect(func(): if visible: _show_errand())
	var btn := Button.new()
	btn.text = "⚓  Set Sail"
	btn.custom_minimum_size = Vector2(0, 46)
	btn.add_theme_font_size_override("font_size", 20)
	btn.pressed.connect(func(): close(); set_sail.emit())
	# --- guns (Stage 1.93)
	_founder = _page("Gunfounder", true)
	v.add_child(btn)
	_tabs.tab_changed.connect(func(_i: int): _refresh())
	Economy.player_money_changed.connect(func(): if visible: _refresh())
	visible = false


## The Ships tab (Stage 1.35): only the hulls this port's own shipyard builds (data/ports.json "ships", set by
## tools/data/shipyards.py), plus any test-only extras (the tubeboat while World.ships says it isn't hidden).
## Free for now -- a handling test until the shipyard proper comes. Grouped by class, smallest first.
func _build_ship_rows(port: Dictionary) -> void:
	for c in _ship_rows.get_children():
		c.queue_free()
	_ship_buttons.clear()
	var here: Array = port.get("ships", [])
	_yard_head.text = "The shipyard of %s builds these hulls. Look them over; any of them may be tried (free for now, while testing)." % port.name
	var s := _ship_rows
	var chosen := StyleBoxFlat.new()
	chosen.bg_color = NAVY
	chosen.border_color = Color(0.86, 0.66, 0.22)
	chosen.set_border_width_all(3)
	chosen.set_corner_radius_all(3)
	chosen.set_content_margin_all(4)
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
			sbtn.custom_minimum_size = CARD
			sbtn.add_theme_font_size_override("font_size", 13)
			sbtn.text = "%s\n%d t%s%s" % [st.name, int(st.tons), "  ·  oars" if float(st.oar_speed) > 0 else "", "  ·  %d" % int(st.later) if st.has("later") else ""]
			sbtn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			sbtn.icon = ship_picture(id, true)
			sbtn.expand_icon = true
			sbtn.add_theme_stylebox_override("pressed", chosen)
			sbtn.add_theme_stylebox_override("hover_pressed", chosen)
			sbtn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sbtn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			sbtn.alignment = HORIZONTAL_ALIGNMENT_CENTER
			sbtn.pressed.connect(func(): _look_at(id))
			row.add_child(sbtn)
			_ship_buttons.append(sbtn)


const CARD := Vector2(139, 128)
const PICTURE := "res://assets/ships/%s%s.webp"
## A ship's picture (tests/ship_pictures.gd makes them from the models); a small one for a list. Null if she has none.
static func ship_picture(id: String, small := false) -> Texture2D:
	var path := PICTURE % [id, "_s" if small else ""]
	return load(path) if ResourceLoader.exists(path) else null


func _page(title: String, scroll := false) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	if scroll:
		var sc := ScrollContainer.new()
		sc.name = title
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(box)
		_tabs.add_child(sc)
	else:
		box.name = title
		_tabs.add_child(box)
	return box


func _label(parent: Node, size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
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


func open(port: Dictionary, current_type: String) -> void:
	_port = port
	Game.visit(port.id)                      # (however he came here: Stage 1.88)
	_title.text = port.name
	var kind: String = port.get("kind", "port")
	_nation.text = "%s  ·  %s" % [String(port.nation).to_upper(), {"capital": "capital city", "port": "port town", "village": "fishing village"}.get(kind, kind).to_upper()]
	_blurb.text = port.blurb
	var walkable: bool = Game.has_town(port.id)
	_ashore.disabled = not walkable
	_ashore.text = "Go Ashore" if walkable else "Go Ashore  (this town isn't built yet)"
	refresh_buttons()
	_build_ship_rows(port)
	_looking_at = ""
	_look_at(current_type)
	visible = true
	_quests._said = ""
	_tabs.set_tab_title(5, {"tavern": "Tavern", "caravanserai": "Inn", "wineshop": "Wine shop", "meeting": "Meeting place"}[Quests._house(port.id)] + ("  •" if not Quests.business(port.id).is_empty() else ""))
	_refresh()


func refresh_buttons() -> void:
	_fleet_btn.text = "Your fleet  (%d other ship%s)  —  move crew and cargo" % [Fleet.ships.size(), "" if Fleet.ships.size() == 1 else "s"]
	var tr := int(Quests.aboard("trophy") + 0.001)
	_trophy_btn.visible = _port.get("kind", "") == "capital"
	_trophy_btn.disabled = tr == 0 or not Renown.takes_trophies(_port)
	_trophy_btn.text = "To %s  —  %s" % [Renown.office(_port), "hand in %d battle troph%s  (%d ducats)" % [tr, "y" if tr == 1 else "ies", tr * int(Renown.D.trophy.ducats)] if tr > 0 else "battle trophies are paid for here"]
	_order_btn.visible = Shipwright.builds_at(_port.id)
	var n := Shipwright.ready_at(_port.id)
	var busy := Shipwright.orders(_port.id).size()
	_order_btn.text = "The shipyard  —  " + ("your new ship is ready!" if n == 1 else "%d new ships are ready!" % n if n > 1 else "have a ship built to order" + ("   (%d on the slips)" % busy if busy > 0 else ""))


func close() -> void:
	visible = false


## Stage 1.87: the story's errand, and what is still wanting for it; the tabs where that is to be had are marked.
func _show_errand() -> void:
	var lines: Array = []
	var tabs := {}
	for q: Dictionary in Quests.active:
		if q.from != "story": continue
		var s := Quests.step(q)
		lines.append("%s:  %s" % [q.title, s.text])
		var goals: Array = s.get("goals", [])
		if not goals.is_empty(): lines.append("     ".join(goals.map(Quests.goal_line)))
		if s.get("port", "") == _port.get("id", ""):
			for g: Dictionary in goals:
				if not Quests.met(g): tabs[g.get("tab", "")] = true
	_errand.text = "\n".join(lines)
	_errand.visible = not lines.is_empty()
	for i in range(1, 4): _tabs.set_tab_title(i, ["", "Market", "Provisions", "Crew"][i] + ("  •" if tabs.has(["", "Market", "Provisions", "Crew"][i]) else ""))


func _refresh() -> void:
	if _port.is_empty() or ship == null:
		return
	_show_errand()
	var cap := Economy.hold_capacity()
	_purse.text = "%s ducats\nHold %d / %d   ·   wages %d a day%s" % [_thousands(Game.gold), int(ceil(Economy.hold_used() - 0.001)), cap,
		Economy.daily_wages(ship.crew_mix) + Officers.wages() + Fleet.daily_wages(), ("\n%s %d" % ["wages overdue:" if Game.unpaid > 0.0 else "wages due when you next dock:", int(ceil(Game.arrears))]) if Game.arrears > 0.0 else ""]
	match _tabs.current_tab:
		0: _refresh_yard()
		1: _refresh_market()
		2: _refresh_provisions()
		3: _refresh_crew()
		4: _refresh_ships()
		6: _refresh_founder()
		5:
			_quest_note.text = ""
			_quests.port = _port.id
			_quests.refresh()


static func _thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


# ------------------------------------------------------------------ the shipwright (Stage 1.90)
## What it would cost to mend her, all of it or as far as the purse goes; and the other ships of the fleet.
func _refresh_yard() -> void:
	for c in _yard.get_children():
		_yard.remove_child(c)
		c.queue_free()
	var gone: float = ship.max_hp - ship.hp
	if gone < 0.5:
		_label(_yard, 14, GREEN).text = "Your %s is sound: hull %d of %d." % [String(ship.stats.name).to_lower(), roundi(ship.hp), int(ship.max_hp)]
	else:
		_label(_yard, 15, RED if ship.hp < ship.max_hp * 0.4 else INK).text = "The shipwright has looked your %s over: hull %d of %d." % [String(ship.stats.name).to_lower(), int(ship.hp), int(ship.max_hp)]
		var cost := Economy.repair_cost(ship.type_id, gone)
		_big(_yard, "Mend her  —  %s ducats" % _thousands(cost), func(): _mend(cost), Game.gold < cost)
		if Game.gold < cost and Game.gold > 0:
			_big(_yard, "Mend what %s ducats will buy  —  to %d of %d" % [_thousands(Game.gold), int(ship.hp + Economy.repair_worth(ship.type_id, Game.gold, gone)), int(ship.max_hp)], func(): _mend(Game.gold), false)
	var hurt: Array = Fleet.ships.filter(func(s: Dictionary) -> bool: return s.state != "sinking" and not s.has("away") and float(s.hp) < float(s.max_hp) - 0.5)
	if not hurt.is_empty():
		var sum := 0
		for s: Dictionary in hurt: sum += Economy.repair_cost(s.type, float(s.max_hp) - float(s.hp))
		_big(_yard, "Mend the rest of the fleet  (%d ship%s)  —  %s ducats" % [hurt.size(), "" if hurt.size() == 1 else "s", _thousands(sum)], func():
			Game.gold -= sum
			for s: Dictionary in hurt: s.hp = s.max_hp
			Economy.player_money_changed.emit(), Game.gold < sum)


func _big(parent: Node, text: String, cb: Callable, off: bool) -> void:
	var b := Button.new()
	b.text = text
	b.disabled = off
	b.custom_minimum_size = Vector2(0, 38)
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(cb)
	parent.add_child(b)


func _mend(ducats: int) -> void:
	if Game.gold < ducats: return
	var points := Economy.repair_worth(ship.type_id, ducats, ship.max_hp - ship.hp)
	Game.gold -= ducats
	ship.mend(points)
	Economy.player_money_changed.emit()


# ------------------------------------------------------------------ market
## Rows in four groups: the specialties and everyday goods the town makes (cheap), what it wants (dear), the other
## everyday goods every market deals in, and anything in your hold this market won't touch.
func _refresh_market() -> void:
	for c in _market.get_children():
		c.queue_free()
	var sells: Array = _port.sells
	var demand: Dictionary = _port.demand
	var pid: String = _port.id
	var made: Array = []
	var wanted: Array = []
	var everyday: Array = []
	var foreign: Array = []
	for g in Economy.order:
		if not Economy.trades(pid, g):
			if Economy.carried(g) >= 1.0: foreign.append(g)
		elif g in sells: made.append(g)
		elif demand.has(g): wanted.append(g)
		else: everyday.append(g)
	wanted.sort_custom(func(a: String, b: String) -> bool: return float(demand[a]) > float(demand[b]))
	for t in ["Good", "In port", "Buy at", "Sell at", "Aboard", "Buy", "Sell"]:
		_label(_market, 13, GOLD).text = t
	for grp: Array in [[made, "Made here — plentiful and cheap", GREEN], [wanted, "Wanted here — scarce, and well paid for", RED],
			[everyday, "Everyday goods", NAVY], [foreign, "In your hold — not traded here", INK]]:
		if (grp[0] as Array).is_empty(): continue
		var h := _label(_market, 15, grp[2])
		h.text = grp[1]
		for i in 6: _market.add_child(Control.new())
		for g: String in grp[0]:
			_market_row(pid, g, grp[2])
	if made.is_empty() and wanted.is_empty():
		_label(_market, 13, INK).text = "(nothing special is made or wanted here)"


func _market_row(pid: String, g: String, col: Color) -> void:
	var traded := Economy.trades(pid, g)
	var name := _label(_market, 14, col if col != NAVY else INK)
	name.text = "  %s %s%s" % [Economy.goods[g].get("icon", ""), Economy.good_name(g), "  ★" if Economy.is_specialty(g) else ""]
	name.tooltip_text = String(Economy.goods[g].get("blurb", "")) + ("\n★ A specialty: only traded where it is made or wanted." if Economy.is_specialty(g) else "\nAn everyday good: every market deals in it.")
	name.mouse_filter = Control.MOUSE_FILTER_PASS
	var st := Economy.stock(pid, g)
	_label(_market, 14, INK).text = "%d" % int(st) if traded else "—"
	_label(_market, 14, INK).text = ("%d" % Economy.buy_price(pid, g)) if traded and st >= 1.0 else "—"
	_label(_market, 14, INK).text = ("%d" % Economy.sell_price(pid, g)) if traded else "—"
	var have := Economy.sellable(g)
	var kept := int(floor(Economy.carried(g) + 0.001)) - have
	var hl := _label(_market, 14, INK)
	hl.text = (str(have) if have > 0 else "") + (" (+%d)" % kept if kept > 0 else "")
	if kept > 0:
		hl.tooltip_text = "%d carried for somebody else: not yours to sell." % kept
		hl.mouse_filter = Control.MOUSE_FILTER_PASS
	var free := int(floor(Economy.hold_free() + 0.001))
	var can := mini(free, Economy.affordable(pid, g, Game.gold, free)) if traded else 0
	var bb := HBoxContainer.new()
	_market.add_child(bb)
	for k: int in [1, 10]:
		_button(bb, "+%d" % k, func(): _buy(g, k), can < k, "%d ducats" % Economy.quote_buy(pid, g, k))
	_button(bb, "Max", func(): _buy(g, can), can <= 0, "%d units for %d ducats" % [can, Economy.quote_buy(pid, g, can)])
	var sb := HBoxContainer.new()
	_market.add_child(sb)
	var sellable := have if traded else 0
	for k2: int in [1, 10]:
		_button(sb, "−%d" % k2, func(): _sell(g, k2), sellable < k2, "%d ducats" % Economy.quote_sell(pid, g, k2))
	_button(sb, "All", func(): _sell(g, have), sellable <= 0, "%d units for %d ducats" % [have, Economy.quote_sell(pid, g, have)])


func _buy(g: String, n: int) -> void:
	Economy.player_buy(_port.id, g, n)
	_refresh()


func _sell(g: String, n: int) -> void:
	Economy.player_sell(_port.id, g, n)
	_refresh()


# ------------------------------------------------------------------ provisions
func _refresh_provisions() -> void:
	for c in _prov.get_children():
		c.queue_free()
	var r := Economy.daily_rations(ship.crew_mix)
	var pid: String = _port.id
	_label(_prov, 14, INK).text = "Your %d hands eat %.2f units of food and drink %.2f units of water a day at sea (in port they are fed ashore)." % [
		ship.crew_count, r.food, r.water]
	_label(_prov, 13, GOLD).text = "One unit of either keeps one hand for %d days and takes one unit of hold space. At sea a day passes in %s real minutes." % [
		int(Economy.RATIONS), str(snappedf(24.0 / Settings.sea_clock(), 0.1)).trim_suffix(".0")]
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	_prov.add_child(grid)
	for t in ["", "Aboard", "Lasts", "Buy at", "Buy", "Sell"]:
		_label(grid, 13, GOLD).text = t
	for g in ["food", "water"]:
		_label(grid, 16, NAVY).text = "%s %s" % [Economy.goods[g].icon, Economy.good_name(g)]
		_label(grid, 15, INK).text = "%.1f" % Economy.carried(g)
		var d := Economy.days_left(g, ship.crew_mix)
		var dl := _label(grid, 15, RED if d < 3.0 else INK)
		dl.text = "∞" if d == INF else ("%.1f days" % d if d < 10.0 else "%d days" % int(d))
		_label(grid, 15, INK).text = "%d" % Economy.buy_price(pid, g)
		var free := int(floor(Economy.hold_free() + 0.001))
		var can := mini(free, Economy.affordable(pid, g, Game.gold, free))
		var bb := HBoxContainer.new()
		grid.add_child(bb)
		for k: int in [1, 5]:
			_button(bb, "+%d" % k, func(): _buy(g, k), can < k, "%d ducats" % Economy.quote_buy(pid, g, k))
		var have := int(floor(Economy.carried(g) + 0.001))
		var sb := HBoxContainer.new()
		grid.add_child(sb)
		_button(sb, "−1", func(): _sell(g, 1), have < 1)
	var any_short := false
	for days: int in PROVISION_DAYS:
		var need_f := Economy.provision_need("food", float(days), ship.crew_mix)
		var need_w := Economy.provision_need("water", float(days), ship.crew_mix)
		var cost := Economy.quote_buy(pid, "food", need_f) + Economy.quote_buy(pid, "water", need_w)
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 38)
		b.add_theme_font_size_override("font_size", 15)
		if need_f + need_w == 0:
			b.text = "Provisioned for %d days" % days
			b.disabled = true
		else:
			b.text = "Provision for %d days:  %d food, %d water  ·  %d ducats" % [days, need_f, need_w, cost]
			b.disabled = cost > Game.gold or need_f + need_w > int(floor(Economy.hold_free() + 0.001))
			any_short = any_short or b.disabled
		b.pressed.connect(func():
			Economy.player_buy(pid, "food", need_f)
			Economy.player_buy(pid, "water", need_w)
			_refresh())
		_prov.add_child(b)
	if any_short:
		_label(_prov, 13, RED).text = "Not enough ducats or hold space for some of these — buy what you can above."


# ------------------------------------------------------------------ crew
func _refresh_crew() -> void:
	for c in _crew_box.get_children():
		c.queue_free()
	var e := CrewTypes.effect(ship.crew_mix, float(ship.stats.crew_max))
	var head := _label(_crew_box, 16, NAVY)
	head.text = "Crew  %d / %d   (need %d to sail)   ·   wages %d ducats a day" % [ship.crew_count, int(ship.stats.crew_max), ship.crew_to_sail(), Economy.daily_wages(ship.crew_mix)]
	var eff := _label(_crew_box, 13, INK)
	eff.text = "Speed %+.1f%%   Reload %+.0f%%   Sail handling %+.0f%%   Turning %+.0f%%   ·   At sea a day: %.2f food, %.2f water" % [
		(float(e.speed) - 1.0) * 100.0, (float(e.reload) - 1.0) * 100.0, (float(e.sail) - 1.0) * 100.0, (float(e.turn) - 1.0) * 100.0, float(e.food) / Economy.RATIONS, float(e.water) / Economy.RATIONS]
	if Game.arrears > 0.0:
		var due := int(ceil(Game.arrears))
		var pr := HBoxContainer.new()
		_crew_box.add_child(pr)
		_label(pr, 14, RED if Game.unpaid > 0.0 else INK).text = "%s  %d ducats   " % ["Overdue to the crew:" if Game.unpaid > 0.0 else "Earned since the last payday:", due]
		_button(pr, "Pay them now", func():
			Economy.pay_wages()
			_refresh(), Game.gold <= 0)
	if not e.can_sail:
		eff.text = "Too few hands to sail!   " + eff.text
	for t in CrewTypes.order():
		var n := int(ship.crew_mix.get(t, 0))
		if n <= 0: continue
		var row := HBoxContainer.new()
		_crew_box.add_child(row)
		var l := _label(row, 13, INK)
		var wage := int(CrewTypes.info(t).get("wage", 0))
		l.text = "  %d %s  ·  %s" % [n, String(CrewTypes.info(t).name).to_lower(), ("%d a day each" % wage) if wage > 0 else "no wages"]
		l.tooltip_text = CrewTypes.info(t).blurb
		l.custom_minimum_size = Vector2(380, 0)
		for k: int in [1, 5]:
			_button(row, "Dismiss %d" % k, func(): _dismiss(t, k), n < k)
	var offers := _offers()
	var sub := _label(_crew_box, 14, GOLD)
	sub.text = "Signing on here today:" if not offers.is_empty() else "Nobody is looking for a berth here today."
	for o in offers:
		var row2 := HBoxContainer.new()
		_crew_box.add_child(row2)
		var l2 := _label(row2, 13, INK)
		var where: String = {"port": "on the quay", "tavern_large": "in the tavern", "market": "at the slave market"}.get(o.where, "")
		var wage2 := int(CrewTypes.info(o.type).get("wage", 0))
		l2.text = "  %d %s %s  ·  %d ducats each%s" % [o.left, String(CrewTypes.info(o.type).name).to_lower(), where, o.price,
			(", then %d a day" % wage2) if wage2 > 0 else ""]
		l2.tooltip_text = CrewTypes.info(o.type).blurb
		l2.custom_minimum_size = Vector2(520, 0)
		var room: int = int(ship.stats.crew_max) - int(ship.crew_count)
		for k: int in [1, 5]:
			_button(row2, "+%d" % k, func(): _sign_on(o.type, k, int(o.price)), int(o.left) < k or room < k or Game.gold < int(o.price) * k,
				"%d ducats" % (int(o.price) * k))


## Today's offers here, less whoever the player has already taken today.
func _offers() -> Array:
	var taken: Dictionary = Game.crew_taken.get("%s:%d" % [_port.id, Game.day], {})
	var out: Array = []
	for o in CrewTypes.market(_port, Game.day):
		o["left"] = int(o.count) - int(taken.get(o.type, 0))
		if int(o.left) > 0: out.append(o)
	return out


func _sign_on(t: String, k: int, price: int) -> void:
	if Game.gold < price * k:
		return
	Game.gold -= price * k
	var key := "%s:%d" % [_port.id, Game.day]
	var taken: Dictionary = Game.crew_taken.get(key, {})
	taken[t] = int(taken.get(t, 0)) + k
	Game.crew_taken[key] = taken
	var m: Dictionary = ship.crew_mix.duplicate()
	m[t] = int(m.get(t, 0)) + k
	ship.set_crew_mix(m)
	Economy.player_money_changed.emit()
	Quests.note("hire", {"port": _port.id, "type": t, "n": k})


func _dismiss(t: String, k: int) -> void:
	var m: Dictionary = ship.crew_mix.duplicate()
	m[t] = maxi(0, int(m.get(t, 0)) - k)
	if int(m[t]) == 0: m.erase(t)
	ship.set_crew_mix(m)
	Quests.changed.emit()
	_refresh()


# ------------------------------------------------------------------ guns and shot (Stage 1.93)
func _refresh_founder() -> void:
	for c in _founder.get_children():
		_founder.remove_child(c)
		c.queue_free()
	var sold := Guns.sold_at(_port)
	var room := Guns.room(Game.ship_type)
	var have := Guns.count(ShipFittings.of(-1))
	var slots := ShipFittings.slots(Game.ship_type, "cannon")
	var top := HBoxContainer.new()
	_founder.add_child(top)
	var l := _label(top, 14, INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = ("Your %s has %d cannon slot%s and may carry %d guns in them all together; she has %d. Guns are sold in sets of 2 to 16, one set to a slot." % [String(World.ships[Game.ship_type].name).to_lower(), slots, "" if slots == 1 else "s", room, have]) if room > 0 else "Your %s was not built to carry guns." % String(World.ships[Game.ship_type].name).to_lower()
	_button(top, "Fit them…", func(): open_fittings.emit())
	if sold.is_empty():
		_label(_founder, 15, GOLD).text = "Nobody casts guns here."
	else:
		_label(_founder, 16, NAVY).text = "Shot"
		for id: String in Guns.shot_at(_port): _shot_row(id)
		_label(_founder, 16, NAVY).text = "New guns"
		for k: String in sold: _gun_row(k, room)
		var old := old_guns()
		if not old.is_empty():
			_label(_founder, 16, NAVY).text = "Old guns in the yard"
			for i in old.size():
				if old[i] != "": _old_row(i, old[i])
		var aboard: Array = ShipFittings.of(-1).cannon
		if aboard.any(func(id: String) -> bool: return id != "" and Guns.state(Guns.parts(id)[0]) != "pristine"):
			_label(_founder, 16, NAVY).text = "Aboard, and the worse for wear"
			for i in aboard.size():
				if aboard[i] != "" and Guns.state(Guns.parts(aboard[i])[0]) != "pristine": _mend_row(i, aboard[i])
	var mine: Array = Game.components.keys().filter(func(id: String) -> bool: return Guns.parts(id)[1] > 0)
	if not mine.is_empty():
		_label(_founder, 16, NAVY).text = "In your stores"
		for id: String in mine:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			_founder.add_child(row)
			_pic(row, Guns.component_icon(id), Vector2(60, 40))
			var n := _label(row, 14, INK)
			n.text = "%s   (%d set%s)" % [ShipFittings.component(id).name, int(Game.components[id]), "" if int(Game.components[id]) == 1 else "s"]
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if not sold.is_empty() and Guns.state(Guns.parts(id)[0]) != "pristine": _button(row, "Restore for %d" % Guns.mend_cost(id), func(): mend_guns(id), Game.gold < Guns.mend_cost(id))
			if not sold.is_empty(): _button(row, "Sell for %d" % Guns.worth(id), func(): sell_guns(id))


func _pic(parent: Node, tex: Texture2D, size: Vector2) -> void:
	var t := TextureRect.new()
	t.texture = tex
	t.custom_minimum_size = size
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	parent.add_child(t)


func _words(parent: Node, name: String, lines: Array) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(v)
	_label(v, 16, NAVY).text = name
	for t: Array in lines:
		var l := _label(v, 12, t[1])
		l.text = t[0]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _shot_row(id: String) -> void:
	var s := Guns.shot(id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_founder.add_child(row)
	_pic(row, Guns.icon("shot_" + id), Vector2(56, 48))
	_words(row, s.name, [[_sentence(Guns.shot_figures(id)), GREEN], [s.blurb, INK]])
	var side := VBoxContainer.new()
	row.add_child(side)
	_label(side, 12, INK).text = "you have %d" % int(Game.shot.get(id, 0))
	var buys := HBoxContainer.new()
	side.add_child(buys)
	for n: int in [20, 100]: _button(buys, "%d for %d" % [n, n * int(s.price)], func(): buy_shot(id, n), Game.gold < n * int(s.price))


## Remembered between one look and the next: how big a set he has chosen of each gun.
var _sizes := {}
var _metal_of := {}              # (Stage 2.18) and in which metal

func _gun_row(k: String, room: int) -> void:
	var g := Guns.gun(k)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_founder.add_child(row)
	_pic(row, Guns.picture(k), Vector2(96, 72))
	var pic := row.get_child(-1) as TextureRect
	_words(row, String(g.name) + ("   (%s)" % g.native if g.native != "" else ""), [[Guns.figures(k), GREEN], ["Fires %s." % Guns.takes(k), GOLD], [g.blurb, INK], ["", NAVY]])
	var words := row.get_child(-1).get_children()
	var side := VBoxContainer.new()
	row.add_child(side)
	var cast := OptionButton.new()                       # what it is to be made of
	cast.custom_minimum_size = Vector2(150, 0)
	cast.add_theme_font_size_override("font_size", 13)
	var metals := Guns.metals_at(_port, k)
	for m: String in metals: cast.add_item(Guns.data().metals[m].name)
	cast.select(maxi(0, metals.find(_metal_of.get(k, Guns.plain(k)))))
	side.add_child(cast)
	var pick := OptionButton.new()
	pick.custom_minimum_size = Vector2(150, 0)
	pick.add_theme_font_size_override("font_size", 13)
	var sizes := Guns.sizes(k)
	for n: int in sizes: pick.add_item("%d guns%s" % [n, "" if n <= room or room == 0 else "  (too many)"])
	pick.select(maxi(0, sizes.find(_sizes.get(k, sizes[0]))))
	side.add_child(pick)
	var b := _button(side, "", func(): buy_guns(Guns.key(k, metals[cast.selected]), sizes[pick.selected]))
	var show := func(_i := 0) -> void:
		var n: int = sizes[pick.selected]
		var made := Guns.key(k, metals[cast.selected])
		_sizes[k] = n
		_metal_of[k] = metals[cast.selected]
		b.text = "Buy for %d" % Guns.price(Guns.set_id(made, n))
		b.disabled = Game.gold < Guns.price(Guns.set_id(made, n))
		pic.texture = Guns.picture(made)
		(words[1] as Label).text = Guns.figures(made)
		var does := Guns.make_effects(made)
		(words[4] as Label).text = "%s%s" % ["%s: %s.  " % [Guns.data().metals[metals[cast.selected]].name, does] if does != "" else "", Guns.data().metals[metals[cast.selected]].blurb]
	pick.item_selected.connect(show)
	cast.item_selected.connect(show)
	show.call()


## Stage 2.18: what lies in the founder's yard this month ("" where he has bought it already).
func old_guns() -> Array:
	var month := Game.day / 30
	var out := Guns.old_at(_port, month)
	var had: Array = Game.old_guns.get(String(_port.id), [-1, []])
	if int(had[0]) == month:
		for i in had[1]: if int(i) < out.size(): out[int(i)] = ""
	return out if out.any(func(id: String) -> bool: return id != "") else []


func _old_row(i: int, id: String) -> void:
	var k: String = Guns.parts(id)[0]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_founder.add_child(row)
	_pic(row, Guns.component_icon(id), Vector2(96, 72))
	_words(row, ShipFittings.component(id).name, [[Guns.figures(k), GREEN], ["%s: %s.  Fires %s." % [Guns.make_text(k), Guns.make_effects(k), Guns.takes(k)], GOLD], [Guns.data().states[Guns.state(k)].blurb[Guns.plain(k)], INK]])
	_button(row, "Buy for %d" % Guns.price(id), func(): buy_old(i), Game.gold < Guns.price(id)).size_flags_vertical = Control.SIZE_SHRINK_CENTER


## A set aboard that could be made as new again.
func _mend_row(slot: int, id: String) -> void:
	var k: String = Guns.parts(id)[0]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_founder.add_child(row)
	_pic(row, Guns.component_icon(id), Vector2(60, 40))
	_words(row, ShipFittings.component(id).name, [["%s: %s." % [Guns.make_text(k), Guns.make_effects(k)], GOLD]])
	_button(row, "Restore for %d" % Guns.mend_cost(id), func(): mend_guns(id, slot), Game.gold < Guns.mend_cost(id)).size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Paid for, and into the stores; straight into an empty slot of the ship he is in, if they go there.
func _have(id: String, cost: int) -> void:
	Game.gold -= cost
	ShipFittings.store(id)
	var at: int = (ShipFittings.of(-1).cannon as Array).find("")
	if at >= 0: ShipFittings.fit(-1, "cannon", at, id)
	Economy.player_money_changed.emit()
	_refresh()


func buy_old(i: int) -> bool:
	var old := old_guns()
	if i >= old.size() or old[i] == "" or Game.gold < Guns.price(old[i]): return false
	var month := Game.day / 30
	var had: Array = Game.old_guns.get(String(_port.id), [-1, []])
	Game.old_guns[String(_port.id)] = [month, (had[1] if int(had[0]) == month else []) + [i]]
	_have(old[i], Guns.price(old[i]))
	return true


## One set made as new: out of the stores (slot < 0), or in a slot of the ship he is in.
func mend_guns(id: String, slot := -1) -> bool:
	var cost := Guns.mend_cost(id)
	var aboard: Array = ShipFittings.of(-1).cannon
	if Guns.parts(id)[1] == 0 or cost <= 0 or Game.gold < cost or Guns.sold_at(_port).is_empty(): return false
	if slot < 0:
		if int(Game.components.get(id, 0)) < 1: return false
		ShipFittings.store(id, -1)
		ShipFittings.store(Guns.mended(id))
	else:
		if slot >= aboard.size() or aboard[slot] != id: return false
		aboard[slot] = Guns.mended(id)
		Fleet.changed.emit()
	Game.gold -= cost
	Economy.player_money_changed.emit()
	_refresh()
	return true


static func _sentence(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1) + "."


func buy_shot(id: String, n: int) -> bool:
	var cost := n * int(Guns.shot(id).price)
	if Game.gold < cost or not id in Guns.shot_at(_port): return false
	Game.gold -= cost
	Game.shot[id] = int(Game.shot.get(id, 0)) + n
	Economy.player_money_changed.emit()
	_refresh()
	return true


## Into the fleet's stores; and straight into an empty slot of the ship he is in, if they go there.
func buy_guns(k: String, n: int) -> bool:
	var id := Guns.set_id(k, n)
	if Guns.gun(k).is_empty() or Game.gold < Guns.price(id) or not Guns.base(k) in Guns.sold_at(_port): return false
	if Guns.state(k) != "pristine" or not Guns.metal(k) in Guns.metals_at(_port, k): return false
	_have(id, Guns.price(id))
	return true


func sell_guns(id: String) -> bool:
	if int(Game.components.get(id, 0)) <= 0 or Guns.sold_at(_port).is_empty(): return false
	ShipFittings.store(id, -1)
	Game.gold += Guns.worth(id)
	Economy.player_money_changed.emit()
	_refresh()
	return true


# ------------------------------------------------------------------ ships (handling test)
func _refresh_ships() -> void:
	var used := _kept()
	for b in _ship_buttons:
		var id: String = b.get_meta("id")
		var fits := float(World.ships[id].cargo) + 0.001 >= used
		b.modulate = Color(1, 1, 1, 1.0 if fits else 0.55)
		b.tooltip_text = "" if fits else "Your cargo (%d units) won't fit in her hold." % int(ceil(used))
	_look_at(_looking_at if World.ships.has(_looking_at) else Game.ship_type)


## What has to go into another hull: all that is aboard; but the stores lent with a ship that is only being tried (Stage 2.20) stay with her (main.gd: _hand_back).
func _kept() -> float:
	var used := Economy.hold_used()
	if World.ships[Game.ship_type].has("later"):
		for g: String in ["food", "water"]: used -= maxf(0.0, Economy.carried(g) - 2.0)
	return used


## Show this hull, without taking her yet.
func _look_at(id: String) -> void:
	if not World.ships.has(id): return
	_looking_at = id
	for b in _ship_buttons: b.set_pressed_no_signal(b.get_meta("id") == id)
	var st: Dictionary = World.ships[id]
	var yours := id == Game.ship_type
	var fits := float(st.cargo) + 0.001 >= _kept()
	_ship_pic.texture = ship_picture(id)
	_ship_name.text = "%s%s" % [st.name, "  —  your ship" if yours else ""]
	var told := World.ship_summary(id)
	_ship_info.text = "%s\n%d m long, %.1f in the beam, %d tons\n%s" % ["Class: " + World.ship_class_name(id) + ("  ·  " + String(st.origin) if st.has("origin") else ""), int(st.length), float(st.beam), int(st.tons), told.substr(told.find("\n") + 1)]
	if st.has("later"): _ship_info.text += "\nA ship of a later day (%d), to be had at Lisbon only while she is tried: free, with her guns, shot, crew and stores." % int(st.later)
	_ship_take.text = "This is the ship you have" if yours else ("Take the %s" % st.name if fits else "Your cargo won't fit in her hold")
	_ship_take.disabled = yours or not fits


func _select(id: String) -> void:
	ship_selected.emit(id)
	_looking_at = id
	_refresh()
	_look_at(id)
