class_name Gear
## Silah ve kalkan görselleri. Dönen düğümde: orijin = kabza, -Z = namlu yönü, +Y = ağız (kesici kenar).

const WEAPON_LOOK := {
	"rudis": {"len": 0.7, "tint": Color(0.62, 0.42, 0.24)},
	"gladius": {"len": 0.72, "tint": Color.WHITE},
	"sica": {"len": 0.7, "tint": Color(0.85, 0.88, 1.0)},
	"spatha": {"len": 0.92, "tint": Color(0.95, 0.95, 1.0)},
	"kopis": {"len": 0.8, "tint": Color(0.75, 0.75, 0.8)},
	"champion_gladius": {"len": 0.8, "tint": Color(1.0, 0.82, 0.4)},
}

static func weapon(id: String) -> Node3D:
	if id == "fists" or id == "":
		var e := Node3D.new()
		e.name = "W_fists"
		return e
	var look: Dictionary = WEAPON_LOOK.get(id, WEAPON_LOOK["gladius"])
	var root := Node3D.new()
	root.name = "W_" + id
	var L: float = look["len"]
	var v := B.prop_visual("gladius", L / 0.72)
	# Meshy kılıcı: uç -X, kabza +X, ağız genişliği Z ekseninde.
	# model X (kabza yönü) -> +Z, model Z (ağız) -> +Y, model Y (yassı yüz) -> +X
	v.basis = Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))
	v.position = Vector3(0, 0, -L * 0.35)
	if look["tint"] != Color.WHITE:
		B.tint_tree(v, look["tint"])
	root.add_child(v)
	return root

## Kalkan. fp=true: birinci şahıs görünümü (yüz -Z yönüne bakar).
static func shield(id: String, fp: bool = false) -> Node3D:
	var root := Node3D.new()
	root.name = "S_" + id
	if id == "none" or id == "":
		return root
	match id:
		"scutum":
			var v := B.prop_visual("scutum", 1.0)
			root.add_child(v)
		_:
			var specs := {
				"wicker": [0.36, Color(0.95, 0.8, 0.55), Color(0.5, 0.38, 0.22), 0.9],
				"parma": [0.33, Color(0.55, 0.22, 0.14), Color(0.75, 0.6, 0.3), 0.6],
				"aspis": [0.5, Color(0.78, 0.56, 0.24), Color(0.85, 0.68, 0.35), 0.3],
			}
			var s: Array = specs.get(id, specs["wicker"])
			var disc := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = s[0]
			cm.bottom_radius = s[0] * 0.97
			cm.height = 0.04
			cm.radial_segments = 28
			disc.mesh = cm
			disc.rotation.x = PI / 2.0
			var m := StandardMaterial3D.new()
			m.albedo_color = s[1]
			m.roughness = s[3]
			m.metallic = 0.6 if id == "aspis" else 0.0
			if id == "wicker":
				m.albedo_texture = B.tex("wood")
				m.uv1_scale = Vector3(2, 2, 2)
			disc.material_override = m
			root.add_child(disc)
			var rim := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = s[0] - 0.025
			tm.outer_radius = s[0] + 0.015
			tm.rings = 28
			rim.mesh = tm
			rim.rotation.x = PI / 2.0
			var rm := StandardMaterial3D.new()
			rm.albedo_color = s[2]
			rm.metallic = 0.7
			rm.roughness = 0.4
			rim.material_override = rm
			root.add_child(rim)
			var boss := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.07
			sm.height = 0.07
			boss.mesh = sm
			boss.position.z = -0.025
			boss.material_override = rm
			root.add_child(boss)
			if id == "aspis":
				# Lambda (Λ) işareti
				var lm := StandardMaterial3D.new()
				lm.albedo_color = Color(0.55, 0.06, 0.04)
				for sgn in [-1.0, 1.0]:
					var bar := MeshInstance3D.new()
					var bx := BoxMesh.new()
					bx.size = Vector3(0.05, 0.55, 0.01)
					bar.mesh = bx
					bar.position = Vector3(0.1 * sgn, -0.04, -0.03)
					bar.rotation.z = deg_to_rad(20.0 * sgn)
					bar.material_override = lm
					root.add_child(bar)
	return root
