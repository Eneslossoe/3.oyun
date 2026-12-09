class_name Fighter
extends Actor
## Dövüşen NPC (okul arkadaşı, arena rakibi). Yaklaşır, etrafında döner, saldırıyı belli eder (telegraf),
## kalkanla savunur, sersemler. İdman dövüşünde can bitince pes eder; arenada yere düşer.

signal defeated(f: Fighter)

var level := 1
var dmg := 10.0
var block_chance := 0.3
var aggression := 1.0
var reach := 2.0
var nonlethal := true
var opponent: Node3D
var state := "idle" # idle, fight, windup, recover, stagger, block, yielded, dead
var weapon_id := "rudis"
var shield_id := "wicker"
var _st := 0.0
var _atk_cd := 1.5
var _atk_heavy := false
var _atk_anim := ""
var _circle_dir := 1.0
var _circle_t := 0.0
var _yield_t := 0.0
var _armed := false
var _target_name_for_hud := ""
## Denge (poise): hafif darbeler ancak birikince sendeletir; ağır darbe her zaman sendeletir.
var poise_max := 22.0
var _poise := 0.0
var _poise_t := 0.0
## Darbe aldıktan sonra kısa süre gardını yükseltir (seri saldırıya karşı).
var _guard_t := 0.0
## Yönlü dövüş (KCD tarzı): kalkanın/silahın kapattığı yön. Bu yöne gelen saldırı çoğunlukla
## bloklanır; açık yöne gelen saldırı nadiren. Oyuncunun ekranındaki yıldızda gösterilir.
const DIRS := ["left", "right", "top", "thrust"]
var guard_dir := "left"
var _guard_change_t := 1.5
## Hazırlanan saldırının oyuncu ekranındaki geliş yönü ve vuruşa kalan süre (mükemmel blok ipucu)
var atk_dir := ""
var windup_total := 0.5
var _net_poise := -1.0
## Bacağından yaralandı: bir süre yavaş.
var _leg_t := 0.0
## Taktik: son saldırı yönü (kalkan darbesi "bash"), kaçınma / kalkan darbesi bekleme süreleri,
## kombo (seri saldırı), aldatma (hazırlığı yarıda kesip öbür yandan vurma), geri sıçrama.
var last_attack_dir := ""
var _evade_cd := 0.0
var _bash_cd := 3.0
var _op_block_t := 0.0
var _combo_left := 0
var _feinted := false
var _bash := false
var _backstep_t := 0.0
var _backstep_delay := -1.0
## Canı azken sendelerse sersemler: oyuncu "İnfaz" yapabilir.
var dazed := false
## Arena dövüşçüsü: daha saldırgan ve dayanıklı (seri saldırı, karşı saldırı, hazırlıkta gard
## zırhı, art arda sendeletilemez) ve rakibine laf atar.
var arena := false
## Kişiye özgü ses rengi: acı/ölüm/nara sesleri ve konuşma sesi (gladiator_a..d) bununla seçilir.
var vox := "a"
var vox_pitch := 1.0
var taunts := false
var _taunt_cd := 2.0
var _taunt_pending := ""
var _taunt_pending_t := 0.0
var _taunt_delay := 0.0
var _low_taunted := false
var _pain_cd := 0.0
## Sendelemeden yeni kalktı: kısa süre hafif darbelerle yeniden sendeletilemez.
var _stagger_guard_t := 0.0
## Karşı saldırı (blok/savuşturma sonrası): kısa hazırlıklı hızlı vuruş.
var _riposte := false
## Öfke: meydan okunan rakip bir süre daha sık saldırır.
var _rage_t := 0.0

func setup_fighter(model_id: String, dname: String, lv: int, mult: Dictionary = {}, tint: Color = Color.WHITE) -> void:
	setup_actor(model_id, dname, tint)
	add_to_group("combatant")
	add_to_group("damageable")
	level = lv
	max_hp = (70.0 + lv * 14.0) * float(mult.get("hp", 1.0))
	hp = max_hp
	dmg = (7.0 + lv * 2.2) * float(mult.get("dmg", 1.0))
	block_chance = clampf(0.18 + lv * 0.025 + float(mult.get("block", 0.0)) * 0.5, 0.1, 0.65)
	aggression = clampf(0.7 + lv * 0.04, 0.7, 1.6) * float(mult.get("speed", 1.0))
	poise_max = (18.0 + lv * 4.0) * float(mult.get("hp", 1.0))
	run_speed = 4.0 * float(mult.get("speed", 1.0))
	walk_speed = 1.5
	idle_anim = "idle"
	var h := absi(dname.hash())
	vox = "abcd"[h % 4]
	vox_pitch = 0.93 + float((h / 4) % 9) * 0.014

