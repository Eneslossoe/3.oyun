extends Node
## Darbe hissi: vuruş duraklaması (hit-stop), ağır çekim, kan / kıvılcım / kıymık / toz patlamaları,
## kumda kalan kan izleri ve telefon titreşimi.
## Parçacıklar her sahnede havuzlanır; GLES3/mobilde güvenli olsun diye CPUParticles3D kullanılır.

const TEX := "res://assets/textures/fx/"
const MAX_SPLATS := 36
## tür -> havuzdaki en çok düğüm
const POOL_MAX := {"blood": 6, "mist": 4, "sparks": 4, "flash": 3, "splinters": 3, "dust": 5, "sweat": 3, "drip": 4}

var _slow := 1.0 # ağır çekim çarpanı
var _stop := 1.0 # vuruş duraklaması çarpanı (ağır çekimin üstüne biner)
var _stop_token := 0
var _slow_token := 0
var _pools := {}
var _pool_i := {}
var _scene_id := 0
var _splats: Array[MeshInstance3D] = []
var _splat_i := 0
var _lights: Array[OmniLight3D] = []
var _res := {}
var _last_buzz := 0
var _lpf: AudioEffectLowPassFilter
var _lpf_on := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# düşük canda dünya boğuklaşır (ana kanalın başına alçak geçiren süzgeç)
	_lpf = AudioEffectLowPassFilter.new()
	_lpf.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(0, _lpf, 0)
	AudioServer.set_bus_effect_enabled(0, 0, false)

## Düşük can etkisi (0 = yok, 1 = ölmek üzere): sesler boğuklaşır.
func low_health(k: float) -> void:
	var on := k > 0.01
	if on != _lpf_on:
		_lpf_on = on
		AudioServer.set_bus_effect_enabled(0, 0, on)
	if on:
		_lpf.cutoff_hz = lerpf(9000.0, 1100.0, clampf(k, 0.0, 1.0))

# ------------------------------------------------------------------ zaman
## Kısa vuruş duraklaması: dünya `dur` gerçek saniye boyunca neredeyse durur (kılıç ete/kalkana takılır).
func hit_stop(dur: float, scale: float = 0.03) -> void:
	if dur <= 0.0:
		return
	if Net.online:
		dur *= 0.5 # co-op'ta ağ yumuşatması bozulmasın
	_stop_token += 1
	var tok := _stop_token
	_stop = minf(_stop, scale) if _stop < 1.0 else scale
	_apply_time()
	await get_tree().create_timer(dur, true, false, true).timeout
	if tok == _stop_token:
		_stop = 1.0
		_apply_time()

## Ağır çekim (öldürücü darbe, mükemmel savunma). Sonunda yumuşakça normale döner; sesler de kalınlaşır.
func slow_mo(dur: float, scale: float = 0.3, audio: bool = true) -> void:
	if Net.online:
		scale = maxf(scale, 0.6)
		dur *= 0.5
	_slow_token += 1
	var tok := _slow_token
	_slow = scale
	_apply_time()
	if audio:
		AudioServer.playback_speed_scale = lerpf(1.0, scale, 0.35)
	await get_tree().create_timer(dur, true, false, true).timeout
	for i in 8:
		if tok != _slow_token:
			return
		var f := (i + 1) / 8.0
		_slow = lerpf(scale, 1.0, f * f)
		_apply_time()
		if audio:
			AudioServer.playback_speed_scale = lerpf(lerpf(1.0, scale, 0.35), 1.0, f)
		await get_tree().create_timer(0.035, true, false, true).timeout
	if tok == _slow_token:
		_slow = 1.0
		_apply_time()
		AudioServer.playback_speed_scale = 1.0

func _apply_time() -> void:
	Engine.time_scale = clampf(_slow * _stop, 0.01, 1.0)

## Sahne değişirken: zaman ve ses normale, havuzlar sıfırlanır.
func reset() -> void:
	_stop_token += 1
	_slow_token += 1
	_slow = 1.0
	_stop = 1.0
	_apply_time()
	AudioServer.playback_speed_scale = 1.0
	low_health(0.0)

