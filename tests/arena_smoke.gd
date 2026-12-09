extends SceneTree
## Geliştirme: arena akışı duman testi. Argüman: win | lose | tour
## godot --headless --path . --script res://tests/arena_smoke.gd -- win
## İkinci argüman bir .wav yolu ise ana çıkış kaydedilir (kalabalık sesi denetimi).

var t := 0.0
var game: Node
var pl: Node3D
var mode := "win"
var _last_state := ""
var _last_print := 0.0
var _left := false
var _rec: AudioEffectRecord
var _recs := {}
var _rec_path := ""
var _speak_log: Array = []

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	mode = a[0] if a.size() > 0 else "win"
	game = root.get_node("Game")
	game.p["intro_seen"] = true
	if mode == "win" or mode == "tour":
		game.p["str"] = 40
	game.spawn_tag = "exhibition:"
	if a.size() > 1 and a[1].ends_with(".wav"):
		_rec_path = a[1]
		for b in AudioServer.bus_count:
			var r := AudioEffectRecord.new()
			AudioServer.add_bus_effect(b, r)
			r.set_recording_active(true)
			_recs[AudioServer.get_bus_name(b)] = r
		_rec = _recs["Master"]
	change_scene_to_file("res://scenes/arena.tscn")

func _save_rec() -> void:
	if _rec and _rec.is_recording_active():
		for bn in _recs:
			var r: AudioEffectRecord = _recs[bn]
			r.set_recording_active(false)
			var w := r.get_recording()
			if w:
				w.save_to_wav(_rec_path.replace(".wav", "_%s.wav" % bn))
		print("[arena] kayıt: ", _rec_path, " konuşma aralıkları: ", _speak_log)

func _process(delta: float) -> bool:
	t += delta
	var sc = current_scene
	if t > 150.0:
		print("[arena] ZAMAN AŞIMI state=", sc.get("state") if sc else "?")
		quit(1)
		return true
	if sc == null:
		return false
	if sc.get("hud") and sc.hud.is_ui_open():
		sc.hud.close_modal()
	if _rec:
		var sp: bool = root.get_node("Voice").is_speaking()
		if _speak_log.is_empty() or bool(_speak_log[-1][1]) != sp:
			_speak_log.append([snappedf(t, 0.1), sp])
	if sc.name != "Arena":
		_save_rec()
		print("[arena] sahne değişti -> ", sc.name, " spawn_tag=", game.spawn_tag, " hp=", game.p["hp"], " wins=", game.p["wins"], " losses=", game.p["losses"], " money=", game.p["denarii"])
		if t > 3.0 + _last_print:
			quit()
			return true
		return false
	var st: String = sc.state
	if st != _last_state:
		_last_state = st
		print("[arena] t=%.1f durum=%s tur=%d" % [t, st, sc.round_i])
	if pl == null:
		for n in root.get_tree().get_nodes_in_group("local_player"):
			pl = n
		return false
	if st == "fight" and mode != "lose":
		var foe: Node3D = null
		for e in sc.enemies:
			if is_instance_valid(e) and e.is_alive():
				foe = e
				break
		if foe:
			var d: Vector3 = foe.global_position - pl.global_position
			d.y = 0
			pl.yaw = atan2(-d.x, -d.z)
			if d.length() > 1.9:
				pl.global_position += d.normalized() * delta * 4.0
			# gerçek oyuncu gibi rakibin açık yanına vur (yön yıldızı)
			var g: String = foe.guard_dir
			var dirs := {"left": Vector2(-0.5, 0), "right": Vector2(0.5, 0), "top": Vector2(0, -0.5), "thrust": Vector2.ZERO}
			for k in ["left", "right", "top", "thrust"]:
				if k != g and (int(t * 1.3) + k.length()) % 2 == 0:
					pl._look_acc = dirs[k]
					break
			# arena rakibi artık güçlü: vuruş gelirken kalkan kaldır (mükemmel savunma), sonra vur
			var tts: float = foe.time_to_strike()
			if foe.state == "windup" and tts >= 0.0 and tts < 0.28:
				Input.action_release("attack")
				Input.action_press("block")
			else:
				Input.action_release("block")
				if fmod(t, 0.5) < 0.12:
					Input.action_press("attack")
				else:
					Input.action_release("attack")
			if t - _last_print > 3.0:
				_last_print = t
				print("[arena]   %s lv%d hp=%.0f state=%s | oyuncu hp=%.0f" % [foe.display_name, foe.level, foe.hp, foe.state, game.p["hp"]])
	if st == "victory" and not _left:
		_left = true
		Input.action_release("attack")
		print("[arena] zafer: money=", game.p["denarii"], " fame=", game.p.get("fame"), " xp=", game.p["xp"], " level=", game.p["level"], " exit_enabled=", sc._exit_gate.enabled)
		_last_print = t
		sc._leave(null)
	return false
