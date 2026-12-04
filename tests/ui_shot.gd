extends SceneTree
## Geliştirme: Ludus'ta diyalog (portreli), karakter sayfası ve gladyatör listesi ekran görüntüleri.
## xvfb-run godot --path . --script res://tests/ui_shot.gd -- <çıktı_öneki>

var t := 0.0
var game: Node
var out := "/tmp/ui"
var step := 0

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else out
	game = root.get_node("Game")
	game.p["intro_seen"] = true
	game.p["tec"] = 5
	game.p["agi"] = 6
	change_scene_to_file("res://scenes/ludus.tscn")

func _snap(name: String) -> void:
	await process_frame
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("%s_%s.png" % [out, name])
	print("[shot] ", name)

func _process(delta: float) -> bool:
	t += delta
	var sc = current_scene
	if sc == null or sc.get("hud") == null:
		return false
	var hud = sc.hud
	match step:
		0:
			if t > 4.0:
				hud.close_modal()
				hud.dialog("Doktore", "Kalkanını tam vuruş anında kaldır: rakibin dengesi bozulur, sen de ustaca karşılık verirsin. Bir de bak: gardı hangi yanda? Öbür yandan vur!", [["Anladım, Doktore.", Callable()], ["Bir daha göster.", Callable()]])
				step = 1
				_snap("dialog")
		1:
			if t > 5.5:
				hud.close_modal()
				hud.open_character()
				step = 2
				_snap("stats")
		2:
			if t > 7.0:
				var tabs: Array = hud.find_children("*", "TabContainer", true, false)
				if tabs.size() > 0:
					tabs[0].current_tab = tabs[0].get_tab_count() - 1
				step = 3
				_snap("roster")
		3:
			if t > 8.5:
				quit()
				return true
	return false
