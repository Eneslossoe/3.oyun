extends Node3D
## Geliştirme: silah/kalkan tutuşu görsel testi. Çıktı: scratchpad/grip_<i>.png
const OUT := "/tmp/claude-0/s/503277503505/scratchpad/grip_%d.png"
var cam: Camera3D
var t := 0.0
var shot := 0
var hs: Array = []
const SETS := [
	["tiro", "rudis", "wicker", "idle", 0.3],
	["tiro", "rudis", "wicker", "combat_idle", 0.3],
	["tiro", "rudis", "wicker", "fight_walk", 0.3],
	["tiro", "rudis", "wicker", "attack", 0.45],
	["tiro", "rudis", "wicker", "slash", 0.45],
	["murmillo", "gladius", "scutum", "combat_idle", 0.3],
	["hoplo", "spatha", "aspis", "combat_idle", 0.3],
	["hoplo", "kopis", "parma", "block", 0.5],
]
var VIEWS := [
	[], [], [], [], [], [], [], [],
	[Vector3(0, 1.4, -6.5), Vector3(0, 1.0, 0)],
	[Vector3(7.5, 1.5, -1.0), Vector3(0, 1.0, 0)],
	[Vector3(-2.2, 1.5, -2.2), Vector3(-2.6, 1.0, 0)],
	[Vector3(2.6, 1.5, -2.4), Vector3(2.0, 1.0, 0)],
]

func _ready() -> void:
	B.environment(self)
	B.box(self, Vector3(40, 1, 40), Vector3(0, -0.5, 0), B.color_mat(Color(0.7, 0.6, 0.45)))
	var x := -((SETS.size() - 1) * 1.3) / 2.0
	for s in SETS:
		var h := Humanoid.new()
		add_child(h)
		h.setup(s[0])
		h.position = Vector3(x, 0, 0)
		h.hold_weapon(Gear.weapon(s[1]))
		h.hold_shield(Gear.shield(s[2]))
		h.play(s[3], 0.0)
		hs.append([h, s[3], s[4]])
		x += 1.3
	cam = Camera3D.new()
	cam.fov = 50
	add_child(cam)

func _process(d: float) -> void:
	t += d
	for e in hs:
		var h: Humanoid = e[0]
		h.anim.seek(h.anim.current_animation_length * e[2], true)
		h.anim.pause()
	if t < 1.0:
		return
	if shot > 0:
		get_viewport().get_texture().get_image().save_png(OUT % (shot - 1))
	if shot >= VIEWS.size():
		get_tree().quit()
		return
	var v: Array = VIEWS[shot]
	if shot < 8:
		var h: Humanoid = hs[shot][0]
		cam.look_at_from_position(h.position + Vector3(1.5, 1.45, -1.7), h.position + Vector3(0, 1.0, 0))
	else:
		cam.look_at_from_position(v[0], v[1])
	cam.fov = 50 if shot >= 8 else 40
	shot += 1
	t = 0.7
