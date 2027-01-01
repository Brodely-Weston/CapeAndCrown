extends SceneTree
## Stage 2.84: what people call the captain, by what they know of him (scripts/address.gd): every line there is, said by a stranger, by one he has told his name, and by one who has heard of him.
##   godot --headless --path . -s tests/address_test.gd
var bad := 0
func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  WRONG: ", what)
func _lines(x: Variant, out: Array) -> void:
	if x is String: if x.contains("Captain"): out.append(x)
	if x is Dictionary: for v in x.values(): _lines(v, out)
	if x is Array: for v in x: _lines(v, out)
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	await process_frame
	var A = load("res://scripts/address.gd")
	var F := root.get_node("Friends")
	var R := root.get_node("Renown")
	var G := root.get_node("Game")
	G.new_game()
	G.port_id = "lagos"
	G.captain_name = "Duarte Vaz"
	var p := {"id": 3, "name": "Inês Pires", "title": "Baker", "sex": "W", "role": "post", "key": "", "nature": "gentle", "look": {}}
	var c := {"id": 9, "name": "Tomé", "title": "Child", "sex": "B", "role": "child", "key": "", "nature": "lively", "look": {}}
	var crew := {"id": 1, "name": "Gil", "title": "Seaman", "sex": "S", "role": "crew", "key": "Ship", "nature": "gentle", "look": {}}
	R.fame = 0.0
	check(A.word(p) in ["friend", "sir"], "a stranger is %s" % A.word(p))
	check(A.say(p, "[happy] Captain! Mind your step, Captain.") == "[happy] %s! Mind your step, %s." % [String(A.word(p)).capitalize(), A.word(p)], A.say(p, "[happy] Captain! Mind your step, Captain."))
	check(A.say(crew, "Aye, Captain.") == "Aye, Captain.", "his own crew")
	check(A.say(c, "… but you’re a captain, so it’s all right, Captain.") == "… but you’ve a kind face, so it’s all right, mister.", A.say(c, "… but you’re a captain, so it’s all right, Captain."))
	check(A.say(p, "The Captain of the Sea lives here.") == "The Captain of the Sea lives here.", "an office left alone")
	check(A.can_tell(p), "he may introduce himself")
	print("  ", A.tells(), "  ->  ", A.tell(p))
	check(not A.can_tell(p) and A.word(p) == "Master Vaz", "told: %s" % A.word(p))
	R.fame = 50.0
	check(A.word(p) == "Captain", "told, and heard of")
	check(A.word(c) != "Captain", "heard of, but not told: %s" % A.word(c))
	R.fame = 130.0
	check(A.word(c) == "Captain" and not A.can_tell(c), "known everywhere")
	R.fame = 0.0
	var all: Array = []
	_lines(JSON.parse_string(FileAccess.get_file_as_string("res://data/town_names.json")), all)
	for f: String in ["town", "townsfolk", "town_visits", "friends"]:
		for m: RegExMatch in RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*Captain[^\"]*)\"").search_all(FileAccess.get_file_as_string("res://scripts/%s.gd" % f)):
			if m.get_string(1).contains(" "): all.append(m.get_string(1))
	var q := {"id": 4, "name": "Rui", "title": "Porter", "sex": "M", "role": "dock", "key": "Quay", "nature": "grumpy", "look": {}}
	var left := 0
	for l: String in all:
		var t: String = A.say(q, l)
		if t.contains("Captain"):
			left += 1
			print("  left: ", t.left(140))
	print("%d lines, %d with the word left in them" % [all.size(), left])
	for i in [5, 90, 300, 700]: print("   ", A.say(q, all[i]).left(160))
	check(left <= 8, "%d lines still say Captain" % left)
	print("address_test: ", "all well" if bad == 0 else "%d wrong" % bad)
	quit(1 if bad else 0)
