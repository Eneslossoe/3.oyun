class_name Doctore
extends Actor
## Doktore: okulun baş eğitmeni. İçtima yaptırır, avluda devriye gezer, bağırır, görev verir,
## tembelleri azarlar. Davranışı ev sahibi yönetir; konuşma penceresi her oyuncuda yereldir.

var world: Node
var _phase := ""
var _shout_t := 10.0
var _patrol_t := 0.0
var _rollcall_state := 0 # 0: yok, 1: çağrıldı, 2: sayıldı

func _ai(delta: float) -> void:
	var ph := Game.phase()
	if ph != _phase:
		_phase = ph
		_on_phase(ph)
	match ph:
		"rollcall":
			_rollcall(delta)
		"training", "work":
			_patrol(delta)
			_shout_t -= delta
			if _shout_t <= 0.0:
				_shout_t = randf_range(18.0, 32.0)
				act("shout", 1.6)
				say(Lines.DOCTORE_TRAIN_SHOUTS[randi() % Lines.DOCTORE_TRAIN_SHOUTS.size()], 3.0, 22.0)
		_:
			pass

func _on_phase(ph: String) -> void:
	var w = world
	match ph:
		"rollcall":
			_rollcall_state = 0
			walk_to(w.points["platform"], true)
		"training", "work":
			_patrol_t = 0.0
		"meal", "supper":
			walk_to(w.points["kitchen_stand"])
		"night", "free":
			walk_to(w.points["villa_porch"] + Vector3(-3, 0, 0))
		"dawn":
			walk_to(w.points["platform"])
	idle_anim = "idle"

func _rollcall(_delta: float) -> void:
	var h := Game.hour()
	if _rollcall_state == 0 and not is_moving() and h >= 7.05:
		_rollcall_state = 1
		face_yaw(PI)
		act("shout", 2.0)
		say(Lines.DOCTORE_ROLLCALL, 6.0, 60.0)
		Sfx.play_at("horn", global_position + Vector3.UP * 2.0, 0.0, 80.0)
	elif _rollcall_state == 1 and h >= 7.6:
		_rollcall_state = 2
		act("talk", 4.0, true)
		say("Sayım tamam. Bugünün emirleri verildi. Dağılın ve terleyin!", 5.0, 40.0)
		if world and world.has_method("rollcall_count"):
			world.rollcall_count()

func _patrol(delta: float) -> void:
	_patrol_t -= delta
	if _patrol_t <= 0.0 and not is_moving():
		_patrol_t = randf_range(6.0, 12.0)
		var pts: Array = world.patrol_points
		walk_to(pts[randi() % pts.size()])
	elif not is_moving() and randf() < delta * 0.2:
		var pl := _local_player()
		if pl:
			face(pl.global_position)
