class_name Comrade
extends Fighter
## Okul arkadaşı gladyatör: günün saatine göre düzen (içtima sırası, palus, idman dövüşü, yemek,
## değirmen, sohbet, uyku). Oyuncuyla ya da birbirleriyle idman dövüşü yapabilir.

var idx := 0
var world: Node
var partner: Comrade
var routine := ""
var origin_text := ""
var _phase := ""
var _rt := 0.0
var _act_t := 0.0
var _spot := Vector3.ZERO
var _look := Vector3.ZERO
var _seat := Vector3.INF
var _arrived := false
var _horse := -1
var vs_player := false
var _spar_cd := 0.0
var _spar_time := 0.0
const AI_SPAR_MAX := 45.0

var _bump_t := 0.0

## Oyuncu bu arkadaşa vurabilir mi? Yalnızca onunla süren bir idman dövüşündeyken.
func hittable_by(attacker: Node) -> bool:
	return attacker != null and vs_player and opponent == attacker and state not in ["idle", "yielded", "dead"]

## İdman dışında vurulmaya çalışıldı: hasar yok, sadece tepki.
func friendly_bump(attacker: Node) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _bump_t < 4.0:
		return
	_bump_t = now
	if attacker is Node3D and not seated and not sleeping:
		face((attacker as Node3D).global_position)
	if not sleeping:
		say(["Hey! Dövüşmek istiyorsan önce idman teklif et.", "Dikkat et, kardeşim! İdmanda değiliz.", "Doktore görse ikimizi de kırbaçlatır. Kılıcını indir."][randi() % 3], 3.0)

func _ai(delta: float) -> void:
	if state != "idle":
		super._ai(delta)
		if state == "idle" and vs_player:
			vs_player = false
		# arkadaşlar arası idman sınırlı sürer; evre değişince biter
		if not vs_player and opponent is Comrade and state in ["fight", "windup", "recover", "stagger", "block"]:
			_spar_time += delta
			if _spar_time > AI_SPAR_MAX or Game.phase() != _phase:
				var o: Comrade = opponent
				disengage()
				if is_instance_valid(o) and o.opponent == self:
					o.disengage()
				if _player_near(14.0):
					say(["Yeter bugünlük!", "İyi idmandı, kardeşim.", "Nefeslenelim biraz."][randi() % 3], 2.5)
		return
	_spar_time = 0.0
	hp = minf(max_hp, hp + delta * (3.0 if sleeping else 0.8))
	_spar_cd = maxf(0.0, _spar_cd - delta)
	var ph := Game.phase()
	_rt -= delta
	if ph != _phase or _rt <= 0.0:
		_phase = ph
		_choose_routine(ph)
	_do_routine(delta)
	_maybe_greet(delta)

## Oyuncu yanından geçerken duruma göre bir söz: sabah/akşam selamı, yaralıysa uyarı, arenadan
## döndüyse tebrik ya da teselli. Kimse sürekli konuşmasın diye kişi ve genel bekleme süresi var.
static var _greet_last := -100.0
var _greet_cd := 20.0
func _maybe_greet(delta: float) -> void:
	_greet_cd -= delta
	if _greet_cd > 0.0 or sleeping or is_moving() or state != "idle" or has_meta("in_convo"):
		return
	if routine not in ["chat", "eat", "rest", "line", "horses", "mill"]:
		return
	var pl := _local_player()
	if pl == null or pl.global_position.distance_to(global_position) > 3.2:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _greet_last < 25.0 or Voice.is_speaking(self):
		return
	_greet_cd = randf_range(150.0, 260.0)
	_greet_last = now
	var hpf := float(Game.p.get("hp", 100.0)) / maxf(1.0, Game.max_hp())
	var wins := int(Game.p.get("wins", 0))
	var h := Game.hour()
	var arr: Array = Lines.COMRADE_GREET_MORNING if h < 11.0 else (Lines.COMRADE_GREET_DAY if h < 17.5 else Lines.COMRADE_GREET_EVENING)
	if hpf < 0.4:
		arr = Lines.COMRADE_PLAYER_HURT
	elif wins > 0 and randf() < 0.4:
		arr = Lines.COMRADE_PLAYER_WIN
	elif int(Game.p.get("losses", 0)) > wins and randf() < 0.4:
		arr = Lines.COMRADE_PLAYER_LOST
	if not seated:
		face(pl.global_position)
	say(arr[randi() % arr.size()], 3.5, 8.0)

## Okul arkadaşının söyleyebileceği rastgele bir satır (başkasının geçmişini anlatanlar hariç).
func own_line() -> String:
	var opts: Array = []
	for l: String in Lines.COMRADE_LINES:
		if String(Lines.COMRADE_LINE_OWNER.get(l, display_name)) == display_name:
			opts.append(l)
	return opts[randi() % opts.size()]

func _choose_routine(ph: String) -> void:
	_rt = randf_range(40.0, 70.0)
	if sleeping:
		if ph in ["night", "dawn"]:
			_rt = 30.0
			return
		get_up(world.comrade_spot(self, "sleep")["pos"])
		if _player_near(10.0):
			say(["Yine mi sabah oldu...", "Ahh, sırtım...", "Kalk, kardeşim, Doktore bekletmez."][randi() % 3], 3.0)
	_arrived = false
	idle_anim = "idle"
	if body:
		body.stow_gear(false)
	var w = world
	var r := ""
	match ph:
		"night", "dawn":
			r = "sleep"
		"rollcall":
			r = "line"
		"training":
			r = ["spar", "spar", "palus", "stone", "run"][idx % 5]
		"meal", "supper":
			r = "eat"
		"work":
			r = ["mill", "horses", "chat", "chat", "palus"][idx % 5]
		"free":
			r = ["chat", "chat", "rest", "spar", "rest"][idx % 5]
	# iş ve serbest vakitte ara sıra tuvalete (kısa sürer)
	if ph in ["work", "free"] and routine != "latrine" and randf() < 0.15:
		r = "latrine"
		_rt = randf_range(18.0, 28.0)
	routine = r
	var pts: Dictionary = w.comrade_spot(self, r)
	_spot = pts.get("pos", global_position)
	_look = pts.get("look", _spot + Vector3(0, 0, -1))
	_seat = pts.get("seat", Vector3.INF)
	_horse = int(pts.get("horse", -1))
	walk_to(_spot, global_position.distance_to(_spot) > 15.0)

