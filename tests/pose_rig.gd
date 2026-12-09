extends Node3D
## Geliştirme: bir Humanoid'i verilen animasyonlarla çizip kare kare görüntü al.
## Argümanlar (-- sonrası): çıktı_klasörü model silah kalkan anim1,anim2 açı1,açı2 [zamanlar]
## Örn: -- /tmp/x murmillo gladius scutum breath,idle 0,180 0.5,1.5,2.5

var out := "/tmp"
var model := "murmillo"
var weapon := "gladius"
var shield := "scutum"
var anims: PackedStringArray = ["idle"]
var angles: PackedStringArray = ["0"]
var times: PackedStringArray = ["0.6", "1.6", "2.6", "3.6"]
var h: Humanoid
var cam: Camera3D
var ai := 0
var ti := 0
var t := 0.0
var started := false

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: model = a[1]
	if a.size() > 2: weapon = a[2]
	if a.size() > 3: shield = a[3]
	if a.size() > 4: anims = a[4].split(",")
	if a.size() > 5: angles = a[5].split(",")
	if a.size() > 6: times = a[6].split(",")
	var w := Node3D.new()
	add_child(w)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.42, 0.44, 0.48)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.6, 0.65)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	w.add_child(sun)
	var floor_ := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(8, 8)
	floor_.mesh = pm
	w.add_child(floor_)
	if OS.get_environment("POSE_Q") != "":
		Game.settings["quality"] = int(OS.get_environment("POSE_Q"))
	h = Humanoid.new()
	w.add_child(h)
	h.setup(model)
	if weapon != "" and weapon != "none" and weapon != "fists":
		h.hold_weapon(Gear.weapon(weapon))
	if shield != "" and shield != "none":
		h.hold_shield(Gear.shield(shield, false))
	if weapon == "fists":
		h.hold_weapon(Gear.weapon("fists"))
	cam = Camera3D.new()
	cam.fov = 40
	w.add_child(cam)
	_set_view()

func _set_view() -> void:
	var ang := deg_to_rad(float(angles[ai % angles.size()]))
	var d := Vector3(sin(ang), 0, -cos(ang)) # 0 = karşıdan (yüz -Z'de)
	var dist := float(OS.get_environment("POSE_DIST")) if OS.get_environment("POSE_DIST") != "" else 3.4
	var cy := float(OS.get_environment("POSE_CAMY")) if OS.get_environment("POSE_CAMY") != "" else 1.15
	cam.position = Vector3(0, cy, 0) + d * dist
	var ly := float(OS.get_environment("POSE_LOOKY")) if OS.get_environment("POSE_LOOKY") != "" else 1.0
	cam.look_at(Vector3(0, ly, 0), Vector3.UP)

func _process(delta: float) -> void:
	if not started:
		var an: String = anims[ai / angles.size()]
		h.play(an, 0.0)
		started = true
		t = 0.0
		_set_view()
		return
	t += delta
	var bn := OS.get_environment("POSE_BONE")
	if bn != "":
		var bw: Vector3 = h.bone_world(bn)
		if bw != Vector3.INF:
			var ang := deg_to_rad(float(angles[ai % angles.size()]))
			var dd := Vector3(sin(ang), 0.35, -cos(ang)).normalized()
			cam.position = bw + dd * float(OS.get_environment("POSE_DIST"))
			cam.look_at(bw, Vector3.UP)
	if t >= float(times[ti]):
		var an2: String = anims[ai / angles.size()]
		get_viewport().get_texture().get_image().save_png("%s/%s_%s_%d.png" % [out, an2, angles[ai % angles.size()], ti])
		ti += 1
		if ti >= times.size():
			ti = 0
			ai += 1
			started = false
			if ai >= anims.size() * angles.size():
				get_tree().quit()
				return
