class_name Horse
extends Node3D
## Ahır atı: Meshy'nin dört ayaklı iskeleti ve hareket kütüphanesinden boşta durma, kuyruk/kulak
## oynatma ve başı yere eğip otlama klipleri. Her at kendi sırasıyla, kendi hızında oynar; biri
## tımarlanırken sakinleşir (otlamaz, başını tımarlayana çevirir gibi durur).

const DIR := "res://assets/models/horse/"
## klip -> [dosya, ağırlık (seçilme sıklığı), en az tekrar, en çok tekrar]
const CLIPS := {
	"idle": ["anim_idle", 4.0, 2, 4],
	"idle2": ["anim_idle2", 2.0, 1, 2],
	"idle3": ["anim_idle3", 1.5, 1, 2],
	"idle4": ["anim_idle4", 1.5, 1, 1],
	"graze": ["anim_graze", 3.0, 1, 2],
}
const CALM := ["idle", "idle2"]

static var _lib: AnimationLibrary
static var _scene: PackedScene

var ap: AnimationPlayer
var _rng := RandomNumberGenerator.new()
var _cur := ""
var _left := 0 # bu klibin kalan tekrar sayısı
var _calm := 0.0 # tımarlanma: bu süre boyunca yalnız sakin klipler
var _size := 2.4
var _sfx_t := 0.0

static func library() -> AnimationLibrary:
	if _lib:
		return _lib
	_lib = AnimationLibrary.new()
	for key in CLIPS:
		var path: String = DIR + String(CLIPS[key][0]) + ".glb"
		if not ResourceLoader.exists(path):
			continue
		var src = load(path)
		if not (src is AnimationLibrary) or (src as AnimationLibrary).get_animation_list().is_empty():
			continue
		var a: Animation = (src as AnimationLibrary).get_animation((src as AnimationLibrary).get_animation_list()[0]).duplicate(true)
		a.loop_mode = Animation.LOOP_NONE
		_pin_root(a)
		_lib.add_animation(key, a)
	# otlama klibi başka bir hayvanın (geyik yavrusu) hareketi: boyun, baş, kulak, çene ve kuyruk
	# ondan alınır; gövde ve bacaklar atın kendi duruşundan (yoksa bacaklar tuhaf bükülür)
	if _lib.has_animation("graze") and _lib.has_animation("idle"):
		_compose(_lib.get_animation("graze"), _lib.get_animation("idle"))
	return _lib

const GRAZE_KEEP := ["neck", "head", "ear.", "jaw", "tail"]

static func _compose(g: Animation, idle: Animation) -> void:
	for t in range(g.get_track_count() - 1, -1, -1):
		var bone := String(g.track_get_path(t)).get_slice(":", 1)
		var keep := false
		for k in GRAZE_KEEP:
			if bone.begins_with(k):
				keep = true
				break
		if keep:
			continue
		var typ := g.track_get_type(t)
		var it := idle.find_track(g.track_get_path(t), typ)
		while g.track_get_key_count(t) > 0:
			g.track_remove_key(t, 0)
		if it < 0:
			g.remove_track(t)
			continue
		var tt := 0.0
		while tt <= g.length + 0.001:
			var ti := fmod(tt, idle.length)
			match typ:
				Animation.TYPE_ROTATION_3D:
					g.rotation_track_insert_key(t, tt, idle.rotation_track_interpolate(it, ti))
				Animation.TYPE_POSITION_3D:
					g.position_track_insert_key(t, tt, idle.position_track_interpolate(it, ti))
				Animation.TYPE_SCALE_3D:
					g.scale_track_insert_key(t, tt, idle.scale_track_interpolate(it, ti))
			tt += 1.0 / 15.0

## Kök kemiğin yatay kaymasını sıfırla: at bölmesinde yerinde dursun.
static func _pin_root(a: Animation) -> void:
	for t in a.get_track_count():
		if a.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		if not String(a.track_get_path(t)).ends_with(":root"):
			continue
		var n := a.track_get_key_count(t)
		if n == 0:
			continue
		var first: Vector3 = a.track_get_key_value(t, 0)
		for k in n:
			var v: Vector3 = a.track_get_key_value(t, k)
			a.track_set_key_value(t, k, Vector3(first.x, v.y, first.z))

