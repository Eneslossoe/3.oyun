class_name Player
extends CharacterBody3D
## Birinci şahıs gladyatör: hareket, stamina, hafif/ağır saldırı, kalkan + savuşturma, kaçınma,
## etkileşim, iş/idman eylemleri ve co-op durum gönderimi.

const WALK := 3.4
const RUN := 6.0
const ACCEL := 11.0
const JUMP_V := 4.8
const GRAVITY := 13.0
const EYE := 1.62

var world: Node
var hud: Hud
var head: Node3D
var cam: Camera3D
var vm: Viewmodel

var yaw := 0.0
var pitch := 0.0
var team := "player"
var hit_radius := 0.4
var display_name := ""
var peer_id := 1

var downed := false
var nonlethal := true # ludus'ta idman: ölüm yok
var blocking := false
var _block_start := 0.0
var _atk := "" # "", "charge", "light", "heavy"
var _atk_t := 0.0
var _atk_dur := 0.0
var _atk_hit_at := 0.0
var _atk_hit_done := false
var _atk_variant := 0
var _queued := false
var _charge_t := 0.0
var _stam_delay := 0.0
var _dodge_t := 0.0
var _iframes := 0.0
var _dodge_vel := Vector3.ZERO
var _stagger := 0.0
var _shake := 0.0
var _step_t := 0.0
var _net_t := 0.0
var _interact_t := 0.0
var _interact_target: Interactable
var _was_on_floor := true
var _anim_state := "idle"
var _activity := {}
var chore_kind := "" # süren günlük işin görüntüsü (bkz. start_activity)
var _move_locked := false
var _last_hit_by := ""
var activity_level := 0.0 # Doktore tembellik kontrolü için
var _train_t := 0.0
## Yönlü dövüş (KCD tarzı): son saldırının yönü (rakip bunu kendi gardıyla karşılaştırır),
## bakış/kaydırma hareketinden seçilen hedef yön, kombo geçmişi ve ustaca vuruş.
var last_attack_dir := ""
var aim_dir := "thrust"
var _look_acc := Vector2.ZERO
var _combo: Array = [] # [yön, zaman]
var _master_target: Node3D
var _master_t := -1.0
const PERFECT_WIN := 0.25

func _ready() -> void:
	add_to_group("combatant")
	add_to_group("damageable")
	add_to_group("local_player")
	collision_layer = 2
	collision_mask = 1 | 2
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.78
	cs.shape = cap
	cs.position.y = 0.89
	add_child(cs)
	head = Node3D.new()
	head.name = "Head"
	head.position.y = EYE
	add_child(head)
	cam = Camera3D.new()
	cam.name = "Camera"
	cam.near = 0.03
	cam.far = 600.0
	cam.fov = 75.0
	cam.current = true
	head.add_child(cam)
	vm = Viewmodel.new()
	cam.add_child(vm)
	display_name = str(Game.p.get("name", "Gladyatör"))
	peer_id = Net.my_id()
	yaw = rotation.y
	rotation.y = 0.0
	floor_snap_length = 0.3
	recapture_mouse()

func recapture_mouse() -> void:
	if not Game.is_mobile() and not (hud and hud.is_ui_open()):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func refresh_gear() -> void:
	vm.refresh_gear()

func current_weapon_id() -> String:
	return Game.eq_weapon()

func current_shield_id() -> String:
	return Game.eq_shield()

func is_alive() -> bool:
	return not downed

func aim_pos() -> Vector3:
	return global_position + Vector3(0, 1.1, 0)

# ------------------------------------------------------------------ girdi
func _unhandled_input(event: InputEvent) -> void:
	if hud and hud.is_ui_open():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look((event as InputEventMouseMotion).relative * 0.0022)
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not Game.is_mobile():
		recapture_mouse()

func _look(rel: Vector2) -> void:
	_look_acc += rel
	var s: float = float(Game.settings.get("sens", 1.0))
	var inv := -1.0 if bool(Game.settings.get("invert_y", false)) else 1.0
	yaw -= rel.x * s
	pitch = clampf(pitch - rel.y * s * inv, deg_to_rad(-80), deg_to_rad(80))
	vm.add_sway(rel * 400.0)

func _ui_blocked() -> bool:
	return hud != null and hud.is_ui_open()

