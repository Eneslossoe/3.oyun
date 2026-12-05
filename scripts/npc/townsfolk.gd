class_name Townsfolk
extends Actor
## Kasaba halkı: dolaşır, başkalarıyla durup sohbet eder (konuşma balonları), çocuklar koşuşturur,
## nöbetçiler devriye gezer.

var world: Node
var kind := "citizen" # citizen, child, guard
var partner: Townsfolk
var mode := "wander"
var _t := 0.0
var _pair: Array = []
var _line := 0
var _talk_t := 0.0
var patrol: Array = []
var _pi := 0

func _ai(delta: float) -> void:
	_t -= delta
	match mode:
		"wander":
			if is_moving() or _t > 0.0:
				return
			_t = randf_range(2.0, 7.0)
			if kind == "guard":
				if not patrol.is_empty():
					_pi = (_pi + 1) % patrol.size()
					walk_to(patrol[_pi])
				return
			if kind == "child":
				walk_to(world.random_point(), true)
				var pl := _local_player()
				if pl and pl.global_position.distance_to(global_position) < 8.0 and randf() < 0.4:
					say(["Gladyatör! Gladyatör!", "Bak anne, gerçek bir gladyatör!", "Kılıcını görebilir miyim?"][randi() % 3], 2.5, 10.0)
				return
			if randf() < 0.35:
				var other: Townsfolk = world.find_chat_partner(self)
				if other:
					_start_chat(other)
					return
			if randf() < 0.3:
				idle_anim = "idle"
				return
			walk_to(world.random_point())
		"chat":
			if partner == null or not is_instance_valid(partner) or partner.partner != self:
				_end_chat()
				return
			if is_moving():
				return
			face(partner.global_position)
			if not bool(get_meta("starter", false)):
				return
			_talk_t -= delta
			if _talk_t <= 0.0:
				# önceki konuşan susana kadar bekle (en fazla 8 sn)
				if _line > 0:
					var prev: Townsfolk = self if (_line - 1) % 2 == 0 else partner
					if Voice.is_speaking(prev) and _talk_t > -8.0:
						return
				if _line >= _pair.size() or _t <= 0.0:
					_end_chat()
					return
				var sp: Townsfolk = self if _line % 2 == 0 else partner
				var text: String = _pair[_line]
				var dur := clampf(text.length() * 0.06, 2.0, 6.0)
				sp.act("talk", dur, true)
				sp.say(text, dur + 0.6, 7.0)
				_line += 1
				_talk_t = dur * 0.6 + 0.3

func _start_chat(other: Townsfolk) -> void:
	var pair: Array = Lines.TOWNSFOLK_TALKS[randi() % Lines.TOWNSFOLK_TALKS.size()] if randf() < 0.5 else Lines.TOWNSFOLK_CHATTER[randi() % Lines.TOWNSFOLK_CHATTER.size()]
	partner = other
	other.partner = self
	mode = "chat"
	other.mode = "chat"
	_pair = pair
	other._pair = pair
	_line = 0
	other._line = 0
	set_meta("starter", true)
	other.set_meta("starter", false)
	_t = 45.0
	other._t = 70.0
	_talk_t = 1.0
	other._talk_t = 1.0
	var mid := (global_position + other.global_position) * 0.5
	var dir := (other.global_position - global_position)
	dir.y = 0
	dir = dir.normalized() if dir.length() > 0.1 else Vector3.RIGHT
	walk_to(mid - dir * 0.65)
	other.walk_to(mid + dir * 0.65)

func _end_chat() -> void:
	mode = "wander"
	idle_anim = "idle"
	_t = randf_range(1.0, 3.0)
	if partner and is_instance_valid(partner) and partner.partner == self:
		partner.mode = "wander"
		partner.partner = null
		partner._t = randf_range(1.0, 3.0)
	partner = null

func _walk_anim() -> String:
	return "casual_walk" if kind == "citizen" and has_meta("casual") else "walk"
