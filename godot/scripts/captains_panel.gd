extends CanvasLayer
## Stage 2.39: the captains of the other ships ("Captains" in port, or from the Fleet screen): who can be signed on here, and to which ship; who serves already, what he is about, and in port the
## orders he may be given: to go trading by himself, or after corsairs. The rules are Captains'.

const INK := UIKit.INK
const NAVY := UIKit.NAVY
const GOLD := UIKit.GOLD
const RED := Color(0.62, 0.16, 0.1)
const GREEN := Color(0.15, 0.42, 0.18)

var port: Callable                      # -> the port we lie in, or {}
var _box: VBoxContainer
var _foot: Label
var _said: Label
var _plan := {}                         # uid -> {task, days, stake, haunt, meet}: orders being made out
var _open := -1
var _faces := Sitters.new()               # Stage 2.41


func _ready() -> void:
	add_to_group("modal_ui")
	add_child(_faces)
	layer = 9
	visible = false
	UIKit.dim(self, 0.45)
	var p := UIKit.panel(1060.0)
	add_child(p)
	var v := UIKit.vbox(p, 8)
	var head := HBoxContainer.new()
	v.add_child(head)
	UIKit.label(head, "Captains of your ships", 26, NAVY).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.button(head, "Close  (Esc)", close, 36.0)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 520)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_box = UIKit.vbox(sc, 8)
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_said = UIKit.label(v, "", 14, GREEN)
	_foot = UIKit.label(v, "", 14, GOLD)
	Fleet.changed.connect(func(): if visible: refresh.call_deferred())


func open() -> void:
	visible = true
	_said.text = ""
	refresh()


func close() -> void:
	visible = false


func _here() -> Dictionary: return port.call() if port.is_valid() else {}


func refresh() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	var here := _here()
	UIKit.label(_box, "In your service", 18, NAVY)
	if Fleet.ships.is_empty(): _text(_box, "You have no ships besides your flagship. A captain with a ship of his own can join you, or take a prize (B), or have a ship built.", 14, GOLD)
	for s: Dictionary in Fleet.ships: if s.state != "sinking": _ship(s, here)
	_box.add_child(HSeparator.new())
	if here.is_empty(): _text(_box, "Captains are signed on, paid off and given orders in port.", 15, GOLD)
	else:
		var who := Captains.market(here, Game.day)
		UIKit.label(_box, "To be had in %s" % here.name if not who.is_empty() else "Nobody in %s is looking for a ship to command." % here.name, 18, NAVY)
		for c: Dictionary in who: _offer(c)
	_foot.text = "%d ducats   ·   captains' pay: %d a day   ·   ships besides the flagship: %d of %d%s" % [Game.gold, Captains.wages(), Fleet.ships.size(), Renown.fleet_limit(),
		"  (one more at %d fame)" % int(Renown.next_ship_at()) if Renown.next_ship_at() > 0.0 else ""]


func _text(parent: Node, s: String, size: int, col: Color) -> Label:
	var l := UIKit.label(parent, s, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _row(parent: Node) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 10)
	parent.add_child(r)
	return r


func _btn(parent: Node, text: String, cb: Callable, off := false, tip := "") -> Button:
	var b := UIKit.button(parent, text, cb, 30.0)
	b.add_theme_font_size_override("font_size", 14)
	b.disabled = off
	b.tooltip_text = tip
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


static func skills(c: Dictionary) -> String:
	var st := func(n: int) -> String: return "★".repeat(n) + "☆".repeat(5 - n)
	return "sailing %s   trading %s   fighting %s" % [st.call(int(c.nav)), st.call(int(c.trade)), st.call(int(c.gun))]


func _man(parent: Node, c: Dictionary) -> void:
	UIKit.label(parent, "%s   (%s)" % [c.name, Merchants.NATION_ADJ.get(c.nation, c.nation)], 16, NAVY)
	UIKit.label(parent, skills(c), 14, INK)


