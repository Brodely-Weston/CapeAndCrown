class_name BarterCounter
extends VBoxContainer
## Stage 2.86: trade where there is no money (scripts/money.gd): what he gives on one side, what he takes on the other, and it is done when they think it enough.

const INK := UIKit.INK
const NAVY := UIKit.NAVY
const GOLD := UIKit.GOLD
const RED := Color(0.62, 0.16, 0.1)
const GREEN := Color(0.15, 0.42, 0.18)
const WORDS := {"they are asking for it": GREEN, "wanted": GREEN, "it will do": INK}

var port := {}:
	set(p):
		if p.get("id", "") != port.get("id", ""):
			give = {}
			take = {}
			if _said: _said.text = ""
		port = p
var give := {}
var take := {}
var _top: Label
var _rows: VBoxContainer
var _sum: Label
var _said: Label
var _agree: Button
var _fill: Button
var _help: Button


func _init() -> void:
	add_theme_constant_override("separation", 6)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_top = UIKit.label(self, "", 14, INK)
	_top.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_top.custom_minimum_size = Vector2(800, 0)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(0, 250)
	add_child(sc)
	_rows = UIKit.vbox(sc, 4)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sum = UIKit.label(self, "", 16, NAVY)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	add_child(h)
	_agree = BankCounter._btn(h, "Agree on it", _do)
	_fill = BankCounter._btn(h, "What would they take for it?", _make_up)
	BankCounter._btn(h, "Begin again", func():
		give = {}
		take = {}
		_said.text = ""
		refresh())
	_help = BankCounter._btn(h, "Ask them for food", func():
		var n := Money.ask_help(port.id)
		_word("They bring %d units of food down to the boat, and want nothing for it." % n if n > 0 else "They have none to spare.", n > 0)
		refresh())
	for b: Button in [_agree, _fill, _help]: b.add_theme_font_size_override("font_size", 16)
	_said = UIKit.label(h, "", 14, GREEN)
	_said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _word(t: String, good: bool) -> void:
	_said.text = t
	_said.add_theme_color_override("font_color", GREEN if good else RED)


func refresh() -> void:
	if port.is_empty(): return
	var pid: String = port.id
	for d: Array in [[give, Money.give_most], [take, Money.take_most]]:          # (what is no longer to be had)
		for g: String in (d[0] as Dictionary).keys():
			d[0][g] = mini(int(d[0][g]), int((d[1] as Callable).call(pid, g)))
			if int(d[0][g]) <= 0: d[0].erase(g)
	var asks: Array = Money.asking(pid).map(func(g: String) -> String: return Economy.good_name(g).to_lower())
	_top.text = "No money passes here: one thing is given for another, by what they have need of.%s%s" % ["  Just now they are asking for %s." % " and ".join(asks) if not asks.is_empty() else "", "  They owe you %d ducats' worth from before." % Money.owed_here(pid) if Money.owed_here(pid) > 0 else ""]
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	var mine: Array = Game.cargo.keys().filter(func(g: String) -> bool: return Economy.carried(g) >= 1.0 and g != "water")
	mine.sort_custom(func(a: String, b: String) -> bool: return Money.need(pid, a) > Money.need(pid, b))
	UIKit.label(_rows, "What you give, out of your hold", 15, GOLD)
	if mine.is_empty(): UIKit.label(_rows, "You have nothing aboard to trade with.", 14, RED)
	else:
		var g1 := _grid(["Good", "Aboard", "What they think of it", "Each, in ducats", ""])
		for g: String in mine: _row(g1, g, true, asks)
	UIKit.label(_rows, "What you take of theirs", 15, GOLD)
	var theirs: Array = Economy.goods.keys().filter(func(g: String) -> bool: return Money.take_most(pid, g) >= 1 and (Economy.is_supply(g) or Economy.trades(pid, g)))
	theirs.sort_custom(func(a: String, b: String) -> bool: return _place(a) < _place(b))
	var g2 := _grid(["Good", "They have", "", "Each, in ducats", ""])
	for g: String in theirs: _row(g2, g, false, asks)
	var a := 0
	var b := 0
	for g: String in give: a += Money.give_value(pid, g, give[g])
	for g: String in take: b += Money.take_value(pid, g, take[g])
	var c := Money.owed_here(pid)
	var left := a + c - b
	_sum.text = "You give what they count as %d%s, for what they count as %d.%s" % [a, " and the %d they owe you" % c if c > 0 else "", b, "" if give.is_empty() and take.is_empty() else ("  They want %d more." % -left if left < 0 else ("  They will owe you %d." % left if left > 0 else "  It is even."))]
	_sum.add_theme_color_override("font_color", RED if left < 0 else NAVY)
	var no := Money.why_not_barter(pid, give, take)
	_agree.disabled = give.is_empty() and take.is_empty() or no != ""
	_agree.tooltip_text = no
	if left >= 0 and no != "": _sum.text += "  " + no
	_fill.disabled = take.is_empty() or left >= 0
	_help.visible = Money.may_ask_help(pid)


