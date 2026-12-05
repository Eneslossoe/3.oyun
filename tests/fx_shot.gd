extends Node3D
## Geliştirme: darbe efektleri (kan, kıvılcım, kıymık, toz, kumda kan) kareleri.
## xvfb-run godot --path . res://tests/fx_shot.tscn -- <önek>
var out := "/tmp/fx"
var shots := [0.03, 0.08, 0.16, 0.3, 0.6, 1.4]
var si := 0
var t0 := -1
var frames := 0
var cam: Camera3D

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else out
	var e := B.environment(self)
	B.apply_time(e, 15.0)
	B.box(self, Vector3(30, 1, 30), Vector3(0, -0.5, 0), B.mat("sand", 0.25), true)
	cam = Camera3D.new()
	cam.fov = 60
	add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.5, 2.6), Vector3(0, 0.9, 0))

func _fire() -> void:
	Fx.blood(Vector3(-1.0, 1.3, 0), Vector3(1, 0, 0.4), 1.6)
	Fx.sparks(Vector3(0, 1.3, 0), Vector3(0, 0.3, 1), 1.3)
	Fx.splinters(Vector3(1.0, 1.3, 0), Vector3(0, 0.2, 1), false)
	Fx.dust(Vector3(0.3, 0.05, -0.6), 1.5)
	Fx.flesh(Vector3(1.6, 1.4, -0.5), Vector3(-1, 0, 0), "rudis", 1.0)

func _process(_delta: float) -> void:
	frames += 1
	if frames == 20:
		_fire()
		t0 = Time.get_ticks_msec()
	if t0 < 0:
		return
	var t := (Time.get_ticks_msec() - t0) / 1000.0
	if si < shots.size() and t >= shots[si]:
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [out, si])
		si += 1
	if si >= shots.size():
		get_tree().quit()
