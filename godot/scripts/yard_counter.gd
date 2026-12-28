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


func _init() -> void:
	add_theme_constant_override("separation", 6)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func refresh() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var f := ShipFittings.of(-1)
	var top := HBoxContainer.new()
	add_child(top)
	var free := func(k: String) -> String: return "%d of %d %s slots free" % [(f[k] as Array).count(""), (f[k] as Array).size(), {"armor": "armour", "sail": "sail"}[k]] if not (f[k] as Array).is_empty() else "no %s slot" % {"armor": "armour", "sail": "sail"}[k]
	var l := _wrap(UIKit.label(top, "Your %s has %s, %s. What you buy goes into a free slot if there is one, otherwise into your stores." % [String(World.ships[Game.ship_type].name).to_lower(), free.call("armor"), free.call("sail")], 14, INK))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b := UIKit.button(top, "Ship components…", func(): fit.emit(), 30.0)
	b.add_theme_font_size_override("font_size", 14)
	if not ShipOutfit.yard(port):
		UIKit.label(self, "There is no shipyard here.", 15, GOLD)
	else:
		var s := ShipOutfit.stock(port)
		var left := int(ShipOutfit.data().days) - Game.day % int(ShipOutfit.data().days)
		UIKit.label(self, "In the yard's store" + ("   (something else in %s)" % ("a day" if left == 1 else "%d days" % left)), 16, NAVY)
		if s.count("") == s.size(): _wrap(UIKit.label(self, "You have bought everything there was.", 14, INK))
		for k: String in ["armor", "sail"]:
			for i in s.size():
				if s[i] != "" and ShipOutfit.component(s[i]).kind == k: _row(s[i], "Buy for %d" % ShipOutfit.price(s[i]), _buy.bind(i), Game.gold < ShipOutfit.price(s[i]))
	var mine: Array = Game.components.keys().filter(func(id: String) -> bool: return not ShipOutfit.component(id).is_empty())
	if not mine.is_empty():
		UIKit.label(self, "In your stores", 16, NAVY)
		for id: String in mine: _row(id, "Sell for %d" % ShipOutfit.worth(id), _sell.bind(id), not ShipOutfit.yard(port), int(Game.components[id]))


func _wrap(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(300, 0)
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
	add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	var v := UIKit.vbox(h, 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.label(v, "%s%s" % [c.name, "   ×%d" % n if n > 1 else ""], 17, NAVY)
	UIKit.label(v, "%s   ·   condition: %s   ·   %s" % [{"armor": "Armour", "sail": "Sail"}[c.kind], WORD[st], ShipFittings.effects_text(c.effects)], 13, SHADE[st])
	_wrap(UIKit.label(v, c.blurb, 13, INK))
	var b := UIKit.button(h, text, cb, 34.0)
	b.add_theme_font_size_override("font_size", 15)
	b.custom_minimum_size.x = 130.0
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = off


func _buy(i: int) -> void:
	ShipOutfit.buy(port, i)
	refresh()


func _sell(id: String) -> void:
	ShipOutfit.sell(port, id)
	refresh()
