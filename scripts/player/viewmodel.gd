class_name Viewmodel
extends Node3D
## Birinci şahıs kollar, eller, silah ve kalkan. Kamera içinde 0.25 ölçekle durur (duvarlara girmez).
## Eller eklemlidir (FPHand): kılıç kabzasını parmaklar sarar, kalkan kulpunu kavrar; silahsızken
## yumruk yapılır ve boks gardı alınır. Animasyonlar tween ile.

const SKIN := Color(0.6, 0.44, 0.34)
const HAND_SCALE := 1.08
const FL := 0.27 # ön kol uzunluğu (görünür metre; görünüm 0.25 ölçekli olduğundan oranlar gerçek)

var right: Node3D # sağ kol pivotu (dirsek)
var left: Node3D # sol kol pivotu (dirsek)
var hand_r: FPHand
var hand_l: FPHand
var weapon_holder: Node3D
var shield_holder: Node3D
var unarmed := false
var shieldless := false
var _tw_r: Tween
var _tw_l: Tween
var _bob_t := 0.0
var _r_rest: Array = [] # [kol dönüşümü, bilek açısı]
var _l_rest: Array = []
var _l_block: Array = []
var _blocking := false
var _sway := Vector2.ZERO
var _charge := 0.0
var _hidden := false
var _offset := Vector3.ZERO
var _skin: StandardMaterial3D
var _skin_organic: ShaderMaterial
var _leather: StandardMaterial3D
var _strap: StandardMaterial3D
var _manica: Node3D
var _shield_grip: MeshInstance3D

## Kol pozu: bilek konumu, dirseğin yaklaşık yeri (ön kol yönü için), ön kolun kendi ekseninde dönüşü
## ve bilek açıları (derece: x = sapma/kılıcın öne eğimi, y = bükülme, z = ön kol dönüşü).
static func _pose(wrist: Vector3, elbow: Vector3, roll: float, hand_deg: Vector3) -> Array:
	var fwd := (wrist - elbow).normalized()
	var b := Basis.looking_at(fwd, Vector3.UP)
	b = Basis(fwd, deg_to_rad(-roll)) * b
	var t := Transform3D(b, wrist - fwd * FL)
	return [t, Vector3(deg_to_rad(hand_deg.x), deg_to_rad(hand_deg.y), deg_to_rad(hand_deg.z))]

