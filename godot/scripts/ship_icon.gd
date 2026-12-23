class_name ShipIcon
## Stage 1.90: the mark of a ship on the small chart: its shape says what kind she is, its size how big. Shapes are outlines in the
## ship's own frame (x forward, y to starboard), about ten units long before they are scaled.

const SHAPES := {
	"round": [[6.5, 0], [4, 3], [-3, 3.4], [-5, 2.2], [-5, -2.2], [-3, -3.4], [4, -3]],                     # carracks, cogs, galleons: broad
	"lateen": [[7.5, 0], [-4.5, 3.6], [-2.2, 0], [-4.5, -3.6]],                                          # caravels, dhows: an arrowhead
	"galley": [[8.5, 0], [5, 1.5], [-6, 1.5], [-7.5, 0], [-6, -1.5], [5, -1.5]],                           # long and lean, with her oars
	"junk": [[5.5, 2.4], [-5.5, 3.2], [-5.5, -3.2], [5.5, -2.4]],                                         # a box, blunt at both ends
	"boat": [[5.5, 0], [1, 2.3], [-3, 2.3], [-4.2, 0], [-3, -2.3], [1, -2.3]],                             # small craft: a drop
}


static func shape(type: String) -> String:
	var st: Dictionary = World.ships[type]
	if st.hull == "galley": return "galley"
	if st.rig == "junk": return "junk"
	if st.hull in ["carrack", "cog", "galleon"]: return "round"
	if st.hull == "caravel" or (st.rig == "lateen" and float(st.tons) >= 25.0): return "lateen"
	return "boat"


## 0.7 for a canoe, 0.9 for a barca, 1.5 for a nau, 1.9 for the great carracks.
static func scale_of(type: String) -> float:
	return clampf(0.55 + pow(float(World.ships[type].tons), 0.42) * 0.09, 0.65, 1.9)


static func draw(on: CanvasItem, at: Vector2, heading: float, type: String, fill: Color, rim: Color, rim_w := 1.2, more := 1.0) -> void:
	var f := Vector2(-sin(heading), -cos(heading))
	var r := Vector2(-f.y, f.x)
	var k := scale_of(type) * more
	var kind := shape(type)
	if kind == "galley":
		for i in 4:
			var c := at + f * (3.6 - i * 2.6) * k
			on.draw_line(c - r * 3.6 * k, c + r * 3.6 * k, rim, 1.0)
	var pts := PackedVector2Array()
	for p: Array in SHAPES[kind]: pts.append(at + (f * float(p[0]) + r * float(p[1])) * k)
	on.draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	on.draw_polyline(pts, rim, rim_w, true)
