extends VBoxContainer
## Stage 1.86: the errands in hand, a few lines at the edge of the screen (both HUDs): the story first, then what is due soonest.

const MOST := 3
var _t := 0.0


func _ready() -> void:
	Economy.player_money_changed.connect(refresh)          # (what is bought may be on a list)
	add_theme_constant_override("separation", 1)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Quests.changed.connect(refresh)
	refresh()


func _process(delta: float) -> void:
	_t += delta
	if _t > 5.0:
		_t = 0.0
		refresh()


func refresh() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var list: Array = Quests.active.duplicate()
	if list.is_empty():
		if Quests.at_large():                                      # (Stage 2.42)
			_line("Free to sail where you like", 15, Color(1.0, 0.88, 0.5))
			_line("J  journal: things you might do", 13, Color(1, 1, 1, 0.8))
		return
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Quests.is_tracked(a) if Quests.is_tracked(a) != Quests.is_tracked(b) else (a.from == "story" and b.from != "story") or (a.from == b.from and Quests.days_left(a) < Quests.days_left(b)))
	for q: Dictionary in list.slice(0, MOST):
		var s := Quests.step(q)
		var d := Quests.days_left(q)
		_line(("◉ " if Quests.is_tracked(q) else "") + q.title + ("" if d == INF else "  ·  %s" % QuestView._days(d)), 15, Color(1.0, 0.88, 0.5) if d > 3.0 else Color(1.0, 0.6, 0.45))
		_line(s.text + ("  (%d of %d)" % [int(s.get("have", 0)), int(s.n)] if int(s.get("n", 1)) > 1 else ""), 13, Color(1, 1, 1, 0.92))
		for g: Dictionary in s.get("goals", []): _line(Quests.goal_line(g), 13, Color(0.72, 0.95, 0.68) if Quests.met(g) else Color(1, 1, 1, 0.92))
	_line(("and %d more  ·  " % (list.size() - MOST) if list.size() > MOST else "") + "J  journal  ·  P  belongings", 12, Color(1, 1, 1, 0.65))


func _line(text: String, size_: int, col: Color) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	add_child(l)
