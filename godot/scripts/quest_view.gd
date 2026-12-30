class_name QuestView
extends VBoxContainer
## Stage 1.86: errands as papers one below another, for whatever screen shows them: what is pinned to a port's board, the rumours
## its keeper has told, or what we have in hand (parts: any of "business", "board", "rumors", "journal").

signal say(text: String)           # an answer worth showing where the screen has room for it

const INK := UIKit.INK
const NAVY := UIKit.NAVY
const GOLD := UIKit.GOLD
const RED := Color(0.62, 0.16, 0.1)
const GREEN := Color(0.15, 0.42, 0.18)

var parts: Array = ["board"]
var port := ""                      # the port we are in ("" at sea)
var _said := ""


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Quests.changed.connect(func(): if is_visible_in_tree(): refresh())


func refresh() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	for p: String in parts:
		match p:
			"business": _business()
			"board": _board()
			"rumors": _rumors()
			"journal": _journal()


func _head(text: String, col := GOLD) -> void:
	UIKit.label(self, text, 16, col)


func _note(text: String, col := INK) -> void:
	var l := UIKit.label(self, text, 14, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _business() -> void:
	var list := Quests.business(port)
	if list.is_empty(): return
	_head("Your business here", GREEN)
	for q: Dictionary in list:
		var why := Quests.why_not_hand(q, port)
		_paper(q, Quests.step(q).text, [["Hand over" if Quests.step(q).has("goods") or Quests.step(q).has("item") else "Report", func(): Quests.hand(q, port), why]])


func _board() -> void:
	var list := Quests.board(port)
	_head(String(Quests.house(port).board))
	if list.is_empty():
		_note("Nothing but old nails today. Papers go up here now and then: look in again in a day or two.")
	for q: Dictionary in list:
		_paper(q, q.text, [["Take it on", _take.bind(q), Quests.why_not(q)]])


func _rumors() -> void:
	var h := Quests.house(port)
	var left := Quests.rumors_left(port)
	_head("At the counter")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	var b := UIKit.button(row, "Ask the %s for rumours" % h.keeper, _ask, 34.0)
	b.add_theme_font_size_override("font_size", 15)
	UIKit.label(row, "%d more to be had" % left[0] if int(left[0]) > 0 else "new ones in %s" % _days(left[1]), 13, INK).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var w := UIKit.button(row, "Ask after wrecks", func(): _said = Wrecks.hearsay(port); _said = _said if _said != "" else "Wrecks? None that anybody here hasn't told you of already."; refresh(), 34.0)          # Stage 2.63
	w.add_theme_font_size_override("font_size", 15)
	if _said != "": _note("“%s”" % _said, NAVY)
	for q: Dictionary in Quests.open_rumors(port):
		_paper(q, q.text, [["Look into it", _take.bind(q), Quests.why_not(q)], ["Leave it", func(): Quests.decline(q), ""]])


func _ask() -> void:
	var a := Quests.ask(port)
	_said = "" if not (a.quest as Dictionary).is_empty() else String(a.text)
	refresh()


func _take(q: Dictionary) -> void:
	var why := Quests.accept(q)
	if why != "": say.emit(why)


func _journal() -> void:
	if Quests.active.is_empty() and not Quests.at_large():
		_note("Nothing in hand. Look at the request board in a tavern, or ask its keeper what he has heard.")
	if Quests.active.size() > 0: _note("%d in hand (up to %d besides the story). The one you follow is ringed in gold on your charts and marked in the towns." % [Quests.active.size(), int(Quests.D.active_limit)], Color(INK, 0.75))
	var list: Array = Quests.active.filter(Quests.is_tracked) + Quests.active.filter(func(q: Dictionary) -> bool: return not Quests.is_tracked(q))
	for q: Dictionary in list:
		var s := Quests.step(q)
		var buttons: Array = []
		if port != "" and s.do == "hand" and s.port == port and q in Quests.business(port): buttons.append(["Hand over" if s.has("goods") or s.has("item") else "Report", func(): Quests.hand(q, port), Quests.why_not_hand(q, port)])
		buttons.push_front(["◉  Following" if Quests.is_tracked(q) else "Follow this one", func(): Quests.track(q), ""])          # Stage 2.44
		if q.from != "story": buttons.append(["Give up", _give_up.bind(q), ""])
		var body: String = q.text
		for i in (q.steps as Array).size():
			if q.from == "story" and i > int(q.at): break          # (what comes next in a story is not known yet)
			var t: Dictionary = q.steps[i]
			body += "\n%s  %s%s" % ["✓" if i < int(q.at) else ("→" if i == int(q.at) else "·"), t.text, "   (%d of %d)" % [int(t.get("have", 0)), int(t.n)] if int(t.get("n", 1)) > 1 else ""]
			if i == int(q.at):
				for g: Dictionary in t.get("goals", []): body += "\n        " + Quests.goal_line(g)
		_paper(q, body, buttons)
	if Quests.at_large(): _suggestions()


## Stage 2.42: what a captain with his first errand behind him might do.
func _suggestions() -> void:
	_head("You are free to sail where you like. You might…")
	var s := get_tree().current_scene
	var at := Vector2.INF
	if port != "": at = Quests._dock(World.port_by_id(port))
	elif s != null and s.get("ship") is Node3D: at = Vector2(s.ship.position.x, s.ship.position.z)
	if at == Vector2.INF: at = Quests._dock(World.port_by_id(Game.port_id))
	for e: Array in Quests.suggestions(at): _paper({"title": e[0], "pay": 0, "type": "", "info": ("✓  " if e[3] else "") + e[2]}, e[1], [])
	_note("For paid work, look at the request board in a tavern, or ask its keeper what he has heard.")


var _sure := -1
func _give_up(q: Dictionary) -> void:
	if _sure != int(q.uid):
		_sure = int(q.uid)              # (asked once more before it is dropped)
		refresh()
		return
	Quests.abandon(q)


static func _days(d: float) -> String:
	return "%d days" % int(ceil(d)) if d > 1.0 else ("a day" if d > 0.5 else "a few hours")


## One paper: its title and pay, what it says, and what can be done about it. buttons: [[text, what it does, why it can't]].
func _paper(q: Dictionary, body: String, buttons: Array) -> void:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.97, 0.93, 0.80)
	sb.border_color = Color(UIKit.EDGE, 0.7)
	sb.set_border_width_all(1)
	if "journal" in parts and q.has("uid") and Quests.is_tracked(q):
		sb.border_color = Color(0.86, 0.62, 0.1)
		sb.set_border_width_all(3)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	add_child(p)
	var v := UIKit.vbox(p, 3)
	var top := HBoxContainer.new()
	v.add_child(top)
	UIKit.label(top, q.title, 17, NAVY).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if int(q.pay) > 0: UIKit.label(top, "%d ducats" % int(q.pay), 15, GOLD)
	var l := UIKit.label(v, body, 14, INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	v.add_child(foot)
	var info := String(Quests.D.types[q.type].name) if Quests.D.types.has(q.type) else String(q.get("info", "The story"))
	if float(q.get("km", 0.0)) > 0.0: info += "   ·   about %s away" % _days(maxf(1.01, Quests.voyage(float(q.km) * 1000.0)))
	var late := false
	if q.has("until"):
		var d := Quests.days_left(q)
		late = d < 3.0
		info += "   ·   %s left" % _days(d)
	elif q.has("days"): info += "   ·   within %d days" % int(q.days)
	UIKit.label(foot, info, 13, RED if late else Color(INK, 0.7)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for b: Array in buttons:
		if b[2] != "": UIKit.label(foot, b[2], 13, RED)
		var btn := UIKit.button(foot, "Give it up for good?" if b[0] == "Give up" and _sure == int(q.uid) else b[0], b[1], 30.0)
		btn.add_theme_font_size_override("font_size", 14)
		btn.disabled = b[2] != ""
