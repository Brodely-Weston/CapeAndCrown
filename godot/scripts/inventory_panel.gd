extends CanvasLayer
## Stage 1.89: the captain's belongings (P). On the left himself, as he is dressed, how he is, and a picture of each thing he has on; in the
## middle the places his things lie in, all or a kind at a time (there is another row when they are full: scripts/inventory.gd); on the
## right whatever is picked out, what it does, and what can be done with it.

signal open_journal
signal open_clothes

const INK := UIKit.INK
const NAVY := UIKit.NAVY
const GOLD := UIKit.GOLD
const RED := Color(0.62, 0.16, 0.1)
const GREEN := Color(0.15, 0.42, 0.18)
const SIDE := 82.0
const PURSE := -2                # picked out: his own ducats, which lie before everything else

var _title: Label
var _pages: Array = []
var _cols: HBoxContainer
var _people: PeoplePage          # Stage 2.55
var _purse: Label
var _view: CaptainView
var _wear: GridContainer
var _tabs: HBoxContainer
var _grid: GridContainer
var _scroll: ScrollContainer
var _foot: Label
var _big: TextureRect
var _coin: CoinStage             # Stage 2.86: a piece of money, in the round
var _name: Label
var _text: Label
var _does: Label
var _said: Label
var _acts: VBoxContainer
var _cat := ""
var _pick := -1                 # the stack picked out
var _slot := ""                 # or the garment
var _sure := false


func _ready() -> void:
	add_to_group("modal_ui")
	layer = 8
	visible = false
	UIKit.dim(self, 0.45)
	var p := UIKit.panel(1230.0)
	add_child(p)
	var v := UIKit.vbox(p, 8)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	v.add_child(head)
	_title = UIKit.label(head, "The captain's belongings", 26, NAVY)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in 2:                                                # (Stage 2.55: and the people he knows)
		var b := UIKit.button(head, ["Belongings", "Social"][i], func(): turn_to(i == 1), 36.0)
		b.add_theme_font_size_override("font_size", 16)
		b.add_theme_color_override("font_disabled_color", Color(1.0, 0.86, 0.45))
		b.focus_mode = Control.FOCUS_NONE
		_pages.append(b)
	_purse = UIKit.label(head, "", 16, GOLD)
	for b: Array in [["Journal  (J)", func(): open_journal.emit()], ["Close  (P)", close]]: UIKit.button(head, b[0], b[1], 36.0).add_theme_font_size_override("font_size", 16)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 20)
	v.add_child(cols)
	_cols = cols
	_people = PeoplePage.new()
	_people.visible = false
	v.add_child(_people)
	# himself
	var me := UIKit.vbox(cols, 6)
	_view = CaptainView.new(Vector2(292, 312))
	me.add_child(_view)
	me.add_child(ConditionBars.new())
	UIKit.label(me, "What he has on", 15, GOLD)
	_wear = GridContainer.new()
	_wear.columns = 4
	_wear.add_theme_constant_override("h_separation", 6)
	_wear.add_theme_constant_override("v_separation", 6)
	me.add_child(_wear)
	# his things
	var mid := UIKit.vbox(cols, 6)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 4)
	mid.add_child(_tabs)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(Inventory.ROW * (SIDE + 6.0) + 10.0, 5.0 * (SIDE + 6.0) + 40.0)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mid.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = Inventory.ROW
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	_scroll.add_child(_grid)
	var row := HBoxContainer.new()
	mid.add_child(row)
	_foot = UIKit.label(row, "", 13, Color(INK, 0.7))
	_foot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.button(row, "Tidy up", func():
		_pick = -1
		Inventory.tidy(), 30.0).add_theme_font_size_override("font_size", 14)
	# the thing in hand
	var one := UIKit.vbox(cols, 6)
	one.custom_minimum_size = Vector2(286, 0)
	_big = TextureRect.new()
	_big.custom_minimum_size = Vector2(286, 170)
	_big.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	one.add_child(_big)
	_coin = CoinStage.new(Vector2(286, 200))
	_coin.visible = false
	one.add_child(_coin)
	_name = _wrapped(one, 20, NAVY)
	_text = _wrapped(one, 14, INK)
	_does = _wrapped(one, 14, GREEN)
	_acts = UIKit.vbox(one, 5)
	_said = _wrapped(one, 14, RED)
	Inventory.changed.connect(func(): if visible: refresh())
	Captain.changed.connect(func(): if visible: refresh())


