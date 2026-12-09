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
## Yumruk: Meshy iskeletinde parmak kemiği yok; el ağı yükleme sırasında bükülerek kapatılır.
## Kenar başına el kemiği uzayında parametreler: {"Right": {"k","r","x"}, "Left": {...}}
static var _fist_cache := {}
const FIST_KNUCKLE := 0.46 # el uzunluğunun boğum çizgisine oranı
const FIST_CURL := 3.3 # parmak ucunun toplam kıvrımı (radyan)
static var fist_palm := -1.0 # avuç tarafı: el kemiği -Z (görsel testle doğrulandı)
var _fist: Dictionary = {}
var _fist_key := ""
## Boş el (silahsız/kalkansız) sıkı yumruk; dolu el kabzayı saracak kadar açık.
## Kalkan: el kemiğine bağlanmaz; her kare sol yumruğun önüne, gövdeyi kesmeyecek yöne konur.
var _shield: Node3D
var _guard := 0.0
## Günlük işte (tımar, yemek, tuvalet) silah ve kalkan görünmez; ele iş aleti alınır.
var gear_stowed := false
var _props: Array[Node3D] = []
## Darbe sarsılması (iskelet düzenleyici) ve yaralar (ağın üstüne kan izi).
var _flinch: Flinch
const WOUND_SHADER := preload("res://assets/shaders/wounds.gdshader")
const WOUND_BONES := ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftUpperArm", "RightUpperArm",
	"LeftLowerArm", "RightLowerArm", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg"]
var _wounds: Array = [] # [kemik, kemik uzayında konum, yarıçap (m), doğuş zamanı, kemik uzayında yön]
var _wound_mat: ShaderMaterial
var _wound_t := 0.0

func setup(id: String, tint: Color = Color.WHITE, height_mul: float = 1.0) -> void:
	model_id = id
	process_priority = 10 # animasyon bu karenin pozunu uyguladıktan sonra (ayak, kalkan)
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
	if _wound_mat:
		_wound_t -= delta
		if _wound_t <= 0.0:
			_wound_t = 1.0 / 30.0
			_update_wounds()
	if _shield:
		if is_instance_valid(_shield):
			_shield.visible = not lying and not gear_stowed and model != null and model.visible
			if _shield.visible:
				_place_shield(delta)
		else:
			_shield = null
	# kâse gibi aletler elde dönse de dik dursun (içindeki dökülmesin)
	for p in _props:
		if is_instance_valid(p) and p.has_meta("upright"):
			var gp := p.global_position
			p.global_basis = Basis(Vector3.UP, global_rotation.y).scaled(Vector3.ONE * float(p.get_meta("upright")))
			p.global_position = gp
	if not foot_fix or _feet.is_empty() or not model.visible:
		return
	var target := clampf(-sole_height(), 0.0, 0.3)
	# yükselirken hızlı, inerken yumuşak
	var k := 18.0 if target > _lift else 6.0
	_lift = lerpf(_lift, target, 1.0 - exp(-delta * k))
	model.position.y = _lift

# ------------------------------------------------------------------ darbe: sarsılma ve yara
## Kemiğin dünyadaki yeri (yoksa Vector3.INF).
const DYE_SHADER := preload("res://assets/shaders/dye.gdshader")
var _dye := Color.WHITE

## Kostüm boyası: dokudaki doygun kırmızı bölgeleri (sorguç, pelerin) verilen renge boyar.
## Beyaz = doğal renkler. Temel malzemenin üstüne ikinci geçiş (next_pass) olarak çizilir.
func set_dye(c: Color) -> void:
	if c == _dye:
		return
	_dye = c
	for m in mesh_instances:
		var base := m.get_active_material(0)
		if not (base is StandardMaterial3D):
			continue
		var bm: StandardMaterial3D = base
		if not m.has_meta("own_mat"):
			bm = bm.duplicate()
			m.material_override = bm
			m.set_meta("own_mat", true)
		if c == Color.WHITE or bm.albedo_texture == null:
			bm.next_pass = null
			continue
		var dm := ShaderMaterial.new()
		dm.shader = DYE_SHADER
		dm.set_shader_parameter("albedo_tex", bm.albedo_texture)
		dm.set_shader_parameter("dye", c)
		bm.next_pass = dm

