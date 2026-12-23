extends CanvasLayer
## Stage 1.83: what the captain wears (O, or "Clothes" in port). He stands on the left as he looks now; beside him the eight
## places a garment goes, from the skin out, and below them his sea chest. Click a place to see what in the chest goes there.
## Looking is possible anywhere, changing only at home or an outfitter's ashore, or in port (`place` says where he is; Clothing.why_not).

signal changed                  # he has put something on, or taken it off

const INK := UIKit.INK
const NAVY := UIKit.NAVY
const GOLD := UIKit.GOLD
const RED := Color(0.62, 0.16, 0.1)
const TILE := Vector2(268, 44)
const Fittings := preload("res://scripts/fittings_panel.gd")

var place := func() -> String: return ""      # where he is that he may change: "outfitter", "home", "port", or "" nowhere of the sort
var _slots: GridContainer
var _chest: VBoxContainer
var _note: Label
var _slot := ""
var _view: SubViewport
var _figure: Dictionary = {}
var _yaw := 0.35
var _t := 0.0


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
	UIKit.label(head, "The captain's clothes", 26, NAVY).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.button(head, "Close  (O)", close, 36.0)
	_note = UIKit.label(v, "", 14, RED)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18)
	v.add_child(cols)
	cols.add_child(_mirror())
	var right := UIKit.vbox(cols, 8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slots = GridContainer.new()
	_slots.columns = 2
	_slots.add_theme_constant_override("h_separation", 10)
	_slots.add_theme_constant_override("v_separation", 6)
	right.add_child(_slots)
	right.add_child(HSeparator.new())
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 236)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(sc)
	_chest = UIKit.vbox(sc, 4)
	_chest.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## The captain as he looks, in a small world of his own; drag to turn him round.
func _mirror() -> Control:
	var box := SubViewportContainer.new()
	box.custom_minimum_size = Vector2(300, 480)
	box.stretch = true
	box.tooltip_text = "Drag to turn him round"
	box.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT: _yaw += e.relative.x * 0.012)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	box.add_child(_view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.80, 0.74, 0.60)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.92, 0.90, 0.92)
	env.environment.ambient_light_energy = 0.6
	_view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 152, 0)
	sun.light_energy = 0.8
	_view.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 26.0
	cam.position = Vector3(0, 1.0, -4.5)
	cam.rotation = Vector3(-0.02, PI, 0)
	_view.add_child(cam)
	return box


func toggle() -> void:
	if visible: close()
	else: open()


func open() -> void:
	visible = true
	_slot = ""
	_yaw = 0.35
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	refresh()


func close() -> void:
	visible = false
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if not _figure.is_empty():
		_figure.node.queue_free()
		_figure = {}


func _process(delta: float) -> void:
	if not visible or _figure.is_empty(): return
	_t += delta
	_figure.node.rotation.y = _yaw
	CharacterRig.walk_pose(_figure, 0.0, 0.0, _t)
	CharacterRig.face_update(_figure, delta, _t)
	CharacterRig.cloth_update(_figure)


func _changed() -> void:
	changed.emit()
	Quests.note("clothes")
	refresh()


func _choose(slot: String) -> void:
	_slot = "" if slot == _slot else slot
	refresh()


func refresh() -> void:
	if _figure.is_empty():
		_figure = CharacterRig.spawn(Clothing.look_of_captain())
		var rng := RandomNumberGenerator.new()
		rng.seed = 1502                                    # (the same face as the captain's own: player.gd)
		CharacterRig.randomize_face(_figure, rng, "calm")
		_view.add_child(_figure.node)
	else:
		_figure.look.wear = Game.clothes.duplicate(true)
		CharacterRig._dress(_figure)
	var why := Clothing.why_not(String(place.call()))
	_note.text = why
	_note.visible = why != ""
	for c in _slots.get_children() + _chest.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	for s: Dictionary in Clothing.slots():
		var g: Dictionary = Game.clothes.get(s.id, {})
		var b := Button.new()
		b.custom_minimum_size = TILE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.button_pressed = s.id == _slot
		b.add_theme_font_size_override("font_size", 14)
		b.text = "%s:  %s" % [s.name, Clothing.label(g.id) if not g.is_empty() else "—"]
		b.clip_text = true
		Fittings._dress(b, not g.is_empty(), b.button_pressed)
		b.pressed.connect(_choose.bind(String(s.id)))
		if not g.is_empty(): _swatches(b, g, true)
		_slots.add_child(b)
	_fill_chest(why == "")


## The garment's colours, as small patches.
func _swatches(on: Control, g: Dictionary, right: bool) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 2)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for c: Color in g.col.slice(0, 3):
		var r := ColorRect.new()
		r.color = c
		r.custom_minimum_size = Vector2(12, 20)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(r)
	on.add_child(h)
	if right:
		h.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 10)


func _fill_chest(can: bool) -> void:
	var name_of := {}
	for s: Dictionary in Clothing.slots(): name_of[s.id] = String(s.name)
	var head := HBoxContainer.new()
	_chest.add_child(head)
	UIKit.label(head, "In his sea chest" + (" — %s" % name_of[_slot].to_lower() if _slot != "" else ""), 16, GOLD).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _slot != "" and Game.clothes.has(_slot):
		var off := UIKit.button(head, "Take off the %s" % Clothing.label(Game.clothes[_slot].id).to_lower(), func():
			Clothing.take_off(_slot)
			_changed(), 30.0)
		off.add_theme_font_size_override("font_size", 14)
		off.disabled = not can or Clothing.must_wear(_slot)
		if Clothing.must_wear(_slot): off.tooltip_text = "He can change this for another, but not go without."
	var any := false
	for i in Game.wardrobe.size():
		var g: Dictionary = Game.wardrobe[i]
		var slot := Clothing.slot_of(g.id)
		if _slot != "" and slot != _slot: continue
		any = true
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_chest.add_child(row)
		_swatches(row, g, false)
		UIKit.label(row, "%s   ·   %s" % [Clothing.label(g.id), name_of.get(slot, slot).to_lower()], 14, INK).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b := UIKit.button(row, "Put on", func():
			Clothing.put_on(i)
			_changed(), 30.0)
		b.add_theme_font_size_override("font_size", 14)
		b.custom_minimum_size.x = 80.0
		b.disabled = not can
	if not any:
		UIKit.label(_chest, "Nothing in the chest%s." % (" that goes there" if _slot != "" else ""), 14, INK)
