class_name TownSigns
## Stage 2.26: the signs of a town on foot: a painted board in a gilt frame over the door, the name on it in raised gold letters (TextMesh, in Cardo,
## a face cut after the types of the 1490s), and by the corner an iron bracket from which the mark of the house hangs, for those who cannot read:
## an anchor, a loaf, a mortar. Boards and marks are pieces of the culture's town kit; which building has which is in its `signs`.

const TRADE := {"weaver": "Weaver", "baker": "Bakery", "cobbler": "Shoemaker", "smith": "Smithy", "cooper": "Cooper", "potter": "Potter", "fisher": "Fishmonger", "chandler": "Ship Chandler", "mercer": "Cloth Merchant"}

static var _gold: ShaderMaterial


static func letters(text: String, wide: float, high: float, font: Font) -> MeshInstance3D:
	var tm := TextMesh.new()
	tm.font = font
	tm.text = text
	tm.font_size = 64
	tm.depth = 0.035
	tm.curve_step = 2.0
	tm.pixel_size = 0.01
	var w := maxf(0.1, tm.get_aabb().size.x)
	tm.pixel_size = minf(0.01 * wide / w, high / 64.0 * 1.02)
	if _gold == null:
		_gold = ToonMaterials.make(Color(0.93, 0.74, 0.30))
		_gold.set_shader_parameter("specular_amount", 0.5)
	tm.material = _gold
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Where on its front a building's board and bracket go: {board: height, out: how far before the wall, x: the bracket's place, bracket: its height}.
static func places(b: Dictionary, wide: float) -> Dictionary:
	var m: Dictionary = b.meta
	var s: float = (b.at as Transform3D).basis.z.length()
	var z: float = b.front / s
	var w: float = m.size[0]
	var door_top: float = m.door[2]
	if m.has("sign"):                      # (Stage 2.52: where the walls of a culture's house have room for them: tools/towns/kits/walk_kit.py)
		var g: Dictionary = m.sign
		var size := "S" if wide < 2.2 else "M" if wide < 3.2 else "L" if wide < 4.5 else "XL"
		var bd: Array = g.board.get(size, [])
		var br: Array = (g.get("brackets", {}) as Dictionary).get(size, [])
		return {"board": bd[1] if bd.size() else -1.0, "bx": bd[0] if bd.size() else 0.0, "out": bd[2] if bd.size() else z, "x": br[0] if br.size() else INF, "bracket": br[1] if br.size() else 0.0, "bout": br[2] if br.size() else z}
	match String(m.type):
		"church": return {"board": 5.35, "out": z + 0.04, "x": -2.6, "bracket": 4.6}
		"chapel": return {"board": -1.0, "out": z + 0.04, "x": -2.6, "bracket": 3.7}
		"warehouse": return {"board": 5.15, "out": z + 0.05, "x": -3.4, "bracket": 4.7}
		"palace": return {"board": 4.35, "out": z + 0.12, "x": INF, "bracket": 0.0}
	if m.get("hall", false): return {"board": float(m.height) + 0.16, "out": z + 0.10, "x": -2.75, "bracket": 4.15}
	if m.get("works", false): return {"board": 3.86, "out": z + 0.04, "x": -w * 0.5 + 0.6, "bracket": 3.75}
	if (m.levels as Array).size() == 1: return {"board": 2.80, "out": z + 0.04, "x": -w * 0.5 + 0.45, "bracket": 3.0}
	return {"board": 3.70, "out": z + float(m.get("jetty", 0.0)) + 0.04, "x": -w * 0.5 + 0.45, "bracket": 3.72}


## Hang them. parts: the kit's pieces (name -> Mesh).
static func hang(b: Dictionary, text: String, kit: Dictionary, parts: Dictionary) -> void:
	var spec: Array = kit.signs.get(b.role if b.role != "" else b.trade, kit.signs.get(b.trade, []))
	if spec.is_empty(): return
	var name := "sign_%s_%s" % [spec[0], spec[1]]
	var size: Array = kit.parts.pieces[name].board
	var at := places(b, size[0])
	var font: Font = load(kit.font)
	if float(at.board) > 0.0:
		var mi := MeshInstance3D.new()
		mi.name = "Sign"
		mi.mesh = parts[name]
		mi.position = Vector3(at.get("bx", 0.0), at.board, at.out)
		b.node.add_child(mi)
		var l := letters(text, float(size[0]) - 0.34, float(size[1]) - 0.12, font)
		l.name = "Letters"
		l.position = Vector3(0, 0, 0.055 + 0.0175)
		mi.add_child(l)
	if float(at.x) < 100.0:
		var br := MeshInstance3D.new()
		br.name = "Bracket"
		br.mesh = parts.sign_bracket
		br.position = Vector3(at.x, at.bracket, at.get("bout", at.out))
		b.node.add_child(br)
		var mk := MeshInstance3D.new()
		mk.name = "Mark"
		mk.mesh = parts["mark_" + String(spec[2])]
		mk.position = Vector3(0, -0.55, 0.88)
		br.add_child(mk)
	b["signs"] = at
