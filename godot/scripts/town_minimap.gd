extends Control
## The plan of the town round the captain (Stage 1.78: any town, any shape): ground, water, lanes and quay from the
## town's plan, its buildings at their true angles, north up. Works in the town's ground plane (x, z).

const REACH := 95.0          # metres from the captain to the nearer edge of the map

var player_pos := Vector2.ZERO
var player_dir := 0.0
var ship_pos := Vector2.INF
var goal := Vector2.INF     # where an errand leads (Stage 1.87): ringed in gold, at the edge if it is beyond
var sought := Vector2.INF   # Stage 2.76: somebody he is looking for, and what is to be said of where that is
var sought_text := ""
var sea_side := Vector2.ZERO  # which way the water is, and where it begins
var sea_at := Vector2.ZERO
var _tex: ImageTexture
var _rect := Rect2()
var _polys: Array = []       # [corners, colour, label, centre]


func setup(plan: TownPlan, labels: Dictionary) -> void:
	_rect = plan.ground_rect()
	sea_side = plan.out
	sea_at = plan.shore + plan.out * maxf(2.0, plan.quay_w * 0.5)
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
				if v.g > 0.5: c = c.lerp(Color(0.93, 0.89, 0.79) if v.r < 0.5 or plan.layout == null else Color(0.86, 0.83, 0.77), v.a)
			img.set_pixel(i, j, c)
	_tex = ImageTexture.create_from_image(img)
	for b in plan.buildings:
		var ex: Vector2 = b.ax * b.he.x
		var ez: Vector2 = b.az * b.he.y
		var c: Vector2 = b.c
		_polys.append([PackedVector2Array([c - ex - ez, c + ex - ez, c + ex + ez, c - ex + ez]),
			Color(0.78, 0.45, 0.30) if labels.has(b.role) else zone_colour(plan, b) if plan.layout and b.meta.type != "tower" else (Color(0.50, 0.46, 0.42) if b.meta.type == "tower" else Color(0.66, 0.60, 0.52)), labels.get(b.role, ""), c])
	if labels.has("Market"): _polys.append([PackedVector2Array(), Color(), labels.Market, plan.market])


## Stage 2.26: houses in the colour of their zone.
static func zone_colour(plan: TownPlan, b: Dictionary) -> Color:
	var c: Array = plan.layout.kit.zones[b.zone].colour
	return Color(c[0], c[1], c[2])


func _process(_delta: float) -> void:
	queue_redraw()


## What of a building's outline is on the map: cut off at its edge (Stage 2.25: until then a house came up whole once its middle was on it).
static func shown(poly: PackedVector2Array, t: Transform2D, size_: Vector2) -> Array:
	if poly.is_empty(): return []
	var q := t * poly
	var box := Rect2(q[0], Vector2.ZERO)
	for v in q: box = box.expand(v)
	var view := Rect2(Vector2.ZERO, size_)
	if not view.intersects(box): return []
	if view.encloses(box): return [q]
	var out: Array = []
	for r: PackedVector2Array in Geometry2D.intersect_polygons(q, PackedVector2Array([Vector2.ZERO, Vector2(size_.x, 0), size_, Vector2(0, size_.y)])):
		if r.size() >= 3 and _area(r) > 0.3 and not Geometry2D.triangulate_polygon(r).is_empty(): out.append(r)            # (not a sliver of a corner)
	return out


static func _area(q: PackedVector2Array) -> float:
	var a := 0.0
	for i in q.size(): a += q[i].cross(q[(i + 1) % q.size()])
	return absf(a) * 0.5


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.62, 0.68, 0.48))
	if _tex == null: return
	var s := minf(size.x, size.y) * 0.5 / REACH
	var t := Transform2D(0.0, Vector2(s, s), 0.0, size * 0.5 - player_pos * s)
	draw_texture_rect_region(_tex, Rect2(Vector2.ZERO, size), Rect2(player_pos - size * 0.5 / s - _rect.position, size / s))
	for p in _polys:
		for q: PackedVector2Array in shown(p[0], t, size): draw_colored_polygon(q, p[1])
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
	if sought != Vector2.INF:                                     # (Stage 2.76: whom he is looking for)
		var c := (t * sought).clamp(Vector2(10, 10), size - Vector2(10, 24))
		var r := 6.5 + 1.5 * sin(Time.get_ticks_msec() / 200.0)
		draw_circle(c, 3.6, Color(0.10, 0.45, 0.30))
		draw_arc(c, r, 0.0, TAU, 24, Color(1, 1, 1, 0.9), 4.0, true)
		draw_arc(c, r, 0.0, TAU, 24, Color(0.10, 0.45, 0.30), 2.2, true)
	if sought_text != "":
		draw_rect(Rect2(0, size.y - 17, size.x, 17), Color(1.0, 0.96, 0.86, 0.88))
		draw_string(font, Vector2(4, size.y - 4), sought_text, HORIZONTAL_ALIGNMENT_CENTER, size.x - 8, 12, Color(0.05, 0.32, 0.20))
	var p := size * 0.5
	var fwd := Vector2(-sin(player_dir), -cos(player_dir))
	var side := Vector2(fwd.y, -fwd.x)
	draw_colored_polygon(PackedVector2Array([p + fwd * 8, p - fwd * 5 + side * 5, p - fwd * 5 - side * 5]), Color(0.85, 0.15, 0.1))