# ------------------------------------------------------------------ döngü
func _physics_process(delta: float) -> void:
	var p: Dictionary = Game.p
	var ui := _ui_blocked()
	if hud and hud.touch and hud.touch.visible and not ui:
		_look(hud.touch.consume_look() * 0.0045)
	head.rotation.x = pitch
	rotation.y = yaw
	# --- zamanlayıcılar
	_stagger = maxf(0.0, _stagger - delta)
	_iframes = maxf(0.0, _iframes - delta)
	_look_acc *= exp(-delta * 7.0)
	aim_dir = _pick_dir()
	_stam_delay = maxf(0.0, _stam_delay - delta)
	activity_level = maxf(0.0, activity_level - delta * 0.02)

	# --- hareket girdisi
	var in2 := Vector2.ZERO
	if not ui and not downed:
		in2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if hud and hud.touch and hud.touch.visible and hud.touch.move.length() > 0.1:
			in2 = hud.touch.move
	if not _activity.is_empty():
		if in2.length() > 0.5:
			cancel_activity()
		in2 = Vector2.ZERO
	var dir := (transform.basis * Vector3(in2.x, 0, in2.y))
	dir.y = 0
	var moving := dir.length() > 0.05
	var sprint := not ui and moving and in2.y < -0.3 and (Input.is_action_pressed("sprint") or (hud and hud.touch.sprint_on)) and not blocking and _atk == "" and float(p["stamina"]) > 4.0
	var speed := RUN if sprint else WALK
	if blocking:
		speed *= 0.5
	if _atk in ["charge", "heavy"]:
		speed *= 0.55
	if _stagger > 0.0:
		speed *= 0.25
	if float(p["energy"]) < 15.0:
		speed *= 0.8
	var target_v := dir.limit_length(1.0) * speed

	# --- kaçınma
	if _dodge_t > 0.0:
		_dodge_t -= delta
		velocity.x = _dodge_vel.x
		velocity.z = _dodge_vel.z
	else:
		velocity.x = move_toward(velocity.x, target_v.x, ACCEL * delta * speed)
		velocity.z = move_toward(velocity.z, target_v.z, ACCEL * delta * speed)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif not ui and not downed and _activity.is_empty() and Input.is_action_just_pressed("jump") and _stagger <= 0.0:
		if _use_stamina(10.0):
			velocity.y = JUMP_V
			Sfx.play("jump", -6.0)
			Game.train_stat("agi", 0.3)
	if not ui and not downed and _activity.is_empty() and Input.is_action_just_pressed("dodge"):
		_try_dodge(dir if moving else -transform.basis.z * -1.0)
	move_and_slide()

	# --- iniş ve adım sesi
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor:
		Sfx.play("land", -8.0)
	_was_on_floor = on_floor
	var hspeed := Vector2(velocity.x, velocity.z).length()
	if on_floor and hspeed > 0.5:
		_step_t -= delta * hspeed
		if _step_t <= 0.0:
			_step_t = 1.9
			Sfx.play("step", -14.0 if not sprint else -9.0, 0.15)
	vm.bob(hspeed, delta, on_floor)

	# --- stamina
	if sprint and hspeed > 1.0:
		Game.change_need("stamina", -14.0 * delta)
		_stam_delay = 0.5
		_train_t += delta
		if _train_t > 3.0:
			_train_t = 0.0
			Game.train_stat("end", 0.4)
	elif _stam_delay <= 0.0 and _activity.is_empty():
		var regen := 20.0 if not blocking else 7.0
		if Game.has_perk("nefes"):
			regen *= 1.25
		if float(p["hunger"]) < 15.0:
			regen *= 0.6
		Game.change_need("stamina", regen * delta)

	# --- savaş
	if not ui and not downed:
		_combat(delta)
	else:
		if blocking:
			blocking = false
			vm.set_block(false)

	# --- etkileşim
	_interact_t -= delta
	if _interact_t <= 0.0:
		_interact_t = 0.12
		_find_interactable()
	if not ui and not downed and Input.is_action_just_pressed("interact"):
		if not _activity.is_empty():
			_activity["prog"] = float(_activity["prog"]) + float(_activity["mash"])
			Sfx.play("effort", -10.0, 0.2)
		elif _interact_target:
			_interact_target.use(self)

	_process_activity(delta)

	# --- kamera sarsıntısı
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 3.0)
		cam.h_offset = randf_range(-1, 1) * _shake * 0.05
		cam.v_offset = randf_range(-1, 1) * _shake * 0.05
	else:
		cam.h_offset = 0.0
		cam.v_offset = 0.0
	var target_tilt := 0.0
	if downed:
		target_tilt = deg_to_rad(70)
	cam.rotation.z = lerpf(cam.rotation.z, target_tilt, delta * 3.0)
	var eye := EYE
	if downed:
		eye = 0.35
	elif chore_kind == "toilet":
		eye = EYE - 0.38 # forica'da oturuyor (oturak ~0.58 m)
	elif blocking and _atk == "":
		eye = EYE - 0.25
	head.position.y = lerpf(head.position.y, eye, delta * (3.0 if chore_kind == "toilet" else 6.0))

	# --- ağ durumu
	_anim_state = _compute_anim(hspeed, sprint, on_floor)
	if Net.online and world:
		_net_t -= delta
		if _net_t <= 0.0:
			_net_t = 1.0 / 15.0
			world.send_player_state(global_position, yaw, pitch, _anim_state, blocking, float(p["hp"]) / Game.max_hp())

	if global_position.y < -30.0:
		global_position = world.spawn_point() if world and world.has_method("spawn_point") else Vector3(0, 2, 0)
		velocity = Vector3.ZERO

