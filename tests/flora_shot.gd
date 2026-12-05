extends Node3D
## Geliştirme: ağaç türlerinin ve zemin örtüsünün yakın/orta çekimleri.
## xvfb-run godot --path . res://tests/flora_shot.tscn -- <çıktı_öneki> [saat]
var out := "/tmp/flora"
var cam: Camera3D
var world: Node3D
var t := 0.0
var shot := -1
var env := {}
const VIEWS := [
	[Vector3(0, 1.7, 24), Vector3(0, 5, 0)],
	[Vector3(-12, 1.6, 9), Vector3(-9, 5, 0)],
	[Vector3(9, 1.6, 9), Vector3(9, 4.5, 0)],
	[Vector3(-2, 1.7, 7), Vector3(-1, 1.2, -2)],
	[Vector3(30, 14, 34), Vector3(0, 3, 0)],
	[Vector3(4, 1.0, 4), Vector3(14, 9, -6)],
	[Vector3(-3, 1.4, 22), Vector3(-8, 0.2, 15)],
	[Vector3(-20, 1.2, 10), Vector3(-26, 0.4, 2)],
	[Vector3(0, 1.7, 26), Vector3(0, 5, 10)],
	[Vector3(-3, 1.1, 23.5), Vector3(-3, 0.6, 19)],
]

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else out
	var hour := float(a[1]) if a.size() > 1 else 10.0
	world = self
	env = B.environment(world)
	B.apply_time(env, hour)
	B.ground(world, 200, B.terrain_mat())
	B.prop(world, "pine", Vector3(-9, 0, 0), 0.3, 1.0)
	B.prop(world, "stone_pine", Vector3(9, 0, -2), 1.0, 1.0)
	B.prop(world, "oak", Vector3(0, 0, -6), 2.0, 1.0)
	B.prop(world, "oleander", Vector3(-1, 0, -1), 0.0, 1.0)
	B.prop(world, "olive", Vector3(3, 0, 3), 0.4, 1.0)
	B.prop(world, "pine", Vector3(-16, 0, -8), 1.3, 1.1)
	B.prop(world, "pine", Vector3(-20, 0, 3), 2.3, 0.9)
	B.prop(world, "stone_pine", Vector3(18, 0, -10), 4.0, 1.1)
	Flora.clear()
	Flora.pond(world, Vector2(-8, 16), 4.5, 3)
	Flora.cover(world, Rect2(-40, -40, 80, 80), func(x: float, z: float) -> Vector4:
		if Flora.in_water(Vector3(x, 0, z)):
			return Vector4.ZERO
		return Vector4(1.0, 0.8 if x < 0.0 else 0.3, 0.4, 0.9 if x < -14.0 else 0.0), 7)
	Fauna.clear()
	Fauna.flock(world, "crow", Vector3(0, 0, 12), 9, 9.0, 5.0, 5)
	Fauna.flock(world, "gull", Vector3(10, 0, 0), 5, 14.0, 9.0, 6)
	Fauna.butterflies(world, [Vector3(-3, 0, 19)], 12, 10)
	Fauna.fireflies(world, Vector3(-8, 0, 16), 30, 7.0, 11)
	Fauna.set_daylight(B.apply_time(env, hour))
	cam = Camera3D.new()
	cam.fov = 62
	world.add_child(cam)
	cam.make_current()

func _process(d: float) -> void:
	t += d
	B.update_lod_view(cam.global_position)
	if t < 1.2:
		return
	if shot >= 0:
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [out, shot])
	shot += 1
	if shot >= VIEWS.size():
		get_tree().quit()
		return
	cam.global_position = VIEWS[shot][0]
	cam.look_at(VIEWS[shot][1])
	t = 0.6
