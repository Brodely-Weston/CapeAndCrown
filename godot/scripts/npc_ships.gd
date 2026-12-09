extends Node3D
## Draws the merchant fleets simulated by the Merchants autoload: a ship model for every ship of each fleet near
## the camera, riding the waves, sails set and braced to the wind (furled at anchor), flying its nation's colours,
## with a label over the leader when you come close. Ships far away are not drawn.

const DRAW_DIST := 2600.0
const ROPE_DIST := 350.0
const LABEL_DIST := 420.0
const FLAGS := {
	"Castile": preload("res://assets/textures/flags/castile.png"),
	"Aragon": preload("res://assets/textures/flags/aragon.png"),
	"Morocco": preload("res://assets/textures/flags/maghreb.png"),
	"Tlemcen": preload("res://assets/textures/flags/maghreb.png"),
}

var camera: Camera3D
var _vis := {}           # fleet id -> {ships: [ {node, model, type, sails, ropes} ], label}
var _t := 0.0


func _process(delta: float) -> void:
	if camera == null or not Merchants.ready_done:
		return
	_t += delta
	var cam := camera.global_position
	var seen := {}
	for f in Merchants.fleets:
		var poses: Array = Merchants.ship_poses(f)
		var lead: Vector2 = poses[0][0]
		var near := lead.distance_to(Vector2(cam.x, cam.z)) < DRAW_DIST
		if not near:
			continue
		seen[f.id] = true
		if not _vis.has(f.id):
			_vis[f.id] = _make_fleet(f)
		var v: Dictionary = _vis[f.id]
		var w := World.wind_at(lead.x, lead.y)
		for i in (v.ships as Array).size():
			var s: Dictionary = v.ships[i]
			var pose: Array = poses[i]
			_pose_ship(s, pose[0], pose[1], f.state == "sail", w, delta, cam)
		var lbl: Label3D = v.label
		var lead_node: Node3D = v.ships[0].node
		lbl.global_position = lead_node.global_position + Vector3(0, float(World.ships[f.types[0]].length) * 0.9 + 6.0, 0)
		lbl.visible = lead.distance_to(Vector2(cam.x, cam.z)) < LABEL_DIST
		if lbl.visible:
			lbl.text = Merchants.describe(f)
	for id in _vis.keys():
		if not seen.has(id):
			for s in _vis[id].ships:
				(s.node as Node3D).queue_free()
			(_vis[id].label as Node3D).queue_free()
			_vis.erase(id)


func _make_fleet(f: Dictionary) -> Dictionary:
	var ships: Array = []
	for t in f.types:
		ships.append(_make_ship(t, f.nation))
	var lbl := Label3D.new()
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 64
	lbl.pixel_size = 0.03
	lbl.outline_size = 14
	lbl.modulate = Color(1, 0.96, 0.86)
	lbl.outline_modulate = Color(0.12, 0.08, 0.04)
	lbl.no_depth_test = true
	add_child(lbl)
	return {"ships": ships, "label": lbl}


