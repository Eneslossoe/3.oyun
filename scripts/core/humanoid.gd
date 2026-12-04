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
	play("idle")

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

func has_anim(n: String) -> bool:
	return anim != null and anim.has_animation("a/" + n)

## Döngüsel ya da tek seferlik animasyon oynat.
func play(n: String, blend: float = 0.2, speed: float = 1.0) -> void:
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
	if anim == null or not has_anim(n):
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

func set_visible_model(v: bool) -> void:
	if model:
		model.visible = v

func set_cast_shadows_only(v: bool) -> void:
	for m in mesh_instances:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if v else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
