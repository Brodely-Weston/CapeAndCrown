extends SceneTree
## Stage 2.19: the encyclopedia. Everything in the game has its entry, with a text, a picture and (ships) the years it sailed; every page opens; links lead somewhere; the search finds things
## whatever their accents; it opens from the settings, the start menu's and the pause menu's, closes with Esc alone, and leaves the game paused.
##   godot --headless --path godot --fixed-fps 30 -s tests/encyclopedia_test.gd
var bad := 0

func ok(c: bool, what: String) -> void:
	print(("ok    " if c else "FAIL  ") + what)
	if not c: bad += 1

func _initialize() -> void: _run.call_deferred()

func esc() -> void:
	for down in [true, false]:
		var k := InputEventKey.new()
		k.keycode = KEY_ESCAPE
		k.physical_keycode = KEY_ESCAPE
		k.pressed = down
		root.push_input(k)
		await process_frame

func _run() -> void:
	await process_frame
	var W = root.get_node("World"); var G = root.get_node("Game"); var M = root.get_node("Merchants"); var L = root.get_node_or_null("Loading"); var EC = root.get_node("Economy")
	var E = load("res://scripts/ui/encyclopedia.gd"); var GU = load("res://scripts/guns.gd"); var SH = load("res://scripts/shipwright.gd")
	# ---- everything has its entry
	var want: Array = []
	for k in W.ships: if k != "_doc": want.append("ship:" + k)
	for k in GU.data().guns: want.append("gun:" + k)
	for k in GU.data().shot: want.append("shot:" + k)
	for k in GU.data().metals: want.append("metal:" + k)
	for k in EC.goods: if EC.goods[k].kind != "trophy": want.append("good:" + k)
	var states := {}
	for p in W.ports:
		want.append("port:" + p.id)
		states["people:" + String(p.nation)] = true
	want.append_array(states.keys())
	var none: Array = []
	for id: String in want: if E.entry(id).is_empty(): none.append(id)
	ok(none.is_empty() and want.size() > 800, "all %d ships, guns, shot, metals, goods, ports and peoples have an entry %s" % [want.size(), str(none.slice(0, 8))])
	# ---- every entry is whole, and leads somewhere
	var all: Array = E.data().entries
	var odd: Array = []
	var ids := {}
	var pics := {}
	var blank: Array = []
	for e: Array in all:
		if ids.has(e[0]): odd.append("twice " + e[0])
		ids[e[0]] = true
		if e.size() != 7 or e[2] == "" or e[3] == "" or e[5].length() < 90 or e[5].contains("Placeholder"): odd.append(e[0])
		if e[1] == "ships" and not RegEx.create_from_string("\\d|today").search(e[4]): odd.append("no years " + e[0])
		if E.lead(e).contains("Placeholder"): odd.append("lead " + e[0])
		var t: Texture2D = E.picture(e)
		if t == null or t.get_width() < 32: odd.append("picture " + e[0])
		elif t is AtlasTexture:
			var r: Rect2 = t.region
			if r.end.x > t.atlas.get_width() or r.end.y > t.atlas.get_height(): odd.append("off the sheet " + e[0])
			var at: String = "%s %s" % [t.atlas.resource_path, r.position]
			if pics.get(at, e[6]) != e[6]: odd.append("shared " + e[0])
			pics[at] = e[6]
		if not e[6].begins_with("gun:") and e[6] in ["", "pic:"]: blank.append(e[0])
		for q in E.related(e): if E.entry(q if q is String else q[0]).is_empty(): odd.append("link %s > %s" % [e[0], q])
	ok(odd.is_empty() and blank.is_empty(), "all %d entries have their text and picture, ships their years, and every link leads on %s" % [all.size(), str(odd.slice(0, 8))])
	# ---- every page opens
	var x = E.new()
	root.add_child(x)
	await process_frame
	var shut: Array = []
	var slow := 0
	for e: Array in all:
		var t0 := Time.get_ticks_msec()
		x.show_entry(e[0])
		slow = maxi(slow, Time.get_ticks_msec() - t0)
		if x._shown != e[0] or x._page.get_child_count() == 0 or not x._rows.has(e[0]): shut.append(e[0])
		if ids.size() % 40 == 0: await process_frame
	await process_frame
	ok(shut.is_empty(), "every page opens and is marked in the list, the slowest in %d ms %s" % [slow, str(shut.slice(0, 6))])
	x._go_back()
	ok(x._shown == all[all.size() - 2][0], "Back goes to the page before")
	for q in [["sao tome", "port:sao_tome"], ["SAO TOME", "port:sao_tome"], ["caravel", "ship:lightCaravel"], ["pepper", "good:pepper"]]:
		x._find.text = q[0]
		x._fill()
		ok(x._rows.has(q[1]), "searching '%s' finds %s (%d found)" % [q[0], q[1], x._rows.size()])
	x._find.text = "qqqqzz"
	x._fill()
	ok(x._rows.is_empty(), "nonsense finds nothing")
	x.queue_free()
	await process_frame
	# ---- in the game: pause > settings > encyclopedia; Esc closes it alone, and the game stays paused
	G.new_game(); G.ship_type = "barca"
	root.disable_3d = true
	change_scene_to_file("res://scenes/main.tscn")
	while not (M.ready_done and current_scene and (L == null or not L.active)): await process_frame
	var pm: Node = null
	for n in root.find_children("*", "", true, false): if n.get_script() and n.get_script().resource_path.ends_with("pause_menu.gd"): pm = n
	ok(pm != null, "there is a pause menu")
	pm.open()
	await process_frame
	pm._root.add_child(load("res://scripts/ui/settings_panel.gd").new())
	await process_frame
	var button: Button = null
	for b in root.find_children("*", "Button", true, false): if b.text.begins_with("Encyclopedia"): button = b
	ok(button != null and button.icon != null, "the settings have the encyclopedia's button")
	button.pressed.emit()
	await process_frame
	var opened := func() -> bool: return root.find_children("*", "Tree", true, false).size() > 0
	ok(opened.call() and paused, "it opens over the paused game")
	await esc()
	await process_frame
	ok(not opened.call() and paused and is_instance_valid(button) and button.is_inside_tree(), "Esc closes it, not the settings behind it, and the game is still paused")
	print("ENCYCLOPEDIA: %s" % ("ALL OK" if bad == 0 else "%d BAD" % bad))
	quit(1 if bad else 0)
