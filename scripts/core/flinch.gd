class_name Flinch
extends SkeletonModifier3D
## Darbe sarsılması: vurulan beden darbenin yönüne esner ve yay gibi geri gelir (animasyonun üstüne).
## Gövde ve baş için iki ayrı yay: baş daha sert ve biraz gecikmeli savrulur.

const TORSO := [["Hips", 0.16], ["Spine", 0.3], ["Chest", 0.3], ["UpperChest", 0.24]]
const HEAD := [["Neck", 0.42], ["Head", 0.58]]
var _torso: Array = [] # [kemik, ağırlık]
var _head: Array = []
var _t := Vector3.ZERO # gövde: iskelet uzayında dönme vektörü (radyan)
var _tv := Vector3.ZERO
var _h := Vector3.ZERO # baş
var _hv := Vector3.ZERO
var _active := false

func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for e in TORSO:
		var i := sk.find_bone(e[0])
		if i >= 0:
			_torso.append([i, e[1]])
	for e in HEAD:
		var i := sk.find_bone(e[0])
		if i >= 0:
			_head.append([i, e[1]])

## dir: darbenin itme yönü (dünya), swing: silahın gidiş yönü (dünya; burkulma için).
func hit(dir: Vector3, zone: String, strength: float, swing: Vector3 = Vector3.ZERO) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var inv := sk.global_basis.inverse()
	var d := (inv * dir)
	var up := (inv * Vector3.UP).normalized()
	d = (d - up * d.dot(up))
	if d.length() < 0.001:
		return
	d = d.normalized()
	var axis := up.cross(d).normalized()
	var amt := clampf(strength, 0.2, 2.2)
	match zone:
		"head":
			_hv += axis * 10.0 * amt
			_tv += axis * 2.5 * amt
		"legs":
			# bacağa gelen darbe: gövde öne, saldırana doğru çöker
			_tv -= axis * 2.6 * amt
			_hv -= axis * 1.5 * amt
		_:
			_tv += axis * 6.5 * amt
			_hv += axis * 3.5 * amt
	if swing.length() > 0.01:
		var s := (inv * swing)
		s = (s - up * s.dot(up)).normalized()
		# vurulan omuz silahın gidişine doğru döner
		_tv += up * (-d).cross(s).dot(up) * 3.2 * amt
	_active = true

func _process_modification_with_delta(delta: float) -> void:
	if not _active:
		return
	var sk := get_skeleton()
	if sk == null:
		return
	delta = minf(delta, 0.05)
	var k1 := 150.0
	_tv += (-_t * k1 - _tv * 2.0 * sqrt(k1) * 0.4) * delta
	_t += _tv * delta
	var k2 := 210.0
	_hv += (-_h * k2 - _hv * 2.0 * sqrt(k2) * 0.36) * delta
	_h += _hv * delta
	_t = _t.limit_length(0.55)
	_h = _h.limit_length(0.75)
	if _t.length() < 0.002 and _tv.length() < 0.02 and _h.length() < 0.002 and _hv.length() < 0.02:
		_t = Vector3.ZERO
		_tv = Vector3.ZERO
		_h = Vector3.ZERO
		_hv = Vector3.ZERO
		_active = false
		return
	for e in _torso:
		_rot(sk, e[0], _t * float(e[1]))
	for e in _head:
		_rot(sk, e[0], (_h + _t * 0.25) * float(e[1]))

func _rot(sk: Skeleton3D, i: int, rv: Vector3) -> void:
	var ang := rv.length()
	if ang < 0.00001:
		return
	var gp := sk.get_bone_global_pose(i)
	gp.basis = Basis(rv / ang, ang) * gp.basis
	sk.set_bone_global_pose(i, gp)