func _ship(s: Dictionary, here: Dictionary) -> void:
	var row := _row(_box)
	var pic := TextureRect.new()
	pic.texture = preload("res://scripts/port_screen.gd").ship_picture(s.type, true)
	pic.custom_minimum_size = Vector2(90, 56)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(pic)
	if s.has("captain"): _faces.picture(row, s.captain)
	var v := UIKit.vbox(row, 1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var line := "%s   ·   hull %d%%   ·   hands %d" % [s.name, roundi(100.0 * float(s.hp) / maxf(1.0, float(s.max_hp))), CrewTypes.count(s.mix)]
	if not s.has("captain"):
		UIKit.label(v, line, 15, INK)
		_text(v, "No captain: she follows the flagship, but sails and fights the worse for it, and can't be sent anywhere.", 13, RED)
		return
	var c: Dictionary = s.captain
	_man(v, c)
	_text(v, "%s%s   ·   %s" % [line, "  (%s own)" % Captains.his(c) if s.has("owned") else "", Captains.doing(s)], 14, GREEN if s.has("away") else INK)
	if s.has("away"):
		if not s.away.done and not Captains.time_up(s.away): _btn(row, "Call back", func(): Captains.recall(s), false, "%s finishes the passage under way, then makes for %s." % [Captains.She(c), World.port_by_id(s.away.port).name])
		if not here.is_empty() and s.away.port != here.id: _btn(row, "To meet you here", func(): Captains.recall(s, here.id), false, "Word is sent to come to %s." % here.name)
		return
	if here.is_empty(): return
	var uid := int(s.uid)
	_btn(row, "Orders…", func():
		_open = -1 if _open == uid else uid
		refresh())
	_btn(row, "Pay off", func(): Captains.dismiss(s), false, "%s goes, and the ship too." % Captains.She(c) if s.has("owned") else "%s goes; the ship stays." % Captains.She(c))
	if _open == uid: _orders(s, here)


func _orders(s: Dictionary, here: Dictionary) -> void:
	var uid := int(s.uid)
	var haunts := Captains.haunts(here)
	if not _plan.has(uid): _plan[uid] = {"task": "trade", "days": Captains.TERMS[0], "stake": 0, "haunt": 0, "meet": here.id, "limit": Captains.LIMITS[1], "lose": 0}
	var P: Dictionary = _plan[uid]
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 100)
	_box.add_child(m)
	var v := UIKit.vbox(m, 6)
	var r := _row(v)
	_pick(r, "%s is to" % Captains.She(s.captain), ["go trading alone", "hunt corsairs"], ["trade", "hunt"], P, "task", 180)
	_pick(r, "for", Captains.TERMS.map(func(d: int) -> String: return "%d days at sea" % d if d > 0 else "as long as it goes"), Captains.TERMS, P, "days", 170)
	var r2 := _row(v)
	var why := Captains.why_not(s, P.task)
	var cost := 0
	if P.task == "trade":
		var sums: Array = [0, 300, 1000, 3000, 8000].filter(func(n: int) -> bool: return n == 0 or n <= Game.gold)
		_pick(r2, "with", sums.map(func(n: int) -> String: return "%d ducats" % n if n > 0 else "only what is in her hold"), sums, P, "stake", 210)
		cost = int(P.stake)
		if cost == 0 and not (s.cargo as Dictionary).keys().any(func(g: String) -> bool: return not Economy.is_supply(g)) and why == "": why = "There is nothing to trade with."
	else:
		cost = Captains.outfit(s, int(P.days) if int(P.days) > 0 else Captains.FED)
		if haunts.is_empty(): why = "No corsairs are known of within reach."
		else: _pick(r2, "off", haunts.map(func(h: Array) -> String: return "%s  (%d km)" % [h[0], roundi(h[2] / 1000.0)]), range(haunts.size()), P, "haunt", 260)
	var meets: Array = [here]
	for p: Dictionary in World.ports: if p.id != here.id and Game.knows(p.id) and p.get("kind", "") != "village" and Merchants.same_sea(here, p) and Captains.near(here, p): meets.append(p)
	_pick(r2, "and wait for you in", meets.map(func(p: Dictionary) -> String: return p.name), meets.map(func(p: Dictionary) -> String: return p.id), P, "meet", 190)
	# (Stage 2.68: how much may be lost)
	var r2b := _row(v)
	_pick(r2b, "%s makes for the nearest port with" % Captains.She(s.captain), Captains.LIMITS.map(func(x: float) -> String: return "%d%% of hull or hands lost" % roundi(x * 100.0) if x > 0.0 else "what losses %s thinks fit" % Captains.she(s.captain)), Captains.LIMITS, P, "limit", 230)
	if P.task == "trade":
		var worth := float(P.stake)
		for g: String in s.cargo: if not Economy.is_supply(g) and g != "trophy": worth += float(s.cargo[g]) * float(Skills.basis.get(g, Economy.goods[g].base))
		var most: Array = [0] + [0.1, 0.25, 0.5].map(func(x: float) -> int: return int(worth * x / 10.0) * 10).filter(func(n: int) -> bool: return n >= 20)
		if not int(P.lose) in most: P.lose = 0
		_pick(r2b, "and gives it up after losing", most.map(func(n: int) -> String: return "%d ducats" % n if n > 0 else "all of it"), most, P, "lose", 150)
	_text(v, {"trade": "%s buys and sells at each port's own prices, less dues and brokers; a better trader makes more of it. %d%% of the profit is %s own. The goods in the hold go along to be sold. With no term set, what is made is sent to you by letter of exchange every ten days or so." % [Captains.She(s.captain), roundi(Captains.CUT * 100.0), Captains.his(s.captain)],
		"hunt": "%s cruises off the haunt, goes for corsairs that look beatable, and sells what is taken, trophies too, in the nearest port whenever the hold is full. Bread and water for the cruise: %d ducats." % [Captains.She(s.captain), cost]}[P.task], 13, Color(INK, 0.75))
	var r3 := _row(v)
	_btn(r3, "Send %s" % Captains.her(s.captain), func():
		if Captains.send(s, P.task, int(P.days), P.meet, int(P.stake), haunts[int(P.haunt)] if P.task == "hunt" else [], float(P.limit), int(P.lose) if P.task == "trade" else 0):
			_said.text = "%s weighs anchor. You will find %s in %s afterwards." % [s.captain.name, Captains.her(s.captain), World.port_by_id(P.meet).name]
			_open = -1
			_plan.erase(uid), why != "" or Game.gold < cost)
	if why != "" or Game.gold < cost: UIKit.label(r3, why if why != "" else "You haven't the money.", 14, RED)


