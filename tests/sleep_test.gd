extends SceneTree
## Geliştirme: gece okul arkadaşları yataklarında uyuyor mu? Ekran görüntüsü + durum çıktısı.
var t := 0.0
var game: Node
var shots := 0
var stage := 0
var t_shot := 0.0
const CAMS := [[Vector3(-32.1, 1.75, -24.6), 20.0, -32.0], [Vector3(-31.6, 1.6, -26.2), 46.7, -23.0], [Vector3(-24.8, 1.75, -24.0), 30.0, -28.0]]

func _initialize() -> void:
	game = root.get_node("Game")
	game.p["intro_seen"] = true
	game.time_min = 22.5 * 60.0
	change_scene_to_file("res://scenes/ludus.tscn")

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
			game.time_min = 23.0 * 60.0
			for c in sc.comrades:
				c._rt = 0.0
				c.global_position = sc.comrade_spot(c, "sleep")["pos"]
			stage = 1
			t_shot = t + 5.0
		1:
			if t >= t_shot:
				if shots > 0:
					root.get_texture().get_image().save_png("/tmp/claude-0/s/503277503505/scratchpad/sleep_%d.png" % (shots - 1))
				if shots >= CAMS.size():
					for c in sc.comrades:
						print("[uyku] ", c.display_name, " sleeping=", c.sleeping, " routine=", c.routine, " pos=", c.global_position.snapped(Vector3.ONE * 0.1))
					game.time_min = 7.1 * 60.0
					for c in sc.comrades:
						c._rt = 0.0
					stage = 2
					t_shot = t + 1.0
					return false
				var c: Array = CAMS[shots]
				pl.global_position = c[0] - Vector3(0, 1.6, 0)
				pl.velocity = Vector3.ZERO
				pl.yaw = deg_to_rad(c[1])
				pl.pitch = deg_to_rad(c[2])
				shots += 1
				t_shot = t + 0.5
		2:
			if t >= t_shot:
				for c in sc.comrades:
					print("[sabah] ", c.display_name, " sleeping=", c.sleeping, " routine=", c.routine)
				quit()
				return true
	return false