## Arena rakibi: güçlenir, saldırganlaşır ve konuşur. `boss`: final turu şampiyonu.
func make_arena_fighter(boss: bool = false) -> void:
	arena = true
	taunts = true
	voice = "gladiator_" + vox
	var k := 1.15 if boss else 1.0
	max_hp *= 1.3 * k
	hp = max_hp
	dmg *= 1.2 * k
	poise_max *= 1.45 * k
	block_chance = clampf(block_chance + 0.1 + (0.05 if boss else 0.0), 0.1, 0.75)
	aggression = clampf(aggression * 1.3 * k, 0.9, 2.1)

func arm(weapon: String, shield: String) -> void:
	weapon_id = weapon
	shield_id = shield
	if body == null:
		return
	body.hold_weapon(Gear.weapon(weapon))
	body.hold_shield(Gear.shield(shield))
	_armed = true

func current_weapon_id() -> String:
	return weapon_id

func current_shield_id() -> String:
	return shield_id

func is_alive() -> bool:
	return state != "dead" and state != "yielded"

func engage(target: Node3D, lethal: bool = false) -> void:
	if seated:
		stand_up()
	opponent = target
	nonlethal = not lethal
	state = "fight"
	idle_anim = "combat_idle"
	_atk_cd = randf_range(1.0, 2.0)
	_has_goal = false

func disengage() -> void:
	opponent = null
	if state != "dead":
		state = "idle"
	idle_anim = "idle"
	body.play("idle", 0.3)

func revive_full() -> void:
	hp = max_hp
	if body:
		body.clear_wounds()
	if state in ["yielded", "dead"]:
		state = "idle"
		idle_anim = "idle"
		oneshot("get_up", "idle")

func _opponent_valid() -> bool:
	if opponent == null or not is_instance_valid(opponent):
		return false
	if opponent.has_method("is_alive") and not opponent.is_alive():
		return false
	return true

func _ai(delta: float) -> void:
	_st -= delta
	_guard_t -= delta
	_poise_t -= delta
	if _leg_t > 0.0:
		_leg_t -= delta
		speed_mul = 0.6 if _leg_t > 0.0 else 1.0
	_evade_cd -= delta
	_bash_cd -= delta
	_backstep_t -= delta
	_taunt_cd -= delta
	_pain_cd -= delta
	_stagger_guard_t -= delta
	_rage_t -= delta
	if _taunt_pending != "":
		_taunt_pending_t -= delta
		_taunt_delay -= delta
		if _taunt_pending_t <= 0.0 or not is_alive():
			_taunt_pending = ""
			Voice.release_gap(get_instance_id())
		elif _taunt_delay > 0.0:
			pass
		elif Voice.narration_playing() or Voice.is_speaking(self):
			# sunucu konuşuyor: sözü bitince sıradaki anons bizi beklesin
			Voice.claim_gap(get_instance_id(), _taunt_pending_t)
		else:
			var k := _taunt_pending
			_taunt_pending = ""
			if _say_taunt(k) == "":
				Voice.release_gap(get_instance_id())
	if _backstep_delay >= 0.0:
		_backstep_delay -= delta
		if _backstep_delay < 0.0 and state in ["recover", "fight"] and _opponent_valid():
			_backstep(_dir_to_opp(), 3.6)
	if opponent and is_instance_valid(opponent) and opponent.get("blocking") == true:
		_op_block_t += delta
	else:
		_op_block_t = 0.0
	if dazed and state != "stagger":
		dazed = false
	if state in ["fight", "recover", "block"]:
		_guard_change_t -= delta
		if _guard_change_t <= 0.0:
			_guard_change_t = randf_range(1.1, 2.6) / clampf(aggression, 0.8, 1.5)
			guard_dir = DIRS[randi() % DIRS.size()]
	if _poise_t <= 0.0:
		_poise = maxf(0.0, _poise - delta * 10.0)
	match state:
		"idle":
			pass
		"fight":
			_fight(delta)
		"windup":
			_face_opp()
			_has_goal = false
			# aldatma: usta dövüşçü hazırlığın ortasında yön değiştirir
			if not _feinted and not _bash and not _riposte and level >= (2 if arena else 4) and _st < windup_total * 0.55 and _st > 0.12:
				_feinted = true
				var fc := clampf(0.06 + (level - 1) * 0.04, 0.0, 0.35) if arena else clampf((level - 3) * 0.045, 0.0, 0.32)
				if randf() < fc:
					_feint()
			if _st <= 0.0:
				_strike()
		"recover", "stagger", "block":
			_has_goal = false
			_face_opp()
			if _st <= 0.0:
				if state == "stagger" and arena:
					_stagger_guard_t = 1.6
				state = "fight" if _opponent_valid() else "idle"
		"yielded":
			_has_goal = false
			_yield_t -= delta
			if _yield_t <= 0.0:
				state = "idle"
				hp = max_hp * 0.6
				if body:
					body.clear_wounds()
				idle_anim = "idle"
				oneshot("get_up", "idle")
		"dead":
			_has_goal = false

