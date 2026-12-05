class_name Actor
extends CharacterBody3D
## NPC temeli: animasyonlu beden, yürüme/dönme, isim etiketi, konuşma balonu, ağ eşitleme.
## Co-op'ta NPC'leri ev sahibi yönetir; istemcilerde `puppet = true` olur ve durum ağdan gelir.

signal arrived

const GRAVITY := 13.0

var body: Humanoid
var display_name := ""
var role := ""
var net_name := ""
var puppet := false
var team := "neutral"
var hp := 100.0
var max_hp := 100.0
var hit_radius := 0.4
var walk_speed := 1.5
var run_speed := 4.2
var speed_mul := 1.0 # bacağından yaralanınca topallar
var idle_anim := "idle"
var talk_point: Interactable
var sleeping := false
## Sırada/taburede oturuyor (yürüme ve çarpışma kapalı; kalkınca _stand_pos'a döner).
var seated := false
var _stand_pos := Vector3.ZERO
var voice := ""
var _body_shape: CollisionShape3D

var _goal := Vector3.ZERO
var _has_goal := false
var _running := false
var _face_yaw := NAN
var _stuck_t := 0.0
var _stuck_total := 0.0
var _path := PackedVector3Array()
var _path_i := 0
var _path_pending := false
var _goal_dist0 := 0.0
var _last_pos := Vector3.ZERO
var _sidestep := Vector3.ZERO
var _sidestep_t := 0.0
var _anim_lock := 0.0
var _locked_anim := ""
var _name_tag: Label3D
var _bubble: Label3D
var _bubble_t := 0.0
# ağ
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _net_anim := ""
var _net_has := false
var _net_applied := ""
var _anim_seq := 0

func setup_actor(model_id: String, dname: String, tint: Color = Color.WHITE, height_mul: float = 1.0) -> void:
	display_name = dname
	voice = Voice.voice_for_name(dname)
	collision_layer = 2
	collision_mask = 1 | 2
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.875
	add_child(cs)
	_body_shape = cs
	body = Humanoid.new()
	add_child(body)
	body.setup(model_id, tint, height_mul)
	if dname != "":
		_name_tag = Label3D.new()
		_name_tag.text = dname
		_name_tag.font = UIK.title_font()
		_name_tag.font_size = 40
		_name_tag.pixel_size = 0.004
		_name_tag.outline_size = 10
		_name_tag.modulate = Color(1, 0.9, 0.7)
		_name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_name_tag.position.y = 2.15 * height_mul
		_name_tag.visibility_range_end = 9.0
		_name_tag.no_depth_test = false
		add_child(_name_tag)
	_bubble = Label3D.new()
	_bubble.font = UIK.body_font()
	_bubble.font_size = 34
	_bubble.pixel_size = 0.0035
	_bubble.outline_size = 10
	_bubble.outline_modulate = Color(0, 0, 0, 0.85)
	_bubble.modulate = Color(1, 1, 0.95)
	_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble.width = 600
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.position.y = 2.45 * height_mul
	_bubble.visibility_range_end = 16.0
	# konuşma balonu duvar/çatı içine gömülmesin: her zaman üstte çizilir
	_bubble.no_depth_test = true
	_bubble.render_priority = 10
	_bubble.outline_render_priority = 9
	_bubble.visible = false
	add_child(_bubble)
	_last_pos = global_position if is_inside_tree() else position

## Yatağa uzan: ayak ucu `feet` noktasında, baş `head_dir` yönünde.
func lie_down(feet: Vector3, head_dir: Vector3) -> void:
	sleeping = true
	_has_goal = false
	velocity = Vector3.ZERO
	if _body_shape:
		_body_shape.disabled = true
	global_position = feet
	rotation.y = atan2(head_dir.x, head_dir.z)
	_face_yaw = rotation.y
	if body:
		body.play("sleep")
	if _name_tag:
		_name_tag.visible = false

