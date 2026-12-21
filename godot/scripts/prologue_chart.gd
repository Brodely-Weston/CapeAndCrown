extends Control
## The prologue's chart (Stage 1.28): the world map redrawn as an old parchment chart, the kingdoms lettered on it,
## and the great voyages inked in as the captions reach them (stage = the prologue's caption index). t (0..1) drifts
## the view slowly toward Iberia.

var t := 0.0
var stage := -1

const PAPER := Color(0.93, 0.86, 0.70)
const INKC := Color(0.27, 0.18, 0.09)
const RED := Color(0.62, 0.14, 0.08)

var _tex: Texture2D
var _mat: ShaderMaterial
var _font: Font
var _ink := {}            # route id -> 0..1 drawn so far
var _shown := 0.0
var _map: Control          # the chart itself (parchment shader)
var _over: Control         # names and voyages on top
var _off := Vector2.ZERO
var _k := 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tex = load("res://assets/textures/world_map.png")
	_font = ThemeDB.fallback_font
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform vec3 paper = vec3(0.93, 0.86, 0.70);
uniform vec3 land = vec3(0.80, 0.68, 0.48);
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float sea = smoothstep(-0.02, 0.06, c.b - c.g);
	float tone = 0.88 + 0.24 * (c.r - c.g + 0.15);
	vec3 col = mix(land * tone, paper * 0.97, sea);
	COLOR = vec4(col, 1.0);
}
"""
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_map = Control.new()
	_map.material = _mat
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map.draw.connect(_draw_map)
	add_child(_map)
	_over = Control.new()
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.draw.connect(_draw_over)
	add_child(_over)


func _process(delta: float) -> void:
	if not visible:
		_ink.clear()
		_shown = 0.0
		return
	_shown += delta
	for k in ["columbus", "line", "gama"]:
		var need: int = {"columbus": 1, "line": 2, "gama": 3}[k]
		if stage >= need:
			_ink[k] = minf(1.0, float(_ink.get(k, 0.0)) + delta / 3.5)
	# fit the chart's height to the screen between the bars, drifting in toward Iberia
	var ts := _tex.get_size()
	# Stage 1.34: framed on Europe, the Mediterranean and the Barbary coast (the map now runs on to the Cape, below)
	var v0 := _px(-20.0, 63.0)
	var v1 := _px(42.0, 26.0)
	_k = size.y * 0.74 / (v1.y - v0.y) * lerpf(1.0, 1.32, smoothstep(0.0, 1.0, t))
	var focus := _px(-6.0, 40.5).lerp((v0 + v1) * 0.5, 1.0 - smoothstep(0.0, 1.0, t))
	_off = size * 0.5 - focus * _k
	modulate.a = clampf(_shown / 1.0, 0.0, 1.0)
	queue_redraw()
	_map.queue_redraw()
	_over.queue_redraw()


## Map pixel of a longitude/latitude.
func _px(lon: float, lat: float) -> Vector2:
	var w := Vector2((lon + 20.0) * World.DEG, -(lat - 36.0) * World.DEG)
	return Vector2((w.x - World.x0) / World.map_cell, (w.y - World.z0) / World.map_cell)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.09, 0.06))
	var r := _chart_rect()
	draw_rect(Rect2(_off + (r.position - Vector2(30, 30) * 15.0 / World.map_cell) * _k, (r.size + Vector2(60, 60) * 15.0 / World.map_cell) * _k), PAPER.darkened(0.3))


## The part of the chart shown (Stage 1.34): from 20 W (the Cape Verde islands further west are left off, as before),
## and (Stage 1.66) from 72 N down, as before the chart ran on to the Arctic.
func _chart_rect() -> Rect2:
	var ts := _tex.get_size()
	var x0 := maxf(0.0, _px(-20.0, 0.0).x)
	var y0 := maxf(0.0, _px(0.0, 72.0).y)
	return Rect2(x0, y0, ts.x - x0, ts.y - y0)


func _draw_map() -> void:
	_map.draw_set_transform(_off, 0.0, Vector2(_k, _k))
	var r := _chart_rect()
	_map.draw_texture_rect_region(_tex, r, r)


func _draw_over() -> void:
	var k := _k * 15.0 / World.map_cell          # label sizes follow the geography, not the chart's pixels
	var to := func(lon: float, lat: float) -> Vector2: return _off + _px(lon, lat) * _k
	for n: Array in [["PORTUGAL", -8.1, 40.9, 14], ["CASTILE", -3.7, 39.4, 24], ["ARAGON", -0.6, 41.6, 17], ["FRANCE", 2.0, 47.0, 28],
			["ENGLAND", -1.9, 52.3, 18], ["SCOTLAND", -4.2, 56.9, 15], ["IRELAND", -8.0, 53.2, 14], ["MOROCCO", -6.8, 32.4, 20],
			["TLEMCEN", -0.5, 34.0, 15], ["THE EMPIRE", 9.0, 51.0, 20], ["NORWAY", 7.6, 61.0, 15], ["THE LOW COUNTRIES", 5.6, 53.3, 11],
			["MARE OCEANUM", -12.8, 47.6, 24], ["the Ocean Sea", -12.8, 46.5, 15], ["Madeira", -16.6, 33.4, 12], ["the Canaries", -15.2, 29.6, 12],
			# Stage 1.32: the eastern Mediterranean
			["VENICE", 12.6, 45.9, 13], ["NAPLES", 15.6, 40.9, 12], ["THE POPE", 12.4, 42.6, 11], ["THE OTTOMANS", 30.5, 39.6, 20],
			["THE MAMLUKS", 30.4, 29.4, 17], ["HAFSIDS", 9.0, 33.6, 13], ["MARE NOSTRUM", 18.4, 34.6, 18], ["the Black Sea", 34.8, 43.3, 13]]:
		_label(to.call(n[1], n[2]), n[0], int(n[3] * k * 3.2), INKC)
	var cp := float(_ink.get("columbus", 0.0))
	if cp > 0.0:
		_route([to.call(-6.95, 37.2), to.call(-12.0, 32.0), to.call(-15.4, 28.3), to.call(-19.6, 27.6), to.call(-21.5, 27.4)], cp, RED)
		_label(to.call(-19.0, 26.7), "← Columbus, 1492: to the Indies of the West", int(13 * k * 3.2), RED, true)
	var lp := float(_ink.get("line", 0.0))
	if lp > 0.0:
		var x0: Vector2 = to.call(-19.4, 62.0)
		var x1: Vector2 = to.call(-19.4, 26.2)
		_dashed(x0, x0.lerp(x1, lp), INKC)
		_label(to.call(-19.0, 44.4), "← the Line of Tordesillas, 1494, far to the west:", int(12 * k * 3.2), INKC, true)
		_label(to.call(-19.0, 43.7), "beyond it Castile's, this side Portugal's", int(12 * k * 3.2), INKC, true)
	var gp := float(_ink.get("gama", 0.0))
	if gp > 0.0:
		var blue := Color(0.1, 0.25, 0.45)
		_route([to.call(-9.3, 38.6), to.call(-12.0, 34.5), to.call(-15.0, 31.0), to.call(-18.6, 27.6), to.call(-20.0, 25.5)], gp, blue)
		_label(to.call(-19.0, 35.4), "da Gama, 1497: round Africa to India ↓", int(13 * k * 3.2), blue, true)
	var cx := maxf((_off.x + _chart_rect().position.x * _k) * 0.5, 150.0)
	_label(Vector2(cx, size.y * 0.42), "EUROPA", 34, PAPER)
	_label(Vector2(cx, size.y * 0.48), "ANNO DOMINI MDII", 18, PAPER.darkened(0.15))


func _label(p: Vector2, text: String, fs: int, col: Color, left := false) -> void:
	fs = clampi(fs, 10, 40)
	var w := 0.0 if left else _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_over.draw_string_outline(_font, p - Vector2(w * 0.5, -fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(PAPER, 0.7) if col.v < 0.6 else Color(0, 0, 0, 0.6))
	_over.draw_string(_font, p - Vector2(w * 0.5, -fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## A voyage inked along its course, `u` of the way so far.
func _route(pts: Array, u: float, col: Color) -> void:
	var total := 0.0
	for i in range(1, pts.size()):
		total += (pts[i] as Vector2).distance_to(pts[i - 1])
	var left := total * u
	for i in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var b: Vector2 = pts[i]
		var d := a.distance_to(b)
		if left <= 0.0: break
		var e := a.lerp(b, minf(1.0, left / d))
		_dashed(a, e, col, 3.0)
		left -= d


func _dashed(a: Vector2, b: Vector2, col: Color, wdt := 2.0) -> void:
	var d := a.distance_to(b)
	var n := int(d / 14.0)
	for i in n + 1:
		var u0 := float(i) / maxf(1.0, n + 1)
		var u1 := minf(1.0, u0 + 0.55 / maxf(1.0, n + 1))
		_over.draw_line(a.lerp(b, u0), a.lerp(b, u1), col, wdt)
