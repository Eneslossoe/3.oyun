class_name FPHand
extends Node3D
## Birinci şahıs için eklemli el: avuç, dört parmak × üç boğum ve başparmak.
## Yerel eksenler: bilek orijinde, parmaklar -Z yönünde, başparmak tarafı +Y (üstte),
## avuç içi -X (sağ el). Sol el (mirror) aynadır: avuç içi +X.
## Pozlar: "grip" (kılıç kabzasını sarar), "fist" (yumruk), "handle" (kalkan kulpu), "open".

const FINGERS := [
	# y kayması, boğum uzunlukları (kök, orta, uç), yarıçap, knuckle z
	[0.027, [0.043, 0.026, 0.021], 0.0098, -0.088],
	[0.009, [0.047, 0.029, 0.022], 0.0103, -0.090],
	[-0.009, [0.044, 0.027, 0.021], 0.0097, -0.088],
	[-0.025, [0.035, 0.021, 0.018], 0.0087, -0.083],
]
const POSES := {
	# her parmak için (kök, orta, uç) bükülme açısı; başparmak: [taban_x, taban_y, bük1, bük2]
	"grip": {"f": [[78, 88, 52], [82, 90, 55], [85, 92, 55], [88, 95, 58]], "t": [25, 62, 25, 30],
		"td": [Vector3(-0.62, 0.05, -0.78), Vector3(-0.9, -0.2, -0.4), Vector3(-0.2, -0.85, -0.45), Vector3(-0.8, 0.1, -0.6)]},
	# yumruk: başparmak işaret ve orta parmağın orta boğumlarının önünden çaprazlama geçer
	# ("td": tarak kemiği, ilk ve uç boğum yönleri + tırnağın baktığı yön; sağ el uzayında)
	"fist": {"f": [[92, 104, 66], [94, 106, 66], [96, 106, 66], [98, 108, 68]], "t": [8, 78, 42, 38],
		"td": [Vector3(-0.66, 0.0, -0.75), Vector3(-0.84, -0.24, -0.49), Vector3(-0.16, -0.85, -0.5), Vector3(-0.8, 0.1, -0.6)]},
	"handle": {"f": [[70, 85, 50], [74, 88, 52], [78, 90, 52], [82, 92, 55]], "t": [35, 50, 20, 25],
		"td": [Vector3(-0.6, 0.08, -0.8), Vector3(-0.9, -0.15, -0.42), Vector3(-0.25, -0.82, -0.5), Vector3(-0.8, 0.1, -0.6)]},
	"open": {"f": [[14, 16, 8], [12, 15, 8], [14, 17, 9], [18, 20, 10]], "t": [30, 28, 8, 6]},
}
## Kabzanın el içindeki ekseni (Y boyunca) ve merkezi — silah buraya bağlanır.
const GRIP_CENTER := Vector3(-0.024, 0.0, -0.073)

## Organik (tek parça) el ağları: tools/gen_hands.py + tools/bake_hands.gd ile üretilir.
## Varsa kapsül parçaları gizlenir, her pozda ilgili ağ gösterilir; eklem düğümleri (kabza noktası) aynı kalır.
const ORGANIC_DIR := "res://assets/models/hands/"
static var _mesh_cache := {}
var _organic: MeshInstance3D

static func organic_mesh(name: String) -> Mesh:
	if not _mesh_cache.has(name):
		var p := ORGANIC_DIR + name + ".res"
		_mesh_cache[name] = load(p) if ResourceLoader.exists(p) else null
	return _mesh_cache[name]

var mirror := false
var skin: Material
var nail: Material
var _fingers: Array = [] # her biri [j0, j1, j2]
var _thumb: Array = [] # [taban, j1, j2]
var grip: Node3D

