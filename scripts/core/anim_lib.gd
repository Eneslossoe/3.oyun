class_name AnimLib
## Tüm karakterlerin paylaştığı animasyon kütüphanesi (Meshy + Quaternius UAL, Godot retarget ile).

const FILES := {
	"idle": "m_idle", "combat_idle": "m_combat_idle", "attack": "m_attack", "slash": "m_slash",
	"block": "m_block", "hit": "m_hit", "death": "m_death", "talk": "m_talk", "cheer": "m_cheer",
	"sit": "m_sit", "shout": "m_shout", "fight_walk": "m_fight_walk", "heavy": "m_heavy",
	"breath": "m_breath", "wave": "m_wave", "casual_walk": "m_casual_walk",
	"walk": "ual_walk_1", "run": "ual_sprint", "roll": "ual_roll", "get_up": "ual_get_up",
	"hit_head": "ual_hit_head", "jump": "ual_jump_start", "crouch_walk": "ual_crouch_walk",
	"shield_break": "ual_shield_broken", "sword_attack": "ual_sword_attack",
	# günlük işler (Meshy metinden hareket): atı tımarlama, oturup yemek, tuvalette oturma
	"groom": "m_groom", "eat": "m_eat", "toilet": "m_toilet",
}
const LOOPS := ["idle", "combat_idle", "talk", "sit", "fight_walk", "casual_walk", "walk", "run", "crouch_walk", "breath", "cheer", "shout", "wave", "groom", "eat", "toilet"]
## Oturarak oynanan döngüler (sıraya/oturağa hizalanır)
const SEATED := ["sit", "eat", "toilet"]

static var _lib: AnimationLibrary = null

static func get_library() -> AnimationLibrary:
	if _lib != null:
		return _lib
	_lib = AnimationLibrary.new()
	for key in FILES:
		var path := "res://assets/anims/%s.glb" % FILES[key]
		if not ResourceLoader.exists(path):
			continue
		var src = load(path)
		if not (src is AnimationLibrary):
			continue
		var names: Array = src.get_animation_list()
		if names.is_empty():
			continue
		var a: Animation = src.get_animation(names[0]).duplicate(true)
		a.loop_mode = Animation.LOOP_LINEAR if key in LOOPS else Animation.LOOP_NONE
		_make_in_place(a)
		_lib.add_animation(key, a)
	return _lib

## Kalça (Hips) XZ hareketini sıfırla: karakteri kod hareket ettirir.
static func _make_in_place(a: Animation) -> void:
	for t in range(a.get_track_count()):
		if a.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		var p := str(a.track_get_path(t))
		if not p.ends_with(":Hips"):
			continue
		var n := a.track_get_key_count(t)
		if n == 0:
			continue
		var first: Vector3 = a.track_get_key_value(t, 0)
		for k in range(n):
			var v: Vector3 = a.track_get_key_value(t, k)
			a.track_set_key_value(t, k, Vector3(first.x, v.y, first.z))
