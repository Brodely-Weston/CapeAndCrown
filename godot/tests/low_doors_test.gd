extends SceneTree
## Stage 2.48: into every house of every culture, on foot. The captain is set down before each door and walks in: does he get in, and is his head under the lintel and the eaves the whole way (roofs aren't solid,
## so that is looked at by itself)?   godot --headless --path godot -s tests/low_doors_test.gd [-- cultures ... --show]
const AT_ONCE := 24
var world: Node3D
var bad := 0
var said := 0

func _initialize() -> void: _run.call_deferred()

func _why(p: CharacterBody3D) -> String:
	for i in p.get_slide_collision_count():
		var c := p.get_slide_collision(i)
		if c.get_normal().y < 0.5: return "stopped by something %.2f m over his feet, %.2f aside, facing (%.1f %.1f %.1f)" % [c.get_position().y - p.global_position.y, c.get_position().x - p.global_position.x, c.get_normal().x, c.get_normal().y, c.get_normal().z]
	return ""


func _run() -> void:
	await process_frame
	var CR = load("res://scripts/character_rig.gd")
	var P = load("res://scripts/player.gd")
	var W = load("res://scripts/town_walk.gd")
	root.get_node("Captain").where = ""
	for a: String in ["run", "crouch", "move_left", "move_right", "move_forward", "move_back"]: if not InputMap.has_action(a): InputMap.add_action(a)
	world = Node3D.new()
	root.add_child(world)
	var keys: Array = Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return not a.begins_with("--"))
	if keys.is_empty():
		for f in DirAccess.get_files_at("res://data/town_kits"): keys.append(f.get_basename())
	var n := 0
	var bent := 0
	var least := 9.0
	var most := 0.0
	for key: String in keys:
		var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/town_kits/%s.json" % key))
		var glb: Node = load(D.model).instantiate()
		var names: Array = D.buildings.keys().filter(func(b: String) -> bool: return D.buildings[b].get("enter", false))
		var i := 0
		while i < names.size():
			var lot: Array = []
			var walk = W.new()
			for b: String in names.slice(i, i + AT_ONCE):
				var m: Dictionary = D.buildings[b]
				var node := Node3D.new()
				node.position = Vector3((lot.size() % 6) * 90.0, 0, (lot.size() / 6) * 90.0)
				world.add_child(node)
				for l: String in ["_L0", "_L1", "_Roof"]:
					var mi := glb.find_child(b + l, true, false) as MeshInstance3D
					if mi == null: continue
					var body := StaticBody3D.new()
					body.collision_layer = 1 if l != "_Roof" else 256
					body.collision_mask = 0
					var cs := CollisionShape3D.new()
					var tri := ConcavePolygonShape3D.new()
					tri.set_faces(mi.mesh.get_faces())
					cs.shape = tri
					body.add_child(cs)
					node.add_child(body)
				var floor_ := StaticBody3D.new()
				var fs := CollisionShape3D.new()
				var bx := BoxShape3D.new()
				bx.size = Vector3(60, 1, 60)
				fs.shape = bx
				fs.position.y = -0.5
				floor_.add_child(fs)
				node.add_child(floor_)
				var h := {"meta": m, "at": node.transform, "inv": node.transform.affine_inverse()}
				if m.has("head"): walk._is_low(h)
				var sill: float = m.get("sill", m.levels[0])
				var front: float = -float(m.front)
				var far := 0.9 if m.get("aside", false) else 3.0
				var dx := float(m.door[0]) + (0.0 if float(m.door[1]) < 2.2 or sill > 0.35 else -float(m.door[1]) * 0.5 + 0.75)
				if m.has("ladder"):                              # (stairs are walked up as a slope, as TownWalk has it)
					var l: Array = m.ladder                              # [x, y of its top edge, how high, y of its foot, what it stands on]
					dx = l[0]
					var ramp := StaticBody3D.new()
					var rs := CollisionShape3D.new()
					var rt := ConvexPolygonShape3D.new()
					var z0 := -float(l[1]) + 0.01
					var z1 := maxf(-float(l[3]), z0 + (float(l[2]) - float(l[4])) * 1.3)
					var top_: float = l[2]
					var low: float = l[4]
					rt.points = PackedVector3Array([Vector3(dx - 0.6, low, z1), Vector3(dx + 0.6, low, z1), Vector3(dx - 0.6, top_, z0), Vector3(dx + 0.6, top_, z0), Vector3(dx - 0.6, low, z0), Vector3(dx + 0.6, low, z0)])
					rs.shape = rt
					ramp.add_child(rs)
					node.add_child(ramp)
					far = maxf(z1, -float(m.box[1])) - front + 0.6
				else:                                                                     # (and the slope up to the doorstep)
					var step := StaticBody3D.new()
					var ss := CollisionShape3D.new()
					var st := ConcavePolygonShape3D.new()
					var hw := minf(float(m.door[1]), 1.6) * 0.5 + 0.25
					var o := front + float(m.get("porch", 0.0)) + (float(m.loggia) if m.has("loggia") else 0.0)
					var a := Vector3(dx - hw, -0.06, o + 1.0)
					var c := Vector3(dx - hw, sill, o + 0.16)
					var e_ := Vector3(dx - hw, sill, front - 0.5)
					var r := Vector3(hw * 2.0, 0, 0)
					st.set_faces(PackedVector3Array([a, c, c + r, a, c + r, a + r, c, e_, e_ + r, c, e_ + r, c + r]))
					st.backface_collision = true
					ss.shape = st
					step.add_child(ss)
					if sill < 0.7 and not m.get("aside", false): node.add_child(step)
					if far > 1.0: far = maxf(3.0, -float(m.box[1]) - front + 1.0)
				var p: CharacterBody3D = P.new()
				world.add_child(p)
				p.headroom = walk.headroom
				p.input_enabled = false
				p.global_position = node.position + Vector3(dx, (sill if far < 1.0 else 0.0) + 0.05, front + far)
				p.auto_move = Vector2(0, -1)
				lot.append({"b": b, "p": p, "node": node, "to": front - minf(0.5 if m.get("open", false) else 0.9, (float(m.inner[3]) - float(m.inner[1])) * 0.35 + 0.3), "x": dx, "in": false, "low": 0.0, "over": 0.0, "where": 0.0})
			for f in 600:
				await physics_frame
				var left := false
				for e: Dictionary in lot:
					if e["in"]: continue
					var p: CharacterBody3D = e.p
					var z: float = p.global_position.z - e.node.position.z
					# is his crown under what is over it? (a ray from his neck up to it, and one just before his face)
					e.low = maxf(e.low, p.stoop)
					if f % 3 == 0:
						var head: Node3D = p.rig.parts.Head
						var t: Transform3D = (p.rig.node as Node3D).global_transform * (p.rig.parts.Hips as Node3D).transform * (p.rig.parts.Torso as Node3D).transform * head.transform
						t.origin = (p.rig.node as Node3D).global_transform * ((p.rig.parts.Hips as Node3D).transform * ((p.rig.parts.Torso as Node3D).transform * head.position))
						var up := 0.27 * float(p.rig.scale)
						var top: Vector3 = t.origin + (t.basis.y).normalized() * up
						var sp := world.get_world_3d().direct_space_state
						var q := PhysicsRayQueryParameters3D.create(Vector3(top.x, p.global_position.y + 0.6, top.z), top, 256)
						q.hit_back_faces = false
						var hit := sp.intersect_ray(q)
						if hit and top.y - hit.position.y > e.over:
							e.over = top.y - hit.position.y
							e.where = z + float(D.buildings[e.b].front)
					if z < e.to:
						e["in"] = true
						p.auto_move = Vector2.ZERO
					else: left = true
				if not left: break
			for e: Dictionary in lot:
				n += 1
				if e.low > 0.05: bent += 1
				var z: float = e.p.global_position.z - e.node.position.z + float(D.buildings[e.b].front)
				if not e["in"]:
					bad += 1
					print("FAIL   %-28s not in: %.2f m before the front, %.2f m up, bent %.2f  %s" % [e.b, z, e.p.global_position.y, e.p.stoop, _why(e.p)])
				elif e.over > 0.07:
					bad += 1
					print("FAIL   %-28s his head is %.0f mm in the roof at %.2f, bent %.2f" % [e.b, e.over * 1000.0, e.where, e.low])
				most = maxf(most, e.low)
				e.p.free()
				e.node.free()
			walk.free()
			i += AT_ONCE
		glb.free()
	print("%d houses walked into, stooping in %d; %d where it can't be done" % [n, bent, bad])
	print("LOW DOORS TEST ", "PASSED" if bad == 0 else "FAILED")
	quit(mini(bad, 100))