func _pick(parent: Node, before: String, names: Array, values: Array, P: Dictionary, key: String, w: int) -> void:
	UIKit.label(parent, before, 15, INK)
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(w, 30)
	for n: String in names: o.add_item(n)
	var at := values.find(P[key])
	if at < 0:
		at = 0
		P[key] = values[0]
	o.select(at)
	o.item_selected.connect(func(i: int):
		P[key] = values[i]
		refresh.call_deferred())
	parent.add_child(o)


func _offer(c: Dictionary) -> void:
	var row := _row(_box)
	_faces.picture(row, c, Vector2(78, 93))
	var v := UIKit.vbox(row, 1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_man(v, c)
	_text(v, String(c.bio), 13, Color(INK, 0.75))
	UIKit.label(row, "%d a day" % int(c.wage), 14, INK).custom_minimum_size.x = 70
	var bare: Array = Fleet.ships.filter(func(s: Dictionary) -> bool: return not s.has("captain") and s.state != "sinking")
	for s: Dictionary in bare:
		_btn(row, "Give %s the %s  —  %d" % [Captains.her(c), String(s.name).to_lower() if s.get("given", "") == "" else s.name, int(c.fee)], func(): _hire(Captains.hire(c, s), c), Game.gold < int(c.fee))
	var own := Captains.own_ship(c)
	if not own.is_empty():
		var full := Fleet.ships.size() >= Renown.fleet_limit()
		var sum := int(c.fee) + int(own[1])
		_btn(row, "With %s %s  —  %d" % [Captains.his(c), String(World.ships[own[0]].name).to_lower(), sum], func(): _hire(Captains.hire_with_ship(c), c), full or Game.gold < sum,
			"No more ships will follow you until your name is better known." if full else "The ship stays %s own: if you part, she goes too." % Captains.his(c))
	elif bare.is_empty(): UIKit.label(row, "%d ducats, and wants a ship" % int(c.fee), 14, GOLD)


func _hire(ok: bool, c: Dictionary) -> void:
	if ok: _said.text = "%s is in your service." % c.name
	refresh()