func _compute_anim(hspeed: float, sprint: bool, on_floor: bool) -> String:
	if downed:
		return "dead"
	if _atk == "light":
		return "attack%d" % (_atk_variant % 2)
	if _atk == "heavy":
		return "heavy"
	if _stagger > 0.0:
		return "hit"
	if _dodge_t > 0.0:
		return "dodge"
	if blocking:
		return "block"
	if chore_kind != "":
		return chore_kind
	if not on_floor:
		return "jump"
	if hspeed > 4.0:
		return "run"
	if hspeed > 0.4:
		return "walk"
	return "idle"

func _use_stamina(n: float) -> bool:
	if float(Game.p["stamina"]) < n * 0.5:
		Sfx.play("exhausted", -6.0)
		return false
	Game.change_need("stamina", -n)
	_stam_delay = 0.7
	return true

func _try_dodge(dir: Vector3) -> void:
	if _dodge_t > 0.0 or _stagger > 0.0 or _atk == "heavy" or not is_on_floor():
		return
	if dir.length() < 0.1:
		dir = transform.basis.z # geri
	var cevik := Game.has_perk("cevik")
	if not _use_stamina(11.7 if cevik else 18.0):
		return
	_dodge_vel = dir.normalized() * 8.5
	_dodge_t = 0.22
	_iframes = 0.38 if cevik else 0.3
	_atk = ""
	var side := (transform.basis.x).dot(dir.normalized())
	vm.dodge_tilt(signf(side) if absf(side) > 0.3 else 0.0)
	Sfx.play("dodge", -6.0)
	Game.train_stat("agi", 0.5)
	activity_level += 0.2

# ------------------------------------------------------------------ savaş
## Saldırı yönü: dokunmatikte saldırı düğmesinde kaydırma, yoksa son bakış hareketi
## (KCD'deki gibi fareyi o yöne oynatmak). Hareket yoksa saplama (gladius'un asıl vuruşu).
func _pick_dir() -> String:
	var v := Vector2.ZERO
	if hud and hud.touch and hud.touch.visible:
		v = hud.touch.attack_swipe * 0.004
	if v.length() < 0.06:
		v = _look_acc
	if v.length() < 0.06:
		return "thrust"
	if v.y < -absf(v.x) * 0.8:
		return "top"
	if v.y > absf(v.x) * 1.3:
		return "thrust"
	return "left" if v.x < 0.0 else "right"

