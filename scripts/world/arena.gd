extends WorldBase
## Efes Amfitiyatrosu: eliptik arena, basamaklı oturma yerleri, binlerce seyirci, velarium,
## editörün locası, kapılar. Turnuva ve gösteri dövüşlerini ev sahibi yürütür.

const A0 := 26.0 # arena yarı eksenleri
const B0 := 18.0
const PODIUM_H := 3.6
const STEPS := 22
const STEP_D := 0.85
const STEP_H := 0.5

var crowd: Crowd
var crowd_audio: CrowdAudio
var mode := "exhibition"
var tour: Dictionary = {}
var round_i := 0
var rounds := 1
var state := "intro"
var enemies: Array = []
var _st := 0.0
var _enemy_seq := 0
var _exit_gate: Interactable
var _gate_w: Node3D
var _announcer_pos := Vector3(0, 0, -B0 + 2.5)
var _crowd_t := 0.0
var _result_applied := false
## Tur süresi: dolarsa canı (oranca) daha çok kalan taraf turu alır.
const ROUND_TIME := 120.0
var _round_t := 0.0
var _clock_on := false
## Yan hedefler (bu makinedeki oyuncu için): ödülü zaferde verilir.
var _combos := 0
var _masters := 0
var _won := false
## Ana menü vitrini: bu noktanın çevresinde (kamera) seyirci oturtulmaz.
var crowd_hole := Vector3.INF
var crowd_hole_r := 0.0
const BONUS := {"kombo": [2, 8, 1], "ustaca": [1, 12, 2]} # gereken, denarius, ün

func build() -> void:
	allow_pvp = false
	lethal_world = true
	var parts := Game.spawn_tag.split(":")
	mode = parts[0] if parts.size() > 0 and parts[0] != "" else "exhibition"
	var tid := parts[1] if parts.size() > 1 else ""
	for t in DB.TOURNAMENTS:
		if t["id"] == tid:
			tour = t
	if mode == "tournament" and tour.is_empty():
		mode = "exhibition"
	rounds = int(tour.get("rounds", 1)) if mode == "tournament" else 1

	var sand := B.mat("sand", 0.55)
	var stone := B.mat("sandstone", 0.3)
	var marble := B.mat("marble", 0.4)
	B.ground(self, 600, B.terrain_mat())
	# arena zemini (elips)
	var floor_mi := MeshInstance3D.new()
	floor_mi.mesh = _ellipse_disc(A0 + 0.5, B0 + 0.5, 64)
	floor_mi.material_override = sand
	floor_mi.position.y = 0.015
	add_child(floor_mi)
	# podyum duvarı (iç yüz + üst), kapılar doğu ve batıda
	var wall := MeshInstance3D.new()
	wall.mesh = _podium_mesh()
	wall.material_override = B.mat("plaster", 0.4, Color(0.95, 0.9, 0.85))
	add_child(wall)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = wall.mesh.create_trimesh_shape()
	sb.add_child(cs)
	wall.add_child(sb)
	# podyum üstü kırmızı bant
	var band := MeshInstance3D.new()
	band.mesh = _ring_band(A0, B0, PODIUM_H - 0.5, PODIUM_H - 0.2, 72)
	band.material_override = B.color_mat(Color(0.55, 0.1, 0.07))
	add_child(band)
	# oturma basamakları
	var cav := MeshInstance3D.new()
	cav.mesh = _cavea_mesh()
	cav.material_override = stone
	add_child(cav)
	# dış duvar (kemerli görünüm için iki kat)
	var outer_a := A0 + 1.2 + STEPS * STEP_D
	var outer_b := B0 + 1.2 + STEPS * STEP_D
	var ow := MeshInstance3D.new()
	ow.mesh = _ring_wall(outer_a + 0.6, outer_b + 0.6, 0.0, PODIUM_H + STEPS * STEP_H + 3.5, 72, false)
	ow.material_override = stone
	add_child(ow)
	_arches(outer_a + 0.62, outer_b + 0.62)
	# kapılar
	_gate(Vector3(A0 + 0.4, 0, 0), 0.0, "Porta Triumphalis")
	_gate_w = _gate(Vector3(-A0 - 0.4, 0, 0), PI, "Porta Libitinensis")
	# editör locası (kuzey)
	_pulvinar()
	# sancaklar (eskiden havada duran tente şeritleri vardı)
	_banners(outer_a, outer_b)
	# meşaleler podyum üstünde
	for i in 8:
		var t := float(i) / 8.0 * TAU + PI / 8.0
		var p := Vector3(cos(t) * (A0 + 0.4), PODIUM_H, sin(t) * (B0 + 0.4))
		B.prop(self, "brazier", p, 0.0, 0.8, "none")
		B.fire(self, p + Vector3(0, 0.7, 0), 0.7)
	# seyirciler
	crowd = Crowd.new()
	add_child(crowd)
	_populate_crowd()
	# kalabalığın sesi: tribün yarı eksenleri (ıslık/bağırış tribünün rastgele noktalarından)
	crowd_audio = CrowdAudio.new()
	crowd_audio.ra = A0 + 4.0
	crowd_audio.rb = B0 + 4.0
	add_child(crowd_audio)
	# doğum noktaları
	spawns["default"] = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(A0 - 2.5, 0.1, 0))
	_exit_gate = Interactable.make(self, Vector3(A0 - 0.5, 1.2, 0), "Ludus'a dön", _leave, 3.0)
	_exit_gate.enabled = false
	# tribünlerin üstünde dönen güvercinler ve kırlangıçlar
	Fauna.flock(self, "pigeon", Vector3(0, 0, 0), 12, 30.0, 26.0, 31)
	Fauna.flock(self, "swallow", Vector3(0, 0, 0), 10, 22.0, 18.0, 32)
	# dışarıda tepeler
	var hill := B.mat("dry_grass", 0.05, Color(0.85, 0.85, 0.75))
	for i in 7:
		var ang := float(i) / 7.0 * TAU
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 90
		sm.height = 180
		sm.radial_segments = 16
		sm.rings = 8
		mi.mesh = sm
		mi.material_override = hill
		mi.scale = Vector3(1, 0.25, 1)
		mi.position = Vector3(cos(ang) * 250, -6, sin(ang) * 250)
		add_child(mi)

