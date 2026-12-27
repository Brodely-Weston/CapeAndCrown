extends CanvasLayer
## Stage 1.31: the Fleet screen (G at sea, or "Your fleet" in port). Lists the flagship and every other ship of
## the player's fleet (Fleet autoload) — crew against what she needs to sail and her full complement, hull, hold —
## and moves crew and cargo between two of them: pick a ship on each side, then move hands of each crew type and
## units of each good across. Ships must lie close together (in the same roads, or within Fleet.NEAR metres at
## sea). "Take command" shifts the captain's flag to the right-hand ship.

const INK := UIKit.INK
const NAVY := UIKit.NAVY
const GOLD := UIKit.GOLD
const RED := Color(0.62, 0.16, 0.1)

signal captains                  # Stage 2.39: to their own screen (scripts/captains_panel.gd)

var _list: VBoxContainer
var _left: OptionButton
var _right: OptionButton
var _grid: GridContainer
var _note: Label
var _command: Button
var _roster: Array = []


func _ready() -> void:
	add_to_group("modal_ui")
	layer = 8
	visible = false
	UIKit.dim(self, 0.45)
	var p := UIKit.panel(980.0)
	add_child(p)
	var v := UIKit.vbox(p, 8)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := UIKit.label(head, "Your fleet", 26, NAVY)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.button(head, "Captains", func(): captains.emit(), 36.0)
	UIKit.button(head, "Close  (G)", close, 36.0)
	_list = UIKit.vbox(v, 2)
	v.add_child(HSeparator.new())
	var pick := HBoxContainer.new()
	pick.add_theme_constant_override("separation", 12)
	v.add_child(pick)
	UIKit.label(pick, "Move between", 16, INK)
	_left = OptionButton.new()
	_left.custom_minimum_size = Vector2(300, 34)
	_left.item_selected.connect(func(_i): _fill())
	pick.add_child(_left)
	UIKit.label(pick, "and", 16, INK)
	_right = OptionButton.new()
	_right.custom_minimum_size = Vector2(300, 34)
	_right.item_selected.connect(func(_i): _fill())
	pick.add_child(_right)
	_note = UIKit.label(v, "", 14, RED)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 330)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_grid = GridContainer.new()
	_grid.columns = 7
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 3)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_grid)
	_command = UIKit.button(v, "", _take_command, 40.0)
	Fleet.changed.connect(func(): if visible: refresh())


func toggle() -> void:
	if visible: close()
	else: open()


func open() -> void:
	visible = true
	refresh(true)


func close() -> void:
	visible = false


func refresh(reset := false) -> void:
	_roster = Fleet.roster()
	for c in _list.get_children():
		c.queue_free()
	for i in _roster.size():
		var r: Dictionary = _roster[i]
		var crew := CrewTypes.count(r.crew)
		var used := 0.0
		for g in r.cargo: used += float(r.cargo[g])
		var where: String = "flagship" if r.flagship else ("sinking!" if r.get("sinking", false) else (r.doing if r.get("away", false) else ("in company" if r.near else "too far to exchange")))
		if not r.flagship: where = "%s   ·   %s" % [r.captain.name if not (r.captain as Dictionary).is_empty() else "no captain", where]
		var row := HBoxContainer.new()                       # (Stage 1.92: her picture beside her)
		row.add_theme_constant_override("separation", 10)
		_list.add_child(row)
		var pic := TextureRect.new()
		pic.texture = preload("res://scripts/port_screen.gd").ship_picture(r.type, true)
		pic.custom_minimum_size = Vector2(80, 50)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		row.add_child(pic)
		var l := UIKit.label(row, "%s%s   ·   crew %d / %d (%d to sail)   ·   hull %d%%   ·   hold %d / %d   ·   %s" % ["★ " if r.flagship else "", r.name,
			crew, int(r.crew_max), int(r.crew_sail), int(round(100.0 * float(r.hp) / maxf(1.0, float(r.max_hp)))), int(ceil(used - 0.001)), int(r.cap), where],
			15, RED if crew < int(r.crew_sail) and not r.flagship else INK)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.tooltip_text = CrewTypes.describe(r.crew)
	if _roster.size() < 2:
		UIKit.label(_list, "No other ships yet. Take one by boarding (B, alongside an enemy at low speed), have one built, or sign on a captain who has his own.", 14, GOLD)
	UIKit.label(_list, "%d of %d ships besides the flagship%s" % [_roster.size() - 1, Renown.fleet_limit(), "   (one more at %d fame)" % int(Renown.next_ship_at()) if Renown.next_ship_at() > 0.0 else ""], 13, GOLD)
	var li := 0 if reset else _left.selected
	var ri := (1 if _roster.size() > 1 else 0) if reset else _right.selected
	for ob in [_left, _right]:
		(ob as OptionButton).clear()
		for r in _roster:
			(ob as OptionButton).add_item(("★ " if r.flagship else "") + String(r.name))
	_left.select(clampi(li, 0, _roster.size() - 1))
	_right.select(clampi(ri, 0, _roster.size() - 1))
	_fill()