## Uyan ve yatağın yanına kalk.
func get_up(stand_pos: Vector3) -> void:
	if not sleeping:
		return
	sleeping = false
	global_position = stand_pos
	if _body_shape:
		_body_shape.disabled = false
	if body:
		body.play(idle_anim if not AnimLib.SEATED.has(idle_anim) else "idle", 0.3)
	if _name_tag:
		_name_tag.visible = true

## Sıraya otur: kalça `seat` noktasına (oturak yüzeyi) gelir, yüz `look` noktasına döner.
## Kalkınca `stand_pos`a çıkar.
func sit_on(seat: Vector3, look: Vector3, stand_pos: Vector3, sit_anim: String = "sit") -> void:
	if body and not body.has_anim(sit_anim):
		sit_anim = "sit"
	seated = true
	_stand_pos = stand_pos
	_has_goal = false
	_path = PackedVector3Array()
	velocity = Vector3.ZERO
	if _body_shape:
		_body_shape.disabled = true
	var d := look - seat
	if Vector2(d.x, d.z).length() > 0.01:
		rotation.y = atan2(-d.x, -d.z)
	_face_yaw = rotation.y
	idle_anim = sit_anim
	var off := Vector3(-0.2, 0.63, 0.4) # tiro ölçüsünde yaklaşık değer
	if body:
		body.set_foot_fix(false)
		var o := body.live_bone_pos(sit_anim, "Hips", 0.5)
		if o == Vector3.INF:
			o = body.pose_bone_pos(sit_anim, "Hips", 0.5)
		if o != Vector3.INF:
			off = body.transform * o
		body.current = ""
		body.play(sit_anim, 0.0)
	# kalça kemiği oturak yüzeyinin ~14 cm üstünde
	var w := global_transform.basis * off
	global_position = Vector3(seat.x - w.x, seat.y + 0.14 - off.y, seat.z - w.z)

## Oturduğu yerden kalk.
func stand_up() -> void:
	if not seated:
		return
	seated = false
	global_position = _stand_pos + Vector3(0, 0.05, 0)
	velocity = Vector3.ZERO
	if _body_shape:
		_body_shape.disabled = false
	if AnimLib.SEATED.has(idle_anim):
		idle_anim = "idle"
	if body:
		body.set_foot_fix(true)
		body.play("idle", 0.3)

## Etkileşim (konuşma) noktası ekle.
func add_talk(prompt: String, cb: Callable) -> Interactable:
	talk_point = Interactable.make(self, Vector3(0, 1.2, 0), prompt, cb, 2.6)
	return talk_point

## Varsayılan: dövüşmeyen NPC'ler hasar almaz.
func take_hit(_amount: float, _from_pos: Vector3, _heavy: bool, _attacker_name: String = "", _lethal: bool = true, _attacker: Node = null) -> String:
	return ""

func is_alive() -> bool:
	return true

func walk_to(pos: Vector3, run: bool = false) -> void:
	if seated:
		stand_up()
	var same := _has_goal and _goal.distance_to(pos) < 0.6
	_goal = pos
	_has_goal = true
	_running = run
	_stuck_t = 0.0
	if same and (not _path.is_empty() or _path_pending):
		return
	_stuck_total = 0.0
	_goal_dist0 = dist_to(pos)
	_path = PackedVector3Array()
	_path_i = 0
	# kısa mesafede (dövüş vb.) düz yürü; uzakta gezinme ağıyla yol bul
	_path_pending = _goal_dist0 > 2.5

func _compute_path() -> void:
	var w := get_tree().current_scene
	if w == null or not bool(w.get("nav_ready")):
		return # ağ hazır değil: düz yürü, sonra yeniden dene
	_path_pending = false
	var map := get_world_3d().navigation_map
	_path = NavigationServer3D.map_get_path(map, global_position, _goal, true)
	_path_i = 1 if _path.size() > 1 else 0

func stop() -> void:
	_has_goal = false
	_path = PackedVector3Array()

func is_moving() -> bool:
	return _has_goal

func face(pos: Vector3) -> void:
	var to := pos - global_position
	if Vector2(to.x, to.z).length() > 0.05:
		_face_yaw = atan2(-to.x, -to.z)

