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
	add_child(row)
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
	add_child(row)
	_pic(row, Guns.picture(k), Vector2(96, 72))
	var pic := row.get_child(-1) as TextureRect
	_words(row, String(g.name) + ("   (%s)" % g.native if g.native != "" else ""), [[Guns.figures(k), GREEN], ["Fires %s." % Guns.takes(k), GOLD], [g.blurb, INK], ["", NAVY]])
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
	_button(row, "Buy for %d" % Guns.price(id), func(): buy_old(i), Game.gold < Guns.price(id)).size_flags_vertical = Control.SIZE_SHRINK_CENTER


## A set aboard that could be made as new again.
func _mend_row(slot: int, id: String) -> void:
	var k: String = Guns.parts(id)[0]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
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
	refresh()


func buy_old(i: int) -> bool:
	var old := old_guns()
	if i >= old.size() or old[i] == "" or Game.gold < Guns.price(old[i]): return false
	var month := Game.day / 30
	var had: Array = Game.old_guns.get(String(port.id), [-1, []])
	Game.old_guns[String(port.id)] = [month, (had[1] if int(had[0]) == month else []) + [i]]
	_have(old[i], Guns.price(old[i]))
	return true


## One set made as new: out of the stores (slot < 0), or in a slot of the ship he is in.
func mend_guns(id: String, slot := -1) -> bool:
	var cost := Guns.mend_cost(id)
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
	var cost := n * int(Guns.shot(id).price)
	if Game.gold < cost or not id in Guns.shot_at(port): return false
	Game.gold -= cost
	Game.shot[id] = int(Game.shot.get(id, 0)) + n
	Economy.player_money_changed.emit()
	refresh()
	return true


## Into the fleet's stores; and straight into an empty slot of the ship he is in, if they go there.
func buy_guns(k: String, n: int) -> bool:
	var id := Guns.set_id(k, n)
	if Guns.gun(k).is_empty() or Game.gold < Guns.price(id) or not Guns.base(k) in Guns.sold_at(port): return false
	if Guns.state(k) != "pristine" or not Guns.metal(k) in Guns.metals_at(port, k): return false
	_have(id, Guns.price(id))
	return true


func sell_guns(id: String) -> bool:
	if int(Game.components.get(id, 0)) <= 0 or Guns.sold_at(port).is_empty(): return false
	ShipFittings.store(id, -1)
	Game.gold += Guns.worth(id)
	Economy.player_money_changed.emit()
	refresh()
	return true