# ------------------------------------------------------------------ titreşim
## Telefon titreşimi (ayarlardan kapatılabilir). `amp` 0..1.
func buzz(ms: int, amp: float = 0.6) -> void:
	if not Game.is_mobile() or not bool(Game.settings.get("vibrate", true)):
		return
	var now := Time.get_ticks_msec()
	if now - _last_buzz < 40:
		return
	_last_buzz = now
	Input.vibrate_handheld(ms, clampf(amp, 0.05, 1.0))

static func gore() -> bool:
	return bool(Game.settings.get("gore", true))

# ------------------------------------------------------------------ malzeme türleri
## Silahın vurduğu yerde ne olur: "blade" (kesici, kan), "wood" (tahta kılıç), "fist".
static func weapon_kind(id: String) -> String:
	if id == "fists" or id == "":
		return "fist"
	if id == "rudis":
		return "wood"
	return "blade"

## Kalkanın yüzeyi: "metal" (tunç kaplı), "wood", "wicker" (hasır), "arm" (kalkansız önkol).
static func shield_kind(id: String) -> String:
	match id:
		"aspis":
			return "metal"
		"wicker":
			return "wicker"
		"none", "":
			return "arm"
	return "wood"

# ------------------------------------------------------------------ efektler
## Ete isabet: kesici silahta kan, tahta kılıç ve yumrukta ter/toz sıçraması.
func flesh(pos: Vector3, dir: Vector3, weapon: String, strength: float = 1.0) -> void:
	match weapon_kind(weapon):
		"blade":
			blood(pos, dir, strength)
		_:
			_emit("sweat", pos, dir)
			if strength > 1.2:
				_emit("dust", pos, dir)

## Kan fışkırması + kan buğusu; damlalar yere inince kumda leke kalır.
## Ayarlardan kan kapatılmışsa yerine ter/toz sıçraması çıkar.
func blood(pos: Vector3, dir: Vector3, strength: float = 1.0) -> void:
	var d := _flat_dir(dir)
	if not gore():
		_emit("sweat", pos, (d + Vector3.UP * 0.3).normalized())
		return
	_emit("blood", pos, (d + Vector3.UP * 0.25).normalized())
	if strength > 1.15:
		_emit("blood", pos, (d.rotated(Vector3.UP, randf_range(-0.6, 0.6)) + Vector3.UP * 0.4).normalized())
	_emit("mist", pos, d)
	if strength > 0.6:
		_emit("drip", pos, Vector3.DOWN)
	_ground_blood_later(pos, d, 0.55 + 0.35 * strength, 0.28)
	if strength > 1.4:
		_ground_blood_later(pos + d * 0.5, d, 0.5 + 0.3 * strength, 0.42)

## Metale isabet (tunç kalkan, miğfer, kılıç kılıca): kıvılcım + kısa parlama.
func sparks(pos: Vector3, normal: Vector3, strength: float = 1.0) -> void:
	_emit("sparks", pos, normal)
	_emit("flash", pos, normal)
	if strength > 1.2:
		_emit("sparks", pos, normal.rotated(Vector3.UP, 0.5))
	_light_flash(pos, Color(1.0, 0.75, 0.4), 2.2 * strength)

## Tahta / hasır kalkana isabet: kıymıklar ve toz.
func splinters(pos: Vector3, normal: Vector3, wicker: bool = false) -> void:
	_emit("splinters", pos, normal)
	_emit("dust", pos, normal)
	if wicker:
		_emit("sweat", pos, normal) # kuru hasır tozu

## Kum tozu (düşme, sert iniş, kaçınma).
func dust(pos: Vector3, strength: float = 1.0) -> void:
	_emit("dust", pos, Vector3.UP)
	if strength > 1.3:
		_emit("dust", pos + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3)), Vector3.UP)

## Kalkana / yüzeye vuruş: malzemeye göre doğru efekt.
func surface_hit(kind: String, pos: Vector3, normal: Vector3, strength: float = 1.0) -> void:
	match kind:
		"metal":
			sparks(pos, normal, strength)
		"wood":
			splinters(pos, normal)
			if strength > 1.2:
				_emit("sparks", pos, normal) # tunç kalkan göbeği
		"wicker":
			splinters(pos, normal, true)
		_:
			_emit("sweat", pos, normal)

func _flat_dir(dir: Vector3) -> Vector3:
	var d := Vector3(dir.x, 0, dir.z)
	if d.length() < 0.01:
		return Vector3.FORWARD
	return d.normalized()

