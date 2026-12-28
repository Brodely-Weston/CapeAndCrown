extends SceneTree
## Stage 2.50: the ports one can begin a new game in: all of them, by nation, capitals before port towns before villages, each with its size after its name; and a start in some.
##   godot --headless --path godot -s tests/new_game_test.gd      (--shot with a screen: pictures in /tmp/newgame_*.png)
var bad := 0
func ok(what: String, yes: bool, more := "") -> void:
	if not yes: bad += 1
	print("%s  %s  --  %s" % ["ok  " if yes else "FAIL", what, more])

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	var W: Node = root.get_node("World")
	var pics := OS.get_cmdline_user_args().has("--shot")
	var Menu = load("res://scripts/ui/main_menu.gd")
	var m = Menu.new()
	root.add_child(m)
	m._new_game()
	for i in 6: await process_frame
	var shot := func(n: String) -> void:
		if not pics: return
		for i in 4: await process_frame
		root.get_texture().get_image().save_png("/tmp/newgame_%s.png" % n)
	await shot.call("open")
	var all: Array = Menu.by_nation()
	var n := 0
	var wrong: Array = []
	for e: Array in all:
		n += e[1].size()
		var last := 0
		for p in e[1]:
			var k: int = ["capital", "port", "village"].find(p.kind)
			if k < last or Menu.nation_name(p.nation) != e[0]: wrong.append(p.id)
			last = k
	ok("every port is there once", n == W.ports.size(), "%d ports of %d nations" % [n, all.size()])
	ok("capitals, then port towns, then villages", wrong.is_empty(), str(wrong))
	var list: Node = m.find_child("Nations", true, false)
	var rows: Array = list.get_children()
	var open: Array = []
	for i in range(0, rows.size(), 2): if rows[i + 1].visible: open.append(rows[i].text)
	ok("one nation is open", open.size() == 1 and open[0].contains("Portugal"), str(open))
	var at := func(name: String) -> int:
		for i in range(0, rows.size(), 2): if rows[i].text.contains("   " + name + "   "): return i
		return -1
	var i: int = at.call("Castile")
	rows[i].pressed.emit()
	for f in 4: await process_frame
	var texts: Array = rows[i + 1].get_children().map(func(b): return b.text)
	ok("choosing another drops its ports down and folds up the first", rows[i + 1].visible and not rows[at.call("Portugal") + 1].visible, str(texts))
	ok("its size stands after each name", texts[0] == "Seville  (Capital)" and texts[-1] == "Puerto Plata  (Village)")
	await shot.call("castile")
	rows[i].pressed.emit()
	await process_frame
	ok("choosing it again folds it up", not rows[i + 1].visible)
	var find: LineEdit = m.find_child("Find", true, false)
	find.text = "sines"
	find.text_changed.emit("sines")
	await process_frame
	var seen: Array = []
	for r in range(1, rows.size(), 2): if rows[r].visible: for b in rows[r].get_children(): if b.visible: seen.append(b.text)
	ok("a port is found by its name", seen.has("Sines  (Village)") and seen.size() < 4, str(seen))
	await shot.call("find")
	m.queue_free()
	var none: Array = []
	for p in W.ports: if not W.ships.has(G._start_ship(p)) or W.ships[G._start_ship(p)].has("later"): none.append(p.id)
	ok("each has a ship to begin with", none.is_empty(), str(none))
	if not pics:
		for id: String in ["nazare", "porto", "waikiki", "gwato"]:
			G.start_scenario(id)
			await create_timer(0.2).timeout
			while G._travelling: await process_frame
			for f in 10: await process_frame
			var s = current_scene
			ok("a start in " + id, s.port_screen.visible and G.port_id == id and G.gold == 150000 and s.ship.type_id == G._start_ship(W.port_by_id(id)) and G.visited.keys() == [id], "%s, %d men" % [s.ship.type_id, s.ship.crew_count])
	print("NEW GAME TEST ", "ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit(bad)
