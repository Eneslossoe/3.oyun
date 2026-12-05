extends Node3D
## Geliştirme: ahır atının kliplerinden kareler (yandan). xvfb-run godot --path . res://tests/horse_shot.tscn -- <önek>
var out := "/tmp/horse"
var h: Horse
var cam: Camera3D
var clips := ["idle", "idle2", "idle3", "idle4", "graze"]
var ci := 0
var fi := 0
var t := 0.0
const FR := [0.0, 0.3, 0.55, 0.8]

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else out
	B.environment(self)
	B.box(self, Vector3(40, 1, 40), Vector3(0, -0.5, 0), B.mat("dry_grass", 0.25))
	h = Horse.make(self, Vector3.ZERO, 0.0, 2.4, 1)
	cam = Camera3D.new()
	cam.fov = 50
	add_child(cam)
	cam.look_at_from_position(Vector3(4.2, 1.4, 0.4), Vector3(0, 1.0, 0.2))
	h.ap.speed_scale = 0.0

func _process(d: float) -> void:
	t += d
	if t < 0.4:
		return
	t = 0.0
	if fi > 0 or ci > 0:
		var k := ci * FR.size() + fi - 1
		get_viewport().get_texture().get_image().save_png("%s_%02d.png" % [out, k])
	if ci >= clips.size():
		get_tree().quit()
		return
	var an: String = clips[ci]
	h.ap.play(an, 0.0)
	h.ap.speed_scale = 0.0
	h.ap.seek(h.ap.current_animation_length * FR[fi], true)
	fi += 1
	if fi >= FR.size():
		fi = 0
		ci += 1
