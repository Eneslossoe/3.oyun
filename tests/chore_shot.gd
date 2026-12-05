extends Node3D
## Geliştirme: günlük iş animasyonları (tımar, yemek, tuvalet) kareleri.
## xvfb-run godot --path . res://tests/chore_shot.tscn -- <önek>
var out := "/tmp/chore"
var hs: Array = []
var cams: Array = []
var anims := ["groom", "eat", "toilet"]
var fi := 0
var t := 0.0
const FR := [0.1, 0.35, 0.6, 0.85]
var cam: Camera3D
var side := 0

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else out
	B.environment(self)
	B.box(self, Vector3(40, 1, 40), Vector3(0, -0.5, 0), B.mat("dry_grass", 0.25))
	for i in anims.size():
		var h := Humanoid.new()
		add_child(h)
		h.setup("tiro")
		h.position = Vector3(i * 1.6 - 1.6, 0, 0)
		h.set_foot_fix(anims[i] == "groom")
		hs.append(h)
		# oyundaki gibi aletler (comrade.gd ile aynı yerleşim)
		h.stow_gear(true)
		match anims[i]:
			"groom":
				var o := Vector3(0, -0.03, -0.02)
				if a.size() > 2:
					var f := a[2].split(",")
					o = Vector3(float(f[0]), float(f[1]), float(f[2]))
				h.hold_prop("Right", Gear.brush(), Vector3(-PI * 0.5, 0, 0), o)
			"eat":
				h.hold_prop("Left", Gear.bowl(), Vector3.ZERO, Vector3(0, 0, 0.03), true)
				h.hold_prop("Right", Gear.spoon(), Vector3(0, 0, -PI * 0.5))
	cam = Camera3D.new()
	cam.fov = float(a[1]) if a.size() > 1 else 45.0
	add_child(cam)

func _process(d: float) -> void:
	t += d
	if t < 0.35:
		return
	t = 0.0
	if fi > 0:
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [out, fi - 1])
	if fi >= FR.size() * 2:
		get_tree().quit()
		return
	var k := fi % FR.size()
	var front := fi < FR.size()
	for i in anims.size():
		var h: Humanoid = hs[i]
		h.play(anims[i], 0.0)
		h.anim.speed_scale = 0.0
		h.anim.seek(h.anim.current_animation_length * FR[k], true)
	if front:
		cam.look_at_from_position(Vector3(0, 1.3, -5.2), Vector3(0, 0.9, 0))
	else:
		cam.look_at_from_position(Vector3(-5.0, 1.3, -1.2), Vector3(0, 0.9, 0))
	fi += 1