func _face_opp() -> void:
	if opponent and is_instance_valid(opponent):
		face(opponent.global_position)

func _dir_to_opp() -> Vector3:
	var to := opponent.global_position - global_position
	to.y = 0.0
	return to.normalized() if to.length() > 0.01 else -global_basis.z

## Geri sıçrama: rakipten uzaklaş (geri geri adım animasyonu).
func _backstep(dir: Vector3, force: float) -> void:
	velocity += -dir * force
	_backstep_t = 0.38
	state = "recover"
	_st = maxf(_st, 0.38)
	if body:
		body.play("fight_walk", 0.08, -1.9)

func _fight(delta: float) -> void:
	if not _opponent_valid():
		disengage()
		return
	var op := opponent.global_position
	var d := dist_to(op)
	_face_opp()
	_atk_cd -= delta * aggression * (1.35 if _rage_t > 0.0 else 1.0)
	_circle_t -= delta
	if _circle_t <= 0.0:
		_circle_t = randf_range(1.2, 3.0)
		_circle_dir = -_circle_dir if randf() < 0.6 else _circle_dir
	var to := (op - global_position)
	to.y = 0
	var dir := to.normalized()
	# rakip ağır saldırı hazırlıyorsa geri sıçra (seviyeyle artar)
	if _evade_cd <= 0.0 and d < reach + 0.9:
		var oa = opponent.get("_atk")
		if oa != null and String(oa) in ["charge", "heavy"]:
			_evade_cd = randf_range(1.4, 2.6)
			if randf() < clampf(0.1 + level * 0.035, 0.1, 0.5):
				_backstep(dir, 4.4)
				return
	# kalkanının arkasına saklanan rakibe kalkan darbesi: gardı açar
	if _op_block_t > 1.1 and _bash_cd <= 0.0 and d < reach + 0.3 and level >= 2:
		_begin_bash()
		return
	if d > 7.0:
		walk_to(op - dir * 1.6, true)
	elif d > reach + 0.2:
		walk_to(op - dir * 1.5, false)
		walk_speed = 2.3
	elif d < 1.1:
		walk_to(global_position - dir * 1.0, false)
	else:
		# etrafında dön
		var side := Vector3(-dir.z, 0, dir.x) * _circle_dir
		walk_to(global_position + side * 1.2, false)
		walk_speed = 1.2
		if _atk_cd <= 0.0:
			_begin_attack()

func _begin_attack() -> void:
	_has_goal = false
	_feinted = false
	_bash = false
	var prev := _atk_anim
	_atk_heavy = randf() < 0.22 + level * 0.01 and _combo_left <= 0
	var opts := ["attack", "slash", "sword_attack"]
	if prev in opts:
		opts.erase(prev) # seride aynı yerden iki kez vurma
	_atk_anim = "heavy" if _atk_heavy else opts[randi() % opts.size()]
	# oyuncunun ekranında darbenin geldiği taraf (rakibin sağı = oyuncunun solu)
	atk_dir = {"attack": "thrust", "slash": "right", "sword_attack": "left", "heavy": "top"}[_atk_anim]
	var length := body.anim_length(_atk_anim)
	var windup := (0.85 if _atk_heavy else 0.5) / clampf(aggression, 0.8, 1.4)
	if _riposte:
		windup *= 0.72 # karşı saldırı: kısa hazırlık
	windup_total = windup
	# vuruş anı animasyonun ~%45'i civarında: hızı buna göre ayarla
	var spd := clampf((length * 0.45) / windup, 0.6, 2.2)
	oneshot(_atk_anim, "combat_idle", spd)
	state = "windup"
	_st = windup
	if _atk_heavy and not Voice.is_speaking(self):
		if taunts and randf() < 0.45:
			Sfx.play_at("yell_" + vox, global_position + Vector3.UP * 1.6, 0.0, 40.0, 6.0, vox_pitch)
		else:
			Sfx.play_at("grunt", global_position + Vector3.UP * 1.6, -2.0, 18.0, 4.0, vox_pitch)

