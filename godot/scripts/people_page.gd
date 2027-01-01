class_name PeoplePage
extends HBoxContainer
## Stage 2.55: the people the captain knows ashore, a page of his belongings (scripts/inventory_panel.gd): everybody he has spoken to, by town, how they stand with him, and what he has found
## out about the one picked out: who he is, what sort of person, where he is to be found, what he is fond of. (scripts/friends.gd)

const INK := UIKit.INK
const NAVY := UIKit.NAVY
const GOLD := UIKit.GOLD
const GREEN := Color(0.15, 0.42, 0.18)

var _list: VBoxContainer
var _count: Label
var _pic: Portraits
var _name: Label
var _rank: Label
var _bar: ProgressBar
var _text: Label
var _pick := ""
var _seek: Button                 # Stage 2.76
var _sat := {}                    # the sitter for the picture
var _here := true


func _init() -> void:
	add_theme_constant_override("separation", 20)
	var left := UIKit.vbox(self, 6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := HBoxContainer.new()
	left.add_child(top)
	_count = UIKit.label(top, "", 15, GOLD)
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var here := CheckBox.new()
	here.text = "Only in this town"
	here.button_pressed = true
	here.focus_mode = Control.FOCUS_NONE
	here.add_theme_font_size_override("font_size", 14)
	for c: String in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color"]: here.add_theme_color_override(c, INK)
	here.toggled.connect(func(on: bool):
		_here = on
		refresh())
	top.add_child(here)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(700, 520)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(sc)
	_list = UIKit.vbox(sc, 4)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var right := UIKit.vbox(self, 6)
	right.custom_minimum_size = Vector2(400, 0)
	_pic = Portraits.new()
	_pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	right.add_child(_pic)
	_name = _wrapped(right, 21, NAVY)
	_rank = _wrapped(right, 15, GREEN)
	_bar = ProgressBar.new()
	_bar.max_value = Friends.MOST
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(400, 12)
	for k: Array in [["background", Color(0.80, 0.73, 0.58)], ["fill", Color(0.72, 0.30, 0.20)]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = k[1]
		sb.set_corner_radius_all(5)
		_bar.add_theme_stylebox_override(k[0], sb)
	right.add_child(_bar)
	_text = _wrapped(right, 15, INK)
	_seek = UIKit.button(right, "", func():
		Friends.sought = "" if Friends.sought == _pick else _pick
		refresh(), 36.0)
	_seek.add_theme_font_size_override("font_size", 15)
	_seek.focus_mode = Control.FOCUS_NONE


func _wrapped(parent: Node, px: int, col: Color) -> Label:
	var l := UIKit.label(parent, "", px, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(400, 0)
	return l


func refresh() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var ids: Array = Friends.known.keys().filter(func(k: String) -> bool: return not _here or Friends.known[k].port == Game.port_id)
	ids.sort_custom(func(a: String, b: String) -> bool:
		var x: Dictionary = Friends.known[a]
		var y: Dictionary = Friends.known[b]
		if x.port != y.port and (x.port == Game.port_id or y.port == Game.port_id): return x.port == Game.port_id
		return float(x.pts) > float(y.pts) if x.port == y.port else x.port < y.port)
	var good := ids.filter(func(k: String) -> bool: return float(Friends.known[k].pts) >= Friends.GOOD).size()
	_count.text = "You know %d %s%s%s" % [ids.size(), "person" if ids.size() == 1 else "people", " here" if _here else "", ", and are on good terms with %d" % good if good > 0 else ""]
	if ids.is_empty():
		var l := UIKit.label(_list, "Nobody yet. Talk to people: once a day it counts for a little; a present that pleases counts for a good deal more. Who likes you lets you in after dark, and a shopkeeper gives you a better price.", 15, INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(680, 0)
	if not _pick in ids: _pick = ids[0] if not ids.is_empty() else ""
	var port := ""
	for k: String in ids:
		var r: Dictionary = Friends.known[k]
		if r.port != port and not _here:
			port = r.port
			UIKit.label(_list, World.port_by_id(port).get("name", port), 16, NAVY)
		_list.add_child(_row(k, r))
	_show(_pick)


func _row(k: String, r: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 40)
	b.focus_mode = Control.FOCUS_NONE
	for st: String in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1.0, 0.98, 0.91) if st == "hover" else Color(0.99, 0.95, 0.84)
		sb.border_color = Color(0.78, 0.52, 0.10) if k == _pick else Color(UIKit.EDGE, 0.5)
		sb.set_border_width_all(2 if k == _pick else 1)
		sb.set_corner_radius_all(5)
		b.add_theme_stylebox_override(st, sb)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 10)
	b.add_child(h)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	var n := UIKit.label(h, "%s%s  —  %s" % ["◎  " if Friends.sought == k else "", r.name, r.title], 15, INK)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.label(h, Friends.word(float(r.pts)), 14, GREEN if float(r.pts) >= Friends.GOOD else GOLD)
	var hearts := UIKit.label(h, "♥".repeat(Friends.level(float(r.pts))) + "♡".repeat(4 - Friends.level(float(r.pts))), 17, Color(0.72, 0.22, 0.16))
	hearts.custom_minimum_size.x = 74.0
	b.pressed.connect(func():
		_pick = k
		refresh())
	return b


func _show(k: String) -> void:
	var any := k != ""
	for n: CanvasItem in [_pic, _name, _rank, _bar, _text, _seek]: n.visible = any
	if not any: return
	var r: Dictionary = Friends.known[k]
	var kind: Dictionary = Personality.KINDS.get(r.nature, Personality.KINDS.gentle)
	_name.text = r.name
	_rank.text = Friends.word(float(r.pts))
	_bar.value = float(r.pts)
	var she: bool = r.sex in ["W", "G"]
	var He := "She" if she else "He"
	var lines: Array = ["%s, of %s." % [r.title, World.port_by_id(r.port).get("name", r.port)]]
	if Friends.level(float(r.pts)) >= 1: lines.append("%s by nature." % kind.word)
	lines.append(where(r, He))
	lines.append("%s is fond of %s." % [He, Friends._list(r.likes)] if not (r.likes as Array).is_empty() else "You don't know yet what %s is fond of. Ask, or try." % He.to_lower())
	lines.append("You met on %s%s." % [Game.date_of(int(r.met)), "; you spoke today" if int(r.day) == Game.day else ""])
	if int(r.gave) == Game.day: lines.append("You have given %s something today." % ("her" if she else "him"))
	if float(r.pts) >= Friends.GOOD: lines.append("%s would let you in at any hour%s." % [He, ", serve you after dark and take %d%% off the price" % roundi((1.0 - (0.88 if float(r.pts) >= Friends.DEAR else 0.93)) * 100.0) if r.role == "keeper" or r.trade != "" or r.key == "Market" else ""])
	_text.text = "\n".join(lines)
	var in_town: bool = r.port == Game.port_id and not Game.at_sea
	_seek.disabled = not in_town and Friends.sought != k
	_seek.text = "Stop looking for %s" % ("her" if she else "him") if Friends.sought == k else "Find %s: show %s on the map" % ["her" if she else "him", "her" if she else "him"] if in_town else "%s lives in %s" % [He, World.port_by_id(r.port).get("name", r.port)]
	_sit(k, r)


## Where to look for him, and when.
static func where(r: Dictionary, He: String) -> String:
	if r.role == "child": return "%s plays in the streets from breakfast till the evening." % He
	var at: String = {"Palace": "at the palace", "Shipyard": "at the shipyard", "Foundry": "at the gunfoundry", "Guild": "at the customs house", "Market": "at the market", "Tavern": "at the tavern", "Inn": "at the inn", "Church": "at the church", "Outfitter": "at the outfitter's",
		"Bank": "at the money changer's", "Apothecary": "at the apothecary's", "Chartmaker": "at the chartmaker's", "Quay": "on the quay", "Guard": "on the walls", "Store": "at the warehouse", "Timber": "at the timber shed", "Trade": "in the workshop", "Hospital": "at the hospital", "Council": "at the council house"}.get(r.key, "")
	var eve := ", and at the tavern of an evening" if r.goer else ""
	if at == "": return "%s is about the market and the streets by day%s." % [He, eve]
	if r.key in ["Tavern", "Inn"]: return "%s is %s %s." % [He, at, "by night" if String(r.get("title", "")).begins_with("Night") else "by day"]
	return "%s is %s by day%s." % [He, at, eve]


## The picture: he himself if the town he lives in is another one, made again from what he looked like.
func _sit(k: String, r: Dictionary) -> void:
	if _sat.get("key", "") == k: return
	_drop()
	var look: Variant = str_to_var(String(r.look))
	if not look is Dictionary: return
	var m := CharacterRig.spawn(look)
	var rng := RandomNumberGenerator.new()
	rng.state = String(r.face[0]).to_int()
	CharacterRig.randomize_face(m, rng, String(r.face[1]))
	m["id"] = k
	_sat = {"key": k, "m": m}
	_pic.show_person(m, Personality.mood(m.merged({"nature": r.nature}), 0.0))


func _drop() -> void:
	if _sat.has("m") and is_instance_valid(_sat.m.node): (_sat.m.node as Node3D).queue_free()
	_sat = {}


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE: if _sat.has("m") and is_instance_valid(_sat.m.node): (_sat.m.node as Node3D).free()
