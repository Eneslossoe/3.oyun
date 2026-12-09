extends SceneTree
## El ağlarını önceden pişirir: her karakter modelinin kendi eli avucun içine küçültülür (yerine
## organik el ağları bağlanır; humanoid.gd _build_fist) ve assets/models/handless/<model>_<ağ>.res
## olarak yazılır; el ölçüleri "fist_params", ten rengi "skin_tone" üst verisinde.
## Telefonda çalışma anında ağ geri okunmaz.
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
			m.set_meta("skin_tone", e["tone"])
			var path := "res://assets/models/handless/%s_%s.res" % [id, mi.name]
			var err := ResourceSaver.save(m, path, ResourceSaver.FLAG_COMPRESS)
			print("[el] %s -> %s (%s) ton=%s" % [id, path, error_string(err), str(e["tone"])])
			n += 1
		h.free()
	print("[yumruk] %d ağ yazıldı" % n)
	quit()
