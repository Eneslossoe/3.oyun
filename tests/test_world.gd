extends WorldBase
## Geliştirme testi: düz zemin, palus, dönen direk, dövüşçü. Ekran görüntüsü alıp çıkar.

var _t := 0.0
var _shots := 0
var f: Fighter

func build() -> void:
	B.ground(self, 80, B.mat("sand", 0.25))
	spawns["default"] = Transform3D(Basis(), Vector3(0, 0.1, 4))
	var pt := PalusTarget.new()
	add_child(pt)
	pt.position = Vector3(-1.2, 0, 1.6)
	var gp := GreatPole.new()
	add_child(gp)
	gp.position = Vector3(6, 0, -4)
	f = spawn_fighter(self, "murmillo", "Brennus", 3, Vector3(0.5, 0, 1.0), {}, "gladius", "scutum")
	f.rotation.y = 0
	var f2 := spawn_fighter(self, "hoplo", "Sitalkes", 2, Vector3(1.8, 0, 0.4), {}, "spatha", "aspis")
	f2.rotation.y = PI * 0.75
	B.prop(self, "brazier", Vector3(-3, 0, -1))
	B.fire(self, Vector3(-3, 0.9, -1))

func after_spawn() -> void:
	Game.time_min = 16 * 60

func _process(delta: float) -> void:
	super._process(delta)
	_t += delta
	if _t > 1.5 and _shots == 0:
		_shots = 1
		_shot("t1")
		player.vm.swing_light(1.2, 0)
	if _t > 1.85 and _shots == 1:
		_shots = 2
		_shot("t2")
	if _t > 3.0 and _shots == 2:
		_shots = 3
		player.vm.charge(1.0)
		player.vm.set_block(true)
		player.set_physics_process(false)
	if _t > 3.4 and _shots == 3:
		_shots = 4
		_shot("t3")
		# NPC yakın çekim
		player.global_position = Vector3(1.0, 0, -1.6)
		player.yaw = PI
		player.rotation.y = PI
		player.vm.visible = false
		f.rotation.y = PI
	if _t > 3.8 and _shots == 4:
		_shots = 5
		_shot("t4")
		get_tree().quit()

func _shot(n: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png("/tmp/claude-0/s/503277503505/scratchpad/%s.png" % n)