# --- silahlı (sağ el kılıç: kabza avuçta, ağız ileri)
var P_R_REST := _pose(Vector3(0.2, -0.26, -0.42), Vector3(0.31, -0.36, -0.17), 8.0, Vector3(-48, -6, 0))
var P_R_WIND := _pose(Vector3(0.32, -0.1, -0.34), Vector3(0.36, -0.34, -0.16), -75.0, Vector3(-20, 10, 0))
var P_R_SLASH := _pose(Vector3(-0.12, -0.26, -0.44), Vector3(0.1, -0.36, -0.26), 75.0, Vector3(-10, -25, 0))
var P_R_WIND2 := _pose(Vector3(0.3, -0.26, -0.36), Vector3(0.36, -0.46, -0.14), -105.0, Vector3(-10, 10, 0))
var P_R_SLASH2 := _pose(Vector3(-0.08, -0.1, -0.46), Vector3(0.08, -0.3, -0.3), 45.0, Vector3(-30, -20, 0))
var P_R_HIGH := _pose(Vector3(0.24, 0.0, -0.34), Vector3(0.34, -0.22, -0.2), -10.0, Vector3(65, 0, 0))
var P_R_CHOP := _pose(Vector3(0.16, -0.27, -0.5), Vector3(0.26, -0.3, -0.26), 0.0, Vector3(-105, -6, 0))
# yönlü vuruşlar: soldan sağa kesik, saplama için geri çekiş ve ileri saplama
var P_R_WIND_L := _pose(Vector3(-0.08, -0.08, -0.36), Vector3(0.14, -0.3, -0.2), 100.0, Vector3(-20, -10, 0))
var P_R_SLASH_L := _pose(Vector3(0.34, -0.26, -0.44), Vector3(0.38, -0.42, -0.2), -60.0, Vector3(-10, 25, 0))
var P_R_DRAW := _pose(Vector3(0.24, -0.22, -0.3), Vector3(0.33, -0.36, -0.08), 8.0, Vector3(-95, -6, 0))
var P_R_THRUST := _pose(Vector3(0.07, -0.17, -0.64), Vector3(0.18, -0.3, -0.38), 8.0, Vector3(-105, -4, 0))
# --- sol el kalkan
var P_L_REST := _pose(Vector3(-0.3, -0.4, -0.44), Vector3(-0.36, -0.54, -0.2), -8.0, Vector3(0, 0, 0))
var P_L_BLOCK := _pose(Vector3(-0.14, -0.3, -0.44), Vector3(-0.22, -0.4, -0.18), -10.0, Vector3(0, 0, 0))
# --- silahsız (boks gardı: yumruklar çene hizasında, eklem yüzü ileri)
var P_R_GUARD := _pose(Vector3(0.14, -0.2, -0.4), Vector3(0.21, -0.34, -0.16), 72.0, Vector3(0, -6, 0))
var P_L_GUARD := _pose(Vector3(-0.15, -0.17, -0.45), Vector3(-0.24, -0.32, -0.21), -72.0, Vector3(0, -6, 0))
var P_L_GUARD_N := _pose(Vector3(-0.2, -0.25, -0.42), Vector3(-0.28, -0.4, -0.18), -72.0, Vector3(0, -6, 0))
var P_L_COVER := _pose(Vector3(0.0, -0.1, -0.36), Vector3(-0.2, -0.26, -0.24), -85.0, Vector3(0, 0, 0))
var P_R_JAB := _pose(Vector3(0.05, -0.12, -0.6), Vector3(0.14, -0.22, -0.34), 85.0, Vector3(0, 0, 0))
var P_R_CROSS := _pose(Vector3(-0.04, -0.13, -0.56), Vector3(0.16, -0.24, -0.32), 90.0, Vector3(0, 0, 0))
var P_R_COCK := _pose(Vector3(0.26, -0.25, -0.34), Vector3(0.32, -0.38, -0.1), 75.0, Vector3(0, 0, 0))
var P_R_LOW := _pose(Vector3(0.2, -0.36, -0.38), Vector3(0.26, -0.52, -0.14), 60.0, Vector3(0, 0, 0))
var P_R_HOOK := _pose(Vector3(-0.02, -0.12, -0.5), Vector3(0.24, -0.16, -0.38), 15.0, Vector3(0, 0, 0))
var P_R_UPPER := _pose(Vector3(0.02, -0.08, -0.5), Vector3(0.1, -0.4, -0.38), -15.0, Vector3(0, 20, 0))

