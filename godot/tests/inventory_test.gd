extends SceneTree
## Stage 1.89: the captain's belongings, his condition, and Lisbon's shops. Stacks fill and spill over, places come by the row and end
## somewhere; everything for sale does something and has its picture; hunger, thirst and sleeplessness take from what he can be, by the
## amounts meant, ashore and not aboard, and never from his true most; food, drink, a bed, physic and maps do what they say and are
## not wasted; running costs breath; a save keeps it all; and in the town the sellers are there, dressed for it, and sell.
##   godot --headless --fixed-fps 60 -s tests/inventory_test.gd
var bad := 0
func ok(c: bool, what: String) -> void:
	print(("ok    " if c else "FAIL  ") + what)
	if not c: bad += 1

func _initialize() -> void: _run.call_deferred()

func near(a: float, b: float, e := 0.6) -> bool: return absf(a - b) <= e

func _run() -> void:
	await process_frame
	var G = root.get_node("Game"); var W = root.get_node("World"); var I = root.get_node("Inventory"); var C = root.get_node("Captain"); var E = root.get_node("Economy"); var Q = root.get_node("Quests")
	G.new_game()
	ok(I.count("bread") == 2 and I.stacks.size() == 2 and I.places() == 24, "he begins with a little bread and water: %s" % [I.stacks])
	# ---- stacks
	I.stacks = []
	I.add("bread", 7); I.add("bread", 6)
	ok(I.stacks.map(func(s): return s.n) == [10, 3], "thirteen loaves lie as %s" % [I.stacks.map(func(s): return s.n)])
	I.add("water", 12)
	ok(I.stacks.size() == 5 and I.count("water") == 12, "drink by fives, and as many stacks as he likes")
	I.add("surgeon_roll", 3)
	ok(I.stacks.size() == 8, "some things don't stack")
	ok(I.remove("bread", 11) and I.count("bread") == 2 and not I.remove("bread", 3) and I.count("bread") == 2, "taken out again, never more than there are")
	I.add("figs", 160)
	ok(I.stacks.size() == 23 and I.places() == 24, "%d of %d places" % [I.stacks.size(), I.places()])
	I.add("figs", 10)
	ok(I.stacks.size() == 24 and I.places() == 30, "full, and there is another row: %d" % I.places())
	var got: int = I.add("theriac", 100000)
	ok(I.stacks.size() == I.MOST and I.places() == I.MOST and got == (I.MOST - 24) * 5 and I.add("theriac") == 0, "but not for ever: %d places" % I.MOST)
	I.stacks = [{"id": "letter_lagos", "n": 1}, {"id": "bread", "n": 1}, {"id": "water", "n": 2}, {"id": "bread", "n": 4}]
	I.tidy()
	ok(I.stacks.map(func(s): return s.id) == ["bread", "water", "letter_lagos"] and I.stacks[0].n == 5, "tidied")
	I.throw_away(2)
	ok(I.has_method("throw_away") and I.count("letter_lagos") == 1, "a letter can't be thrown away")
	# ---- the goods
	var poor: Array = []
	for id in I.D.items:
		var it: Dictionary = I.item(id)
		if I.icon(id) == null or not it.cat in I.D.categories.map(func(c): return c[0]) or int(it.stack) < 1: poor.append(id)
		if int(it.price) > 0 and I.effects(id).is_empty(): poor.append(id)
	ok(poor.is_empty() and I.D.items.size() > 30, "%d things, each with a picture, a kind and a use %s" % [I.D.items.size(), poor])
	# ---- neglect
	G.new_game(); G.at_sea = false
	C.where = "ashore"
	C.live(1440.0)
	C.ills.clear()                         # (he may have caught something: that is another matter)
	C._process(0.0)
	ok(near(C.health_cap(), 95.0) and near(C.stamina_cap(), 87.0), "a day ashore with nothing: health %.0f, stamina %.0f" % [C.health_cap(), C.stamina_cap()])
	ok(C.max_health == 100.0 and C.max_stamina == 100.0 and C.health <= C.health_cap(), "his true most is as it was")
	var row: Array = []
	C.ills = {}
	for d in range(2, 9):
		C.hunger = d * 1440.0; C.thirst = d * 1440.0; C.tired = d * 1440.0
		row.append("%d: %d/%d" % [d, C.health_cap(), C.stamina_cap()])
	ok(C.health_cap() >= 20.0 and C.stamina_cap() >= 20.0, "and by the day  %s" % ", ".join(row))
	# ---- putting it right
	C.new_game(); C.where = "ashore"
	C.hunger = 1440.0; C.thirst = 1440.0; C.tired = 1440.0
	I.stacks = [{"id": "bread", "n": 3}, {"id": "water", "n": 3}]
	var r: Dictionary = I.use(0)
	ok(r.done and I.count("bread") == 2 and near(C.health_cap(), 100.0), "bread: %s" % r.text)
	I.use(0)
	r = I.use(0)
	ok(not r.done and I.count("bread") == 1, "no more than he wants: %s" % r.text)
	I.use(1); I.use(1)
	ok(near(C.stamina_cap(), 95.0), "water; but he is still tired: %.0f" % C.stamina_cap())
	var t0: float = G.total_minutes()
	G.minutes = 21.0 * 60.0
	t0 = G.total_minutes()
	C.sleep(C.night())
	ok(near(C.stamina_cap(), 100.0) and near(G.minutes, 420.0) and G.day == 1, "a night's sleep, and it is %s the next day" % G.clock_text())
	# ---- aboard
	C.new_game(); C.where = "sea"; G.cargo = {"food": 5.0, "water": 5.0}
	C.hunger = 900.0; C.tired = 900.0
	C.live(1440.0)
	ok(C.hunger == 0.0 and C.thirst == 0.0 and C.tired == 0.0, "aboard he eats with the crew and has his bunk")
	G.cargo = {}
	C.live(1440.0 * 2)
	ok(C.health_cap() < 90.0 and C.stamina_cap() < 80.0, "with the stores gone he goes without like the rest: %.0f, %.0f" % [C.health_cap(), C.stamina_cap()])
	C.new_game(); C.where = "port"; C.live(5000.0)
	ok(C.hunger == 0.0, "in port, at the ship, nothing runs")
	# ---- ills and physic
	C.new_game(); C.where = "ashore"
	C.hurt(30.0, 1.0)
	ok(C.ills.has("wound") and near(C.health, 70.0), "hurt and wounded")
	C.live(600.0)
	var h0: float = C.health
	ok(h0 < 60.0 and h0 > 50.0, "it bleeds: %.0f after ten hours" % h0)
	I.stacks = [{"id": "willow_bark", "n": 2}, {"id": "bandage", "n": 2}, {"id": "theriac", "n": 1}, {"id": "surgeon_roll", "n": 1}]
	ok(not I.use(0).done, "willow bark is no use for it")
	ok(I.use(1).done and not C.ills.has("wound"), "linen is")
	C.live(300.0)
	ok(C.health > h0 + 5.0, "and it mends: %.0f" % C.health)
	for k in ["fever", "flux", "scurvy"]: C.catch_ill(k)
	ok(C.health_cap() < 65.0 and C.stamina_cap() < 80.0 and C.state().size() >= 3, "every ill at once: %.0f, %.0f, %s" % [C.health_cap(), C.stamina_cap(), C.state()])
	I.use(0)
	ok(not C.ills.has("fever") and C.ills.has("flux"), "willow bark for the fever")
	C.catch_ill("fever")
	ok(I.use(I.stacks.map(func(s): return s.id).find("theriac")).done and C.ills.keys() == ["scurvy"], "treacle for fever and flux together")
	I.add("lemons")
	ok(I.use(I.stacks.size() - 1).done and C.ills.is_empty(), "and lemons for the scurvy")
	C.health = 20.0
	I.use(I.stacks.map(func(s): return s.id).find("surgeon_roll"))
	ok(near(C.health, 70.0, 2.0), "the surgeon's roll: 20 to %.0f" % C.health)
	# what neglect brings, over many lives
	var sick := 0
	for i in 200:
		C.new_game(); C.where = "ashore"
		for h in 72: C.live(60.0)
		if C.ills.has("fever") or C.ills.has("flux"): sick += 1
	ok(sick > 30 and sick < 190, "three days ashore with nothing at all made %d in 200 ill" % sick)
	sick = 0
	for i in 200:
		C.new_game(); C.where = "ashore"
		for h in 72:
			C.live(60.0)
			if h % 8 == 0: C.hunger = 0.0; C.thirst = 0.0
			if h % 24 == 23: C.tired = 0.0
		if not C.ills.is_empty(): sick += 1
	ok(sick == 0, "and of those who ate and slept, %d" % sick)
	# ---- breath
	C.new_game(); C.where = "ashore"
	var secs := 0.0
	while C.breath(true, 0.05): secs += 0.05
	var back := 0.0
	while not C.breath(true, 0.05): back += 0.05
	ok(secs > 35.0 and secs < 50.0 and back > 1.0 and back < 5.0, "he runs %.0f s, and has his wind again in %.1f" % [secs, back])
	# ---- maps
	G.new_game()
	var wrong: Array = []
	for id in I.D.items:
		for p in I.item(id).effect.get("chart", []):
			if W.port_by_id(p).is_empty(): wrong.append(p)
	ok(wrong.is_empty(), "every port on them is real")
	var mapped := {}
	for s in I.D.shops.charts.stock:
		for p in I.item(s[0]).effect.get("chart", []): mapped[W.port_by_id(p).nation] = true
	ok(not ["Ming", "Ashikaga", "Malacca", "Maori", "Inca", "Aztec", "Motu"].any(func(n): return mapped.has(n)) and mapped.size() < 40, "none shows what Lisbon can't have known: %d nations" % mapped.size())
	ok(I.buy("charts", "map_guinea", 1) and G.gold == 150000 - 400, "bought")
	ok(I.why_not_buy("charts", "map_guinea", 1) != "", "one of each: %s" % I.why_not_buy("charts", "map_guinea", 1))
	r = I.use(I.stacks.size() - 1)
	ok(r.done and G.knows("elmina") and not G.visited.has("elmina") and not G.knows("calicut") and I.count("map_guinea") == 0, r.text)
	G.day += 1
	ok("already" in I.why_not_buy("charts", "map_guinea", 1), I.why_not_buy("charts", "map_guinea", 1))
	# ---- shops run out
	ok(I.buy("apothecary", "theriac", 2) and not I.buy("apothecary", "theriac", 1), "sold out: %s" % I.why_not_buy("apothecary", "theriac", 1))
	G.day += 1
	ok(I.why_not_buy("apothecary", "theriac", 1) == "", "till tomorrow")
	G.gold = 5
	ok(not I.buy("apothecary", "theriac", 1) and G.gold == 5, "nor on credit")
	G.gold = 150000
	# ---- a save
	C.hunger = 777.0; C.catch_ill("fever"); C.health = 61.0
	var S = load("res://scripts/save_game.gd")
	S.write(5, {"scene": "sea"}, "test")
	var before: String = str(I.stacks)
	var d: Dictionary = S.peek(5)
	G.new_game()
	S.load_slot(5)
	S.delete(5)
	ok(str(I.stacks) == before and near(C.hunger, 777.0) and C.ills.has("fever") and near(C.health, 61.0) and G.charted.has("elmina"), "a save keeps it all")
	var L = root.get_node("Loading")
	for i in 20: await process_frame
	while L.active: await process_frame
	# ---- the town
	G.new_game()
	G.arrival = "in_town"; G.minutes = 600.0
	change_scene_to_file("res://scenes/town.tscn")
	for i in 3: await process_frame
	while not (current_scene and current_scene.get("ready_to_play")): await process_frame
	var t = current_scene
	for i in 5: await process_frame
	var shops := {}
	var who := {}
	for p in t.folk.people:
		var s: String = t.shop_of(p)
		if s != "": shops[s] = int(shops.get(s, 0)) + 1; who[s] = p
	print("      · sellers at ten in the morning: ", shops)
	ok(["market", "larder", "fish", "apothecary", "charts", "bakery"].all(func(s): return shops.has(s)), "all of them at their trade")
	for s in ["apothecary", "charts"]:
		if who.has(s): print("      · ", who[s].name, ", ", who[s].title, ", wears ", who[s].look.wear.keys().map(func(k): return who[s].look.wear[k].id))
	ok(C.where == "ashore", "it counts here")
	for s in ["market", "apothecary", "charts", "fish", "bakery"]:
		if not who.has(s): continue
		var k: Node3D = who[s].node
		var found := false
		for dist in [1.4, 1.9, 2.4, 3.0, 3.4]:
			for i in 16:
				if found: break
				var q: Vector3 = k.global_position + Vector3(cos(i * TAU / 16), 0, sin(i * TAU / 16)) * float(dist)
				if t.town.room_at(q).is_empty() != t.town.room_at(k.global_position).is_empty() or not t.town.plan.walkable(Vector2(q.x, q.z)) and t.town.room_at(q).is_empty(): continue
				t.player.global_position = q + Vector3(0, 0.05, 0)
				t.player.face(atan2(q.x - k.global_position.x, q.z - k.global_position.z))          # (Stage 2.55: a door is opened by who looks at it)
				await process_frame
				await process_frame
				if not t._near.is_empty() and t.shop_of(t._near) == s: found = true
		if not found:
			ok(false, "the %s can be reached" % s)
			continue
		t._interact()
		t.hud.choose(0)
		ok(t.shop.visible and t.shop.shop == s and t.shop._rows.get_child_count() == I.D.shops[s].stock.size(), "%s sells %d things" % [who[s].title, t.shop._rows.get_child_count()])
		var first: String = I.D.shops[s].stock[0][0]
		var n0: int = I.count(first)
		t.shop._buy(first, 1)
		ok(I.count(first) == n0 + 1, "one %s bought" % I.item(first).name.to_lower())
		t.shop.close()
	t.inventory.open()
	await process_frame
	ok(t.inventory.visible and t.inventory._grid.get_child_count() == I.places() and t.inventory._wear.get_child_count() == 8, "his belongings: %d places, 8 for clothes" % t.inventory._grid.get_child_count())
	t.inventory._pick = I.stacks.map(func(x): return x.id).find("bandage")
	t.inventory._drop(1)
	ok(I.count("bandage") == 1, "asked before the last is thrown away")
	t.inventory._drop(1)
	ok(I.count("bandage") == 0, "and then it is")
	t.inventory.close()
	# his own bed
	C.tired = 1500.0
	t.player.global_position = t._bed_at + Vector3(0, 0.1, 0)
	for b in t.town.plan.buildings:
		if b.role == "Captain": t.player.global_position = b.at * ((b.fit.beds[0].pos as Vector3) * Vector3(1, 0, 1) + Vector3(0, float(b.meta.levels[0]) + 0.1, 0))
	await process_frame
	await process_frame
	ok(t._at_bed, "beside his bed")
	t._interact()
	var m0: float = G.total_minutes()
	t.hud.choose(0)
	for i in 300: await process_frame
	ok(C.tired < 30.0 and G.total_minutes() - m0 > 470.0 and not t._asleep, "slept %d hours" % int((G.total_minutes() - m0) / 60.0))
	# (Stage 2.40: they look at the clock in turn, three a frame, which with 255 people takes a minute and a half of the day, and at the end of work several are due at any moment; and who
	# has a load on his shoulder sets it down first. Behind is who should have been about something else three minutes ago already.)
	var odd: Array = t.folk.people.filter(func(p): return p.arrived and p.load.is_empty() and p.haul == "" and p.act != t.folk._activity(p, G.minutes) and p.act != t.folk._activity(p, G.minutes - 3.0))
	ok(odd.size() == 0, "the town has gone on without him %s" % [odd.map(func(p): return [p.name, p.title, p.act, t.folk._activity(p, G.minutes)])])
	print("INVENTORY ", "ALL OK" if bad == 0 else "PROBLEMS %d" % bad)
	quit()