## Aldatma: hazırlık yarıda kesilir, başka yönden daha kısa bir hazırlıkla saldırır.
func _feint() -> void:
	var opts := ["attack", "slash", "sword_attack"]
	opts.erase(_atk_anim)
	_atk_heavy = false
	_atk_anim = opts[randi() % opts.size()]
	atk_dir = {"attack": "thrust", "slash": "right", "sword_attack": "left"}[_atk_anim]
	var windup := 0.42 / clampf(aggression, 0.8, 1.4)
	windup_total = windup
	var spd := clampf((body.anim_length(_atk_anim) * 0.45) / windup, 0.6, 2.2)
	oneshot(_atk_anim, "combat_idle", spd)
	_st = windup
	Sfx.play_at("dodge", global_position + Vector3.UP * 1.2, -8.0, 14.0)

## Kalkan darbesi: kısa hazırlık, ileri atılıp kalkanla iter. Savuşturulamaz, gardı açar.
func _begin_bash() -> void:
	_has_goal = false
	_bash = true
	_feinted = true
	_atk_heavy = true
	_atk_anim = "block"
	atk_dir = "bash"
	windup_total = 0.45
	state = "windup"
	_st = 0.45
	_bash_cd = randf_range(4.5, 8.0)
	_op_block_t = 0.0
	oneshot("block", "combat_idle", 0.8)
	Sfx.play_at("effort", global_position + Vector3.UP * 1.6, -2.0, 18.0, 4.0, vox_pitch)

## Vuruşa kalan süre (hazırlık yoksa -1).
func time_to_strike() -> float:
	return _st if state == "windup" else -1.0

func _strike() -> void:
	var dir_name := atk_dir
	atk_dir = ""
	state = "recover"
	_st = 0.55 if not _atk_heavy else 0.8
	_atk_cd = randf_range(0.7, 1.7) if arena else randf_range(1.2, 2.6)
	_riposte = false
	last_attack_dir = dir_name
	var fists := weapon_id == "fists"
	var bash := _bash
	_bash = false
	if bash:
		_st = 0.6
		if _opponent_valid():
			velocity += _dir_to_opp() * 5.0 # kalkanla ileri atıl
		Sfx.play_at("whoosh", global_position + Vector3.UP * 1.3, -4.0, 18.0)
	else:
		Sfx.play_at("swing_fist" if fists else ("swing_heavy" if _atk_heavy else "swing"), global_position + Vector3.UP * 1.3, -2.0, 20.0)
	if not _opponent_valid():
		return
	var op := opponent.global_position
	var to := op - global_position
	to.y = 0
	if to.length() > reach + (0.9 if bash else 0.5):
		return
	if (-global_basis.z).dot(to.normalized()) < 0.4:
		return
	var w := get_tree().current_scene
	var amount := dmg * (1.7 if _atk_heavy else 1.0) * randf_range(0.9, 1.1)
	if fists:
		amount *= 0.65
	if bash:
		amount = dmg * 0.4
	var res := ""
	if w and w.has_method("npc_hit_combatant"):
		res = w.npc_hit_combatant(self, opponent, amount, _atk_heavy, not nonlethal)
	elif opponent.has_method("take_hit"):
		res = opponent.take_hit(amount, global_position, _atk_heavy, display_name, not nonlethal)
	on_strike_result(res)
	if res == "hit":
		var ofrac := 1.0
		if opponent is Player:
			ofrac = float(Game.p["hp"]) / maxf(1.0, Game.max_hp())
		elif opponent.get("max_hp") != null and opponent.get("hp") != null:
			ofrac = float(opponent.get("hp")) / maxf(1.0, float(opponent.get("max_hp")))
		if ofrac < 0.3:
			taunt("player_low", 0.5)
		else:
			taunt("hit", 0.35)
	if bash or state != "recover":
		return
	# seri saldırı (kombo): usta dövüşçü ara vermeden başka yönden yeniden vurur
	var cmin := 2 if arena else 3
	var cch := clampf(0.14 + level * 0.035, 0.0, 0.5) if arena else clampf(0.08 + level * 0.03, 0.0, 0.42)
	if _combo_left <= 0 and not _atk_heavy and level >= cmin and randf() < cch:
		_combo_left = 1 + (1 if level >= (5 if arena else 7) and randf() < 0.4 else 0)
	if _combo_left > 0:
		_combo_left -= 1
		_st = 0.16
		_atk_cd = 0.0
	elif randf() < 0.25 + level * 0.02:
		_backstep_delay = 0.22 # vurup geri çekil

