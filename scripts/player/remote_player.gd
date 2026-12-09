class_name RemotePlayer
extends CharacterBody3D
## Co-op'taki diğer oyuncunun görüntüsü. Konum/animasyon ağdan gelir ve yumuşatılır.

var peer_id := 0
var display_name := ""
var team := "player"
var hit_radius := 0.4
var body: Humanoid
var hp_frac := 1.0
var blocking := false
var anim_state := "idle"
var _gear_key := ""
var _target_pos := Vector3.ZERO
var _target_yaw := 0.0
var _has := false
var _tag: Label3D
var _last_anim := ""

func _ready() -> void:
	add_to_group("combatant")
	add_to_group("damageable")
	add_to_group("remote_player")
	collision_layer = 2
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.78
	cs.shape = cap
	cs.position.y = 0.89
	add_child(cs)
	_tag = Label3D.new()
	_tag.font = UIK.title_font()
	_tag.font_size = 40
	_tag.pixel_size = 0.004
	_tag.outline_size = 10
	_tag.modulate = Color(0.6, 0.9, 1.0)
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.position.y = 2.2
	add_child(_tag)
	refresh_info()

func refresh_info() -> void:
	var info: Dictionary = Net.players.get(peer_id, {})
	display_name = str(info.get("name", "Gladyatör"))
	_tag.text = "%s (Sv.%d)" % [display_name, int(info.get("level", 1))]
	var key := str([info.get("armor", "rags"), info.get("weapon", "fists"), info.get("shield", "none"), info.get("class", ""),
		info.get("finish", ""), info.get("paint", ""), info.get("costume", "")])
	if key == _gear_key:
		return
	_gear_key = key
	if body:
		body.queue_free()
	body = Humanoid.new()
	add_child(body)
	var bm := Game.body_model_for(String(info.get("class", "tiro")), String(info.get("armor", "rags")))
	body.setup(bm[0], bm[1])
	var cos := func(k: String, slot: String) -> Color:
		return DB.COSMETICS.get(String(info.get(k, "")), DB.COSMETICS[DB.COSMETIC_DEFAULT[slot]])["color"]
	body.set_dye(cos.call("costume", "costume"))
	body.hold_weapon(Gear.weapon(info.get("weapon", "fists"), cos.call("finish", "weapon_finish")))
	body.hold_shield(Gear.shield(info.get("shield", "none"), false, cos.call("paint", "shield_paint")))
	body.play("combat_idle")

func is_alive() -> bool:
	return anim_state != "dead"

func aim_pos() -> Vector3:
	return global_position + Vector3(0, 1.1, 0)

func apply_state(pos: Vector3, yaw: float, _pitch: float, anim: String, block: bool, hpf: float) -> void:
	_target_pos = pos
	_target_yaw = yaw
	blocking = block
	hp_frac = hpf
	anim_state = anim
	if not _has:
		_has = true
		global_position = pos
		rotation.y = yaw

func _physics_process(delta: float) -> void:
	if not _has:
		return
	global_position = global_position.lerp(_target_pos, minf(1.0, delta * 12.0))
	rotation.y = lerp_angle(rotation.y, _target_yaw, minf(1.0, delta * 12.0))
	if body == null:
		return
	if anim_state != _last_anim:
		_last_anim = anim_state
		match anim_state:
			"attack0":
				body.play_once("slash", "combat_idle", 0.1, 1.4)
			"attack1":
				body.play_once("attack", "combat_idle", 0.1, 1.4)
			"heavy":
				body.play_once("heavy", "combat_idle", 0.1, 1.2)
			"block":
				body.play_once("block", "combat_idle", 0.1, 1.5)
			"hit":
				body.play_once("hit", "combat_idle")
			"dodge":
				body.play_once("roll", "combat_idle", 0.1, 1.6)
			"jump":
				body.play_once("jump", "combat_idle")
			"dead":
				body.play_once("death", "")
				body._oneshot_return = ""
			"run":
				body.play("run", 0.2)
			"walk":
				body.play("fight_walk", 0.2)
			"groom":
				body.play("groom", 0.3)
			"eat", "toilet":
				body.play("idle", 0.3)
			_:
				body.play("combat_idle", 0.3)

func current_weapon_id() -> String:
	return str(Net.players.get(peer_id, {}).get("weapon", "fists"))

func current_shield_id() -> String:
	return str(Net.players.get(peer_id, {}).get("shield", "none"))
