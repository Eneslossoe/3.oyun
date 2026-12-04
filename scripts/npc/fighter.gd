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
			if _st <= 0.0:
				_strike()
		"recover", "stagger", "block":
			_has_goal = false
			_face_opp()
			if _st <= 0.0:
				state = "fight" if _opponent_valid() else "idle"
		"yielded":
			_has_goal = false
			_yield_t -= delta
			if _yield_t <= 0.0:
				state = "idle"
				hp = max_hp * 0.6
				idle_anim = "idle"
				oneshot("get_up", "idle")
		"dead":
			_has_goal = false

func _face_opp() -> void:
	if opponent and is_instance_valid(opponent):
		face(opponent.global_position)

func _fight(delta: float) -> void:
	if not _opponent_valid():
		disengage()
		return
	var op := opponent.global_position
	var d := dist_to(op)
	_face_opp()
	_atk_cd -= delta * aggression
	_circle_t -= delta
	if _circle_t <= 0.0:
		_circle_t = randf_range(1.2, 3.0)
		_circle_dir = -_circle_dir if randf() < 0.6 else _circle_dir
	var to := (op - global_position)
	to.y = 0
	var dir := to.normalized()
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
	_atk_heavy = randf() < 0.22 + level * 0.01
	var opts := ["attack", "slash", "sword_attack"]
	_atk_anim = "heavy" if _atk_heavy else opts[randi() % opts.size()]
	# oyuncunun ekranında darbenin geldiği taraf (rakibin sağı = oyuncunun solu)
	atk_dir = {"attack": "thrust", "slash": "right", "sword_attack": "left", "heavy": "top"}[_atk_anim]
	var length := body.anim_length(_atk_anim)
	var windup := (0.85 if _atk_heavy else 0.5) / clampf(aggression, 0.8, 1.4)
	windup_total = windup
	# vuruş anı animasyonun ~%45'i civarında: hızı buna göre ayarla
	var spd := clampf((length * 0.45) / windup, 0.6, 2.2)
	oneshot(_atk_anim, "combat_idle", spd)
	state = "windup"
	_st = windup
	if _atk_heavy:
		Sfx.play_at("grunt", global_position + Vector3.UP * 1.6, -2.0, 18.0)

## Vuruşa kalan süre (hazırlık yoksa -1).
func time_to_strike() -> float:
	return _st if state == "windup" else -1.0

func _strike() -> void:
	atk_dir = ""
	state = "recover"
	_st = 0.55 if not _atk_heavy else 0.8
	_atk_cd = randf_range(1.2, 2.6)
	var fists := weapon_id == "fists"
	Sfx.play_at("swing_fist" if fists else ("swing_heavy" if _atk_heavy else "swing"), global_position + Vector3.UP * 1.3, -2.0, 20.0)
	if not _opponent_valid():
		return
	var op := opponent.global_position
	var to := op - global_position
	to.y = 0
	if to.length() > reach + 0.5:
		return
	if (-global_basis.z).dot(to.normalized()) < 0.4:
		return
	var w := get_tree().current_scene
	var amount := dmg * (1.7 if _atk_heavy else 1.0) * randf_range(0.9, 1.1)
	if fists:
		amount *= 0.65
	var res := ""
	if w and w.has_method("npc_hit_combatant"):
		res = w.npc_hit_combatant(self, opponent, amount, _atk_heavy, not nonlethal)
	elif opponent.has_method("take_hit"):
		res = opponent.take_hit(amount, global_position, _atk_heavy, display_name, not nonlethal)
	on_strike_result(res)

func on_strike_result(res: String) -> void:
	if res == "parried":
		state = "stagger"
		_st = 1.3
		oneshot("hit_head", "combat_idle")
		Sfx.play_at("parry", global_position + Vector3.UP * 1.3, 0.0, 20.0)
	elif res == "blocked":
		Sfx.play_at("block", global_position + Vector3.UP * 1.3, -2.0, 20.0)
	elif res == "hit":
		Sfx.play_at("punch" if weapon_id == "fists" else "flesh_hit", global_position + Vector3.UP * 1.3, -2.0, 20.0)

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
	if facing and state in ["fight", "block"] and randf() < bc:
		state = "block"
		_st = 0.45
		oneshot("block", "combat_idle")
		var through := amount * (0.35 if heavy else 0.12)
		hp -= through
		_guard_t = 1.0
		Sfx.play_at("punch" if shield_id == "none" else "block", global_position + Vector3.UP * 1.3, 0.0, 20.0)
		# blok sonrası karşı saldırı fırsatı
		_atk_cd = minf(_atk_cd, randf_range(0.0, 0.4))
		_check_down(attacker_name)
		return "blocked"
	hp -= amount
	_poise += amount * (2.0 if heavy else 1.0)
	_poise_t = 1.2
	_guard_t = 1.6
	var punched: bool = attacker != null and attacker.has_method("current_weapon_id") and attacker.current_weapon_id() == "fists"
	Sfx.play_at("punch" if punched else "flesh_hit", global_position + Vector3.UP * 1.3, 0.0, 20.0)
	if state == "windup" and not heavy and _atk_heavy:
		pass # ağır saldırı zırhı: kesilmez
	elif heavy or _poise >= poise_max or state == "idle":
		_poise = 0.0
		state = "stagger"
		_st = 0.6 if heavy else 0.4
		oneshot("hit" if randf() < 0.6 else "hit_head", "combat_idle")
		velocity += -to.normalized() * (3.0 if heavy else 1.2)
	else:
		# sendelemeden darbeyi yer, çoğu zaman hemen karşılık verir
		velocity += -to.normalized() * 0.6
		if state == "fight" and randf() < 0.5:
			_atk_cd = minf(_atk_cd, 0.15)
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
		Sfx.play_at("fall", global_position, 0.0, 25.0)
	if state == "dead":
		remove_from_group("damageable")
	defeated.emit(self)

func _update_anim(delta: float, hspeed: float) -> void:
	# dövüşte adı ekranın üstündeki rakip çubuğunda yazar; baş üstü yazısı görüşü kapatmasın
	if _name_tag and not sleeping:
		_name_tag.visible = not (state in ["fight", "windup", "recover", "block", "stagger"])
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
