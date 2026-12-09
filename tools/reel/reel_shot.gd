extends SceneTree
## Tanıtım videosu (reels) çekimi: oyunun kendi sahnelerinden tek bir çekim kaydeder.
## Godot'nun Movie Maker kipiyle sabit kare hızında görüntü + ses yazar; kurgu tools/reel/make_reel.py.
##
## Sinematik (dikey) çekimler için proje klasörüne geçici override.cfg ile pencere boyu verilir
## (make_reel.py bunu kendisi yapar). Elle:
##   xvfb-run -a godot --path . --rendering-driver opengl3 --write-movie out.avi --fixed-fps 30 \
##       --script res://tools/reel/reel_shot.gd -- <çekim> [preview_klasörü]
## Çekimler: duel, hero, arena_intro, ludus_day, ludus_night, town, aerial, fight, menu
## preview_klasörü verilirse kayıt yerine kamera yolunun başı/ortası/sonundan PNG kaydeder.

const FPS := 30.0

var shot := ""
var preview_dir := ""
var t := 0.0
var game: Node
var cam: Camera3D
var keys: Array = [] # [[konum, bakış], ...] kamera yolu (yumuşak geçişli)
var hour := -1.0
var warm := 2.5
var dur := 6.0
var started := false
var start_t := 0.0
var _frame := 0
var _booted := false
var _foe_spoke_t := -1.0
var _setup_done := false
var _previews := 0
# dövüş çekimi
var pl: Node3D
var _blk := false
var _taunted := false
var _won_t := -1.0
var _heavy_t := 0.0
var _foe_state := ""
var _fin_logged := false
var _foe_hp := -1.0
var _slow := false
# menü çekimi
var _menu_steps: Array = []
var _menu_i := -1
var _menu_t := 0.0

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	shot = a[0] if a.size() > 0 else "duel"
	preview_dir = a[1] if a.size() > 1 else ""
	game = root.get_node("Game")
	game.subtitle.connect(func(sp: String, tx: String, _tt: float) -> void:
		print("[reel] sub frame=%d %s: %s" % [_frame, sp, tx])
		if _foe_spoke_t < 0.0 and not sp.begins_with("Praeco") and sp != "Sen" and sp != "Doktore":
			_foe_spoke_t = t)

## _initialize, autoload'ların _ready'sinden ÖNCE çalışır; Game._ready profili
## sıfırladığı için ayarlar ilk karede yapılır, sahne de ondan sonra yüklenir.
func _boot() -> void:
	root.get_node("I18n").set_lang("tr")
	game.settings["lang"] = "tr"
	game.settings["touch"] = true
	var scene := ""
	match shot:
		"duel", "hero":
			scene = "res://scenes/main_menu.tscn"
		"menu":
			game.new_profile("Losso", "trak")
			game.p["denarii"] = 12450
			game.p["level"] = 7
			game.save_game(true)
			scene = "res://scenes/main_menu.tscn"
		"arena_intro":
			game.spawn_tag = "exhibition:"
			scene = "res://scenes/arena.tscn"
		"fight":
			game.p["class"] = "murmillo"
			game.p["level"] = 7
			game.p["str"] = 14
			for it in ["gladius", "scutum", "murmillo"]:
				(game.p["owned"] as Array).append(it)
			game.p["weapon"] = "gladius"
			game.p["shield"] = "scutum"
			game.p["armor"] = "murmillo"
			game.p["hp"] = game.max_hp()
			game.spawn_tag = "exhibition:"
			scene = "res://scenes/arena.tscn"
		"ludus_day", "ludus_night", "aerial":
			scene = "res://scenes/ludus.tscn"
		"town":
			scene = "res://scenes/town.tscn"
	game.p["intro_seen"] = true
	game.p["hint_combat"] = true
	game.p["hint_combat2"] = true
	change_scene_to_file(scene)

