extends CanvasLayer
## In-game menu (Esc): Resume, Save, Load, Settings, Main Menu, Quit. The game is paused while it is open.
## The scene that owns it provides save_state() -> Dictionary and save_label() -> String (SaveGame.write).
## F5 quick-saves to slot 1 and F9 loads the newest save, from anywhere in the game.

var host: Node
var _root: Control
var _box: VBoxContainer
var _save: Button
var _free: Button


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	UIKit.dim(_root)
	var p := UIKit.panel(380)
	_root.add_child(p)
	_box = UIKit.vbox(p, 10)
	UIKit.label(_box, "Paused", 34, UIKit.NAVY)
	UIKit.button(_box, "Resume", close)
	_save = UIKit.button(_box, "Save Game", func(): _open_saves("save"))
	UIKit.button(_box, "Load Game", func(): _open_saves("load"))
	_free = UIKit.button(_box, "Unstuck", func():                      # Stage 2.76
		close()
		host.unstick())
	UIKit.button(_box, "Settings", _open_settings)
	UIKit.button(_box, "Main Menu", _to_menu)
	UIKit.button(_box, "Quit to Desktop", func(): get_tree().quit())
	_root.visible = false
	_root.add_to_group("modal_ui")


func is_open() -> bool:
	return _root.visible


func open() -> void:
	_root.visible = true
	_save.disabled = host != null and host.get("prologue") != null      # nothing to save yet: the prologue film is on
	_free.visible = host != null and host.has_method("unstick")
	_free.disabled = _save.disabled
	_free.tooltip_text = "Puts you back on the quay" if host != null and host.name.to_lower().begins_with("town") else "Puts your ship into open water near by"
	get_tree().paused = true


func close() -> void:
	for c in _root.get_children():
		if c is Control and (c.has_signal("closed")):
			c.queue_free()
	_root.visible = false
	get_tree().paused = false


func toggle() -> void:
	if is_open():
		# Esc steps back out of a sub-panel first
		for c in _root.get_children():
			if c.has_signal("closed"):
				c.queue_free()
				return
		close()
	else:
		open()


func _open_saves(mode: String) -> void:
	var sp := preload("res://scripts/ui/save_panel.gd").new()
	sp.mode = mode
	sp.chose.connect(func(slot: int):
		if mode == "save":
			quick_save(slot)
			sp.refresh()
		else:
			get_tree().paused = false
			SaveGame.load_slot(slot))
	_root.add_child(sp)


func _open_settings() -> void:
	_root.add_child(preload("res://scripts/ui/settings_panel.gd").new())


func _to_menu() -> void:
	get_tree().paused = false
	Game.travel("res://scenes/menu.tscn", "Cape & Crown")


func quick_save(slot := 1) -> void:
	if host == null:
		return
	var ok := SaveGame.write(slot, host.save_state(), host.save_label())
	if host.has_method("notify"):
		host.notify(("Game saved (%s)." % SaveGame.slot_name(slot)) if ok else "Could not save the game.")


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match (event as InputEventKey).physical_keycode:
		KEY_F5:
			if not is_open():
				quick_save(1)
				get_viewport().set_input_as_handled()
		KEY_F9:
			var s := SaveGame.latest()
			if s >= 0:
				get_tree().paused = false
				SaveGame.load_slot(s)
				get_viewport().set_input_as_handled()
