extends SceneTree
## Geliştirme: el bölgesindeki köşelerin hangi kemiğe ağırlıklı olduğu (parmak kıvırma için).
func _initialize() -> void:
	for id in ["tiro", "murmillo"]:
		var ps: PackedScene = load("res://assets/models/chars/%s.glb" % id)
		var m: Node3D = ps.instantiate()
		root.add_child(m)
		var sk: Skeleton3D = m.find_child("GeneralSkeleton", true, false)
		var hb := sk.find_bone("LeftHand")
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			var skin: Skin = mi.skin
			var bind_i := -1
			var names := {}
			for b in skin.get_bind_count():
				var nm := skin.get_bind_name(b)
				var bi := skin.get_bind_bone(b) if nm == "" else sk.find_bone(nm)
				names[b] = sk.get_bone_name(bi) if bi >= 0 else nm
				if bi == hb:
					bind_i = b
			var bind := skin.get_bind_pose(bind_i)
			var hist := {}
			var arr: Array = mi.mesh.surface_get_arrays(0)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var ws: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			for i in vs.size():
				var p := bind * vs[i]
				if p.y < 0.0 or p.y > 0.25 or absf(p.x) > 0.12 or absf(p.z) > 0.08:
					continue
				var best := -1
				var bw := 0.0
				for j in 4:
					if ws[i * 4 + j] > bw:
						bw = ws[i * 4 + j]
						best = bones[i * 4 + j]
				var band := int(p.y / 0.02)
				var key := "%s y%02d" % [names.get(best, "?"), band]
				hist[key] = hist.get(key, 0) + 1
			var keys := hist.keys()
			keys.sort()
			print(id, " ", mi.name, ": ", ", ".join(keys.map(func(k): return "%s=%d" % [k, hist[k]])))
		m.queue_free()
	quit()