## `size`: en uzun boyut (metre, burundan kuyruğa). Model +Z'ye bakar.
static func make(parent: Node, pos: Vector3, rot_y: float, size: float = 2.4, seed: int = 0) -> Horse:
	var h := Horse.new()
	h.name = "Horse"
	h.position = pos
	h.rotation.y = rot_y
	h._rng.seed = seed
	parent.add_child(h)
	h._build(size)
	return h

func _build(size: float) -> void:
	_size = size
	_sfx_t = _rng.randf_range(4.0, 14.0)
	if _scene == null:
		_scene = load(DIR + "horse_rig.glb")
	var inst: Node3D = _scene.instantiate()
	add_child(inst)
	var aabb := AABB()
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		aabb = (m as MeshInstance3D).get_aabb()
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var s := size / maxf(maxf(aabb.size.x, aabb.size.z), aabb.size.y)
	inst.scale = Vector3.ONE * s
	var c := aabb.get_center()
	inst.position = Vector3(-c.x * s, -aabb.position.y * s, -c.z * s)
	ap = AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	inst.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library("", library())
	ap.animation_finished.connect(_on_finished)
	# çarpışma: gövde kutusu (oyuncu atın içinden geçmesin)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(aabb.size.x * s, aabb.size.y * s, aabb.size.z * s * 0.8)
	cs.shape = bx
	cs.position = Vector3(0, aabb.size.y * s * 0.5, 0)
	sb.add_child(cs)
	add_child(sb)
	# atlar aynı anda aynı hareketi yapmasın
	_next(true)
	if ap.current_animation != "":
		ap.seek(_rng.randf() * ap.current_animation_length, true)

func _process(delta: float) -> void:
	if _calm > 0.0:
		_calm -= delta
	# ara sıra burun çekme, kişneme ya da toynak vurma (yalnız yakındaysan duyulur)
	_sfx_t -= delta
	if _sfx_t <= 0.0:
		_sfx_t = _rng.randf_range(9.0, 22.0)
		var cam := get_viewport().get_camera_3d()
		if cam and cam.global_position.distance_to(global_position) < 22.0:
			var r := _rng.randf()
			if r < 0.55:
				Sfx.play_at("snort", head_pos(), -6.0, 20.0)
			elif r < 0.85:
				Sfx.play_at("hoof", global_position + Vector3(0, 0.1, 0), -4.0, 16.0)
			else:
				Sfx.play_at("horse", head_pos(), -8.0, 30.0)

## Başın yaklaşık dünya konumu (ses için): gövdenin önünde, yukarıda.
func head_pos() -> Vector3:
	return global_transform * Vector3(0, _size * 0.62, _size * 0.42)

## Tımarlanırken çağrılır: at bir süre sakin durur (başını yemliğe eğmez).
func calm(seconds: float) -> void:
	_calm = maxf(_calm, seconds)
	if _cur == "graze" and ap:
		_cur = ""
		_left = 0
		_next(false)

func _on_finished(_n: StringName) -> void:
	_next(false)

func _next(first: bool) -> void:
	if ap == null or not ap.has_animation("idle"):
		return
	if _left <= 0 or _cur == "" or (_calm > 0.0 and not CALM.has(_cur)):
		_cur = _pick()
		var c: Array = CLIPS[_cur]
		_left = _rng.randi_range(int(c[2]), int(c[3]))
	_left -= 1
	ap.speed_scale = _rng.randf_range(0.85, 1.1)
	ap.play(_cur, 0.0 if first else 0.45)

func _pick() -> String:
	var total := 0.0
	var opts: Array = []
	for k in CLIPS:
		if not ap.has_animation(k):
			continue
		if _calm > 0.0 and not CALM.has(k):
			continue
		if k == _cur and opts.size() > 0:
			continue
		opts.append(k)
		total += float(CLIPS[k][1])
	var r := _rng.randf() * total
	for k in opts:
		r -= float(CLIPS[k][1])
		if r <= 0.0:
			return k
	return opts[0] if not opts.is_empty() else "idle"
