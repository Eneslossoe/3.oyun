extends WorldBase
## Efes Agorası (Tetragonos Agora): revaklı meydan, tapınak, heykel, tezgâhlar, evler, halk.

var walk_points: Array = []
var folk: Array = []
var _warned := false
var _escorted := false

func build() -> void:
	allow_pvp = false
	lethal_world = false
	var marble := B.mat("marble_floor", 0.22)
	var cobble := B.mat("cobble", 0.45)
	var plaster := B.mat("plaster", 0.3)
	var roof := B.mat("roof_tiles", 0.4)
	var stone := B.mat("sandstone", 0.35)

	_ground_mat = B.ground_mix(Vector2(-10, 0), 75.0, 120.0)
	B.ground(self, 520, _ground_mat)
	B.box(self, Vector3(120, 0.04, 120), Vector3(0, -0.01, 0), cobble, false)
	B.box(self, Vector3(52, 0.06, 44), Vector3(0, -0.01, 0), marble, false)

	# --- revaklar: doğu ve batı (dükkânlar arkada)
	for z in range(-18, 22, 4):
		B.column(self, Vector3(-24, 0, z), 5.2, 0.32)
		B.column(self, Vector3(24, 0, z), 5.2, 0.32)
	for sx in [-1.0, 1.0]:
		B.box(self, Vector3(0.7, 0.6, 42), Vector3(24 * sx, 5.5, 1), B.mat("marble", 0.5), false)
		var r := B.box(self, Vector3(7, 0.3, 43), Vector3(27.4 * sx, 6.0, 1), roof, false)
		r.rotation.z = deg_to_rad(9) * sx
		B.box(self, Vector3(0.5, 6, 44), Vector3(31 * sx, 3, 1), plaster)
	# kuzey: tapınak podyumu ve merdiven
	B.box(self, Vector3(30, 1.6, 24), Vector3(0, 0.8, -40), stone)
	for i in 5:
		B.box(self, Vector3(16, 0.32, 1.0), Vector3(0, 0.16 + i * 0.32, -27.6 - i * 0.9 + 4.5 * 0), stone)
	B.prop(self, "temple", Vector3(0, 1.6, -40), 0.0, 1.0)
	B.sign(self, "ARTEMIS EPHESIA", "Efesli Artemis Tapınağı", Vector3(9.6, 0, -26.4), 0.0, "post")
	for x in [-14.0, 14.0]:
		B.prop(self, "cypress", Vector3(x, 1.6, -30), 0.0, 1.0)
	# meydanın ortası: imparator heykeli ve kaide
	B.box(self, Vector3(3.2, 1.4, 3.2), Vector3(0, 0.7, 0), B.mat("marble", 0.5))
	B.prop(self, "statue", Vector3(0, 1.4, 0), PI, 1.1)
	B.sign(self, "IMP CAES ANTONINVS PIVS", "İmparator Antoninus Pius", Vector3(0, 0.75, 1.62), 0.0, "plaque", 0.62)
	B.prop(self, "well", Vector3(10, 0, 9))
	Interactable.make(self, Vector3(10, 1.0, 9), "Çeşmeden su iç", func(_b):
		Game.change_need("energy", 3.0)
		Game.change_need("stamina", 40.0)
		Sfx.play("drink"), 2.2)

	# --- tezgâhlar
	_stall(Vector3(20, 0, -10), -PI * 0.5, "Fırıncı Myrtale", "townswoman", "food", Color(1, 0.95, 0.85))
	_stall(Vector3(20, 0, 2), -PI * 0.5, "Aktar Nikandros", "townsman", "healer", Color(0.85, 1.0, 0.85))
	_stall(Vector3(-20, 0, -6), PI * 0.5, "Demirci Hephaistion", "townsman", "armorer", Color(0.8, 0.75, 0.7))
	_stall(Vector3(-20, 0, 8), PI * 0.5, "Şarapçı Lydia", "townswoman", "wine", Color(1, 0.85, 0.85))
	B.prop(self, "amphorae", Vector3(-22, 0, 12), 0.4)
	B.prop(self, "crates", Vector3(22, 0, 8), 0.2)
	B.prop(self, "amphorae", Vector3(22.5, 0, -15), 1.0)
	B.prop(self, "crates", Vector3(-22.5, 0, -14), 1.7)
	B.table(self, Vector3(-8, 0, 14), 0.3, 2.4, true)
	B.table(self, Vector3(8, 0, -12), -0.2, 2.4, true)

	# --- evler (güney ve çevre)
	var r := rng
	for i in 6:
		B.prop(self, "house", Vector3(-30 + i * 12, 0, 34 + r.randf() * 3), PI + r.randf_range(-0.1, 0.1), r.randf_range(0.85, 1.05))
	for i in 4:
		B.prop(self, "house", Vector3(-42, 0, -24 + i * 13), PI * 0.5, r.randf_range(0.85, 1.0))
		B.prop(self, "house", Vector3(42, 0, -24 + i * 13), -PI * 0.5, r.randf_range(0.85, 1.0))
	# çevrede Efes: tepeler, mahalleler, sütunlu caddeler, Büyük Tiyatro, Celsus, surlar, su kemeri
	add_child(City.cached("town", _build_city))
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(700, 1400)
	sea.mesh = pm
	var sm2 := StandardMaterial3D.new()
	sm2.albedo_color = Color(0.12, 0.35, 0.5)
	sm2.roughness = 0.15
	sm2.metallic = 0.2
	sea.material_override = sm2
	sea.position = Vector3(-735, 0.3, 0)
	add_child(sea)
	# meydandaki zeytinler
	for x in [-6.0, 6.0]:
		for z in [18.0, -18.0]:
			B.prop(self, "olive", Vector3(x, 0, z), r.randf() * TAU, 0.8)
	# mangallar (gece)
	for p in [Vector3(-12, 0, -22), Vector3(12, 0, -22), Vector3(-12, 0, 21), Vector3(12, 0, 21)]:
		B.prop(self, "brazier", p)
		B.fire(self, p + Vector3(0, 0.85, 0), 0.9)

	# --- çıkışlar: güney (Ludus yolu) ve batı (amfitiyatro)
	B.box(self, Vector3(1.6, 7, 1.6), Vector3(-4.5, 3.5, 44), stone)
	B.box(self, Vector3(1.6, 7, 1.6), Vector3(4.5, 3.5, 44), stone)
	B.box(self, Vector3(10.6, 1.4, 1.8), Vector3(0, 7.5, 44), stone, false)
	B.sign(self, "VIA AD LVDVM", "Ludus Yolu", Vector3(0, 7.5, 43.08), PI, "plaque", 1.1)
	Interactable.make(self, Vector3(0, 1.2, 44), "Ludus'a dön", _go_ludus, 3.5)
	# amfitiyatro silueti batıda
	var theatre := Node3D.new()
	theatre.position = Vector3(-95, 0, 0)
	add_child(theatre)
	# dış duvar: üç kat kemerli cephe + çatı katı
	var wall := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 34.0
	cm.bottom_radius = 34.6
	cm.height = 19.0
	cm.radial_segments = 48
	cm.cap_top = false
	wall.mesh = cm
	wall.material_override = stone
	wall.position.y = 9.5
	theatre.add_child(wall)
	# içi boş: oturma basamakları (cavea) arenaya iner, ortada kum zemin (yukarıdan kapak görünmesin)
	var cavea := MeshInstance3D.new()
	var cv := CylinderMesh.new()
	cv.top_radius = 33.9
	cv.bottom_radius = 15.0
	cv.height = 17.0
	cv.radial_segments = 48
	cv.cap_top = false
	cv.cap_bottom = false
	cavea.mesh = cv
	var seat: StandardMaterial3D = B.color_mat(Color(0.66, 0.6, 0.52)).duplicate()
	seat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cavea.material_override = seat
	cavea.position.y = 10.5
	theatre.add_child(cavea)
	var rows := MultiMesh.new()
	rows.transform_format = MultiMesh.TRANSFORM_3D
	var tm := TorusMesh.new()
	tm.inner_radius = 0.92
	tm.outer_radius = 1.0
	tm.rings = 48
	tm.ring_segments = 4
	rows.mesh = tm
	rows.instance_count = 7
	for k in 7:
		var f := (k + 1) / 8.0
		var rr := lerpf(15.0, 33.9, f)
		rows.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(rr, rr * 0.4, rr)), Vector3(0, 2.0 + 17.0 * f, 0)))
	var rmi := MultiMeshInstance3D.new()
	rmi.multimesh = rows
	rmi.material_override = B.color_mat(Color(0.42, 0.37, 0.32))
	theatre.add_child(rmi)
	var sand := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 15.2
	sm.bottom_radius = 15.2
	sm.height = 0.4
	sm.radial_segments = 40
	sand.mesh = sm
	sand.material_override = B.color_mat(Color(0.8, 0.7, 0.5))
	sand.position.y = 1.9
	theatre.add_child(sand)
	var arch := MultiMesh.new()
	arch.transform_format = MultiMesh.TRANSFORM_3D
	var am := BoxMesh.new()
	am.size = Vector3(2.0, 3.6, 0.5)
	arch.mesh = am
	var n_arch := 44
	arch.instance_count = n_arch * 3
	for fl in 3:
		var rad := 34.55 - fl * 0.2
		for k in n_arch:
			var a := TAU * k / n_arch
			var xf := Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * rad, 2.4 + fl * 5.4, cos(a) * rad))
			arch.set_instance_transform(fl * n_arch + k, xf)
	var ami := MultiMeshInstance3D.new()
	ami.multimesh = arch
	ami.material_override = B.color_mat(Color(0.12, 0.1, 0.09))
	theatre.add_child(ami)
	for fl in 3:
		var band := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 35.0 - fl * 0.2
		bm.bottom_radius = 35.0 - fl * 0.2
		bm.height = 0.6
		bm.radial_segments = 48
		band.mesh = bm
		band.material_override = stone
		band.position.y = 4.8 + fl * 5.4
		theatre.add_child(band)
	# velarium direkleri
	for k in 16:
		var a := TAU * k / 16.0
		B.box(theatre, Vector3(0.35, 4.0, 0.35), Vector3(sin(a) * 34.2, 21.0, cos(a) * 34.2), B.color_mat(Color(0.45, 0.33, 0.22)), false)
	B.box(self, Vector3(1.2, 6, 10), Vector3(-58, 3, 0), stone)
	B.sign(self, "AMPHITHEATRVM", "Arena", Vector3(-57.38, 4.4, 0), PI * 0.5, "plaque", 1.2)
	var ag := spawn_actor(self, Actor, "guard", "Arena Nöbetçisi", Vector3(-55.5, 0, 3), -PI * 0.5, Color.WHITE, "arena_guard")
	ag.add_talk("Arena nöbetçisiyle konuş", func(_b): hud.dialog("Arena Nöbetçisi", Lines.ARENA_GUARD, []))
	B.box(self, Vector3(6, 0.04, 40), Vector3(-40, -0.005, 0), cobble, false)

	setup_navigation(AABB(Vector3(-60, -1, -30), Vector3(91, 9, 76)))
	spawns["default"] = Transform3D(Basis(Vector3.UP, 0.0), Vector3(0, 0.1, 40))
	spawns["from_ludus"] = spawns["default"]

	# yürüme noktaları (meydan)
	for i in 40:
		walk_points.append(Vector3(r.randf_range(-20, 20), 0, r.randf_range(-20, 24)))

	# canlılar: meydanın üstünde kırlangıçlar, tapınağın çevresinde güvercinler, limana doğru
	# martılar, gece yarasalar
	Fauna.flock(self, "swallow", Vector3(0, 0, 0), 12, 24.0, 15.0, 21)
	Fauna.flock(self, "pigeon", Vector3(0, 0, -36), 10, 13.0, 13.0, 22)
	Fauna.flock(self, "gull", Vector3(-170, 0, 20), 7, 50.0, 42.0, 23)
	Fauna.flock(self, "bat", Vector3(0, 0, 4), 6, 16.0, 9.0, 24)
	_spawn_people()