func _ready() -> void:
	scale = Vector3.ONE * 0.25
	_skin = StandardMaterial3D.new()
	_skin.albedo_color = SKIN
	_skin.roughness = 0.6
	_skin.rim_enabled = true
	_skin.rim = 0.35
	_skin.rim_tint = 0.6
	_skin_organic = ShaderMaterial.new()
	_skin_organic.shader = load("res://assets/shaders/skin.gdshader")
	_skin_organic.set_shader_parameter("tone", SKIN)
	_leather = StandardMaterial3D.new()
	_leather.albedo_color = Color(0.36, 0.22, 0.12)
	_leather.roughness = 0.75
	_leather.albedo_texture = B.tex("leather")
	_leather.uv1_scale = Vector3(2.0, 1.0, 1.0)
	_strap = StandardMaterial3D.new()
	_strap.albedo_color = Color(0.2, 0.12, 0.07)
	_strap.roughness = 0.6
	_strap.metallic = 0.2
	# --- sağ kol
	right = Node3D.new()
	right.name = "Right"
	add_child(right)
	_arm(right, false)
	hand_r = FPHand.new().build(false, _skin, _skin_organic)
	hand_r.name = "HandR"
	hand_r.scale = Vector3.ONE * HAND_SCALE
	hand_r.position = Vector3(0, 0, -FL)
	right.add_child(hand_r)
	weapon_holder = Node3D.new()
	weapon_holder.name = "Weapon"
	# kabza avuçta Y ekseni boyunca: namlu (-Z) başparmak tarafına, ağız (+Y) ileri (eklemler yönü);
	# yassı yüzü biraz görünsün diye namlu ekseninde 28° döndürülür
	weapon_holder.basis = (Basis(Vector3.UP, deg_to_rad(28)) * Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0))).scaled(Vector3.ONE / HAND_SCALE)
	hand_r.grip.add_child(weapon_holder)
	# --- sol kol
	left = Node3D.new()
	left.name = "Left"
	add_child(left)
	_arm(left, true)
	hand_l = FPHand.new().build(true, _skin, _skin_organic)
	hand_l.name = "HandL"
	hand_l.scale = Vector3.ONE * HAND_SCALE
	hand_l.position = Vector3(0, 0, -FL)
	left.add_child(hand_l)
	shield_holder = Node3D.new()
	shield_holder.name = "Shield"
	# kalkan tahtası yumruğun eklemlerinin hemen önünde, yüzü ön kol yönünde
	shield_holder.position = Vector3(FPHand.GRIP_CENTER.x * -1.0, 0.0, -0.118)
	# birinci şahısta kalkan biraz küçültülür ki engeli görebilesin (oyun hilesi)
	shield_holder.scale = Vector3.ONE * 0.74 / HAND_SCALE
	hand_l.add_child(shield_holder)
	_shield_grip = MeshInstance3D.new()
	var gcm := CylinderMesh.new()
	gcm.top_radius = 0.014
	gcm.bottom_radius = 0.014
	gcm.height = 0.13
	gcm.radial_segments = 8
	_shield_grip.mesh = gcm
	_shield_grip.material_override = _strap
	hand_l.grip.add_child(_shield_grip)
	refresh_gear()
	Game.stats_changed.connect(_on_stats_changed)

var _gear_key := ""
## Dükkândan alınan ya da Doktore'nin verdiği teçhizat anında ele geçsin.
func _on_stats_changed() -> void:
	if "%s|%s" % [Game.eq_weapon(), Game.eq_shield()] != _gear_key:
		refresh_gear()

