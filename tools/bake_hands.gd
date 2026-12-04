extends SceneTree
## tools/gen_hands.py çıktısını (.bin) Godot ArrayMesh kaynağına (.res) çevirir.
## godot --headless --path . --script res://tools/bake_hands.gd
const DIR := "res://assets/models/hands/"

func _initialize() -> void:
	var da := DirAccess.open(DIR)
	for f in da.get_files():
		if not f.ends_with(".bin"):
			continue
		var buf := FileAccess.get_file_as_bytes(DIR + f)
		var nv := buf.decode_u32(0)
		var ni := buf.decode_u32(4)
		var fl := buf.slice(8, 8 + nv * 9 * 4).to_float32_array()
		var idx := buf.slice(8 + nv * 9 * 4, 8 + nv * 9 * 4 + ni * 4).to_int32_array()
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		v.resize(nv)
		n.resize(nv)
		c.resize(nv)
		for i in nv:
			var o := i * 9
			v[i] = Vector3(fl[o], fl[o + 1], fl[o + 2])
			n[i] = Vector3(fl[o + 3], fl[o + 4], fl[o + 5])
			c[i] = Color(fl[o + 6], fl[o + 7], fl[o + 8])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var out := DIR + f.get_basename() + ".res"
		var err := ResourceSaver.save(m, out, ResourceSaver.FLAG_COMPRESS)
		print("%s: %d köşe, %d üçgen -> %s (%s)" % [f, nv, ni / 3, out, error_string(err)])
	quit()
