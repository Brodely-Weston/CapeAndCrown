extends SceneTree
## Headless check of every ship's sails over their whole range of bracing and both fills:
##  - head room: the lowest canvas over the deck, above the deck beneath it (want >= 1.8 m)
##  - masts/tops/bowsprit: how far canvas or yard would reach into one (negative = would clip without the shader's push)
##  - shrouds/stays: how many points the shader has to push clear
##   godot --headless -s tests/sail_clearance.gd
const TYPES := ["barca", "bergantim", "lightCaravel", "barinel", "caravelaRedonda", "fusta", "nau", "galleon", "galley", "crayer", "balinger", "bark", "greatShip",
	"nef", "barque", "pinasse", "carraque", "cog", "hulk", "buss", "knarr", "birlinn", "fragata", "galiot",
	"galleass", "santisimaTrinidad", "galeaGrossa", "bastarda", "tarida", "naveLatina", "marciliana", "caramoussal", "feluca", "djerm", "caique", "sambuk", "mtepe", "parao", "dhoni", "lancaran", "jong", "wangkang", "ghe", "korakora", "karakoa", "balangay", "fuchuan", "shachuan", "kenminsen", "sekibune", "kobaya", "maengseon", "jounseon", "koch", "lodya", "ushkuy", "shnyaka", "skuta", "femboring", "tongiaki", "kaulua", "proa", "lakatoi", "wakataua", "masawa", "itaomachip", "balsa"]

func _initialize() -> void:
	await process_frame
	var W = root.get_node("World")
	for id in TYPES:
		var st: Dictionary = W.ships[id]
		var ps: PackedScene = load("res://assets/models/%s.glb" % st.model)
		var model: Node3D = ps.instantiate()
		root.add_child(model)
		await process_frame
		var deck := {}
		var dp := model.find_child("DeckProfile", true, false)
		var prof: Array = []
		if dp:
			for c: Node3D in dp.get_children():
				prof.append(model.to_local(c.global_position))
		var lines: Array = []
		var ends := {}
		for e: Node3D in model.find_children("Line_*", "", true, false):
			var p := String(e.name).split("_")
			var k := "_".join(p.slice(0, 4))
			var d: Dictionary = ends.get(k, {"r": float(p[2]) / 1000.0, "g": p[3]})
			d[p[4]] = model.to_local(e.global_position)
			ends[k] = d
		for k in ends:
			if ends[k].has("A") and ends[k].has("B"): lines.append(ends[k])
		var worst_head := 99.0
		var worst_hard := 99.0
		var pushes := 0
		var report := ""
		for piv: Node3D in model.find_children("Pivot_*", "", true, false):
			var n := String(piv.name).substr(6)
			var sail := piv.find_child("Sail_" + n, false, false) as MeshInstance3D
			var yard := piv.find_child("Yard_" + n, false, false) as MeshInstance3D
			if sail == null: continue
			var sq := n.begins_with("Sq")
			var limn := piv.find_child("BraceLimit_" + n, false, false) as Node3D
			var offn := piv.find_child("SideOffset_" + n, false, false) as Node3D
			var lim: float = limn.position.x if limn else 0.55
			var off: float = offn.position.x if offn else 0.0
			var A := Vector3(0, 0, -1) if sq else Vector3(1, 0, 0)
			var verts: PackedVector3Array = sail.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var yv: PackedVector3Array = yard.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if yard else PackedVector3Array()
			var sail_head := 99.0
			var sail_hard := 99.0
			for side in ([1.0] if sq else [1.0, -1.0]):
				for k in 7:
					var br := -lim + 2.0 * lim * k / 6.0
					if not sq: br = side * lim * k / 6.0
					piv.rotation.y = br
					if not sq:
						sail.position.x = off * side
						yard.position.x = off * side
					for fill in ([1.0, -1.0] if sq else [side]):
						var xf := model.global_transform.affine_inverse() * sail.global_transform
						for i in range(0, verts.size(), 3):
							var v := verts[i]
							v += A * v.dot(A) * (fill - 1.0)
							var p := xf * v
							if not prof.is_empty() and absf(p.x) < float(st.beam) * 0.42:
								var best: Vector3 = prof[0]
								for q in prof:
									if absf(q.z - p.z) < absf(best.z - p.z): best = q
								if absf(best.z - p.z) < 0.3:
									sail_head = minf(sail_head, p.y - best.y)
							for ln in lines:
								var a: Vector3 = ln.A
								var ab: Vector3 = ln.B - a
								var h := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
								var d := p.distance_to(a + ab * h) - float(ln.r)
								var g: String = ln.g
								if g == "mast" or g == "top" or g == "sprit":
									sail_hard = minf(sail_hard, d)
								elif d < 0.0:
									pushes += 1
					# yards are rigid: check them against masts and tops only
					var yx := model.global_transform.affine_inverse() * (yard.global_transform if yard else sail.global_transform)
					for i in range(0, yv.size(), 2):
						var p2 := yx * yv[i]
						for ln in lines:
							var g2: String = ln.g
							if g2 != "mast" and g2 != "top": continue
							var a2: Vector3 = ln.A
							var ab2: Vector3 = ln.B - a2
							var h2 := clampf((p2 - a2).dot(ab2) / ab2.length_squared(), 0.0, 1.0)
							var d2 := p2.distance_to(a2 + ab2 * h2) - float(ln.r) + 0.06
							if d2 < -0.02 and h2 > 0.02 and h2 < 0.98:
								report += "  YARD %s touches a mast (%.2f m at brace %.2f)\n" % [n, d2, br]
			piv.rotation.y = 0.0
			worst_head = minf(worst_head, sail_head)
			worst_hard = minf(worst_hard, sail_hard)
			report += "  %-12s head room %5.2f m   nearest mast/top %5.2f m\n" % [n, sail_head, sail_hard]
		print("%s: head room %.2f m, masts %.2f m, shroud/stay pushes %d\n%s" % [id, worst_head, worst_hard, pushes, report])
		model.queue_free()
	quit()
