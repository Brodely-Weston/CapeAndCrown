class_name ConditionBars
extends Control
## Stage 1.89: the captain's health and stamina as two bars. Each is as long as the most it can ever be; the end he can't fill now --
## hungry, thirsty, worn out or ill -- is hatched. Below them, what ails him. Small: only the bars, for the sea's row of dials.

@export var small := false
var ink := Color(0.17, 0.12, 0.07)
var _last := ""


func _init(p_small := false) -> void:
	small = p_small
	mouse_filter = Control.MOUSE_FILTER_PASS
	custom_minimum_size = Vector2(112, 34) if small else Vector2(250, 62)


func _process(_delta: float) -> void:
	if not is_visible_in_tree(): return
	var now := "%d %d %d %d %s" % [int(Captain.health * 2), int(Captain.stamina * 2), int(Captain.health_cap() * 2), int(Captain.stamina_cap() * 2), Captain.state()]
	if now == _last: return
	_last = now
	tooltip_text = "Health %d of %d%s\nStamina %d of %d%s%s" % [ceili(Captain.health), int(Captain.max_health), _most(Captain.health_cap(), Captain.max_health), ceili(Captain.stamina), int(Captain.max_stamina),
		_most(Captain.stamina_cap(), Captain.max_stamina), "".join(Captain.ills.keys().map(func(k: String) -> String: return "\n%s: %s" % [Inventory.D.ills[k].name, Inventory.D.ills[k].text]))]
	queue_redraw()


static func _most(cap: float, whole: float) -> String:
	return "" if cap > whole - 0.5 else "  (no more than %d as you are)" % roundi(cap)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var w := size.x
	var tall := 9.0 if small else 13.0
	var left := 0.0 if small else 62.0
	for i in 2:
		var now: float = [Captain.health, Captain.stamina][i]
		var cap: float = [Captain.health_cap(), Captain.stamina_cap()][i]
		var whole: float = [Captain.max_health, Captain.max_stamina][i]
		var y := i * (tall + (7.0 if small else 8.0)) + 3.0
		var bar := Rect2(left, y, w - left - 1.0, tall)
		if not small: draw_string(font, Vector2(0, y + tall - 1.0), ["Health", "Stamina"][i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink)
		draw_rect(bar, Color(0.20, 0.15, 0.11, 0.85))
		var col: Color = [Color(0.72, 0.16, 0.13), Color(0.80, 0.60, 0.14)][i]
		if now / whole < 0.25: col = col.lightened(0.25 + 0.15 * sin(Time.get_ticks_msec() / 200.0))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * now / whole, tall)), col)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * now / whole, tall * 0.4)), Color(1, 1, 1, 0.16))
		var at := bar.position.x + bar.size.x * cap / whole
		if cap < whole - 0.5:                                      # what he can't have now
			draw_rect(Rect2(at, y, bar.end.x - at, tall), Color(0.46, 0.43, 0.40))
			var x := at + 2.0
			while x < bar.end.x + tall:
				var a := Vector2(x, y)
				var b := Vector2(x - tall, y + tall)
				if b.x < at: b = Vector2(at, y + x - at)
				if a.x > bar.end.x: a = Vector2(bar.end.x, y + x - bar.end.x)
				if b.y > a.y: draw_line(a, b, Color(0.22, 0.19, 0.17), 1.5)
				x += 6.0
			draw_line(Vector2(at, y - 1.0), Vector2(at, y + tall + 1.0), Color(0.98, 0.93, 0.8), 1.5)
		draw_rect(bar, Color(0.12, 0.08, 0.04), false, 1.2)
		if not small: draw_string_outline(font, Vector2(bar.position.x + 6.0, y + tall - 2.0), "%d" % ceili(now), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0.1, 0.06, 0.03)); draw_string(font, Vector2(bar.position.x + 6.0, y + tall - 2.0), "%d" % ceili(now), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 0.97, 0.9))
	if small: return
	var x := 0.0
	for s: Array in Captain.state():
		var t: String = s[0]
		draw_string(font, Vector2(x, 58.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.62, 0.16, 0.1) if s[1] else Color(0.55, 0.38, 0.08))
		x += font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 12.0