func bone_world(bn: String) -> Vector3:
	if skel == null:
		return Vector3.INF
	var i := skel.find_bone(bn)
	if i < 0:
		return Vector3.INF
	return skel.global_transform * skel.get_bone_global_pose(i).origin

## Darbe: beden itme yönüne esner (zone: head/torso/legs). swing: silahın gidiş yönü.
func flinch(dir: Vector3, zone: String, strength: float, swing: Vector3 = Vector3.ZERO) -> void:
	if skel == null or lying:
		return
	if _flinch == null:
		# ilk darbede kurulur: hiç vurulmayan kalabalık/kasaba halkı boşuna işlem yapmasın
		_flinch = Flinch.new()
		_flinch.name = "Flinch"
		skel.add_child(_flinch)
	_flinch.hit(dir, zone, strength, swing)

## Kesik/delik izi: en yakın kemiğe bağlanır, darbe yönüne bakan yüzeye yansır, kanı aşağı akar.
## dir: darbenin yönü (dünya; bedenin içine doğru). En çok 8 yara (eskisi silinir).
func add_wound(world_pos: Vector3, radius: float, dir: Vector3 = Vector3.ZERO) -> void:
	if skel == null or mesh_instances.is_empty():
		return
	var lp := skel.global_transform.affine_inverse() * world_pos
	if dir.length() < 0.01:
		# yön verilmediyse: gövdenin ortasından dışarıya bakan yüzey
		dir = (global_position + Vector3(0, world_pos.y - global_position.y, 0)) - world_pos
	var ldir := (skel.global_basis.inverse() * dir).normalized()
	var best := -1
	var bd := 1e9
	for bn in WOUND_BONES:
		var i := skel.find_bone(bn)
		if i < 0:
			continue
		var d := skel.get_bone_global_pose(i).origin.distance_to(lp)
		if d < bd:
			bd = d
			best = i
	if best < 0:
		return
	if _wounds.size() >= 8:
		_wounds.pop_front()
	var bp := skel.get_bone_global_pose(best)
	_wounds.append([best, bp.affine_inverse() * lp, radius, Time.get_ticks_msec() / 1000.0, (bp.basis.inverse() * ldir).normalized()])
	if _wound_mat == null:
		_wound_mat = ShaderMaterial.new()
		_wound_mat.shader = WOUND_SHADER
		_wound_mat.set_shader_parameter("noise_tex", load("res://assets/textures/fx/noise.png"))
		for m in mesh_instances:
			m.material_overlay = _wound_mat
	_update_wounds()

## Yaraları sil (iyileşince / dirilince).
func clear_wounds() -> void:
	_wounds.clear()
	_wound_mat = null
	for m in mesh_instances:
		if is_instance_valid(m):
			m.material_overlay = null

func _update_wounds() -> void:
	if skel == null or _wound_mat == null:
		return
	var sc := skel.global_basis.get_scale().x
	var now := Time.get_ticks_msec() / 1000.0
	var arr := PackedVector4Array()
	var dirs := PackedVector4Array()
	for w in _wounds:
		var bp := skel.get_bone_global_pose(w[0])
		var p: Vector3 = bp * (w[1] as Vector3)
		var d: Vector3 = (bp.basis * (w[4] as Vector3)).normalized()
		var grow := clampf((now - float(w[3])) / 0.6, 0.35, 1.0)
		arr.append(Vector4(p.x, p.y, p.z, float(w[2]) * grow / maxf(sc, 0.0001)))
		dirs.append(Vector4(d.x, d.y, d.z, 0.0))
	while arr.size() < 8:
		arr.append(Vector4.ZERO)
		dirs.append(Vector4(0, 0, 1, 0))
	_wound_mat.set_shader_parameter("wounds", arr)
	_wound_mat.set_shader_parameter("wound_dirs", dirs)
	_wound_mat.set_shader_parameter("unit_scale", sc)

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

