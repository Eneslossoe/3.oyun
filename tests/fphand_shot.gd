extends Node3D
## FPHand yakın çekim: pozlar × açılar.
var prefix := "/tmp/fph"
var cams := []
var hands := []
var poses := ["open", "grip", "fist", "handle"]
var views := [Vector3(0.12, 0.12, 0.3), Vector3(0.35, 0, -0.05), Vector3(-0.35, 0.05, -0.05), Vector3(0, 0.1, -0.35)]
var vi := 0
var stage := 0
var cam: Camera3D

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		prefix = args[0]
	if args.size() > 1:
		poses = Array(args[1].split(","))
	var e := B.environment(self)
	B.apply_time(e, 11.0)
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.62, 0.43, 0.31)
	skin.roughness = 0.6
	var org := ShaderMaterial.new()
	org.shader = load("res://assets/shaders/skin.gdshader")
	org.set_shader_parameter("tone", Color(0.6, 0.44, 0.34))
	for i in poses.size():
		var h := FPHand.new().build(false, skin, org)
		h.set_pose(poses[i])
		h.position = Vector3((i - (poses.size() - 1) * 0.5) * 0.25, 0, 0)
		add_child(h)
		hands.append(h)
		# kabza göstergesi
		var g := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.016
		cm.bottom_radius = 0.016
		cm.height = 0.16
		g.mesh = cm
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.2, 0.4, 0.9)
		g.material_override = gm
		if poses[i] in ["grip", "handle"]:
			h.grip.add_child(g)
	cam = Camera3D.new()
	cam.fov = 40
	add_child(cam)

func _process(_d: float) -> void:
	if vi >= views.size():
		get_tree().quit()
		return
	if stage == 0:
		var v: Vector3 = views[vi]
		cam.position = v * 3.2 + Vector3(0, 0, -0.06)
		cam.look_at(Vector3(0, 0, -0.06), Vector3.UP if absf(v.y) < 0.1 else Vector3(0, 0, -1))
		stage = 1
	elif stage < 4:
		stage += 1
	else:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [prefix, vi])
		vi += 1
		stage = 0