func _smooth(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

## Kamera yolunda k (0..1) noktası: anahtar kareler arasında yumuşak geçiş.
func _cam_at(k: float) -> Array:
	if keys.size() == 1:
		return keys[0]
	var segs := keys.size() - 1
	var u := _smooth(k) * segs
	var i := clampi(int(floor(u)), 0, segs - 1)
	var f := u - float(i)
	var a: Array = keys[i]
	var b: Array = keys[i + 1]
	return [(a[0] as Vector3).lerp(b[0], f), (a[1] as Vector3).lerp(b[1], f)]

func _make_cam(fov: float) -> void:
	cam = Camera3D.new()
	cam.fov = fov
	cam.near = 0.05
	cam.far = 1500.0
	current_scene.add_child(cam)
	cam.current = true

func _place_cam(k: float) -> void:
	var p: Array = _cam_at(k)
	cam.global_position = p[0]
	cam.look_at(p[1], Vector3.UP)

func _hide_ui(sc: Node) -> void:
	if sc.get("hud") != null:
		(sc.get("hud") as CanvasLayer).visible = false
	if sc.get("ui") != null:
		(sc.get("ui") as Control).visible = false
	# baş üstü ad ve konuşma yazıları 20. katmana: sinema kamerası o katmanı görmez
	var npcs: Variant = sc.get("npcs")
	if npcs is Dictionary:
		for a in (npcs as Dictionary).values():
			if not is_instance_valid(a):
				continue
			for k in ["_name_tag", "_bubble"]:
				var l: Variant = (a as Object).get(k)
				if l is Label3D:
					(l as Label3D).layers = 1 << 19
	if cam:
		cam.cull_mask = 0xFFFFF & ~(1 << 19)

## Sahne hazır olunca çekimi kur.
func _setup(sc: Node) -> bool:
	match shot:
		"duel":
			var lb: Array = sc.call("_lobby_basis")
			var out: Vector3 = lb[1]
			var right: Vector3 = lb[2]
			var c: Vector3 = sc.get("duel_c")
			var look := c + Vector3(0, 1.15, 0)
			var a0 := atan2(out.x, out.z) + 0.35
			for i in 3:
				var ang := a0 + float(i) * 0.42
				var r := 4.6 - float(i) * 0.5
				keys.append([c + Vector3(sin(ang) * r, 1.0 + float(i) * 0.2, cos(ang) * r), look + right * (0.1 * float(i))])
			_make_cam(62.0)
			dur = 6.0
		"hero":
			var lb2: Array = sc.call("_lobby_basis")
			var hp: Vector3 = lb2[0]
			var out2: Vector3 = lb2[1]
			var right2: Vector3 = lb2[2]
			var hero_look := hp + Vector3(0, 1.45, 0)
			keys = [
				[hp - out2 * 7.5 + right2 * 2.4 + Vector3(0, -1.2, 0), hero_look + Vector3(0, 0.6, 0)],
				[hp - out2 * 2.7 + right2 * 0.7 + Vector3(0, 1.15, 0), hero_look],
			]
			_make_cam(64.0)
			dur = 5.5
		"arena_intro":
			keys = [
				[Vector3(-5, 1.4, -5), Vector3(-1, 8.5, -25)],
				[Vector3(1, 1.7, -4), Vector3(14, 9.0, -21)],
				[Vector3(6, 2.0, -2), Vector3(27, 9.0, -9)],
			]
			_make_cam(70.0)
			dur = 7.0
			warm = 3.0
		"ludus_day":
			hour = 10.5
			keys = [
				[Vector3(3.0, 1.5, 12.5), Vector3(-3, 1.1, 6.5)],
				[Vector3(0.5, 1.6, 13.5), Vector3(-4.5, 1.1, 5.5)],
			]
			_make_cam(62.0)
			dur = 6.0
			warm = 9.0
		"ludus_night":
			hour = 22.6
			keys = [
				[Vector3(14.6, 1.0, 8.6), Vector3(19, 1.2, 13)],
				[Vector3(14.0, 1.2, 9.2), Vector3(20, 7.5, 16)],
			]
			_make_cam(70.0)
			dur = 6.0
			warm = 4.0
		"aerial":
			hour = 17.4
			keys = [
				[Vector3(78, 44, 92), Vector3(0, 0, 4)],
				[Vector3(44, 26, 58), Vector3(0, 1, 2)],
			]
			_make_cam(58.0)
			dur = 6.0
			warm = 4.0
		"town":
			hour = 10.5
			keys = [
				[Vector3(0.6, 2.0, 27), Vector3(0, 6, -40)],
				[Vector3(-0.6, 2.6, 11), Vector3(0, 7, -40)],
			]
			_make_cam(66.0)
			dur = 6.0
			warm = 5.0
		"fight":
			warm = 0.0
			dur = 999.0
		"menu":
			warm = 3.0
			_menu_steps = [["_show_lobby", 3.0], ["_show_glad", 2.4], ["_show_equip", 2.4], ["_show_shop", 2.4], ["_show_coop", 2.4], ["_show_rewards", 2.4]]
			dur = 0.0
			for s in _menu_steps:
				dur += float(s[1])
	if cam:
		_hide_ui(sc)
		root.get_node("Fx").call("motes", cam, 60)
		_place_cam(0.0)
	return true

func _process(delta: float) -> bool:
	t += delta
	_frame += 1
	if t > 200.0:
		print("[reel] ZAMAN AŞIMI")
		quit(1)
		return true
	if hour >= 0.0:
		game.time_min = hour * 60.0
	if not _booted:
		_booted = true
		_boot()
		return false
	var sc := current_scene
	if sc == null:
		return false
	if sc.get("hud") != null and bool(sc.get("hud").call("is_ui_open")) and shot != "menu":
		sc.get("hud").call("close_modal")
	if not _setup_done:
		if t < 0.5:
			return false
		_setup_done = _setup(sc)
		start_t = t + warm
		return false
	if cam:
		_hide_ui(sc)
		cam.current = true
	if shot == "arena_intro" and not started and t > start_t - 1.0:
		var cr: Node = sc.get("crowd")
		if cr:
			cr.call("do_wave", 6.0)
			cr.call("cheer", 1.0)
	if t >= start_t and not started:
		if shot == "ludus_day":
			_frame_trainees(sc)
		started = true
		print("[reel] start_frame=%d" % _frame)
	match shot:
		"fight":
			return _fight(sc, delta)
		"menu":
			return _menu(sc, delta)
	var k := clampf((t - start_t) / dur, 0.0, 1.0) if started else 0.0
	if cam:
		_place_cam(k)
	if preview_dir != "" and started:
		var marks := [0.0, 0.5, 1.0]
		if _previews < marks.size() and k >= float(marks[_previews]):
			root.get_texture().get_image().save_png("%s/%s_%d.png" % [preview_dir, shot, _previews])
			_previews += 1
			if _previews >= marks.size():
				quit()
				return true
			# önizlemede beklemeden sonraki noktaya atla
			start_t = t - dur * float(marks[_previews]) + 0.05
	if started and t > start_t + dur + 0.4:
		print("[reel] end_frame=%d" % _frame)
		quit()
		return true
	return false

## Ludus: idman yapan gladyatörleri bul, kamerayı en kalabalık idman noktasına çevir.
func _frame_trainees(sc: Node) -> void:
	var pts: Array[Vector3] = []
	var npcs: Variant = sc.get("npcs")
	if npcs is Dictionary:
		for a in (npcs as Dictionary).values():
			if is_instance_valid(a) and (a as Object).has_method("make_arena_fighter"):
				var p := (a as Node3D).global_position
				if absf(p.x) < 20.0 and absf(p.z) < 14.0:
					pts.append(p)
	if pts.is_empty():
		return
	# en çok komşusu olan nokta çevresindeki küme
	var best := pts[0]
	var bn := -1
	for p in pts:
		var n := 0
		for q in pts:
			if p.distance_to(q) < 7.0:
				n += 1
		if n > bn:
			bn = n
			best = p
	var c := Vector3.ZERO
	var m := 0
	for q in pts:
		if best.distance_to(q) < 7.0:
			c += q
			m += 1
	c /= float(m)
	c.y = 0.0
	# avlunun ortasından bak (arkada sütunlar ve dağ görünsün)
	var away := Vector3(-c.x, 0, -c.z).normalized() if Vector2(c.x, c.z).length() > 1.0 else Vector3(0, 0, 1)
	var side := away.cross(Vector3.UP).normalized()
	var look := c + Vector3(0, 1.05, 0)
	keys = [
		[c + away * 7.5 + side * 2.0 + Vector3(0, 1.7, 0), look],
		[c + away * 5.0 - side * 1.2 + Vector3(0, 1.4, 0), look],
	]
	print("[reel] idman kümesi: %s (%d kişi)" % [c, m])

## Menü ekranlarında gezin (arayüz görünür).
func _menu(sc: Node, delta: float) -> bool:
	if not started:
		return false
	_menu_t -= delta
	if _menu_t <= 0.0:
		_menu_i += 1
		if _menu_i >= _menu_steps.size():
			print("[reel] end_frame=%d" % _frame)
			quit()
			return true
		var st: Array = _menu_steps[_menu_i]
		sc.call(String(st[0]))
		_menu_t = float(st[1])
		print("[reel] menu %s frame=%d" % [st[0], _frame])
	return false

## Gerçek dövüş (birinci şahıs, arayüz ve dokunmatik düğmeler açık): bot oyuncu yönlü vurur,
## vuruş gelirken kalkan kaldırır (mükemmel savunma), meydan okur, fırsat olunca infaz eder.
func _fight(sc: Node, delta: float) -> bool:
	if pl == null:
		for n in get_nodes_in_group("local_player"):
			pl = n
		return false
	var st: String = String(sc.get("state"))
	if st == "victory" or st == "round_won":
		if _won_t < 0.0:
			_won_t = t
			print("[reel] won_frame=%d" % _frame)
		Input.action_release("attack")
		Input.action_release("block")
		if t - _won_t > 7.0:
			print("[reel] end_frame=%d" % _frame)
			# infazsız zafer tanıtım için eksik: kayıt betiği yeniden dener
			quit(0 if _fin_logged else 3)
			return true
		return false
	if st == "defeat_wait" or st == "done":
		print("[reel] KAYBETTİ frame=%d" % _frame)
		quit(2)
		return true
	if st != "fight":
		return false
	var enemies: Array = sc.get("enemies")
	var foe: Node3D = null
	for e in enemies:
		if is_instance_valid(e) and e.is_alive():
			foe = e
			break
	if foe == null:
		return false
	var d: Vector3 = foe.global_position - pl.global_position
	d.y = 0.0
	pl.set("yaw", lerp_angle(float(pl.get("yaw")), atan2(-d.x, -d.z), minf(1.0, delta * 8.0)))
	if d.length() > 1.9:
		pl.global_position += d.normalized() * delta * 3.2
	# infaz fırsatı
	var fhp := float(foe.get("hp"))
	if _foe_hp >= 0.0 and fhp < _foe_hp - 0.5:
		print("[reel] hit frame=%d dmg=%.0f" % [_frame, _foe_hp - fhp])
	_foe_hp = fhp
	if Engine.time_scale < 0.8 and not _slow:
		print("[reel] slowmo frame=%d" % _frame)
	_slow = Engine.time_scale < 0.8
	var fs := String(foe.get("state"))
	if fs != _foe_state:
		_foe_state = fs
		if fs in ["stagger", "dead", "yielded"]:
			print("[reel] foe %s frame=%d hp=%.0f" % [fs, _frame, float(foe.get("hp"))])
	if pl.get("_finish_target") != null and is_instance_valid(pl.get("_finish_target")):
		if not _fin_logged:
			_fin_logged = true
			print("[reel] finisher frame=%d" % _frame)
		Input.action_release("attack")
		Input.action_release("block")
		Input.action_press("interact")
		return false
	Input.action_release("interact")
	# sersemleyen rakibi öldürmeden infaz fırsatını bekle
	if bool(foe.get("dazed")):
		Input.action_release("attack")
		Input.action_release("block")
		if d.length() > 1.5:
			pl.global_position += d.normalized() * delta * 2.0
		return false
	# rakip laf atınca hemen cevap verelim (infaz anına denk gelmesin)
	if not _taunted and _foe_spoke_t > 0.0 and t > _foe_spoke_t + 2.8 \
			and float(foe.get("hp")) > float(foe.get("max_hp")) * 0.45 and bool(pl.call("_can_taunt")):
		_taunted = true
		print("[reel] taunt frame=%d" % _frame)
		pl.call("_do_taunt")
	var g: String = String(foe.get("guard_dir"))
	var dirs := {"left": Vector2(-0.5, 0), "right": Vector2(0.5, 0), "top": Vector2(0, -0.5), "thrust": Vector2.ZERO}
	for kk in ["left", "right", "top", "thrust"]:
		if kk != g and (int(t * 1.1) + String(kk).length()) % 2 == 0:
			pl.set("_look_acc", dirs[kk])
			break
	var tts: float = foe.call("time_to_strike")
	var want_blk: bool = String(foe.get("state")) == "windup" and tts >= 0.0 and tts < 0.26
	if want_blk != _blk:
		_blk = want_blk
		if _blk:
			Input.action_release("attack")
			Input.action_press("block")
		else:
			Input.action_release("block")
	if not _blk:
		var stam: float = float(game.p["stamina"])
		var foe_st := String(foe.get("state"))
		_heavy_t -= delta
		# ağır vuruş sendeletir; rakip ölmeden sersemlesin (infaz fırsatı) diye canı
		# bir ağır vuruşu kaldıramayacak kadar azsa yalnız hafif vuruş
		var heavy_ok: bool = fhp > 118.0
		if foe_st == "stagger" and heavy_ok and _heavy_t <= 0.0 and stam > 30.0:
			# sersemleyen rakibe ağır (basılı tutulan) vuruş
			Input.action_press("attack")
			if fmod(t, 1.0) > 0.85:
				Input.action_release("attack")
				_heavy_t = 1.2
		elif stam > 18.0 and foe_st != "windup" and fmod(t, 0.7) < 0.1:
			Input.action_press("attack")
		elif foe_st != "stagger":
			Input.action_release("attack")
	return false