## Animasyonu `t` anına hemen uygulayıp kemiğin bu düğüme göre gerçek konumunu ölçer
## (iz verisinden hesaplamak bazı modellerde yanlış çıkıyordu). Animasyon o karede kalır.
func live_bone_pos(anim_name: String, bone: String, t: float = 0.5) -> Vector3:
	if anim == null or skel == null or not has_anim(anim_name) or not is_inside_tree():
		return Vector3.INF
	var hb := skel.find_bone(bone)
	if hb < 0:
		return Vector3.INF
	current = anim_name
	_oneshot_return = ""
	anim.play("a/" + anim_name, 0.0)
	anim.seek(t, true)
	var p := skel.global_transform * skel.get_bone_global_pose(hb).origin
	return global_transform.affine_inverse() * p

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

## Silahı ve kalkanı bırak (görünmez yap) ya da geri al. Geri alınca eldeki iş aletleri atılır.
func stow_gear(v: bool) -> void:
	gear_stowed = v
	for h in [right_hand, left_hand]:
		if h == null:
			continue
		for c in h.get_children():
			if c is Node3D and not c.has_meta("chore"):
				(c as Node3D).visible = not v
	if not v:
		clear_props()

## Ele iş aleti ver (yumruğun ortasına). `upright`: alet elle dönmez, hep dik durur (kâse).
## `offset`: yumruk merkezine göre gerçek metre cinsinden kayma (karakterin yerel ekseninde değil, elin).
func hold_prop(side: String, node: Node3D, rot: Vector3 = Vector3.ZERO, offset: Vector3 = Vector3.ZERO, upright: bool = false) -> void:
	var h := right_hand if side == "Right" else left_hand
	if h == null or model == null:
		node.queue_free()
		return
	node.set_meta("chore", true)
	h.add_child(node)
	var inv := 1.0 / model.scale.x
	var c := fist_center(side)
	if c == Vector3.INF:
		c = (GRIP_R.origin if side == "Right" else GRIP_L.origin) * inv
	node.transform = Transform3D(Basis.from_euler(rot).scaled(Vector3.ONE * inv), c + offset * inv)
	if upright:
		node.set_meta("upright", model.scale.x * inv)
	_props.append(node)

func clear_props() -> void:
	for p in _props:
		if is_instance_valid(p):
			p.queue_free()
	_props.clear()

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

## Parmakları kıvrılmış el ağı (model başına bir kez; örnekler paylaşır).
## Ağlar tools/bake_fists.gd ile önceden pişirilip assets/models/fists/ altına yazılır: telefonda
## karakter ağını ekran kartından geri okumak (surface_get_arrays) gerekmesin. Pişmiş dosya yoksa
## yalnız masaüstünde (geliştirme) çalışma anında üretilir; telefonda el olduğu gibi kalır.
const FIST_DIR := "res://assets/models/fists/"
func make_fists() -> void:
	if skel == null or _fist_key != "":
		return
	_fist_key = "done"
	for mi in mesh_instances:
		var key := "%s/%s" % [model_id, mi.name]
		var e = _fist_cache.get(key)
		if e == null:
			var path := FIST_DIR + "%s_%s.res" % [model_id, mi.name]
			if ResourceLoader.exists(path):
				var fm: Mesh = load(path)
				e = {"mesh": fm, "params": fm.get_meta("fist_params", {}) if fm else {}}
			elif not OS.has_feature("mobile"):
				e = _build_fist(mi, mi.mesh)
			else:
				e = {"mesh": null, "params": {}}
			_fist_cache[key] = e
		if e["mesh"] != null:
			mi.mesh = e["mesh"]
		if not e["params"].is_empty():
			_fist = e["params"]

