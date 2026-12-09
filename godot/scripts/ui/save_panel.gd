extends Control
## Save / load slots. mode "save": pick a slot to write (the autosave slot can't be written by hand);
## mode "load": pick a filled slot to load. Each slot shows where, when and the play time.

signal closed
signal chose(slot: int)

var mode := "load"
var _list: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	UIKit.dim(self)
	var p := UIKit.panel(700)
	add_child(p)
	var v := UIKit.vbox(p, 10)
	UIKit.label(v, "Save Game" if mode == "save" else "Load Game", 34, UIKit.NAVY)
	_list = UIKit.vbox(v, 6)
	_fill()
	UIKit.button(v, "Back", func(): closed.emit(); queue_free())


func _fill() -> void:
	for c in _list.get_children():
		c.queue_free()
	for slot in SaveGame.SLOTS:
		if mode == "save" and slot == 0:
			continue
		var h := HBoxContainer.new()
		_list.add_child(h)
		var info := SaveGame.peek(slot)
		var b := Button.new()
		b.text = "%s:   %s" % [SaveGame.slot_name(slot), SaveGame.describe(info)]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(540, 42)
		b.add_theme_font_size_override("font_size", 15)
		b.disabled = mode == "load" and info.is_empty()
		b.pressed.connect(func(): chose.emit(slot))
		h.add_child(b)
		if not info.is_empty():
			var del := Button.new()
			del.text = "Delete"
			del.custom_minimum_size = Vector2(80, 42)
			del.pressed.connect(func():
				SaveGame.delete(slot)
				_fill())
			h.add_child(del)


func refresh() -> void:
	_fill()
