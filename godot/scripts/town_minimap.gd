extends Control
## Top-down town plan: buildings, walls, pier and the captain's position/facing.
## Works in the town's ground plane (Godot x, z).

var rects: Array = []        # {rect: Rect2 (x, z), color, label}
var bounds := Rect2(-118, -90, 236, 236)   # x, z extents shown
var player_pos := Vector2.ZERO
var player_dir := 0.0


func _process(_delta: float) -> void:
	queue_redraw()


func _to_map(p: Vector2) -> Vector2:
	var s := minf(size.x / bounds.size.x, size.y / bounds.size.y)
	var off := (size - bounds.size * s) * 0.5
	return off + (p - bounds.position) * s


func _draw() -> void:
	var s := minf(size.x / bounds.size.x, size.y / bounds.size.y)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.36, 0.58, 0.70))
	var land := Rect2(_to_map(Vector2(bounds.position.x, bounds.position.y)), Vector2(bounds.size.x * s, (65.0 - bounds.position.y) * s))
	draw_rect(land, Color(0.86, 0.82, 0.72))
	for r in rects:
		var rr: Rect2 = r.rect
		draw_rect(Rect2(_to_map(rr.position), rr.size * s), r.color)
	draw_rect(Rect2(_to_map(Vector2(-114, -86)), Vector2(228, 146) * s), Color(0.45, 0.38, 0.30), false, 2.0)
	var font := ThemeDB.fallback_font
	for r in rects:
		if r.label != "":
			var c := _to_map((r.rect as Rect2).get_center())
			draw_string(font, c + Vector2(-20, 4), r.label, HORIZONTAL_ALIGNMENT_CENTER, 40, 10, Color(0.15, 0.1, 0.05))
	var p := _to_map(player_pos)
	var fwd := Vector2(-sin(player_dir), -cos(player_dir))
	var side := Vector2(fwd.y, -fwd.x)
	draw_colored_polygon(PackedVector2Array([p + fwd * 8, p - fwd * 5 + side * 5, p - fwd * 5 - side * 5]), Color(0.85, 0.15, 0.1))
