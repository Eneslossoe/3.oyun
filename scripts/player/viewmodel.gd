class_name Viewmodel
extends Node3D
## Birinci şahıs silah/kalkan görünümü. Kamera içinde 0.25 ölçekle durur (duvarlara girmez).
## Animasyonlar tween ile: hafif/ağır vuruş, kalkan kaldırma, sarsılma, yürüyüş sallanması.

const SKIN := Color(0.56, 0.38, 0.27)

var right: Node3D # sağ kol pivotu (omuz)
var left: Node3D # sol kol pivotu
var weapon_holder: Node3D
var shield_holder: Node3D
var _tw_r: Tween
var _tw_l: Tween
var _bob_t := 0.0
var _r_rest := Transform3D()
var _l_rest := Transform3D()
var _l_block := Transform3D()
var _blocking := false
var _sway := Vector2.ZERO
var _charge := 0.0
var _hidden := false
var _offset := Vector3.ZERO

func _ready() -> void:
	scale = Vector3.ONE * 0.25
	var skin := StandardMaterial3D.new()
	skin.albedo_color = SKIN
	skin.roughness = 0.7
	var wrap := StandardMaterial3D.new()
	wrap.albedo_color = Color(0.5, 0.33, 0.2)
	wrap.roughness = 0.9
	# --- sağ kol: omuz pivotu ekran dışında, ön kol ve el görünür
	right = Node3D.new()
	right.name = "Right"
	add_child(right)
	_r_rest = Transform3D(Basis.from_euler(Vector3(deg_to_rad(8), deg_to_rad(-6), deg_to_rad(-4))), Vector3(0.42, -0.42, -0.35))
	right.transform = _r_rest
	_arm(right, skin, wrap)
	weapon_holder = Node3D.new()
	weapon_holder.name = "Weapon"
	weapon_holder.position = Vector3(0, 0.02, -0.62)
	weapon_holder.rotation = Vector3(deg_to_rad(48), deg_to_rad(-8), 0)
	right.add_child(weapon_holder)
	# --- sol kol + kalkan
	left = Node3D.new()
	left.name = "Left"
	add_child(left)
	_l_rest = Transform3D(Basis.from_euler(Vector3(deg_to_rad(4), deg_to_rad(12), deg_to_rad(6))), Vector3(-0.72, -0.74, -0.5))
	_l_block = Transform3D(Basis.from_euler(Vector3(deg_to_rad(2), deg_to_rad(-4), deg_to_rad(0))), Vector3(-0.14, -0.3, -0.55))
	left.transform = _l_rest
	_arm(left, skin, wrap)
	shield_holder = Node3D.new()
	shield_holder.name = "Shield"
	shield_holder.position = Vector3(0.02, 0.0, -0.6)
	left.add_child(shield_holder)
	refresh_gear()

func _arm(parent: Node3D, skin: Material, wrap: Material) -> void:
	var fore := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.042
	cm.bottom_radius = 0.07
	cm.height = 0.9
	cm.radial_segments = 10
	fore.mesh = cm
	fore.rotation.x = deg_to_rad(-90)
	fore.position = Vector3(0, 0, -0.16)
	fore.material_override = skin
	fore.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(fore)
	for i in 3:
		var band := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.05 - i * 0.004
		bm.bottom_radius = 0.054 - i * 0.004
		bm.height = 0.05
		bm.radial_segments = 10
		band.mesh = bm
		band.rotation.x = deg_to_rad(-90)
		band.position = Vector3(0, 0, -0.33 - i * 0.065)
		band.material_override = wrap
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(band)
	var fist := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.065
	sm.height = 0.11
	fist.mesh = sm
	fist.position = Vector3(0, 0, -0.6)
	fist.material_override = skin
	fist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(fist)

## Silah/kalkan modellerini Game.p'deki teçhizata göre yeniden kur.
func refresh_gear() -> void:
	for c in weapon_holder.get_children():
		c.queue_free()
	for c in shield_holder.get_children():
		c.queue_free()
	var w := Gear.weapon(Game.p.get("weapon", "rudis"))
	w.rotation.z = PI * 0.5 # yassı yüz kameraya
	weapon_holder.add_child(w)
	shield_holder.add_child(Gear.shield(Game.p.get("shield", "wicker"), true))
	for m in find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# birinci şahıs modelleri gölgeden etkilenmesin ve okunaklı kalsın
	for m in find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m
		for si in mi.get_surface_override_material_count():
			var src := mi.get_active_material(si)
			if src is StandardMaterial3D:
				var d: StandardMaterial3D = src.duplicate()
				d.disable_receive_shadows = true
				d.emission_enabled = true
				d.emission = d.albedo_color * 0.12
				if si == 0 and mi.material_override:
					mi.material_override = d
				else:
					mi.set_surface_override_material(si, d)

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