func _make_ship(type_id: String, nation: String) -> Dictionary:
	var node := Node3D.new()
	add_child(node)
	var model := (load(Ship.model_path(type_id)) as PackedScene).instantiate() as Node3D
	node.add_child(model)
	ToonMaterials.apply(model)
	var sails: Array = []
	for piv: Node3D in model.find_children("Pivot_*", "", true, false):
		var n := String(piv.name).substr(6)
		var sm := piv.find_child("Sail_" + n, false, false) as MeshInstance3D
		if sm == null:
			continue
		var square := n.begins_with("Sq")
		var mat := sm.get_surface_override_material(0)
		if mat:
			mat = mat.duplicate()
			sm.set_surface_override_material(0, mat)
			mat.set_shader_parameter("billow_axis", Vector3(0, 0, -1) if square else Vector3(1, 0, 0))
			if nation != "Portugal":
				# plain canvas: the Cross of the Order of Christ is for Portuguese sails only
				mat.set_shader_parameter("use_texture", false)
				mat.set_shader_parameter("albedo", Color(0.93, 0.89, 0.80))
		var off_node := piv.find_child("SideOffset_" + n, false, false) as Node3D
		sails.append({"pivot": piv, "sail": sm, "yard": piv.find_child("Yard_" + n, false, false), "square": square,
			"sprit": n == "SqSprit", "mat": mat, "offset": off_node.position.x if off_node else 0.0, "side": 1.0, "fill": 1.0})
	# colours
	if FLAGS.has(nation):
		for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var nm := String(mi.name)
			if nm == "Flag" or nm == "Ensign":
				var m := mi.get_surface_override_material(0).duplicate() as ShaderMaterial
				m.set_shader_parameter("albedo_texture", FLAGS[nation])
				mi.set_surface_override_material(0, m)
			elif nm.begins_with("Pennant"):
				mi.visible = false
	# oars run in alongside, as at the quay
	for oar: Node3D in model.find_children("Oar_*", "", true, false):
		var g := oar.find_child("OarGrip_*", false, false) as Node3D
		var sd := -1.0 if String(oar.name).begins_with("Oar_L") else 1.0
		oar.rotation = Vector3(0.0, oar.rotation.y - sd * PI * 0.5, (atan2(g.position.y, -g.position.x) if g else 0.3))
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var nm := String(mi.name)
		if nm.begins_with("Sail") or nm.begins_with("Flag") or nm.begins_with("Pennant") or nm.begins_with("Ensign"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	var ropes := ShipRopes.new()
	model.add_child(ropes)
	ropes.setup(model, true)
	ropes.visible = false
	return {"node": node, "model": model, "type": type_id, "sails": sails, "ropes": ropes, "phase": randf() * TAU,
		"length": float(World.ships[type_id].length), "beam": float(World.ships[type_id].beam), "reef": 0.12}


func _pose_ship(s: Dictionary, p: Vector2, heading: float, sailing: bool, w: Vector2, delta: float, cam: Vector3) -> void:
	var node: Node3D = s.node
	var L: float = s.length
	var B: float = s.beam
	var t := World.time + float(s.phase)
	var fwd := Vector2(-sin(heading), -cos(heading))
	var lft := Vector2(-cos(heading), sin(heading))
	var hf := World.wave_height(p.x + fwd.x * L * 0.4, p.y + fwd.y * L * 0.4, t)
	var hb := World.wave_height(p.x - fwd.x * L * 0.4, p.y - fwd.y * L * 0.4, t)
	var hl := World.wave_height(p.x + lft.x * B, p.y + lft.y * B, t)
	var hr := World.wave_height(p.x - lft.x * B, p.y - lft.y * B, t)
	var wh := World.wave_height(p.x, p.y, t)
	node.position = Vector3(p.x, wh * 0.8 - 0.3, p.y)
	node.rotation = Vector3(atan2(hf - hb, L * 0.8) * 0.8, heading, atan2(hr - hl, B * 2.0) * 0.5)
	# sails: set while under way, furled at anchor; braced and filled by the wind like the player's ship
	s.reef = move_toward(float(s.reef), 1.0 if sailing else 0.12, delta * 0.3)
	var rel := angle_difference(w.x, heading)
	var belly := signf(sin(rel)) if absf(sin(rel)) > 0.1 else 1.0
	var ar := absf(rel)
	for sl in s.sails:
		var sm: MeshInstance3D = sl.sail
		var piv: Node3D = sl.pivot
		sm.scale = Vector3(1.0, s.reef, 1.0)
		var target := 1.0
		if sl.square:
			target = 1.0 - smoothstep(1.85, 2.55, ar) * 1.7
			piv.rotation.y = lerp_angle(piv.rotation.y, 0.0 if sl.sprit else clampf(rel * 0.55, -0.55, 0.55), minf(1.0, delta * 1.2))
		else:
			target = belly * lerpf(0.9, 0.15, smoothstep(2.45, 2.9, ar))
			piv.rotation.y = lerp_angle(piv.rotation.y, belly * lerpf(0.12, 1.05, 1.0 - ar / PI), minf(1.0, delta * 1.5))
		if not sailing:
			target *= 0.3
		sl.fill = move_toward(float(sl.fill), target, delta * 0.9)
		if sl.mat:
			(sl.mat as ShaderMaterial).set_shader_parameter("fill", sl.fill)
			(sl.mat as ShaderMaterial).set_shader_parameter("wind", clampf(w.y, 0.3, 2.0) * float(s.reef))
		if not sl.square and float(sl.offset) > 0.0:
			sl.side = move_toward(float(sl.side), signf(sl.fill) if absf(sl.fill) > 0.08 else float(sl.side), delta * 1.4)
			sm.position.x = float(sl.offset) * float(sl.side)
			if sl.yard:
				(sl.yard as Node3D).position.x = float(sl.offset) * float(sl.side)
	var ropes: ShipRopes = s.ropes
	ropes.visible = node.global_position.distance_to(cam) < ROPE_DIST
	ropes.set_process(ropes.visible)
