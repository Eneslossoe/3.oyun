extends SceneTree
## Geliştirme: Ludus'ta oynanış duman testi.
## 1) Bir okul arkadaşıyla idman dövüşü (otomatik saldırı), 2) bir günü hızla ilerlet,
## NPC rutinlerini ve evreleri yazdır. godot --headless --path . --script res://tests/smoke.gd

var t := 0.0
var stage := 0
var t0 := 0.0
var game: Node
var pl: Node3D
var foe: Node3D
var _last_print := 0.0
var _last_phase := ""
var _press := false

func _initialize() -> void:
	game = root.get_node("Game")
	game.p["intro_seen"] = true
	game.time_min = 15.0 * 60.0
	change_scene_to_file("res://scenes/ludus.tscn")

func _process(delta: float) -> bool:
	t += delta
	var sc = current_scene
	if sc and sc.get("hud") and sc.hud.is_ui_open():
		sc.hud.close_modal()
	if t < 2.0:
		return false
	if pl == null:
		for n in get_nodes_in_group("local_player"):
			pl = n
		if pl == null:
			return false
	match stage:
		0:
			var a := OS.get_cmdline_user_args()
			foe = sc.comrades[int(a[0]) if a.size() > 0 else 2]
			pl.global_position = foe.global_position + Vector3(0, 0.2, 2.0)
			sc._start_spar(foe)
			print("[spar] başladı: ", foe.display_name, " hp=", foe.hp, " oyuncu hp=", game.p["hp"])
			stage = 1
			t0 = t
		1:
			var d: Vector3 = foe.global_position - pl.global_position
			d.y = 0
			pl.yaw = atan2(-d.x, -d.z)
			pl.pitch = 0.0
			if d.length() > 1.9:
				pl.global_position += d.normalized() * delta * 3.0
			_press = fmod(t, 0.5) < 0.12
			if _press:
				Input.action_press("attack")
			else:
				Input.action_release("attack")
			if t - _last_print > 2.0:
				_last_print = t
				print("[spar] t=%.1f %s state=%s hp=%.0f | oyuncu hp=%.0f stamina=%.0f" % [t - t0, foe.display_name, foe.state, foe.hp, game.p["hp"], game.p["stamina"]])
			if foe.state in ["yielded", "dead", "idle"] and t - t0 > 3.0 or t - t0 > 40.0:
				Input.action_release("attack")
				print("[spar] bitti: state=", foe.state, " spar_wins=", game.p["spar_wins"], " xp=", game.p["xp"])
				stage = 2
				t0 = t
				if OS.get_cmdline_user_args().size() > 1:
					quit()
					return true
				Engine.time_scale = 3.0
		2:
			game.time_min += delta * 9.0
			if game.time_min >= 1440.0:
				game.time_min -= 1440.0
			var ph: String = game.phase()
			if ph != _last_phase:
				_last_phase = ph
				var rs := []
				for c in sc.comrades:
					rs.append("%s:%s/%s" % [c.display_name, c.routine, c.state])
				print("[gün] %s %s | doktore=%s | %s" % [game.clock_text() if game.has_method("clock_text") else str(game.hour()), ph, sc.doctore._phase, ", ".join(rs)])
			if t - t0 > 150.0:
				var rs2 := []
				for c in sc.comrades:
					rs2.append("%s @ %s" % [c.display_name, str(c.global_position.snapped(Vector3.ONE))])
				print("[son] ", ", ".join(rs2))
				print("[son] gün=", game.p.get("day", "?"), " saat=", game.hour())
				quit()
				return true
	return false
