class_name PalusTarget
extends Node3D
## Talim direği (palus): vuruldukça sallanır, sayaç ilerler. Yerel çalışır.

var hit_radius := 0.25
var _wobble := 0.0
var _wobble_v := 0.0
var _model: Node3D

func _ready() -> void:
	add_to_group("damageable")
	_model = B.prop(self, "palus", Vector3.ZERO)

func training_target() -> bool:
	return true

func is_alive() -> bool:
	return true

func take_hit(dmg: float, from_pos: Vector3, heavy: bool, _attacker_name: String = "", _lethal: bool = false, _attacker: Node = null) -> String:
	Sfx.play_at("wood_hit", global_position + Vector3.UP * 1.2, 0.0, 20.0)
	var to := global_position - from_pos
	_wobble_v += (0.6 if heavy else 0.3) * signf(to.x + to.z + 0.01)
	Game.task_progress("palus", 2 if heavy else 1)
	if heavy:
		Game.train_stat("str", 0.3)
	return "hit"

func _process(delta: float) -> void:
	_wobble_v += -_wobble * 40.0 * delta
	_wobble_v *= exp(-4.0 * delta)
	_wobble += _wobble_v * delta * 6.0
	if _model:
		_model.rotation.x = _wobble * 0.08
		_model.rotation.z = _wobble * 0.05
