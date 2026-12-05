extends SceneTree
## Geliştirme: sahneyi aç, oyuncuyu verilen noktalara koyup ekran görüntüsü al.
## godot --path . --script res://tests/shooter.gd -- res://scenes/ludus.tscn out_prefix "x,y,z,yaw,pitch;..." [hour]

var poses: Array = []
var prefix := ""
var t := 0.0
var idx := -1
var wait := 2.0
var hour := -1.0

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	prefix = a[1]
	for s in a[2].split(";"):
		var f := s.split(",")
		poses.append([Vector3(float(f[0]), float(f[1]), float(f[2])), float(f[3]), float(f[4])])
	if a.size() > 3:
		hour = float(a[3])
	if a.size() > 4 and a[4] == "touch":
		root.get_node("Game").settings["touch"] = true
	if a.size() > 5:
		wait = float(a[5]) # ilk çekimden önce bekleme (NPC'ler yerine varsın)
	root.get_node("Game").p["intro_seen"] = true
	if OS.get_environment("LUDUS_LANG") != "":
		root.get_node("I18n").set_lang(OS.get_environment("LUDUS_LANG"))
	change_scene_to_file(a[0])

var total := 0.0

func _process(delta: float) -> bool:
	t += delta
	total += delta
	if total > maxf(45.0, wait + 30.0):
		quit(1)
		return true
	var game = root.get_node("Game")
	if hour >= 0.0:
		game.time_min = hour * 60.0
	var sc = current_scene
	if sc and sc.get("hud") and sc.hud.is_ui_open():
		sc.hud.close_modal()
	if t < wait:
		return false
	var pl = null
	for n in get_nodes_in_group("local_player"):
		pl = n
	if pl == null:
		return false
	if idx >= 0:
		var img := root.get_texture().get_image()
		img.save_png("/tmp/claude-0/s/503277503505/scratchpad/%s_%d.png" % [prefix, idx])
	idx += 1
	if idx >= poses.size():
		quit()
		return true
	var p = poses[idx]
	pl.global_position = p[0]
	pl.velocity = Vector3.ZERO
	pl.yaw = deg_to_rad(p[1])
	pl.pitch = deg_to_rad(p[2])
	t = wait - 0.6
	return false
