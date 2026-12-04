extends Node3D
## Geliştirme testi: `godot --path . res://tests/probe.tscn -- aabb`

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var t: String = args[0] if args.size() > 0 else "aabb"
	if t == "aabb":
		for id in B.PROPS.keys():
			var ps = load("res://assets/models/props/%s.glb" % id)
			if ps == null:
				continue
			var inst = ps.instantiate()
			var a: AABB = B._aabb_of("x" + id, inst)
			var tris := 0
			for m in inst.find_children("*", "MeshInstance3D", true, false):
				for s in m.mesh.get_surface_count():
					var arr = m.mesh.surface_get_arrays(s)
					tris += (arr[Mesh.ARRAY_INDEX].size() / 3) if arr[Mesh.ARRAY_INDEX] else arr[Mesh.ARRAY_VERTEX].size() / 3
			print(id, " size=", a.size, " tris=", tris)
			inst.free()
		for id in Humanoid.HEIGHTS.keys():
			var ps = load("res://assets/models/chars/%s.glb" % id)
			var inst = ps.instantiate()
			var tris := 0
			for m in inst.find_children("*", "MeshInstance3D", true, false):
				for s in m.mesh.get_surface_count():
					var arr = m.mesh.surface_get_arrays(s)
					tris += (arr[Mesh.ARRAY_INDEX].size() / 3) if arr[Mesh.ARRAY_INDEX] else arr[Mesh.ARRAY_VERTEX].size() / 3
			print("char ", id, " tris=", tris)
			inst.free()
	get_tree().quit()
