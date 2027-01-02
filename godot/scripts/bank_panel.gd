extends CanvasLayer
## Stage 2.86: the money changer's of a town one can walk in, across the counter (scripts/bank_counter.gd).

var _title: Label
var _who: Label
var _purse: Label
var counter: BankCounter


func _ready() -> void:
	add_to_group("modal_ui")
	layer = 8
	visible = false
	UIKit.dim(self, 0.4)
	var p := UIKit.panel(960.0)
	add_child(p)
	var v := UIKit.vbox(p, 8)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	v.add_child(head)
	var names := UIKit.vbox(head, 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title = UIKit.label(names, "", 26, UIKit.NAVY)
	_who = UIKit.label(names, "", 14, UIKit.GOLD)
	_purse = UIKit.label(head, "", 17, UIKit.INK)
	UIKit.button(head, "Close  (Esc)", close, 36.0).add_theme_font_size_override("font_size", 16)
	counter = BankCounter.new()
	counter.custom_minimum_size = Vector2(0, 520)
	v.add_child(counter)
	Economy.player_money_changed.connect(func(): if visible: _count())


func open(port: Dictionary, who: String, part := 0) -> void:
	counter.port = port
	counter.part = part
	counter._said.text = ""
	_title.text = Money._cap(Money.house(port.nation)) if Money.bank_at(port.id) != "" else "The money changer"
	_who.text = who
	visible = true
	_count()
	counter.refresh()


func _count() -> void: _purse.text = "%s ducats" % PortScreen._thousands(Game.gold)


func close() -> void: visible = false
