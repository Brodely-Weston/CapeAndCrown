extends CanvasLayer
## Stage 1.89: what somebody has to sell, over the counter or the stall (data/items.json: shops). So much of each is put out in the
## morning; when it is gone it is gone till the next.

const INK := UIKit.INK
const NAVY := UIKit.NAVY
const GOLD := UIKit.GOLD
const RED := Color(0.62, 0.16, 0.1)
const GREEN := Color(0.15, 0.42, 0.18)

var shop := ""
var _title: Label
var _who: Label
var _purse: Label
var _rows: VBoxContainer
var _said: Label


func _ready() -> void:
	add_to_group("modal_ui")
	layer = 8
	visible = false
	UIKit.dim(self, 0.4)
	var p := UIKit.panel(900.0)
	add_child(p)
	var v := UIKit.vbox(p, 8)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	var names := UIKit.vbox(head, 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title = UIKit.label(names, "", 26, NAVY)
	_who = UIKit.label(names, "", 14, GOLD)
	_purse = UIKit.label(head, "", 17, INK)
	UIKit.button(head, "Close  (Esc)", close, 36.0).add_theme_font_size_override("font_size", 16)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 520)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_rows = UIKit.vbox(sc, 6)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_said = UIKit.label(v, "", 15, GREEN)
	Inventory.changed.connect(func(): if visible: refresh())


func open(id: String, who: String, share := 1.0) -> void:
	Inventory.share = share
	shop = id
	_title.text = Inventory.D.shops[id].name
	_who.text = who
	_said.text = ""
	visible = true
	refresh()


func close() -> void:
	visible = false
	Inventory.share = 1.0


func refresh() -> void:
	_purse.text = "%d ducats" % Game.gold
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	for s: Array in Inventory.stock(shop):
		var id: String = s[0]
		var it := Inventory.item(id)
		var p := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.99, 0.95, 0.84)
		sb.border_color = Color(UIKit.EDGE, 0.6)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(6)
		sb.set_content_margin_all(6)
		p.add_theme_stylebox_override("panel", sb)
		_rows.add_child(p)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		p.add_child(h)
		var t := TextureRect.new()
		t.texture = Inventory.icon(id)
		t.custom_minimum_size = Vector2(72, 72)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(t)
		var words := UIKit.vbox(h, 1)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.label(words, it.name, 18, NAVY)
		for l: Label in [UIKit.label(words, it.text, 13, INK), UIKit.label(words, "   ·   ".join(Inventory.effects(id)), 13, GREEN)]:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size = Vector2(440, 0)
		var side := UIKit.vbox(h, 2)
		side.custom_minimum_size = Vector2(120, 0)
		UIKit.label(side, "%d ducat%s" % [Inventory.price(id), "" if Inventory.price(id) == 1 else "s"], 17, GOLD)
		if Inventory.price(id) < int(it.price): UIKit.label(side, "for you (others %d)" % int(it.price), 12, GREEN)
		UIKit.label(side, "%d left today" % int(s[1]) if int(s[1]) > 0 else "sold out today", 12, Color(INK, 0.7))
		var have := Inventory.count(id)
		if have > 0: UIKit.label(side, "you have %d" % have, 12, Color(INK, 0.7))
		var acts := UIKit.vbox(h, 4)
		acts.custom_minimum_size = Vector2(104, 0)
		acts.alignment = BoxContainer.ALIGNMENT_CENTER
		for n: int in ([1, 5] if int(it.stack) > 1 else [1]):
			var b := UIKit.button(acts, "Buy %d" % n if int(it.stack) > 1 else "Buy", _buy.bind(id, n), 32.0)
			b.add_theme_font_size_override("font_size", 15)
			b.focus_mode = Control.FOCUS_NONE
			var why := Inventory.why_not_buy(shop, id, n)
			b.disabled = why != ""
			b.tooltip_text = why
			if n == 1 and why != "": UIKit.label(side, why, 12, RED)


func _buy(id: String, n: int) -> void:
	if Inventory.buy(shop, id, n): _said.text = "%s%s: it's among your belongings  (P)." % [Inventory.item(id).name, "" if n == 1 else " ×%d" % n]
