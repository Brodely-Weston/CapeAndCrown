extends SceneTree
## Headless check of the merchant fleets: run an hour of simulated time and report arrivals, routes and any ship
## found over land.   godot --headless -s tests/merchants_test.gd
func _initialize() -> void:
	await process_frame
	var M = root.get_node("Merchants")
	var W = root.get_node("World")
	var kinds := {}
	var sizes := {}
	for f in M.fleets:
		kinds[f.kind] = kinds.get(f.kind, 0) + 1
		sizes[(f.types as Array).size()] = sizes.get((f.types as Array).size(), 0) + 1
	print("fleets ", M.fleets.size(), " kinds ", kinds, " sizes ", sizes)
	var aground := 0
	var routes := {}
	for step in 7200:
		M._process(0.5)
		if step % 20 == 0:
			for f in M.fleets:
				for pose in M.ship_poses(f):
					var p: Vector2 = pose[0]
					if W.height_at(p.x, p.y) > -0.5: aground += 1
				routes[f.from + ">" + f.to] = true
	print("after 3600 s: arrivals ", M.arrivals, ", distinct routes sailed ", routes.size(), ", ship-samples over land ", aground)
	for f in M.fleets:
		print("  ", M.describe(f).replace("\n", " | "))
	quit()
