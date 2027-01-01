class_name GunCounter
extends VBoxContainer
## The gunfounder's wares (Stage 1.93; till 2.44 a part of scripts/port_screen.gd): guns new and old, their shot, and what he makes as new again. On the port screen's tab, and across his own
## counter in a town one can walk in (scripts/yard_panel.gd).

signal fit                       # to the ship's components

const INK := Color(0.17, 0.12, 0.07)
const NAVY := Color(0.09, 0.2, 0.32)
const GOLD := Color(0.6, 0.45, 0.15)
const GREEN := Color(0.15, 0.42, 0.18)
const RED := Color(0.62, 0.16, 0.1)

var port := {}
var side: VBoxContainer          # Stage 2.53: where the ship he commands is shown beside the wares (null: above them)
var slot := -1                   # the slot of hers he has chosen: what he buys goes there
var word := ""                   # what became of the last thing he bought


## What he asks of this captain (Stage 2.55: less, of a friend).
var share := 1.0
func _cost(id: String) -> int: return roundi(Guns.price(id) * share)
func _mend(id: String) -> int: return roundi(Guns.mend_cost(id) * share)
func _shot(id: String, n: int) -> int: return maxi(1, roundi(n * int(Guns.shot(id).price) * share))


func _init() -> void:
	add_theme_constant_override("separation", 6)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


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


