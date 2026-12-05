extends Node3D
## Birinci şahıs iş pozlarını ayarlamak için: her çekim "R=wx,wy,wz,ex,ey,ez,roll,hx,hy,hz|L=..." ile
## kolları verilen poza koyar (chore aletleri takılıyken).
## Kullanım: godot --path . res://tests/vm_pose_shot.tscn -- <önek> <chore> "<çekim1>;<çekim2>..."
var cam: Camera3D
var vm: Viewmodel
var shots: PackedStringArray
var prefix := "/tmp/vmp"
var kind := "groom"
var i := 0
var t := 0.0

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	prefix = args[0]
	kind = args[1]
	shots = args[2].split(";")
	var e := B.environment(self)
	B.apply_time(e, 11.0)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	fl.mesh = pm
	add_child(fl)
	cam = Camera3D.new()
	cam.fov = 75.0
	cam.near = 0.03
	cam.position = Vector3(0, 1.65, 0)
	add_child(cam)
	vm = Viewmodel.new()
	cam.add_child(vm)

func _parse(s: String) -> Array:
	var v := s.split(",")
	var f: Array = []
	for x in v:
		f.append(float(x))
	return Viewmodel._pose(Vector3(f[0], f[1], f[2]), Vector3(f[3], f[4], f[5]), f[6], Vector3(f[7], f[8], f[9]))

func _process(delta: float) -> void:
	t += delta
	if t < 0.6:
		return
	if i == 0 and vm.chore_kind == "":
		vm.chore(kind)
		t = 0.0
		return
	if i >= shots.size():
		get_tree().quit()
		return
	vm._kill_r()
	vm._kill_l()
	for part in shots[i].split("|"):
		if part.begins_with("R="):
			vm._apply(vm.right, vm.hand_r, _parse(part.substr(2)))
		elif part.begins_with("L="):
			vm._apply(vm.left, vm.hand_l, _parse(part.substr(2)))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%d.png" % [prefix, i])
	i += 1
