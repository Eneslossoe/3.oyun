extends Node
## 3B ağaç modellerinden uzak mesafe kesitleri (çapraz düzlem dokusu) pişirir:
## assets/textures/trees/<tür>.png (saydam arka plan, yalnız ortam ışığı: gölgelendirmeyi oyundaki
## foliage.gdshader yapar). Sonunda build.gd TREES tablosuna girecek değerleri yazdırır.
## Çalıştırma: xvfb-run godot --path . --rendering-driver opengl3 res://tools/bake_trees.tscn

const KINDS := {"pine": 512, "stone_pine": 512, "oak": 512, "oleander": 256}
const RES := 1024
var vp: SubViewport
var cam: Camera3D
var mi: MeshInstance3D
var order: Array = []
var idx := 0
var frames := 0
var ortho := 1.0
var center := Vector3.ZERO

func _ready() -> void:
	order = KINDS.keys()
	vp = SubViewport.new()
	vp.size = Vector2i(RES, RES)
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	mi = MeshInstance3D.new()
	vp.add_child(mi)
	_setup()

func _setup() -> void:
	var kind: String = order[idx]
	mi.mesh = B.tree3d_mesh(kind)
	var ms := B.tree3d_mats(kind, 100000.0)
	mi.set_surface_override_material(0, ms[0])
	mi.set_surface_override_material(1, ms[1])
	var bb: AABB = mi.mesh.get_aabb()
	center = bb.get_center()
	ortho = maxf(bb.size.x, bb.size.y) * 1.02
	cam.size = ortho
	cam.position = Vector3(center.x, center.y, 60.0)
	cam.look_at(Vector3(center.x, center.y, 0.0))
	cam.make_current()
	for m in ms:
		(m as ShaderMaterial).set_shader_parameter("view_pos", cam.position)
	frames = 0

func _process(_d: float) -> void:
	frames += 1
	if frames < 6:
		return
	var kind: String = order[idx]
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var used := img.get_used_rect()
	var ppm := float(RES) / ortho
	var x0w := center.x - ortho * 0.5
	var ytop := center.y + ortho * 0.5
	var trunk_px := (0.0 - x0w) * ppm
	var crop := img.get_region(used)
	var top_w := ytop - used.position.y / ppm
	var h_eff := top_w + 0.1
	var w_m := used.size.x / ppm
	var tc := (trunk_px - used.position.x) / used.size.x
	# zemin altına taşan gövde dibi kırpılsın: alt kenar y=-0.1 olsun
	var bottom_w := ytop - (used.position.y + used.size.y) / ppm
	var th: int = KINDS[kind]
	var tw: int = maxi(4, int(round(float(th) * used.size.x / used.size.y / 4.0)) * 4)
	crop.resize(tw, th, Image.INTERPOLATE_LANCZOS)
	crop.fix_alpha_edges()
	var path := ProjectSettings.globalize_path("res://assets/textures/trees/%s.png" % kind)
	crop.save_png(path)
	print("[bake] %s: \"%s\": [%.1f, %.3f, %.3f, 3, crown, tint, r]  alt=%.2f  boyut=%dx%d" % [kind, kind, h_eff, w_m / h_eff, tc, bottom_w, tw, th])
	idx += 1
	if idx >= order.size():
		get_tree().quit()
		return
	_setup()
