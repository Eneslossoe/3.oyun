extends SceneTree
## Geliştirme: silahsız başlangıç, Doktore'nin Sv.2/Sv.3 hediyeleri ve yumruk idmanı.
## godot --headless --path . --script res://tests/gift_test.gd
var t := 0.0
var game: Node
var stage := 0
var t_next := 0.0

func _initialize() -> void:
	game = root.get_node("Game")
	game.new_profile("Test", "trak")
	game.p["intro_seen"] = true
	game.time_min = 9.0 * 60.0
	change_scene_to_file("res://scenes/ludus.tscn")

func _press(sc: Node, label: String) -> bool:
	for b in sc.hud.find_children("*", "Button", true, false):
		if (b as Button).text == label and (b as Button).is_visible_in_tree():
			(b as Button).pressed.emit()
			return true
	return false

func _process(delta: float) -> bool:
	t += delta
	var sc = current_scene
	if sc == null or sc.get("comrades") == null or t < 1.5 or t < t_next:
		return false
	var pl = get_nodes_in_group("local_player")[0]
	match stage:
		0:
			print("[başlangıç] silah=", game.p["weapon"], " kalkan=", game.p["shield"], " vm.unarmed=", pl.vm.unarmed, " vm.shieldless=", pl.vm.shieldless, " hediye=", game.gift_pending())
			var f = sc.comrades[0]
			sc._start_spar(f)
			print("[idman] ", f.display_name, " silah=", f.weapon_id, " kalkan=", f.shield_id, " durum=", f.state)
			f.disengage()
			print("[idman sonrası] ", f.display_name, " silah=", f.weapon_id, " kalkan=", f.shield_id)
			game.p["xp"] = 0
			game.add_xp(int(DB.xp_needed(1)), "test")
			print("[sv] ", game.p["level"], " hediye=", game.gift_pending())
			stage = 1
			t_next = t + 0.5
		1:
			sc._talk_doctore(null)
			print("[doktore] buton bas: ", _press(sc, "Rudisi al."))
			stage = 2
			t_next = t + 0.3
		2:
			print("[rudis] silah=", game.p["weapon"], " sahip=", game.p["owned"], " vm.unarmed=", pl.vm.unarmed, " hediye=", game.gift_pending())
			game.add_xp(int(DB.xp_needed(2)), "test")
			print("[sv] ", game.p["level"], " hediye=", game.gift_pending())
			sc._talk_doctore(null)
			print("[doktore] buton bas: ", _press(sc, "Kalkanı al."))
			stage = 3
			t_next = t + 0.3
		3:
			print("[kalkan] kalkan=", game.p["shield"], " vm.shieldless=", pl.vm.shieldless, " hediye=", game.gift_pending())
			var f = sc.comrades[1]
			sc._start_spar(f)
			print("[idman] ", f.display_name, " silah=", f.weapon_id, " kalkan=", f.shield_id)
			quit()
	return false
