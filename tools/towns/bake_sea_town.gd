extends SceneTree
## Stage 2.29: a town laid out for walking (data/town_layouts.json), noted down for the open world, so that what is seen from the sea is the
## very town one walks into: every building in its place at its height, its streets and squares, its ground. scripts/sea_town.gd raises it
## from this, with the light models of assets/towns/sea_<kit>.glb (tools/blender/build_sea_kit.py). To be run again whenever the town's
## plan, its kit or the terrain under it changes (tests/port_towns_test.gd says when it is out of date):
##   godot --headless --path godot -s ../tools/towns/bake_sea_town.gd [-- lisbon]      ->  godot/data/sea_towns/<port>.res


func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	var a := OS.get_cmdline_user_args()
	G.port_id = a[0] if a.size() else "lisbon"
	G.arrival = "in_town"
	G.minutes = 600.0
	G.time_scale = 0.0
	change_scene_to_file("res://scenes/town.tscn")
	await process_frame
	await process_frame
	var s: Node = current_scene
	while not s.ready_to_play: await process_frame
	var d: Dictionary = load("res://scripts/sea_town.gd").note(s.town)
	DirAccess.make_dir_recursive_absolute("res://data/sea_towns")
	var r := Resource.new()
	r.set_meta("town", d)
	var path := "res://data/sea_towns/%s.res" % d.pid
	print("BAKED %s: %d kinds, %d buildings, %d pieces; %s" % [path, d.items.size(), d.count, d.pieces, error_string(ResourceSaver.save(r, path, ResourceSaver.FLAG_COMPRESS))])
	quit()
