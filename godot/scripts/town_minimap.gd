extends Control
## The plan of the town round the captain (Stage 1.78: any town, any shape): ground, water, lanes and quay from the
## town's plan, its buildings at their true angles, north up. Works in the town's ground plane (x, z).

const REACH := 95.0          # metres from the captain to the nearer edge of the map

var player_pos := Vector2.ZERO
var player_dir := 0.0
var ship_pos := Vector2.INF
var goal := Vector2.INF     # where an errand leads (Stage 1.87): ringed in gold, at the edge if it is beyond
var _tex: ImageTexture
var _rect := Rect2()
var _polys: Array = []       # [corners, colour, label, centre]


func setup(plan: TownPlan, labels: Dictionary) -> void:
	_rect = plan.ground_rect()
	var img := Image.create(plan.nx, plan.nz, false, Image.FORMAT_RGB8)
	for j in plan.nz:
		for i in plan.nx:
			var k := j * plan.nx + i
			var c := Color(0.36, 0.58, 0.70)
			if plan.qu.size() > 0 and plan.qu[k] > 0.0 and plan.qu[k] < plan.quay_w and plan.qpast[k] < 0.01: c = Color(0.70, 0.67, 0.60)
			elif plan.h[k] < 0.6 and plan.mask[k]: c = Color(0.55, 0.40, 0.25)
			elif plan.h[k] > 0.6:
				c = Color(0.80, 0.80, 0.62) if plan.mask[k] else Color(0.62, 0.68, 0.48)
				var v := plan.cover[k]
				if v.g > 0.5: c = c.lerp(Color(0.93, 0.89, 0.79), v.a)
			img.set_pixel(i, j, c)
	_tex = ImageTexture.create_from_image(img)
	for b in plan.buildings:
		var ex: Vector2 = b.ax * b.he.x
		var ez: Vector2 = b.az * b.he.y
		var c: Vector2 = b.c
		_polys.append([PackedVector2Array([c - ex - ez, c + ex - ez, c + ex + ez, c - ex + ez]),
			Color(0.78, 0.45, 0.30) if labels.has(b.role) else (Color(0.50, 0.46, 0.42) if b.meta.type == "tower" else Color(0.66, 0.60, 0.52)), labels.get(b.role, ""), c])
	if labels.has("Market"): _polys.append([PackedVector2Array(), Color(), labels.Market, plan.market])


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.62, 0.68, 0.48))
	if _tex == null: return
	var s := minf(size.x, size.y) * 0.5 / REACH
	var t := Transform2D(0.0, Vector2(s, s), 0.0, size * 0.5 - player_pos * s)
	draw_texture_rect_region(_tex, Rect2(Vector2.ZERO, size), Rect2(player_pos - size * 0.5 / s - _rect.position, size / s))
	var view := Rect2(Vector2.ZERO, size)
	for p in _polys:
		if not (p[0] as PackedVector2Array).is_empty() and view.grow(-6.0).has_point(t * (p[3] as Vector2)): draw_colored_polygon(t * (p[0] as PackedVector2Array), p[1])
	var font := ThemeDB.fallback_font
	for p in _polys:
		if p[2] == "": continue
		var c: Vector2 = (t * (p[3] as Vector2)).clamp(Vector2(22, 10), size - Vector2(22, 6))
		draw_string_outline(font, c + Vector2(-30, 4), p[2], HORIZONTAL_ALIGNMENT_CENTER, 60, 10, 4, Color(1, 0.97, 0.88, 0.8))
		draw_string(font, c + Vector2(-30, 4), p[2], HORIZONTAL_ALIGNMENT_CENTER, 60, 10, Color(0.15, 0.1, 0.05))
	if ship_pos != Vector2.INF:
		var c := (t * ship_pos).clamp(Vector2(8, 8), size - Vector2(8, 8))
		draw_circle(c, 4.0, Color(0.1, 0.25, 0.5))
	if goal != Vector2.INF:
		var c := (t * goal).clamp(Vector2(11, 11), size - Vector2(11, 11))
		var r := 8.0 + 1.6 * sin(Time.get_ticks_msec() / 260.0)
		draw_arc(c, r, 0.0, TAU, 24, Color(0.25, 0.14, 0.02, 0.8), 4.5, true)
		draw_arc(c, r, 0.0, TAU, 24, Color(1.0, 0.80, 0.2), 2.5, true)
	var p := size * 0.5
	var fwd := Vector2(-sin(player_dir), -cos(player_dir))
	var side := Vector2(fwd.y, -fwd.x)
	draw_colored_polygon(PackedVector2Array([p + fwd * 8, p - fwd * 5 + side * 5, p - fwd * 5 - side * 5]), Color(0.85, 0.15, 0.1))
