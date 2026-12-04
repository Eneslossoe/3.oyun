class_name GreatPole
extends Node3D
## Dönen direk (idman makinesi): alçak kolun üstünden zıpla, yüksek kolu kalkanla karşıla.
## Halkanın içinde kaldığın her saniye "direğe dayan" görevini ilerletir.

const R_OUT := 3.3
const R_IN := 0.6

var active := false
var speed := 0.0
var _angle := 0.0
var _arms: Node3D
var _survive := 0.0
var _streak := 0.0
var _start: Interactable
var _hit_cd := 0.0
var _prev_rel := {}

func _ready() -> void:
	var wood := B.mat("wood", 1.0)
	var leather := B.color_mat(Color(0.35, 0.2, 0.12), 0.7)
	# zemin halkası
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = R_OUT - 0.12
	tm.outer_radius = R_OUT + 0.12
	tm.rings = 48
	ring.mesh = tm
	ring.scale = Vector3(1, 0.05, 1)
	ring.position.y = 0.01
	ring.material_override = B.color_mat(Color(0.45, 0.33, 0.22))
	add_child(ring)
	B.cyl(self, 0.22, 2.3, Vector3(0, 1.15, 0), wood, true, 10)
	B.cyl(self, 0.45, 0.25, Vector3(0, 0.12, 0), B.mat("sandstone", 1.0), false, 10)
	_arms = Node3D.new()
	add_child(_arms)
	# alçak kol (zıpla) ve yüksek kol (kalkan / eğil)
	B.box(_arms, Vector3(R_OUT, 0.14, 0.14), Vector3(R_OUT * 0.5, 0.42, 0), wood, false)
	B.box(_arms, Vector3(0.5, 0.2, 0.2), Vector3(R_OUT - 0.25, 0.42, 0), leather, false)
	B.box(_arms, Vector3(0.14, 0.14, R_OUT), Vector3(0, 1.45, -R_OUT * 0.5), wood, false)
	B.box(_arms, Vector3(0.22, 0.24, 0.5), Vector3(0, 1.45, -R_OUT + 0.25), leather, false)
	_start = Interactable.make(self, Vector3(0, 1.0, 0), "Dönen direği çalıştır", _toggle, 1.6)

func _toggle(_by: Node) -> void:
	active = not active
	_start.prompt = "Dönen direği durdur" if active else "Dönen direği çalıştır"
	if active:
		speed = 0.9
		Game.toast("Direk dönüyor! Alçak kolun üstünden zıpla, yüksek kolu kalkanla karşıla.", Color(1, 0.85, 0.5))
		Sfx.play_at("wood_creak", global_position + Vector3.UP, 0.0, 20.0)

func _process(delta: float) -> void:
	if active:
		speed = minf(speed + delta * 0.03, 2.4)
	else:
		speed = maxf(0.0, speed - delta * 1.5)
	if speed <= 0.0:
		return
	_angle = wrapf(_angle + speed * delta, 0.0, TAU)
	_arms.rotation.y = _angle
	_hit_cd = maxf(0.0, _hit_cd - delta)
	var pl: Player = null
	for n in get_tree().get_nodes_in_group("local_player"):
		pl = n
	if pl == null:
		return
	var rel := pl.global_position - global_position
	var r := Vector2(rel.x, rel.z).length()
	if r < R_IN or r > R_OUT + 0.4:
		_streak = 0.0
		return
	if not active:
		return
	# halkada hayatta kalma
	_streak += delta
	_survive += delta
	if _survive >= 1.0:
		_survive -= 1.0
		Game.task_progress("pole", 1)
		Game.train_stat("agi", 0.25)
	# oyuncunun açısı kolların açısına göre (kol 0: +X, kol 1: -Z => +90°)
	var pa := atan2(-rel.z, rel.x)
	for arm in [0, 1]:
		var arm_a := wrapf(_angle + (0.0 if arm == 0 else PI * 0.5), -PI, PI)
		var diff := wrapf(pa - arm_a, -PI, PI)
		var prev: float = _prev_rel.get(arm, diff)
		_prev_rel[arm] = diff
		# kol oyuncunun hizasından geçti mi (işaret değişimi, küçük açı)
		if signf(prev) != signf(diff) and absf(diff) < 0.6 and _hit_cd <= 0.0:
			_arm_pass(pl, arm, rel)

func _arm_pass(pl: Player, arm: int, rel: Vector3) -> void:
	var feet := pl.global_position.y - global_position.y
	var tangent := Vector3(rel.z, 0, -rel.x).normalized()
	if arm == 0:
		if feet > 0.32:
			Game.train_stat("agi", 0.4)
			return
		_hit_cd = 0.6
		pl.knockback(tangent + rel.normalized() * 0.5, 4.5, 0.6)
		Game.change_need("hp", -4.0)
		Sfx.play("wood_hit", 0.0)
		Sfx.play("hurt", -3.0)
		Game.toast("Alçak kol bacaklarını süpürdü! (Zıpla)", Color(1, 0.6, 0.4))
		_streak = 0.0
	else:
		_hit_cd = 0.6
		var facing := (-pl.global_basis.z).dot(-tangent) > 0.0
		if pl.blocking and facing:
			pl.knockback(tangent, 2.0, 0.2)
			Game.change_need("stamina", -12.0)
			Game.train_stat("tec", 0.6)
			Sfx.play("block", -2.0)
		else:
			pl.knockback(tangent + rel.normalized() * 0.4, 6.0, 0.8)
			Game.change_need("hp", -6.0)
			Sfx.play("wood_hit", 0.0)
			Sfx.play("hurt", -3.0)
			Game.toast("Yüksek kol göğsüne çarptı! (Kalkanı kaldır)", Color(1, 0.6, 0.4))
			_streak = 0.0