## Agora'nın çevresi: kuzeyde Celsus'a, güneyde Magnesia Kapısı'na uzanan sütunlu caddeler,
## doğuda Panayır yamacında tiyatro, güneyde Bülbül sırtında surlar.
var _ground_mat: Material

func _build_city() -> Node3D:
	var t0 := Time.get_ticks_msec()
	var c := City.new(311)
	c.terrain_material = _ground_mat
	c.flat_center = Vector2(-20, 0)
	c.flat_r = 165.0
	c.flat_fade = 90.0
	c.coast_x = -380.0
	c.collide_center = Vector2(-10, 0)
	c.collide_r = 96.0
	c.add_hill(300, -30, 120, 100, 110, 0.2) # Panayır (Pion)
	c.add_hill(-60, 340, 280, 120, 125, -0.3) # Bülbül (Koressos)
	c.add_hill(120, -330, 100, 90, 60, 0.4)
	c.add_mountain_ring(Vector2(0, 0), 560, 15, PI * 0.72, PI * 1.28)
	# dağlarda yarım kalan yapı olmasın: evler yalnız düz zemine, tepelere yapı/kaya yok
	c.max_drop = 1.4
	# düşük kalitede (zayıf telefon) daha az hazır model
	c.model_p = 0.45 if Game.quality() >= 1 else 0.15
	c.keep_out.append(Rect2(-52, -66, 104, 118)) # agora
	c.keep_out.append(Rect2(-140, -45, 112, 90)) # amfitiyatro ve batı yolu
	c.add_colonnade(Vector2(0, 52), Vector2(0, 168), 11.0)
	c.add_colonnade(Vector2(0, -68), Vector2(0, -238), 11.0)
	c.add_colonnade(Vector2(56, 0), Vector2(150, 0), 9.0)
	c.keep_out.append(Rect2(-17, -272, 34, 30))
	c.add_model("celsus", Vector2(0, -256), PI, Vector2(26, 0), "max")
	c.keep_out.append(Rect2(-15, 170, 30, 14))
	c.add_gate(Vector2(0, 177), 0.0, 24.0)
	# küçük, sıkı bir şehir: agoradan Celsus'a ve kapıya kadar
	c.add_district(Rect2(-250, -262, 500, 512), 0.0, Vector2(34, 26), 6.0, 0.9, 3, Vector2(58, 248))
	for i in 18:
		var a := c.rng.randf_range(-PI * 0.95, PI * 0.2)
		var d := c.rng.randf_range(200, 380)
		var fp := Vector2(cos(a), sin(a)) * d
		if c.height(fp.x, fp.y) < 4.0:
			c.add_farm(fp, c.rng.randf() * TAU)
	c.scatter_trees(1100, 80, 580)
	c.add_boundary(Vector2(-10, 0), 78.0)
	var node := c.build(1250.0, 100, 260.0)
	print("[şehir] agora: %d ev, %s, %d ms" % [c.house_count, c.model_counts(), Time.get_ticks_msec() - t0])
	return node

