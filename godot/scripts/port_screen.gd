class_name PortScreen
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
var _port: Dictionary = {}:
	set(p):
		_port = p
		if _founder: _founder.port = p
		if _store: _store.port = p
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
var _market_note: Label
var _market_scroll: ScrollContainer
var _pay: HBoxContainer          # Stage 2.86: what he pays in
var _barter: BarterCounter
var _bank: BankCounter
var _crew_box: VBoxContainer
var _ships: ShipCounter
var _ship_buttons: Array:
	get: return _ships._ship_buttons
var _quests: QuestView
var _quest_note: Label
var _yard: VBoxContainer
var _store: YardCounter          # Stage 2.44: armour and sails
var _ashore_note: Label          # ... in a town one can walk in they, ships and guns are to be had only in the yard and the foundry themselves
var _founder: GunCounter      # Stage 1.93: guns and shot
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
	var m := _page("Market")
	_label(m, 13, GOLD).text = "Prices follow each port's stock: what a town makes is plentiful and cheap, what it wants is scarce and dear. Every unit you buy costs a little more, every unit you sell fetches a little less. Everyday goods are traded everywhere; specialties (★) only where they are made or wanted."
	(m.get_child(m.get_child_count() - 1) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_market_note = m.get_child(m.get_child_count() - 1)
	_pay = HBoxContainer.new()                         # Stage 2.86: in what money
	_pay.add_theme_constant_override("separation", 6)
	m.add_child(_pay)
	_market_scroll = ScrollContainer.new()
	_market_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_market_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.add_child(_market_scroll)
	_barter = BarterCounter.new()                      # ... or none
	m.add_child(_barter)
	_market = GridContainer.new()
	_market.columns = 7
	_market.add_theme_constant_override("h_separation", 10)
	_market.add_theme_constant_override("v_separation", 3)
	_market_scroll.add_child(_market)
	# --- provisions
	_prov = _page("Provisions")
	# --- crew
	_crew_box = _page("Crew", true)
	# --- ships (Stage 1.92: a picture of each to choose from, and the chosen one by herself beside them)
	_ships = ShipCounter.new()
	_ships.selected.connect(func(id: String): ship_selected.emit(id))
	_page("Ships").add_child(_ships)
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
	_store = YardCounter.new()                       # Stage 2.44
	_store.fit.connect(func(): open_fittings.emit())
	_founder = GunCounter.new()
	_founder.fit.connect(func(): open_fittings.emit())
	_page("Gunfounder", true).add_child(_founder)
	_page("Armour and sails", true).add_child(_store)
	_bank = BankCounter.new()                        # Stage 2.86
	_page("Bank").add_child(_bank)
	_ashore_note = _label(h, 14, GOLD)
	_ashore_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.move_child(_ashore_note, _ashore.get_index() + 1)
	v.add_child(btn)
	_tabs.tab_changed.connect(func(_i: int): _refresh())
	Economy.player_money_changed.connect(func(): if visible: _refresh())
	visible = false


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
	_ships.build(port)
	_ships.look_at_ship(current_type)
	_founder.port = port
	_store.port = port
	_barter.port = port
	_bank.port = port
	_bank._said.text = ""
	var none := Money.barters(port.id)
	_tabs.set_tab_hidden(8, none)
	_tabs.set_tab_title(8, "Bank" if Money.bank_at(port.id) != "" else "Money changer")
	_market_note.visible = not none
	_market_scroll.visible = not none
	_pay.visible = not none
	_barter.visible = none
	Money.docked(port.id)
	for i: int in [4, 6, 7]: _tabs.set_tab_hidden(i, in_person(port.id))
	if _tabs.is_tab_hidden(_tabs.current_tab): _tabs.current_tab = 0
	if not in_person(port.id) and not ShipOutfit.yard(port): _tabs.set_tab_hidden(7, true)
	_ashore_note.visible = in_person(port.id)
	var due := Shipwright.ready_at(port.id)
	_ashore_note.text = "Ships, armour and sails are sold at the shipyard, guns and shot at the gunfoundry: go ashore and see the masters there.%s" % ("" if due == 0 else ("  Your new ship is ready at the yard!" if due == 1 else "  %d new ships are ready for you at the yard!" % due))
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
	_order_btn.visible = Shipwright.builds_at(_port.id) and not in_person(_port.id)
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
	for i in range(1, 4): _tabs.set_tab_title(i, ["", "Barter" if Money.barters(_port.get("id", "lisbon")) else "Market", "Provisions", "Crew"][i] + ("  •" if tabs.has(["", "Market", "Provisions", "Crew"][i]) else ""))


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
		4: _ships.refresh()
		6: _founder.refresh()
		7: _store.refresh()
		8: _bank.refresh()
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
	_wreck_rows()


## Stage 2.63: the wrecks in this harbour: to leave here, to take in tow again, and, where there is a yard and he hasn't to go ashore to talk to its master, to be made ships again.
func _wreck_rows() -> void:
	for w: Dictionary in Wrecks.in_port(_port.id):
		_label(_yard, 15, NAVY).text = "In the harbour: %s, a %s ship." % [Wrecks.text(w), Wrecks.size_name(w.type)]
		if w.has("goes"): _big(_yard, "She sails with you, in tow  —  leave her here after all", func(): w.erase("goes"); _refresh(), false)
		else: _big(_yard, "Take her in tow when you sail  (she stays here otherwise)", func():
			var no := Wrecks.take_out(w)
			_refresh()
			if no != "": _label(_yard, 14, RED).text = no, false)
		if in_person(_port.id):
			_label(_yard, 13, GOLD).text = "The master shipwright ashore can tell you what it would take to restore her." if Wrecks.yard_rank(_port.id) >= 0 else "There is no shipyard in this port."
			continue
		var q := Wrecks.quote(w)
		var why := Wrecks.why_not_restore(w)
		_big(_yard, "Have her restored  —  %s ducats, %d days  (a new one: %s)" % [_thousands(int(q.ducats)), int(q.days), _thousands(int(q["new"]))], func(): Wrecks.restore(w); _refresh(), why != "")
		if why != "": _label(_yard, 13, RED).text = why
	for w: Dictionary in Wrecks.at_yard(_port.id):
		var no := Wrecks.why_not_fetch(w)
		var what := "the %s" % w.given if String(w.given) != "" else "your %s" % String(World.ships[w.type].name).to_lower()
		if Wrecks.is_ready(w): _big(_yard, "%s is ready for sea  —  into your fleet with her" % (what.left(1).to_upper() + what.substr(1)), func(): Wrecks.fetch(w); _refresh(), no != "")
		else: _label(_yard, 14, INK).text = "On the slip: what was %s. %s" % [Wrecks.text(w), no]
		if Wrecks.is_ready(w) and no != "": _label(_yard, 13, RED).text = no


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
	if Money.barters(_port.id):
		_barter.refresh()
		return
	_refresh_pay(_pay)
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


## Stage 2.86: ducats with something put on for the trouble, or the money of the place.
func _refresh_pay(row: HBoxContainer) -> void:
	for c in row.get_children():
		row.remove_child(c)
		c.queue_free()
	var pid: String = _port.id
	var own := Money.of(pid)
	var l := _label(row, 14, INK)
	if own == "ducat":
		l.text = "The ducat is the money here."
		return
	var c := Money.coin(own)
	l.text = "You deal in"
	var b1 := _button(row, "Ducats  (+%d%%)" % roundi(Money.over(pid) * 100.0), func():
		Money.in_ducats = true
		_refresh(), Money.in_ducats, "They add %d%% to what you buy, and keep as much back from what you sell." % roundi(Money.over(pid) * 100.0))
	var b2 := _button(row, "%s  (you have %s)" % [Money._cap(c.plural), _thousands(Money.have(own))], func():
		Money.in_ducats = false
		_refresh(), not Money.in_ducats, "The money of the place, at its worth: %s ducats each today. To be had from the money changer, or by selling here." % Money.short(Money.rate(own)))
	for b: Button in [b1, b2]:
		b.custom_minimum_size = Vector2(0, 30)
		b.add_theme_color_override("font_disabled_color", Color(1.0, 0.86, 0.45))
	var t := _label(row, 13, GOLD)
	t.text = "Prices are in %s." % (c.plural if not Money.in_ducats else "ducats")
	if not Money.in_ducats and Money.have(own) == 0: _button(row, "To the changer", func(): _tabs.current_tab = 8)


## A price at this market, in the money he deals in; and the same with its name.
func _ask(d: float, up := true) -> String: return Money.short(Money.asked(_port.id, d, up))
func _asks(d: float, up := true) -> String:
	var id := Money.paying(_port.id)
	return "%s %s" % [_ask(d, up), Money.coin(id).plural]


func _market_row(pid: String, g: String, col: Color) -> void:
	var traded := Economy.trades(pid, g)
	var name := _label(_market, 14, col if col != NAVY else INK)
	name.text = "  %s %s%s" % [Economy.goods[g].get("icon", ""), Economy.good_name(g), "  ★" if Economy.is_specialty(g) else ""]
	name.tooltip_text = String(Economy.goods[g].get("blurb", "")) + ("\n★ A specialty: only traded where it is made or wanted." if Economy.is_specialty(g) else "\nAn everyday good: every market deals in it.")
	name.mouse_filter = Control.MOUSE_FILTER_PASS
	var st := Economy.stock(pid, g)
	_label(_market, 14, INK).text = "%d" % int(st) if traded else "—"
	_label(_market, 14, INK).text = _ask(Economy.buy_price(pid, g)) if traded and st >= 1.0 else "—"
	_label(_market, 14, INK).text = _ask(Economy.sell_price(pid, g), false) if traded else "—"
	var have := Economy.sellable(g)
	var kept := int(floor(Economy.carried(g) + 0.001)) - have
	var hl := _label(_market, 14, INK)
	hl.text = (str(have) if have > 0 else "") + (" (+%d)" % kept if kept > 0 else "")
	if kept > 0:
		hl.tooltip_text = "%d carried for somebody else: not yours to sell." % kept
		hl.mouse_filter = Control.MOUSE_FILTER_PASS
	var free := int(floor(Economy.hold_free() + 0.001))
	var can := mini(free, Economy.affordable(pid, g, Money.funds(pid), free)) if traded else 0
	var bb := HBoxContainer.new()
	_market.add_child(bb)
	for k: int in [1, 10]:
		_button(bb, "+%d" % k, func(): _buy(g, k), can < k, _asks(Economy.quote_buy(pid, g, k)))
	_button(bb, "Max", func(): _buy(g, can), can <= 0, "%d units for %s" % [can, _asks(Economy.quote_buy(pid, g, can))])
	var sb := HBoxContainer.new()
	_market.add_child(sb)
	var sellable := have if traded else 0
	for k2: int in [1, 10]:
		_button(sb, "−%d" % k2, func(): _sell(g, k2), sellable < k2, _asks(Economy.quote_sell(pid, g, k2), false))
	_button(sb, "All", func(): _sell(g, have), sellable <= 0, "%d units for %s" % [have, _asks(Economy.quote_sell(pid, g, have), false)])


func _buy(g: String, n: int) -> void:
	Money.buy_goods(_port.id, g, n)
	_refresh()


func _sell(g: String, n: int) -> void:
	Money.sell_goods(_port.id, g, n)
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
	if Money.barters(pid):
		_barter_provisions(pid)
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_prov.add_child(row)
	_refresh_pay(row)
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
		_label(grid, 15, INK).text = _ask(Economy.buy_price(pid, g))
		var free := int(floor(Economy.hold_free() + 0.001))
		var can := mini(free, Economy.affordable(pid, g, Money.funds(pid), free))
		var bb := HBoxContainer.new()
		grid.add_child(bb)
		for k: int in [1, 5]:
			_button(bb, "+%d" % k, func(): _buy(g, k), can < k, _asks(Economy.quote_buy(pid, g, k)))
		var have := int(floor(Economy.carried(g) + 0.001))
		var sb := HBoxContainer.new()
		grid.add_child(sb)
		have = mini(have, Economy.sellable(g))
		for k: int in [1, 5, 10]:
			_button(sb, "−%d" % k, func(): _sell(g, k), have < k, _asks(Economy.quote_sell(pid, g, k), false))
		_button(sb, "All", func(): _sell(g, have), have <= 0, "%d units for %s" % [have, _asks(Economy.quote_sell(pid, g, have), false)])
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
			b.text = "Provision for %d days:  %d food, %d water  ·  %s" % [days, need_f, need_w, _asks(cost)]
			b.disabled = cost > Money.funds(pid) or need_f + need_w > int(floor(Economy.hold_free() + 0.001))
			any_short = any_short or b.disabled
		b.pressed.connect(func():
			Money.buy_goods(pid, "food", need_f)
			Money.buy_goods(pid, "water", need_w)
			_refresh())
		_prov.add_child(b)
	if any_short:
		_label(_prov, 13, RED).text = "Not enough %s or hold space for some of these — buy what you can above." % Money.coin(Money.paying(pid)).plural


## Stage 2.86: where there is no money: water for the trouble of fetching it, and food for what they would take for it.
func _barter_provisions(pid: String) -> void:
	for g: String in ["food", "water"]:
		var d := Economy.days_left(g, ship.crew_mix)
		_label(_prov, 16, RED if d < 3.0 else NAVY).text = "%s %s:  %.1f aboard, for %s days" % [Economy.goods[g].icon, Economy.good_name(g), Economy.carried(g), "∞" if d == INF else str(int(d))]
	_label(_prov, 14, INK).text = "No money passes here. Water is anybody's. For food they want something out of your hold."
	for days: int in PROVISION_DAYS:
		var w := mini(Economy.provision_need("water", float(days), ship.crew_mix), Money.take_most(pid, "water"))
		var f := mini(Economy.provision_need("food", float(days), ship.crew_mix), Money.take_most(pid, "food"))
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 38)
		b.add_theme_font_size_override("font_size", 15)
		_prov.add_child(b)
		if f + w == 0:
			b.text = "Provisioned for %d days" % days
			b.disabled = true
			continue
		var take := {"food": f, "water": w}
		var give := Money.make_up(pid, take)
		var words: Array = give.keys().map(func(g: String) -> String: return "%d %s" % [int(give[g]), Economy.good_name(g)])
		var no := Money.why_not_barter(pid, give, take)
		b.text = "Provision for %d days:  %d food, %d water  ·  %s" % [days, f, w, ("for " + ", ".join(words) if not words.is_empty() else ("out of what they owe you" if f > 0 else "for nothing")) if no == "" else no]
		b.disabled = no != ""
		b.pressed.connect(func():
			Money.barter(pid, give, take)
			_refresh())
	var all_w := mini(Money.take_most(pid, "water"), mini(int(floor(Economy.hold_free() + 0.001)), Economy.provision_need("water", 60.0, ship.crew_mix)))
	var fill := Button.new()
	fill.text = "Fill the water casks  (for 60 days)"
	fill.custom_minimum_size = Vector2(0, 38)
	fill.add_theme_font_size_override("font_size", 15)
	fill.disabled = all_w <= 0
	fill.pressed.connect(func():
		Money.barter(pid, {}, {"water": all_w})
		_refresh())
	_prov.add_child(fill)
	if Money.may_ask_help(pid):
		var ask := Button.new()
		ask.text = "You have nothing they want, and nothing to eat. Ask them for food."
		ask.custom_minimum_size = Vector2(0, 38)
		ask.add_theme_font_size_override("font_size", 15)
		ask.pressed.connect(func():
			Money.ask_help(pid)
			_refresh())
		_prov.add_child(ask)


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


## Stage 2.44: is one to go ashore for ships and guns here?
## Whether ships, armour, sails and guns are bought of the masters themselves, ashore. (Stage 2.49: a fishing village has neither shipyard nor gunfoundry; what is to be had there stays on this screen.)
static func in_person(pid: String) -> bool: return Game.has_town(pid) and World.port_by_id(pid).get("kind", "") != "village"


func _build_ship_rows(port: Dictionary) -> void: _ships.build(port)
func _select(id: String) -> void: _ships.select(id)


# (what the founder does, for whoever asked it of this screen before he had a counter of his own)
func old_guns() -> Array: return _founder.old_guns()
func buy_old(i: int) -> bool: return _founder.buy_old(i)
func mend_guns(id: String, slot := -1) -> bool: return _founder.mend_guns(id, slot)
func buy_shot(id: String, n: int) -> bool: return _founder.buy_shot(id, n)
func buy_guns(k: String, n: int) -> bool: return _founder.buy_guns(k, n)
func sell_guns(id: String) -> bool: return _founder.sell_guns(id)
