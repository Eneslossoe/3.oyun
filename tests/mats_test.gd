extends Node3D

func _ready() -> void:
	var e := B.environment(self)
	var i := 0
	for n in ["sand", "sandstone", "wood", "marble_floor", "plaster", "cobble", "dirt", "roof_tiles"]:
		B.box(self, Vector3(1.6, 1.6, 1.6), Vector3(-6.3 + i * 1.8, 0.8, 0), B.mat(n, 0.5), false)
		i += 1
	var pm := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(40, 40)
	pm.mesh = p
	pm.material_override = B.mat("sand", 0.25)
	add_child(pm)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 2.5, 7)
	cam.rotation_degrees = Vector3(-12, 0, 0)
	add_child(cam)
	await get_tree().create_timer(0.5).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/claude-0/s/503277503505/scratchpad/mats.png")
	get_tree().quit()
