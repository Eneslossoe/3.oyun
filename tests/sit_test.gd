extends SceneTree
## Geliştirme: okul arkadaşları sıraya doğru oturuyor mu (kalça yüksekliği), ekran görüntüleri.
## xvfb-run godot --path . --script res://tests/sit_test.gd -- <çıktı_öneki>

var t := 0.0
var game: Node
var out := "/tmp/sit"
var stage := 0
var t_next := 0.0
var shots := 0
## [kamera konumu, yaw, pitch]
const CAMS := [[Vector3(32.5, 1.0, -0.6), 60.0, -6.0], [Vector3(29.0, 1.4, 4.4), 0.0, -14.0], [Vector3(-8.5, 1.1, 12.2), 70.0, -6.0], [Vector3(-14.0, 1.3, 11.0), 180.0, -10.0]]

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else out
	game = root.get_node("Game")
	game.p["intro_seen"] = true
	game.time_min = 12.2 * 60.0
	change_scene_to_file("res://scenes/ludus.tscn")

func _hips_y(c) -> float:
	var sk: Skeleton3D = c.body.skel
	var hb := sk.find_bone("Hips")
	return (sk.global_transform * sk.get_bone_global_pose(hb)).origin.y

func _process(delta: float) -> bool:
	t += delta
	var sc = current_scene
	if sc == null or sc.get("comrades") == null:
		return false
	if sc.hud and sc.hud.is_ui_open():
		sc.hud.close_modal()
	var pls := get_nodes_in_group("local_player")
	if t < 1.5 or pls.is_empty():
		return false
	var pl = pls[0]
	match stage:
		0:
			# 0-2 yemekte, 3-4 dinlenme sırasında
			for c in sc.comrades:
				var r: String = "eat" if c.idx < 3 else "rest"
				var sp: Dictionary = sc.comrade_spot(c, r)
				c.routine = r
				c._rt = 999.0
				c._arrived = false
				c._spot = sp["pos"]
				c._look = sp["look"]
				c._seat = sp.get("seat", Vector3.INF)
				c.global_position = sp["pos"] + Vector3(0, 0.05, 0)
				c._has_goal = false
			stage = 1
			t_next = t + 4.0
		1:
			if t >= t_next:
				for c in sc.comrades:
					print("[otur] %s %s seated=%s anim=%s actor_y=%.2f kalca_y=%.2f oturak_y=%.2f fark=%.2f" % [c.display_name, c.routine, c.seated, c.body.current, c.global_position.y, _hips_y(c), c._seat.y if c._seat != Vector3.INF else -1.0, _hips_y(c) - (c._seat.y if c._seat != Vector3.INF else 0.0)])
				stage = 2
				t_next = t
		2:
			if t >= t_next:
				if shots > 0:
					root.get_texture().get_image().save_png("%s_%d.png" % [out, shots - 1])
				if shots >= CAMS.size():
					quit()
					return true
				var cm: Array = CAMS[shots]
				var cam: Camera3D = sc.get_node_or_null("TestCam")
				if cam == null:
					cam = Camera3D.new()
					cam.name = "TestCam"
					cam.fov = 60.0
					sc.add_child(cam)
				cam.global_position = cm[0]
				cam.rotation = Vector3(deg_to_rad(cm[2]), deg_to_rad(cm[1]), 0)
				cam.make_current()
				sc.hud.visible = false
				shots += 1
				t_next = t + 0.6
	return false