func build(is_left: bool, skin_mat: Material, organic_mat: Material = null) -> FPHand:
	mirror = is_left
	skin = skin_mat
	var nm := StandardMaterial3D.new()
	nm.albedo_color = (skin_mat as StandardMaterial3D).albedo_color.lightened(0.25) if skin_mat is StandardMaterial3D else Color(0.8, 0.65, 0.55)
	nm.roughness = 0.35
	nail = nm
	var s := -1.0 if mirror else 1.0
	# avuç: yassılaştırılmış kapsül + el sırtı kemer
	var palm := _capsule(0.032, 0.105)
	palm.rotation.x = -PI * 0.5
	palm.position = Vector3(0.0, 0.0, -0.048)
	palm.scale = Vector3(0.6, 1.0, 1.42)
	add_child(palm)
	# başparmak tarafındaki kas (tenar)
	var thenar := _sphere(0.022)
	thenar.position = Vector3(-0.008 * s, 0.022, -0.03)
	thenar.scale = Vector3(0.9, 1.0, 1.5)
	add_child(thenar)
	# bilek
	var wrist := _capsule(0.028, 0.07)
	wrist.rotation.x = -PI * 0.5
	wrist.position = Vector3(0, 0, 0.01)
	wrist.scale = Vector3(0.78, 1.0, 1.0)
	add_child(wrist)
	for f in FINGERS:
		var chain: Array = []
		var parent: Node3D = self
		var pos := Vector3(0.0, f[0], f[3])
		var lens: Array = f[1]
		for k in 3:
			var j := Node3D.new()
			j.position = pos
			parent.add_child(j)
			var r: float = f[2] * (1.0 - k * 0.09)
			var L: float = lens[k]
			var seg := _capsule(r, L + r * 1.6)
			seg.rotation.x = -PI * 0.5
			seg.position = Vector3(0, 0, -L * 0.5)
			j.add_child(seg)
			if k == 0:
				# boğum (knuckle) çıkıntısı
				var kn := _sphere(r * 1.12)
				kn.position = Vector3(0.004 * s, 0, 0)
				j.add_child(kn)
			if k == 2:
				var tip := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.002, r * 1.3, L * 0.55)
				tip.mesh = bm
				tip.material_override = nail
				tip.position = Vector3(r * 0.92 * s, 0, -L * 0.6)
				j.add_child(tip)
			chain.append(j)
			parent = j
			pos = Vector3(0, 0, -L)
		_fingers.append(chain)
	# başparmak
	var tb := Node3D.new()
	tb.position = Vector3(-0.006 * s, 0.03, -0.012)
	add_child(tb)
	var meta := _capsule(0.0135, 0.05)
	meta.rotation.x = -PI * 0.5
	meta.position = Vector3(0, 0, -0.022)
	tb.add_child(meta)
	var t1 := Node3D.new()
	t1.position = Vector3(0, 0, -0.042)
	tb.add_child(t1)
	var s1 := _capsule(0.0118, 0.042)
	s1.rotation.x = -PI * 0.5
	s1.position = Vector3(0, 0, -0.016)
	t1.add_child(s1)
	var t2 := Node3D.new()
	t2.position = Vector3(0, 0, -0.032)
	t1.add_child(t2)
	var s2 := _capsule(0.0112, 0.036)
	s2.rotation.x = -PI * 0.5
	s2.position = Vector3(0, 0, -0.013)
	t2.add_child(s2)
	var tn := MeshInstance3D.new()
	var tbm := BoxMesh.new()
	tbm.size = Vector3(0.002, 0.014, 0.014)
	tn.mesh = tbm
	tn.material_override = nail
	tn.position = Vector3(0.0105 * s, 0.0, -0.018)
	t2.add_child(tn)
	_thumb = [tb, t1, t2]
	if organic_mat and organic_mesh("hand_open_r") != null:
		for c in find_children("*", "MeshInstance3D", true, false):
			(c as MeshInstance3D).visible = false
		_organic = MeshInstance3D.new()
		_organic.name = "Organic"
		_organic.material_override = organic_mat
		_organic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_organic)
	grip = Node3D.new()
	grip.name = "Grip"
	grip.position = Vector3(GRIP_CENTER.x * s, GRIP_CENTER.y, GRIP_CENTER.z)
	add_child(grip)
	set_pose("open")
	return self

func _capsule(r: float, h: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = maxf(h, r * 2.01)
	cm.radial_segments = 10
	cm.rings = 4
	mi.mesh = cm
	mi.material_override = skin
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _sphere(r: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = skin
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## Parmak pozunu uygula (açılar derece). Bükülme avuç içine doğrudur (+Y ekseni etrafında).
func set_pose(name: String) -> void:
	var p: Dictionary = POSES.get(name, POSES["open"])
	var s := -1.0 if mirror else 1.0
	if _organic:
		_organic.mesh = organic_mesh("hand_%s_%s" % [name if POSES.has(name) else "open", "l" if mirror else "r"])
	var fa: Array = p["f"]
	for i in _fingers.size():
		var ch: Array = _fingers[i]
		var a: Array = fa[i]
		for k in 3:
			(ch[k] as Node3D).rotation = Vector3(0, deg_to_rad(float(a[k])) * s, 0)
		# parmakların hafif yelpaze açısı (açık elde)
		if name == "open":
			(ch[0] as Node3D).rotation.x = deg_to_rad((1.5 - i) * 4.0)
	if p.has("td"):
		var td: Array = p["td"]
		var m := Vector3(s, 1, 1)
		var nail_dir: Vector3 = td[3] * m
		var b0 := _seg_basis(td[0] * m, nail_dir, s)
		var b1 := _seg_basis(td[1] * m, nail_dir, s)
		var b2 := _seg_basis(td[2] * m, nail_dir, s)
		(_thumb[0] as Node3D).basis = b0
		(_thumb[1] as Node3D).basis = b0.inverse() * b1
		(_thumb[2] as Node3D).basis = b1.inverse() * b2
		return
	var t: Array = p["t"]
	# başparmak tabanı: yukarı (x) ve avuca doğru (y) yönelir, sonra boğumlar bükülür
	(_thumb[0] as Node3D).rotation = Vector3(deg_to_rad(float(t[0])), deg_to_rad(float(t[1])) * s, deg_to_rad(-20.0) * s)
	(_thumb[1] as Node3D).rotation = Vector3(0, deg_to_rad(float(t[2])) * s, 0)
	(_thumb[2] as Node3D).rotation = Vector3(0, deg_to_rad(float(t[3])) * s, 0)

## Boğum yönünden (-Z) ve tırnak yönünden (+X·s) sağ elli bir taban oluştur.
static func _seg_basis(dir: Vector3, nail: Vector3, s: float) -> Basis:
	var z := -dir.normalized()
	var n := nail * s
	var x := (n - z * n.dot(z)).normalized()
	var y := z.cross(x)
	return Basis(x, y, z)
