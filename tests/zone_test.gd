extends SceneTree
## Geliştirme: ortam ses bölgeleri. Korudaki/avludaki orman sesi ve çarşı merkezindeki/kıyısındaki
## kalabalık sesinin düzeyini yazdırır. godot --headless --path . --script res://tests/zone_test.gd
var t := 0.0
var stage := 0
var t_next := 1.5
var game: Node
var sfx: Node

func _initialize() -> void:
	game = root.get_node("Game")
	sfx = root.get_node("Sfx")
	game.new_profile("Test", "trak")
	game.p["intro_seen"] = true
	game.time_min = 10.0 * 60.0
	change_scene_to_file("res://scenes/ludus.tscn")

func _vol(n: String) -> String:
	var p: AudioStreamPlayer = sfx._amb_players.get(n)
	return "%s=%s" % [n, ("%.1f dB" % p.volume_db) if p and p.playing else "kapalı"]

func _process(delta: float) -> bool:
	t += delta
	var sc = current_scene
	if sc == null or sc.get("player") == null or t < t_next:
		return false
	var pl = sc.player
	if sc.hud.is_ui_open():
		print("  (açık pencere kapatıldı: ", sc.hud._modal_kind, ")")
		sc.hud.close_modal()
	match stage:
		0:
			var fp: Vector2 = sc.forest_pts[sc.forest_pts.size() - 3]
			print("[ludus] ağaç sayısı ", sc.forest_pts.size())
			pl.global_position = Vector3(fp.x + 1.5, 0.2, fp.y + 1.5)
		1:
			print("[koruda] ", _vol("forest"), " ", _vol("wind"), " ", _vol("day"))
			pl.global_position = Vector3(0, 0.2, 0)
		2:
			print("[avluda] ", _vol("forest"), " ", _vol("wind"), " ", _vol("market"))
			change_scene_to_file("res://scenes/town.tscn")
			t_next = t + 4.0
			stage += 1
			return false
		3:
			pl.global_position = Vector3(0, 0.2, -2)
		4:
			print("[agora ortası] ", _vol("market"), " ", _vol("forest"))
			pl.global_position = Vector3(0, 0.2, 60)
		5:
			print("[agora dışı] ", _vol("market"))
			quit()
	stage += 1
	t_next = t + 2.5
	return false