func on_strike_result(res: String) -> void:
	if res == "parried":
		state = "stagger"
		_st = 1.05 if arena else 1.3
		_combo_left = 0
		oneshot("hit_head", "combat_idle")
		taunt("parried", 0.4)
		if body and opponent is Node3D:
			var away := global_position - (opponent as Node3D).global_position
			body.flinch(away, "torso", 1.2)
	# ses ve efekt: yerel oyuncu ve NPC'ler kendi take_hit'lerinde çalar; uzak oyuncunun
	# take_hit'i başka cihazda çalıştığı için ev sahibinde burada çalınır
	if not (opponent is RemotePlayer):
		return
	var rp := opponent as RemotePlayer
	var at := rp.global_position + Vector3.UP * 1.3
	var n := global_position - rp.global_position
	n.y = 0.0
	n = n.normalized() if n.length() > 0.01 else Vector3.FORWARD
	if res == "parried":
		Sfx.play_at("parry", at, 0.0, 20.0)
		Fx.sparks(at + n * 0.4, n, 1.2)
	elif res == "blocked":
		var sk := Fx.shield_kind(String(rp.current_shield_id()))
		Sfx.play_at("punch" if sk == "arm" else ("clang" if sk == "metal" else "block"), at, -2.0, 20.0)
		Fx.surface_hit(sk, at + n * 0.45, n, 1.5 if _atk_heavy else 1.0)
	elif res == "hit":
		Sfx.play_at(_hit_sound(weapon_id), at, -2.0, 20.0)
		Fx.flesh(at + n * 0.15, -n, weapon_id, 1.5 if _atk_heavy else 1.0)
		if rp.body:
			rp.body.flinch(-n, "torso", 1.0)

## Silah türüne göre ete isabet sesi (kesici silahla saplamada delme sesi).
static func _hit_sound(wid: String, dir: String = "") -> String:
	match Fx.weapon_kind(wid):
		"fist":
			return "punch"
		"blade":
			return "stab" if dir in ["thrust", "master"] else "slash_flesh"
	return "flesh_hit"

## Yerel oyuncu dışındaki saldırılarda (NPC'ler arası, co-op'ta başka oyuncu) darbe efekti.
## Yerel oyuncunun vuruşunun efekti nişan noktasında oyuncunun kendisinde çıkar.
func _impact_fx(res: String, attacker: Node, heavy: bool, zone: String) -> void:
	if attacker is Player or body == null:
		return
	var from := (attacker as Node3D).global_position if attacker is Node3D else global_position - global_basis.z
	var n := from - global_position
	n.y = 0.0
	n = n.normalized() if n.length() > 0.01 else -global_basis.z
	var core := body.bone_world("Head" if zone == "head" else "UpperChest")
	if core == Vector3.INF:
		core = global_position + Vector3(0, 1.6 if zone == "head" else 1.3, 0)
	var pos := core + n * (0.1 if zone == "head" else 0.15)
	var wid: String = String(attacker.current_weapon_id()) if attacker and attacker.has_method("current_weapon_id") else "rudis"
	var st := 1.5 if heavy else 1.0
	if res == "blocked":
		var sp := pos
		if body._shield and is_instance_valid(body._shield) and body._shield.visible:
			sp = body._shield.global_position + n * 0.06
		Fx.surface_hit(Fx.shield_kind(shield_id), sp, n, st)
		body.flinch(-n, "torso", 0.35 * st)
	elif res in ["hit", "dead"]:
		var side := n.cross(Vector3.UP)
		Fx.flesh(pos, (-n + side * randf_range(-0.7, 0.7) + Vector3.UP * 0.15).normalized(), wid, st)
		body.flinch(-n, zone, st)
		if Fx.weapon_kind(wid) == "blade" and Fx.gore():
			body.add_wound(pos, 0.07 + 0.03 * st, -n)

