extends Node3D
## Geliştirme: 3B ağaçların yakın/orta çekimleri.
## xvfb-run godot --path . res://tests/tree_shot.tscn -- <çıktı_öneki>
var out := "/tmp/tree"
var cam: Camera3D
var t := 0.0
var shot := 0
## [kamera konumu, bakılan nokta]
const VIEWS := [
	[Vector3(0, 1.7, 16), Vector3(0, 3, 0)],
	[Vector3(-9, 1.6, 4.5), Vector3(-6, 2.6, 0)],
	[Vector3(-6.5, 1.5, 1.2), Vector3(-6, 4.0, 0)],
	[Vector3(10, 6, 12), Vector3(0, 2, 0)],
	[Vector3(4, 1.4, 6), Vector3(6, 0.8, 0)],
	[Vector3(-2, 1.6, 8), Vector3(0, 5, 0)],
]

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else out
	B.environment(self)
	B.box(self, Vector3(80, 1, 80), Vector3(0, -0.5, 0), B.mat("dry_grass", 0.25))
	B.prop(self, "olive", Vector3(-6, 0, 0), 0.4, 1.0)
	B.prop(self, "cypress", Vector3(0, 0, 0), 0.0, 1.0)
	B.prop(self, "bush", Vector3(6, 0, 0), 0.0, 1.0)
	B.prop(self, "olive", Vector3(-3, 0, -9), 2.0, 1.2)
	B.prop(self, "cypress", Vector3(4, 0, -8), 0.0, 0.9)
	cam = Camera3D.new()
	cam.fov = 60
	add_child(cam)

func _process(d: float) -> void:
	t += d
	if t < 1.0:
		return
	if shot > 0:
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [out, shot - 1])
	if shot >= VIEWS.size():
		get_tree().quit()
		return
	cam.global_position = VIEWS[shot][0]
	cam.look_at(VIEWS[shot][1])
	cam.make_current()
	shot += 1
	t = 0.7