func _wrapped(parent: Node, px: int, col: Color) -> Label:
	var l := UIKit.label(parent, "", px, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(286, 0)
	return l


## His things, or the people he knows.
func turn_to(people: bool) -> void:
	_people.visible = people
	_cols.visible = not people
	_title.text = "People the captain knows" if people else "The captain's belongings"
	for i in 2: (_pages[i] as Button).disabled = (i == 1) == people
	if people: _people.refresh()


func toggle() -> void:
	if visible: close()
	else: open()


func open() -> void:
	visible = true
	_pick = 0 if not Inventory.stacks.is_empty() else PURSE
	_slot = ""
	_cat = ""
	_sure = false
	_said.text = ""
	turn_to(false)
	_view.open()
	refresh()
	_view.take_pictures(Game.clothes, func(): if visible: refresh())


func close() -> void:
	if not visible: return
	visible = false
	_view.close()
	_people._drop()


static func _empty(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


static func tile(side: float, pic: Texture2D, on: bool, full: bool) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(side, side)
	b.focus_mode = Control.FOCUS_NONE
	for s: String in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.99, 0.95, 0.84) if full else Color(0.88, 0.82, 0.68)
		if s == "hover" and full: sb.bg_color = Color(1.0, 0.98, 0.91)
		sb.border_color = Color(0.78, 0.52, 0.10) if on else Color(UIKit.EDGE, 0.85 if full else 0.4)
		sb.set_border_width_all(3 if on else 1)
		sb.set_corner_radius_all(6)
		b.add_theme_stylebox_override(s, sb)
	b.disabled = not full
	if pic:
		var t := TextureRect.new()
		t.texture = pic
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(t)
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	return b


func refresh() -> void:
	_purse.text = "%d ducats   " % Game.gold
	if _pick >= Inventory.stacks.size(): _pick = Inventory.stacks.size() - 1
	# what he has on
	_empty(_wear)
	for s: Dictionary in Clothing.slots():
		var g: Dictionary = Game.clothes.get(s.id, {})
		var b := tile(68.0, CaptainView.picture(g) if not g.is_empty() else null, _slot == s.id, not g.is_empty())
		b.tooltip_text = "%s: %s" % [s.name, Clothing.label(g.id) if not g.is_empty() else "nothing"]
		if g.is_empty() or CaptainView.picture(g) == null:
			b.text = s.name
			b.add_theme_font_size_override("font_size", 12)
			b.add_theme_color_override("font_disabled_color", Color(INK, 0.4))
			b.add_theme_color_override("font_color", INK)
		b.pressed.connect(func():
			_slot = s.id
			_pick = -1
			_said.text = ""
			refresh())
		_wear.add_child(b)
	# the kinds
	_empty(_tabs)
	for c: Array in Inventory.D.categories:
		var n := Inventory.stacks.filter(func(s: Dictionary) -> bool: return c[0] == "" or Inventory.item(s.id).cat == c[0]).size() + int(c[0] == "coin")
		var b := UIKit.button(_tabs, c[1] if n == 0 or c[0] == "" else "%s  %d" % [c[1], n], func():
			_cat = c[0]
			refresh(), 32.0)
		b.add_theme_font_size_override("font_size", 14)
		b.focus_mode = Control.FOCUS_NONE
		b.disabled = _cat == c[0]
		b.add_theme_color_override("font_disabled_color", Color(1.0, 0.86, 0.45))
	# the places
	_empty(_grid)
	var shown := 0
	if _cat in ["", "coin"]:                                   # Stage 2.86: his purse
		shown += int(_cat == "coin")
		var b := tile(SIDE, Inventory.icon("coin:ducat"), _pick == PURSE, true)
		b.tooltip_text = "Your purse: %s ducats" % PortScreen._thousands(Game.gold)
		_number(b, _short(Game.gold))
		b.pressed.connect(func():
			_pick = PURSE
			_slot = ""
			_said.text = ""
			refresh.call_deferred())
		_grid.add_child(b)
	for i in Inventory.stacks.size():
		var s: Dictionary = Inventory.stacks[i]
		if _cat != "" and Inventory.item(s.id).cat != _cat: continue
		shown += 1
		var b := tile(SIDE, Inventory.icon(s.id), i == _pick, true)
		b.tooltip_text = "%s%s\n%s" % [Inventory.item(s.id).name, "  (%d)" % int(s.n) if int(s.n) > 1 else "", "\n".join(Inventory.effects(s.id).map(func(t: String) -> String: return t if t.length() < 60 else t.left(58) + "…"))]
		if int(s.n) > 1:
			_number(b, _short(int(s.n)))
		b.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed and e.double_click and e.button_index == MOUSE_BUTTON_LEFT: _use.call_deferred(i))
		b.pressed.connect(func():
			_pick = i
			_slot = ""
			_sure = false
			_said.text = ""
			refresh.call_deferred())
		_grid.add_child(b)
	for i in (Inventory.places() - shown - (1 if Inventory.places() > shown else 0) if _cat == "" else (Inventory.ROW - shown % Inventory.ROW) % Inventory.ROW + (Inventory.ROW if shown == 0 else 0)): _grid.add_child(tile(SIDE, null, false, false))
	_foot.text = "%d of %d places filled. There is always room for another row." % [Inventory.stacks.size(), Inventory.places()] if Inventory.stacks.size() < Inventory.MOST else "You can't carry another thing."
	_show_one()


