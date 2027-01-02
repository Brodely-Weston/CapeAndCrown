class_name BankCounter
extends VBoxContainer
## Stage 2.86: what is done at a money changer's and a bank: money changed, left for interest, and borrowed (scripts/money.gd). On the port screen, and over the counter in a
## town (bank_panel.gd).

const INK := UIKit.INK
const NAVY := UIKit.NAVY
const GOLD := UIKit.GOLD
const RED := Color(0.62, 0.16, 0.1)
const GREEN := Color(0.15, 0.42, 0.18)

var port := {}
var part := 0                    # 0 changing, 1 savings, 2 loans
var _turns: Array = []
var _body: VBoxContainer
var _said: Label
var _pick := ""
var _stage: CoinStage
var _about: Label
var _left: VBoxContainer
var _right: VBoxContainer
var _sum := 1000                 # what is being left, taken out or borrowed
var _term := 0
var _sure := -1


func _init() -> void:
	add_theme_constant_override("separation", 8)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	add_child(h)
	for i in 3:
		var b := _btn(h, ["Change money", "Savings", "Loans"][i], func():
			part = i
			_said.text = ""
			_sum = 1000
			refresh())
		b.add_theme_font_size_override("font_size", 16)
		b.add_theme_color_override("font_disabled_color", Color(1.0, 0.86, 0.45))
		_turns.append(b)
	_said = UIKit.label(h, "", 14, RED)
	_said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(cols)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(580, 340)
	cols.add_child(sc)
	_left = UIKit.vbox(sc, 6)
	_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right = UIKit.vbox(cols, 6)
	_right.custom_minimum_size = Vector2(236, 0)
	_stage = CoinStage.new(Vector2(236, 170))
	_right.add_child(_stage)
	_about = _words(_right, "", 13, INK, 236)


static func _btn(parent: Node, text: String, cb: Callable, off := false, tip := "") -> Button:
	var b := UIKit.button(parent, text, cb, 30.0)
	b.add_theme_font_size_override("font_size", 13)
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = off
	b.tooltip_text = tip
	return b


