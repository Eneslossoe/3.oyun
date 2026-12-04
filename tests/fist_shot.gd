extends Node3D
## Geliştirme: NPC yumruk/kabza tutuşu ve kalkan yerleşimi yakın çekimleri.
## xvfb-run godot --path . res://tests/fist_shot.tscn -- <çıktı_öneki> [avuç_işareti]
var out := "/tmp/fist"
var hs: Array = []
var cam: Camera3D
var t := 0.0
var shot := 0
var views: Array = []
const SETS := [
	["tiro", "rudis", "wicker", "combat_idle", 0.3],
	["tiro", "gladius", "parma", "idle", 0.3],
	["murmillo", "gladius", "scutum", "combat_idle", 0.3],
	["hoplo", "spatha", "aspis", "fight_walk", 0.4],
	["tiro", "fists", "none", "combat_idle", 0.3],
	["hoplo", "kopis", "parma", "block", 0.5],
]

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else out
	if a.size() > 1:
		Humanoid.fist_palm = float(a[1])
	var w := self
	B.environment(w)
	B.box(w, Vector3(40, 1, 40), Vector3(0, -0.5, 0), B.color_mat(Color(0.7, 0.6, 0.45)))
	var x := 0.0
	for s in SETS:
		var h := Humanoid.new()
		w.add_child(h)
		h.setup(s[0])
		h.position = Vector3(x, 0, 0)
		h.hold_weapon(Gear.weapon(s[1]))
		h.hold_shield(Gear.shield(s[2]))
		h.play(s[3], 0.0)
		hs.append([h, s[4]])
		x += 3.0
	cam = Camera3D.new()
	cam.fov = 40
	w.add_child(cam)
	if a.size() > 2 and a[2] == "close":
		for off in [Vector3(0.3, 0, 0), Vector3(-0.3, 0, 0), Vector3(0, 0.3, 0.01), Vector3(0, 0, 0.3), Vector3(0, 0, -0.3), Vector3(0, -0.3, 0.01)]:
			views.append([4, "RightHand", off])
		return
	# her biri için: sağ el yakın, sol el/kalkan yakın, tam boy önden
	for i in SETS.size():
		views.append([i, "RightHand", Vector3(0.35, 0.12, -0.45)])
		views.append([i, "LeftHand", Vector3(-0.5, 0.2, -0.6)])
		views.append([i, "", Vector3(1.2, 0.3, -2.6)])

func _process(d: float) -> void:
	t += d
	for e in hs:
		var h: Humanoid = e[0]
		h.anim.seek(h.anim.current_animation_length * e[1], true)
		h.anim.pause()
	if t < 1.0:
		return
	if shot > 0:
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [out, shot - 1])
	if shot >= views.size():
		get_tree().quit()
		return
	var v: Array = views[shot]
	var h: Humanoid = hs[v[0]][0]
	var target := h.global_position + Vector3(0, 1.1, 0)
	if v[1] != "":
		var sk := h.skel
		target = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(v[1]))).origin
		cam.fov = 35 if v[2].length() > 0.4 else 28
	else:
		cam.fov = 40
	cam.look_at_from_position(target + v[2], target)
	shot += 1
	t = 0.85
