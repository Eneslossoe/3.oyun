extends SceneTree
## Geliştirme: vuruş hissi kareleri (kan, sarsılma, yara, ekran kanı, kalkana darbe).
## xvfb-run godot --path . --script res://tests/hit_shot.gd -- <çıktı_öneki>

var t := 0.0
var game: Node
var pl: Node3D
var foe: Node3D
var out := "/tmp/hs"
var step := 0
var st := 0.0 # adım zamanlayıcısı (gerçek zaman)
var _last := 0
var mode := ""

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else out
	mode = a[1] if a.size() > 1 else ""
	game = root.get_node("Game")
	game.p["intro_seen"] = true
	game.p["weapon"] = "gladius"
	game.p["shield"] = "scutum"
	if not game.p.has("inv"):
		game.p["inv"] = []
	game.settings["touch"] = false
	game.spawn_tag = "exhibition:"
	change_scene_to_file("res://scenes/arena.tscn")
	_last = Time.get_ticks_msec()

func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("%s_%s.png" % [out, name])
	print("[shot] ", name, " t=", snappedf(t, 0.01), " ts=", Engine.time_scale)

func _process(_delta: float) -> bool:
	var now := Time.get_ticks_msec()
	var rd := (now - _last) / 1000.0
	_last = now
	t += rd
	var sc = current_scene
	if t > 120.0 or (sc and sc.name != "Arena" and t > 5.0):
		print("[hit_shot] zaman aşımı / sahne değişti")
		quit()
		return true
	if sc == null:
		return false
	if sc.get("hud") and sc.hud.is_ui_open():
		sc.hud.close_modal()
	if sc.get("hud"):
		sc.hud._sub.visible = false
		if sc.hud.touch:
			sc.hud.touch.visible = false
	if pl == null:
		for n in root.get_tree().get_nodes_in_group("local_player"):
			pl = n
		return false
	if sc.state != "fight":
		return false
	if foe == null:
		for e in sc.enemies:
			if is_instance_valid(e) and e.is_alive():
				foe = e
				break
		if foe == null:
			return false
		foe.block_chance = 0.0
		foe._atk_cd = 999.0
		foe.aggression = 0.01
		game.p["weapon"] = "gladius"
		game.p["shield"] = "scutum"
		pl.refresh_gear()
	# rakibe dön, 1.6 m'de dur
	var d: Vector3 = foe.global_position - pl.global_position
	d.y = 0
	pl.yaw = atan2(-d.x, -d.z)
	if d.length() > 1.7:
		pl.global_position += d.normalized() * rd * 4.0
		return false
	st += rd
	if mode == "fin":
		return _fin_steps()
	if mode == "bash":
		return _bash_steps()
	match step:
		0:
			pl.pitch = -0.08
			if st > 0.6:
				pl.aim_dir = "left"
				pl._look_acc = Vector2(-0.3, 0)
				Input.action_press("attack")
				_next()
		1:
			Input.action_release("attack")
			if pl._atk_hit_done:
				_shot("1_hit_stop")
				_next()
		2:
			if st > 0.18:
				_shot("2_spray")
				_next()
		3:
			if st > 0.9:
				_shot("3_wound")
				_next()
		4:
			# kafaya tepeden ağır vuruş
			pl.pitch = 0.05
			pl._look_acc = Vector2(0, -0.4)
			Input.action_press("attack")
			if st > 0.55:
				Input.action_release("attack")
				_next()
		5:
			if pl._atk_hit_done:
				_shot("4_head_heavy")
				_next()
		6:
			if st > 0.25:
				_shot("5_head_after")
				_next()
		7:
			# rakip saldırsın: oyuncuya isabet
			if st > 1.2:
				foe.aggression = 1.0
				foe._begin_attack()
				_next()
		8:
			if foe.state != "windup":
				_shot("6_got_hit")
				_next()
		9:
			if st > 0.35:
				_shot("7_got_hit_after")
				_next()
		10:
			# kalkanla karşıla
			if st > 1.5:
				Input.action_press("block")
				if st > 2.1:
					foe._begin_attack()
					_next()
		11:
			if foe.state != "windup":
				_shot("8_blocked")
				_next()
		12:
			if st > 0.6:
				Input.action_release("block")
				print("[hit_shot] bitti hp=", game.p["hp"], " foe hp=", foe.hp)
				quit()
				return true
	return false

func _fin_steps() -> bool:
	match step:
		0:
			pl.pitch = -0.08
			if st > 0.5:
				# sersemlemiş, canı az rakip (infaz koşulu)
				foe.hp = foe.max_hp * 0.2
				foe.state = "stagger"
				foe._st = 2.0
				foe.dazed = true
				foe.oneshot("hit_head", "combat_idle", 0.7)
				_next()
		1:
			_next()
		2:
			if foe.dazed:
				print("[fin] sersemledi, hedef=", pl._finisher_target())
				_shot("f0_dazed")
				_next()
			elif st > 3.0:
				print("[fin] sersemlemedi state=", foe.state, " hp=", foe.hp)
				quit()
				return true
		3:
			if st > 0.25:
				pl._finish_target = pl._finisher_target()
				Input.action_press("interact")
				_next()
		4:
			Input.action_release("interact")
			if st > 0.12:
				_shot("f1_lunge")
				_next()
		5:
			if not foe.is_alive():
				_shot("f2_kill")
				_next()
			elif st > 3.0:
				print("[fin] infaz olmadı state=", foe.state, " hp=", foe.hp)
				quit()
				return true
		6:
			if st > 0.5:
				_shot("f3_after")
				print("[fin] bitti state=", foe.state)
				quit()
				return true
	return false

func _bash_steps() -> bool:
	match step:
		0:
			pl.pitch = -0.08
			Input.action_press("block")
			if st > 0.6:
				Input.action_press("attack")
				_next()
		1:
			Input.action_release("attack")
			if st > 0.2:
				_shot("b0_bash")
				print("[bash] foe state=", foe.state, " dazed=", foe.dazed)
				_next()
		2:
			if st > 0.5:
				_shot("b1_after")
				Input.action_release("block")
				print("[bash] bitti foe state=", foe.state)
				quit()
				return true
	return false

func _next() -> void:
	step += 1
	st = 0.0