func _build_fist(mi: MeshInstance3D, src_mesh: Mesh) -> Dictionary:
	var src := src_mesh as ArrayMesh
	var skin := mi.skin
	if src == null or skin == null:
		return {"mesh": null, "params": {}}
	var params := {}
	var binds := {} # bind index -> [kenar, bind pose]
	for side in ["Right", "Left"]:
		var hb := skel.find_bone(side + "Hand")
		if hb < 0:
			continue
		for b in skin.get_bind_count():
			var nm := skin.get_bind_name(b)
			var bi := skin.get_bind_bone(b) if nm == "" else skel.find_bone(nm)
			if bi == hb:
				binds[b] = [side, skin.get_bind_pose(b)]
	if binds.is_empty():
		return {"mesh": null, "params": {}}
	var surfs: Array = []
	for si in src.get_surface_count():
		surfs.append(src.surface_get_arrays(si))
	# 1) el uzunluğu ve parmakların yan ortası (el kemiği uzayında)
	var stats := {}
	for arr in surfs:
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var ws: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		if bones.is_empty():
			continue
		var kk := bones.size() / vs.size()
		for i in vs.size():
			for j in kk:
				var b := bones[i * kk + j]
				if ws[i * kk + j] > 0.5 and binds.has(b):
					var side: String = binds[b][0]
					var pt: Vector3 = binds[b][1] * vs[i]
					var st: Dictionary = stats.get(side, {"ymax": 0.0, "xs": 0.0, "n": 0})
					st["ymax"] = maxf(st["ymax"], pt.y)
					if pt.y > st["ymax"] * 0.75:
						st["xs"] += pt.x
						st["n"] += 1
					stats[side] = st
	for side in stats:
		var st: Dictionary = stats[side]
		var L: float = st["ymax"]
		var k := L * FIST_KNUCKLE
		params[side] = {"k": k, "r": (L - k) / FIST_CURL, "x": float(st["xs"]) / maxf(1, st["n"]), "L": L}
	# 2) bükme: boğumun ötesindeki köşeler avuç yönüne, X ekseni çevresinde
	var out := ArrayMesh.new()
	for si in surfs.size():
		var arr: Array = surfs[si]
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var ts: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT] if arr[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var ws: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		if not bones.is_empty():
			var kk := bones.size() / vs.size()
			for i in vs.size():
				var bsel := -1
				for j in kk:
					var b := bones[i * kk + j]
					if ws[i * kk + j] > 0.5 and binds.has(b):
						bsel = b
				if bsel < 0:
					continue
				var side: String = binds[bsel][0]
				if not params.has(side):
					continue
				var bind: Transform3D = binds[bsel][1]
				var pr: Dictionary = params[side]
				var pt: Vector3 = bind * vs[i]
				var k: float = pr["k"]
				if pt.y <= k:
					continue
				var R: float = pr["r"]
				var z := pt.z * fist_palm
				var phi := (pt.y - k) / R
				var rr := maxf(R - z, R * 0.3)
				var np := Vector3(pt.x, k + rr * sin(phi), (R - rr * cos(phi)) * fist_palm)
				var inv := bind.affine_inverse()
				vs[i] = inv * np
				var c := cos(phi)
				var sn := sin(phi)
				if not ns.is_empty():
					var n: Vector3 = bind.basis * ns[i]
					var nz := n.z * fist_palm
					n = Vector3(n.x, n.y * c - nz * sn, (n.y * sn + nz * c) * fist_palm)
					ns[i] = (inv.basis * n).normalized()
				if ts.size() >= (i + 1) * 4:
					var tv: Vector3 = bind.basis * Vector3(ts[i * 4], ts[i * 4 + 1], ts[i * 4 + 2])
					var tz := tv.z * fist_palm
					tv = inv.basis * Vector3(tv.x, tv.y * c - tz * sn, (tv.y * sn + tz * c) * fist_palm)
					tv = tv.normalized()
					ts[i * 4] = tv.x
					ts[i * 4 + 1] = tv.y
					ts[i * 4 + 2] = tv.z
			arr[Mesh.ARRAY_VERTEX] = vs
			if not ns.is_empty():
				arr[Mesh.ARRAY_NORMAL] = ns
			if not ts.is_empty():
				arr[Mesh.ARRAY_TANGENT] = ts
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(si, src.surface_get_material(si))
		out.surface_set_name(si, src.surface_get_name(si))
	return {"mesh": out, "params": params}

## Yumruğun içindeki kabza ekseninin el kemiği uzayındaki noktası (iskelet birimi); yoksa INF.
func fist_center(side: String) -> Vector3:
	var pr: Dictionary = _fist.get(side, {})
	if pr.is_empty():
		return Vector3.INF
	return Vector3(pr["x"], pr["k"], pr["r"] * fist_palm)

## Tutuş dönüşümleri (el kemiği uzayında, metre). Kemik ekseni: +Y parmaklara doğru,
## +X başparmak tarafı, +Z avuç içi tarafı (sağ el). Kılıç: namlu (-Z) başparmak tarafına,
## ağız (+Y) parmak/boğum yönüne. Kalkan: ön yüz (-Z) avuç dışına (ileri), üst (+Y) başparmak
## tarafına; ön kol kalkanın arkasından geçer (kayışlı tutuş).
static var GRIP_R := Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(-90), 0)), Vector3(0.0, 0.085, 0.025))
static var GRIP_L := Transform3D(Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), Vector3(0.0, -0.06, -0.075))