static func _number(b: Button, t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Color(1, 0.98, 0.92))
	l.add_theme_color_override("font_outline_color", Color(0.15, 0.09, 0.04))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 5)


static func _short(n: int) -> String: return str(n) if n < 100000 else "%dk" % (n / 1000)


func _act(text: String, f: Callable, off := false) -> void:
	var b := UIKit.button(_acts, text, f, 34.0)
	b.add_theme_font_size_override("font_size", 15)
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = off


func _show_one() -> void:
	_empty(_acts)
	var money := "ducat" if _pick == PURSE and _slot == "" else (String(Inventory.stacks[_pick].id).trim_prefix("coin:") if _pick >= 0 and _slot == "" and String(Inventory.stacks[_pick].id).begins_with("coin:") else "")
	_big.visible = money == ""
	_coin.visible = money != ""
	if money != "": _coin.show_money(money)
	else: _coin.clear()
	if _slot != "" and Game.clothes.has(_slot):
		var g: Dictionary = Game.clothes[_slot]
		var s: Dictionary = Clothing.slots().filter(func(o: Dictionary) -> bool: return o.id == _slot)[0]
		_big.texture = CaptainView.picture(g)
		_name.text = Clothing.label(g.id)
		_text.text = "Worn: %s. %s." % [String(s.name).to_lower(), s.blurb]
		_does.text = ""
		_act("His clothes and sea chest  (O)", func(): open_clothes.emit())
		return
	if _pick == PURSE:
		_name.text = "%s ducats" % PortScreen._thousands(Game.gold)
		_text.text = Money.coin("ducat").text
		_does.text = "Your purse: everything is reckoned in these.\n" + Money.of_purse()
		return
	if _pick < 0:
		_big.texture = null
		_name.text = ""
		_text.text = "Nothing about you but your clothes. There's food and drink in any market."
		_does.text = ""
		return
	var st: Dictionary = Inventory.stacks[_pick]
	var it := Inventory.item(st.id)
	_big.texture = Inventory.icon(st.id)
	_name.text = it.name
	_text.text = it.text + ("\n\n%d here, %d in all.  %d to a place." % [int(st.n), Inventory.count(st.id), int(it.stack)] if int(it.stack) > 1 else "")
	_does.text = "\n".join(Inventory.effects(st.id))
	if Inventory.verb(st.id) != "": _act(Inventory.verb(st.id), _use.bind(_pick))
	if not it.get("keep", false):
		_act("Throw one away" if int(st.n) > 1 else ("Throw it away for good?" if _sure else "Throw it away"), _drop.bind(1))
		if int(st.n) > 1: _act("Throw all %d away%s" % [int(st.n), " for good?" if _sure else ""], _drop.bind(int(st.n)))


func _use(i: int) -> void:
	var r := Inventory.use(i)
	_say(r.text, r.done)


func _say(text: String, good: bool) -> void:
	_said.text = text
	_said.add_theme_color_override("font_color", GREEN if good else RED)


func _drop(n: int) -> void:
	if not _sure and (n > 1 or int(Inventory.stacks[_pick].n) == 1):
		_sure = true                                     # (asked once more)
		refresh()
		return
	_sure = false
	Inventory.throw_away(_pick, n)
