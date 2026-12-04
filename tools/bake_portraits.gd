extends SceneTree
## Portreler: Meshy karakterleri baş-omuz çekimiyle (3/4 açı, ana + dolgu + kenar ışığı) çizilip
## assets/textures/portraits/<ad>.png olarak yazılır (256x256, saydam arka plan).
## Diyalog kutusu, gladyatör listesi ve karakter sayfası kullanır.
## Çalıştırma (ekran kartı gerekir): xvfb-run godot --path . --rendering-driver opengl3 --script res://tools/bake_portraits.gd

const SIZE := 256
## [dosya adı, model, ton] — okul arkadaşlarının tonu db.gd COMRADES ile aynı olmalı
const ENTRIES := [
	["doctore", "doctore", Color(1, 1, 1)],
	["lanista", "lanista", Color(1, 1, 1)],
	["guard", "guard", Color(1, 1, 1)],
	["townsman", "townsman", Color(1, 1, 1)],
	["townswoman", "townswoman", Color(1, 1, 1)],
	["murmillo", "murmillo", Color(1, 1, 1)],
	["hoplo", "hoplo", Color(1, 1, 1)],
	["tiro", "tiro", Color(1, 1, 1)],
]

var vp: SubViewport
var cam: Camera3D
var holder: Node3D
var list: Array = []
var idx := 0
var step := 0
var h

func _initialize() -> void:
	list = ENTRIES.duplicate()
	var db = load("res://scripts/data/db.gd")
	for c in db.COMRADES:
		list.append([String(c["name"]).to_lower(), c["model"], c.get("tint", Color(1, 1, 1))])
	vp = SubViewport.new()
	vp.size = Vector2i(SIZE * 2, SIZE * 2)
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.66, 0.6)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	# ana ışık: önden-soldan, sıcak; dolgu: sağdan, soğuk ve zayıf; kenar: arkadan
	for l in [[Vector3(-24, 212, 0), 1.25, Color(1.0, 0.9, 0.78)], [Vector3(-8, 140, 0), 0.32, Color(0.75, 0.82, 1.0)], [Vector3(-18, 25, 0), 0.9, Color(1.0, 0.85, 0.6)]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_energy = l[1]
		d.light_color = l[2]
		vp.add_child(d)
	cam = Camera3D.new()
	cam.fov = 22.0
	vp.add_child(cam)
	holder = Node3D.new()
	vp.add_child(holder)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/textures/portraits"))

func _pose() -> void:
	for c in holder.get_children():
		c.free()
	var e: Array = list[idx]
	var H = load("res://scripts/core/humanoid.gd")
	h = H.new()
	holder.add_child(h)
	h.setup(String(e[1]), e[2])
	h.set_foot_fix(false)
	h.anim.play("a/idle", 0.0)
	h.anim.seek(0.4, true)
	h.anim.pause()

func _frame() -> void:
	var sk: Skeleton3D = h.skel
	var hb := sk.find_bone("Head")
	var head: Vector3 = (sk.global_transform * sk.get_bone_global_pose(hb).origin) if hb >= 0 else Vector3(0, 1.62, 0)
	# yüz -Z yönünde: kamera önde, hafif sağda (3/4), göz hizasının az üstünde
	var look := head + Vector3(0, 0.03, 0)
	cam.position = head + Vector3(0.55, 0.12, -1.55)
	cam.look_at(look, Vector3.UP)

func _process(_d: float) -> bool:
	if idx >= list.size():
		print("[portre] %d portre yazıldı" % list.size())
		quit()
		return true
	match step:
		0:
			_pose()
			step = 1
		1:
			_frame()
			step = 2
		2, 3, 4:
			step += 1
		5:
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
			img.save_png("res://assets/textures/portraits/%s.png" % list[idx][0])
			idx += 1
			step = 0
	return false
