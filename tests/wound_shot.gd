extends Node3D
## Geliştirme: yara izi (material_overlay) ve darbe sarsılması (Flinch) yakın çekim.
## xvfb-run godot --path . res://tests/wound_shot.tscn -- <önek> [model]
var out := "/tmp/ws"
var h: Humanoid
var cam: Camera3D
var frames := 0
var t0 := -1

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else out
	var model := a[1] if a.size() > 1 else "tiro"
	var e := B.environment(self)
	B.apply_time(e, 15.0)
	B.box(self, Vector3(30, 1, 30), Vector3(0, -0.5, 0), B.mat("sand", 0.25), true)
	h = Humanoid.new()
	add_child(h)
	h.setup(model)
	h.play("combat_idle")
	cam = Camera3D.new()
	cam.fov = 45
	add_child(cam)
	var fz := -1.0
	if OS.get_environment("SIDE") == "back":
		h.rotation.y = PI
		fz = 1.0
	if OS.get_environment("CAMSIDE") == "1":
		cam.look_at_from_position(Vector3(2.4, 1.3, 0.0), Vector3(0, 1.15, 0))
	else:
		cam.look_at_from_position(Vector3(0.0, 1.45, 2.2 * fz), Vector3(0, 1.2, 0))
	set_meta("fz", fz)

func _process(_d: float) -> void:
	frames += 1
	if frames == 30:
		# model önü -Z: yüzü kameraya (−Z yönünde) bakıyor; yaraları ön yüzeye koy
		var chest := h.bone_world("UpperChest")
		var arm := h.bone_world("LeftUpperArm")
		var leg := h.bone_world("RightUpperLeg")
		print("chest ", chest, " arm ", arm, " leg ", leg)
		for bp in [chest, arm, leg, h.bone_world("Head")]:
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.03
			sm.height = 0.06
			mi.mesh = sm
			var mm := StandardMaterial3D.new()
			mm.albedo_color = Color(0, 1, 0)
			mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mm.no_depth_test = true
			mi.material_override = mm
			add_child(mi)
			mi.global_position = bp
		var fz: float = get_meta("fz")
		h.add_wound(chest + Vector3(0.05, 0.0, 0.15 * fz), 0.1, Vector3(0, 0, -fz))
		h.add_wound(arm + Vector3(0, -0.05, 0.08 * fz), 0.07, Vector3(0, 0, -fz))
		h.add_wound(leg + Vector3(0, -0.1, 0.1 * fz), 0.08, Vector3(0, 0, -fz))
		print("skel scale ", h.skel.global_basis.get_scale(), " meshes ", h.mesh_instances.size())
		for m in h.mesh_instances:
			print("  mi ", m.name, " parent ", m.get_parent().name, " xf ", m.transform.origin, " ov ", m.material_overlay)
		var dbg := OS.get_environment("WOUND_DBG")
		for mi2 in get_children():
			if mi2 is MeshInstance3D and (mi2 as MeshInstance3D).mesh is SphereMesh:
				mi2.visible = OS.get_environment("MARKERS") == "1"
		if dbg == "mid":
			for w in h._wounds:
				w[2] = 0.3
		if dbg == "big":
			var arr := PackedVector4Array()
			arr.append(Vector4(0, 0, 0, 1000.0))
			for i in 7:
				arr.append(Vector4.ZERO)
			h._wound_mat.set_shader_parameter("wounds", arr)
			h.set_process(false)
	if frames == 60:
		get_viewport().get_texture().get_image().save_png(out + "_0.png")
		var fz2: float = get_meta("fz")
		h.flinch(Vector3(0, 0, -fz2), "torso", 1.5, Vector3(1, 0, 0))
		t0 = Time.get_ticks_msec()
	if t0 > 0:
		var t := (Time.get_ticks_msec() - t0) / 1000.0
		if frames == 61:
			get_viewport().get_texture().get_image().save_png(out + "_1.png")
		if frames == 63:
			get_viewport().get_texture().get_image().save_png(out + "_2.png")
		if frames == 66:
			get_viewport().get_texture().get_image().save_png(out + "_4.png")
		if t > 1.5:
			get_viewport().get_texture().get_image().save_png(out + "_3.png")
			get_tree().quit()
