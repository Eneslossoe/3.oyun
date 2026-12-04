extends SceneTree
## Geliştirme: hedef işaretlerini evrelere göre yazdır.
var t := 0.0
var step := 0
func _initialize() -> void:
	root.get_node("Game").p["intro_seen"] = true
	change_scene_to_file("res://scenes/ludus.tscn")
func _process(delta: float) -> bool:
	t += delta
	var sc = current_scene
	if sc and sc.get("hud") and sc.hud.is_ui_open():
		sc.hud.close_modal()
	if t < 2.0 + step * 0.5:
		return false
	var game = root.get_node("Game")
	var hours := [6.5, 7.2, 10.0, 12.5, 15.0, 19.0, 21.5, 23.0]
	if step >= hours.size():
		quit()
		return true
	game.time_min = hours[step] * 60.0
	sc._refresh_objective()
	var names := []
	for m in sc.hud._wp.marks:
		names.append("%s%s" % ["*" if m["main"] else "", m["text"]])
	print("[wp] %05.2f %s tasks=%d -> %s" % [hours[step], game.phase(), game.p.get("tasks", []).size(), ", ".join(names)])
	step += 1
	return false
