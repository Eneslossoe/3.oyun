extends SceneTree
## Seyirci atlası: Meshy kasabalıları (oturan / tezahürat eden pozlarda) dik açıdan çizilip
## 8x4 hücreli (her hücre 128x256 piksel = 1.1 m x 2.2 m) bir dokuya yazılır.
## Satır düzeni: varyant v (model+ton), kare f (0-1 oturuş, 2-3 tezahürat) -> hücre v*4+f.
## Çalıştırma (ekran kartı gerekir): xvfb-run godot --path . --rendering-driver opengl3 --script res://tools/bake_crowd.gd

const CW := 128
const CH := 256
const COLS := 8
const ROWS := 4
const VARIANTS := [
	["townsman", Color(1, 1, 1)], ["townswoman", Color(1, 1, 1)], ["lanista", Color(1, 1, 1)],
	["townsman", Color(0.8, 0.86, 1.0)], ["townswoman", Color(1.0, 0.84, 0.78)], ["doctore", Color(1.0, 0.95, 0.88)],
	["guard", Color(1, 1, 1)], ["townsman", Color(1.0, 0.9, 0.74)],
]
const FRAMES := [["sit", 0.4], ["sit", 1.6], ["cheer", 0.35], ["cheer", 0.9]]

var vp: SubViewport
var cam: Camera3D
var holder: Node3D
var atlas: Image
var cell := 0
var step := 0
var h # Humanoid

func _initialize() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(CW * 2, CH * 2) # 2x çiz, sonra küçült (kenar yumuşatma)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.76, 0.72)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 160, 0)
	sun.light_energy = 0.85
	vp.add_child(sun)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.2 # dikey 2.2 m (kollar havada da sığsın)
	vp.add_child(cam)
	holder = Node3D.new()
	vp.add_child(holder)
	atlas = Image.create(CW * COLS, CH * ROWS, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))

func _pose() -> void:
	for c in holder.get_children():
		c.free()
	var v: Array = VARIANTS[cell / 4]
	var f: Array = FRAMES[cell % 4]
	var H = load("res://scripts/core/humanoid.gd")
	h = H.new()
	holder.add_child(h)
	h.setup(String(v[0]), v[1])
	h.set_foot_fix(false)
	h.anim.play("a/" + String(f[0]), 0.0)
	h.anim.seek(float(f[1]), true)
	h.anim.pause()
	# kamerayı kalçaya göre ortala; çerçevenin altı = ayak tabanı (0), üstü 2 m
	var sk: Skeleton3D = h.skel
	var hips := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Hips")).origin
	cam.position = Vector3(hips.x, 1.1, hips.z - 6.0)
	cam.rotation = Vector3(0, PI, 0) # +Z'ye bak (karakterin yüzü -Z'de)

func _process(_d: float) -> bool:
	if cell >= VARIANTS.size() * FRAMES.size():
		atlas.generate_mipmaps()
		atlas.clear_mipmaps()
		atlas.save_png("res://assets/textures/crowd/crowd_atlas.png")
		print("[crowd] atlas yazıldı: ", VARIANTS.size() * FRAMES.size(), " hücre")
		quit()
		return true
	match step:
		0:
			_pose()
			step = 1
		1, 2, 3:
			step += 1
		4:
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.resize(CW, CH, Image.INTERPOLATE_LANCZOS)
			var cx := (cell % COLS) * CW
			var cy := (cell / COLS) * CH
			atlas.blit_rect(img, Rect2i(0, 0, CW, CH), Vector2i(cx, cy))
			cell += 1
			step = 0
	return false
