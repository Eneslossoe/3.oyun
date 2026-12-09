extends SceneTree
## Geliştirme: arenada dövüş arayüzünün ekran görüntüleri (yön yıldızı, üst rakip çubuğu, vuruş yazısı,
## şerit duyuru, tur sayacı). Kullanım:
## xvfb-run godot --path . --script res://tests/combat_shot.gd -- <çıktı_öneki> [touch]

var t := 0.0
var game: Node
var pl: Node3D
var out := "/tmp/cs"
var shots := {}
var _windups := 0

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else out
	game = root.get_node("Game")
	game.p["intro_seen"] = true
	game.p["weapon"] = "rudis"
	game.p["shield"] = "wicker"
	game.settings["touch"] = a.size() > 1 and a[1] == "touch"
	if OS.get_environment("LUDUS_CAMERA") != "":
		game.settings["camera"] = OS.get_environment("LUDUS_CAMERA")
	if OS.get_environment("LUDUS_LANG") != "":
		root.get_node("I18n").set_lang(OS.get_environment("LUDUS_LANG"))
	game.spawn_tag = "exhibition:"
	change_scene_to_file("res://scenes/arena.tscn")

func _shot(name: String) -> void:
	if shots.has(name):
		return
	shots[name] = true
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png("%s_%s.png" % [out, name])
	print("[shot] ", name)

func _process(delta: float) -> bool:
	t += delta
	var sc = current_scene
	if t > 90.0 or (sc and sc.name != "Arena"):
		quit()
		return true
	if sc == null:
		return false
	if sc.get("hud") and sc.hud.is_ui_open():
		sc.hud.close_modal()
	if pl == null:
		for n in root.get_tree().get_nodes_in_group("local_player"):
			pl = n
		return false
	if sc.state != "fight":
		return false
	var foe: Node3D = null
	for e in sc.enemies:
		if is_instance_valid(e) and e.is_alive():
			foe = e
			break
	if foe == null:
		return false
	var d: Vector3 = foe.global_position - pl.global_position
	d.y = 0
	pl.yaw = atan2(-d.x, -d.z)
	pl.pitch = -0.05
	if d.length() > 2.2:
		pl.global_position += d.normalized() * delta * 4.0
	if foe.state == "windup":
		var tts: float = foe.time_to_strike()
		if tts > foe.windup_total * 0.6:
			_shot("windup_early")
		elif tts < 0.2:
			_shot("windup_perfect")
	if t > 20.0 and not shots.has("kombo"):
		sc.hud.combat_text("KOMBO!", Color(1, 0.75, 0.25))
		sc.hud.banner("Antrenman Tamamlandı!", "Kalkan idmanı · +20 Deneyim")
		_shot("kombo")
	if shots.size() >= 3 and t > 22.0:
		quit()
		return true
	return false