var merchants: Array = [] # [Actor, tür]
var _call_t := 6.0
const CALLS := {"food": Lines.CALLS_FOOD, "healer": Lines.CALLS_HEALER, "armorer": Lines.CALLS_ARMORER, "wine": Lines.CALLS_WINE}

func _stall(pos: Vector3, rot: float, nm: String, model: String, kind: String, tint: Color) -> void:
	B.prop(self, "stall", pos, rot)
	var a := spawn_actor(self, Actor, model, nm, pos + Vector3(0.9 * signf(pos.x), 0, 0), rot + PI, tint, "m_" + kind)
	a.idle_anim = "idle"
	merchants.append([a, kind])
	a.add_talk("%s ile konuş" % nm, _merchant.bind(kind, nm))

func _merchant(_by: Node, kind: String, nm: String) -> void:
	var h := Game.hour()
	if h >= 21.0 or h < 6.0:
		hud.dialog(nm, "Tezgâh kapalı, gladyatör. Sabah gel.", [])
		return
	match kind:
		"food":
			hud.shop(nm, Lines.MERCHANT_GREET["food"], DB.SHOP_FOOD)
		"healer":
			hud.shop(nm, Lines.MERCHANT_GREET["healer"], DB.SHOP_HEALER)
		"armorer":
			hud.shop(nm, Lines.MERCHANT_GREET["armorer"], DB.SHOP_ARMORER)
		"wine":
			hud.shop(nm, "Efes bağlarının en iyisi! Sulandırılmış elbette, gladyatör kafası lazım sana.", ["wine", "figs"])