func _do_routine(delta: float) -> void:
	if is_moving():
		return
	if not _arrived:
		_arrived = true
		face(_look)
		match routine:
			"sleep":
				var bp: Dictionary = world.bed_pose(idx) if world.has_method("bed_pose") else {}
				if bp.is_empty():
					body.play("sit", 0.4)
					idle_anim = "sit"
				else:
					lie_down(bp["feet"], bp["head_dir"])
			"eat", "rest", "latrine":
				var anim: String = {"eat": "eat", "rest": "sit", "latrine": "toilet"}[routine]
				if _seat != Vector3.INF:
					sit_on(_seat, _look, _spot, anim)
				else:
					body.play(anim if body.has_anim(anim) else "sit", 0.4)
					idle_anim = anim if body.has_anim(anim) else "sit"
				if body:
					body.stow_gear(true) # oturunca kalkan ve kılıç bir kenara
				if routine == "eat" and body:
					# kâse sol elde (dik durur), kaşık sağ yumrukta
					body.hold_prop("Left", Gear.bowl(), Vector3.ZERO, Vector3(0, 0, 0.03), true)
					body.hold_prop("Right", Gear.spoon(), Vector3(0, 0, -PI * 0.5))
			"horses":
				if body:
					body.stow_gear(true)
					# fırça avucun altında: kıllar ata dönük, uzun kenarı parmaklar boyunca
					body.hold_prop("Right", Gear.brush(), Vector3(-PI * 0.5, 0, 0), Vector3(0, -0.03, -0.02))
					if body.has_anim("groom"):
						idle_anim = "groom"
						body.play("groom", 0.4)
				_calm_horse(8.0)
			"chat":
				body.play("talk", 0.4)
				idle_anim = "talk"
			"line":
				face_yaw(0.0) # kuzeye, Doktore'ye bak
				idle_anim = "idle"
			_:
				idle_anim = "combat_idle" if routine in ["spar", "palus", "stone"] else "idle"
	_act_t -= delta
	match routine:
		"sleep":
			if sleeping and _act_t <= 0.0:
				_act_t = randf_range(7.0, 14.0)
				if _player_near(6.0):
					show_bubble(["Zzz...", "Zzz... hrr...", "...mmh... Brennus... sus...", "Zzz..."][randi() % 4], 2.5)
			if _act_t <= 0.0:
				_act_t = randf_range(1.0, 1.8)
				var a: String = ["attack", "slash", "sword_attack"][randi() % 3]
				oneshot(a, "combat_idle", 1.3)
				get_tree().create_timer(0.45).timeout.connect(func():
					Sfx.play_at("wood_hit", _look + Vector3.UP * 1.2, -4.0, 22.0))
		"stone":
			if _act_t <= 0.0:
				_act_t = randf_range(3.0, 4.5)
				oneshot("heavy", "combat_idle", 0.8)
		"run":
			if _act_t <= 0.0:
				_act_t = 1.0
				var lap: Array = world.run_lap
				var nxt: Vector3 = lap[randi() % lap.size()]
				walk_to(nxt, true)
		"mill", "horses":
			if _act_t <= 0.0:
				_act_t = randf_range(2.5, 4.0)
				if routine == "mill":
					var ang := randf() * TAU
					walk_to(_look + Vector3(cos(ang), 0, sin(ang)) * 2.2)
				else:
					oneshot("talk", "idle")
		"chat":
			if _act_t <= 0.0:
				_act_t = randf_range(6.0, 12.0)
				# büyük diyaloğun ortasındayken kendi kendine konuşmaz
				if randf() < 0.35 and _player_near(12.0) and not has_meta("in_convo") and not Voice.is_speaking(self):
					show_bubble(own_line(), 4.0)
		"spar":
			if partner and is_instance_valid(partner) and partner.routine == "spar" and partner.state == "idle" and _spar_cd <= 0.0 and partner._spar_cd <= 0.0 and idx < partner.idx and not partner.is_moving():
				if dist_to(partner.global_position) < 5.0:
					engage(partner, false)
					partner.engage(self, false)
					_spar_cd = 20.0
					partner._spar_cd = 20.0

func engage(target: Node3D, lethal: bool = false) -> void:
	if sleeping:
		get_up(world.comrade_spot(self, "sleep")["pos"])
	if body:
		body.stow_gear(false)
	super.engage(target, lethal)

## Tımarladığı at sakin dursun (başını yemliğe eğip uzaklaşmasın).
func _calm_horse(sec: float) -> void:
	if _horse < 0 or world == null or not ("horses" in world):
		return
	var hs: Array = world.horses
	if _horse < hs.size() and is_instance_valid(hs[_horse]):
		hs[_horse].calm(sec)

func _player_near(r: float) -> bool:
	var pl := _local_player()
	return pl != null and pl.global_position.distance_to(global_position) < r

## Dövüş bitince ya da pes edince rutine dön.
func disengage() -> void:
	super.disengage()
	if weapon_id != "rudis" or shield_id != "wicker":
		arm("rudis", "wicker")
	_rt = 0.0
	vs_player = false
