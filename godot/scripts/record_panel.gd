extends CanvasLayer
## Stage 2.39: the captain's record (U, at sea, in port and ashore): what he has learnt (Skills: three trees, a point a level) and what he is held to be (Renown: fame, infamy, his standing
## with each nation he has had to do with).

const INK := UIKit.INK
const NAVY := UIKit.NAVY
const GOLD := UIKit.GOLD
const RED := Color(0.62, 0.16, 0.1)
const GREEN := Color(0.15, 0.42, 0.18)

var _trees: HBoxContainer
var _name: VBoxContainer
var _nations: GridContainer


func _ready() -> void:
	add_to_group("modal_ui")
	layer = 8
	visible = false
	UIKit.dim(self, 0.45)
	var p := UIKit.panel(1080.0)
	add_child(p)
	var v := UIKit.vbox(p, 10)
	var head := HBoxContainer.new()
	v.add_child(head)
	UIKit.label(head, "The captain's record", 26, NAVY).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.button(head, "Close  (U)", close, 36.0)
	_trees = HBoxContainer.new()
	_trees.add_theme_constant_override("separation", 26)
	v.add_child(_trees)
	v.add_child(HSeparator.new())
	_name = UIKit.vbox(v, 4)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 130)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_nations = GridContainer.new()
	_nations.columns = 6
	_nations.add_theme_constant_override("h_separation", 18)
	_nations.add_theme_constant_override("v_separation", 3)
	_nations.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_nations)
	Skills.changed.connect(func(): if visible: refresh())
	Renown.changed.connect(func(): if visible: refresh())


func toggle() -> void:
	if visible: close()
	else: open()


func open() -> void:
	visible = true
	refresh()


func close() -> void:
	visible = false


func refresh() -> void:
	for box: Node in [_trees, _name, _nations]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	for t: String in Skills.D.trees: _tree(t)
	_fame()


func _text(parent: Node, s: String, size: int, col: Color) -> Label:
	var l := UIKit.label(parent, s, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _bar(parent: Node, at: float, of: float) -> void:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(0, 9)
	b.show_percentage = false
	b.max_value = maxf(1.0, of)
	b.value = at if of > 0.0 else 1.0
	parent.add_child(b)


func _tree(t: String) -> void:
	var T: Dictionary = Skills.D.trees[t]
	var v := UIKit.vbox(_trees, 6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.custom_minimum_size.x = 320
	var free := Skills.points(t)
	UIKit.label(v, "%s   ·   level %d" % [T.name, Skills.level(t)], 19, NAVY)
	var pr := Skills.progress(t)
	_bar(v, pr[0], pr[1])
	UIKit.label(v, ("%d of %d to the next level" % [int(pr[0]), ceili(pr[1])] if pr[1] > 0.0 else "Nothing left to learn") + ("   ·   %d point%s to spend" % [free, "" if free == 1 else "s"] if free > 0 else ""), 13, GREEN if free > 0 else GOLD)
	_text(v, T.earned, 13, Color(INK, 0.7))
	for n: String in T.nodes:
		var N: Dictionary = Skills.D.nodes[n]
		var have := int(Skills.ranks.get(n, 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		v.add_child(row)
		var tx := VBoxContainer.new()
		tx.add_theme_constant_override("separation", 0)
		tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(tx)
		UIKit.label(tx, "%s   %s" % [N.name, "●".repeat(have) + "○".repeat(int(N.max) - have)], 15, INK)
		_text(tx, "%s  %s a point%s." % [N.blurb, _pc(float(N.each)), ", %s now" % _pc(float(N.each) * have) if have > 0 else ""], 12, Color(INK, 0.75))
		var b := UIKit.button(row, "+", func(): Skills.learn(n), 32.0)
		b.custom_minimum_size.x = 40
		b.disabled = not Skills.can_learn(n)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER


static func _pc(x: float) -> String:
	var s := String.num(absf(x) * 100.0, 1)
	return "%s%s%%" % ["−" if x < 0.0 else "+", s.trim_suffix(".0")]


func _fame() -> void:
	var nx := Renown.next_rank()
	var ship := Renown.next_ship_at()
	UIKit.label(_name, "%s   ·   %s   ·   fame %d%s" % [Address.name_(), Renown.rank(), int(Renown.fame), " of %d" % int(nx) if nx > 0.0 else ""], 19, NAVY)
	_text(_name, "%d ships may follow your flagship%s.   Fame comes from corsairs sunk or taken, and above all from battle trophies brought to the seat of government of a capital." % [Renown.fleet_limit(), ", %d at %d fame" % [Renown.fleet_limit() + 1, int(ship)] if ship > 0.0 else ""], 14, INK)
	var bad := Renown.infamy >= float(Renown.D.pirate_infamy)
	_text(_name, "Infamy %d of 100.   %s" % [int(Renown.infamy), "You are spoken of as a pirate: a nation that has shut its ports to you will hunt you as well." if bad else
		"At %d you are taken for a pirate by any nation that has shut its ports to you. It is forgotten slowly." % int(Renown.D.pirate_infamy)], 14, RED if bad or Renown.infamy >= 25.0 else INK)
	var list: Array = Renown.rep.keys()
	list.sort_custom(func(a: String, b: String) -> bool: return Renown.standing(a) > Renown.standing(b))
	if list.is_empty(): _text(_name, "No nation has made up its mind about you yet.", 14, GOLD)
	for n: String in list:
		var r := Renown.standing(n)
		UIKit.label(_nations, TownNames.realm(n), 14, INK).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.label(_nations, "%+d" % roundi(r), 14, INK)
		UIKit.label(_nations, "hunts you" if Renown.hunted(n) else "ports shut to you" if Renown.refuses(n) else Renown.word(n), 14, RED if Renown.refuses(n) else GREEN if r >= 4.0 else GOLD)