## Odaktaki rakip: bana saldıran ya da önümdeki en yakın dövüşçü (üst çubuk ve yön yıldızı için).
func focus_enemy() -> Node3D:
	var best: Node3D = null
	var bs := 1e9
	var fwd := -global_basis.z
	for n in get_tree().get_nodes_in_group("combatant"):
		if not (n is Node3D) or n == self or not is_instance_valid(n):
			continue
		if n.has_method("is_alive") and not n.is_alive():
			continue
		var to: Vector3 = (n as Node3D).global_position - global_position
		to.y = 0.0
		var d := to.length()
		if d > 9.0:
			continue
		var engaged: bool = n.get("opponent") == self
		var ang := fwd.dot(to.normalized()) if d > 0.01 else 1.0
		if not engaged and (ang < 0.75 or d > 6.0):
			continue
		var score := d - (6.0 if engaged else 0.0) - ang * 2.0
		if score < bs:
			bs = score
			best = n
	return best

func _combat(delta: float) -> void:
	var p: Dictionary = Game.p
	if _master_t >= 0.0:
		_master_t -= delta
		if _master_t < 0.0:
			_do_master_strike()
	# kalkan
	var want_block := Input.is_action_pressed("block") and _atk in ["", "charge"] and _stagger <= 0.0 and _activity.is_empty()
	if want_block and not blocking:
		blocking = true
		_block_start = Time.get_ticks_msec() / 1000.0
		if _atk == "charge":
			_atk = ""
			vm.charge(0.0)
		Sfx.play("shield_up", -10.0)
	elif not want_block and blocking:
		blocking = false
	vm.set_block(blocking)

	# saldırı
	var spd := Game.attack_speed()
	match _atk:
		"":
			if Input.is_action_just_pressed("attack") and not blocking and _stagger <= 0.0 and _activity.is_empty():
				_atk = "charge"
				_charge_t = 0.0
		"charge":
			_charge_t += delta
			if _charge_t > 0.2:
				vm.charge(clampf((_charge_t - 0.2) / 0.35, 0.0, 1.0))
			if not Input.is_action_pressed("attack") or _charge_t > 1.4:
				if _charge_t >= 0.3:
					_start_attack(true, spd)
				else:
					_start_attack(false, spd)
		"light", "heavy":
			_atk_t += delta
			if Input.is_action_just_pressed("attack") and _atk == "light" and _atk_t > _atk_dur * 0.45:
				_queued = true
			if not _atk_hit_done and _atk_t >= _atk_hit_at:
				_atk_hit_done = true
				_do_hit(_atk == "heavy")
			if _atk_t >= _atk_dur:
				_atk = ""
				if _queued:
					_queued = false
					_start_attack(false, spd)

func _start_attack(heavy: bool, spd: float) -> void:
	var cost := 24.0 if heavy else 11.0
	if not _use_stamina(cost):
		_atk = ""
		vm.charge(0.0)
		return
	_atk = "heavy" if heavy else "light"
	_atk_t = 0.0
	_atk_hit_done = false
	_atk_variant += 1
	last_attack_dir = aim_dir
	if heavy:
		_atk_dur = 0.85 / spd
		_atk_hit_at = _atk_dur * 0.4
		vm.swing_dir(last_attack_dir, _atk_dur, true)
		Sfx.play("swing_fist" if vm.unarmed else "swing_heavy", -3.0)
	else:
		_atk_dur = 0.5 / spd
		_atk_hit_at = _atk_dur * 0.42
		vm.swing_dir(last_attack_dir, _atk_dur, false)
		Sfx.play("swing_fist" if vm.unarmed else "swing", -4.0)
	activity_level += 0.1

