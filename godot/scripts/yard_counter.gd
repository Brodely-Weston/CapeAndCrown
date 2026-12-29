class_name YardCounter
extends VBoxContainer
## Stage 2.44: armour and sails in a shipyard's store (ShipOutfit): what lies there this week, and what he has himself that the yard would buy. On the port screen's tab, or in the yard itself.

signal fit                       # to the ship's components

const INK := UIKit.INK
const NAVY := UIKit.NAVY
const GOLD := UIKit.GOLD
const RED := Color(0.62, 0.16, 0.1)
const GREEN := Color(0.15, 0.42, 0.18)
const SHADE := {"worn": Color(0.52, 0.36, 0.2), "used": Color(0.36, 0.36, 0.34), "sound": Color(0.15, 0.42, 0.18), "fine": Color(0.62, 0.42, 0.02)}
const WORD := {"worn": "poor", "used": "fair", "sound": "good", "fine": "excellent"}

var port := {}
var share := 1.0                  # of the price (Stage 2.55: Friends.share)
var _stage: ShipStage              # Stage 2.46: his own ship, turning, with what he is looking at put on her
var _under: Label
var _list: VBoxContainer
var _look := ""
var _held: VBoxContainer


func _init() -> void:
	add_theme_constant_override("separation", 6)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(h)
	var side := Control.new()                    # (it stays before one's eyes however far down the list he is: _process)
	side.custom_minimum_size = Vector2(320, 390)
	h.add_child(side)
	_held = UIKit.vbox(side, 4)
	_held.custom_minimum_size.x = 320.0
	_stage = ShipStage.new(Vector2i(320, 250))
	_held.add_child(_stage)
	_under = _wrap(UIKit.label(_held, "", 15, NAVY))
	_wrap(UIKit.label(_held, "Point at a piece, or click its picture, to see it on her.", 13, INK))
	_list = UIKit.vbox(h, 6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	visibility_changed.connect(func(): if is_visible_in_tree() and _list.get_child_count() > 0: look(_look))


func _process(_delta: float) -> void:
	var sc := get_parent() as ScrollContainer
	if sc and is_visible_in_tree(): _held.position.y = clampf(-position.y, 0.0, maxf(0.0, size.y - _held.size.y))


## His ship as she is; or with this piece on her besides.
func look(id: String) -> void:
	_look = id
	var f := {"armor": (ShipFittings.of(-1).armor as Array).duplicate(), "sail": (ShipFittings.of(-1).sail as Array).duplicate()}
	var c := ShipOutfit.component(id)
	var name := String(World.ships[Game.ship_type].name).to_lower()
	var said := "Your %s as she is." % name
	if not c.is_empty():
		var what := id.get_slice(":", 1)
		f[c.kind] = (f[c.kind] as Array).filter(func(o: String) -> bool: return o.get_slice(":", 1) != what)          # (the one he looks at, not one like it that she has)
		f[c.kind].append(id)
		said = "Your %s with this on her: %s." % [name, String(c.name).left(1).to_lower() + String(c.name).substr(1)]
		if (ShipFittings.of(-1)[c.kind] as Array).is_empty(): said += " But she has no slot for %s." % {"armor": "armour", "sail": "sails"}[c.kind]
	_under.text = said
	if is_visible_in_tree(): _stage.show_ship(Game.ship_type, Game.ship_build, f, c.get("kind", "") == "armor")


func refresh() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	if not ShipOutfit.component(_look).is_empty() and not (_look in ShipOutfit.stock(port) or int(Game.components.get(_look, 0)) > 0): _look = ""
	look(_look)
	var f := ShipFittings.of(-1)
	var top := HBoxContainer.new()
	_list.add_child(top)
	var free := func(k: String) -> String: return "%d of %d %s slots free" % [(f[k] as Array).count(""), (f[k] as Array).size(), {"armor": "armour", "sail": "sail"}[k]] if not (f[k] as Array).is_empty() else "no %s slot" % {"armor": "armour", "sail": "sail"}[k]
	var l := _wrap(UIKit.label(top, "Your %s has %s, %s. What you buy goes into a free slot if there is one, otherwise into your stores." % [String(World.ships[Game.ship_type].name).to_lower(), free.call("armor"), free.call("sail")], 14, INK))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b := UIKit.button(top, "Ship components…", func(): fit.emit(), 30.0)
	b.add_theme_font_size_override("font_size", 14)
	if not ShipOutfit.yard(port):
		UIKit.label(_list, "There is no shipyard here.", 15, GOLD)
	else:
		var s := ShipOutfit.stock(port)
		var left := int(ShipOutfit.data().days) - Game.day % int(ShipOutfit.data().days)
		UIKit.label(_list, "In the yard's store" + ("   (something else in %s)" % ("a day" if left == 1 else "%d days" % left)), 16, NAVY)
		if s.count("") == s.size(): _wrap(UIKit.label(_list, "You have bought everything there was.", 14, INK))
		for k: String in ["armor", "sail"]:
			for i in s.size():
				if s[i] != "" and ShipOutfit.component(s[i]).kind == k: _row(s[i], "Buy for %d" % roundi(ShipOutfit.price(s[i]) * share), _buy.bind(i), Game.gold < ShipOutfit.price(s[i]))
	var mine: Array = Game.components.keys().filter(func(id: String) -> bool: return not ShipOutfit.component(id).is_empty())
	if not mine.is_empty():
		UIKit.label(_list, "In your stores", 16, NAVY)
		for id: String in mine: _row(id, "Sell for %d" % ShipOutfit.worth(id), _sell.bind(id), not ShipOutfit.yard(port), int(Game.components[id]))


func _wrap(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(200, 0)
	return l


func _row(id: String, text: String, cb: Callable, off: bool, n := 1) -> void:
	var c := ShipOutfit.component(id)
	var st := ShipOutfit.state_of(id)
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.99, 0.95, 0.84) if st != "fine" else Color(1.0, 0.93, 0.70)
	sb.border_color = SHADE[st]
	sb.border_width_left = 6
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(7)
	p.add_theme_stylebox_override("panel", sb)
	_list.add_child(p)
	p.mouse_entered.connect(func(): if _look != id: look(id))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(h)
	var pic := TextureButton.new()
	pic.texture_normal = Guns.component_icon(id)
	pic.ignore_texture_size = true
	pic.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(112, 77)
	pic.tooltip_text = "See it on your ship"
	pic.mouse_filter = Control.MOUSE_FILTER_PASS
	pic.pressed.connect(func(): look(id))
	h.add_child(pic)
	var v := UIKit.vbox(h, 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.label(v, "%s%s" % [c.name, "   ×%d" % n if n > 1 else ""], 17, NAVY)
	UIKit.label(v, "%s   ·   condition: %s   ·   %s" % [{"armor": "Armour", "sail": "Sail"}[c.kind], WORD[st], ShipFittings.effects_text(c.effects)], 13, SHADE[st])
	_wrap(UIKit.label(v, c.blurb, 13, INK))
	var b := UIKit.button(h, text, cb, 34.0)
	b.add_theme_font_size_override("font_size", 15)
	b.custom_minimum_size.x = 112.0
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = off


func _buy(i: int) -> void:
	var was := Game.gold
	if ShipOutfit.buy(port, i) and share < 1.0:
		var full := was - Game.gold
		Game.gold += full - roundi(full * share)
		Economy.player_money_changed.emit()
	refresh()


func _sell(id: String) -> void:
	ShipOutfit.sell(port, id)
	refresh()