## The two chosen ships, side by side: crew by type and cargo by good, with buttons to move them across.
func _fill() -> void:
	for c in _grid.get_children():
		c.queue_free()
	var a := _left.selected
	var b := _right.selected
	_command.visible = false
	if a < 0 or b < 0 or a >= _roster.size() or b >= _roster.size():
		return
	var ra: Dictionary = _roster[a]
	var rb: Dictionary = _roster[b]
	_command.visible = not rb.flagship
	_command.text = "Take command of the %s (shift your flag to her)" % String(rb.name).to_lower()
	_command.disabled = not rb.near or rb.get("sinking", false) or rb.get("owned", false)
	if rb.get("owned", false): _command.text = "The %s belongs to her captain" % String(rb.name).to_lower()
	var ok: bool = a != b and ra.near and rb.near and not ra.get("sinking", false) and not rb.get("sinking", false)
	_note.text = "" if ok else ("Pick two different ships." if a == b else "These ships are too far apart to exchange crew or cargo — bring them within %d m." % int(Fleet.NEAR))
	for h in ["", String(ra.name), "", "", "", "", String(rb.name)]:
		UIKit.label(_grid, h, 15, NAVY)
	UIKit.label(_grid, "Crew", 16, GOLD)
	for k in 6: UIKit.label(_grid, "", 12, INK)
	for t in CrewTypes.order():
		var na := int(ra.crew.get(t, 0))
		var nb := int(rb.crew.get(t, 0))
		if na + nb <= 0: continue
		_row(String(CrewTypes.info(t).name), str(na), str(nb), ok,
			func(n: int): Fleet.transfer_crew(a - 1, b - 1, n, t), func(n: int): Fleet.transfer_crew(b - 1, a - 1, n, t), na, nb)
	UIKit.label(_grid, "Cargo", 16, GOLD)
	for k in 6: UIKit.label(_grid, "", 12, INK)
	var goods: Array = []
	for g in ra.cargo: if not goods.has(g): goods.append(g)
	for g in rb.cargo: if not goods.has(g): goods.append(g)
	goods.sort()
	for g in goods:
		var qa := float(ra.cargo.get(g, 0.0))
		var qb := float(rb.cargo.get(g, 0.0))
		if qa + qb < 0.01: continue
		_row(Economy.good_name(g), _qty(qa), _qty(qb), ok,
			func(n: int): Fleet.transfer_cargo(a - 1, b - 1, g, float(n)), func(n: int): Fleet.transfer_cargo(b - 1, a - 1, g, float(n)), int(ceil(qa)), int(ceil(qb)))
	if goods.is_empty():
		UIKit.label(_grid, "(both holds empty)", 13, INK)
		for k in 6: UIKit.label(_grid, "", 12, INK)


func _row(what: String, left: String, right: String, ok: bool, to_right: Callable, to_left: Callable, na: int, nb: int) -> void:
	UIKit.label(_grid, what, 15, INK)
	UIKit.label(_grid, left, 15, INK)
	_small(_grid, "1 →", func(): to_right.call(1), ok and na > 0)
	_small(_grid, "all →", func(): to_right.call(na), ok and na > 0)
	_small(_grid, "← 1", func(): to_left.call(1), ok and nb > 0)
	_small(_grid, "← all", func(): to_left.call(nb), ok and nb > 0)
	UIKit.label(_grid, right, 15, INK)


static func _qty(q: float) -> String:
	if q < 0.05: return "0"
	return "%.0f" % floorf(q) if q >= 1.0 else "%.1f" % q


static func _small(parent: Node, text: String, cb: Callable, enabled: bool) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(64, 28)
	b.add_theme_font_size_override("font_size", 14)
	b.disabled = not enabled
	b.pressed.connect(cb)
	parent.add_child(b)


func _take_command() -> void:
	var b := _right.selected
	if b <= 0:
		return
	if Fleet.take_command(b - 1):
		refresh(true)