## Ön kol: dirsekten bileğe incelen kas, dirsek tarafında kas kabarıklığı, bilekte deri sargı;
## sağ kolda kayışlı deri kolluk (manica).
func _arm(parent: Node3D, is_left: bool) -> void:
	var s := -1.0 if is_left else 1.0
	var om := FPHand.organic_mesh("forearm_l" if is_left else "forearm_r")
	if om:
		# tek parça organik ön kol: kas kütleleri, ulna sırtı, damarlar
		var fa := MeshInstance3D.new()
		fa.name = "Forearm"
		fa.mesh = om
		fa.material_override = _skin_organic
		fa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(fa)
	var fore := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.026
	cm.bottom_radius = 0.042
	cm.height = FL + 0.08
	cm.radial_segments = 16
	cm.rings = 2
	fore.mesh = cm
	fore.rotation.x = -PI * 0.5
	fore.position = Vector3(0, 0, -(FL + 0.08) * 0.5 + 0.08)
	fore.scale = Vector3(1.0, 1.0, 0.8)
	fore.material_override = _skin
	parent.add_child(fore)
	fore.visible = om == null
	# brakioradyalis kası: dirsek tarafında üst-dış yanda kabarıklık
	var bulge := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.034
	sm.height = 0.068
	sm.radial_segments = 14
	sm.rings = 8
	bulge.mesh = sm
	bulge.position = Vector3(0.012 * s, 0.01, -0.06)
	bulge.scale = Vector3(1.0, 1.0, 2.6)
	bulge.material_override = _skin
	parent.add_child(bulge)
	bulge.visible = om == null
	if om:
		# sargı ve kolluk, organik kolun kendi yüzeyinden dışarı itilmiş kabuklardır: kola tam oturur,
		# hiçbir yerde içine gömülmez ya da havada kalmaz.
		if is_left:
			_band(parent, om, -FL + 0.018, -FL + 0.058, 0.0028, _strap)
		else:
			# sağ kol: bilekten dirseğe deri kolluk, bilekte ve üzerinde kayışlar
			_manica = Node3D.new()
			parent.add_child(_manica)
			_band(_manica, om, -FL + 0.016, -0.03, 0.0032, _leather)
			_band(_manica, om, -FL + 0.018, -FL + 0.036, 0.0058, _strap)
			for i in 4:
				var z := -FL + 0.075 + i * 0.05
				_band(_manica, om, z - 0.006, z + 0.006, 0.0058, _strap)
		return
	# bilek sargısı
	var wrap := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = 0.0285
	wm.bottom_radius = 0.0305
	wm.height = 0.045
	wm.radial_segments = 16
	wrap.mesh = wm
	wrap.rotation.x = -PI * 0.5
	wrap.position = Vector3(0, 0, -FL + 0.03)
	wrap.scale = Vector3(1.0, 1.0, 0.8)
	wrap.material_override = _strap
	parent.add_child(wrap)
	if not is_left:
		_manica = Node3D.new()
		parent.add_child(_manica)
		var mc := MeshInstance3D.new()
		var mm := CylinderMesh.new()
		mm.top_radius = 0.031
		mm.bottom_radius = 0.046
		mm.height = 0.19
		mm.radial_segments = 16
		mc.mesh = mm
		mc.rotation.x = -PI * 0.5
		mc.position = Vector3(0, 0, -FL + 0.06 + 0.095)
		mc.scale = Vector3(1.0, 1.0, 0.82)
		mc.material_override = _leather
		_manica.add_child(mc)
		for i in 4:
			var st := MeshInstance3D.new()
			var tm := CylinderMesh.new()
			var rr := 0.0325 + i * 0.0042
			tm.top_radius = rr
			tm.bottom_radius = rr + 0.0008
			tm.height = 0.012
			tm.radial_segments = 16
			st.mesh = tm
			st.rotation.x = -PI * 0.5
			st.position = Vector3(0, 0, -FL + 0.075 + i * 0.05)
			st.scale = Vector3(1.0, 1.0, 0.83)
			st.material_override = _strap
			_manica.add_child(st)

static var _band_cache := {}

## Çokgeni (köşe: [konum, normal]) z düzleminin bir yanında kırpar. sgn=1: z >= zp tutulur.
static func _clip_z(poly: Array, zp: float, sgn: float) -> Array:
	var out: Array = []
	for i in poly.size():
		var cur: Array = poly[i]
		var nxt: Array = poly[(i + 1) % poly.size()]
		var dc: float = (cur[0].z - zp) * sgn
		var dn: float = (nxt[0].z - zp) * sgn
		if dc >= 0.0:
			out.append(cur)
		if (dc >= 0.0) != (dn >= 0.0):
			var k := dc / (dc - dn)
			out.append([(cur[0] as Vector3).lerp(nxt[0], k), (cur[1] as Vector3).lerp(nxt[1], k)])
	return out

## Kol yüzeyinin z0..z1 arasındaki kısmını normal boyunca `off` kadar dışarı iterek bant (sargı) üretir.
## Sınırı aşan üçgenlerin köşeleri sınır düzlemine çekilir: bant kenarları düz kesilir.
func _band(parent: Node3D, src: Mesh, z0: float, z1: float, off: float, m: Material) -> void:
	var key := "%s|%s|%s|%s" % [src.resource_path, z0, z1, off]
	if not _band_cache.has(key):
		var arr := src.surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t in range(0, idx.size(), 3):
			var a := v[idx[t]]
			var b := v[idx[t + 1]]
			var c := v[idx[t + 2]]
			if maxf(a.z, maxf(b.z, c.z)) < z0 or minf(a.z, minf(b.z, c.z)) > z1:
				continue
			# üçgeni z0 ve z1 düzlemlerinde kırp (Sutherland-Hodgman): kenar düz ve çıkıntısız
			var poly: Array = [[a, n[idx[t]]], [b, n[idx[t + 1]]], [c, n[idx[t + 2]]]]
			poly = _clip_z(poly, z0, 1.0)
			poly = _clip_z(poly, z1, -1.0)
			if poly.size() < 3:
				continue
			for k in range(1, poly.size() - 1):
				for q in [poly[0], poly[k], poly[k + 1]]:
					var p: Vector3 = q[0]
					var nn: Vector3 = q[1]
					var radial := Vector3(p.x, p.y, 0.0).normalized()
					# kenarlarda hafif içe dönüş: yuvarlatılmış bant ağzı
					var edge := minf(p.z - z0, z1 - p.z)
					var o := off * clampf(edge / 0.003, 0.55, 1.0)
					st.set_normal(nn.normalized())
					st.set_uv(Vector2(atan2(p.y, p.x) / TAU + 0.5, p.z * 6.0))
					st.add_vertex(p + radial * o)
		_band_cache[key] = st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _band_cache[key]
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

