class_name OarBank
extends Node3D
## Stage 2.20: a galley's oars drawn together. Each was a mesh of its own in four or five materials, with its outline and its shadows: a dozen draw calls an oar, five hundred for a
## galleass. Now those that are as good as alike (LIKE metres) are one MultiMesh. The oars' own nodes stay where they are, unseen, and are moved as before; call update() when they have been.

const FEW := 6                            # a boat with fewer oars keeps them as they are
const LIKE := 0.16
const FAR := 260.0                        # from here on without outline or shadow

var _lots: Array = []                     # {multi: MultiMesh, far: MultiMesh, oars: [[pivot, its parent's place in the model, the mesh's place on it]], from: MeshInstance3D}


static func on(model: Node3D) -> OarBank:
	return model.get_node_or_null("OarBank") as OarBank


## Gather the oars of this model; null if she has too few to be worth it.
static func gather(model: Node3D) -> OarBank:
	var was := on(model)
	if was: return was
	var list: Array = []
	for oar: Node3D in model.find_children("Oar_*", "Node3D", true, false):
		if not oar.visible: continue
		var mi := oar.find_child("OarMesh_*", false, false) as MeshInstance3D
		if mi and mi.visible and mi.mesh: list.append([oar, mi])
	if list.size() < FEW: return null
	var b := OarBank.new()
	b.name = "OarBank"
	model.add_child(b)
	for e: Array in list:
		var oar: Node3D = e[0]
		var mi: MeshInstance3D = e[1]
		var box := mi.get_aabb()
		var lot := {}
		for l: Dictionary in b._lots:
			if (l.box as AABB).position.distance_to(box.position) < LIKE and (l.box as AABB).end.distance_to(box.end) < LIKE and mi.mesh.get_surface_count() == (l.from as MeshInstance3D).mesh.get_surface_count(): lot = l
		if lot.is_empty():
			lot = {"box": box, "from": mi, "oars": []}
			b._lots.append(lot)
		var base := Transform3D()
		var n := oar.get_parent()
		while n != model and n is Node3D:
			base = (n as Node3D).transform * base
			n = n.get_parent()
		(lot.oars as Array).append([oar, base, mi.transform])
		mi.visible = false
	for lot: Dictionary in b._lots:
		for far: bool in [false, true]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = b._mesh(lot.from, far)
			mm.instance_count = (lot.oars as Array).size()
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			if far:
				node.visibility_range_begin = FAR
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else: node.visibility_range_end = FAR
			b.add_child(node)
			lot["far" if far else "multi"] = mm
	b.update()
	return b


## The first of them, in the materials she wears now (far: without their outline).
func _mesh(mi: MeshInstance3D, far: bool) -> ArrayMesh:
	var out := ArrayMesh.new()
	for i in mi.mesh.get_surface_count():
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mi.mesh.surface_get_arrays(i))
		var mat := mi.get_active_material(i)
		if far and mat and mat.next_pass:
			mat = mat.duplicate()
			mat.next_pass = null
		out.surface_set_material(i, mat)
	return out


## She has been built of another wood (Shipwright.dress).
func rebuilt() -> void:
	for lot: Dictionary in _lots:
		for far: bool in [false, true]: (lot["far" if far else "multi"] as MultiMesh).mesh = _mesh(lot.from, far)


func update() -> void:
	for lot: Dictionary in _lots:
		var oars: Array = lot.oars
		for i in oars.size():
			var t: Transform3D = (oars[i][1] as Transform3D) * (oars[i][0] as Node3D).transform * (oars[i][2] as Transform3D)
			(lot.multi as MultiMesh).set_instance_transform(i, t)
			(lot.far as MultiMesh).set_instance_transform(i, t)