func _do_hit(heavy: bool) -> void:
	var w := Game.weapon()
	var reach: float = float(w.get("reach", 2.1))
	var fwd := -cam.global_basis.z
	var fwd_flat := Vector3(fwd.x, 0, fwd.z).normalized()
	var origin := global_position + Vector3(0, 1.2, 0)
	var targets: Array = []
	for n in get_tree().get_nodes_in_group("damageable"):
		if n == self or not is_instance_valid(n):
			continue
		if n.has_method("is_alive") and not n.is_alive():
			continue
		var tp: Vector3 = (n as Node3D).global_position + Vector3(0, 1.0, 0)
		var to := tp - origin
		var flat := Vector3(to.x, 0, to.z)
		var r: float = float(n.get("hit_radius")) if n.get("hit_radius") != null else 0.4
		var dist := flat.length() - r
		if dist > reach or absf(to.y) > 1.7:
			continue
		var ang := fwd_flat.dot(flat.normalized()) if flat.length() > 0.01 else 1.0
		if ang < 0.55 and flat.length() > 0.9:
			continue
		targets.append([dist - ang, n])
	if targets.is_empty():
		return
	targets.sort_custom(func(a, b): return a[0] < b[0])
	var count := 2 if heavy else 1
	var dmg := Game.attack_damage(heavy)
	if heavy and Game.has_perk("kemik"):
		dmg *= 1.15
	var now := Time.get_ticks_msec() / 1000.0
	_combo = _combo.filter(func(c): return now - float(c[1]) < 2.6)
	for i in range(min(count, targets.size())):
		var t: Node = targets[i][1]
		var gd = t.get("guard_dir")
		var open_side: bool = gd != null and last_attack_dir != "" and String(gd) != last_attack_dir
		var mult := 1.0 if i == 0 else 0.6
		if open_side:
			mult *= 1.25 if Game.has_perk("okuyucu") else 1.12
		# kombo: farklı yönlerden art arda üç isabet
		var combo := false
		if i == 0 and _combo.size() >= 2:
			var dirs := {last_attack_dir: true}
			for c in _combo.slice(-2):
				dirs[c[0]] = true
			combo = dirs.size() >= 2
			if combo:
				mult *= 1.7 if Game.has_perk("kombo") else 1.4
		var res: String = world.apply_hit(t, dmg * mult, heavy, self) if world else ""
		hud.hit_marker()
		if i == 0 and res in ["hit", "dead"]:
			if combo:
				_combo.clear()
				hud.combat_text("KOMBO!", Color(1, 0.75, 0.25))
				Game.train_stat("agi", 1.0)
				if world and world.has_method("on_player_combo"):
					world.on_player_combo(self)
			else:
				_combo.append([last_attack_dir, now])
				if open_side:
					hud.combat_text("Açık bölge!", Color(1, 0.9, 0.6), 0.7)
					Game.train_stat("tec", 0.25)
		elif i == 0 and res == "blocked":
			_combo.clear()
		if res == "parried":
			_stagger = 0.9
			vm.recoil()
			_shake = 0.6
			hud.toast("Savuşturuldun!", Color(1, 0.6, 0.3))
		elif res == "blocked":
			vm.recoil()
			_shake = 0.2
			Game.change_need("stamina", -5.0)
		else:
			_shake = maxf(_shake, 0.25 if heavy else 0.12)
		if t.has_method("training_target") or t.is_in_group("combatant"):
			Game.train_stat("str", 0.6 if heavy else 0.35)
	activity_level += 0.3

## Bir saldırı bu oyuncuya isabet etti (yerel olarak uygulanır). Sonuç: hit/blocked/parried/dodged
func take_hit(dmg: float, from_pos: Vector3, heavy: bool, attacker_name: String = "", lethal: bool = false) -> String:
	if downed:
		return "dodged"
	if _iframes > 0.0:
		Sfx.play("whoosh", -6.0)
		Game.train_stat("agi", 0.8)
		return "dodged"
	var to := from_pos - global_position
	to.y = 0
	var facing := (-transform.basis.z).dot(to.normalized()) > 0.25
	_last_hit_by = attacker_name
	var p: Dictionary = Game.p
	if blocking and facing:
		var now := Time.get_ticks_msec() / 1000.0
		var win := PERFECT_WIN * (1.5 if Game.has_perk("genis") else 1.0)
		if now - _block_start < win:
			# mükemmel savunma (KCD'deki "master block"): saldıran sendeler
			Sfx.play("parry", 0.0)
			Game.change_need("stamina", 10.0 if not heavy else -6.0)
			Game.train_stat("tec", 1.2)
			vm.block_impact(heavy)
			_shake = 0.15
			if Game.has_perk("ustaca") and _atk in ["", "charge"]:
				_master_target = _attacker_at(from_pos)
				if _master_target:
					_master_t = 0.08
					_atk = "master"
					vm.master_strike(0.42)
					Sfx.play("swing_fist" if vm.unarmed else "swing", -2.0)
			if _master_t < 0.0:
				hud.combat_text("MÜKEMMEL SAVUNMA!", Color(1, 0.95, 0.5))
			_hit_event("parried", heavy)
			return "parried"
		var through := dmg * (1.0 - Game.block_factor()) * (1.6 if heavy else 1.0)
		var cost := dmg * (1.4 if heavy else 0.9)
		Game.change_need("stamina", -cost)
		_stam_delay = 0.6
		vm.block_impact(heavy)
		Sfx.play("punch" if current_shield_id() == "none" else "block", -2.0)
		Game.train_stat("tec", 0.5)
		_shake = 0.3 if heavy else 0.15
		if float(p["stamina"]) <= 0.5:
			# gardı kırıldı
			blocking = false
			vm.set_block(false)
			_stagger = 0.9
			through += dmg * 0.35
			Sfx.play("guard_break", 0.0)
			hud.toast("Gardın kırıldı!", Color(1, 0.5, 0.3))
		_apply_damage(through * (1.0 - Game.damage_reduction()) * (0.9 if Game.has_perk("tas") else 1.0), lethal)
		_hit_event("blocked", heavy)
		return "blocked"
	var real := dmg * (1.0 - Game.damage_reduction()) * (0.9 if Game.has_perk("tas") else 1.0)
	_apply_damage(real, lethal)
	_stagger = 0.45 if heavy else 0.22
	if _atk == "charge" or (_atk == "light" and not heavy):
		_atk = ""
		vm.charge(0.0)
	_shake = 0.6 if heavy else 0.35
	velocity += -to.normalized() * (4.0 if heavy else 2.0)
	Sfx.play("hurt", -2.0)
	Sfx.play("flesh_hit", -2.0)
	hud.damage_flash(0.45 if heavy else 0.3)
	_hit_event("hit", heavy)
	return "hit"