func hold_weapon(node: Node3D) -> void:
	make_fists()
	attach_right(node)
	_apply_grip(node, GRIP_R)
	# kabza yumruğun içinden geçsin
	var c := fist_center("Right")
	if c != Vector3.INF and model and node.get_parent() == right_hand:
		node.position = c

func hold_shield(node: Node3D) -> void:
	make_fists()
	if _shield and is_instance_valid(_shield):
		_shield.queue_free()
	_shield = null
	if left_hand == null or node.get_child_count() == 0:
		# boş kalkan ("none") ya da iskeletsiz model: eski yol
		attach_left(node)
		_apply_grip(node, GRIP_L)
		return
	for c in left_hand.get_children():
		c.queue_free()
	add_child(node)
	_shield = node
	_guard = -1.0
	_place_shield(0.0)

## Kalkanı sol yumruğun önüne koy: dövüş duruşunda (el gövdenin önünde) yüzü ileri, gevşek
## duruşta (kol yanda) yüzü dışa (sola). Gövdeyi kesmesin diye göğsün en az ~0.3 m önünde tutulur.
func _place_shield(delta: float) -> void:
	if skel == null or not is_instance_valid(_shield):
		return
	var hb := skel.find_bone("LeftHand")
	var cb := skel.find_bone("Chest")
	if hb < 0:
		return
	var sx := skel.global_transform
	var hand := sx * skel.get_bone_global_pose(hb)
	var c := fist_center("Left")
	var fist := hand * (c if c != Vector3.INF else Vector3(0, 0.06, 0))
	var chest := (sx * skel.get_bone_global_pose(cb)).origin if cb >= 0 else global_position + Vector3.UP * 1.25
	var hipb := skel.find_bone("Hips")
	var hips := (sx * skel.get_bone_global_pose(hipb)).origin if hipb >= 0 else global_position + Vector3.UP

	var gb := global_basis.orthonormalized()
	var fwd := -gb.z
	var left := -gb.x
	fwd.y = 0.0
	fwd = fwd.normalized()
	left.y = 0.0
	left = left.normalized()
	# dövüş duruşu: yumruk kalçanın belirgin üstünde (kol kalkık)
	var g := clampf((fist.y - hips.y - 0.06) / 0.2, 0.0, 1.0)
	if _guard < 0.0:
		_guard = g
	else:
		_guard = lerpf(_guard, g, 1.0 - exp(-delta * 10.0))
	# yön: ileri (hafif sola dönük) ile dışa bakış arasında
	var face_fwd := Basis.looking_at(fwd.rotated(Vector3.UP, deg_to_rad(12.0)), Vector3.UP)
	var face_side := Basis.looking_at(left, Vector3.UP)
	var b := face_side.slerp(face_fwd, _guard)
	var face := -b.z
	var pos := fist + face * 0.075
	# göğsün önünde kalsın (dövüş duruşu) / bacağın yanında kalsın (gevşek duruş)
	var minf_ := 0.3 * _guard
	var d := (pos - chest).dot(fwd)
	if d < minf_:
		pos += fwd * (minf_ - d)
	var side_d := (pos - chest).dot(left)
	var mins := 0.24 * (1.0 - _guard)
	if side_d < mins:
		pos += left * (mins - side_d)
	_shield.global_transform = Transform3D(b, pos)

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