func _spawn_people() -> void:
	var r := rng
	var n := 14 if Game.quality() >= 1 else 9
	for i in n:
		var female := i % 3 == 1
		var tint := Color.from_hsv(r.randf(), r.randf_range(0.1, 0.35), r.randf_range(0.85, 1.0))
		var t: Townsfolk = spawn_actor(self, Townsfolk, "townswoman" if female else "townsman", "", walk_points[i % walk_points.size()], r.randf() * TAU, tint, "f%d" % i)
		t.world = self
		t.walk_speed = r.randf_range(1.1, 1.5)
		if r.randf() < 0.5:
			t.set_meta("casual", true)
		var line: String = Lines.TOWNSFOLK_LINES[i % Lines.TOWNSFOLK_LINES.size()]
		t.voice = ("woman1" if i % 2 == 0 else "woman2") if female else ("man1" if i % 2 == 0 else "man2")
		t.add_talk("Konuş", func(_b):
			t.face(player.global_position)
			t.act("talk", 3.0)
			Voice.speak(t.voice, line, t)
			Game.say("Efesli", line, 5.0, false))
		folk.append(t)
	# çocuklar
	for i in 2:
		var c: Townsfolk = spawn_actor(self, Townsfolk, "townsman" if i == 0 else "townswoman", "", walk_points[i + 20], 0.0, Color(1, 0.95, 0.9), "kid%d" % i)
		c.body.scale = Vector3.ONE * 0.62
		c.kind = "child"
		c.voice = "kid"
		c.world = self
		c.run_speed = 3.2
	# nöbetçiler
	for i in 2:
		var g: Townsfolk = spawn_actor(self, Townsfolk, "guard", "Kent Nöbetçisi", Vector3(-15 + i * 30, 0, 20), 0.0, Color.WHITE, "g%d" % i)
		g.kind = "guard"
		g.world = self
		g.walk_speed = 1.2
		g.patrol = [Vector3(-15 + i * 30, 0, 20), Vector3(-15 + i * 30, 0, -20), Vector3(15 - i * 30, 0, -20), Vector3(15 - i * 30, 0, 20)]
		g.add_talk("Nöbetçiyle konuş", func(_b): hud.dialog("Kent Nöbetçisi", "Ludus'un gladyatörü, ha? Agora'da kavga yok. Kılıcını kınında tut.", []))
	# filozof (tapınak merdiveninde)
	var ph := spawn_actor(self, Actor, "lanista", "Filozof Kleon", Vector3(4, 0, -25.5), 0.3, Color(0.95, 0.95, 1.0), "philo")
	ph.idle_anim = "talk"
	ph.add_talk("Filozofu dinle", func(_b):
		ph.face(player.global_position)
		hud.dialog("Filozof Kleon", Lines.PHILOSOPHER_LINES[randi() % Lines.PHILOSOPHER_LINES.size()], [["Hmm...", Callable()], ["Bir tane daha anlat.", func(): hud.dialog("Filozof Kleon", Lines.PHILOSOPHER_LINES[randi() % Lines.PHILOSOPHER_LINES.size()], [])]]))