# ------------------------------------------------------------------ havuz
func _scene() -> Node:
	var sc := get_tree().current_scene
	if sc == null:
		return null
	if sc.get_instance_id() != _scene_id:
		_scene_id = sc.get_instance_id()
		_pools.clear()
		_pool_i.clear()
		_splats.clear()
		_lights.clear()
		_splat_i = 0
	return sc

func _emit(kind: String, pos: Vector3, dir: Vector3) -> void:
	var sc := _scene()
	if sc == null or not sc.is_inside_tree():
		return
	var pool: Array = _pools.get(kind, [])
	_pools[kind] = pool
	var p: CPUParticles3D = null
	for c in pool:
		if is_instance_valid(c) and not (c as CPUParticles3D).emitting:
			p = c
			break
	if p == null:
		if pool.size() < int(POOL_MAX.get(kind, 3)):
			p = _make(kind)
			sc.add_child(p)
			pool.append(p)
		else:
			var i: int = int(_pool_i.get(kind, 0)) % pool.size()
			_pool_i[kind] = i + 1
			p = pool[i]
			if not is_instance_valid(p):
				return
	var d := dir.normalized() if dir.length() > 0.001 else Vector3.UP
	var up := Vector3.UP if absf(d.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	p.global_transform = Transform3D(Basis.looking_at(d, up), pos)
	p.restart()

func _q() -> int:
	return Game.quality()

func _make(kind: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Fx_" + kind
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 1.0
	p.local_coords = false
	p.direction = Vector3(0, 0, -1)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lo := _q() == 0
	match kind:
		"blood":
			p.amount = 16 if lo else 34
			p.lifetime = 0.8
			p.mesh = _drop_mesh(0.013, 0.07)
			p.material_override = _mat_lit("blood", Color(0.42, 0.02, 0.02), 0.2)
			p.particle_flag_align_y = true
			p.spread = 30.0
			p.initial_velocity_min = 1.8
			p.initial_velocity_max = 5.6
			p.gravity = Vector3(0, -9.8, 0)
			p.damping_min = 0.4
			p.damping_max = 1.2
			p.scale_amount_min = 0.5
			p.scale_amount_max = 1.6
			p.scale_amount_curve = _curve([Vector2(0, 1.0), Vector2(0.7, 0.9), Vector2(1, 0.3)])
		"drip":
			p.amount = 6 if lo else 10
			p.lifetime = 0.6
			p.explosiveness = 0.6
			p.mesh = _drop_mesh(0.009, 0.03)
			p.material_override = _mat_lit("blood", Color(0.42, 0.02, 0.02), 0.2)
			p.particle_flag_align_y = true
			p.spread = 18.0
			p.initial_velocity_min = 0.2
			p.initial_velocity_max = 0.9
			p.gravity = Vector3(0, -9.8, 0)
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			p.emission_sphere_radius = 0.06
		"mist":
			p.amount = 4 if lo else 7
			p.lifetime = 0.55
			p.mesh = _quad(0.34)
			p.material_override = _mat_billboard("mist", "soft_dot.png", Color(0.42, 0.02, 0.02, 0.8), false)
			p.spread = 40.0
			p.initial_velocity_min = 0.4
			p.initial_velocity_max = 1.4
			p.gravity = Vector3(0, -1.2, 0)
			p.damping_min = 1.5
			p.damping_max = 2.5
			p.scale_amount_min = 0.7
			p.scale_amount_max = 1.3
			p.scale_amount_curve = _curve([Vector2(0, 0.6), Vector2(1, 2.4)])
			p.color_ramp = _grad([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0)])
		"sparks":
			p.amount = 12 if lo else 22
			p.lifetime = 0.32
			p.mesh = _drop_mesh(0.006, 0.06)
			p.material_override = _mat_glow("spark", Color(1.0, 0.72, 0.32), 4.0)
			p.particle_flag_align_y = true
			p.spread = 70.0
			p.initial_velocity_min = 3.0
			p.initial_velocity_max = 8.0
			p.gravity = Vector3(0, -9.8, 0)
			p.damping_min = 1.0
			p.damping_max = 3.0
			p.scale_amount_min = 0.5
			p.scale_amount_max = 1.3
			p.scale_amount_curve = _curve([Vector2(0, 1.0), Vector2(1, 0.2)])
			p.color_ramp = _grad([Color(1, 1, 0.8, 1), Color(1, 0.5, 0.15, 1), Color(0.6, 0.15, 0.02, 0)])
		"flash":
			p.amount = 1
			p.lifetime = 0.09
			p.mesh = _quad(0.5)
			p.material_override = _mat_billboard("flash", "soft_dot.png", Color(1.0, 0.85, 0.55, 1.0), true)
			p.spread = 0.0
			p.initial_velocity_min = 0.0
			p.initial_velocity_max = 0.0
			p.gravity = Vector3.ZERO
			p.scale_amount_curve = _curve([Vector2(0, 1.0), Vector2(1, 0.2)])
			p.color_ramp = _grad([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		"splinters":
			p.amount = 8 if lo else 14
			p.lifetime = 0.75
			var bm := BoxMesh.new()
			bm.size = Vector3(0.05, 0.008, 0.016)
			p.mesh = bm
			p.material_override = _mat_lit("wood", Color(0.62, 0.46, 0.28), 0.8)
			p.particle_flag_rotate_y = true
			p.angle_min = 0.0
			p.angle_max = 360.0
			p.angular_velocity_min = -720.0
			p.angular_velocity_max = 720.0
			p.spread = 60.0
			p.initial_velocity_min = 1.8
			p.initial_velocity_max = 4.2
			p.gravity = Vector3(0, -9.8, 0)
			p.scale_amount_min = 0.6
			p.scale_amount_max = 1.6
		"dust":
			p.amount = 5 if lo else 9
			p.lifetime = 1.1
			p.mesh = _quad(0.6)
			p.material_override = _mat_billboard("dust", "dust.png", Color(0.74, 0.64, 0.48, 0.68), false)
			p.spread = 75.0
			p.initial_velocity_min = 0.3
			p.initial_velocity_max = 1.3
			p.gravity = Vector3(0, -0.4, 0)
			p.damping_min = 1.5
			p.damping_max = 2.5
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			p.emission_sphere_radius = 0.15
			p.scale_amount_min = 0.6
			p.scale_amount_max = 1.4
			p.scale_amount_curve = _curve([Vector2(0, 0.5), Vector2(1, 2.2)])
			p.color_ramp = _grad([Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.0)])
		"sweat":
			p.amount = 8 if lo else 14
			p.lifetime = 0.45
			p.mesh = _drop_mesh(0.006, 0.02)
			p.material_override = _mat_lit("sweat", Color(0.85, 0.85, 0.8, 0.55), 0.1, true)
			p.particle_flag_align_y = true
			p.spread = 45.0
			p.initial_velocity_min = 1.2
			p.initial_velocity_max = 3.2
			p.gravity = Vector3(0, -9.8, 0)
	return p

# ------------------------------------------------------------------ havadaki toz zerreleri
## Güneşte süzülen toz zerreleri: kameranın çevresinde dünya uzayında yavaşça savrulur (arena, avlu).
func motes(cam: Node3D, amount: int = 70) -> void:
	if cam == null or _q() == 0:
		return
	var p := CPUParticles3D.new()
	p.name = "DustMotes"
	p.amount = amount if _q() >= 2 else int(amount * 0.6)
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(5.0, 2.2, 5.0)
	p.position = Vector3(0, 0.2, -3.0)
	p.direction = Vector3(1, 0.15, 0.3)
	p.spread = 180.0
	p.initial_velocity_min = 0.02
	p.initial_velocity_max = 0.12
	p.gravity = Vector3(0.05, -0.008, 0.02)
	p.mesh = _quad(0.018)
	p.material_override = _mat_billboard("mote", "soft_dot.png", Color(1.0, 0.93, 0.78, 0.55), true)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.6
	p.color_ramp = _grad([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cam.add_child(p)
	p.emitting = true

# ------------------------------------------------------------------ kumda kan
func _ground_blood_later(pos: Vector3, dir: Vector3, size: float, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	ground_blood(pos, dir, size)

## Kan lekesi: altındaki zemine (katman 1) yapışır, uçuş yönüne uzanır, yavaşça yayılır.
func ground_blood(pos: Vector3, dir: Vector3, size: float = 1.0) -> void:
	var sc := _scene()
	if sc == null or sc.get_viewport() == null:
		return
	var w3d := sc.get_viewport().world_3d
	if w3d == null:
		return
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.2, 0), pos + Vector3(0, -3.0, 0), 1)
	var hit := w3d.direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var n: Vector3 = hit["normal"]
	if n.dot(Vector3.UP) < 0.6:
		return
	var mi := _next_splat(sc)
	var d := _flat_dir(dir)
	d = (d - n * d.dot(n)).normalized()
	var x := d.rotated(n, randf_range(-0.35, 0.35))
	var z := x.cross(n).normalized()
	var s := randf_range(0.55, 0.95) * size
	mi.global_transform = Transform3D(Basis(x, n, z), (hit["position"] as Vector3) + n * (0.012 + _splat_i % 7 * 0.0012) + d * randf_range(0.2, 0.7) * size)
	mi.scale = Vector3(s * 0.35, 1, s * 0.35)
	mi.visible = true
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(s, 1, s), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _next_splat(sc: Node) -> MeshInstance3D:
	_splat_i += 1
	if _splats.size() < MAX_SPLATS:
		var mi := MeshInstance3D.new()
		mi.name = "BloodSplat"
		var pm := PlaneMesh.new()
		pm.size = Vector2(1, 1)
		mi.mesh = pm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = _splat_mat(_splats.size() % 4)
		sc.add_child(mi)
		_splats.append(mi)
		return mi
	var m := _splats[_splat_i % _splats.size()]
	if not is_instance_valid(m):
		_splats.clear()
		return _next_splat(sc)
	return m

func _splat_mat(i: int) -> Material:
	var key := "splat%d" % i
	if _res.has(key):
		return _res[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TEX + "blood_splat_%d.png" % (i + 1))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.3
	m.metallic_specular = 0.6
	m.render_priority = 1
	_res[key] = m
	return m

# ------------------------------------------------------------------ ışık
func _light_flash(pos: Vector3, c: Color, energy: float) -> void:
	if _q() == 0:
		return
	var sc := _scene()
	if sc == null:
		return
	var l: OmniLight3D = null
	for x in _lights:
		if is_instance_valid(x) and not x.visible:
			l = x
			break
	if l == null:
		if _lights.size() >= 2:
			l = _lights[0]
		else:
			l = OmniLight3D.new()
			l.omni_range = 2.6
			l.shadow_enabled = false
			sc.add_child(l)
			_lights.append(l)
	if not is_instance_valid(l):
		_lights.clear()
		return
	l.global_position = pos
	l.light_color = c
	l.light_energy = energy
	l.visible = true
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.12)
	tw.tween_callback(func(): l.visible = false)

# ------------------------------------------------------------------ paylaşılan kaynaklar
## Uçuş yönüne uzayan damla (hız yönüne hizalanır): alçak çokgenli elipsoit.
func _drop_mesh(w: float, h: float) -> Mesh:
	var key := "drop%.3f_%.3f" % [w, h]
	if not _res.has(key):
		var sm := SphereMesh.new()
		sm.radius = w
		sm.height = h
		sm.radial_segments = 6
		sm.rings = 3
		_res[key] = sm
	return _res[key]

func _quad(s: float) -> Mesh:
	var key := "quad%.2f" % s
	if not _res.has(key):
		var q := QuadMesh.new()
		q.size = Vector2(s, s)
		_res[key] = q
	return _res[key]

func _mat_lit(key: String, c: Color, rough: float, transparent: bool = false) -> Material:
	key = "lit_" + key
	if not _res.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic_specular = 0.6
		if transparent:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_res[key] = m
	return _res[key]

func _mat_glow(key: String, c: Color, energy: float) -> Material:
	key = "glow_" + key
	if not _res.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c * energy
		m.vertex_color_use_as_albedo = true
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_res[key] = m
	return _res[key]

func _mat_billboard(key: String, tex: String, c: Color, additive: bool) -> Material:
	key = "bb_" + key
	if not _res.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(TEX + tex)
		m.albedo_color = c
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		if additive:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_res[key] = m
	return _res[key]

static func _curve(pts: Array) -> Curve:
	var c := Curve.new()
	c.max_value = 3.0
	for p in pts:
		c.add_point(p)
	return c

static func _grad(cols: Array) -> Gradient:
	var g := Gradient.new()
	g.colors = PackedColorArray(cols)
	var offs := PackedFloat32Array()
	for i in cols.size():
		offs.append(float(i) / maxf(1.0, cols.size() - 1))
	g.offsets = offs
	return g
