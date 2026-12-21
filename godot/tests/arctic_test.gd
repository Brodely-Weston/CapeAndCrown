extends SceneTree
## Stage 1.66: the Arctic and the pack ice. The map runs to 85 N; the ice is ground to the routing grid and to a keel,
## so it shuts every Arctic passage of 1502 -- the North-East (the Kara Gates, Yugorsky Shar, Vilkitsky Strait) and the
## North-West (Lancaster Sound, Bellot Strait, Fury and Hecla, Dolphin and Union) -- while the Norwegian and Barents
## seas, Svalbard's west coast, Denmark Strait, Davis Strait and Bering Strait stay open. No route between the North
## Atlantic and the Pacific goes round by the north, the Pacific beyond the seam stays a sea of its own (no North-West
## Passage joins it to the Atlantic), and the northern ports still trade among themselves.
##   godot --headless -s tests/arctic_test.gd
const SHUT := [["Kara Gates", 58.6, 70.45], ["Yugorsky Shar", 60.6, 69.75], ["Vilkitsky Strait", 104.0, 77.9],
	["Lancaster Sound", -82.0, 74.3], ["Bellot Strait", -94.6, 72.0], ["Fury and Hecla Strait", -84.0, 69.85],
	["Dolphin and Union Strait", -114.5, 69.15], ["the Pole sea", 0.0, 84.0], ["the Laptev Sea", 125.0, 75.0],
	["the Beaufort Sea", -140.0, 71.5], ["Nares Strait", -70.0, 79.5]]
const OPEN := [["the Norwegian Sea", 3.0, 68.0], ["the Barents Sea", 35.0, 73.0], ["off Svalbard's west coast", 10.0, 78.3],
	["Denmark Strait", -26.0, 66.6], ["Davis Strait", -57.0, 66.0], ["Bering Strait", -168.8, 65.9],
	["the White Sea mouth", 41.0, 66.6], ["the Pechora Sea", 54.0, 69.6], ["off Vardo", 32.0, 70.6]]
const PAIRS := [["vardo", "bergen"], ["vardo", "kholmogory"], ["pustozersk", "kholmogory"], ["hafnarfjordur", "bergen"],
	["torshavn", "vagan"], ["bonavista", "hafnarfjordur"]]
const LONG := [["yoichi", "vardo"], ["soya", "bergen"], ["shiranushi", "bonavista"], ["akkeshi", "hafnarfjordur"]]

func _initialize() -> void:
	await process_frame
	var M = root.get_node("Merchants")
	var W = root.get_node("World")
	while not M.ready_done: await process_frame
	var problems: Array = []
	var top: float = W.latitude(W.z0)
	print("ARCTIC map top %.1f N" % top)
	if top < 84.5: problems.append("the map stops at %.1f N" % top)
	for s in SHUT:
		var p := Vector2((float(s[1]) + 20.0) * W.DEG, -(float(s[2]) - 36.0) * W.DEG)
		var c: Vector2i = M._cell_of(p)
		var open: bool = M._grid[c.y * M._gw + c.x] != 0
		print("ARCTIC shut %-26s h %.1f, route cell %s" % [s[0], W.height_at(p.x, p.y), "OPEN" if open else "closed"])
		if open or W.height_at(p.x, p.y) < -0.5: problems.append("%s is open" % s[0])
	for s in OPEN:
		var p := Vector2((float(s[1]) + 20.0) * W.DEG, -(float(s[2]) - 36.0) * W.DEG)
		var c: Vector2i = M._cell_of(p)
		var open: bool = M._grid[c.y * M._gw + c.x] != 0
		print("ARCTIC open %-26s h %.1f, route cell %s" % [s[0], W.height_at(p.x, p.y), "open" if open else "CLOSED"])
		if not open: problems.append("%s is shut" % s[0])
	# the Pacific beyond the seam stays apart (a North-West Passage would join it to the Atlantic's sea)
	var sk: Dictionary = W.port_by_id("skidegate")
	var bv: Dictionary = W.port_by_id("bonavista")
	print("ARCTIC seas: skidegate %s, bonavista %s" % [sk.get("sea"), bv.get("sea")])
	if sk.get("sea") == bv.get("sea"): problems.append("the Pacific beyond the seam joins the Atlantic")
	for pr in PAIRS:
		var pth: PackedVector2Array = M.route_path(pr[0], pr[1], false)
		var mx := -90.0
		for q in pth: mx = maxf(mx, W.latitude(q.y))
		print("ARCTIC route %s -> %s: %d points, furthest north %.1f" % [pr[0], pr[1], pth.size(), mx])
		if pth.size() < 2: problems.append("no route %s -> %s" % pr)
	for pr in LONG:
		var pth: PackedVector2Array = M.route_path(pr[0], pr[1], false)
		var mx := -90.0
		var L := 0.0
		for i in pth.size():
			mx = maxf(mx, W.latitude(pth[i].y))
			if i > 0: L += pth[i - 1].distance_to(pth[i])
		print("ARCTIC long route %s -> %s: %.0f km, furthest north %.1f" % [pr[0], pr[1], L / 1000.0, mx])
		if pth.size() < 2: problems.append("no route %s -> %s" % pr)
		elif mx > 71.5: problems.append("%s -> %s goes round by the north (%.1f N)" % [pr[0], pr[1], mx])
	print("ARCTIC PROBLEMS %s" % [problems])
	quit()
