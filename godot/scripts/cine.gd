class_name Cine
extends CanvasLayer
## Stage 2.42: what the short scenes within the game share (scripts/waking.gd, the corsair's entrance in scripts/ambush.gd): the picture between two dark bars, a caption at its foot, the
## fade to black and back, and a clock that stops with the pause menu. The long films are scripts/prologue.gd.

const INK := Color(0.96, 0.92, 0.82)
const SHADOW := Color(0.04, 0.03, 0.02, 0.9)
const BAR := 0.12

var hold_keys := true              # no key or click does anything but Esc while it runs
var allow_pause := true
var hurry := false                 # (tests: every stretch of time is over at once)
var _bars: Array = []
var _caption: Label
var _black: ColorRect
var _hint: Label
var _said := 0


func _init() -> void:
	layer = 50
	var root := Control.new()
	root.name = "Picture"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	for top in [true, false]:
		var b := ColorRect.new()
		b.color = Color.BLACK
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.anchor_right = 1.0
		b.anchor_top = 0.0 if top else 1.0
		b.anchor_bottom = 0.0 if top else 1.0
		root.add_child(b)
		_bars.append(b)
	_caption = Label.new()
	_caption.add_theme_font_size_override("font_size", 25)
	_caption.add_theme_color_override("font_color", INK)
	_caption.add_theme_color_override("font_outline_color", SHADOW)
	_caption.add_theme_constant_override("outline_size", 5)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.modulate.a = 0.0
	root.add_child(_caption)
	_caption.anchor_left = 0.12; _caption.anchor_right = 0.88
	_caption.anchor_top = 0.885; _caption.anchor_bottom = 0.995
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.modulate.a = 0.0
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_black)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hint = hint(root)


## Stage 2.45: Space, in any film or scene: straight to its end.
static func skips(event: InputEvent) -> bool:
	return event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE


## "Space  Skip", small, in the corner of a picture.
static func hint(parent: Control) -> Label:
	var l := Label.new()
	l.text = "Space  —  skip"
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Color(INK, 0.6))
	l.add_theme_color_override("font_outline_color", SHADOW)
	l.add_theme_constant_override("outline_size", 4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	l.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	l.offset_right = -24.0
	l.offset_top = 18.0
	return l


var skipped := false

## All that is left of it happens at once, behind a black picture; what it leads to is as if it had been watched.
func skip() -> void:
	if skipped: return
	skipped = true
	hurry = true
	_said += 1
	_caption.modulate.a = 0.0
	_hint.visible = false
	black(true)


func _input(event: InputEvent) -> void:
	if hold_keys and skips(event) and not get_tree().paused:
		get_viewport().set_input_as_handled()
		skip()
		return
	if not hold_keys or not (event is InputEventKey or event is InputEventMouseButton) or not event.is_pressed(): return
	for a: String in ["pause", "cancel"]:
		if allow_pause and InputMap.has_action(a) and event.is_action_pressed(a): return
	get_viewport().set_input_as_handled()


## Every frame for so many seconds, `f` with how far along it is (0 .. 1).
func over(secs: float, f := Callable()) -> void:
	var t := 0.0
	while true:
		await get_tree().process_frame
		if get_tree().paused: continue
		t += get_process_delta_time()
		var u := 1.0 if hurry or secs <= 0.0 else clampf(t / secs, 0.0, 1.0)
		if f.is_valid(): f.call(u)
		if u >= 1.0: return


func bars(on: bool, secs := 0.6) -> void:
	var to := BAR if on else 0.0
	if secs <= 0.0:
		_bars[0].anchor_bottom = to
		_bars[1].anchor_top = 1.0 - to
		return
	var tw := create_tween().set_parallel()
	tw.tween_property(_bars[0], "anchor_bottom", to, secs).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_bars[1], "anchor_top", 1.0 - to, secs).set_trans(Tween.TRANS_SINE)


## A caption, for so many seconds (0: as long as it takes to read).
func say(text: String, secs := 0.0) -> void:
	if skipped: return
	_said += 1
	var mine := _said
	if secs <= 0.0: secs = 2.3 + text.length() * 0.052
	_caption.text = text
	_caption.modulate.a = 0.0
	await over(secs, func(u: float) -> void:
		if mine == _said: _caption.modulate.a = clampf(minf(u * secs / 0.5, (1.0 - u) * secs / 0.4), 0.0, 1.0))


func fade(to: float, secs := 0.7) -> void:
	if skipped: return                    # (it stays black till whoever plays it is done)
	var from := _black.modulate.a
	await over(secs, func(u: float) -> void: _black.modulate.a = lerpf(from, to, u))


func black(on: bool) -> void:
	_black.modulate.a = 1.0 if on else 0.0


static func ease_io(u: float) -> float:
	return u * u * (3.0 - 2.0 * u)
