extends SceneTree
## Geliştirme: oyuncuyu bir işin başına koy, işi başlat ve birinci şahıs görüntüsünü çek.
## godot --path . --script res://tests/activity_shot.gd -- <önek>
var prefix := ""
var t := 0.0
var total := 0.0
var step := 0
# [saat, oyuncu konumu, yaw, pitch, çağrı, çekim anı (s)]
var acts := [
	[14.0, Vector3(25.0, 0.1, 20.9), 180.0, -8.0, "horse", 1.3],
	[12.5, Vector3(27.0, 0.1, -6.0), -90.0, -10.0, "kitchen", 0.75],
	[14.0, Vector3(31.0, 0.1, 18.0), -90.0, -5.0, "latrine", 2.5],
]

func _initialize() -> void:
	prefix = OS.get_cmdline_user_args()[0]
	root.get_node("Game").p["intro_seen"] = true
	change_scene_to_file("res://scenes/ludus.tscn")

func _process(delta: float) -> bool:
	t += delta
	total += delta
	if total > 60.0:
		quit(1)
		return true
	var game = root.get_node("Game")
	var sc = current_scene
	if sc == null or sc.get("player") == null or not is_instance_valid(sc.player):
		return false
	if sc.get("hud") and sc.hud.is_ui_open():
		sc.hud.close_modal()
	if step >= acts.size() * 2:
		quit()
		return true
	var a: Array = acts[step / 2]
	game.time_min = float(a[0]) * 60.0
	var pl = sc.player
	if step % 2 == 0:
		if t < 2.0:
			return false
		pl.cancel_activity()
		pl.global_position = a[1]
		pl.velocity = Vector3.ZERO
		pl.yaw = deg_to_rad(a[2])
		pl.pitch = deg_to_rad(a[3])
		game.p["bladder"] = 60.0
		match String(a[4]):
			"horse": sc._use_horse(pl, 1)
			"kitchen": sc._use_kitchen(pl)
			"latrine": sc._use_latrine(pl)
		print("[iş] ", a[4], " in_activity=", pl.in_activity(), " chore=", pl.chore_kind)
		step += 1
		t = 0.0
		return false
	if t < float(a[5]):
		return false
	root.get_texture().get_image().save_png("/tmp/claude-0/s/503277503505/scratchpad/%s_%d.png" % [prefix, step / 2])
	print("[çekim] ", a[4], " head_y=", pl.head.position.y, " vm=", pl.vm.chore_kind)
	step += 1
	t = 0.0
	return false
