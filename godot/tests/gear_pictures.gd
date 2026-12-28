extends SceneTree
## Stage 2.46: the pictures of the armour and sails sold in the yards (assets/items/gear_<what>_<state>.png), taken of the pieces themselves on a ship. Run it again when ShipGear or its textures change (needs a screen):
##   godot --path godot -s tests/gear_pictures.gd
const SIZE := Vector2i(256, 176)
const ON := {"wales": "nau", "doubling": "nau", "riders": "nau", "bamboo": "fuchuan", "bonnet": "barca", "spritsail": "caravelaRedonda", "topsail": "barca", "matting": "fuchuan"}

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	await process_frame
	var SH = load("res://scripts/ship.gd"); var TM = load("res://scripts/toon_materials.gd"); var SG = load("res://scripts/ship_gear.gd"); var SO = load("res://scripts/ship_outfit.gd"); var RO = load("res://scripts/ship_ropes.gd")
	var v := SubViewport.new()
	v.own_world_3d = true
	v.size = SIZE * 3
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(v)
	load("res://scripts/ship_stage.gd").light(v)
	var cam := Camera3D.new()
	cam.fov = 24.0
	v.add_child(cam)
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(4000, 4000)
	sea.mesh = pm
	sea.material_override = TM.make(Color(0.20, 0.42, 0.50))
	v.add_child(sea)
	for what: String in SO.data().goods:
		for state: String in SO.data().states:
			var kind: String = SO.data().goods[what].kind
			var m: Node3D = load(SH.model_path(ON[what])).instantiate()
			v.add_child(m)
			TM.apply(m)
			var r: Node3D = RO.new()
			m.add_child(r)
			r.setup(m, true)
			SG.show(m, ON[what], {}, {kind: ["fit:%s:%s" % [what, state]]})
			var at := Vector3(0, 1.3, -2.0)
			var from := Vector3(13.5, 3.8, -14.0)
			var on: Node3D = null
			if what in ["topsail", "spritsail"]:
				on = m.get_node("Pivot_SqGear%d" % (0 if what == "topsail" else 1))
				at = on.position + Vector3(0, -1.0, 0.2)
				from = at + Vector3(6.5, 1.0, -11.0) * (0.55 if what == "topsail" else 0.9)
			elif kind == "sail":
				on = m.find_children("Pivot_*", "", true, false)[0] if what == "bonnet" else m.find_child("Pivot_*Main*", true, false)
				var s := on.find_children("Sail_*", "", true, false)[0] as MeshInstance3D
				var b: AABB = s.global_transform * s.get_aabb()
				at = b.get_center() + Vector3(0, -b.size.y * (0.33 if what == "bonnet" else 0.1), 0)
				from = at + Vector3(0.45 if what == "bonnet" else 1.0, 0.05, 1.0 if what == "bonnet" else -0.5).normalized() * b.size.y * (1.75 if what == "bonnet" else 1.5)
			cam.position = from
			cam.look_at(at)
			for k in 3: await process_frame
			v.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			var im := v.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
			im.save_png("res://assets/items/gear_%s_%s.png" % [what, state])
			m.free()
	print("GEAR PICTURES done")
	quit()