## Bu NPC'ye bir saldırı geldi (ev sahibinde çalışır). Sonuç: hit/blocked/parried/dodged/dead
func take_hit(amount: float, from_pos: Vector3, heavy: bool, attacker_name: String = "", _lethal: bool = true, attacker: Node = null) -> String:
	if not is_alive():
		return "dodged"
	var to := from_pos - global_position
	to.y = 0
	var facing := (-global_basis.z).dot(to.normalized()) > 0.3
	# aksi halde boşta duran bir NPC'ye saldırılırsa savaşa girer
	if attacker and state == "idle" and attacker is Node3D:
		engage(attacker, false)
	var bc := block_chance * (0.5 if heavy else 1.0)
	if _guard_t > 0.0:
		bc = minf(0.85, bc * 2.0 + 0.15)
	# yönlü saldırı: gardın kapattığı yöne vurulursa çoğunlukla bloklanır, açık yöne nadiren
	var adir: String = String(attacker.get("last_attack_dir")) if attacker and attacker.get("last_attack_dir") != null else ""
	if adir == "bash":
		# kalkan darbesi: gard kırılır, sendeler (hasar az)
		hp -= amount
		_poise = 0.0
		_guard_t = 0.0
		_combo_left = 0
		state = "stagger"
		_st = 0.9
		oneshot("shield_break", "combat_idle", 1.2)
		velocity += -to.normalized() * 3.5
		if body:
			body.flinch(-to.normalized(), "torso", 1.4)
		if hp > 0.0 and hp <= max_hp * 0.25:
			dazed = true
			_st = 1.5
		_check_down(attacker_name)
		return "hit" if is_alive() else "dead"
	if adir == "master":
		bc = 0.0 # ustaca vuruş: savuşturmanın ardından gelen karşılık bloklanamaz
	elif adir != "":
		if adir == guard_dir:
			bc = minf(0.92, bc * 2.2 + 0.25)
		else:
			bc *= 0.3
		# vurulan taraf öğrenilir: bir dahaki sefere orayı kapatmaya meyleder
		if randf() < 0.45:
			guard_dir = adir
			_guard_change_t = randf_range(0.8, 1.8)
	var zone := "torso"
	if attacker and attacker.get("last_hit_zone") != null:
		zone = String(attacker.get("last_hit_zone"))
	elif attacker is Fighter and (attacker as Fighter)._atk_heavy and randf() < 0.4:
		zone = "head"
	var awid: String = String(attacker.current_weapon_id()) if attacker != null and attacker.has_method("current_weapon_id") else ""
	if facing and state in ["fight", "block"] and randf() < bc:
		state = "block"
		_st = 0.45
		oneshot("block", "combat_idle")
		var through := amount * (0.35 if heavy else 0.12)
		hp -= through
		_guard_t = 1.0
		var sk := Fx.shield_kind(shield_id)
		var bs := "punch" if sk == "arm" else ("clang" if sk == "metal" or (sk == "wood" and heavy and Fx.weapon_kind(awid) == "blade") else "block")
		Sfx.play_at(bs, global_position + Vector3.UP * 1.3, 0.0, 20.0)
		_impact_fx("blocked", attacker, heavy, "torso")
		# blok sonrası karşı saldırı fırsatı (arenada çoğu zaman hızlı bir karşılık)
		_atk_cd = minf(_atk_cd, randf_range(0.0, 0.4))
		if arena and randf() < 0.55:
			_atk_cd = 0.0
			_riposte = true
		taunt("block", 0.18)
		_check_down(attacker_name)
		return "blocked"
	hp -= amount
	var pg := amount * (2.0 if heavy else 1.0) * (1.6 if zone == "head" else 1.0)
	if _stagger_guard_t > 0.0 and not heavy:
		pg *= 0.3 # yeni kalktı: hafif darbelerle yeniden sendeletilemez
	_poise += pg
	_poise_t = 1.2
	_guard_t = 1.6
	if zone == "legs":
		_leg_t = 3.0
	var adir2: String = String(attacker.get("last_attack_dir")) if attacker and attacker.get("last_attack_dir") != null else ""
	var hs := _hit_sound(awid if awid != "" else "rudis", adir2)
	Sfx.play_at(hs, global_position + Vector3.UP * 1.3, 0.0, 20.0)
	if zone == "head" and Fx.weapon_kind(awid) != "blade":
		Sfx.play_at("bone", global_position + Vector3.UP * 1.6, -4.0, 18.0)
	if hp > 0.0 and _pain_cd <= 0.0 and (heavy or randf() < 0.75):
		# darbe konuşmayı keser; ardından acı sesi (kişiye özgü perdeyle)
		Voice.stop_node(self)
		_pain_cd = 0.45
		Sfx.play_at("pain", global_position + Vector3.UP * 1.6, -2.0, 26.0, 4.0, vox_pitch)
	_impact_fx("hit", attacker, heavy, zone)
	# hazırlık zırhı: ağır saldırının hazırlığı hafif darbeyle kesilmez; arenada her saldırı
	# hazırlığın yarısından sonra kesilmez (oyuncu bloklamayı ya da kaçmayı seçmeli)
	var armored: bool = state == "windup" and not heavy and (_atk_heavy or (arena and _st < windup_total * 0.6))
	if armored and _poise < poise_max * 1.5:
		pass
	elif heavy and arena and _stagger_guard_t > 0.0 and _poise < poise_max:
		# yeni kalkmışken ağır darbe: sendeler ama yere yığılmaz, hemen toparlanır
		velocity += -to.normalized() * 1.6
		oneshot("hit", "combat_idle", 1.3)
	elif heavy or _poise >= poise_max or state == "idle":
		_poise = 0.0
		state = "stagger"
		_st = (0.5 if heavy else 0.32) if arena else (0.6 if heavy else 0.4)
		_combo_left = 0
		_riposte = false
		oneshot("hit_head" if zone == "head" or randf() < 0.4 else "hit", "combat_idle")
		velocity += -to.normalized() * (3.0 if heavy else 1.2)
		if hp > 0.0 and hp <= max_hp * 0.25:
			# sersemledi: kısa bir süre savunmasız (infaz fırsatı)
			dazed = true
			_st = 1.5
			oneshot("hit_head", "combat_idle", 0.7)
	else:
		# sendelemeden darbeyi yer, çoğu zaman hemen karşılık verir
		velocity += -to.normalized() * 0.6
		if state == "fight" and randf() < (0.7 if arena else 0.5):
			_atk_cd = minf(_atk_cd, 0.15)
	if is_alive() and hp > 0.0:
		if not _low_taunted and hp < max_hp * 0.3:
			_low_taunted = true
			_taunt_cd = 0.0
			taunt("low", 0.8)
		elif heavy or zone == "head":
			taunt("hurt", 0.3)
	_check_down(attacker_name)
	return "hit" if is_alive() else "dead"