# ------------------------------------------------------------------ guns and shot (Stage 1.93)
func refresh() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var sold := Guns.sold_at(port)
	var room := Guns.room(Game.ship_type)
	var have := Guns.count(ShipFittings.of(-1))
	var slots := ShipFittings.slots(Game.ship_type, "cannon")
	if slot >= (ShipFittings.of(-1).cannon as Array).size(): slot = -1
	if side:
		for c in side.get_children():
			side.remove_child(c)
			c.queue_free()
		_rack(side, 2)
	else: _rack(self, 5)
	var top := HBoxContainer.new()
	add_child(top)
	var l := _label(top, 14, INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = ("Your %s has %d cannon slot%s and may carry %d guns in them all together; she has %d. Guns are sold in sets of 2 to 16, one set to a slot." % [String(World.ships[Game.ship_type].name).to_lower(), slots, "" if slots == 1 else "s", room, have]) if room > 0 else "Your %s was not built to carry guns." % String(World.ships[Game.ship_type].name).to_lower()
	_button(top, "Fit them…", func(): fit.emit())
	if sold.is_empty():
		_label(self, 15, GOLD).text = "Nobody casts guns here."
	else:
		_label(self, 16, NAVY).text = "Shot"
		for id: String in Guns.shot_at(port): _shot_row(id)
		_label(self, 16, NAVY).text = "New guns"
		for k: String in sold: _gun_row(k, room)
		var tried := Guns.later_at(port)
		if not tried.is_empty():                             # (Stage 2.81: shut until they are asked for: there are many)
			_label(self, 16, NAVY).text = "Guns of a later day"
			var w := _label(self, 13, INK)
			w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			w.text = "%d kinds that came after 1502, free while they are tried, and at Lisbon only. Ships of 1502 can't mount them: take a galleass or the Santísima Trinidad for these." % tried.size()
			_button(self, "Hide them" if _late else "Show them", func(): _late = not _late; refresh()).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			if _late:
				for k: String in tried: _gun_row(k, room)
		var old := old_guns()
		if not old.is_empty():
			_label(self, 16, NAVY).text = "Old guns in the yard"
			for i in old.size():
				if old[i] != "": _old_row(i, old[i])
		var aboard: Array = ShipFittings.of(-1).cannon
		if aboard.any(func(id: String) -> bool: return id != "" and Guns.state(Guns.parts(id)[0]) != "pristine"):
			_label(self, 16, NAVY).text = "Aboard, and the worse for wear"
			for i in aboard.size():
				if aboard[i] != "" and Guns.state(Guns.parts(aboard[i])[0]) != "pristine": _mend_row(i, aboard[i])
	var mine: Array = Game.components.keys().filter(func(id: String) -> bool: return Guns.parts(id)[1] > 0)
	if not mine.is_empty():
		_label(self, 16, NAVY).text = "In your stores"
		for id: String in mine:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			add_child(row)
			_pic(row, Guns.component_icon(id), Vector2(60, 40))
			var n := _label(row, 14, INK)
			n.text = "%s   (%d set%s)" % [ShipFittings.component(id).name, int(Game.components[id]), "" if int(Game.components[id]) == 1 else "s"]
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if not sold.is_empty() and Guns.state(Guns.parts(id)[0]) != "pristine": _button(row, "Restore for %d" % _mend(id), func(): mend_guns(id), Game.gold < _mend(id))
			if room > 0:
				var to := _slot_for(id)
				_button(row, "Put aboard" if to >= 0 else _short(_why_not_aboard(id)), func(): put_aboard(id), to < 0, "Into %s slot %d of the %s." % ["the chosen" if to == slot else "empty", to + 1, String(Game.ship_name) if Game.ship_name != "" else "ship"] if to >= 0 else _why_not_aboard(id))
			if not sold.is_empty(): _button(row, "Sell for %d" % Guns.worth(id) if not Guns.later(Guns.parts(id)[0]) else "Give back", func(): sell_guns(id))


# ------------------------------------------------------------------ Stage 2.53: his ship, while he buys
## Her cannon slots as tiles, what shot she has, and where the next thing bought will go.
func _rack(parent: Control, columns: int) -> void:
	var type: String = Game.ship_type
	var f := ShipFittings.of(-1)
	var room := Guns.room(type)
	_label(parent, 16, NAVY).text = "%s (%s)" % [Game.ship_name, World.ships[type].name] if Game.ship_name != "" else "Your %s" % String(World.ships[type].name).to_lower()
	if room == 0:
		_label(parent, 13, INK).text = "She was not built to carry guns."
		return
	var a: Array = f.cannon
	_label(parent, 13, GOLD).text = "%d of %d guns  ·  %d of %d slots" % [Guns.count(f), room, a.size() - a.count(""), a.size()]
	_label(parent, 13, GOLD).text = "%.1f of %.1f t of guns  ·  none above %s" % [Guns.weight(f), Guns.burden(type), Guns.heavy(Guns.stoutest(type))]
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 5)
	parent.add_child(g)
	var empty: int = a.find("")
	for n in a.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(134, 50)
		b.clip_text = true
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.toggle_mode = true
		b.button_pressed = n == slot
		b.add_theme_font_size_override("font_size", 12)
		b.text = String(ShipFittings.component(a[n]).name) if a[n] != "" else ("empty: next" if slot < 0 and n == empty else "empty")
		var pic := Guns.component_icon(a[n]) if a[n] != "" else null
		if pic:
			b.icon = pic
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", 42)
		b.tooltip_text = preload("res://scripts/fittings_panel.gd")._describe(a[n]) if a[n] != "" else "An empty cannon slot."
		preload("res://scripts/fittings_panel.gd")._dress(b, a[n] != "", n == slot)
		b.pressed.connect(func(): slot = -1 if slot == n else n; word = ""; refresh())
		g.add_child(b)
	var l := _label(parent, 13, INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 270.0
	var why := ShipFittings.why_not(-1)
	l.text = why if why != "" else "The next guns you buy go into slot %d%s." % [slot + 1, ", and what is in it into your stores" if a[slot] != "" else ""] if slot >= 0 else ("The next guns you buy go into slot %d. Choose another if you like." % (empty + 1) if empty >= 0 else "Every slot is full. Choose one to change what is in it; else what you buy goes into your stores.")
	if slot >= 0 and a[slot] != "" and why == "": _button(parent, "Take out the %s" % String(ShipFittings.component(a[slot]).name).to_lower(), func(): ShipFittings.unfit(-1, "cannon", slot); refresh())
	var shot: Array = Guns.shots().filter(func(id: String) -> bool: return int(Game.shot.get(id, 0)) > 0)
	var s := _label(parent, 13, NAVY)
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s.custom_minimum_size.x = 270.0
	s.text = "Shot aboard: " + (", ".join(shot.map(func(id: String) -> String: return "%d %s" % [int(Game.shot[id]), String(Guns.shot(id).name).to_lower()])) if not shot.is_empty() else "none")
	if word != "":
		var w := _label(parent, 13, GREEN)
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		w.custom_minimum_size.x = 270.0
		w.text = word


## Where that set would go: the slot he has chosen, or the first empty one (-1: nowhere).
func _slot_for(id: String) -> int:
	if ShipFittings.why_not(-1) != "": return -1
	var to: int = slot if slot >= 0 else (ShipFittings.of(-1).cannon as Array).find("")
	return to if to >= 0 and ShipFittings.cant_mount(-1, to, id) == "" else -1


## Stage 2.81: what keeps it ashore, in words.
func _why_not_aboard(id: String) -> String:
	if Guns.room(Game.ship_type) == 0: return "She was not built to carry guns."
	if ShipFittings.why_not(-1) != "": return ShipFittings.why_not(-1)
	var to: int = slot if slot >= 0 else (ShipFittings.of(-1).cannon as Array).find("")
	var no := Guns.unfit(Game.ship_type, Guns.parts(id)[0])
	if no != "": return no
	return "No slot of hers is empty." if to < 0 else ShipFittings.cant_mount(-1, to, id)


static func _short(no: String) -> String:
	return "Too heavy" if "heavy" in no else ("Too late" if "later day" in no else ("Gone out of use" if "gone out" in no else "No room aboard"))


func put_aboard(id: String) -> bool:
	var to := _slot_for(id)
	if to < 0 or not ShipFittings.fit(-1, "cannon", to, id): return false
	word = "%s: aboard, in slot %d." % [ShipFittings.component(id).name, to + 1]
	slot = -1
	refresh()
	return true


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
	add_child(row)
	_pic(row, Guns.icon("shot_" + id), Vector2(56, 48))
	_words(row, s.name, [[_sentence(Guns.shot_figures(id)), GREEN], [s.blurb, INK]])
	var side := VBoxContainer.new()
	row.add_child(side)
	_label(side, 12, INK).text = "you have %d" % int(Game.shot.get(id, 0))
	var buys := HBoxContainer.new()
	side.add_child(buys)
	for n: int in [20, 100]: _button(buys, "%d for %d" % [n, _shot(id, n)], func(): buy_shot(id, n), Game.gold < _shot(id, n))


## Remembered between one look and the next: how big a set he has chosen of each gun.
var _sizes := {}
var _metal_of := {}              # (Stage 2.18) and in which metal
var _late := false               # (Stage 2.81) are the guns of a later day shown?

func _gun_row(k: String, room: int) -> void:
	var g := Guns.gun(k)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	_pic(row, Guns.picture(k), Vector2(96, 72))
	var pic := row.get_child(-1) as TextureRect
	_words(row, String(g.name) + ("   (%s)" % g.native if g.native != "" else ""), [[Guns.figures(k), GREEN], ["Fires %s." % Guns.takes(k), GOLD], [g.blurb, INK], ["", NAVY], [Guns.unfit(Game.ship_type, k) if room > 0 else "", RED]])
	(row.get_child(-1).get_child(-1) as Label).visible = (row.get_child(-1).get_child(-1) as Label).text != ""
	var words := row.get_child(-1).get_children()
	var side := VBoxContainer.new()
	row.add_child(side)
	var cast := OptionButton.new()                       # what it is to be made of
	cast.custom_minimum_size = Vector2(150, 0)
	cast.add_theme_font_size_override("font_size", 13)
	var metals := Guns.metals_at(port, k)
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
		b.text = "Buy for %d" % _cost(Guns.set_id(made, n)) if not Guns.later(k) else "Take them (free)"
		(words[1] as Label).tooltip_text = "%d of them: %s" % [n, Guns.heavy(float(Guns.gun(k).kg) * n)]
		b.disabled = Game.gold < _cost(Guns.set_id(made, n))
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
	var out := Guns.old_at(port, month)
	var had: Array = Game.old_guns.get(String(port.id), [-1, []])
	if int(had[0]) == month:
		for i in had[1]: if int(i) < out.size(): out[int(i)] = ""
	return out if out.any(func(id: String) -> bool: return id != "") else []


func _old_row(i: int, id: String) -> void:
	var k: String = Guns.parts(id)[0]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	_pic(row, Guns.component_icon(id), Vector2(96, 72))
	_words(row, ShipFittings.component(id).name, [[Guns.figures(k), GREEN], ["%s: %s.  Fires %s." % [Guns.make_text(k), Guns.make_effects(k), Guns.takes(k)], GOLD], [Guns.data().states[Guns.state(k)].blurb[Guns.plain(k)], INK]])
	_button(row, "Buy for %d" % _cost(id), func(): buy_old(i), Game.gold < _cost(id)).size_flags_vertical = Control.SIZE_SHRINK_CENTER


## A set aboard that could be made as new again.
func _mend_row(slot: int, id: String) -> void:
	var k: String = Guns.parts(id)[0]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	_pic(row, Guns.component_icon(id), Vector2(60, 40))
	_words(row, ShipFittings.component(id).name, [["%s: %s." % [Guns.make_text(k), Guns.make_effects(k)], GOLD]])
	_button(row, "Restore for %d" % _mend(id), func(): mend_guns(id, slot), Game.gold < _mend(id)).size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Paid for, and into the stores; straight into the ship he is in, if they go there: the slot he chose, or an empty one.
func _have(id: String, cost: int) -> void:
	Game.gold -= cost
	ShipFittings.store(id)
	if not put_aboard(id): word = "%s: into your stores. %s" % [ShipFittings.component(id).name, _why_not_aboard(id)]
	Economy.player_money_changed.emit()
	refresh()


func buy_old(i: int) -> bool:
	var old := old_guns()
	if i >= old.size() or old[i] == "" or Game.gold < _cost(old[i]): return false
	var month := Game.day / 30
	var had: Array = Game.old_guns.get(String(port.id), [-1, []])
	Game.old_guns[String(port.id)] = [month, (had[1] if int(had[0]) == month else []) + [i]]
	_have(old[i], _cost(old[i]))
	return true


## One set made as new: out of the stores (slot < 0), or in a slot of the ship he is in.
func mend_guns(id: String, slot := -1) -> bool:
	var cost := _mend(id)
	var aboard: Array = ShipFittings.of(-1).cannon
	if Guns.parts(id)[1] == 0 or cost <= 0 or Game.gold < cost or Guns.sold_at(port).is_empty(): return false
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
	refresh()
	return true


static func _sentence(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1) + "."


func buy_shot(id: String, n: int) -> bool:
	var cost := _shot(id, n)
	if Game.gold < cost or not id in Guns.shot_at(port): return false
	Game.gold -= cost
	Game.shot[id] = int(Game.shot.get(id, 0)) + n
	word = "%d %s: aboard." % [n, String(Guns.shot(id).name).to_lower()]
	Economy.player_money_changed.emit()
	refresh()
	return true


## Into the fleet's stores; and straight into an empty slot of the ship he is in, if they go there.
func buy_guns(k: String, n: int) -> bool:
	var id := Guns.set_id(k, n)
	if Guns.gun(k).is_empty() or Game.gold < _cost(id) or not Guns.base(k) in Guns.sold_at(port) + Guns.later_at(port): return false
	if Guns.state(k) != "pristine" or not Guns.metal(k) in Guns.metals_at(port, k): return false
	_have(id, _cost(id))
	return true


func sell_guns(id: String) -> bool:
	if int(Game.components.get(id, 0)) <= 0 or Guns.sold_at(port).is_empty(): return false
	ShipFittings.store(id, -1)
	Game.gold += Guns.worth(id)
	Economy.player_money_changed.emit()
	refresh()
	return true
