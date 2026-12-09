extends SceneTree
## Geliştirme: ana menünün ekranlarının görüntüsünü al.
## LUDUS_SHOT_DIR: çıktı klasörü, LUDUS_NEWPROFILE=1: önce yeni kariyer oluştur.

var t := 0.0
var step := 0
const STEPS := ["_show_lobby", "_show_quick", "_show_glad", "_glad_next", "_show_equip", "_show_shop", "_shop_vip", "_show_rewards", "_show_coop"]

func _initialize() -> void:
	if OS.get_environment("LUDUS_LANG") != "":
		root.get_node("I18n").set_lang(OS.get_environment("LUDUS_LANG"))
	if OS.get_environment("LUDUS_NEWPROFILE") == "1":
		var g = root.get_node("Game")
		g.new_profile("Tester", "trak")
		g.p["denarii"] = 12450
		g.p["level"] = 7
		g.save_game(true)
	change_scene_to_file("res://scenes/main_menu.tscn")

func _process(delta: float) -> bool:
	t += delta
	if step == 0 and t < 0.1 and OS.get_environment("LUDUS_LANG") != "":
		root.get_node("I18n").set_lang(OS.get_environment("LUDUS_LANG"))
	if t < 3.0:
		return false
	var sc = current_scene
	var dir := OS.get_environment("LUDUS_SHOT_DIR")
	if dir == "":
		dir = "/tmp"
	if step > 0:
		root.get_texture().get_image().save_png("%s/menu_%d.png" % [dir, step - 1])
	if step >= STEPS.size():
		quit()
		return true
	var m: String = STEPS[step]
	match m:
		"_glad_next":
			sc.call("_cycle_class", 1)
		"_shop_vip":
			sc.set("_shop_tab", "vip")
			sc.call("_show_shop")
		_:
			sc.call(m)
	step += 1
	t = 1.6
	return false