func _check_down(_by: String) -> void:
	if hp > 0.0:
		return
	hp = 0.0
	if nonlethal:
		state = "yielded"
		_yield_t = 6.0
		idle_anim = "idle"
		body.play("crouch_walk", 0.3, 0.0)
		say(Lines.COMRADE_YIELD[randi() % Lines.COMRADE_YIELD.size()], 3.0)
	else:
		state = "dead"
		oneshot("death", "")
		body._oneshot_return = ""
		collision_layer = 0
		Voice.stop_node(self)
		Voice.release_gap(get_instance_id())
		_taunt_pending = ""
		Sfx.play_at("death", global_position + Vector3.UP * 1.4, 0.0, 30.0, 4.0, vox_pitch)
		Sfx.play_at("body_fall", global_position, 0.0, 25.0)
		Fx.dust(global_position + Vector3(0, 0.05, 0), 1.5)
	if state == "dead":
		remove_from_group("damageable")
	defeated.emit(self)

## Rakibe laf at (arena). kind: start, unarmed, hit, hurt, block, parried, low, player_low,
## win, reply. `chance`: söyleme olasılığı. Sunucu konuşurken araya girmez: açılış ve cevap
## sözleri sunucu susunca söylenir, ötekiler atlanır.
func taunt(kind: String, chance: float = 1.0) -> void:
	if not taunts or puppet or not is_alive():
		return
	# açılış, cevap ve zafer sözleri beklemeye takılmaz; ötekiler arada bir söylenir
	var key_line := kind in ["start", "unarmed", "reply", "win"]
	if (_taunt_cd > 0.0 and not key_line) or randf() > chance:
		return
	if Voice.narrating() or Voice.is_speaking(self):
		if key_line:
			taunt_later(kind, 0.0)
		return
	_say_taunt(kind)