## Dünyaya (arena: kalabalık tepkisi) oyuncunun aldığı darbeyi bildir.
func _hit_event(res: String, heavy: bool) -> void:
	if world and world.has_method("on_player_hit"):
		world.on_player_hit(self, res, heavy)

## Darbenin geldiği yerdeki saldırgan (ustaca vuruşun hedefi).
func _attacker_at(pos: Vector3) -> Node3D:
	for n in get_tree().get_nodes_in_group("combatant"):
		if n is Node3D and (n as Node3D).global_position.distance_to(pos) < 0.6:
			return n
	return null

## Ustaca vuruş: savuşturmanın hemen ardından bloklanamaz, sert bir saplama.
func _do_master_strike() -> void:
	var t := _master_target
	_master_target = null
	# vuruş animasyonu bitene dek saldırı durumunda kal (hafif saldırı yolu bitişi ve sırayı yönetir)
	_atk = "light"
	_atk_t = 0.08
	_atk_dur = 0.42
	_atk_hit_done = true
	_queued = false
	if t == null or not is_instance_valid(t) or (t.has_method("is_alive") and not t.is_alive()):
		return
	if t.global_position.distance_to(global_position) > float(Game.weapon().get("reach", 2.1)) + 1.2:
		return
	var prev := last_attack_dir
	last_attack_dir = "master"
	var res: String = world.apply_hit(t, Game.attack_damage(true) * 1.15, true, self) if world else ""
	last_attack_dir = prev
	hud.hit_marker()
	hud.combat_text("USTACA VURUŞ!", Color(1, 0.6, 0.2), 1.4)
	_shake = maxf(_shake, 0.35)
	Game.train_stat("tec", 2.0)
	Game.train_stat("str", 0.4)
	if world and world.has_method("on_player_master_strike"):
		world.on_player_master_strike(self, res)

func _apply_damage(n: float, lethal: bool) -> void:
	if n <= 0.0:
		return
	var p: Dictionary = Game.p
	p["hp"] = float(p["hp"]) - n
	if float(p["hp"]) <= 0.0:
		if not lethal:
			p["hp"] = 1.0
			Game.stats_changed.emit()
			if world and world.has_method("on_player_yield"):
				world.on_player_yield(self, _last_hit_by)
			return
		p["hp"] = 0.0
		set_downed(true)
	Game.stats_changed.emit()

func set_downed(v: bool) -> void:
	if downed == v:
		return
	downed = v
	_atk = ""
	blocking = false
	cancel_activity()
	vm.set_hidden(v)
	if v:
		Sfx.play("fall", 0.0)
		if world and world.has_method("on_player_down"):
			world.on_player_down(self)
	else:
		Game.p["hp"] = maxf(float(Game.p["hp"]), Game.max_hp() * 0.3)
		Game.stats_changed.emit()