func face_yaw(y: float) -> void:
	_face_yaw = y

func dist_to(pos: Vector3) -> float:
	return Vector2(pos.x - global_position.x, pos.z - global_position.z).length()

## Tek seferlik/kilitli animasyon (ör. konuşma, selam) — süre boyunca hareket animasyonu ezilmez.
func act(anim: String, duration: float = -1.0, loop: bool = false) -> void:
	if body == null:
		return
	if duration < 0.0:
		duration = body.anim_length(anim)
	_anim_lock = duration
	_locked_anim = anim
	if loop:
		body.play(anim, 0.2)
	else:
		oneshot(anim, idle_anim)

## Tek seferlik animasyon (ağda da tekrar oynatılabilsin diye sıra numaralı).
func oneshot(anim: String, ret: String = "", speed: float = 1.0) -> void:
	if body == null:
		return
	_anim_seq += 1
	body.play_once(anim, ret if ret != "" else idle_anim, 0.12, speed)

func say(text: String, t: float = 4.0, subtitle_range: float = 9.0) -> void:
	_bubble.text = text
	_bubble.visible = true
	_bubble_t = t
	Voice.speak(voice, text, self, 1.0 if subtitle_range > 15.0 else 0.0)
	var pl := _local_player()
	if pl and pl.global_position.distance_to(global_position) < subtitle_range:
		Game.say(display_name, text, t, false)
	if Net.online and Net.is_host() and not puppet:
		var w := get_tree().current_scene
		if w and w.has_method("npc_said"):
			w.npc_said(self, text, t)

func show_bubble(text: String, t: float, voiced: bool = true) -> void:
	_bubble.text = text
	_bubble.visible = true
	_bubble_t = t
	if voiced:
		Voice.speak(voice, text, self)

func _local_player() -> Node3D:
	var arr := get_tree().get_nodes_in_group("local_player")
	return arr[0] if not arr.is_empty() else null

func _physics_process(delta: float) -> void:
	if _bubble_t > 0.0:
		_bubble_t -= delta
		if _bubble_t <= 0.0:
			_bubble.visible = false
	if puppet:
		_puppet_update(delta)
		return
	_ai(delta)
	if sleeping or seated:
		return
	_locomotion(delta)

## Alt sınıflar davranışını burada yazar (yalnız ev sahibinde çalışır).
func _ai(_delta: float) -> void:
	pass

func _locomotion(delta: float) -> void:
	var hv := Vector3.ZERO
	if _has_goal:
		if _path_pending:
			_compute_path()
		var target := _goal
		while _path_i < _path.size():
			var wp := _path[_path_i]
			if Vector2(wp.x - global_position.x, wp.z - global_position.z).length() < 0.45:
				_path_i += 1
			else:
				target = wp
				break
		var to := target - global_position
		to.y = 0
		var d := to.length()
		var gd := dist_to(_goal)
		if gd < 0.35:
			_has_goal = false
			_path = PackedVector3Array()
			arrived.emit()
		else:
			if d < 0.05:
				to = _goal - global_position
				to.y = 0
				d = maxf(to.length(), 0.01)
			var spd := (run_speed if _running else walk_speed) * speed_mul
			var dir := to / d
			if _sidestep_t > 0.0:
				_sidestep_t -= delta
				dir = (dir + _sidestep).normalized()
			hv = dir * spd * clampf(gd * 2.0, 0.3, 1.0)
			_face_yaw = atan2(-dir.x, -dir.z)
			# takılma kontrolü: yana kaç → yolu yeniden hesapla → son çare ışınlan
			_stuck_t += delta
			if _stuck_t > 0.8:
				var moved := Vector2(global_position.x - _last_pos.x, global_position.z - _last_pos.z).length()
				if moved < spd * 0.25:
					_stuck_total += _stuck_t
					var side := Vector3(-dir.z, 0, dir.x) * (1.0 if randf() < 0.5 else -1.0)
					_sidestep = side * 1.4
					_sidestep_t = 0.9
					if _stuck_total > 2.5 and _path.is_empty() == false:
						_path_pending = true
					if _stuck_total > 6.0 and _goal_dist0 > 1.5:
						_unstick()
				else:
					_stuck_total = maxf(0.0, _stuck_total - 0.8)
				_stuck_t = 0.0
				_last_pos = global_position
	velocity.x = lerpf(velocity.x, hv.x, minf(1.0, delta * 8.0))
	velocity.z = lerpf(velocity.z, hv.z, minf(1.0, delta * 8.0))
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.5
	move_and_slide()
	if not is_nan(_face_yaw):
		rotation.y = lerp_angle(rotation.y, _face_yaw, minf(1.0, delta * 7.0))
	var hs := Vector2(velocity.x, velocity.z).length()
	_update_anim(delta, hs)
	_footsteps(delta, hs)

