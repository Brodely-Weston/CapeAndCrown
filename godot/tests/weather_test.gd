extends SceneTree
## Headless check: weather bands, wind bending round a storm, cells moving and dispersing.
##   godot --headless -s tests/weather_test.gd
func _initialize() -> void:
	await process_frame
	var W = root.get_node("Weather")
	var Wo = root.get_node("World")
	W.focus = Vector2(3200, -760)
	for lvl in 6:
		W.force(lvl)
		print("force %d -> w=%.2f %s rain=%.2f sea=%.2f wind=%s" % [lvl, W.local, W.kind_name(W.local), W.rain_amount(W.local), W.sea_state(W.local), Wo.wind_at(3200, -760)])
	W.force(5)
	var c: Dictionary = W.cells[0]
	for d in [0, 400, 800, 1200, 1600]:
		var p: Vector2 = c.pos + Vector2(d, 0)
		print("  dist %4d m east of storm centre: w=%.2f %s wind=%s" % [d, W.intensity_at(p), W.kind_name(W.intensity_at(p)), Wo.wind_at(p.x, p.y)])
	W.cells.clear()
	W.base_override = -1.0
	var seen := {}
	for step in 4000:
		W._process(1.0)
		for k in W.cells:
			seen[k.id] = true
		if step % 500 == 0:
			print("t=%4ds cells=%d at focus: %s" % [step, W.cells.size(), W.kind_name(W.intensity_at(W.focus))])
	print("cells formed in 4000 s: ", seen.size())
	quit()
