extends SceneTree
## Yumruk ağlarını önceden pişirir: her karakter modelinin ağında parmaklar avuç yönüne bükülür
## (humanoid.gd _build_fist) ve assets/models/fists/<model>_<ağ>.res olarak yazılır; tutuş
## parametreleri ağın "fist_params" üst verisinde. Telefonda çalışma anında ağ geri okunmaz.
## Çalıştırma: xvfb-run godot --path . --rendering-driver opengl3 --script res://tools/bake_fists.gd

func _initialize() -> void:
	var H = load("res://scripts/core/humanoid.gd")
	var n := 0
	for f in DirAccess.get_files_at("res://assets/models/chars"):
		if not f.ends_with(".glb"):
			continue
		var id := f.get_basename()
		var h = H.new()
		root.add_child(h)
		h.setup(id)
		for mi in h.mesh_instances:
			var e: Dictionary = h._build_fist(mi, mi.mesh)
			if e["mesh"] == null:
				print("[yumruk] %s/%s: atlandı" % [id, mi.name])
				continue
			var m: ArrayMesh = e["mesh"]
			m.set_meta("fist_params", e["params"])
			var path := "res://assets/models/fists/%s_%s.res" % [id, mi.name]
			var err := ResourceSaver.save(m, path, ResourceSaver.FLAG_COMPRESS)
			print("[yumruk] %s -> %s (%s)" % [id, path, error_string(err)])
			n += 1
		h.free()
	print("[yumruk] %d ağ yazıldı" % n)
	quit()
