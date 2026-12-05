extends SceneTree
## Geliştirme: ana menünün panellerinin ekran görüntüsünü al.

var t := 0.0
var step := 0
const STEPS := ["_show_main", "_show_new", "_show_help", "_show_coop"]

func _initialize() -> void:
	if OS.get_environment("LUDUS_LANG") != "":
		root.get_node("I18n").set_lang(OS.get_environment("LUDUS_LANG"))
	change_scene_to_file("res://scenes/main_menu.tscn")

func _process(delta: float) -> bool:
	t += delta
	if t < 2.5:
		return false
	var sc = current_scene
	if step > 0:
		root.get_texture().get_image().save_png("/tmp/claude-0/s/503277503505/scratchpad/menu_%d.png" % (step - 1))
	if step >= STEPS.size():
		quit()
		return true
	var m: String = STEPS[step]
	if m == "_show_new":
		sc.call(m, false)
	else:
		sc.call(m)
	step += 1
	t = 1.8
	return false
