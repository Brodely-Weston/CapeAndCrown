class_name Oarsmen
extends Node3D
## Stage 2.20: many men at the oars. A whole person costs some twenty-five draw calls and a skeleton to pose every frame, and a galleass has forty oars. So on a ship with more than FEW of
## them, those near the camera are whole people as before (NEAR metres, WHOLE of them at the most), and the rest plain figures (CharacterRig.far_mesh) who pull by themselves in the shader
## (crowd_many.gdshader, act 4). They are dressed in LOOKS ways on either side, and a figure wears what the man himself does, so that nobody is seen to change.

const FEW := 10
const LOOKS := 6
const NEAR := 17.0
const WHOLE := 10
const PULL := -4.0                        # (what they do, for the shader)

var crew: Node3D
var _figures: Array = []                  # [side][look] -> {mesh, hip}
var _lots: Array = []                     # the MultiMesh of each
var _done := false


static func wanted(n: int) -> bool:
	return n > FEW


## One a frame until they are all made, from the men themselves as they sit with their hands on the loom.
func _bake() -> void:
	for m: Dictionary in crew.rowers:
		var k := int(m.look_no)
		while _figures.size() <= k: _figures.append(null)
		if _figures[k] != null or not m.get("posed", false) or m.get("is_far", false): continue
		CharacterRig.sit_pose(m, 0.0)                       # (his arms straight before him; the shader does the rest)
		m.parts.Torso.rotation = Vector3(0.05, 0, 0)
		for s: String in ["L", "R"]:
			(m.parts["Arm" + s] as Node3D).rotation = Vector3(1.38, 0, 0)
			(m.parts["Fore" + s] as Node3D).rotation = Vector3.ZERO
		_figures[k] = Muster._figure(m)
		return
	if _figures.is_empty() or _figures.has(null): return
	for f: Dictionary in _figures:
		var lot := MultiMesh.new()
		lot.transform_format = MultiMesh.TRANSFORM_3D
		lot.use_custom_data = true
		lot.use_colors = true
		lot.mesh = f.mesh
		lot.instance_count = crew.rowers.size()
		for i in lot.instance_count: lot.set_instance_color(i, Color.WHITE)
		lot.visible_instance_count = 0
		var n := MultiMeshInstance3D.new()
		n.multimesh = lot
		n.custom_aabb = AABB(Vector3(-14, -3, -34), Vector3(28, 16, 68))
		add_child(n)
		_lots.append(lot)
	_done = true


## Who is a whole man and who a figure, and the figures' stroke. phase: where in it; how: 0 resting .. 1 pulling.
func update(phase: float, how: float) -> void:
	if not _done:
		_bake()
		return
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye: Vector3 = to_local(cam.global_position) if cam else Vector3(0, 0, 999)
	var near: Array = []
	for m: Dictionary in crew.rowers:
		m["eye"] = (m.node as Node3D).position.distance_to(eye) - (1.5 if not m.get("plain", false) else 0.0)          # (he doesn't change to and fro at the edge of it)
		if m.get("aboard", true) and float(m.eye) < NEAR: near.append(m)
	if near.size() > WHOLE:
		near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.eye) < float(b.eye))
		near = near.slice(0, WHOLE)
	var used: Array = []
	used.resize(_lots.size())
	used.fill(0)
	for m: Dictionary in crew.rowers: m["plain"] = true
	for m: Dictionary in near: m["plain"] = false
	for m: Dictionary in crew.rowers:
		var node: Node3D = m.node
		var there: bool = m.get("aboard", true) and not (crew.pov_hidden and is_same(m, crew.pov()))
		node.visible = there and not m.plain
		if not there or not m.plain: continue
		var k := int(m.look_no)
		var i: int = used[k]
		used[k] = i + 1
		(_lots[k] as MultiMesh).set_instance_transform(i, Transform3D(node.basis.orthonormalized(), node.position))
		(_lots[k] as MultiMesh).set_instance_custom_data(i, Color(phase, PULL if how > 0.05 else 0.0, _figures[k].hip, float(m.phase) * 100.0))
	for k in _lots.size(): (_lots[k] as MultiMesh).visible_instance_count = used[k]