## Yürüyen NPC'nin ayak sesleri: yalnız dinleyiciye yakınsa, zemine göre.
var _step_acc := 0.0
func _footsteps(delta: float, hs: float) -> void:
	if hs < 0.45 or not is_on_floor():
		_step_acc = 0.0
		return
	_step_acc += hs * delta
	if _step_acc < 0.72 + hs * 0.08:
		return
	_step_acc = 0.0
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(global_position) > 225.0:
		return
	var w := get_tree().current_scene as WorldBase
	if w == null:
		return
	Sfx.play_at(w.step_sound(global_position), global_position + Vector3(0, 0.1, 0), -9.0 + minf(hs, 5.0) * 1.2, 18.0, 2.5)

## Uzun süre takılan NPC: oyuncu yakından bakmıyorsa hedefe (ya da yoldaki sonraki noktaya) ışınlanır.
func _unstick() -> void:
	var pl := _local_player()
	var dest := _goal
	if _path_i < _path.size() - 1:
		dest = _path[mini(_path_i + 1, _path.size() - 1)]
	if pl and pl.global_position.distance_to(global_position) < 6.0 and pl.global_position.distance_to(dest) < 6.0 and _stuck_total < 12.0:
		return
	global_position = dest + Vector3(0, 0.05, 0)
	velocity = Vector3.ZERO
	_stuck_total = 0.0
	_path_pending = true

func _update_anim(delta: float, hspeed: float) -> void:
	if body == null:
		return
	if _anim_lock > 0.0:
		_anim_lock -= delta
		if hspeed < 0.5:
			return
		_anim_lock = 0.0
	if hspeed > 3.0:
		body.play("run", 0.2, hspeed / 5.5)
	elif hspeed > 0.3:
		body.play(_walk_anim(), 0.25, clampf(hspeed / 1.4, 0.6, 1.6))
	else:
		body.play(idle_anim, 0.3)

func _walk_anim() -> String:
	return "walk"

# ------------------------------------------------------------------ ağ
func net_state() -> Array:
	var a := (body.current + "|" + str(_anim_seq)) if body else ""
	return [snappedf(global_position.x, 0.01), snappedf(global_position.y, 0.01), snappedf(global_position.z, 0.01), snappedf(rotation.y, 0.01), a, snappedf(hp, 0.1)]

func apply_net_state(s: Array) -> void:
	_net_pos = Vector3(s[0], s[1], s[2])
	_net_yaw = s[3]
	_net_anim = s[4]
	hp = s[5]
	if not _net_has:
		_net_has = true
		global_position = _net_pos
		rotation.y = _net_yaw

func _puppet_update(delta: float) -> void:
	if not _net_has:
		return
	global_position = global_position.lerp(_net_pos, minf(1.0, delta * 10.0))
	rotation.y = lerp_angle(rotation.y, _net_yaw, minf(1.0, delta * 10.0))
	if body and _net_anim != "" and _net_anim != _net_applied:
		_net_applied = _net_anim
		var an := _net_anim.get_slice("|", 0)
		if an in AnimLib.LOOPS:
			body.play(an, 0.2)
		elif an != "":
			body.play_once(an, idle_anim)