static func _words(parent: Node, text: String, px: int, col: Color, w := 560.0) -> Label:
	var l := UIKit.label(parent, text, px, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(w, 0)
	return l


static func _n(v: float) -> String: return PortScreen._thousands(int(v))


func _done(why: String, good := "") -> void:
	_said.text = why if why != "" else good
	_said.add_theme_color_override("font_color", RED if why != "" else GREEN)
	_sure = -1
	refresh()


func refresh() -> void:
	if port.is_empty(): return
	var bank := Money.bank_at(port.id)
	if bank == "": part = 0
	for i in 3:
		_turns[i].disabled = i == part
		_turns[i].visible = i == 0 or bank != ""
	for c in _left.get_children():
		_left.remove_child(c)
		c.queue_free()
	_stage.visible = part == 0
	match part:
		0: _change()
		1: _savings(bank)
		2: _lending(bank)


# ------------------------------------------------------------------ changing
func _change() -> void:
	var l: Array = Money.offered(port.id)
	var own := Money.of(port.id)
	if not _pick in l: _pick = own if own in l or own == "ducat" else (l[0] if not l.is_empty() else "")
	_words(_left, "%s  He can still change %s ducats' worth today." % ["They reckon in ducats here, so yours are as good as any money." if own == "ducat" else "The money here is the %s. Markets take it at its worth, and add %d%% for ducats." % [Money.coin(own).name, roundi(Money.over(port.id) * 100.0)], _n(Money.left_today(port.id))], 14, INK)
	for id: String in l: _row(id, id == own)
	if bank_closed() != "": _words(_left, bank_closed(), 13, GOLD)
	_stage.show_money(_pick)
	if _pick == "": return
	var c := Money.coin(_pick)
	var k := roundi(Money.lean(_pick) * 100.0)
	_about.text = "%s\n\n%s%s\n\nPasses in %s." % [c.text, "" if _pick == "ducat" else ("Today it stands %s." % ("where it always does" if k == 0 else "%d%% %s what it is used to" % [absi(k), "above" if k > 0 else "below"])),
		"\n" + String(Money.news[_pick].text) if Money.news.has(_pick) else "", Money.passes(_pick)]


func bank_closed() -> String: return "There is no bank in so small a place. A town of any size has one." if Money.bank_at(port.id) == "" else ""


func _card(on := false) -> HBoxContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.99, 0.95, 0.84)
	sb.border_color = Color(0.78, 0.52, 0.10) if on else Color(UIKit.EDGE, 0.5)
	sb.set_border_width_all(2 if on else 1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(5)
	p.add_theme_stylebox_override("panel", sb)
	_left.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	return h


func _row(id: String, own: bool) -> void:
	var c := Money.coin(id)
	var h := _card(id == _pick)
	var b: Button = preload("res://scripts/inventory_panel.gd").tile(54.0, Inventory.icon(Money.item_id(id)), id == _pick, true)
	b.tooltip_text = "Look at it closely"
	b.pressed.connect(func():
		_pick = id
		refresh.call_deferred())
	h.add_child(b)
	var w := UIKit.vbox(h, 0)
	w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.label(w, Money._cap(c.name) + ("   ·   the money here" if own else ""), 16, NAVY)
	var k := Money.lean(id)
	var hundred := 100.0 if Money.rate(id) < 0.5 else 1.0
	UIKit.label(w, "%s  =  %s ducats   %s" % ["100" if hundred > 1.0 else "1", Money.short(Money.rate(id) * hundred), "" if absf(k) < 0.01 else ("▲ %d%%" if k > 0 else "▼ %d%%") % roundi(absf(k) * 100.0)], 13, INK if absf(k) < 0.01 else (GREEN if k > 0 else RED))
	UIKit.label(w, "He keeps %s%%   ·   you have %s" % [str(snappedf(Money.cut(port.id, id) * 100.0, 0.1)), PortScreen._thousands(Money.have(id))], 12, Color(INK, 0.75))
	var acts := UIKit.vbox(h, 2)
	var r1 := HBoxContainer.new()
	acts.add_child(r1)
	UIKit.label(r1, "Buy for", 12, INK)
	var most := mini(Game.gold, Money.left_today(port.id))
	for d: int in [100, 1000, 5000]:
		var n := Money.worth_of(port.id, id, d)
		_btn(r1, PortScreen._thousands(d), _buy.bind(id, n), most < d or n <= 0, "%s for %d ducats" % [Money.named(id, n), Money.quote(port.id, id, n, true)])
	var r2 := HBoxContainer.new()
	acts.add_child(r2)
	UIKit.label(r2, "Sell", 12, INK)
	var got := Money.have(id)
	for q: Array in [["a tenth", got / 10], ["half", got / 2], ["all", got]]:
		var n: int = q[1]
		var d := Money.quote(port.id, id, n, false)
		_btn(r2, q[0], _sell.bind(id, n), n <= 0 or d <= 0 or d > Money.left_today(port.id), "%s for %d ducats" % [Money.named(id, n), d])


func _buy(id: String, n: int) -> void:
	var d := Money.quote(port.id, id, n, true)
	_done(Money.change(port.id, id, n, true), "%s for %s ducats. They are among your belongings  (P)." % [Money.named(id, n), _n(d)])


func _sell(id: String, n: int) -> void:
	var d := Money.quote(port.id, id, n, false)
	_done(Money.change(port.id, id, n, false), "%s ducats for %s." % [_n(d), Money.named(id, n)])


# ------------------------------------------------------------------ a sum to be settled on
func _amount(most: int, what: String) -> void:
	_sum = clampi(_sum, 0, maxi(0, most))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	_left.add_child(h)
	UIKit.label(h, what, 15, INK)
	for d: int in [-10000, -1000, -100]: _btn(h, "−" + PortScreen._thousands(-d), _more.bind(d), _sum <= 0)
	var l := UIKit.label(h, PortScreen._thousands(_sum), 20, NAVY)
	l.custom_minimum_size = Vector2(90, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for d: int in [100, 1000, 10000]: _btn(h, "+" + PortScreen._thousands(d), _more.bind(d), _sum >= most)
	_btn(h, "Most", _more.bind(most), _sum >= most)


func _more(d: int) -> void:
	_sum = maxi(0, _sum + d)
	refresh()


func _standing(nation: String) -> String:
	var c := Money.credit(nation)
	var s := "You have %s with %s." % ["no credit" if c == 0 else String(Money.B.credit[c - 1].name), Money.house(nation)]
	if c < (Money.B.credit as Array).size():
		var x: Dictionary = Money.B.credit[c]
		s += "\n\nFor %s: %d fame and a standing of %d with %s. They would lend you up to %s ducats then, at %s%% for thirty days." % [x.name, int(x.fame), int(x.standing), TownNames.the_realm(nation), _n(x.loan), str(snappedf(float(x.rate) * 100.0, 0.1))]
	s += "\n\nYou have %d fame, and a standing of %d." % [int(Renown.fame), int(Renown.standing(nation))]
	if Renown.infamy >= float(Money.B.infamy): s += "\n\nYour infamy (%d) closes every purse to you." % int(Renown.infamy)
	return s


func _elsewhere(nation: String) -> void:
	var out: Array = []
	for n: String in Money.savings: if n != nation: out.append("%s ducats with %s, in %s" % [_n(Money.balance(n)), Money.house(n), TownNames.the_realm(n)])
	for n: String in Money.loans: if n != nation: out.append("%s owed to %s, in %s: %s" % [_n(ceilf(float(Money.loans[n].owed))), Money.house(n), TownNames.the_realm(n), due_words(n)])
	if out.is_empty(): return
	UIKit.label(_left, "Elsewhere", 15, GOLD)
	for t: String in out: _words(_left, t, 13, INK)


static func due_words(n: String) -> String:
	var d := int(Money.loans[n].due) - Game.day
	return "due in %d days" % d if d > 1 else ("due tomorrow" if d == 1 else ("due today" if d == 0 else "%d days late" % -d))


# ------------------------------------------------------------------ savings
func _savings(nation: String) -> void:
	_about.text = _standing(nation)
	var s: Dictionary = Money.savings.get(nation, {"call": 0.0, "bound": []})
	var keeps := Money.keeps(nation)
	_words(_left, "Money left with %s can be had back at any of their houses in %s. They will hold %s ducats for you, and hold %s now." % [Money.house(nation), TownNames.the_realm(nation), _n(keeps), _n(Money.balance(nation))], 14, INK)
	_amount(maxi(Game.gold, int(s.call)), "Ducats")
	for i in (Money.B.savings as Array).size():
		var days := int(Money.B.savings[i][0])
		var r := Money.saving_rate(nation, i)
		var h := _card()
		var w := UIKit.vbox(h, 0)
		w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.label(w, "To be had back at any time" if days == 0 else "Bound for %d days" % days, 16, NAVY)
		UIKit.label(w, "%s%% for thirty days%s" % [str(snappedf(r * 100.0, 0.01)), "" if days == 0 else "   ·   %s would come to %s" % [_n(_sum), _n(_sum * (1.0 + r * days / 30.0))]], 13, INK)
		_btn(h, "Leave %s" % _n(_sum), func(): _done(Money.deposit(nation, i, _sum), "They have written it in the book."), _sum <= 0 or _sum > Game.gold)
		if days == 0: _btn(h, "Take %s" % _n(mini(_sum, int(s.call))), func(): _done(Money.withdraw(nation, _sum), "Counted out, and signed for."), _sum <= 0 or int(s.call) <= 0)
	if float(s.call) >= 1.0: _words(_left, "%s ducats are yours to take whenever you like." % _n(s.call), 15, GREEN)
	for i in (s.bound as Array).size():
		var b: Dictionary = s.bound[i]
		var h := _card()
		var t := UIKit.label(h, "%s bound for %d days:  %s on the day, in %d days" % [_n(b.sum), int(b.days), _n(Money.bound_worth(b, true)), Money.free_in(b)], 14, INK)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_btn(h, "Lose the interest?" if _sure == i else "Break the bond", func():
			if _sure != i:
				_sure = i
				refresh()
				return
			Money.break_bond(nation, i)
			_done("", "You have back what you put in."), false, "You get back what you put in, and no interest.")
	_elsewhere(nation)


# ------------------------------------------------------------------ loans
func _lending(nation: String) -> void:
	_about.text = _standing(nation)
	if Money.loans.has(nation):
		var l: Dictionary = Money.loans[nation]
		var late := Money.late(nation)
		var owed := int(ceil(float(l.owed) - 0.001))
		UIKit.label(_left, "You owe %s ducats  —  %s" % [_n(owed), due_words(nation)], 20, RED if late > 0 else NAVY)
		_words(_left, "Of %s borrowed, at %s%% for thirty days%s. %s" % [_n(l.sum), str(snappedf(float(l.rate) * 100.0, 0.01)), ", doubled since it fell due" if late > 0 else "", "Pay it at any of their houses in %s, in part or in full, whenever you like." % TownNames.the_realm(nation)], 14, INK)
		if late == 0: _words(_left, "If you pay nothing before the day, it will have come to %s." % _n(Money.loan_end(owed, float(l.rate), int(l.due) - Game.day)), 14, INK)
		else: _words(_left, "%d days late they take your savings with them, and %d days late your purse, when you put into a port of theirs." % [int(Money.B.late.seize), int(Money.B.late.purse)], 14, RED)
		_amount(mini(Game.gold, owed), "Pay")
		_btn(_left, "Pay %s ducats%s" % [_n(_sum), "" if _sum < owed else "  —  the whole of it"], func(): _done(Money.repay(nation, _sum), "Struck out of the book."), _sum <= 0).add_theme_font_size_override("font_size", 16)
		_elsewhere(nation)
		return
	var no := Money.why_no_loan(nation)
	if no != "":
		_words(_left, no, 16, RED)
		_ladder(nation)
		_elsewhere(nation)
		return
	var most := Money.may_borrow(nation)
	_words(_left, "They will lend you up to %s ducats%s." % [_n(most), ", with what you owe elsewhere taken off" if Money.owed() > 0 else ""], 15, INK)
	_amount(most, "Borrow")
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	_left.add_child(h)
	UIKit.label(h, "To be paid back in", 15, INK)
	for i in (Money.B.terms as Array).size():
		var b := _btn(h, "%d days  (%s%%)" % [int(Money.B.terms[i][0]), str(snappedf(Money.loan_rate(nation, i) * 100.0, 0.01))], func():
			_term = i
			refresh(), i == _term)
		b.add_theme_color_override("font_disabled_color", Color(1.0, 0.86, 0.45))
	var days := int(Money.B.terms[_term][0])
	_words(_left, "%s ducats now; %s in %d days, if you pay nothing before. Interest is only for the days you keep it." % [_n(_sum), _n(Money.loan_end(_sum, Money.loan_rate(nation, _term), days)), days], 15, NAVY)
	_btn(_left, "Borrow %s ducats" % _n(_sum), func(): _done(Money.borrow(nation, _sum, _term), "Signed, sealed, and the chest carried to your boat."), _sum <= 0).add_theme_font_size_override("font_size", 16)
	_ladder(nation)
	_elsewhere(nation)


## What is lent to whom.
func _ladder(nation: String) -> void:
	UIKit.label(_left, "What they lend, and to whom", 15, GOLD)
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 18)
	_left.add_child(g)
	for t: String in ["", "Fame", "Standing", "Up to", "For thirty days"]: UIKit.label(g, t, 12, GOLD)
	for i in (Money.B.credit as Array).size():
		var c: Dictionary = Money.B.credit[i]
		var col := GREEN if Money.credit(nation) == i + 1 else INK
		UIKit.label(g, Money._cap(c.name), 13, col)
		UIKit.label(g, str(int(c.fame)), 13, GREEN if Renown.fame >= float(c.fame) else INK)
		UIKit.label(g, str(int(c.standing)), 13, GREEN if Renown.standing(nation) >= float(c.standing) else INK)
		UIKit.label(g, _n(c.loan), 13, col)
		UIKit.label(g, "%s%%" % str(snappedf(float(c.rate) * 100.0, 0.1)), 13, col)
