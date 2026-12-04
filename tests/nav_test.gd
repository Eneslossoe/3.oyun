extends SceneTree
## Geliştirme: gezinme ağı pişiyor mu, Doktore kürsüye çıkabiliyor mu, arkadaşlar hücrelere/mutfağa ulaşıyor mu?
var t := 0.0
var game: Node
var stage := 0
var t0 := 0.0

func _initialize() -> void:
	game = root.get_node("Game")
	game.p["intro_seen"] = true
	change_scene_to_file("res://scenes/" + (OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "ludus") + ".tscn")

func _process(delta: float) -> bool:
	t += delta
	var sc = current_scene
	if sc == null or not sc.has_method("setup_navigation"):
		return false
	if sc.hud and sc.hud.is_ui_open():
		sc.hud.close_modal()
	match stage:
		0:
			if sc.nav_ready:
				var nm: NavigationMesh = sc.nav_region.navigation_mesh
				print("[nav] hazır t=%.2f poligon=%d" % [t, nm.get_polygon_count()])
				stage = 1
				t0 = t
				if sc.get("doctore") == null:
					# kasaba: rastgele yürüyen halk
					stage = 10
					return false
				var d = sc.doctore
				game.time_min = 7.0 * 60.0 + 1.0
				d._phase = "x"
				d.global_position = Vector3(8, 0.1, 4)
				var map: RID = d.get_world_3d().navigation_map
				print("[yol] kürsü: ", NavigationServer3D.map_get_path(map, Vector3(0, 0, -8), sc.points["platform"], true))
				var spots := [Vector3(-33.3, 0, -25), Vector3(28, 0, 1.5), Vector3(32, 0, 18), Vector3(-31.5, 0, 5.5), Vector3(-30, 0, -8.5)]
				for i in sc.comrades.size():
					var c = sc.comrades[i]
					c.set_physics_process(true)
					c._rt = 999.0
					c._phase = "rollcall"
					c.routine = "test"
					c.global_position = Vector3(-3 + i * 2.0, 0.1, 8)
					c.walk_to(spots[i])
			elif t > 15.0:
				print("[nav] HATA: ağ pişmedi")
				quit(1)
				return true
		1:
			var d = sc.doctore
			if t - t0 > 25.0:
				print("[doktore] konum=", d.global_position.snapped(Vector3.ONE * 0.1), " hedefte=", not d.is_moving())
				var tg := [Vector3(-33.3, 0, -25), Vector3(28, 0, 1.5), Vector3(32, 0, 18), Vector3(-31.5, 0, 5.5), Vector3(-30, 0, -8.5)]
				for i in sc.comrades.size():
					var c = sc.comrades[i]
					print("[arkadaş] ", c.display_name, " konum=", c.global_position.snapped(Vector3.ONE * 0.1), " hedef=", tg[i], " vardı=", not c.is_moving(), " yol=", c._path.size())
				quit()
				return true
		10:
			if t - t0 > 20.0:
				var stuck := 0
				for f in sc.folk:
					print("[halk] ", f.display_name, " ", f.global_position.snapped(Vector3.ONE * 0.1), " yol=", f._path.size(), " takılma=", snappedf(f._stuck_total, 0.1))
				quit()
				return true
	return false
