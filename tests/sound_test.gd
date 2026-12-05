extends SceneTree
## Geliştirme: Ludus'ta ses manzarası denetimi. Farklı saatlerde hangi konumlu hayvan seslerinin
## çaldığını, ortam katmanlarının düzeyini ve bina içinde/dışında yankı ölçümünü yazdırır.
## godot --headless --path . --script res://tests/sound_test.gd

var t := 0.0
var stage := -1
var stage_t := 0.0
var game: Node
var sfx: Node
var heard := {}
const STAGES := [
	# saat, oyuncu konumu, süre
	[6.0, Vector3(0, 0.2, 40), 40.0],
	[13.0, Vector3(60, 0.2, 10), 70.0],
	[13.0, Vector3(31, 0.2, -8), 4.0],
	[13.0, Vector3(-20.1, 0.2, -26), 4.0],
	[13.0, Vector3(0, 0.2, -17), 4.0],
	[22.5, Vector3(-52, 0.2, 18), 60.0],
]

func _initialize() -> void:
	game = root.get_node("Game")
	sfx = root.get_node("Sfx")
	game.p["intro_seen"] = true
	change_scene_to_file("res://scenes/ludus.tscn")

func _process(delta: float) -> bool:
	t += delta
	if t < 3.0:
		return false
	var sc = current_scene
	if sc == null or sc.get("player") == null:
		return false
	if sc.get("hud") and sc.hud.is_ui_open():
		sc.hud.close_modal()
	if stage < 0 or stage_t <= 0.0:
		if stage >= 0:
			_report()
		stage += 1
		if stage >= STAGES.size():
			quit()
			return true
		var s: Array = STAGES[stage]
		game.time_min = float(s[0]) * 60.0
		sc.player.global_position = s[1]
		stage_t = s[2]
		heard.clear()
	stage_t -= delta
	# konumlu sesleri topla
	for p in sfx._pool3d:
		if p.playing and p.stream:
			var n: String = p.stream.resource_path.get_file().get_basename()
			if not n.begins_with("step"):
				heard[n] = heard.get(n, 0) + 1
	return false

func _report() -> void:
	var sc = current_scene
	var s: Array = STAGES[stage]
	var amb := []
	for k in sfx._amb_players:
		var pl: AudioStreamPlayer = sfx._amb_players[k]
		if pl.playing and pl.volume_db > -50.0:
			amb.append("%s %.0f" % [k, pl.volume_db])
	var loops := []
	for e in sc.soundscape._loops:
		loops.append("%s %.0f" % [e[1], e[0].volume_db])
	print("[ses] saat=%.1f konum=%s içeride=%.2f yankı=%s | ortam: %s | döngü: %s | duyulan: %s | adım: %s" % [
		float(s[0]), str(s[1]), sc.soundscape.indoor, str(sfx._space), ", ".join(amb), ", ".join(loops), str(heard.keys()), sc.step_sound(s[1])])
