extends CanvasLayer
## Stage 2.38: the ship's officers (K at sea, or "Officers" in port): who has each berth, how good he is, what he does to the ship and what he costs; in port, who is looking for a berth there;
## and the port whoever has the helm is to make for. The rules are Officers', the steering Helmsman's.

const INK := UIKit.INK
const NAVY := UIKit.NAVY
const GOLD := UIKit.GOLD
const RED := Color(0.62, 0.16, 0.1)
const GREEN := Color(0.15, 0.42, 0.18)

var ship: Node3D
var helmsman: Node
var port: Callable                      # -> the port she lies in, or {}
var _helm: Label
var _pick: OptionButton
var _ids: Array = []
var _box: VBoxContainer
var _foot: Label
var _faces := Sitters.new()               # Stage 2.41


func _ready() -> void:
	add_to_group("modal_ui")
	add_child(_faces)
	layer = 8
	visible = false
	UIKit.dim(self, 0.45)
	var p := UIKit.panel(1020.0)
	add_child(p)
	var v := UIKit.vbox(p, 8)
	var head := HBoxContainer.new()
	v.add_child(head)
	UIKit.label(head, "Officers", 26, NAVY).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.button(head, "Close  (K)", close, 36.0)
	_helm = UIKit.label(v, "", 15, INK)
	_helm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	v.add_child(line)
	UIKit.label(line, "Make for", 16, NAVY)
	_pick = OptionButton.new()
	_pick.custom_minimum_size = Vector2(360, 34)
	_pick.item_selected.connect(func(i: int):
		helmsman.set_destination(_ids[i])
		_head())
	line.add_child(_pick)
	UIKit.label(line, "(or click a port on the World Map, M)", 14, GOLD)
	v.add_child(HSeparator.new())
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 450)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_box = UIKit.vbox(sc, 4)
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_foot = UIKit.label(v, "", 14, GOLD)
	Game.officers_changed.connect(func(): if visible: refresh())


func toggle() -> void:
	if visible: close()
	else: open()


func open() -> void:
	visible = true
	refresh()


func close() -> void:
	visible = false


func _head() -> void:
	var r := Officers.helm_role()
	if r == "": _helm.text = "Nobody aboard can take the helm from the captain. A first mate, a pilot or a quartermaster could; without one he may leave it only while she lies with her sails furled."
	else:
		var o := Officers.aboard(r)
		_helm.text = "When the captain leaves the helm (E, at sea), %s %s has it%s." % [String(Officers.info(r).name).to_lower(), o.name, ", and makes for %s" % World.port_by_id(Game.destination).name if Game.destination != "" else " and keeps the course she is on"]


func _fill_ports() -> void:
	_pick.clear()
	_ids = [""]
	_pick.add_item("no port: keep the course")
	var pos := Vector2(ship.position.x, ship.position.z)
	var list: Array = []
	for p: Dictionary in World.ports:
		if not Game.knows(p.id) and p.id != Game.destination: continue
		list.append([Vector2(World.wrap_dx(float(p.dock[0]) - pos.x), float(p.dock[1]) - pos.y).length(), p])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for e: Array in list:
		_ids.append(e[1].id)
		_pick.add_item("%s   (%s)" % [e[1].name, Helmsman._far(e[0])])
	_pick.select(maxi(0, _ids.find(Game.destination)))


func refresh() -> void:
	_fill_ports()
	_head()
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	var here: Dictionary = port.call() if port.is_valid() else {}
	if here.is_empty(): UIKit.label(_box, "Officers are signed on and paid off in port.", 15, GOLD)
	else:
		var who := Officers.market(here, Game.day)
		UIKit.label(_box, "Looking for a berth in %s" % here.name if not who.is_empty() else "Nobody is looking for an officer's berth in %s these days." % here.name, 17, NAVY)
		for m: Dictionary in who: _offer(m)
	_box.add_child(HSeparator.new())
	UIKit.label(_box, "Aboard", 17, NAVY)
	for role: String in Officers.order():
		if Officers.has_berth(role, Game.ship_type) or Game.officers.has(role): _berth(role)
	_foot.text = "%d ducats   ·   officers' pay: %d a day   ·   They are paid with the crew, eat with the captain and are not counted among the hands." % [Game.gold, Officers.wages()]


static func stars(n: int) -> String:
	return "★".repeat(n) + "☆".repeat(5 - n)


func _berth(role: String) -> void:
	var i := Officers.info(role)
	var o := Officers.aboard(role)
	var row := _row()
	var a := UIKit.label(row, String(i.name), 15, INK if not o.is_empty() else Color(INK, 0.55))
	a.custom_minimum_size.x = 170
	a.tooltip_text = i.blurb
	a.mouse_filter = Control.MOUSE_FILTER_PASS
	if o.is_empty():
		var n := UIKit.label(row, "vacant   ·   %s" % i.blurb, 13, Color(INK, 0.55))
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n.clip_text = true
		n.tooltip_text = i.blurb
		n.mouse_filter = Control.MOUSE_FILTER_PASS
		return
	_faces.picture(row, o)
	_man(row, o, role)
	UIKit.label(row, "%d a day" % int(o.wage), 14, INK).custom_minimum_size.x = 70
	var b := UIKit.button(row, "Pay off", func(): Officers.dismiss(role), 30.0)
	b.add_theme_font_size_override("font_size", 14)
	b.custom_minimum_size.x = 90
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = (port.call() as Dictionary).is_empty()
	if not Officers.has_berth(role, Game.ship_type): UIKit.label(_box, "        This ship has no such berth: he does nothing aboard her but draw his pay.", 13, RED)


func _offer(m: Dictionary) -> void:
	var row := _row()
	var a := UIKit.label(row, Officers.title(m.role, "").replace(" and ", " & "), 15, INK)
	a.custom_minimum_size.x = 170
	a.tooltip_text = Officers.info(m.role).blurb
	a.mouse_filter = Control.MOUSE_FILTER_PASS
	_faces.picture(row, m)
	_man(row, m, m.role)
	UIKit.label(row, "%d a day" % int(m.wage), 14, INK).custom_minimum_size.x = 70
	var berth := Officers.has_berth(m.role, Game.ship_type)
	var b := UIKit.button(row, "%d ducats" % int(m.fee) if berth else "no berth", func(): Officers.hire(m), 30.0)
	b.add_theme_font_size_override("font_size", 14)
	b.custom_minimum_size.x = 90
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = Game.gold < int(m.fee) or not berth
	b.tooltip_text = ("Sign him on" + (", in place of %s" % Officers.aboard(m.role).name if Game.officers.has(m.role) else "")) if berth else "This ship has no such berth."


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_box.add_child(row)
	return row


func _man(row: Container, o: Dictionary, role: String) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	UIKit.label(v, "%s%s   %s  %s" % [o.name, "  (%s)" % Officers.info(role).here if o.get("region", "") == "iberia" else "", stars(int(o.skill)), Officers.skill_name(int(o.skill))], 15, NAVY)
	var d := UIKit.label(v, Officers.does(role, int(o.skill)), 13, RED if int(o.skill) <= 1 else GREEN)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