## Hafif saldırı: sağ üstten sol alta yatay kesik (varyasyonlu).
func swing_light(duration: float, variant: int = 0) -> void:
	_kill_r()
	_tw_r = create_tween()
	var wind := Transform3D(Basis.from_euler(Vector3(deg_to_rad(30), deg_to_rad(-55), deg_to_rad(-35))), Vector3(0.55, -0.22, -0.3))
	var hit := Transform3D(Basis.from_euler(Vector3(deg_to_rad(-25), deg_to_rad(55), deg_to_rad(25))), Vector3(-0.2, -0.5, -0.5))
	if variant % 2 == 1:
		wind = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-30), deg_to_rad(-50), deg_to_rad(40))), Vector3(0.6, -0.6, -0.3))
		hit = Transform3D(Basis.from_euler(Vector3(deg_to_rad(30), deg_to_rad(50), deg_to_rad(-30))), Vector3(-0.15, -0.15, -0.5))
	_tw_r.tween_property(right, "transform", wind, duration * 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tw_r.tween_property(right, "transform", hit, duration * 0.25).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_tw_r.tween_property(right, "transform", _r_rest, duration * 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## Ağır saldırı şarjı: kılıç omuz üstüne çekilir.
func charge(frac: float) -> void:
	_charge = frac
	_kill_r()
	var back := Transform3D(Basis.from_euler(Vector3(deg_to_rad(70), deg_to_rad(-25), deg_to_rad(-20))), Vector3(0.5, -0.05, -0.15))
	right.transform = _r_rest.interpolate_with(back, clampf(frac, 0.0, 1.0))
	if frac > 0.95:
		right.position += Vector3(randf_range(-0.004, 0.004), randf_range(-0.004, 0.004), 0)

func swing_heavy(duration: float) -> void:
	_kill_r()
	_tw_r = create_tween()
	var top := Transform3D(Basis.from_euler(Vector3(deg_to_rad(75), deg_to_rad(-20), deg_to_rad(-15))), Vector3(0.45, 0.0, -0.15))
	var down := Transform3D(Basis.from_euler(Vector3(deg_to_rad(-65), deg_to_rad(10), deg_to_rad(10))), Vector3(0.05, -0.65, -0.55))
	_tw_r.tween_property(right, "transform", top, duration * 0.15)
	_tw_r.tween_property(right, "transform", down, duration * 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_tw_r.tween_interval(duration * 0.18)
	_tw_r.tween_property(right, "transform", _r_rest, duration * 0.45).set_trans(Tween.TRANS_SINE)

## Vuruş bir şeye çarptığında geri tepme.
func recoil() -> void:
	_kill_r()
	_tw_r = create_tween()
	var t := right.transform
	t.origin += Vector3(0.05, 0.05, 0.12)
	_tw_r.tween_property(right, "transform", t, 0.06)
	_tw_r.tween_property(right, "transform", _r_rest, 0.3)

func set_block(v: bool) -> void:
	if v == _blocking:
		return
	_blocking = v
	_kill_l()
	_tw_l = create_tween()
	_tw_l.tween_property(left, "transform", _l_block if v else _l_rest, 0.12 if v else 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

## Kalkana darbe geldiğinde sarsılma.
func block_impact(strong: bool) -> void:
	_kill_l()
	_tw_l = create_tween()
	var t := _l_block
	t.origin += Vector3(0.0, -0.04, 0.12 if strong else 0.06)
	left.transform = t
	_tw_l.tween_property(left, "transform", _l_block if _blocking else _l_rest, 0.2)

func dodge_tilt(dir: float) -> void:
	var tw := create_tween()
	tw.tween_property(self, "rotation:z", deg_to_rad(-12.0 * dir), 0.1)
	tw.tween_property(self, "rotation:z", 0.0, 0.25)
