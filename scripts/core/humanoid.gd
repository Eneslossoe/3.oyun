class_name Humanoid
extends Node3D
## Animasyonlu insan modeli: Meshy karakteri + ortak animasyon kütüphanesi + silah bağlama.

const HEIGHTS := {
	"tiro": 1.80, "doctore": 1.84, "murmillo": 1.90, "hoplo": 1.88, "guard": 1.85,
	"townsman": 1.74, "townswoman": 1.64, "lanista": 1.72,
}
static var _scene_cache := {}

var model_id := ""
var model: Node3D
var skel: Skeleton3D
var anim: AnimationPlayer
var right_hand: BoneAttachment3D
var left_hand: BoneAttachment3D
var current := ""
var _oneshot_return := ""
var mesh_instances: Array[MeshInstance3D] = []
## Ayak hizalama: animasyon ayakları zeminin altına indirirse modeli o kadar yukarı kaldırır.
var foot_fix := true
## Yatakta uzanma ("sleep" sözde animasyonu): beden sırtüstü yatırılır.
static var lie_height := 0.5
var lying := false
var _feet: Array = []
var _lift := 0.0

func setup(id: String, tint: Color = Color.WHITE, height_mul: float = 1.0) -> void:
	model_id = id
	var path := "res://assets/models/chars/%s.glb" % id
	var ps: PackedScene = _scene_cache.get(path)
	if ps == null and ResourceLoader.exists(path):
		ps = load(path)
		_scene_cache[path] = ps
	if ps == null:
		_fallback(tint)
		return
	model = ps.instantiate()
	add_child(model)
	model.rotation.y = PI # glTF önü +Z, Godot önü -Z
	skel = model.find_child("GeneralSkeleton", true, false)
	for m in model.find_children("*", "MeshInstance3D", true, false):
		mesh_instances.append(m)
	# ölçek: modeli hedef boya getir
	var h := _model_height()
	if h > 0.01:
		var s: float = float(HEIGHTS.get(id, 1.8)) * height_mul / h
		model.scale = Vector3.ONE * s
	if tint != Color.WHITE:
		for m in mesh_instances:
			var mat := m.get_active_material(0)
			if mat is StandardMaterial3D:
				var m2: StandardMaterial3D = mat.duplicate()
				m2.albedo_color = tint
				m.material_override = m2
	anim = AnimationPlayer.new()
	anim.name = "AnimationPlayer"
	model.add_child(anim)
	anim.root_node = NodePath("..")
	anim.add_animation_library("a", AnimLib.get_library())
	anim.animation_finished.connect(_on_finished)
	if skel:
		right_hand = BoneAttachment3D.new()
		right_hand.bone_name = "RightHand"
		skel.add_child(right_hand)
		left_hand = BoneAttachment3D.new()
		left_hand.bone_name = "LeftHand"
		skel.add_child(left_hand)
		_init_feet()
	play("idle")

const FOOT_BONES := ["LeftFoot", "RightFoot", "LeftToes", "RightToes", "mixamorig_LeftToe_End", "mixamorig_RightToe_End"]

func _init_feet() -> void:
	_feet.clear()
	var rel := _rel_xform(skel)
	for bn in FOOT_BONES:
		var i := skel.find_bone(bn)
		if i >= 0:
			# dinlenme pozunda eklemin taban üstündeki yüksekliği
			_feet.append([i, (rel * skel.get_bone_global_rest(i)).origin.y])

