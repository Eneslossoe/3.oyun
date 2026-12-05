extends SceneTree
## Geliştirme: sahneyi yukarıdan (ortografik) ve eğik açıdan çek.
## godot --path . --script res://tests/top_shot.gd -- res://scenes/ludus.tscn out_prefix [boyut] [merkez_x] [merkez_z] [saat]
var prefix := ""
var t := 0.0
var step := 0
var size := 220.0
var center := Vector3(0, 0, 8)
var hour := 10.0
var cam: Camera3D

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	prefix = a[1]
	if a.size() > 2:
		size = float(a[2])
	if a.size() > 4:
		center = Vector3(float(a[3]), 0, float(a[4]))
	if a.size() > 5:
		hour = float(a[5])
	root.get_node("Game").p["intro_seen"] = true
	change_scene_to_file(a[0])

func _process(delta: float) -> bool:
	t += delta
	var game = root.get_node("Game")
	game.time_min = hour * 60.0
	var sc = current_scene
	if sc == null or t < 4.0:
		return false
	if sc.get("hud") and sc.hud:
		sc.hud.visible = false
		for c in sc.hud.get_children():
			if c is CanvasItem:
				c.visible = false
	if step == 0:
		cam = Camera3D.new()
		sc.add_child(cam)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = size
		cam.far = 2000.0
		cam.global_position = center + Vector3(0, 400, 0)
		cam.look_at(center, Vector3(0, 0, -1))
		cam.make_current()
		step = 1
		t = 3.0
		return false
	if step == 1 and t > 4.0:
		root.get_texture().get_image().save_png("/tmp/claude-0/s/503277503505/scratchpad/%s_top.png" % prefix)
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.fov = 60.0
		cam.global_position = center + Vector3(0, size * 0.55, size * 0.75)
		cam.look_at(center + Vector3(0, 0, -size * 0.15))
		step = 2
		t = 3.0
		return false
	if step == 2 and t > 4.0:
		root.get_texture().get_image().save_png("/tmp/claude-0/s/503277503505/scratchpad/%s_persp.png" % prefix)
		quit()
		return true
	return false
