extends Node3D
## Birinci şahıs kollarının görüntüsü: farklı teçhizat ve pozlar.
## Kullanım: godot --path . res://tests/hands_shot.tscn -- <çıktı_öneki>
var cam: Camera3D
var vm: Viewmodel
var shots := [
	["armed", "rudis", "wicker", ""],
	["armed_block", "rudis", "wicker", "block"],
	["armed_swing", "rudis", "wicker", "swing"],
	["armed_charge", "rudis", "wicker", "charge"],
	["gladius", "gladius", "parma", ""],
	["fists", "fists", "none", ""],
	["fists_block", "fists", "none", "block"],
	["fists_jab", "fists", "none", "swing"],
	["fists_cross", "fists", "none", "swing2"],
	["fists_hook", "fists", "none", "heavy"],
	["rudis_noshield", "rudis", "none", ""],
	["p_wind", "rudis", "wicker", "pose:P_R_WIND"],
	["p_slash", "rudis", "wicker", "pose:P_R_SLASH"],
	["p_wind2", "rudis", "wicker", "pose:P_R_WIND2"],
	["p_slash2", "rudis", "wicker", "pose:P_R_SLASH2"],
	["p_high", "rudis", "wicker", "pose:P_R_HIGH"],
	["p_chop", "rudis", "wicker", "pose:P_R_CHOP"],
	["p_cock", "fists", "none", "pose:P_R_COCK"],
	["p_wind_l", "rudis", "wicker", "pose:P_R_WIND_L"],
	["p_slash_l", "rudis", "wicker", "pose:P_R_SLASH_L"],
	["p_draw", "rudis", "wicker", "pose:P_R_DRAW"],
	["p_thrust", "rudis", "wicker", "pose:P_R_THRUST"],
	["p_hook", "fists", "none", "pose:P_R_HOOK"],
	["p_upper", "fists", "none", "pose:P_R_UPPER"],
	["groom_a", "rudis", "wicker", "chore:groom:0.4"],
	["groom_b", "rudis", "wicker", "chore:groom:0.78"],
	["eat_dip", "rudis", "wicker", "chore:eat:0.45"],
	["eat_mouth", "rudis", "wicker", "chore:eat:1.15"],
]
var i := 0
var stage := 0
var t := 0.0
var prefix := "/tmp/hands"

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		prefix = args[0]
	if args.size() > 1:
		var only := args[1].split(",")
		shots = shots.filter(func(x): return x[0] in only)
	var zoom := float(args[2]) if args.size() > 2 else 75.0
	var e := B.environment(self)
	B.apply_time(e, 11.0)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	floor.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.75, 0.66, 0.5)
	floor.material_override = fm
	add_child(floor)
	var wall := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(12, 4, 0.5)
	wall.mesh = bm
	wall.position = Vector3(0, 2, -6)
	add_child(wall)
	cam = Camera3D.new()
	cam.fov = zoom
	cam.near = 0.03
	cam.position = Vector3(0, 1.65, 0)
	add_child(cam)
	vm = Viewmodel.new()
	cam.add_child(vm)

func _process(delta: float) -> void:
	if i >= shots.size():
		get_tree().quit()
		return
	var s: Array = shots[i]
	match stage:
		0:
			Game.p["weapon"] = s[1]
			Game.p["shield"] = s[2]
			vm.set_block(false)
			vm.chore("")
			vm.refresh_gear()
			t = 0.0
			stage = 1
		1:
			t += delta
			if t > 0.1:
				match s[3]:
					"block": vm.set_block(true)
					"swing": vm.swing_light(2.0, 0)
					"swing2": vm.swing_light(2.0, 1)
					"heavy": vm.swing_heavy(2.0)
					"charge": vm.charge(1.0)
				if String(s[3]).begins_with("chore:"):
					vm.chore(String(s[3]).get_slice(":", 1))
				if String(s[3]).begins_with("pose:"):
					vm._apply(vm.right, vm.hand_r, vm.get(String(s[3]).substr(5)))
				t = 0.0
				stage = 2
		2:
			t += delta
			var wait := 0.45
			if s[3] in ["swing", "swing2"]:
				wait = 0.62
			elif s[3] == "heavy":
				wait = 0.8
			elif String(s[3]).begins_with("chore:"):
				wait = float(String(s[3]).get_slice(":", 2))
			if t > wait:
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, s[0]])
				i += 1
				stage = 0
