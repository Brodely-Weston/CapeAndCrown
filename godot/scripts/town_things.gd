class_name TownThings
extends RefCounted
## Stage 2.34: a culture's own things -- furniture, tools, stalls, goods, beasts, trees (Stage 2.33: data/town_things/<culture>.json,
## assets/towns/things/) -- for the rooms and streets of a walkable town. Asked for by what they are for ("bed", "stall", "craft:weaver"),
## so that the rules that furnish a town need not know whose town it is. A thing goes by "t:<culture>:<name>" wherever a piece of furniture or a
## piece of the town kit goes by its name; info() has it in the same terms as both of those.

const PRE := "t:"
const LISTS := "res://data/town_things/%s.json"
const FILES := "res://assets/towns/things/%s.glb"
## Lies as the ground does (what a thing is for).
const LEANS := ["garden", "timber", "planks", "firewood", "net_rack", "fish_rack", "boat", "cart", "bench", "mat_goods"]

static var _kept := {}                  # culture -> TownThings
static var _meshes := {}                # name -> Mesh

var culture := ""
var info_ := {}                         # name -> {kind, w, d, h, solid, off, size, min, boxes, for, seats, lie}
var by := {}                            # use -> [names whose main use it is]
var also := {}                          # use -> [names it is a lesser use of]


static func has(culture_: String) -> bool:
	return FileAccess.file_exists(LISTS % culture_)


static func of(culture_: String) -> TownThings:
	if not _kept.has(culture_):
		var t := TownThings.new()
		t._read(culture_)
		_kept[culture_] = t
	return _kept[culture_]


static func is_thing(name: String) -> bool:
	return name.begins_with(PRE)


static func info(name: String) -> Dictionary:
	return of(name.get_slice(":", 1)).info_[name]


func _read(culture_: String) -> void:
	culture = culture_
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LISTS % culture))
	for id: String in d.things:
		var t: Dictionary = d.things[id]
		var n := PRE + culture + ":" + id
		var lo: Array = t.min
		t["size"] = [t.w, t.d, t.h]
		# the middle of its footprint, from where it stands (x across, z forward; what stands at a wall is measured from the wall)
		var depth := float(lo[1]) + float(t.d) * 0.5
		t["off"] = Vector2(float(lo[0]) + float(t.w) * 0.5, 0.0 if t.kind in ["wall", "hang"] else -depth)
		if not t.has("boxes"): t["boxes"] = []
		info_[n] = t
		for k in (t["for"] as Array).size(): (by if k == 0 else also).get_or_add(t["for"][k], []).append(n)


## What there is for a use: its own things, or, if none has it for its main use, those it is a lesser use of.
func all(use: String) -> Array:
	return by.get(use, also.get(use, []))


static func mesh(name: String) -> Mesh:
	if not _meshes.has(name):
		var t := info(name)
		var s: Node = load(FILES % t.file).instantiate()
		# (every thing of the culture that is in this file, while it is open)
		var c := of(name.get_slice(":", 1))
		for n: String in c.info_:
			if c.info_[n].file != t.file or _meshes.has(n): continue
			var mi := s.find_child(c.info_[n].node, true, false) as MeshInstance3D
			_meshes[n] = TownWalk._toon(mi)
		s.free()
	return _meshes[name]


## Forget the meshes of the cultures not named (on going from one town to another).
static func drop_but(culture_: String) -> void:
	for n: String in _meshes.keys(): if n.get_slice(":", 1) != culture_: _meshes.erase(n)
