class_name TownFloor
extends Resource
## Stage 2.37: the ground of one walkable town as it was built beforehand (tools/towns/build_streets.py): streets, squares and quay with their gutters and edging
## stones, and the earth between them, cut to fit each other and the houses. In tiles of 32 m; the edging apart, for it is only drawn near to.

const DIR := "res://data/town_ground/%s.res"

@export var signature := 0
@export var nx := 0                        # its heights: every half metre
@export var nz := 0
@export var ox := 0.0
@export var oz := 0.0
@export var h := PackedFloat32Array()
@export var on := PackedByteArray()        # the square metres it covers
@export var tiles: Array[ArrayMesh] = []
@export var edging: Array[ArrayMesh] = []
@export var greened := false              # (Stage 2.76: built since it was asked how much it rains there: scripts/town_streets.gd WET)


static func of(pid: String, sign_: int) -> TownFloor:
	if not ResourceLoader.exists(DIR % pid): return null
	var f: TownFloor = ResourceLoader.load(DIR % pid, "", ResourceLoader.CACHE_MODE_IGNORE)
	if f.signature == sign_: return f
	push_warning("the ground of %s was built for another plan of it: run tools/towns/build_streets.py" % pid)
	return null


## Does it cover this square metre of the plan (its corner's number)?
func covers(i: int, j: int) -> bool:
	var w := (nx - 1) / 2
	return i >= 0 and j >= 0 and i < w and j < (nz - 1) / 2 and on[j * w + i] == 1


func has(q: Vector2) -> bool:
	return covers(int(floorf(q.x - ox)), int(floorf(q.y - oz)))


func height(q: Vector2) -> float:
	var x := clampf((q.x - ox) * 2.0, 0.0, nx - 1.001)
	var z := clampf((q.y - oz) * 2.0, 0.0, nz - 1.001)
	var i := int(x)
	var j := int(z)
	var k := j * nx + i
	return lerpf(lerpf(h[k], h[k + 1], x - i), lerpf(h[k + nx], h[k + nx + 1], x - i), z - j)


static func material(like: ShaderMaterial) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/town_floor.gdshader")
	for k in ["streets", "streets_n", "tex_noise", "shade_softness", "wrap", "rim_amount", "wet", "sand"]: m.set_shader_parameter(k, like.get_shader_parameter(k))
	return m