func random_point() -> Vector3:
	return walk_points[randi() % walk_points.size()]

func find_chat_partner(me: Townsfolk) -> Townsfolk:
	var best: Townsfolk = null
	var bd := 12.0
	for f in folk:
		if f == me or f.mode != "wander" or f.kind != "citizen" or f.is_moving():
			continue
		var d := me.global_position.distance_to(f.global_position)
		if d < bd:
			bd = d
			best = f
	return best

## Kentte silah taşımak yasak: teçhizat kapıda emanete kalır, Ludus'a dönünce geri gelir.
func _enter_tree() -> void:
	Game.set_weapons_stowed(true)

func _exit_tree() -> void:
	Game.set_weapons_stowed(false)

func after_spawn() -> void:
	if Game.p.get("weapon", "fists") != "fists" or Game.p.get("shield", "none") != "none":
		get_tree().create_timer(1.2).timeout.connect(func():
			Game.say("Kent Nöbetçisi", "Kent içinde silah taşımak yasak. Silahın da kalkanın da kapıda emanet. Dönüşte geri alırsın.", 5.0))
	Sfx.play_music("town", 2.0, -10.0)
	market_center = Vector2(0, -2)
	market_r = Vector2(26.0, 85.0)
	_update_zones()
	Sfx.amb("day", -16.0, 2.0)
	Sfx.stop_amb("night", 1.0)
	hud.set_objective("Efes Agorası. Tezgâhlardan alışveriş yap, halkla konuş. Gece olmadan Ludus'a dön (güney kapısı).")
	Game.say("", "Efes... Asia eyaletinin incisi. Agora'nın gürültüsü kulaklarını dolduruyor.", 4.0)

