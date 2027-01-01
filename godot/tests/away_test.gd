extends SceneTree
## Stage 2.84: silent while another window is in front, if it is asked for.
##   godot --headless --path . -s tests/away_test.gd
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	await process_frame
	var S := root.get_node("Settings")
	var was: bool = S.data.mute_away
	var quiet := func() -> bool: return AudioServer.is_bus_mute(AudioServer.get_bus_index("Master"))
	var out: Array = []
	for on: bool in [false, true]:
		S.data.mute_away = on
		root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT); out.append(quiet.call())
		root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN); out.append(quiet.call())
	S.data.mute_away = was
	print("away_test: ", "all well" if out == [false, false, true, false] else "WRONG %s" % [out])
	quit()