## Silah/kalkan modellerini Game.p'deki teçhizata göre yeniden kur; el pozlarını ayarla.
func refresh_gear() -> void:
	for c in weapon_holder.get_children():
		c.queue_free()
	for c in shield_holder.get_children():
		c.queue_free()
	var wid: String = Game.eq_weapon()
	var sid: String = Game.eq_shield()
	_gear_key = "%s|%s" % [wid, sid]
	unarmed = wid == "fists" or not DB.ITEMS.has(wid)
	shieldless = sid == "none" or not DB.ITEMS.has(sid)
	if not unarmed:
		weapon_holder.add_child(Gear.weapon(wid))
	if not shieldless:
		shield_holder.add_child(Gear.shield(sid, true))
	_shield_grip.visible = not shieldless
	if _manica:
		_manica.visible = true
	hand_r.set_pose("fist" if unarmed else "grip")
	hand_l.set_pose("fist" if shieldless else "handle")
	_r_rest = P_R_GUARD if unarmed else P_R_REST
	if shieldless:
		_l_rest = P_L_GUARD if unarmed else P_L_GUARD_N
		_l_block = P_L_COVER
	else:
		_l_rest = P_L_REST
		_l_block = P_L_BLOCK
	_kill_r()
	_kill_l()
	_apply(right, hand_r, _r_rest)
	_apply(left, hand_l, _l_block if _blocking else _l_rest)
	for m in find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# birinci şahıs modelleri gölgeden etkilenmesin ve okunaklı kalsın
	for m in find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m
		if mi.has_meta("vm_fixed"):
			continue
		mi.set_meta("vm_fixed", true)
		if mi.material_override is StandardMaterial3D:
			mi.material_override = _vm_mat(mi.material_override)
		for si in mi.get_surface_override_material_count():
			var src := mi.get_active_material(si)
			if src is StandardMaterial3D and mi.material_override == null:
				mi.set_surface_override_material(si, _vm_mat(src))

func _apply(arm: Node3D, hand: Node3D, pose: Array) -> void:
	arm.transform = pose[0]
	hand.rotation = pose[1]

## Kol + bilek pozuna tween ile geç (kol ve bilek birlikte).
func _to(tw: Tween, arm: Node3D, hand: Node3D, pose: Array, d: float, trans := Tween.TRANS_SINE, ease := Tween.EASE_IN_OUT) -> void:
	tw.tween_property(arm, "transform", pose[0], d).set_trans(trans).set_ease(ease)
	tw.parallel().tween_property(hand, "rotation", pose[1], d).set_trans(trans).set_ease(ease)

static func _mix(a: Array, b: Array, f: float) -> Array:
	return [(a[0] as Transform3D).interpolate_with(b[0], f), (a[1] as Vector3).lerp(b[1], f)]

var _vm_cache := {}
func _vm_mat(src: StandardMaterial3D) -> StandardMaterial3D:
	if _vm_cache.has(src):
		return _vm_cache[src]
	var d: StandardMaterial3D = src.duplicate()
	d.disable_receive_shadows = true
	d.emission_enabled = true
	d.emission = d.albedo_color * 0.12
	_vm_cache[src] = d
	_vm_cache[d] = d
	return d

