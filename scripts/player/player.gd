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
## Kamera hissi: travma (gürültülü sarsıntı), yaylı tepme (bakış açısı), FOV darbesi,
## adımlara bağlı baş sallanması ve iniş çöküşü. Gerçek zamanla işler (vuruş duraklamasında da titrer).
var _trauma := 0.0
var _kick := Vector3.ZERO # derece: x eğim (yukarı +), y sapma (sola +), z yuvarlanma
var _kick_v := Vector3.ZERO
var _fov_kick := 0.0
var _fov_v := 0.0
var _land_y := 0.0
var _land_v := 0.0
var _tilt := 0.0
var _bob_phase := 0.0
var _bob_amt := 0.0
var _hspeed := 0.0
var _on_floor_now := true
var _air_vy := 0.0
var _noise := FastNoiseLite.new()
var _noise_t := 0.0
var _hb_t := 0.0
var _low := 0.0
## İnfaz: canı azalmış ve sersemlemiş rakibe bitirici vuruş (etkileşim düğmesiyle).
var _finish_target: Node3D
var _finishing := false
## Gölge bedeni: görünmez, yalnız gölge düşüren beden (yere kendi gölgeni görürsün).
var _shadow: Humanoid
var _shadow_key := ""
## Üçüncü şahıs kamera (Ayarlar > Kamera): omuz üstü, duvara girmez; nişan yine gözden alınır.
var _tp := false
var _tp_k := 1.0
const TP_OFFSET := Vector3(0.5, 0.24, 2.35)
var _shadow_anim := ""
var _bash_cd := 0.0
const BASE_FOV := 75.0
## Son isabetin bölgesi (rakip bunu okur): "head", "torso", "legs"
var last_hit_zone := "torso"
const ZONE_MULT := {"head": 1.45, "torso": 1.0, "legs": 0.8}
## Miğferli modeller: kafaya gelen darbe metalde kıvılcım çıkarır, hasarı daha az artar.
const HELMETED := ["murmillo", "hoplo", "guard"]
var _net_t := 0.0
var _interact_t := 0.0
var _taunt_t := 0.0 # meydan okuma bekleme süresi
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
	cam.fov = BASE_FOV
	cam.current = true
	_noise.seed = randi()
	_noise.frequency = 1.0
	head.add_child(cam)
	vm = Viewmodel.new()
	cam.add_child(vm)
	display_name = str(Game.p.get("name", "Gladyatör"))
	peer_id = Net.my_id()
	yaw = rotation.y
	rotation.y = 0.0
	floor_snap_length = 0.3
	recapture_mouse()
	_build_shadow_body()
	_apply_view_mode()

func recapture_mouse() -> void:
	if not Game.is_mobile() and not (hud and hud.is_ui_open()):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func refresh_gear() -> void:
	vm.refresh_gear()
	_build_shadow_body()
	_apply_view_mode()

## Birinci/üçüncü şahıs: elde tutulan görünüm modeli ya da görünen tam gövde.
func _apply_view_mode() -> void:
	_tp = String(Game.settings.get("camera", "fp")) == "tp"
	vm.visible = not _tp
	if _tp and (_shadow == null or not is_instance_valid(_shadow)):
		_build_shadow_body()
	if _shadow and is_instance_valid(_shadow):
		for g in _shadow.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _tp else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

## Nişan ve vuruş hesapları için bakış dönüşümü (üçüncü şahısta kamera omuz arkasında olduğundan göz).
func view_xf() -> Transform3D:
	return head.global_transform if _tp else cam.global_transform