func _place(g: String) -> int: return (0 if g in port.sells else (1 if Economy.is_supply(g) else 2)) * 1000 + maxi(0, Economy.order.find(g))


func _grid(heads: Array) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 2)
	_rows.add_child(g)
	for t: String in heads: UIKit.label(g, t, 12, GOLD)
	return g


func _row(grid: GridContainer, g: String, mine: bool, _asks: Array) -> void:
	var pid: String = port.id
	var d := give if mine else take
	var most := Money.give_most(pid, g) if mine else Money.take_most(pid, g)
	var n := int(d.get(g, 0))
	var l := UIKit.label(grid, "%s %s" % [Economy.goods[g].get("icon", ""), Economy.good_name(g)], 14, NAVY if n > 0 else INK)
	l.custom_minimum_size = Vector2(170, 0)
	l.tooltip_text = String(Economy.goods[g].get("blurb", ""))
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	UIKit.label(grid, str(int(floor(Economy.carried(g) + 0.001)) if mine else most), 14, INK).custom_minimum_size = Vector2(60, 0)
	var word := Money.need_word(pid, g) if mine else ("theirs, and plenty of it" if g in port.sells else ("anybody may fill his casks" if g == "water" else ""))
	UIKit.label(grid, word, 13, WORDS.get(word, Color(INK, 0.55)) if mine else Color(INK, 0.7)).custom_minimum_size = Vector2(190, 0)
	var each := (Money.give_value(pid, g, n + 1) - Money.give_value(pid, g, n)) if mine else (Money.take_value(pid, g, n + 1) - Money.take_value(pid, g, n))
	UIKit.label(grid, str(each) if most > n else "—", 14, INK).custom_minimum_size = Vector2(90, 0)
	var h := HBoxContainer.new()
	grid.add_child(h)
	for k: int in [-10, -1]: BankCounter._btn(h, "−%d" % -k, _more.bind(d, g, k, most), n <= 0).custom_minimum_size.y = 26
	var c := UIKit.label(h, str(n), 16, NAVY if n > 0 else Color(INK, 0.4))
	c.custom_minimum_size = Vector2(44, 0)
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for k: int in [1, 10]: BankCounter._btn(h, "+%d" % k, _more.bind(d, g, k, most), n >= most).custom_minimum_size.y = 26
	BankCounter._btn(h, "All", _more.bind(d, g, most, most), n >= most).custom_minimum_size.y = 26


func _more(d: Dictionary, g: String, k: int, most: int) -> void:
	d[g] = clampi(int(d.get(g, 0)) + k, 0, most)
	_said.text = ""
	refresh()


func _make_up() -> void:
	var m := Money.make_up(port.id, take, give)
	if m.is_empty(): _word("There is not enough aboard that they want.", false)
	else:
		give = m
		_word("They would take that.", true)
	refresh()


func _do() -> void:
	var no := Money.barter(port.id, give, take)
	if no == "":
		give = {}
		take = {}
	_word("It is agreed on." if no == "" else no, no == "")
	refresh()
