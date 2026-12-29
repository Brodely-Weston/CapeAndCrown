extends CanvasLayer
## Stage 2.44: the shipyard and the gunfoundry of a town one can walk in, across the counter: hulls, armour and sails of the one, guns and shot of the other. (Elsewhere they are tabs of the
## port screen.) Opened by whoever keeps the house (scripts/town.gd).

signal ship_taken(id: String)
signal order                     # a ship built to order
signal components

const INK := UIKit.INK
const NAVY := UIKit.NAVY

var _title: Label
var _who: Label
var _purse: Label
var _tabs: TabContainer
var _ships: ShipCounter
var _yard: YardCounter
var _guns: GunCounter
var _order: Button
var port := {}
var share := 1.0                 # of the price, from who is behind the counter (Stage 2.55: Friends.share)


func _ready() -> void:
	add_to_group("modal_ui")
	layer = 8
	visible = false
	UIKit.dim(self, 0.45)
	var p := UIKit.panel(1100.0)
	add_child(p)
	var v := UIKit.vbox(p, 8)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	v.add_child(head)
	var names := UIKit.vbox(head, 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title = UIKit.label(names, "", 26, NAVY)
	_who = UIKit.label(names, "", 14, UIKit.GOLD)
	_purse = UIKit.label(head, "", 17, INK)
	_order = UIKit.button(head, "", func(): order.emit(), 36.0)
	UIKit.button(head, "Close  (Esc)", close, 36.0)
	for b: Button in [_order, head.get_child(-1)]: b.add_theme_font_size_override("font_size", 15)
	_tabs = TabContainer.new()
	_tabs.custom_minimum_size = Vector2(0, 520)
	var page := StyleBoxFlat.new()
	page.bg_color = Color(0.99, 0.96, 0.88)
	page.border_color = UIKit.EDGE
	page.set_border_width_all(1)
	page.set_corner_radius_all(6)
	page.set_content_margin_all(12)
	_tabs.add_theme_stylebox_override("panel", page)
	_tabs.add_theme_font_size_override("font_size", 16)
	v.add_child(_tabs)
	_ships = ShipCounter.new()
	_ships.name = "Ships"
	_ships.selected.connect(func(id: String): ship_taken.emit(id))
	_tabs.add_child(_ships)
	_yard = YardCounter.new()
	_guns = GunCounter.new()
	for c: Array in [["Armour and sails", _yard], ["Guns and shot", _guns]]:
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.add_child(c[1])
		if c[1] != _guns:
			sc.name = c[0]
			_tabs.add_child(sc)
			continue
		# (Stage 2.53: beside the guns, the ship they are for)
		var two := HBoxContainer.new()
		two.name = c[0]
		two.add_theme_constant_override("separation", 14)
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		two.add_child(sc)
		two.add_child(VSeparator.new())
		var hers := ScrollContainer.new()
		hers.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		hers.custom_minimum_size.x = 290.0
		two.add_child(hers)
		_guns.side = UIKit.vbox(hers, 6)
		_tabs.add_child(two)
	_yard.fit.connect(func(): components.emit())
	_guns.fit.connect(func(): components.emit())
	_tabs.tab_changed.connect(func(_i: int): refresh())
	Economy.player_money_changed.connect(func(): if visible: refresh())
	Fleet.changed.connect(func(): if visible: refresh.call_deferred())


## what: "yard" or "guns".
func open(what: String, port_: Dictionary, title: String, who: String) -> void:
	port = port_
	_title.text = title
	_who.text = who
	_yard.port = port
	_guns.port = port
	_guns.slot = -1
	_guns.share = share
	_yard.share = share
	_guns.word = ""
	_tabs.set_tab_hidden(0, what != "yard")
	_tabs.set_tab_hidden(1, what != "yard")
	_tabs.set_tab_hidden(2, what != "guns")
	_order.visible = what == "yard" and Shipwright.builds_at(port.id)
	if what == "yard":
		_ships.build(port)
		_ships.look_at_ship(Game.ship_type)
	_tabs.current_tab = 0 if what == "yard" else 2
	visible = true
	refresh()


func close() -> void:
	visible = false


func refresh() -> void:
	_purse.text = ("%d%% off, for a friend   ·   " % roundi((1.0 - share) * 100.0) if share < 1.0 else "") + "%s ducats" % PortScreen._thousands(Game.gold)
	var n := Shipwright.ready_at(port.id)
	_order.text = "Fetch your new ship" if n == 1 else ("Fetch your %d new ships" % n if n > 1 else "Have a ship built to order")
	match _tabs.current_tab:
		0: _ships.refresh()
		1: _yard.refresh()
		2: _guns.refresh()