func _process(delta: float) -> void:
	_sway = _sway.lerp(Vector2.ZERO, minf(1.0, delta * 6.0))
	position = position.lerp(Vector3(-_sway.x * 0.004, _sway.y * 0.004, 0) + _offset, minf(1.0, delta * 10.0))

func add_sway(look: Vector2) -> void:
	_sway += look.limit_length(40.0) * 0.6
	_sway = _sway.limit_length(30.0)

func bob(speed: float, delta: float, on_floor: bool) -> void:
	if not on_floor:
		speed = 0.0
	_bob_t += delta * (6.0 + speed * 1.4)
	var amp := clampf(speed / 6.0, 0.0, 1.0)
	_offset = Vector3(sin(_bob_t * 0.5) * 0.03 * amp, -absf(sin(_bob_t)) * 0.035 * amp, 0)

func set_hidden(v: bool) -> void:
	if v == _hidden:
		return
	_hidden = v
	var tw := create_tween()
	tw.tween_property(self, "position:y", -0.25 if v else 0.0, 0.25)
	visible = true
	if v:
		tw.tween_callback(func(): visible = false)

func _kill_r() -> void:
	if _tw_r and _tw_r.is_valid():
		_tw_r.kill()

func _kill_l() -> void:
	if _tw_l and _tw_l.is_valid():
		_tw_l.kill()

## Hafif saldırı: sağdan sola yatay ya da çapraz kesik; silahsızken düz yumruk / çapraz.
func swing_light(duration: float, variant: int = 0) -> void:
	_kill_r()
	_tw_r = create_tween()
	if unarmed:
		var hit := P_R_JAB if variant % 2 == 0 else P_R_CROSS
		_to(_tw_r, right, hand_r, hit, duration * 0.3, Tween.TRANS_EXPO, Tween.EASE_OUT)
		_tw_r.tween_interval(duration * 0.1)
		_to(_tw_r, right, hand_r, _r_rest, duration * 0.5)
		return
	var wind := P_R_WIND if variant % 2 == 0 else P_R_WIND2
	var hit2 := P_R_SLASH if variant % 2 == 0 else P_R_SLASH2
	_to(_tw_r, right, hand_r, wind, duration * 0.3, Tween.TRANS_SINE, Tween.EASE_OUT)
	_to(_tw_r, right, hand_r, hit2, duration * 0.25, Tween.TRANS_EXPO, Tween.EASE_IN)
	_to(_tw_r, right, hand_r, _r_rest, duration * 0.45)

## Yönlü saldırı (KCD tarzı): "left" soldan, "right" sağdan, "top" tepeden, "thrust" saplama.
## Ağır saldırıda hazırlık daha uzun ve vuruş daha geniş.
func swing_dir(dir: String, duration: float, heavy: bool = false) -> void:
	_kill_r()
	_tw_r = create_tween()
	var wind: Array
	var hit: Array
	if unarmed:
		match dir:
			"left":
				wind = P_R_COCK
				hit = P_R_HOOK
			"right":
				wind = P_R_COCK
				hit = P_R_CROSS
			"top":
				wind = P_R_LOW
				hit = P_R_UPPER
			_:
				wind = _r_rest
				hit = P_R_JAB
	else:
		match dir:
			"left":
				wind = P_R_WIND_L
				hit = P_R_SLASH_L
			"right":
				wind = P_R_WIND
				hit = P_R_SLASH
			"top":
				wind = P_R_HIGH
				hit = P_R_CHOP
			_:
				wind = P_R_DRAW
				hit = P_R_THRUST
	var w := 0.34 if heavy else 0.28
	_to(_tw_r, right, hand_r, wind, duration * w, Tween.TRANS_SINE, Tween.EASE_OUT)
	_to(_tw_r, right, hand_r, hit, duration * 0.2, Tween.TRANS_EXPO, Tween.EASE_IN)
	_tw_r.tween_interval(duration * 0.08)
	_to(_tw_r, right, hand_r, _r_rest, duration * (0.72 - w))

