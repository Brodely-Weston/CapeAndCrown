extends SceneTree
## Stage 2.21: the sea has a volume of its own, and is heard whatever else is.
##   godot --headless --path godot -s tests/sea_sound_test.gd
var bad := 0
func ok(c: bool, what: String) -> void:
	print(("  ok   " if c else "  FAIL ") + what)
	if not c: bad += 1


func _initialize() -> void: _run()


func _run() -> void:
	await process_frame
	var S = root.get_node("Settings"); var Mu = root.get_node("Music")
	var bus := AudioServer.get_bus_index("Sea")
	ok(bus >= 0 and AudioServer.get_bus_send(bus) == &"World", "the sea has its own bus")
	var m: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	var L = root.get_node_or_null("Loading")
	for i in 900:
		await process_frame
		if L == null or not L.active: break
	for i in 60: await process_frame
	var sh = m.ship; var sea = m.get_node("SeaAudio")
	sh.docked = false
	sh.position = Vector3(-2600, 0, -300)                       # out on the ocean
	for i in 30: await process_frame
	ok(sea._bed.playing and sea._bed.bus == &"Sea", "its bed is playing on it")
	# with a tune on
	Mu.enabled = true
	Mu._play("blue_water")
	for i in 90: await process_frame
	ok(Mu.playing() and not Mu.let_ambient(), "a tune plays and the birds and the crew are quiet")
	var n: int = sea.heard; var db: float = sea._bed.volume_db; var own := 0
	for i in 900:                                              # half a minute
		await process_frame
		if not Mu.playing(): Mu._play("blue_water")
	for c in sea.get_children(): if c is AudioStreamPlayer3D: own += 1
	ok(sea.heard - n >= 4, "%d waves in half a minute of music" % (sea.heard - n))
	ok(sea._bed.volume_db >= -13.5, "and the sea draws back for nothing (%.1f dB, was %.1f)" % [sea._bed.volume_db, db])
	# the water along her side
	var A = load("res://scripts/sea_audio.gd")
	ok(A.wash(0.0)[0] < -50.0 and A.wash(4.0)[0] < A.wash(10.0)[0] and A.wash(10.0)[1] > A.wash(4.0)[1], "her wash: none lying still, louder and higher with speed %s %s" % [A.wash(4.0), A.wash(10.0)])
	# volumes apart
	var keep: Dictionary = S.data.duplicate()
	S.data.ambience = 0.0; S.data.sea = 0.5; S.apply()
	ok(AudioServer.is_bus_mute(AudioServer.get_bus_index("Ambience")) and not AudioServer.is_bus_mute(bus), "ambience off, the sea on")
	S.data.ambience = 0.5; S.data.sea = 0.0; S.apply()
	ok(AudioServer.is_bus_mute(bus) and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Ambience")), "and the other way about")
	S.data = keep; S.apply()
	paused = true
	for i in 5: await process_frame
	ok(not sea.can_process(), "the game paused, so is the sea")
	paused = false
	print("SEA SOUND: ", "ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit(0 if bad == 0 else 1)
