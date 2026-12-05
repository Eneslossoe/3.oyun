extends SceneTree
## Geliştirme: arkadaşlara belirli rutini zorla (yerine ışınla), sonra verilen noktalardan çek.
## godot --path . --script res://tests/routine_shot.gd -- <önek> <saat> "idx:rutin,idx:rutin" "x,y,z,yaw,pitch;..."
var poses: Array = []
var prefix := ""
var hour := 14.0
var assign: Array = []
var t := 0.0
var total := 0.0
var idx := -2

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	prefix = a[0]
	hour = float(a[1])
	for s in a[2].split(","):
		assign.append([int(s.get_slice(":", 0)), s.get_slice(":", 1)])
	for s in a[3].split(";"):
		var f := s.split(",")
		poses.append([Vector3(float(f[0]), float(f[1]), float(f[2])), float(f[3]), float(f[4])])
	root.get_node("Game").p["intro_seen"] = true
	change_scene_to_file("res://scenes/ludus.tscn")

func _process(delta: float) -> bool:
	t += delta
	total += delta
	if total > 60.0:
		quit(1)
		return true
	var game = root.get_node("Game")
	game.time_min = hour * 60.0
	var sc = current_scene
	if sc == null or not sc.get("comrades") or sc.comrades.is_empty():
		return false
	if sc.get("hud") and sc.hud.is_ui_open():
		sc.hud.close_modal()
	if t < 2.0:
		return false
	if idx == -2:
		for asg in assign:
			var c = sc.comrades[asg[0]]
			var pts: Dictionary = sc.comrade_spot(c, asg[1])
			c._phase = game.phase()
			c._rt = 999.0
			c.routine = asg[1]
			c._arrived = false
			c._spot = pts.get("pos", c.global_position)
			c._look = pts.get("look", c._spot + Vector3(0, 0, -1))
			c._seat = pts.get("seat", Vector3.INF)
			c._horse = int(pts.get("horse", -1))
			c.global_position = c._spot + Vector3(0, 0.05, 0)
			c.walk_to(c._spot)
			print("[atandı] ", c.display_name, " -> ", asg[1], " @ ", c._spot)
		idx = -1
		t = 0.0
		return false
	if t < 3.5:
		return false
	var pl = null
	for n in get_nodes_in_group("local_player"):
		pl = n
	if pl == null:
		return false
	if idx >= 0:
		root.get_texture().get_image().save_png("/tmp/claude-0/s/503277503505/scratchpad/%s_%d.png" % [prefix, idx])
	idx += 1
	if idx >= poses.size():
		for asg in assign:
			var c = sc.comrades[asg[0]]
			print("[durum] ", c.display_name, " routine=", c.routine, " seated=", c.seated, " anim=", c.body.current if c.body else "")
		quit()
		return true
	var p = poses[idx]
	pl.global_position = p[0]
	pl.velocity = Vector3.ZERO
	pl.yaw = deg_to_rad(p[1])
	pl.pitch = deg_to_rad(p[2])
	t = 2.9
	return false