## Ana menü vitrini: kalabalık hareketli, uğultusu kısık; kapılar ve işaretler etkileşimsiz.
func showcase_ready() -> void:
	_exit_gate.enabled = false
	crowd.cheer(0.35)

## Taş çanak: açık havada bile belirgin yankı; tribün çatılarında güvercinler.
func soundscape_config() -> Dictionary:
	return {"insects": 0.25, "pigeons": [Vector3(0, 0, 0)], "outdoor_wet": 0.1, "outdoor_room": 0.85, "hawk": true}

## Arena zemini kum, tribünler ve geçitler taş.
func surface_at(p: Vector3) -> String:
	var e := pow(p.x / A0, 2.0) + pow(p.z / B0, 2.0)
	return "sand" if e < 1.0 and p.y < 0.5 else "stone"

# ------------------------------------------------------------------ geometri
func _ellipse_disc(a: float, b: float, seg: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in seg:
		var t0 := float(i) / seg * TAU
		var t1 := float(i + 1) / seg * TAU
		# Godot'da ön yüz saat yönünde: yukarıdan bakınca görünsün (eskiden ters dönüktü, kum görünmüyordu)
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(cos(t0) * a, 0, sin(t0) * b))
		st.add_vertex(Vector3(cos(t1) * a, 0, sin(t1) * b))
	return st.commit()

func _in_gate(t: float) -> bool:
	var tt := wrapf(t, -PI, PI)
	return absf(tt) < 0.12 or absf(absf(tt) - PI) < 0.12

func _podium_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 96
	for i in seg:
		var t0 := float(i) / seg * TAU
		var t1 := float(i + 1) / seg * TAU
		if _in_gate((t0 + t1) * 0.5):
			continue
		var p0 := Vector3(cos(t0) * A0, 0, sin(t0) * B0)
		var p1 := Vector3(cos(t1) * A0, 0, sin(t1) * B0)
		var q0 := Vector3(cos(t0) * (A0 + 1.2), 0, sin(t0) * (B0 + 1.2))
		var q1 := Vector3(cos(t1) * (A0 + 1.2), 0, sin(t1) * (B0 + 1.2))
		var up := Vector3(0, PODIUM_H, 0)
		_quad(st, p0, p1, p1 + up, p0 + up)
		_quad(st, p0 + up, p1 + up, q1 + up, q0 + up)
	st.generate_normals()
	return st.commit()

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)
	st.add_vertex(a)
	st.add_vertex(d)
	st.add_vertex(c)