var _wp_t := 0.0

## Kentin sesleri: tapınak ve revak çatılarında güvercinler, limana doğru martılar, arka
## sokaklarda köpekler ve kümes.
func soundscape_config() -> Dictionary:
	return {
		"insects": 0.45,
		"pigeons": [Vector3(0, 0, -36), Vector3(0, 0, 0), Vector3(-26, 0, 18), Vector3(26, 0, -14)],
		"gulls": [Vector3(-170, 0, 20)],
		"crows": [Vector3(120, 0, -80)],
		"dogs": [Vector3(60, 0, 80), Vector3(-70, 0, -90)],
		"rooster": [Vector3(80, 0, 70), Vector3(-90, 0, 60)],
		"outdoor_wet": 0.03,
		"outdoor_room": 0.55,
	}

## Agora ve çevresi mermer/arnavut kaldırımı, dışarısı toprak.
func surface_at(p: Vector3) -> String:
	if absf(p.x) < 60.0 and absf(p.z) < 60.0:
		return "stone"
	return "dirt"

## Tezgâh sahipleri ara ara mallarını bağırarak över (oyuncu çarşıdayken, dükkânlar açıkken).
func _vendor_calls(delta: float) -> void:
	_call_t -= delta
	if _call_t > 0.0 or player == null or (Net.online and not Net.is_host()):
		return
	_call_t = randf_range(9.0, 20.0)
	var h := Game.hour()
	if h < 6.5 or h >= 20.5:
		return
	var near: Array = []
	for m in merchants:
		var a: Actor = m[0]
		if is_instance_valid(a) and a.global_position.distance_to(player.global_position) < 32.0 and not Voice.is_speaking(a):
			near.append(m)
	if near.is_empty():
		return
	var pick: Array = near[randi() % near.size()]
	var calls: Array = CALLS.get(pick[1], [])
	if calls.is_empty():
		return
	pick[0].act("talk", 2.5, true)
	pick[0].say(calls[randi() % calls.size()], 3.0, 10.0)

func _process(delta: float) -> void:
	super._process(delta)
	_vendor_calls(delta)
	var h := Game.hour()
	_wp_t -= delta
	if _wp_t <= 0.0 and hud:
		_wp_t = 1.0
		# akşam olunca Ludus yolu ana hedef; gündüz de kapı soluk bir işaretle görünür
		var late := h >= 17.0 or h < 5.0
		var m: Array = []
		var gate := {"target": Vector3(0, 0, 44), "text": "Ludus'a dön (güney kapısı)", "icon": "travel", "h": 3.0}
		if late:
			m.append(gate)
		else:
			m.append({"target": Vector3(0, 0, -2), "text": "Agora — tezgâhlar", "icon": "coin", "h": 3.0})
			m.append(gate)
		hud.set_waypoints(m)
	if h >= 20.5 and not _warned:
		_warned = true
		Game.say("Kent Nöbetçisi", "Gladyatör! Hava kararıyor. Ludus'una dön, yoksa seni zincirle götürürüz.", 5.0)
	if (h >= 22.0 or h < 4.0) and not _escorted and (not Net.online or Net.is_host()):
		_escorted = true
		Game.add_trust(-3)
		Game.toast("Nöbetçiler seni zorla Ludus'a götürdü. (Güven -3)", Color(1, 0.5, 0.4))
		Net.travel("res://scenes/ludus.tscn", "gate")

func _go_ludus(_by: Node) -> void:
	Game.save_game()
	Net.travel("res://scenes/ludus.tscn", "gate")
