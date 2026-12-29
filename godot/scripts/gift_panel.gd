extends CanvasLayer
## Stage 2.55: what the captain has about him that he could give to somebody, and what there is in the hold that he could open for it. Chosen by a click; `open` calls back with the thing's id
## ("" if he thinks better of it).

const INK := UIKit.INK
const NAVY := UIKit.NAVY
const GOLD := UIKit.GOLD

var _title: Label
var _likes: Label
var _grid: GridContainer
var _hold: HFlowContainer
var _hold_title: Label
var _under: Label
var _then := Callable()
var _who := {}


func _ready() -> void:
	add_to_group("modal_ui")
	layer = 9
	visible = false
	UIKit.dim(self, 0.4)
	var p := UIKit.panel(780.0)
	add_child(p)
	var v := UIKit.vbox(p, 8)
	var head := HBoxContainer.new()
	v.add_child(head)
	var names := UIKit.vbox(head, 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title = UIKit.label(names, "", 24, NAVY)
	_likes = UIKit.label(names, "", 14, GOLD)
	UIKit.button(head, "Nothing after all  (Esc)", func(): _done(""), 36.0).add_theme_font_size_override("font_size", 15)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 330)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_grid = GridContainer.new()
	_grid.columns = 8
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	sc.add_child(_grid)
	_under = UIKit.label(v, "", 15, INK)
	_under.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_under.custom_minimum_size = Vector2(740, 44)
	_hold_title = UIKit.label(v, "Open a lot of the cargo: %d measures of it, to give away" % Friends.LOT, 15, GOLD)
	_hold = HFlowContainer.new()
	_hold.add_theme_constant_override("h_separation", 6)
	_hold.add_theme_constant_override("v_separation", 6)
	v.add_child(_hold)


func open(p: Dictionary, then: Callable) -> void:
	_who = p
	_then = then
	visible = true
	_title.text = "Something for %s" % p.name
	refresh()


func close() -> void:
	if visible: _done("")


func _done(id: String) -> void:
	visible = false
	var f := _then
	_then = Callable()
	if f.is_valid(): f.call(id)


func refresh() -> void:
	for n: Node in [_grid, _hold]:
		for c in n.get_children():
			n.remove_child(c)
			c.queue_free()
	var r := Friends.of(_who)
	var likes: Array = r.get("likes", [])
	_likes.text = "%s   ·   fond of %s" % [Friends.word(float(r.get("pts", 0.0))), Friends._list(likes)] if not likes.is_empty() else "%s   ·   you don't know yet what would please %s" % [Friends.word(float(r.get("pts", 0.0))), "her" if _who.sex in ["W", "G"] else "him"]
	var had := {}
	for st: Dictionary in Inventory.stacks:
		var it := Inventory.item(st.id)
		if had.has(st.id) or (it.get("gift", []) as Array).is_empty(): continue
		had[st.id] = true
		var known: bool = (it.gift as Array).any(func(g: String) -> bool: return g in likes)
		var b: Button = preload("res://scripts/inventory_panel.gd").tile(84.0, Inventory.icon(st.id), known, true)
		b.tooltip_text = "%s  (%d)\n%s" % [it.name, Inventory.count(st.id), it.text]
		b.mouse_entered.connect(func(): _under.text = "%s: for who is fond of %s. %s" % [it.name, Friends._list(it.gift).replace(", ", " or "), it.text])
		b.pressed.connect(_done.bind(st.id))
		_grid.add_child(b)
	_under.text = "Click a thing to give it. A gold frame is something you know would please." if not had.is_empty() else "You have nothing about you that would make a present. The market has small things, a cloth merchant and the money changer finer ones."
	var own: Array = Game.cargo.keys().filter(func(g: String) -> bool: return Friends.GOODS.has(g) and Economy.sellable(g) >= 1)
	_hold_title.visible = not own.is_empty()
	for g: String in own:
		var b := UIKit.button(_hold, "%s  (%d)" % [Economy.good_name(g), Economy.sellable(g)], func():
			Friends.open_lot(g)
			refresh(), 30.0)
		b.add_theme_font_size_override("font_size", 14)
		b.focus_mode = Control.FOCUS_NONE