func _ring_band(a: float, b: float, y0: float, y1: float, seg: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in seg:
		var t0 := float(i) / seg * TAU
		var t1 := float(i + 1) / seg * TAU
		if _in_gate((t0 + t1) * 0.5):
			continue
		var p0 := Vector3(cos(t0) * (a - 0.02), y0, sin(t0) * (b - 0.02))
		var p1 := Vector3(cos(t1) * (a - 0.02), y0, sin(t1) * (b - 0.02))
		_quad(st, p0, p1, p1 + Vector3(0, y1 - y0, 0), p0 + Vector3(0, y1 - y0, 0))
	st.generate_normals()
	return st.commit()

func _cavea_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 72
	for s in STEPS:
		var a := A0 + 1.2 + s * STEP_D
		var b := B0 + 1.2 + s * STEP_D
		var y := PODIUM_H + s * STEP_H
		for i in seg:
			var t0 := float(i) / seg * TAU
			var t1 := float(i + 1) / seg * TAU
			var r0 := Vector3(cos(t0) * a, y, sin(t0) * b)
			var r1 := Vector3(cos(t1) * a, y, sin(t1) * b)
			var h := Vector3(0, STEP_H, 0)
			var o0 := Vector3(cos(t0) * (a + STEP_D), y + STEP_H, sin(t0) * (b + STEP_D))
			var o1 := Vector3(cos(t1) * (a + STEP_D), y + STEP_H, sin(t1) * (b + STEP_D))
			_quad(st, r0, r1, r1 + h, r0 + h) # basamak yüzü
			_quad(st, r0 + h, r1 + h, o1, o0) # oturma yeri
	st.generate_normals()
	return st.commit()

func _ring_wall(a: float, b: float, y0: float, y1: float, seg: int, inward: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in seg:
		var t0 := float(i) / seg * TAU
		var t1 := float(i + 1) / seg * TAU
		var p0 := Vector3(cos(t0) * a, y0, sin(t0) * b)
		var p1 := Vector3(cos(t1) * a, y0, sin(t1) * b)
		var h := Vector3(0, y1 - y0, 0)
		if inward:
			_quad(st, p0, p1, p1 + h, p0 + h)
		else:
			_quad(st, p1, p0, p0 + h, p1 + h)
	st.generate_normals()
	return st.commit()

func _arches(a: float, b: float) -> void:
	# dış cephede koyu kemer açıklıkları (iki kat), MultiMesh ile ucuz
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(2.2, 3.4, 0.2)
	mm.mesh = bm
	var n := 48
	mm.instance_count = n * 2
	for f in 2:
		for i in n:
			var t := float(i) / n * TAU
			var p := Vector3(cos(t) * (a + 0.08), 2.2 + f * 5.2, sin(t) * (b + 0.08))
			var nrm := Vector3(cos(t) / a, 0, sin(t) / b).normalized()
			var basis := Basis.looking_at(nrm, Vector3.UP)
			mm.set_instance_transform(f * n + i, Transform3D(basis, p))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = B.color_mat(Color(0.18, 0.13, 0.1))
	add_child(mmi)

func _gate(pos: Vector3, rot: float, label: String) -> Node3D:
	var g := Node3D.new()
	g.position = pos
	g.rotation.y = rot
	add_child(g)
	var stone := B.mat("sandstone", 0.35)
	B.box(g, Vector3(6, 3.6, 0.8), Vector3(3, 1.8, 3.3), stone)
	B.box(g, Vector3(6, 3.6, 0.8), Vector3(3, 1.8, -3.3), stone)
	B.box(g, Vector3(6, 0.8, 7.4), Vector3(3, 4.0, 0), stone, false)
	B.box(g, Vector3(0.4, 3.6, 6), Vector3(5.8, 1.8, 0), B.color_mat(Color(0.06, 0.05, 0.04)))
	# parmaklık (kaldırılabilir)
	var grate := Node3D.new()
	grate.name = "Grate"
	g.add_child(grate)
	var iron := B.color_mat(Color(0.2, 0.18, 0.16), 0.5, 0.7)
	for z in range(-5, 6):
		B.box(grate, Vector3(0.08, 3.4, 0.08), Vector3(0.6, 1.7, z * 0.5), iron, false)
	for y in [0.6, 1.8, 3.0]:
		B.box(grate, Vector3(0.08, 0.08, 5.6), Vector3(0.6, y, 0), iron, false)
	# kapı ağzında görünmez engel (oyuncular kaçamasın)
	var blocker := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.4, 4, 6)
	cs.shape = bs
	blocker.add_child(cs)
	blocker.position = Vector3(0.7, 2, 0)
	g.add_child(blocker)
	B.sign(g, label.to_upper(), "", Vector3(-0.05, 4.0, 0), -PI * 0.5, "plaque", 0.9)
	B.fire(g, Vector3(-0.3, 3.3, 2.9), 0.6)
	B.fire(g, Vector3(-0.3, 3.3, -2.9), 0.6)
	return g

func _pulvinar() -> void:
	var z := -(B0 + 1.2)
	var base := Node3D.new()
	base.position = Vector3(0, PODIUM_H, z - 1.5)
	add_child(base)
	var marble := B.mat("marble", 0.5)
	B.box(base, Vector3(10, 1.6, 5), Vector3(0, 0.8, -1.0), marble)
	for x in [-4.5, -1.5, 1.5, 4.5]:
		B.column(base, Vector3(x, 1.6, 1.0), 4.2, 0.22)
	var canopy := B.box(base, Vector3(10.4, 0.15, 5.4), Vector3(0, 5.9, -0.8), B.mat("cloth_red", 0.6), false)
	canopy.rotation.x = deg_to_rad(-5)
	B.box(base, Vector3(10, 1.4, 0.15), Vector3(0, 1.7, 1.45), B.mat("cloth_red", 0.6), false)
	var ed := spawn_actor(base, Actor, "lanista", "Prokonsül", base.global_position + Vector3(0, 1.6, 0.3), 0.0, Color(0.85, 0.7, 1.0), "editor")
	ed.idle_anim = "sit"
	ed.body.play("sit")
	for x in [-3.5, 3.5]:
		spawn_actor(base, Actor, "guard", "", base.global_position + Vector3(x, 1.6, 0.6), 0.0, Color.WHITE, "eguard%d" % int(x))
	B.sign(base, "PVLVINAR", "Prokonsül Locası", Vector3(0, 0.95, 1.6), 0.0, "plaque", 0.8)

## Flamalar: podyum duvarında ve en üst sıranın arkasındaki duvarda asılı kızıl SPQR sancakları.
func _banners(outer_a: float, outer_b: float) -> void:
	# dalgalanan kumaş (köşeler sabit, alt kenar rüzgârla oynar); düşük kalitede düz malzeme
	var m: Material
	if Game.quality() >= 1:
		var sm := ShaderMaterial.new()
		sm.shader = preload("res://assets/shaders/flag.gdshader")
		sm.set_shader_parameter("albedo_tex", B.tex("banner_laurel"))
		m = sm
	else:
		var st := StandardMaterial3D.new()
		st.albedo_texture = B.tex("banner_laurel")
		st.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		st.alpha_scissor_threshold = 0.5
		st.cull_mode = BaseMaterial3D.CULL_DISABLED
		st.roughness = 0.9
		m = st
	var low := QuadMesh.new()
	low.size = Vector2(1.5, 3.0)
	low.subdivide_width = 4
	low.subdivide_depth = 10
	var high := QuadMesh.new()
	high.size = Vector2(1.7, 3.4)
	high.subdivide_width = 4
	high.subdivide_depth = 10
	var top_y := PODIUM_H + STEPS * STEP_H + 3.5
	var n := 14
	for i in n:
		var t := (float(i) + 0.5) / n * TAU
		var deg := rad_to_deg(wrapf(t, -PI, PI))
		# kapıların ve locanın önünü kapatma
		if absf(deg) < 12.0 or absf(absf(deg) - 180.0) < 12.0 or absf(deg + 90.0) < 16.0:
			continue
		var dir := Vector3(cos(t), 0, sin(t))
		# podyum duvarı (arenaya bakan yüz)
		var p1 := Vector3(cos(t) * (A0 - 0.06), PODIUM_H - 0.25 - 1.5, sin(t) * (B0 - 0.06))
		_banner_at(low, m, p1, dir)
		# en üstteki duvar
		var p2 := Vector3(cos(t) * (outer_a + 0.45), top_y - 0.2 - 1.7, sin(t) * (outer_b + 0.45))
		_banner_at(high, m, p2, dir)

func _banner_at(q: QuadMesh, m: Material, p: Vector3, out_dir: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = q
	if m is ShaderMaterial:
		m = m.duplicate()
		(m as ShaderMaterial).set_shader_parameter("phase", p.x * 0.37 + p.z * 0.21)
	mi.material_override = m
	# dörtgenin önü (+Z) arenanın merkezine baksın
	mi.basis = Basis.looking_at(out_dir, Vector3.UP)
	mi.position = p
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _populate_crowd() -> void:
	var seats: Array = []
	var meshy: Array = []
	var q := Game.quality()
	var spacing: float = [1.15, 0.85, 0.72][clampi(q, 0, 2)]
	var row_skip := 2 if q == 0 else 1
	var r := rng
	for s in range(0, STEPS, row_skip):
		var a := A0 + 1.2 + s * STEP_D + STEP_D * 0.45
		var b := B0 + 1.2 + s * STEP_D + STEP_D * 0.45
		var y := PODIUM_H + (s + 1) * STEP_H
		var per := TAU * sqrt((a * a + b * b) * 0.5)
		var count := int(per / spacing)
		for i in count:
			var t := (float(i) + r.randf_range(-0.2, 0.2)) / count * TAU
			# merdiven boşlukları ve loca
			var deg := rad_to_deg(wrapf(t, -PI, PI))
			if fmod(absf(deg) + 7.5, 30.0) < 2.4:
				continue
			if absf(deg + 90.0) < 14.0 and s < 9:
				continue
			if r.randf() < 0.08:
				continue
			var p := Vector3(cos(t) * a, y, sin(t) * b)
			# vitrin kamerasının durduğu yerde seyirci olmasın
			if p.distance_to(crowd_hole) < crowd_hole_r:
				continue
			var yaw := atan2(p.x, p.z) # -Z yönü merkeze bakar
			if s < 2 and q >= 1 and i % 2 == 0:
				meshy.append([p, yaw])
			else:
				seats.append([p, yaw])
	crowd.populate(seats, meshy, STEP_H, STEP_D)

# ------------------------------------------------------------------ akış
func after_spawn() -> void:
	Sfx.play_music("arena", 2.0, -12.0)
	if player:
		Fx.motes(player.cam, 80) # güneşte süzülen kum tozu
	Sfx.stop_amb("crowd", 1.0)
	Sfx.stop_amb("day", 1.0)
	Sfx.stop_amb("market", 1.0)
	_st = 3.0
	state = "intro"
	hud.set_objective(("%s — Tur 1/%d" % [tour["tr"], rounds]) if mode == "tournament" else "Gösteri dövüşü")
	_refresh_goals()
	crowd.cheer(0.8)
	crowd_audio.bump(0.3)
	crowd_audio.play("cheer", -5.0)
	Sfx.play("horn", 0.0)

func _process(delta: float) -> void:
	super._process(delta)
	_crowd_t -= delta
	if _crowd_t <= 0.0:
		_crowd_t = randf_range(4.0, 9.0)
		if randf() < 0.15:
			crowd.do_wave(5.0)
	if showcase:
		return
	if crowd_audio:
		crowd_audio.calm = 0.45 if _clock_on else 0.25
	if _clock_on:
		_round_t = maxf(0.0, _round_t - delta)
		var sec := int(ceil(_round_t))
		hud.set_round_info("TUR %d/%d   ·   %02d:%02d" % [round_i + 1, rounds, sec / 60, sec % 60], _round_t < 15.0)
	if not (not Net.online or Net.is_host()):
		return
	_st -= delta
	match state:
		"intro":
			if _st <= 0.0:
				_announce_intro()
		"pre_round":
			# sunucu cümlesini bitirmeden tur başlamasın (en fazla 6 sn bekler)
			if _st <= 0.0 and (not Voice.narrating() or _st < -6.0):
				_start_round()
		"fight":
			_check_fight()
			if state == "fight" and _clock_on and _round_t <= 0.0:
				_round_timeout()
		"round_won":
			if _st <= 0.0:
				if round_i + 1 < rounds:
					round_i += 1
					state = "pre_round"
					_st = 3.0
					broadcast_event("next_round", [round_i])
				else:
					state = "victory"
					broadcast_event("victory", [])
		"defeat_wait":
			# sunucunun hükmü (missio) yarıda kesilmesin
			if _st <= 0.0 and (not Voice.narrating() or _st < -8.0):
				state = "done"
				Net.travel("res://scenes/ludus.tscn", "medicus")

func _announce_intro() -> void:
	state = "pre_round"
	_st = 6.0
	var names: Array = []
	for p in all_players():
		names.append(p.display_name)
	broadcast_event("announce", [Lines.ARENA_ANNOUNCE[0], 4.0])
	await get_tree().create_timer(3.2).timeout
	broadcast_event("announce", [Lines.ARENA_ANNOUNCE[1] % ", ".join(names), 3.5])

func _start_round() -> void:
	state = "fight"
	var n := maxi(1, all_players().size())
	var final := round_i == rounds - 1 and mode == "tournament"
	var base_lv: int = int(tour.get("base_lv", maxi(1, int(Game.p["level"]) - 1))) if mode == "tournament" else maxi(1, int(Game.p["level"]) + randi_range(-1, 0))
	var lv := base_lv + round_i + (2 if final else 0)
	var enames: Array = []
	var pool: Array = DB.ENEMY_NAMES.duplicate()
	pool.shuffle()
	for i in n:
		var et: Dictionary = DB.ENEMY_TYPES[randi() % DB.ENEMY_TYPES.size()]
		var nm: String = pool[i % pool.size()]
		if final and i == 0:
			nm = nm + " (Şampiyon)"
		var weapons := ["gladius", "gladius", "sica", "spatha", "kopis"]
		var shields := ["parma", "scutum", "aspis"]
		var w: String = weapons[clampi(lv / 4 + randi_range(-1, 0), 0, weapons.size() - 1)]
		var s: String = shields[clampi(lv / 5, 0, 2)] if et["model"] != "murmillo" else "scutum"
		var key := "e%d" % _enemy_seq
		_enemy_seq += 1
		var et_i := DB.ENEMY_TYPES.find(et)
		var pos := Vector3(-A0 + 3.0, 0.1, (i - (n - 1) * 0.5) * 2.5)
		var boss := final and i == 0
		if Net.online:
			_spawn_enemy.rpc(key, et_i, nm, lv, w, s, pos, boss)
		else:
			_spawn_enemy(key, et_i, nm, lv, w, s, pos, boss)
		enames.append("%s %s" % [et["tr"], nm])
	broadcast_event("announce", [Lines.ARENA_ANNOUNCE[2] % ", ".join(enames), 3.5])
	broadcast_event("fight_start", [round_i])

@rpc("authority", "call_local", "reliable")
func _spawn_enemy(key: String, et_i: int, nm: String, lv: int, w: String, s: String, pos: Vector3, boss: bool = false) -> void:
	var et: Dictionary = DB.ENEMY_TYPES[et_i]
	var f := spawn_fighter(self, et["model"], nm, lv, pos, et, w, s, key)
	f.rotation.y = -PI * 0.5
	f.nonlethal = false
	f.team = "enemy"
	# arena rakibi: daha dayanıklı, daha saldırgan, bağırıp çağırır
	f.make_arena_fighter(boss)
	f.defeated.connect(_on_enemy_defeated)
	enemies.append(f)
	_gate_w.get_node("Grate").position.y = 3.2
	# ev sahibi: en yakın oyuncuyu hedefle
	if not f.puppet:
		var tgt := _nearest_player(pos)
		if tgt:
			f.engage(tgt, true)
			# açılış sözü: rakibin adını okuyan sunucu sustuktan sonra
			var unarmed := Game.eq_weapon() == "fists" and tgt == player
			f.taunt_later("unarmed" if unarmed else "start", 0.8)

func _nearest_player(pos: Vector3) -> Node3D:
	var best: Node3D = null
	var bd := 1e9
	for p in all_players():
		if p.has_method("is_alive") and not p.is_alive():
			continue
		var d := (p as Node3D).global_position.distance_to(pos)
		if d < bd:
			bd = d
			best = p
	return best

func _check_fight() -> void:
	# hedefi düşen düşman yeni hedef seçer
	var alive_enemies := 0
	for e in enemies:
		var f: Fighter = e
		if not is_instance_valid(f) or not f.is_alive():
			continue
		alive_enemies += 1
		if f.state == "idle" or f.opponent == null or not f._opponent_valid():
			var t := _nearest_player(f.global_position)
			if t:
				f.engage(t, true)
	var alive_players := 0
	for p in all_players():
		if p.is_alive():
			alive_players += 1
	if alive_enemies == 0 and not enemies.is_empty():
		state = "round_won"
		_st = 6.0
		broadcast_event("round_won", [round_i])
	elif alive_players == 0:
		state = "defeat_wait"
		_st = 7.0
		broadcast_event("defeat", [])

## Süre doldu (ev sahibinde): canı oranca çok kalan taraf kazanır; rakipler pes eder ya da halk
## rakibi üstün sayar.
func _round_timeout() -> void:
	var pf := clampf(float(Game.p["hp"]) / maxf(1.0, Game.max_hp()), 0.0, 1.0)
	var ef := 0.0
	var n := 0
	for e in enemies:
		if is_instance_valid(e) and e.is_alive():
			ef += e.hp / maxf(1.0, e.max_hp)
			n += 1
	ef = ef / maxf(1, n)
	if pf >= ef:
		broadcast_event("timeout", [true])
		for e in enemies:
			if is_instance_valid(e) and e.is_alive():
				e.nonlethal = true
				e.hp = 0.0
				e._check_down("")
		_check_fight()
	else:
		for e in enemies:
			if is_instance_valid(e) and e.is_alive():
				e.disengage()
		broadcast_event("timeout", [false])
		state = "defeat_wait"
		_st = 7.0
		broadcast_event("defeat", [])

func _refresh_goals() -> void:
	var g: Array = []
	if mode == "tournament":
		g.append({"text": "%d turu da kazan" % rounds, "done": _won})
	else:
		g.append({"text": "Rakibini yen", "done": _won})
	var k: Array = BONUS["kombo"]
	var m: Array = BONUS["ustaca"]
	g.append({"text": "Kombo yap (%d/%d)  +%d den." % [mini(_combos, k[0]), k[0], k[1]], "done": _combos >= k[0]})
	g.append({"text": "Ustaca vuruş (%d/%d)  +%d den." % [mini(_masters, m[0]), m[0], m[1]], "done": _masters >= m[0]})
	hud.set_goals(g)

## Oyuncu kancaları (player.gd): yan hedefler ve kalabalık coşkusu.
func on_player_combo(_p: Node) -> void:
	_combos += 1
	crowd.cheer(0.8)
	crowd_audio.react("combo")
	_refresh_goals()

func on_player_master_strike(_p: Node, _res: String) -> void:
	_masters += 1
	crowd.cheer(1.0)
	crowd_audio.react("master")
	_refresh_goals()

## İnfaz: kalabalık ayağa kalkar.
func on_player_finisher(_p: Node, _t: Node) -> void:
	_masters += 1
	crowd.cheer(1.0)
	crowd_audio.react("master")
	crowd_audio.react("enemy_down")
	_refresh_goals()

func _on_enemy_defeated(_f: Fighter) -> void:
	crowd.cheer(1.0)
	crowd_audio.react("enemy_down")

func on_npc_hit_by_player(_a: Actor, res: String, _peer: int) -> void:
	if res == "hit":
		crowd.cheer(0.55)
		crowd_audio.react("hit")
	elif res in ["blocked", "parried"]:
		crowd_audio.react("blocked")
	elif res == "dead":
		crowd.cheer(1.0)

## Oyuncu darbe aldı (player.gd): kalabalık "Oooh!" der, savunmayı alkışlar.
func on_player_hit(_p: Node, res: String, heavy: bool) -> void:
	if res == "hit":
		crowd_audio.react("player_hurt" if heavy or randf() < 0.4 else "blocked")
	elif res == "parried":
		crowd_audio.react("hit")
	else:
		crowd_audio.react("blocked")

func on_event(kind: String, args: Array) -> void:
	match kind:
		"announce":
			Game.say("Praeco (Sunucu)", args[0], args[1])
			Sfx.play("horn_short", -4.0)
			crowd.cheer(0.7)
			crowd_audio.react("announce")
		"fight_start":
			round_i = args[0]
			_round_t = ROUND_TIME
			_clock_on = true
			hud.big_message("PVGNATE!", "Dövüşün!", 2.0)
			Game.combat_hint()
			Sfx.play("horn", 0.0)
			Sfx.play_music(_battle_track(), 1.5, -14.0)
			crowd.cheer(0.9)
			crowd_audio.react("fight_start")
		"timeout":
			_clock_on = false
			if args[0]:
				hud.big_message("SÜRE DOLDU", "Halk seni üstün buldu: rakip pes etti!", 3.0)
			else:
				hud.big_message("SÜRE DOLDU", "Halk rakibini üstün buldu...", 3.0)
			Sfx.play("horn_short", 0.0)
		"next_round":
			var r: int = args[0]
			round_i = r
			hud.set_objective("%s — Tur %d/%d" % [tour.get("tr", ""), r + 1, rounds])
			hud.big_message("TUR %d" % (r + 1), "Bir sonraki rakip geliyor...", 2.5)
		"round_won":
			_clock_on = false
			hud.set_round_info("")
			Game.add_xp(25 + int(Game.p["level"]) * 4, "Tur kazanıldı")
			Game.add_fame(2)
			Game.p["wins"] = int(Game.p["wins"]) + 1
			if player.downed:
				player.set_downed(false)
			Game.change_need("hp", Game.max_hp() * 0.3)
			Game.change_need("stamina", Game.max_stamina())
			hud.big_message("ZAFER!", "Halk adını haykırıyor!", 3.0)
			crowd.cheer(1.0)
			crowd.do_wave(6.0)
			crowd_audio.react("round_won")
		"victory":
			_apply_victory()
		"defeat":
			_clock_on = false
			hud.set_round_info("")
			_apply_defeat()

func _apply_victory() -> void:
	if _result_applied:
		return
	_result_applied = true
	var p: Dictionary = Game.p
	if mode == "tournament":
		var first: bool = not (tour["id"] in p["tournaments_won"])
		if first:
			p["tournaments_won"].append(tour["id"])
		Game.add_money(int(tour["reward"]))
		Game.add_fame(int(tour["fame"]))
		Game.add_xp(80 + int(tour["lv"]) * 12, "TURNUVA ŞAMPİYONU")
		Game.add_trust(8)
		hud.big_message("ŞAMPİYON!", "%s kazanıldı! +%d denarius" % [tour["tr"], int(tour["reward"])], 5.0)
		Game.say("Praeco (Sunucu)", "Efes halkı! İşte %s şampiyonu: %s!" % [tour["tr"], p["name"]], 5.0)
	else:
		var reward := 12 + int(p["level"]) * 4
		Game.add_money(reward)
		Game.add_fame(3)
		Game.add_xp(30 + int(p["level"]) * 5, "Gösteri dövüşü")
		hud.big_message("ZAFER!", "Gösteri dövüşü kazanıldı. +%d denarius" % reward, 4.0)
	_won = true
	# yan hedef ödülleri
	var bonus := 0
	var bfame := 0
	if _combos >= int(BONUS["kombo"][0]):
		bonus += int(BONUS["kombo"][1])
		bfame += int(BONUS["kombo"][2])
	if _masters >= int(BONUS["ustaca"][0]):
		bonus += int(BONUS["ustaca"][1])
		bfame += int(BONUS["ustaca"][2])
	if bonus > 0:
		Game.add_money(bonus)
		Game.add_fame(bfame)
		Game.notify.emit("Yan hedef ödülü: +%d denarius, +%d ün" % [bonus, bfame], UIK.C_GOLD)
	_refresh_goals()
	crowd.cheer(1.0)
	crowd.do_wave(10.0)
	crowd_audio.react("victory")
	Sfx.play_music("victory", 1.0, -6.0)
	_exit_gate.enabled = true
	hud.set_objective("Zafer! Doğu kapısından (Porta Triumphalis) Ludus'a dön.")
	hud.set_waypoints([{"target": _exit_gate.global_position - Vector3(0, 1.2, 0), "text": "Porta Triumphalis", "icon": "travel", "h": 3.2}])
	Game.save_game()

func _apply_defeat() -> void:
	if _result_applied:
		return
	_result_applied = true
	Game.p["losses"] = int(Game.p["losses"]) + 1
	Game.add_trust(-2)
	Game.add_xp(15, "Arenadan sağ çıktın")
	hud.big_message("MISSIO", "Halk başparmağını kaldırdı... Merhamet! Yaşayacaksın.", 6.0)
	Game.say("Praeco (Sunucu)", "Prokonsül halkın sesini duydu: MISSIO! Yenilen yaşayacak!", 5.0)
	crowd.cheer(0.7)
	crowd_audio.react("defeat")
	Game.p["hp"] = maxf(float(Game.p["hp"]), Game.max_hp() * 0.2)

func on_player_down(_p: Player) -> void:
	hud.big_message("YERE DÜŞTÜN", "Kalabalık uğulduyor...", 3.0)
	crowd_audio.react("player_down")
	for e in enemies:
		var f: Fighter = e
		if is_instance_valid(f) and f.is_alive() and f.opponent == _p:
			f.taunt("win", 0.9)
			break

## Turun müziği: ilk tur, ara turlar, final ve gösteri dövüşü için ayrı savaş parçaları.
func _battle_track() -> String:
	if mode != "tournament":
		return "battle_show"
	if round_i >= rounds - 1 and rounds > 1:
		return "battle_final"
	return "battle_1" if round_i == 0 else "battle_2"

## Oyuncu rakibine meydan okudu: halk coşar, en yakın rakip öfkelenip cevap verir.
func on_player_taunt(p: Node3D) -> void:
	crowd.cheer(0.6)
	crowd_audio.react("combo")
	var best: Fighter = null
	var bd := 1e9
	for e in enemies:
		var f: Fighter = e
		if not is_instance_valid(f) or not f.is_alive():
			continue
		var d := f.global_position.distance_to(p.global_position)
		if d < bd:
			bd = d
			best = f
	if best and bd < 14.0:
		best.provoked()

func _leave(_by: Node) -> void:
	Net.travel("res://scenes/ludus.tscn", "arena_return")