## Sözü seç ve söyle (bekleme denetimi yok); söylenen sözü döndürür.
func _say_taunt(kind: String) -> String:
	var arr: Array = {
		"start": Lines.TAUNT_START, "unarmed": Lines.TAUNT_UNARMED, "hit": Lines.TAUNT_HIT,
		"hurt": Lines.TAUNT_HURT, "block": Lines.TAUNT_BLOCK, "parried": Lines.TAUNT_PARRIED,
		"low": Lines.TAUNT_LOW, "player_low": Lines.TAUNT_PLAYER_LOW, "win": Lines.TAUNT_WIN,
		"reply": Lines.TAUNT_REPLY,
	}.get(kind, [])
	if arr.is_empty():
		return ""
	_taunt_cd = randf_range(6.0, 10.0)
	var line: String = arr[randi() % arr.size()]
	var dur := Voice.line_duration(voice, line)
	say(line, maxf(2.6, dur + 0.8), 40.0)
	_bubble.visible = false # arenada söz alt yazıda: baş üstü balonu tur sayacını kapatmasın
	# söz bitene dek sunucu ve öteki dövüşçüler araya girmesin
	Voice.release_gap(get_instance_id(), dur + 0.3)
	return line

func show_bubble(text: String, t: float, voiced: bool = true) -> void:
	super.show_bubble(text, t, voiced)
	if arena:
		_bubble.visible = false

## Sözü biraz sonra söyle: en az `delay` saniye bekler, sunucu konuşuyorsa susmasını bekler.
func taunt_later(kind: String, delay: float) -> void:
	if not taunts or puppet:
		return
	_taunt_pending = kind
	_taunt_pending_t = 12.0 + delay
	_taunt_delay = delay

## Oyuncu meydan okudu: biraz bekleyip cevap verir ve bir süre öfkeyle saldırır.
func provoked() -> void:
	if not taunts or not is_alive():
		return
	_rage_t = 7.0
	await get_tree().create_timer(randf_range(1.6, 2.4), false).timeout
	if is_instance_valid(self) and is_alive():
		_taunt_cd = 0.0
		taunt("reply")

func _update_anim(delta: float, hspeed: float) -> void:
	# dövüşte adı ekranın üstündeki rakip çubuğunda yazar; baş üstü yazısı görüşü kapatmasın
	if _name_tag and not sleeping:
		_name_tag.visible = not (state in ["fight", "windup", "recover", "block", "stagger"])
	if _backstep_t > 0.0 and state in ["recover", "fight"]:
		return # geri sıçrama animasyonu sürüyor
	if state in ["windup", "stagger", "block", "dead", "yielded"]:
		return
	if state in ["fight", "recover"]:
		if body.anim.is_playing() and body.current in ["attack", "slash", "sword_attack", "heavy", "hit", "hit_head", "block", "get_up"]:
			return
		if hspeed > 3.0:
			body.play("run", 0.2, hspeed / 5.5)
		elif hspeed > 0.25:
			body.play("fight_walk", 0.2, clampf(hspeed / 1.4, 0.7, 1.5))
		else:
			body.play("combat_idle", 0.25)
		return
	super._update_anim(delta, hspeed)

func net_state() -> Array:
	var s := super.net_state()
	s.append(state)
	s.append(weapon_id)
	s.append(shield_id)
	# yön yıldızı ve üst çubuk istemcide de doğru görünsün
	s.append(guard_dir)
	s.append(atk_dir)
	s.append(snappedf(time_to_strike(), 0.01))
	s.append(snappedf(windup_total, 0.01))
	s.append(level)
	s.append(snappedf(poise_frac(), 0.01))
	return s

## Kalan denge oranı (1 = dimdik, 0 = sendelemek üzere).
func poise_frac() -> float:
	if _net_poise >= 0.0:
		return _net_poise
	return clampf(1.0 - _poise / maxf(1.0, poise_max), 0.0, 1.0)

func apply_net_state(s: Array) -> void:
	super.apply_net_state(s)
	if s.size() > 6:
		var ns: String = s[6]
		if ns == "dead" and state != "dead":
			collision_layer = 0
			remove_from_group("damageable")
		state = ns
	if s.size() > 8 and (s[7] != weapon_id or s[8] != shield_id):
		arm(s[7], s[8])
	if s.size() > 14:
		guard_dir = s[9]
		atk_dir = s[10]
		_st = maxf(0.0, float(s[11]))
		windup_total = s[12]
		level = int(s[13])
		_net_poise = float(s[14])