## Omuz kamerası: arkada engel varsa yaklaşır (ani daralır, yavaş açılır).
func _tp_cam_offset(delta: float) -> Vector3:
	var eye := head.global_position
	var want := head.global_transform * TP_OFFSET
	var q := PhysicsRayQueryParameters3D.create(eye, want, 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var k := 1.0
	if not hit.is_empty():
		k = clampf((eye.distance_to(hit["position"]) - 0.3) / TP_OFFSET.length(), 0.12, 1.0)
	_tp_k = k if k < _tp_k else lerpf(_tp_k, k, minf(1.0, delta * 3.0))
	return TP_OFFSET * _tp_k

## Zırha göre model; silah ve kalkanla birlikte yalnız gölge düşürür (gölgeler kapalıysa kurulmaz).
func _build_shadow_body() -> void:
	if Game.quality() < 1 and String(Game.settings.get("camera", "fp")) != "tp":
		return
	var armor := String(Game.p.get("armor", "rags"))
	var key := "%s|%s|%s|%s" % [armor, Game.eq_weapon(), Game.eq_shield(), Game.look_key()]
	if key == _shadow_key and _shadow and is_instance_valid(_shadow):
		return
	_shadow_key = key
	if _shadow and is_instance_valid(_shadow):
		_shadow.queue_free()
	_shadow = Humanoid.new()
	_shadow.name = "ShadowBody"
	add_child(_shadow)
	var bm := Game.body_model()
	_shadow.setup(bm[0], bm[1])
	_shadow.set_dye(Game.look_color("costume"))
	_shadow.hold_weapon(Game.weapon_visual())
	_shadow.hold_shield(Game.shield_visual())
	for g in _shadow.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _tp else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_shadow_anim = ""
	_shadow.play("combat_idle")

func _update_shadow_body() -> void:
	if _shadow == null or not is_instance_valid(_shadow):
		return
	if _anim_state == _shadow_anim:
		return
	_shadow_anim = _anim_state
	match _anim_state:
		"attack0":
			_shadow.play_once("slash", "combat_idle", 0.1, 1.4)
		"attack1":
			_shadow.play_once("attack", "combat_idle", 0.1, 1.4)
		"heavy":
			_shadow.play_once("heavy", "combat_idle", 0.1, 1.2)
		"block":
			_shadow.play_once("block", "combat_idle", 0.1, 1.5)
		"hit":
			_shadow.play_once("hit", "combat_idle")
		"dodge":
			_shadow.play_once("roll", "combat_idle", 0.1, 1.6)
		"jump":
			_shadow.play_once("jump", "combat_idle")
		"dead":
			_shadow.play_once("death", "")
			_shadow._oneshot_return = ""
		"run":
			_shadow.play("run", 0.2)
		"walk":
			_shadow.play("fight_walk", 0.2)
		"groom", "eat", "toilet":
			_shadow.play(_anim_state, 0.3)
		_:
			_shadow.play("combat_idle", 0.3)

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
	_air_vy = velocity.y
	move_and_slide()

	# --- iniş ve adım sesi (adım sesi baş sallanmasının en alt noktasında)
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor:
		_on_land(_air_vy)
	_was_on_floor = on_floor
	var hspeed := Vector2(velocity.x, velocity.z).length()
	_hspeed = hspeed
	_on_floor_now = on_floor
	if on_floor and hspeed > 0.5 and _dodge_t <= 0.0:
		var step_len := lerpf(1.55, 2.0, clampf((hspeed - WALK) / (RUN - WALK), 0.0, 1.0))
		var prev := floori(_bob_phase / PI)
		_bob_phase += delta * hspeed / step_len * PI
		if floori(_bob_phase / PI) != prev:
			var sn := _step_name()
			Sfx.play(sn, STEP_DB.get(sn, -14.0) + (4.0 if sprint else 0.0), 0.12)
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
	_taunt_t -= delta
	if _interact_t <= 0.0:
		_interact_t = 0.12
		_find_interactable()
	if not ui and not downed and Input.is_action_just_pressed("interact"):
		if _finish_target and is_instance_valid(_finish_target) and not _finishing:
			_do_finisher(_finish_target)
		elif not _activity.is_empty():
			_activity["prog"] = float(_activity["prog"]) + float(_activity["mash"])
			Sfx.play("effort", -10.0, 0.2)
		elif _interact_target:
			_interact_target.use(self)
		elif _can_taunt():
			_do_taunt()

	_process_activity(delta)

	# --- yere düşünce bakış yana yatar (sarsıntı, tepme ve sallanma _process'te)
	_tilt = lerpf(_tilt, deg_to_rad(70) if downed else 0.0, delta * 3.0)
	var eye := EYE
	if downed:
		eye = 0.35
	elif chore_kind == "toilet":
		eye = EYE - 0.38 # forica'da oturuyor (oturak ~0.58 m)
	elif blocking and _atk == "":
		eye = EYE - 0.25
	head.position.y = lerpf(head.position.y, eye, delta * (3.0 if chore_kind == "toilet" else 6.0))

	# --- ağ durumu ve gölge bedeni
	_anim_state = _compute_anim(hspeed, sprint, on_floor)
	_update_shadow_body()
	if Net.online and world:
		_net_t -= delta
		if _net_t <= 0.0:
			_net_t = 1.0 / 15.0
			world.send_player_state(global_position, yaw, pitch, _anim_state, blocking, float(p["hp"]) / Game.max_hp())

	if global_position.y < -30.0:
		global_position = world.spawn_point() if world and world.has_method("spawn_point") else Vector3(0, 2, 0)
		velocity = Vector3.ZERO

# ------------------------------------------------------------------ kamera hissi
func _process(delta: float) -> void:
	if cam == null:
		return
	# gerçek zaman: vuruş duraklamasında dünya donar ama kamera sarsıntısı sürer
	var rd := minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
	_trauma = maxf(0.0, _trauma - rd * 1.6)
	_noise_t += rd * 24.0
	var sh := _trauma * _trauma
	var n_p := _noise.get_noise_2d(_noise_t, 0.0)
	var n_y := _noise.get_noise_2d(0.0, _noise_t)
	var n_r := _noise.get_noise_2d(_noise_t, 77.0)
	# yaylar (biraz salınımlı dönüş)
	var k := 230.0
	_kick_v += (-_kick * k - _kick_v * 2.0 * sqrt(k) * 0.6) * rd
	_kick += _kick_v * rd
	_fov_v += (-_fov_kick * 170.0 - _fov_v * 2.0 * sqrt(170.0) * 0.7) * rd
	_fov_kick += _fov_v * rd
	_land_v += (-_land_y * 120.0 - _land_v * 2.0 * sqrt(120.0) * 0.75) * rd
	_land_y += _land_v * rd
	# adım sallanması: dikeyde adım başına bir çöküş, yanda iki adımda bir salınım
	var run_f := clampf((_hspeed - WALK) / (RUN - WALK), 0.0, 1.0)
	var bob_target := clampf(_hspeed / WALK, 0.0, 1.0) if (_on_floor_now and _dodge_t <= 0.0 and not downed) else 0.0
	_bob_amt = lerpf(_bob_amt, bob_target, 1.0 - exp(-rd * 8.0))
	var ay := lerpf(0.02, 0.042, run_f) * _bob_amt
	var ax := lerpf(0.011, 0.02, run_f) * _bob_amt
	var bob_y := -ay * (1.0 + cos(2.0 * _bob_phase)) * 0.5
	var bob_x := ax * sin(_bob_phase)
	var bob_roll := -sin(_bob_phase) * deg_to_rad(lerpf(0.35, 0.7, run_f)) * _bob_amt
	var bob_pitch := -cos(2.0 * _bob_phase) * deg_to_rad(0.25) * _bob_amt
	cam.rotation = Vector3(
		deg_to_rad(_kick.x) + deg_to_rad(2.8) * sh * n_p + bob_pitch,
		deg_to_rad(_kick.y) + deg_to_rad(2.8) * sh * n_y,
		_tilt + deg_to_rad(_kick.z) + deg_to_rad(4.5) * sh * n_r + bob_roll)
	cam.position = Vector3(bob_x + 0.045 * sh * n_y, bob_y + _land_y + 0.03 * sh * n_p, 0.0)
	if _tp:
		# omuz üstü; merkez ışını gözden çıkan nişan ışınıyla ~3 m ileride kesişsin
		cam.position += _tp_cam_offset(rd)
		cam.rotation.y += atan2(TP_OFFSET.x * _tp_k, TP_OFFSET.z * _tp_k + 3.0)
		cam.rotation.x -= atan2(TP_OFFSET.y * _tp_k, TP_OFFSET.z * _tp_k + 3.0)
	cam.fov = clampf(BASE_FOV + _fov_kick, 55.0, 95.0)
	# düşük can: kalp atışı ve boğuk dünya
	var hpf := float(Game.p.get("hp", 100.0)) / maxf(1.0, Game.max_hp())
	var low_t := clampf((0.3 - hpf) / 0.3, 0.0, 1.0) if not downed else 0.0
	_low = lerpf(_low, low_t, 1.0 - exp(-rd * 3.0))
	Fx.low_health(_low)
	if _low > 0.05:
		_hb_t -= rd
		if _hb_t <= 0.0:
			_hb_t = lerpf(1.05, 0.62, _low)
			Sfx.play("heartbeat", lerpf(-16.0, -3.0, _low), 0.02)

## Sarsıntı ekle (0..1; karesi alınarak uygulanır).
func add_trauma(t: float) -> void:
	_trauma = clampf(_trauma + t, 0.0, 1.0)

## Yaylı bakış tepmesi (derece). snap: anında sıçrar (darbe alınca), yoksa hızla ivmelenir (savuruş).
func kick(deg: Vector3, snap: bool = false) -> void:
	if snap:
		_kick += deg
		_kick_v += deg * 6.0
	else:
		_kick_v += deg * 22.0

func fov_punch(d: float) -> void:
	_fov_v += d * 16.0

## Yüzeye göre adım sesi düzeyi (dB): su ve taş daha belirgin, çimen yumuşak.
const STEP_DB := {"step_water": -9.0, "step_stone": -13.0, "step_leaves": -13.0, "step_grass": -15.0, "step_sand": -14.0, "step_dirt": -14.0}

func _step_name() -> String:
	if world and world.has_method("step_sound"):
		return world.step_sound(global_position)
	return "step"

func _on_land(vy: float) -> void:
	var f := clampf(-vy, 0.0, 14.0)
	Sfx.play("land", -13.0 + f * 0.7)
	Sfx.play(_step_name(), -12.0 + f * 0.5, 0.1)
	_land_v -= f * 0.3
	if f > 6.5:
		add_trauma(0.12 + (f - 6.5) * 0.03)
		Fx.dust(global_position + Vector3(0, 0.05, 0), 1.0)
		Fx.buzz(30, 0.4)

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
	_bash_cd -= delta
	match _atk:
		"":
			# kalkan kaldırılıyken saldırı: kalkanla it (rakibin gardını kırar)
			if Input.is_action_just_pressed("attack") and blocking and _bash_cd <= 0.0 and _stagger <= 0.0 and _activity.is_empty():
				_shield_bash()
			elif Input.is_action_just_pressed("attack") and not blocking and _stagger <= 0.0 and _activity.is_empty():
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
	kick(_swing_dir_kick() * (0.55 if heavy else 0.35))
	if last_attack_dir == "thrust":
		fov_punch(-1.5 if heavy else -0.8)
	if heavy:
		_atk_dur = 0.85 / spd
		_atk_hit_at = _atk_dur * 0.5 # kılıç inişinin sonuna doğru (bkz. Viewmodel.swing_dir)
		vm.swing_dir(last_attack_dir, _atk_dur, true)
		Sfx.play("swing_fist" if vm.unarmed else "swing_heavy", -3.0)
	else:
		_atk_dur = 0.5 / spd
		_atk_hit_at = _atk_dur * 0.44
		vm.swing_dir(last_attack_dir, _atk_dur, false)
		Sfx.play("swing_fist" if vm.unarmed else "swing", -4.0)
	activity_level += 0.1

func _do_hit(heavy: bool) -> void:
	var w := Game.weapon()
	var reach: float = float(w.get("reach", 2.1))
	var fwd := -view_xf().basis.z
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
		# nişan: bakış ışınının hedefe indiği bölge (kafa / gövde / bacak)
		var zone := _aim_zone(t as Node3D)
		last_hit_zone = String(zone["zone"])
		var zm: float = float(ZONE_MULT.get(last_hit_zone, 1.0))
		if bool(zone["helmet"]):
			zm = 1.15
		mult *= zm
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
		if res == "":
			continue
		hud.hit_marker()
		_impact(t as Node3D, res, zone, heavy, i == 0)
		if i == 0 and res in ["hit", "dead"]:
			if combo:
				_combo.clear()
				hud.combat_text("KOMBO!", Color(1, 0.75, 0.25))
				Game.train_stat("agi", 1.0)
				if world and world.has_method("on_player_combo"):
					world.on_player_combo(self)
			else:
				_combo.append([last_attack_dir, now])
				if last_hit_zone == "head" and not bool(zone["helmet"]):
					hud.combat_text("Kafaya!", Color(1, 0.55, 0.4), 0.7)
					Game.train_stat("tec", 0.3)
				elif open_side:
					hud.combat_text("Açık bölge!", Color(1, 0.9, 0.6), 0.7)
					Game.train_stat("tec", 0.25)
		elif i == 0 and res == "blocked":
			_combo.clear()
		if res == "parried":
			_stagger = 0.9
			vm.recoil()
			hud.toast("Savuşturuldun!", Color(1, 0.6, 0.3))
		elif res == "blocked":
			vm.recoil()
			Game.change_need("stamina", -5.0)
		if t.has_method("training_target") or t.is_in_group("combatant"):
			Game.train_stat("str", 0.6 if heavy else 0.35)
	activity_level += 0.3

## Kalkan darbesi: kalkanla (kalkansızsa omuzla) öne itme. Az hasar ama gardı kırar, sersemletir.
func _shield_bash() -> void:
	if not _use_stamina(16.0):
		return
	_bash_cd = 1.3
	vm.shield_bash()
	kick(Vector3(-1.0, 0, 0))
	velocity += -global_basis.z * 2.6
	Sfx.play("effort", -5.0, 0.1)
	Sfx.play("whoosh", -8.0)
	activity_level += 0.2
	await get_tree().create_timer(0.11).timeout
	if downed:
		return
	var t := focus_enemy()
	if t == null:
		return
	var to := t.global_position - global_position
	to.y = 0.0
	if to.length() > 2.1 or (-global_basis.z).dot(to.normalized()) < 0.5:
		return
	var prev := last_attack_dir
	last_attack_dir = "bash"
	last_hit_zone = "torso"
	var res: String = world.apply_hit(t, Game.attack_damage(false) * 0.35, true, self) if world else ""
	last_attack_dir = prev
	if res == "":
		return
	var kind := Fx.shield_kind(current_shield_id())
	var hp_pt := t.global_position + Vector3(0, 1.25, 0) - to.normalized() * 0.3
	Fx.surface_hit("wood" if kind == "arm" else kind, hp_pt, -to.normalized(), 1.3)
	Sfx.play("clang" if kind == "metal" else ("punch" if kind == "arm" else "block"), -1.0)
	Fx.hit_stop(0.07, 0.05)
	kick(Vector3(1.2, 0, 0), true)
	add_trauma(0.22)
	Fx.buzz(45, 0.75)
	hud.hit_marker()
	if res == "hit":
		hud.combat_text("Gardı kırıldı!", Color(1, 0.8, 0.4), 0.8)
		Game.train_stat("str", 0.5)

## Bakış ışınının hedefe indiği yer: hedefin gövde ekseninde, ışının o uzaklıktaki yüksekliği
## kafa / gövde / bacak kemiklerine göre bölge seçer. Dönüş: zone, pos (yüzey noktası),
## normal (hedeften bana doğru), helmet.
func _aim_zone(t: Node3D) -> Dictionary:
	var vx := view_xf()
	var o := vx.origin
	var f := -vx.basis.z
	var base := t.global_position
	var to := base - o
	to.y = 0.0
	var fh := maxf(Vector2(f.x, f.z).length(), 0.25)
	var d := maxf(0.3, to.length() - 0.15)
	var h := o.y + f.y * d / fh - base.y
	if last_attack_dir == "top":
		h += 0.14 # tepeden iniş kafaya/omza gelir
	var neck := 1.5
	var head := 1.68
	var hips := 0.95
	var head_w := Vector3.INF
	var chest_w := Vector3.INF
	var body = t.get("body")
	var model := ""
	if body is Humanoid and (body as Humanoid).skel:
		var hb: Humanoid = body
		model = hb.model_id
		var nw := hb.bone_world("Neck")
		head_w = hb.bone_world("Head")
		var hw := hb.bone_world("Hips")
		chest_w = hb.bone_world("UpperChest")
		if chest_w == Vector3.INF:
			chest_w = hb.bone_world("Chest")
		if nw != Vector3.INF and head_w != Vector3.INF and hw != Vector3.INF:
			neck = nw.y - base.y
			head = head_w.y - base.y + 0.06 # kemik kafanın altında, kafa ortası biraz üstte
			hips = hw.y - base.y
	var zone := "torso"
	if h >= (neck + head) * 0.5 - 0.03:
		zone = "head"
	elif h < hips - 0.06:
		zone = "legs"
	var y := clampf(h, 0.4, head)
	var core := Vector3(base.x, base.y + y, base.z)
	if zone == "head" and head_w != Vector3.INF:
		core = head_w + Vector3(0, 0.06, 0)
	elif zone == "torso" and chest_w != Vector3.INF:
		core = Vector3(chest_w.x, base.y + y, chest_w.z)
	var nrm := o - core
	nrm.y = 0.0
	nrm = nrm.normalized() if nrm.length() > 0.01 else -fwd_dir()
	var rad: float = {"head": 0.1, "torso": 0.15, "legs": 0.08}[zone]
	return {"zone": zone, "pos": core + nrm * rad, "normal": nrm, "helmet": zone == "head" and model in HELMETED}

func fwd_dir() -> Vector3:
	return -view_xf().basis.z

## Savuruşun dünya uzayındaki gidiş yönü (kan bu yöne sıçrar, kamera bu yöne kayar).
func _swing_vec() -> Vector3:
	var b := view_xf().basis
	match last_attack_dir:
		"left":
			return b.x
		"right":
			return -b.x
		"top":
			return -b.y
	return -b.z

## Vuruşun hissi: duraklama, kamera, titreşim, kan/kıvılcım/kıymık, hedefin sarsılması ve yarası.
func _impact(t: Node3D, res: String, zone: Dictionary, heavy: bool, primary: bool) -> void:
	var pos: Vector3 = zone["pos"]
	var nrm: Vector3 = zone["normal"]
	var str_ := 1.5 if heavy else 1.0
	var wid := current_weapon_id()
	var body = t.get("body")
	var hb: Humanoid = body if body is Humanoid else null
	var zn: String = zone["zone"]
	match res:
		"hit", "dead":
			if hb == null and not (t is Actor):
				# idman kazığı: tahta
				Fx.surface_hit("wood", pos, nrm, str_)
			else:
				var spray := (_swing_vec() * 0.75 - nrm * 0.55).normalized()
				if bool(zone["helmet"]):
					Fx.sparks(pos, nrm, 0.9)
					Sfx.play_at("clang", pos, -2.0, 20.0)
				Fx.flesh(pos, spray, wid, str_ * (1.25 if zn == "head" else 1.0))
				if hb:
					hb.flinch(-nrm, zn, str_ * (1.3 if zn == "head" else 1.0), _swing_vec())
					if Fx.weapon_kind(wid) == "blade" and Fx.gore() and not bool(zone["helmet"]):
						hb.add_wound(pos, 0.07 + 0.03 * str_, -nrm)
			if primary:
				Fx.hit_stop((0.11 if heavy else 0.07) + (0.02 if zn == "head" else 0.0))
				var sv := _swing_dir_kick()
				kick(-sv * (0.9 if heavy else 0.6), true) # bıçak ete takılır: geri sarsılma
				add_trauma(0.24 if heavy else 0.13)
				fov_punch(-2.0 if heavy else -1.0)
				Fx.buzz(45 if heavy else 26, 0.85 if heavy else 0.55)
				vm.impact(heavy, false)
			if res == "dead":
				_kill_moment(t)
		"blocked":
			var sp := pos
			var kind := "arm"
			if t.has_method("current_shield_id"):
				kind = Fx.shield_kind(String(t.current_shield_id()))
			if hb and hb._shield and is_instance_valid(hb._shield) and hb._shield.visible:
				sp = hb._shield.global_position + nrm * 0.06 + Vector3(0, 0.05, 0)
			Fx.surface_hit(kind, sp, nrm, str_)
			if hb:
				hb.flinch(-nrm, "torso", 0.35 * str_, _swing_vec())
			if primary:
				Fx.hit_stop(0.06 if heavy else 0.045, 0.05)
				kick(Vector3(1.4 if heavy else 0.9, -_swing_dir_kick().y * 0.8, 0), true)
				add_trauma(0.22 if heavy else 0.14)
				Fx.buzz(22, 0.45)
				vm.impact(heavy, true)
		"parried":
			Fx.sparks(pos, nrm, 1.2)
			if primary:
				Fx.hit_stop(0.09, 0.04)
				kick(Vector3(2.0, 0, 0), true)
				add_trauma(0.45)
				Fx.buzz(50, 0.8)

## Savuruş yönünün kamera tepmesi karşılığı (derece): sola-sağa savuruşta sapma, tepeden inişte eğim.
func _swing_dir_kick() -> Vector3:
	match last_attack_dir:
		"left":
			return Vector3(0, -1.3, -0.9) # sağa doğru savuruş
		"right":
			return Vector3(0, 1.3, 0.9)
		"top":
			return Vector3(-1.6, 0, 0)
	return Vector3(-0.4, 0, 0)

## Öldürücü darbe: ağır çekim, yakınlaşma, kalabalık (arena kendi tepkisini verir).
func _kill_moment(t: Node3D) -> void:
	var training: bool = t != null and t.get("nonlethal") == true
	if training:
		Fx.slow_mo(0.4, 0.45)
		fov_punch(-4.0)
	else:
		Fx.slow_mo(0.75, 0.28)
		fov_punch(-7.0)
		Sfx.play("kill_hit", -4.0, 0.03)
	add_trauma(0.3)
	Fx.buzz(90, 1.0)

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
	# saldıranın ekrandaki tarafı: + sağ, - sol
	var side := cam.global_basis.x.dot(to.normalized())
	var p: Dictionary = Game.p
	var src := _attacker_at(from_pos)
	if src != null and src.get("last_attack_dir") == "bash":
		# kalkan darbesi: savuşturulamaz; gard açılır, sendelersin (yalnız kaçınarak kurtulunur)
		var kind0 := Fx.shield_kind(current_shield_id())
		Fx.surface_hit(kind0, _my_shield_point(), to.normalized(), 1.5)
		Sfx.play("guard_break" if blocking else "punch", -1.0)
		if blocking:
			blocking = false
			vm.set_block(false)
			vm.block_impact(true)
			Game.change_need("stamina", -22.0)
			hud.toast("Kalkan darbesi! Gardın açıldı — kaçınarak kurtul", Color(1, 0.55, 0.3))
		_stagger = 0.75
		velocity += -to.normalized() * 4.0
		kick(Vector3(3.2, -side * 1.6, -side * 1.8), true)
		add_trauma(0.5)
		Fx.hit_stop(0.07, 0.06)
		Fx.buzz(80, 0.9)
		_apply_damage(dmg * 0.5 * (1.0 - Game.damage_reduction()), lethal)
		_hit_event("blocked", true)
		return "blocked"
	if blocking and facing:
		var now := Time.get_ticks_msec() / 1000.0
		var win := PERFECT_WIN * (1.5 if Game.has_perk("genis") else 1.0)
		var sp := _my_shield_point()
		var nrm := to.normalized()
		if now - _block_start < win:
			# mükemmel savunma (KCD'deki "master block"): saldıran sendeler
			Sfx.play("parry", 0.0)
			Game.change_need("stamina", 10.0 if not heavy else -6.0)
			Game.train_stat("tec", 1.2)
			vm.block_impact(heavy)
			Fx.sparks(sp, nrm, 1.3)
			Fx.hit_stop(0.08, 0.04)
			Fx.slow_mo(0.3, 0.4)
			kick(Vector3(1.2, -side * 0.8, -side * 0.6), true)
			add_trauma(0.18)
			Fx.buzz(40, 0.7)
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
		var kind := Fx.shield_kind(current_shield_id())
		Sfx.play("punch" if kind == "arm" else ("clang" if kind == "metal" else "block"), -2.0)
		Fx.surface_hit(kind, sp, nrm, 1.4 if heavy else 1.0)
		Fx.hit_stop(0.07 if heavy else 0.045, 0.06)
		kick(Vector3(2.2 if heavy else 1.2, -side * (1.2 if heavy else 0.6), -side * 0.8), true)
		add_trauma(0.32 if heavy else 0.17)
		Fx.buzz(55 if heavy else 30, 0.75 if heavy else 0.5)
		Game.train_stat("tec", 0.5)
		if float(p["stamina"]) <= 0.5:
			# gardı kırıldı
			blocking = false
			vm.set_block(false)
			_stagger = 0.9
			through += dmg * 0.35
			Sfx.play("guard_break", 0.0)
			hud.toast("Gardın kırıldı!", Color(1, 0.5, 0.3))
			kick(Vector3(3.5, -side * 2.0, -side * 2.0), true)
			add_trauma(0.4)
			Fx.buzz(90, 1.0)
		_apply_damage(through * (1.0 - Game.damage_reduction()) * (0.9 if Game.has_perk("tas") else 1.0), lethal)
		_hit_event("blocked", heavy)
		return "blocked"
	var real := dmg * (1.0 - Game.damage_reduction()) * (0.9 if Game.has_perk("tas") else 1.0)
	_apply_damage(real, lethal)
	_stagger = 0.45 if heavy else 0.22
	if _atk == "charge" or (_atk == "light" and not heavy):
		_atk = ""
		vm.charge(0.0)
	velocity += -to.normalized() * (4.0 if heavy else 2.0)
	Sfx.play("hurt", -2.0)
	var akind := "blade"
	var atk_node := _attacker_at(from_pos)
	if atk_node and atk_node.has_method("current_weapon_id"):
		akind = Fx.weapon_kind(String(atk_node.current_weapon_id()))
	var thrust: bool = atk_node != null and atk_node.get("_atk_anim") == "attack"
	Sfx.play("punch" if akind == "fist" else (("stab" if thrust else "slash_flesh") if akind == "blade" else "flesh_hit"), -2.0)
	# darbe: baş geriye ve saldırının tersine savrulur, ekran sarsılır, kenarlara kan sıçrar
	kick(Vector3(3.0 if heavy else 1.8, -side * (2.6 if heavy else 1.5), side * (3.5 if heavy else 2.0)), true)
	add_trauma(0.62 if heavy else 0.42)
	fov_punch(3.0 if heavy else 1.5)
	Fx.hit_stop(0.08 if heavy else 0.05, 0.06)
	Fx.buzz(110 if heavy else 65, 1.0 if heavy else 0.7)
	hud.damage_flash(0.4 if heavy else 0.25)
	hud.damage_dir(from_pos)
	if akind == "blade" and Fx.gore():
		hud.blood_splash(0.9 if heavy else 0.5)
	_hit_event("hit", heavy)
	return "hit"

## Kendi kalkanımın dünyadaki yeri (kalkana gelen darbenin kıvılcımı/kıymığı burada çıkar).
func _my_shield_point() -> Vector3:
	# kalkanın üst kenarı: efekt kalkanın arkasında kalmasın, kenarından taşsın
	return view_xf() * Vector3(0.05, 0.1, -0.7)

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
	last_hit_zone = "torso"
	var res: String = world.apply_hit(t, Game.attack_damage(true) * 1.15, true, self) if world else ""
	hud.hit_marker()
	hud.combat_text("USTACA VURUŞ!", Color(1, 0.6, 0.2), 1.4)
	if res in ["hit", "dead"]:
		var zone := _aim_zone(t)
		zone["zone"] = "torso"
		zone["helmet"] = false
		_impact(t, res, zone, true, true)
		Fx.slow_mo(0.35, 0.4)
	last_attack_dir = prev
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
	add_trauma(0.45)

func shake(amount: float) -> void:
	add_trauma(amount * 0.8)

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
	_finish_target = _finisher_target()
	if hud:
		if not _activity.is_empty():
			hud.set_prompt("")
		elif _finish_target and not _finishing:
			hud.set_prompt("İNFAZ ET")
		elif best and not downed:
			hud.set_prompt(best.prompt)
		elif _can_taunt():
			hud.set_prompt("MEYDAN OKU")
		else:
			hud.set_prompt("")

## Arenada dövüşürken rakibe laf atılabilir mi?
func _can_taunt() -> bool:
	if downed or _finishing or _taunt_t > 0.0 or not _activity.is_empty() or Voice.narrating():
		return false
	if world == null or not world.has_method("on_player_taunt") or String(world.get("state")) != "fight":
		return false
	var f := focus_enemy()
	return f != null and f.get("team") == "enemy"

## Rakibe bağır: alt yazı + kahramanın sesi; halk coşar, rakip öfkelenip cevap verir.
func _do_taunt() -> void:
	_taunt_t = 8.0
	var line: String = Lines.PLAYER_TAUNTS[randi() % Lines.PLAYER_TAUNTS.size()]
	Game.say("Sen", line, maxf(2.4, Voice.line_duration("hero", line) + 0.6), false)
	Voice.speak("hero", line, self, 0.0)
	world.on_player_taunt(self)

## İnfaz edilebilecek rakip: bana karşı dövüşen, sersemlemiş (canı az) ve önümde, yakında.
func _finisher_target() -> Node3D:
	if downed or _finishing or not _activity.is_empty() or Game.eq_weapon() == "":
		return null
	for n in get_tree().get_nodes_in_group("combatant"):
		if not (n is Fighter) or not is_instance_valid(n):
			continue
		var f: Fighter = n
		if not f.is_alive() or not f.dazed or f.state != "stagger" or f.opponent != self:
			continue
		var to := f.global_position - global_position
		to.y = 0.0
		if to.length() > 2.6:
			continue
		if (-global_basis.z).dot(to.normalized()) < 0.5:
			continue
		return f
	return null

## Bitirici vuruş: ağır çekim, yakın çekim, öne atılıp saplama; kan ve kalabalık.
## İdmanda rakip yalnız yere düşer (pes eder), arenada ölür.
func _do_finisher(t: Node3D) -> void:
	_finishing = true
	_finish_target = null
	hud.set_prompt("")
	_iframes = 1.6
	_atk = "master"
	blocking = false
	vm.set_block(false)
	var to := t.global_position - global_position
	to.y = 0.0
	yaw = atan2(-to.x, -to.z)
	pitch = deg_to_rad(-6.0)
	velocity += to.normalized() * 3.2
	Fx.slow_mo(1.2, 0.25)
	fov_punch(-9.0)
	kick(Vector3(-2.2, 0, 0))
	add_trauma(0.15)
	vm.swing_dir("thrust", 0.62, true)
	Sfx.play("effort", -1.0, 0.05)
	Sfx.play("swing_heavy", -2.0)
	await get_tree().create_timer(0.24).timeout
	if not is_instance_valid(t) or not t.is_alive() or downed:
		_finishing = false
		_atk = ""
		return
	var prev := last_attack_dir
	last_attack_dir = "master"
	last_hit_zone = "torso"
	var hp_left: float = float(t.get("hp")) if t.get("hp") != null else 100.0
	var res: String = world.apply_hit(t, hp_left + 60.0, true, self) if world else ""
	var zone := _aim_zone(t)
	zone["zone"] = "torso"
	zone["helmet"] = false
	_impact(t, res, zone, true, true)
	last_attack_dir = prev
	var pos: Vector3 = zone["pos"]
	var nrm: Vector3 = zone["normal"]
	if Fx.weapon_kind(current_weapon_id()) == "blade":
		Fx.blood(pos, (-nrm + Vector3.UP * 0.35).normalized(), 2.2)
		Fx.blood(pos, (-nrm + Vector3.UP * 0.1).normalized(), 1.6)
		Sfx.play("stab", -1.0)
	Sfx.play("kill_hit", -2.0, 0.03)
	hud.combat_text("İNFAZ!", Color(1, 0.35, 0.25), 1.6)
	Game.train_stat("str", 1.5)
	Game.train_stat("tec", 1.0)
	if world and world.has_method("on_player_finisher"):
		world.on_player_finisher(self, t)
	await get_tree().create_timer(0.45).timeout
	_atk = ""
	_finishing = false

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
	if frac >= 1.0:
		var cb: Callable = _activity["done"]
		_activity = {}
		_end_chore()
		hud.set_progress("", -1.0)
		activity_level += 1.0
		if cb.is_valid():
			cb.call()