func knockback(dir: Vector3, force: float, stagger: float = 0.5) -> void:
	velocity += dir.normalized() * force + Vector3.UP * force * 0.3
	_stagger = maxf(_stagger, stagger)
	_shake = 0.5

func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)

# ------------------------------------------------------------------ etkileşim
func _find_interactable() -> void:
	var best: Interactable = null
	var best_d := 999.0
	var fwd := -global_basis.z
	for n in get_tree().get_nodes_in_group("interactable"):
		var it: Interactable = n
		if not it.enabled or not it.is_visible_in_tree():
			continue
		var to := it.global_position - global_position
		to.y = 0
		var d := to.length()
		if d > it.radius:
			continue
		var facing := fwd.dot(to.normalized()) if d > 0.01 else 1.0
		if facing < 0.2 and d > 1.0:
			continue
		var score := d - facing
		if score < best_d:
			best_d = score
			best = it
	_interact_target = best
	if hud:
		if not _activity.is_empty():
			hud.set_prompt("")
		elif best and not downed:
			hud.set_prompt(best.prompt)
		else:
			hud.set_prompt("")

## Zamanlı iş/idman (taş kaldırma, değirmen, tımar...). Hareket edince iptal olur.
## `chore`: işin birinci şahıs görüntüsü — "groom" (fırçayla tımar), "eat" (kâse ve kaşık),
## "toilet" (oturur: bakış alçalır) ya da "" (eller indirilir).
func start_activity(title: String, duration: float, stamina_per_sec: float, on_done: Callable, mash: float = 0.0, chore: String = "") -> void:
	_activity = {"title": title, "dur": duration, "prog": 0.0, "st": stamina_per_sec, "done": on_done, "mash": mash if mash > 0.0 else duration * 0.06}
	chore_kind = chore
	if chore in ["groom", "eat"]:
		vm.set_hidden(false)
		vm.chore(chore)
	else:
		vm.set_hidden(true)
	blocking = false
	_atk = ""

## Oturarak yapılan iş için yerini ve yönünü ayarla (yaw derece; 0 = -Z'ye bakar).
func sit_at(pos: Vector3, yaw_deg: float) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	yaw = deg_to_rad(yaw_deg)
	pitch = deg_to_rad(-8.0)

func _end_chore() -> void:
	if vm.chore_kind != "":
		vm.chore("")
	chore_kind = ""
	vm.set_hidden(false)

func cancel_activity() -> void:
	if _activity.is_empty():
		return
	_activity = {}
	_end_chore()
	if hud:
		hud.set_progress("", -1.0)

func in_activity() -> bool:
	return not _activity.is_empty()

## Süren işin ilerlemesi (0..1); iş yoksa -1.
func activity_frac() -> float:
	if _activity.is_empty():
		return -1.0
	return clampf(float(_activity["prog"]) / maxf(0.01, float(_activity["dur"])), 0.0, 1.0)

func _process_activity(delta: float) -> void:
	if _activity.is_empty():
		return
	var st: float = _activity["st"]
	if st > 0.0:
		if float(Game.p["stamina"]) <= 1.0:
			hud.set_progress(String(_activity["title"]), float(_activity["prog"]) / float(_activity["dur"]), "Çok yorgunsun, soluklan!", true)
			Game.change_need("stamina", 6.0 * delta)
			return
		Game.change_need("stamina", -st * delta)
		_stam_delay = 0.5
	_activity["prog"] = float(_activity["prog"]) + delta
	var frac := float(_activity["prog"]) / float(_activity["dur"])
	var hint := ""
	if st > 0.0:
		hint = "El düğmesine hızlı hızlı bas!" if (hud.touch and hud.touch.visible) else "[E] tuşuna hızlı hızlı bas!"
	hud.set_progress(String(_activity["title"]), frac, hint)
	_shake = maxf(_shake, 0.03)
	if frac >= 1.0:
		var cb: Callable = _activity["done"]
		_activity = {}
		_end_chore()
		hud.set_progress("", -1.0)
		activity_level += 1.0
		if cb.is_valid():
			cb.call()