func _rel_xform(n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != self:
		if c is Node3D:
			t = (c as Node3D).transform * t
		c = c.get_parent()
	return t

## Şu anki pozda en alçak taban noktasının yüksekliği (kaldırma hariç).
func sole_height() -> float:
	if _feet.is_empty():
		return 0.0
	var rel := _rel_xform(skel)
	var low := 99.0
	for f in _feet:
		low = minf(low, (rel * skel.get_bone_global_pose(f[0])).origin.y - f[1])
	return low - model.position.y

func _process(delta: float) -> void:
	if not foot_fix or _feet.is_empty() or not model.visible:
		return
	var target := clampf(-sole_height(), 0.0, 0.3)
	# yükselirken hızlı, inerken yumuşak
	var k := 18.0 if target > _lift else 6.0
	_lift = lerpf(_lift, target, 1.0 - exp(-delta * k))
	model.position.y = _lift

## Sırtüstü yatır: baş yerel +Z yönüne, yüz yukarı. Ayaklar düğüm orijininde kalır.
func _lie(on: bool) -> void:
	if on == lying:
		return
	lying = on
	# uyurken silah/kalkan görünmesin
	for h in [right_hand, left_hand]:
		if h:
			h.visible = not on
	if on:
		set_foot_fix(false)
		rotation.x = PI * 0.5
		position.y = lie_height
	else:
		rotation.x = 0.0
		position.y = 0.0
		foot_fix = true

func set_foot_fix(on: bool) -> void:
	foot_fix = on
	if not on and model:
		_lift = 0.0
		model.position.y = 0.0

func _model_height() -> float:
	var aabb := AABB()
	var first := true
	for m in mesh_instances:
		var b: AABB = m.get_aabb()
		if first:
			aabb = b
			first = false
		else:
			aabb = aabb.merge(b)
	return aabb.size.y

func _fallback(tint: Color) -> void:
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.height = 1.8
	cap.radius = 0.3
	mi.mesh = cap
	mi.position.y = 0.9
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mi.material_override = mat
	add_child(mi)

## Animasyonun `t` anında kök kemiğin (ör. Hips) bu düğüme göre konumu; yoksa Vector3.INF.
## Oturan NPC'yi kalçası sıraya gelecek şekilde yerleştirmek için.
func pose_bone_pos(anim_name: String, bone: String, t: float = 0.5) -> Vector3:
	if anim == null or skel == null or not has_anim(anim_name) or not is_inside_tree():
		return Vector3.INF
	var a: Animation = anim.get_animation("a/" + anim_name)
	if skel.find_bone(bone) < 0:
		return Vector3.INF
	for i in a.get_track_count():
		if a.track_get_type(i) != Animation.TYPE_POSITION_3D:
			continue
		if not String(a.track_get_path(i)).ends_with(":" + bone):
			continue
		var p: Vector3 = a.position_track_interpolate(i, minf(t, a.length))
		return global_transform.affine_inverse() * (skel.global_transform * p)
	return Vector3.INF

func has_anim(n: String) -> bool:
	return anim != null and anim.has_animation("a/" + n)

## Döngüsel ya da tek seferlik animasyon oynat.
func play(n: String, blend: float = 0.2, speed: float = 1.0) -> void:
	if n == "sleep":
		_lie(true)
		if anim and current != "sleep":
			current = "sleep"
			_oneshot_return = ""
			anim.play("a/idle", 0.0)
			anim.speed_scale = 0.3
		return
	if lying:
		_lie(false)
	if anim == null or not has_anim(n):
		return
	if current == n and anim.is_playing():
		anim.speed_scale = speed
		return
	current = n
	_oneshot_return = ""
	anim.play("a/" + n, blend)
	anim.speed_scale = speed

## Tek seferlik animasyon; bitince `ret` animasyonuna döner.
func play_once(n: String, ret: String = "combat_idle", blend: float = 0.12, speed: float = 1.0) -> void:
	if anim == null or not has_anim(n) or lying:
		return
	current = n
	anim.play("a/" + n, blend)
	anim.speed_scale = speed
	anim.seek(0.0, true)
	_oneshot_return = ret

func anim_length(n: String) -> float:
	if not has_anim(n):
		return 0.5
	return anim.get_animation("a/" + n).length

func _on_finished(_n: StringName) -> void:
	if _oneshot_return != "":
		var r := _oneshot_return
		_oneshot_return = ""
		current = ""
		play(r, 0.25)

## Sağ ele silah, sol ele kalkan tak.
func attach_right(node: Node3D) -> void:
	if right_hand:
		for c in right_hand.get_children():
			c.queue_free()
		right_hand.add_child(node)
		if model:
			node.scale = node.scale / model.scale.x
	else:
		add_child(node)
		node.position = Vector3(0.35, 1.0, -0.2)

func attach_left(node: Node3D) -> void:
	if left_hand:
		for c in left_hand.get_children():
			c.queue_free()
		left_hand.add_child(node)
		if model:
			node.scale = node.scale / model.scale.x
	else:
		add_child(node)
		node.position = Vector3(-0.35, 1.0, -0.2)

## Tutuş dönüşümleri (el kemiği uzayında, metre). Kemik ekseni: +Y parmaklara doğru,
## +X başparmak tarafı, +Z avuç içi tarafı (sağ el). Kılıç: namlu (-Z) başparmak tarafına,
## ağız (+Y) parmak/boğum yönüne. Kalkan: ön yüz (-Z) avuç dışına (ileri), üst (+Y) başparmak
## tarafına; ön kol kalkanın arkasından geçer (kayışlı tutuş).
static var GRIP_R := Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(-90), 0)), Vector3(0.0, 0.085, 0.025))
static var GRIP_L := Transform3D(Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), Vector3(0.0, -0.06, -0.075))

func hold_weapon(node: Node3D) -> void:
	attach_right(node)
	_apply_grip(node, GRIP_R)

func hold_shield(node: Node3D) -> void:
	attach_left(node)
	_apply_grip(node, GRIP_L)

func _apply_grip(node: Node3D, g: Transform3D) -> void:
	if model == null or node.get_parent() == self:
		return
	var inv := 1.0 / model.scale.x
	node.transform = Transform3D(g.basis.scaled(Vector3.ONE * inv), g.origin * inv)

func set_visible_model(v: bool) -> void:
	if model:
		model.visible = v

func set_cast_shadows_only(v: bool) -> void:
	for m in mesh_instances:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if v else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