## Ustaca vuruş: kalkanla savuşturmanın hemen ardından kısa ve sert bir saplama.
func master_strike(duration: float) -> void:
	swing_dir("thrust", duration, false)

## Ağır saldırı şarjı: kılıç başın üstüne kalkar (silahsızken yumruk geriye çekilir).
func charge(frac: float) -> void:
	_charge = frac
	_kill_r()
	var back := P_R_COCK if unarmed else P_R_HIGH
	_apply(right, hand_r, _mix(_r_rest, back, clampf(frac, 0.0, 1.0)))
	if frac > 0.95:
		right.position += Vector3(randf_range(-0.003, 0.003), randf_range(-0.003, 0.003), 0)

func swing_heavy(duration: float) -> void:
	_kill_r()
	_tw_r = create_tween()
	if unarmed:
		# aparkat: aşağıdan yukarı
		_to(_tw_r, right, hand_r, P_R_LOW, duration * 0.18)
		_to(_tw_r, right, hand_r, P_R_UPPER, duration * 0.2, Tween.TRANS_EXPO, Tween.EASE_OUT)
		_tw_r.tween_interval(duration * 0.15)
		_to(_tw_r, right, hand_r, _r_rest, duration * 0.47)
		return
	_to(_tw_r, right, hand_r, P_R_HIGH, duration * 0.15)
	_to(_tw_r, right, hand_r, P_R_CHOP, duration * 0.22, Tween.TRANS_EXPO, Tween.EASE_IN)
	_tw_r.tween_interval(duration * 0.18)
	_to(_tw_r, right, hand_r, _r_rest, duration * 0.45)

## Vuruş bir şeye çarptığında geri tepme.
func recoil() -> void:
	_kill_r()
	_tw_r = create_tween()
	var t := right.transform
	t.origin += Vector3(0.02, 0.02, 0.06)
	_tw_r.tween_property(right, "transform", t, 0.06)
	_to(_tw_r, right, hand_r, _r_rest, 0.3)

func set_block(v: bool) -> void:
	if v == _blocking:
		return
	_blocking = v
	_kill_l()
	_tw_l = create_tween()
	_to(_tw_l, left, hand_l, _l_block if v else _l_rest, 0.12 if v else 0.2, Tween.TRANS_SINE, Tween.EASE_OUT)

## Kalkana darbe geldiğinde sarsılma.
func block_impact(strong: bool) -> void:
	_kill_l()
	_tw_l = create_tween()
	var t: Transform3D = _l_block[0]
	t.origin += Vector3(0.0, -0.02, 0.06 if strong else 0.03)
	left.transform = t
	_to(_tw_l, left, hand_l, _l_block if _blocking else _l_rest, 0.2)

func dodge_tilt(dir: float) -> void:
	var tw := create_tween()
	tw.tween_property(self, "rotation:z", deg_to_rad(-12.0 * dir), 0.1)
	tw.tween_property(self, "rotation:z", 0.0, 0.25)

# --- günlük işler (tımar, yemek): silah ve kalkan bırakılır, ele iş aleti alınır
var P_R_GROOM_A := _pose(Vector3(0.15, -0.2, -0.5), Vector3(0.3, -0.3, -0.22), 85.0, Vector3(0, 25, 0))
var P_R_GROOM_B := _pose(Vector3(-0.05, -0.24, -0.52), Vector3(0.18, -0.34, -0.26), 85.0, Vector3(0, 25, 0))
var P_L_GROOM := _pose(Vector3(-0.28, -0.22, -0.54), Vector3(-0.36, -0.3, -0.3), -90.0, Vector3(0, 0, 0))
var P_L_BOWL := _pose(Vector3(-0.05, -0.23, -0.4), Vector3(-0.24, -0.26, -0.16), 90.0, Vector3(0, 0, 0))
var P_R_DIP := _pose(Vector3(0.1, -0.16, -0.42), Vector3(0.3, -0.3, -0.2), 0.0, Vector3(0, 0, 0))
var P_R_LIFT := _pose(Vector3(0.0, -0.19, -0.29), Vector3(0.2, -0.39, -0.15), -80.0, Vector3(30, 0, 0))
var P_R_MOUTH := _pose(Vector3(0.02, -0.25, -0.24), Vector3(0.2, -0.45, -0.1), -40.0, Vector3(0, 0, 0))
var chore_kind := ""
var _chore_props: Array[Node3D] = []

