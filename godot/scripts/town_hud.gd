extends CanvasLayer
## Town HUD: location card, building banner, interaction prompt, speech box, minimap, help.

const INK := Color(0.17, 0.12, 0.07)
const PAPER := Color(0.96, 0.92, 0.82, 0.94)
const GOLD := Color(0.54, 0.41, 0.23)

signal map_wanted

var _place: Label
var _sub: Label
var _banner: Label
var _banner_t := 0.0
var _prompt: Label
var _dialog: PanelContainer
var portrait: Portraits
var _d_name: Label
var _d_text: Label
var _help: Label
var _d_opts: VBoxContainer
var _d_foot: Label
var _fit := 0
var _opts: Array = []            # what the captain may answer: [[text, what it does]] (Stage 1.86)
var minimap: Control


func _ready() -> void:
	var card := _panel(Vector2(18, 16))
	var v := VBoxContainer.new()
	card.add_child(v)
	_place = _label(v, 26, Color(0.09, 0.2, 0.32))
	_sub = _label(v, 14, Color(0.6, 0.45, 0.15))
	_banner = Label.new()
	_banner.add_theme_font_size_override("font_size", 34)
	_banner.add_theme_color_override("font_color", Color(1, 0.97, 0.88))
	_banner.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.04))
	_banner.add_theme_constant_override("outline_size", 10)
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.position.y = 70
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_banner)
	_prompt = Label.new()
	_prompt.add_theme_font_size_override("font_size", 22)
	_prompt.add_theme_color_override("font_color", Color(1, 0.97, 0.88))
	_prompt.add_theme_color_override("font_outline_color", Color(0.1, 0.07, 0.04))
	_prompt.add_theme_constant_override("outline_size", 8)
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.position.y = -250
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_prompt)
	# speech box
	_dialog = PanelContainer.new()
	_dialog.add_theme_stylebox_override("panel", _box())
	_dialog.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_dialog.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_dialog.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_dialog.position.y = -84
	_dialog.custom_minimum_size = Vector2(760, 0)
	add_child(_dialog)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 6)
	var dh := HBoxContainer.new()                                   # (Stage 1.92: whoever is speaking, beside what he says)
	dh.add_theme_constant_override("separation", 16)
	_dialog.add_child(dh)
	portrait = Portraits.new()
	dh.add_child(portrait)
	dh.add_child(dv)
	_d_name = _label(dv, 20, Color(0.09, 0.2, 0.32))
	_d_text = _label(dv, 18, INK)
	_d_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_d_text.custom_minimum_size = Vector2(700, 0)
	_d_opts = VBoxContainer.new()
	_d_opts.add_theme_constant_override("separation", 4)
	dv.add_child(_d_opts)
	_d_foot = _label(dv, 13, Color(INK, 0.55))
	_dialog.visible = false
	# minimap
	var mp := _panel(Vector2.ZERO)
	mp.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	mp.offset_left = -318
	mp.offset_right = -16
	mp.offset_top = 16
	mp.offset_bottom = 211
	var how := _panel(Vector2(18, 100))                          # Stage 1.89: how the captain is
	how.add_child(ConditionBars.new())
	minimap = preload("res://scripts/town_minimap.gd").new()
	minimap.custom_minimum_size = Vector2(270, 175)
	minimap.tooltip_text = "The whole town  (M)"
	minimap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	minimap.gui_input.connect(func(e: InputEvent): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: map_wanted.emit())
	mp.add_child(minimap)
	var qt := preload("res://scripts/quest_tracker.gd").new()
	add_child(qt)
	qt.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	qt.offset_left = -318
	qt.offset_right = -20
	qt.offset_top = 224
	# help
	_help = Label.new()
	_help.add_theme_font_size_override("font_size", 15)
	_help.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	_help.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_help.add_theme_constant_override("outline_size", 5)
	_help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_help.position = Vector2(18, -64)
	_help.text = "WASD walk  ·  Shift run  ·  X stoop  ·  Space jump, climb  ·  F talk, doors, ship  ·  M map  ·  J journal  ·  P belongings  ·  O clothes  ·  drag mouse to look  ·  wheel zoom  ·  V through his eyes  ·  C reset camera  ·  H hide help"
	add_child(_help)


## The screen goes dark, `text` on it; `mid` is done meanwhile; and light again.
func fade_through(text: String, mid: Callable, after := Callable()) -> void:
	var c := ColorRect.new()
	c.color = Color(0.03, 0.03, 0.06)
	c.modulate.a = 0.0
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", Color(0.95, 0.9, 0.78))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c.add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tw := create_tween()
	tw.tween_property(c, "modulate:a", 1.0, 0.7)
	tw.tween_callback(mid)
	tw.tween_interval(1.3)
	tw.tween_property(c, "modulate:a", 0.0, 0.9)
	tw.tween_callback(func():
		c.queue_free()
		if after.is_valid(): after.call())


func _panel(pos: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box())
	p.position = pos
	add_child(p)
	return p


func _box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPER
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 16; sb.content_margin_right = 16; sb.content_margin_top = 10; sb.content_margin_bottom = 10
	return sb


func _label(parent: Node, size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l


func set_place(title: String, sub: String) -> void:
	_place.text = title
	_sub.text = sub


func banner(text: String) -> void:
	_banner.text = text
	_banner_t = 2.5


func set_prompt(text: String) -> void:
	_prompt.text = text


## options: [[text, Callable]], picked with the mouse or 1, 2, 3...
## person: the one who says it, for his picture ({}: nobody does), and in what mood.
func show_dialog(who: String, text: String, options: Array = [], person := {}, mood := "") -> void:
	portrait.show_person(person, mood)
	_d_name.text = who
	_d_text.text = text
	_opts = options
	for c in _d_opts.get_children():
		_d_opts.remove_child(c)
		c.queue_free()
	for i in options.size():
		var b := UIKit.button(_d_opts, "%d   %s" % [i + 1, options[i][0]], choose.bind(i), 34.0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 16)
	_d_foot.text = "F / Esc — close" if options.is_empty() else "%s or click to answer   ·   F / Esc — close" % ("1" if options.size() == 1 else "1-%d" % options.size())
	_dialog.visible = true
	_fit = 3


func choose(i: int) -> void:
	if _dialog.visible and i >= 0 and i < _opts.size(): (_opts[i][1] as Callable).call()


func hide_dialog() -> void:
	_dialog.visible = false


func dialog_open() -> bool:
	return _dialog.visible


func toggle_help() -> void:
	_help.visible = not _help.visible


func _process(delta: float) -> void:
	if _fit > 0:                       # (wrapped lines are known only once the box has its width)
		_fit -= 1
		_dialog.reset_size()
	_banner_t -= delta
	_banner.modulate.a = clampf(_banner_t / 0.6, 0.0, 1.0)
	_prompt.visible = not _dialog.visible