## "groom" (fırça ile tımar), "eat" (kâse + kaşık) ya da "" (bırak, silaha dön).
func chore(kind: String) -> void:
	if kind == chore_kind:
		return
	chore_kind = kind
	_kill_r()
	_kill_l()
	for n in _chore_props:
		if is_instance_valid(n):
			n.queue_free()
	_chore_props.clear()
	weapon_holder.visible = kind == ""
	shield_holder.visible = kind == ""
	_shield_grip.visible = kind == "" and not shieldless
	if kind == "":
		hand_r.set_pose("fist" if unarmed else "grip")
		hand_l.set_pose("fist" if shieldless else "handle")
		_tw_r = create_tween()
		_to(_tw_r, right, hand_r, _r_rest, 0.3)
		_tw_l = create_tween()
		_to(_tw_l, left, hand_l, _l_block if _blocking else _l_rest, 0.3)
		return
	match kind:
		"groom":
			hand_r.set_pose("grip")
			hand_l.set_pose("open")
			var b := Gear.brush()
			# fırçanın uzun ekseni avuçtaki kavrama ekseninde, kıllar ileri (yumruğun önüne)
			b.basis = Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)).scaled(Vector3.ONE / HAND_SCALE)
			b.position = Vector3(0, 0, -0.02)
			hand_r.grip.add_child(b)
			_chore_props.append(b)
			_tw_l = create_tween()
			_to(_tw_l, left, hand_l, P_L_GROOM, 0.35)
			_tw_r = create_tween()
			_to(_tw_r, right, hand_r, P_R_GROOM_A, 0.35)
			_tw_r.tween_callback(_groom_loop)
		"eat":
			hand_r.set_pose("grip")
			hand_l.set_pose("open")
			var bw := Gear.bowl()
			# kâse avuç içinde (sol el avucu +X), ağzı yukarı
			bw.basis = Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)).scaled(Vector3.ONE * 0.85 / HAND_SCALE)
			bw.position = Vector3(0.022, 0.0, -0.062)
			hand_l.add_child(bw)
			_chore_props.append(bw)
			var sp := Gear.spoon()
			# kaşık yumrukta: sap başparmak tarafından çıkar, kepçe serçe parmak tarafında (aşağıda)
			sp.basis = Basis(Vector3.RIGHT, deg_to_rad(165)).scaled(Vector3.ONE / HAND_SCALE)
			sp.position = Vector3(0, -0.02, 0)
			hand_r.grip.add_child(sp)
			_chore_props.append(sp)
			_tw_l = create_tween()
			_to(_tw_l, left, hand_l, P_L_BOWL, 0.35)
			_tw_r = create_tween()
			_to(_tw_r, right, hand_r, P_R_DIP, 0.35)
			_tw_r.tween_callback(_eat_loop)

func _groom_loop() -> void:
	if chore_kind != "groom":
		return
	_tw_r = create_tween()
	_to(_tw_r, right, hand_r, P_R_GROOM_B, 0.42)
	_to(_tw_r, right, hand_r, P_R_GROOM_A, 0.38)
	_tw_r.tween_callback(_groom_loop)

func _eat_loop() -> void:
	if chore_kind != "eat":
		return
	_tw_r = create_tween()
	_tw_r.tween_interval(0.3)
	_to(_tw_r, right, hand_r, P_R_LIFT, 0.35)
	_to(_tw_r, right, hand_r, P_R_MOUTH, 0.25)
	_tw_r.tween_interval(0.35)
	_to(_tw_r, right, hand_r, P_R_LIFT, 0.25)
	_to(_tw_r, right, hand_r, P_R_DIP, 0.4)
	_tw_r.tween_callback(_eat_loop)
