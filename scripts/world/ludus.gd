extends WorldBase
## Ludus Kallistratos — Efes dışındaki gladyatör okulu. Avlu, palus direkleri, dönen direk,
## koğuşlar, mutfak, tuvalet, kuyu, ahır, değirmen, silahhane, revir, sunak ve kapı.

const COMRADE_SCRIPT := preload("res://scripts/npc/comrade.gd")
const DOCTORE_SCRIPT := preload("res://scripts/npc/doctore.gd")

var _beds: Array = []
var points := {}
var patrol_points: Array = []
var run_lap: Array = []
var doctore: Doctore
var lanista: Actor
var comrades: Array = []
var mill_wheel: Node3D
## Ahır atları (Horse) ve bulundukları hat (çite paralel)
var horses: Array = []
const HORSE_Z := 22.45
var _lazy_t := 60.0
var _ate_meal := ""
var _prayed_day := -1
var _report_day := -1
var _amb_phase := ""

func build() -> void:
	allow_pvp = true
	lethal_world = false
	var sand := B.mat("sand", 0.6)
	var dirt := B.mat("dirt", 0.2)
	var wall := B.mat("sandstone", 0.35)
	var plaster := B.mat("plaster", 0.3)
	var roof := B.mat("roof_tiles", 0.4)
	var wood := B.mat("wood", 0.6)
	var cobble := B.mat("cobble", 0.45)

	# --- zemin
	_terrain_mat = B.terrain_mat().duplicate() as ShaderMaterial
	_terrain_mat.set_shader_parameter("forest_x", 44.0)
	B.ground(self, 520, _terrain_mat)
	B.box(self, Vector3(72, 0.04, 60), Vector3(0, -0.01, 0), dirt, false)
	B.box(self, Vector3(40, 0.04, 28), Vector3(0, 0.0, 0), sand, false)
	B.box(self, Vector3(6, 0.04, 90), Vector3(0, -0.005, 75), cobble, false)

	# --- çevre duvarları (güneyde kapı)
	var H := 5.0
	B.box(self, Vector3(73, H, 1), Vector3(0, H / 2, -30.5), wall)
	B.box(self, Vector3(1, H, 61), Vector3(-36.5, H / 2, 0), wall)
	B.box(self, Vector3(1, H, 61), Vector3(36.5, H / 2, 0), wall)
	B.box(self, Vector3(33.5, H, 1), Vector3(-19.75, H / 2, 30.5), wall)
	B.box(self, Vector3(33.5, H, 1), Vector3(19.75, H / 2, 30.5), wall)
	# duvar üstü taç
	for x in [-36.5, 36.5]:
		B.box(self, Vector3(1.4, 0.3, 61.4), Vector3(x, H + 0.15, 0), wall, false)
	B.box(self, Vector3(73.4, 0.3, 1.4), Vector3(0, H + 0.15, -30.5), wall, false)
	# kapı: iki ayak + lento + açık ahşap kanatlar
	B.box(self, Vector3(1.6, 6.5, 1.8), Vector3(-3.8, 3.25, 30.5), wall)
	B.box(self, Vector3(1.6, 6.5, 1.8), Vector3(3.8, 3.25, 30.5), wall)
	B.box(self, Vector3(9.2, 1.2, 1.9), Vector3(0, 6.9, 30.5), wall, false)
	B.sign(self, "LVDVS KALLISTRATI", "Kallistratos'un Gladyatör Okulu", Vector3(0, 6.9, 31.47), 0.0, "plaque", 1.5)
	var dl := B.box(self, Vector3(0.2, 5.0, 3.0), Vector3(-4.6, 2.5, 28.2), wood)
	dl.rotation.y = 0.3
	var dr := B.box(self, Vector3(0.2, 5.0, 3.0), Vector3(4.6, 2.5, 28.2), wood)
	dr.rotation.y = -0.3
	B.fire(self, Vector3(-3.8, 6.7, 29.4), 0.8)
	B.fire(self, Vector3(3.8, 6.7, 29.4), 0.8)

	# --- revaklar (peristil): kuzey, doğu, batı
	for i in 11:
		B.column(self, Vector3(-20 + i * 4, 0, -15), 4.6, 0.3)
	for z in [-11, -7, -3, 1, 5, 9, 13]:
		B.column(self, Vector3(21, 0, z), 4.6, 0.3)
		B.column(self, Vector3(-21, 0, z), 4.6, 0.3)
	B.box(self, Vector3(43, 0.5, 0.6), Vector3(0, 4.85, -15), plaster, false)
	B.box(self, Vector3(0.6, 0.5, 29), Vector3(21, 4.85, -1), plaster, false)
	B.box(self, Vector3(0.6, 0.5, 29), Vector3(-21, 4.85, -1), plaster, false)
	var rn := B.box(self, Vector3(43, 0.25, 4.6), Vector3(0, 5.25, -17.1), roof, false)
	rn.rotation.x = deg_to_rad(-8)
	var re := B.box(self, Vector3(4.2, 0.25, 30), Vector3(23.0, 5.25, -1), roof, false)
	re.rotation.z = deg_to_rad(8)
	var rw := B.box(self, Vector3(4.2, 0.25, 30), Vector3(-23.0, 5.25, -1), roof, false)
	rw.rotation.z = deg_to_rad(-8)

	# --- avlu: palus sırası, dönen direk, dövüş halkaları, silah rafı
	for z in [-9.0, -5.0, -1.0, 3.0]:
		var pt := PalusTarget.new()
		add_child(pt)
		pt.position = Vector3(-16, 0, z)
	B.sign(self, "PALVS", "İdman Direkleri", Vector3(-13.6, 0, -11.2), B.face_yaw(Vector3(-13.6, 0, -11.2), Vector3(0, 0, 2)))
	var gp := GreatPole.new()
	add_child(gp)
	gp.position = Vector3(11, 0, -6)
	_ring(Vector3(-3, 0, 7), 4.2)
	_ring(Vector3(9, 0, 8), 4.0)
	B.prop(self, "weaponrack", Vector3(-18.6, 0, 9), PI * 0.5)
	B.prop(self, "weaponrack", Vector3(18.6, 0, 9), -PI * 0.5)
	# Doktore'nin kürsüsü
	var pm := B.mat("marble_floor", 0.5)
	B.box(self, Vector3(5, 0.6, 2.4), Vector3(0, 0.3, -12.3), pm)
	B.box(self, Vector3(1.2, 0.3, 0.6), Vector3(0, 0.75, -12.9), wall)
	# kürsü basamakları (görsel) + üstünde görünmez rampa (NPC'ler ve oyuncu rahat çıksın)
	for k in 3:
		var top := 0.2 * (k + 1)
		B.box(self, Vector3(1.8, top, 0.4), Vector3(0, top * 0.5, -9.9 - 0.2 - 0.4 * k), pm, k == 2)
	B.ramp(self, Vector3(0, 0, -9.5), Vector3(0, 0.6, -10.7), 1.8)
	# içtima çizgisi
	B.box(self, Vector3(16, 0.02, 0.25), Vector3(0, 0.02, -8.0), B.color_mat(Color(0.95, 0.92, 0.85)), false)
	# avlu köşelerinde mangallar
	for c in [Vector2(-19, -13), Vector2(19, -13), Vector2(-19, 13), Vector2(19, 13)]:
		B.prop(self, "brazier", Vector3(c.x, 0, c.y))
		B.fire(self, Vector3(c.x, 0.85, c.y), 0.9)

	# çatılı yerler (ses: yankı, dışarısı boğuk): koğuşlar, mutfak, tuvalet, silahhane, revir,
	# revaklar ve ahır
	rooms.append_array([
		AABB(Vector3(-35.5, -1, -30), Vector3(30.8, 5, 9)),
		AABB(Vector3(25.8, -1, -14.3), Vector3(10, 6, 12.6)),
		AABB(Vector3(27.5, -1, 14.6), Vector3(8.6, 5, 6.8)),
		AABB(Vector3(-36.3, -1, -14.3), Vector3(10, 6, 11.6)),
		AABB(Vector3(-36.3, -1, -0.3), Vector3(10, 6, 11.6)),
	])
	porches.append_array([
		AABB(Vector3(-21.5, -1, -19.4), Vector3(43, 7, 4.6)),
		AABB(Vector3(20.9, -1, -16), Vector3(4.2, 7, 30)),
		AABB(Vector3(-25.1, -1, -16), Vector3(4.2, 7, 30)),
		AABB(Vector3(17.5, -1, 22), Vector3(17, 5, 8)),
	])
	# --- koğuşlar (kuzeybatı): ön duvar kapılarla, bölmeler, yataklar
	var cell_w := 4.4
	var x0 := -35.5
	var n_cells := 7
	for i in n_cells:
		var cx := x0 + cell_w * (i + 0.5)
		# ön duvar parçaları (kapı boşluğu ortada 1.4m)
		var seg := (cell_w - 1.4) * 0.5
		B.box(self, Vector3(seg, 3.4, 0.4), Vector3(cx - 0.7 - seg * 0.5, 1.7, -21), plaster)
		B.box(self, Vector3(seg, 3.4, 0.4), Vector3(cx + 0.7 + seg * 0.5, 1.7, -21), plaster)
		B.box(self, Vector3(1.4, 0.9, 0.4), Vector3(cx, 2.95, -21), plaster, false)
		_beds.append(B.prop(self, "bed", Vector3(cx, 0, -27.8), 0.0, 0.95))
		points["cell%d" % i] = Vector3(cx, 0, -25)
		points["cell_door%d" % i] = Vector3(cx, 0, -19.6)
	for i in n_cells + 1:
		B.box(self, Vector3(0.4, 3.4, 9), Vector3(x0 + cell_w * i, 1.7, -25.5), plaster)
	# eğik çatı duvar başlarına otursun (arkada ışık sızan boşluk kalmasın)
	var rc := B.box(self, Vector3(cell_w * n_cells + 0.6, 0.8, 10), Vector3(x0 + cell_w * n_cells * 0.5, 3.45, -25.5), roof, false)
	rc.rotation.x = deg_to_rad(4)
	B.sign(self, "CELLAE", "Koğuşlar", Vector3(x0 + cell_w * 3.0, 2.0, -20.76), 0.0, "wall")
	B.sign(self, "TVVS LECTVS", "Senin Hücren", Vector3(x0 + cell_w * (n_cells - 0.5), 2.98, -20.76), 0.0, "wall", 0.7)
	# oyuncunun yatağı (doğudaki ilk koğuş: son hücre)
	var my_cell := n_cells - 1
	var bed_pos: Vector3 = points["cell%d" % my_cell] + Vector3(0, 0, -2.8)
	points["bed"] = bed_pos
	Interactable.make(self, bed_pos + Vector3(0, 0.6, 0), "Yatağın: Uyu / Dinlen", _use_bed, 2.2)
	spawns["default"] = Transform3D(Basis(Vector3.UP, 0.0), points["cell%d" % my_cell] + Vector3(0, 0.1, -0.5))
	spawns["cell"] = spawns["default"]
	B.omni(self, points["cell%d" % my_cell] + Vector3(0, 2.8, 0), Color(1, 0.7, 0.45), 0.6, 5.0)

	# --- Lanista'nın villası (kuzeydoğu)
	B.prop(self, "barracks", Vector3(21, 0, -24), PI, 0.55)
	points["villa_porch"] = Vector3(21, 0, -15.8)
	for x in [15.0, 27.0]:
		B.prop(self, "statue", Vector3(x, 0, -16.5), PI, 0.7)

	# --- mutfak (doğu) + yemek alanı
	B.box(self, Vector3(9, 4, 0.4), Vector3(30.5, 2, -14), plaster)
	B.box(self, Vector3(9, 4, 0.4), Vector3(30.5, 2, -2), plaster)
	var rk := B.box(self, Vector3(10, 0.25, 12.6), Vector3(30.8, 4.2, -8), roof, false)
	rk.rotation.z = deg_to_rad(-6)
	B.prop(self, "cauldron", Vector3(33, 0, -8))
	B.fire(self, Vector3(33, 0.25, -8), 0.9)
	B.table(self, Vector3(29.5, 0, -11.5), PI * 0.5, 2.2, true)
	B.prop(self, "amphorae", Vector3(34.6, 0, -12.6), -PI * 0.5)
	B.prop(self, "crates", Vector3(34.4, 0, -3.6))
	B.sign(self, "CVLINA", "Mutfak", Vector3(24.8, 0, -12.6), B.face_yaw(Vector3(24.8, 0, -12.6), Vector3(0, 0, -6)))
	Interactable.make(self, Vector3(32.2, 1.0, -8), "Kazandan yemek al (puls)", _use_kitchen, 2.6)
	points["kitchen_stand"] = Vector3(27, 0, -6)
	points["cook"] = Vector3(31.5, 0, -6.5)
	# yemek masaları: iki yanında sıra; oturma yeri = sıranın üst yüzü
	var seats: Array = []
	for tz in [1.5, 7.0]:
		_dining_table(Vector3(29, 0, tz), wood)
		for sx in [-1.0, 0.0, 1.0]:
			seats.append(Vector3(29 + sx * 0.85, SEAT_H, tz - 0.66))
			seats.append(Vector3(29 + sx * 0.85, SEAT_H, tz + 0.66))
	points["seats"] = seats
	# dinlenme sırası (kışlanın önü)
	_bench(Vector3(-14, 0, 14.75), 7.2, wood)
	B.prop(self, "well", Vector3(26, 0, 12))
	Interactable.make(self, Vector3(26, 1.0, 12), "Kuyudan su iç", _use_well, 2.2)
	B.sign(self, "PVTEVS", "Kuyu", Vector3(24.4, 0, 13.6), B.face_yaw(Vector3(24.4, 0, 13.6), Vector3(0, 0, 4)), "post", 0.8)

	# --- tuvalet (forica)
	B.box(self, Vector3(8, 3, 0.4), Vector3(31.5, 1.5, 15), plaster)
	# batı duvarı: kapı boşluğu z 16.2..17.6
	B.box(self, Vector3(0.4, 3, 1.2), Vector3(27.7, 1.5, 15.6), plaster)
	B.box(self, Vector3(0.4, 3, 3.4), Vector3(27.7, 1.5, 19.3), plaster)
	B.box(self, Vector3(0.4, 0.6, 1.4), Vector3(27.7, 2.7, 16.9), plaster, false)
	B.box(self, Vector3(8.3, 3, 0.4), Vector3(31.85, 1.5, 21.0), plaster)
	# mermer oturak sırası: biraz gömülü, oturak yüzeyi ~0.58 m (Roma forica'sı yüksekliği)
	B.prop(self, "latrine", Vector3(33.2, -LATRINE_SINK, 18), -PI * 0.5)
	points["latrine_seats"] = [Vector3(32.75, LATRINE_TOP, 16.4), Vector3(32.75, LATRINE_TOP, 19.6), Vector3(32.75, LATRINE_TOP, 17.3)]
	var rl := B.box(self, Vector3(8.6, 0.25, 6.8), Vector3(31.8, 3.15, 18), roof, false)
	rl.rotation.x = deg_to_rad(4)
	Interactable.make(self, Vector3(32, 0.8, 18), "Tuvaleti kullan", _use_latrine, 2.8)
	B.sign(self, "FORICA", "Tuvalet", Vector3(27.47, 2.05, 19.4), -PI * 0.5, "wall")

	# --- ahır (güneydoğu)
	for fx in range(18, 35, 3):
		B.box(self, Vector3(0.16, 1.2, 0.16), Vector3(fx, 0.6, 21.7), wood, false)
	B.box(self, Vector3(16, 0.12, 0.1), Vector3(26, 1.0, 21.7), wood, false)
	B.box(self, Vector3(16, 0.12, 0.1), Vector3(26, 0.55, 21.7), wood, false)
	var rs := B.box(self, Vector3(17, 0.25, 8), Vector3(26, 3.4, 26), roof, false)
	rs.rotation.x = deg_to_rad(-6)
	# atlar böğürleri çite dönük, yan yana bağlı durur: çitin üstünden tımarlanır.
	# Başları sırayla doğuya/batıya; başın önünde yerde saman (otlarken oradan yer).
	horses.clear()
	var hay_m := _hay_mat()
	for i in 3:
		var hx := 20.0 + i * 5.0
		var yaw := PI * 0.5 if i % 2 == 0 else -PI * 0.5
		var h := Horse.make(self, Vector3(hx, 0, HORSE_Z), yaw, 2.4, 155 + i)
		horses.append(h)
		var head := Vector3(hx + (0.95 if i % 2 == 0 else -0.95), 0, HORSE_Z)
		var hay := MeshInstance3D.new()
		var hm := SphereMesh.new()
		hm.radius = 0.42
		hm.height = 0.3
		hm.radial_segments = 12
		hm.rings = 5
		hay.mesh = hm
		hay.material_override = hay_m
		hay.position = head + Vector3(0, 0.04, 0)
		hay.scale = Vector3(1.0, 1.0, 1.3)
		add_child(hay)
		Interactable.make(self, Vector3(hx, 1.2, HORSE_Z - 0.6), "Atı tımarla", _use_horse.bind(i), 2.4)
	B.prop(self, "crates", Vector3(33.5, 0, 28))
	B.sign(self, "STABVLVM", "Ahır", Vector3(17.2, 0, 20.6), B.face_yaw(Vector3(17.2, 0, 20.6), Vector3(0, 0, 4)))
	points["stable"] = Vector3(25, 0, 20)

	# --- değirmen
	mill_wheel = B.prop(self, "mill", Vector3(9, 0, 24.5))
	Interactable.make(self, Vector3(9, 1.0, 22.2), "Değirmeni çevir", _use_mill, 2.8)
	points["mill"] = Vector3(9, 0, 24.5)
	B.sign(self, "MOLA", "Değirmen", Vector3(12.2, 0, 21.4), B.face_yaw(Vector3(12.2, 0, 21.4), Vector3(0, 0, 4)), "post", 0.85)

	# --- sunak (Nemesis)
	B.box(self, Vector3(4, 0.5, 3), Vector3(-10, 0.25, 26.5), B.mat("marble_floor", 0.5))
	B.prop(self, "statue", Vector3(-10, 0.5, 27), PI)
	for sx in [-11.6, -8.4]:
		B.prop(self, "brazier", Vector3(sx, 0.5, 25.6), 0.0, 0.8)
		B.fire(self, Vector3(sx, 1.02, 25.6), 0.6)
	Interactable.make(self, Vector3(-10, 1.0, 25), "Nemesis'e dua et", _use_shrine, 2.4)

	# --- taş kaldırma alanı (güneybatı)
	# atlas taşları: yuvarlak granit (40 / 65 / 90 kg)
	var stone_m := _granite_mat()
	_stones.clear()
	for i in 3:
		var sp := Vector3(-26 + i * 3.0, 0, 23)
		var st := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.2 + i * 0.035
		sm.height = sm.radius * 1.75
		sm.radial_segments = 24
		sm.rings = 12
		st.mesh = sm
		st.material_override = stone_m
		st.position = sp + Vector3(0, sm.height * 0.5 - 0.01, 0)
		st.rotation = Vector3(0.2 * i, 1.3 * i, 0.1)
		add_child(st)
		_stones.append(st)
		Interactable.make(self, sp + Vector3(0, 0.5, 0), "Taş kaldır (%d kg)" % (40 + i * 25), _use_stone.bind(i), 1.8)
	B.sign(self, "LAPIDES", "Kaldırma Taşları", Vector3(-28.6, 0, 21.0), B.face_yaw(Vector3(-28.6, 0, 21.0), Vector3(0, 0, 4)), "post", 0.85)

	# --- silahhane (batı)
	B.box(self, Vector3(9, 4, 0.4), Vector3(-31, 2, -14), plaster)
	B.box(self, Vector3(9, 4, 0.4), Vector3(-31, 2, -3), plaster)
	var ra := B.box(self, Vector3(10, 0.25, 11.6), Vector3(-31.3, 4.2, -8.5), roof, false)
	ra.rotation.z = deg_to_rad(6)
	B.prop(self, "weaponrack", Vector3(-35.2, 0, -8.5), PI * 0.5)
	B.prop(self, "armorstand", Vector3(-34.5, 0, -12), PI * 0.5)
	B.prop(self, "armorstand", Vector3(-34.5, 0, -5), PI * 0.5)
	B.sign(self, "ARMAMENTARIVM", "Silahhane", Vector3(-25.2, 0, -13.0), B.face_yaw(Vector3(-25.2, 0, -13.0), Vector3(0, 0, -6)), "post", 0.85)
	points["armorer"] = Vector3(-32, 0, -8.5)

	# --- revir (valetudinarium)
	B.box(self, Vector3(9, 4, 0.4), Vector3(-31, 2, 0), plaster)
	B.box(self, Vector3(9, 4, 0.4), Vector3(-31, 2, 11), plaster)
	var rv := B.box(self, Vector3(10, 0.25, 11.6), Vector3(-31.3, 4.2, 5.5), roof, false)
	rv.rotation.z = deg_to_rad(6)
	B.prop(self, "bed", Vector3(-34, 0, 2.5), PI * 0.5, 0.95)
	B.prop(self, "bed", Vector3(-34, 0, 8.5), PI * 0.5, 0.95)
	B.table(self, Vector3(-30.5, 0, 9.5), 0.0, 1.8, false)
	B.prop(self, "amphorae", Vector3(-35, 0, 5.5), PI * 0.5, 0.7)
	B.sign(self, "VALETVDINARIVM", "Revir", Vector3(-25.2, 0, 10.2), B.face_yaw(Vector3(-25.2, 0, 10.2), Vector3(0, 0, 4)), "post", 0.85)
	points["medicus"] = Vector3(-31.5, 0, 5.5)
	spawns["medicus"] = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-33.2, 0.1, 2.5))
	spawns["gate"] = Transform3D(Basis(Vector3.UP, 0.0), Vector3(0, 0.1, 26))
	spawns["arena_return"] = spawns["gate"]

	# --- surların dışı: ağaçlar, tepeler, uzakta Efes
	_outside()
	setup_navigation(AABB(Vector3(-37, -1, -31), Vector3(74, 9, 62)))

	# --- yol noktaları
	points["platform"] = Vector3(0, 0.6, -12.3)
	points["gate_guard"] = Vector3(-2.2, 0, 28.6)
	patrol_points = [Vector3(-12, 0, -7), Vector3(-12, 0, 5), Vector3(0, 0, 0), Vector3(6, 0, -3), Vector3(5, 0, 10), Vector3(-6, 0, 11), Vector3(14, 0, 2), Vector3(-3, 0, -10)]
	run_lap = [Vector3(-18, 0, -12), Vector3(18, 0, -12), Vector3(18, 0, 12), Vector3(-18, 0, 12)]

	Game.crumb("ludus: insanlar")
	_spawn_people()

func _ring(c: Vector3, r: float) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r - 0.1
	tm.outer_radius = r + 0.1
	tm.rings = 40
	ring.mesh = tm
	ring.scale = Vector3(1, 0.06, 1)
	ring.position = c + Vector3(0, 0.025, 0)
	ring.material_override = B.color_mat(Color(0.5, 0.36, 0.22))
	add_child(ring)

const POND_C := Vector2(-60, 18)
const POND_C3 := Vector3(-60, 0, 18)
const POND_R := 8.0
var _cover_noise := FastNoiseLite.new()
var _terrain_mat: ShaderMaterial

func _tree_at(trees: Dictionary, kind: String, p: Vector2, s: float) -> void:
	if not trees.has(kind):
		trees[kind] = []
	(trees[kind] as Array).append(Flora._tree_xf(rng, Vector3(p.x, 0.0, p.y), s))

## Okulun çevresi: güneyde (kapı önü) servi yolu ve zeytin korusu, doğuda içine yürünebilen
## kızılçam ormanı (fıstıkçamı, meşe, maki altı), batıda çiçekli çayır, sazlı gölet ve zakkumlar,
## kuzeyde sıra sıra zeytinlik. Ağaçlar bölgelere ayrılmış MultiMesh (Flora); zemin çimen öbekleri,
## kır çiçekleri ve taşlarla kaplı.
func _outside() -> void:
	var r := rng
	var trees := {}
	# servi sırası yol boyunca
	for i in 10:
		for sx: float in [-6.5, 6.5]:
			var p := Vector2(sx, 36 + i * 7)
			_tree_at(trees, "cypress", p, r.randf_range(0.85, 1.15))
			forest_pts.append(p)
	# kapının iki yanında koru: zeytin, servi
	var grove := 16 if Game.quality() >= 1 else 10
	for side: float in [-1.0, 1.0]:
		var placed := 0
		var tries := 0
		while placed < grove and tries < 200:
			tries += 1
			var gp := Vector2(side * r.randf_range(13.0, 40.0), r.randf_range(38.0, 98.0))
			var ok := true
			for q in forest_pts:
				if q.distance_squared_to(gp) < 30.0:
					ok = false
					break
			if not ok:
				continue
			_tree_at(trees, "olive" if r.randf() < 0.7 else "cypress", gp, r.randf_range(0.8, 1.3))
			forest_pts.append(gp)
			placed += 1
	# doğu: kızılçam ormanı (düzensiz kenar, açıklıklar); sınırın ötesine, tepelere kadar sürer
	var fn := FastNoiseLite.new()
	fn.seed = 77
	fn.frequency = 0.03
	var fpts := Flora.poisson(Rect2(40, -130, 200, 222), 6.4, r, func(p: Vector2) -> bool:
		if p.x < 44.0 + fn.get_noise_2d(p.x, p.y) * 7.0:
			return false
		if p.y > 88.0 + fn.get_noise_2d(p.x, 0.0) * 6.0:
			return false # kuzeyde şehir başlar
		if p.distance_to(Vector2(0, 8)) > 245.0:
			return false
		return fn.get_noise_2d(p.x * 1.7 + 50.0, p.y * 1.7) < 0.42)
	var fi := 0
	for p in fpts:
		var roll := r.randf()
		_tree_at(trees, "pine" if roll < 0.74 else ("stone_pine" if roll < 0.88 else "oak"), p, 1.0)
		if p.distance_to(Vector2(0, 8)) < 130.0:
			forest_pts.append(p)
			fi += 1
			if fi % 7 == 0:
				_snd_forest.append(Vector3(p.x, 0, p.y))
	# orman altı: maki çalıları, kenarlarda zakkum
	var bpts := Flora.poisson(Rect2(40, -110, 150, 200), 4.0, r, func(p: Vector2) -> bool:
		return p.x > 46.0 + fn.get_noise_2d(p.x, p.y) * 7.0 and p.distance_to(Vector2(0, 8)) < 170.0 and fn.get_noise_2d(p.x * 3.0, p.y * 3.0) > -0.1)
	for p in bpts:
		_tree_at(trees, "bush" if p.x > 56.0 or r.randf() < 0.6 else "oleander", p, r.randf_range(0.75, 1.3))
	# batı: çiçekli çayır, sazlı gölet, kıyısında zakkumlar; dağınık meşe ve fıstıkçamları
	Flora.pond(self, POND_C, POND_R, 11)
	for i in 16:
		var a := TAU * i / 16.0 + r.randf_range(-0.15, 0.15)
		if i % 5 == 2:
			continue # suya inilen boşluk
		var rr := POND_R + r.randf_range(2.2, 4.5)
		_tree_at(trees, "oleander", POND_C + Vector2(cos(a), sin(a)) * rr, r.randf_range(0.8, 1.2))
	var wpts := Flora.poisson(Rect2(-190, -110, 150, 230), 17.0, r, func(p: Vector2) -> bool:
		return p.x < -44.0 and p.distance_to(POND_C) > POND_R + 7.0 and p.distance_to(Vector2(0, 8)) < 200.0)
	for p in wpts:
		var roll := r.randf()
		_tree_at(trees, "oak" if roll < 0.55 else ("stone_pine" if roll < 0.85 else "olive"), p, r.randf_range(0.9, 1.15))
		if p.distance_to(Vector2(0, 8)) < 120.0:
			forest_pts.append(p)
	# kuzey: zeytinlik (sıralar, hafif kaymalı)
	for ix in range(-4, 5):
		for iz in 9:
			var p := Vector2(ix * 7.6 + r.randf_range(-0.8, 0.8), -42.0 - iz * 7.6 + r.randf_range(-0.8, 0.8))
			if absf(p.x) > 36.0:
				continue
			_tree_at(trees, "olive", p, r.randf_range(0.8, 1.05))
			if iz < 5:
				forest_pts.append(p)
	for kind in trees:
		Flora.add_trees(self, kind, trees[kind], func(o: Vector3) -> bool:
			return Vector2(o.x, o.z).distance_to(Vector2(0, 8)) < 96.0)
	# zemin örtüsü: çimen öbekleri, kır çiçekleri, taşlar
	Game.crumb("ludus: zemin örtüsü")
	_cover_noise.seed = 9
	_cover_noise.frequency = 0.045
	Flora.cover(self, Rect2(-150, -140, 300, 300), _cover_density, 23)
	# canlılar: ormanın üstünde kargalar, avluda kırlangıçlar, denize doğru martılar; gece göletin
	# ve avlunun üstünde yarasalar; çayırda kelebekler; gölet ve orman kıyısında ateşböcekleri
	Fauna.flock(self, "crow", Vector3(110, 0, -20), 9, 30.0, 28.0, 5)
	Fauna.flock(self, "swallow", Vector3(0, 0, 4), 12, 20.0, 13.0, 6)
	Fauna.flock(self, "gull", Vector3(-170, 0, -30), 6, 45.0, 40.0, 7)
	Fauna.flock(self, "bat", POND_C3 + Vector3(2, 0, 0), 6, 9.0, 5.5, 8)
	Fauna.flock(self, "bat", Vector3(0, 0, -4), 5, 12.0, 8.0, 9)
	Fauna.butterflies(self, [Vector3(-70, 0, 48), Vector3(-96, 0, 8), Vector3(-82, 0, -32), POND_C3 + Vector3(9, 0, 6),
		Vector3(-24, 0, 60), Vector3(-8, 0, -58), Vector3(54, 0, 72)], 7 if Game.quality() >= 1 else 4, 10)
	Fauna.fireflies(self, POND_C3, 26, 11.0, 11)
	Fauna.fireflies(self, Vector3(48, 0, 30), 18, 10.0, 12)
	Fauna.fireflies(self, Vector3(-28, 0, 70), 14, 8.0, 13)
	_scenery()
	for i in range(0, forest_pts.size(), 5):
		_snd_owls.append(Vector3(forest_pts[i].x, 0, forest_pts[i].y))

var _snd_forest: Array = []
var _snd_owls: Array = []

## Doğa sesleri: gölet, sürüler, orman, tepelerde keçiler, güneydeki kentten horoz ve köpekler.
func soundscape_config() -> Dictionary:
	return {
		"insects": 1.0,
		"ponds": [POND_C3],
		"crows": [Vector3(110, 0, -20)],
		"gulls": [Vector3(-170, 0, -30)],
		"woodpecker": _snd_forest,
		"owls": _snd_owls,
		"goats": [Vector3(-150, 0, -160), Vector3(180, 0, -120), Vector3(-220, 0, 40)],
		"rooster": [Vector3(30, 0, 165), Vector3(-60, 0, 175)],
		"dogs": [Vector3(10, 0, 170), Vector3(-90, 0, 150), Vector3(120, 0, 140)],
		"hawk": true,
	}

## Ayak altı: avlunun ortası kum, okulun içi toprak, yollar ve kürsü taş, doğudaki orman çam
## iğnesi ve kuru dal, dışarısı kuru çimen (gölet suyu WorldBase'de).
func surface_at(p: Vector3) -> String:
	if p.y > 0.45:
		return "stone"
	if absf(p.x) < 20.0 and absf(p.z) < 14.0:
		return "sand"
	if absf(p.x) < 36.5 and absf(p.z) < 30.5:
		return "dirt"
	if absf(p.x) < 3.2 and p.z > 29.0 and p.z < 121.0:
		return "stone"
	if p.x > 46.0 and p.z < 90.0:
		return "leaves"
	return "grass"

## Zemin örtüsü yoğunluğu: (çimen, çiçek, taş, yeşillik). Okulun içi, yol ve gölet boş.
func _cover_density(x: float, z: float) -> Vector4:
	if absf(x) < 38.0 and z > -32.0 and z < 32.0:
		return Vector4.ZERO
	if absf(x) < 4.0 and z > 28.0:
		return Vector4.ZERO
	var d := Vector2(x, z - 8.0).length()
	var far := 1.0 - smoothstep(105.0, 145.0, d)
	if far <= 0.0:
		return Vector4.ZERO
	var pd := Vector2(x, z).distance_to(POND_C)
	if pd < POND_R * 0.92:
		return Vector4.ZERO
	var n := _cover_noise.get_noise_2d(x, z)
	var grass := clampf(0.62 + n * 0.85, 0.06, 1.0)
	var flowers := 0.05 + maxf(0.0, n) * 0.25
	var rocks := 0.22
	var green := 0.0
	if pd < POND_R + 12.0:
		green = 1.0 - maxf(0.0, pd - POND_R) / 12.0
		grass = maxf(grass, 0.85)
	if x < -42.0:
		# çayır: lekeler halinde çiçek halısı
		flowers = clampf(0.25 + _cover_noise.get_noise_2d(x * 2.3 + 90.0, z * 2.3) * 1.6, 0.05, 1.0)
	elif x > 44.0:
		grass *= 0.4
		flowers *= 0.25
		rocks = 0.6
		green = maxf(green, 0.2)
	if absf(x) < 9.0 and z > 28.0:
		grass *= 0.35
		flowers *= 0.3
	if absf(x) < 40.0 and z < -32.0:
		flowers *= 0.6
	if z > 28.0 and z < 36.0 and absf(x) < 14.0:
		grass *= 0.4
	return Vector4(grass * far, flowers * far, rocks * far, green)

## Uzak manzara: Efes, tepeler, Artemis Tapınağı, deniz.
func _scenery() -> void:
	# Efes: tepeler, şehir, tiyatro, surlar, su kemeri (bir kez kurulur, sonra kopyalanır)
	Game.crumb("ludus: şehir")
	add_child(City.cached("ludus", _build_city))
	Game.crumb("ludus: şehir tamam")
	# kuzeybatıda ovada Artemis Tapınağı
	B.prop(self, "temple", Vector3(-150, 0, -70), 0.5, 1.6, "none")
	# batıda Ege (deniz)
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(700, 1400)
	sea.mesh = pm
	var sm2 := StandardMaterial3D.new()
	sm2.albedo_color = Color(0.12, 0.35, 0.5)
	sm2.roughness = 0.15
	sm2.metallic = 0.2
	sea.material_override = sm2
	sea.position = Vector3(-690, 0.3, 0)
	add_child(sea)

## Okulun güneyinde Efes: Panayır Dağı'nın batı yamacında Büyük Tiyatro, limana inen sütunlu
## Arkadiane Caddesi, Bülbül Dağı sırtında Lysimakhos surları, doğudan gelen su kemeri.
func _build_city() -> Node3D:
	var t0 := Time.get_ticks_msec()
	var c := City.new(155)
	c.flat_center = Vector2(0, 10)
	c.flat_r = 95.0
	c.flat_fade = 70.0
	c.coast_x = -330.0
	c.add_hill(185, 205, 120, 95, 95, 0.3) # Panayır (Pion)
	c.add_hill(-80, 420, 260, 115, 105, -0.35) # Bülbül (Koressos)
	c.add_hill(-30, -280, 90, 80, 50, 0.0) # Ayasuluk
	c.add_hill(320, -130, 110, 90, 75, 0.5)
	c.add_mountain_ring(Vector2(0, 0), 540, 15, PI * 0.72, PI * 1.28)
	c.flatten.append([Rect2(-320, 112, 330, 190), 0.2])
	c.flatten.append([Rect2(-178, -98, 56, 56), 0.0]) # Artemis Tapınağı düz zeminde
	# dağlarda yarım kalan yapı olmasın: evler yalnız düz zemine, tepelere yapı/kaya yok
	c.max_drop = 1.4
	# düşük kalitede (zayıf telefon) daha az hazır model
	c.model_p = 0.45 if Game.quality() >= 1 else 0.15
	# Celsus Kütüphanesi kuzey-güney caddesinin ucunda, ludusa bakar; şehir kapısı yolun girişinde
	c.keep_out.append(Rect2(-17, 199, 34, 30))
	c.add_model("celsus", Vector2(0, 214), 0.0, Vector2(26, 0), "max")
	c.keep_out.append(Rect2(-15, 102, 30, 14))
	c.add_gate(Vector2(0, 110), 0.0, 24.0)
	c.keep_out.append(Rect2(-254, 184, 22, 24))
	c.add_gate(Vector2(-243, 196), PI * 0.5, 22.0)
	c.add_colonnade(Vector2(-235, 196), Vector2(18, 196), 11.0)
	c.add_colonnade(Vector2(0, 118), Vector2(0, 188), 9.0)
	c.add_district(Rect2(-240, 108, 238, 200), 0.0)
	c.add_district(Rect2(8, 106, 150, 200), 0.0, Vector2(30, 22), 5.0, 0.85)
	# çiftlikler: kuzey ve doğu ovası (yalnız düz yerde)
	for i in 16:
		var a := c.rng.randf_range(-PI * 0.95, PI * 0.15)
		var d := c.rng.randf_range(125, 330)
		var fp := Vector2(cos(a), sin(a)) * d
		if c.height(fp.x, fp.y) < 4.0:
			c.add_farm(fp, c.rng.randf() * TAU)
	# doğudaki yakın çam ormanını okul kurar (Flora); şehir oraya ağaç saçmasın
	c.keep_out.append(Rect2(40, -130, 205, 222))
	c.terrain_material = _terrain_mat
	c.scatter_trees(2600 if Game.quality() >= 1 else 1400, 110, 580)
	# oyuncu okulun çevresinde kalır (şehir kapısına ve evlere giremez)
	c.add_boundary(Vector2(0, 8), 86.0)
	var node := c.build(1250.0, 100, 260.0)
	print("[şehir] ludus: %d ev, %s, %d ms" % [c.house_count, c.model_counts(), Time.get_ticks_msec() - t0])
	return node

func _spawn_people() -> void:
	# Doktore
	doctore = spawn_actor(self, DOCTORE_SCRIPT, "doctore", "Doktore", Vector3(0, 0.6, -12.3), PI, Color.WHITE, "doctore")
	doctore.world = self
	doctore.walk_speed = 1.6
	doctore.add_talk("Doktore ile konuş", _talk_doctore)
	# Lanista
	lanista = spawn_actor(self, Actor, "lanista", "Lanista Kallistratos", points["villa_porch"], PI, Color.WHITE, "lanista")
	lanista.add_talk("Lanista ile konuş", _talk_lanista)
	# aşçı, hekim, silahtar, kapı nöbetçisi
	var cook := spawn_actor(self, Actor, "townsman", "Aşçı Phoebus", points["cook"], -PI * 0.5, Color(0.9, 0.85, 0.8), "cook")
	cook.add_talk("Aşçıyla konuş", _talk_cook)
	var med := spawn_actor(self, Actor, "townsman", "Hekim Asklepiades", points["medicus"], PI * 0.5, Color(1.0, 1.0, 1.0), "medicus")
	med.add_talk("Hekimle konuş", _talk_medicus)
	var arm := spawn_actor(self, Actor, "guard", "Silahtar Gaius", points["armorer"], PI * 0.5, Color(0.85, 0.8, 0.75), "armorer")
	arm.add_talk("Silahtarla konuş (teçhizat)", _talk_armorer)
	var guard := spawn_actor(self, Actor, "guard", "Nöbetçi", points["gate_guard"], PI, Color.WHITE, "guard")
	guard.add_talk("Nöbetçiyle konuş (kapı)", _talk_guard)
	# okul arkadaşları
	var i := 0
	for c in DB.COMRADES:
		var cell: Vector3 = points["cell%d" % i]
		var f: Comrade = spawn_fighter(self, c["model"], c["name"], int(c["lv"]), cell + Vector3(0, 0.1, 2.0), {}, "rudis", "wicker", "c%d" % i, COMRADE_SCRIPT, c.get("tint", Color.WHITE))
		f.idx = i
		f.world = self
		f.origin_text = c["origin"]
		f.add_talk("%s ile konuş" % c["name"], _talk_comrade.bind(f))
		f.defeated.connect(_on_fighter_defeated)
		comrades.append(f)
		i += 1
	# idman eşleri (0-1)
	comrades[0].partner = comrades[1]
	comrades[1].partner = comrades[0]
	comrades[3].partner = comrades[4]
	comrades[4].partner = comrades[3]

## Arkadaşların rutin noktaları.
## Hücredeki yatakta uzanma pozu: ayak ucu noktası ve başın yönü.
func bed_pose(i: int) -> Dictionary:
	if i < 0 or i >= _beds.size() - 1:
		return {}
	var b: Node3D = _beds[i]
	var sz: Vector3 = b.get_meta("size", Vector3(1, 0.6, 2))
	var c := b.global_position
	if sz.z >= sz.x:
		return {"feet": c + Vector3(0, 0, sz.z * 0.5 - 0.22), "head_dir": Vector3(0, 0, -1)}
	return {"feet": c + Vector3(sz.x * 0.5 - 0.22, 0, 0), "head_dir": Vector3(-1, 0, 0)}

const SEAT_H := 0.47
const LATRINE_SINK := 0.35
const LATRINE_TOP := 0.935 - LATRINE_SINK

## Uzun yemek masası + iki yanında sıra.
func _dining_table(c: Vector3, wood: Material) -> void:
	B.table(self, c, 0.0, 2.9, true)
	for side in [-1.0, 1.0]:
		B.bench(self, c + Vector3(0, 0, side * 0.66), 0.0, 2.8, SEAT_H)

func _bench(c: Vector3, length: float, _wood: Material) -> void:
	B.bench(self, c, 0.0, length, SEAT_H)

func comrade_spot(f: Comrade, routine: String) -> Dictionary:
	var i := f.idx
	match routine:
		"sleep":
			var c: Vector3 = points["cell%d" % i]
			return {"pos": c + Vector3(0.8, 0, -1.2), "look": c + Vector3(0, 0, 3)}
		"line":
			var p := Vector3(-7.5 + i * 3.0, 0, -7.2)
			return {"pos": p, "look": p + Vector3(0, 0, -5)}
		"spar":
			var center := Vector3(9, 0, 8) if i in [0, 1] else Vector3(-3, 0, 7)
			var side := -1.0 if i in [0, 3] else 1.0
			return {"pos": center + Vector3(side * 1.6, 0, 0), "look": center}
		"palus":
			var pz: float = [-9.0, -5.0, -1.0, 3.0][i % 4]
			return {"pos": Vector3(-14.6, 0, pz), "look": Vector3(-16, 0, pz)}
		"stone":
			return {"pos": Vector3(-23, 0, 21.5), "look": Vector3(-23, 0, 23)}
		"run":
			return {"pos": run_lap[0], "look": run_lap[1]}
		"eat":
			var seats: Array = points["seats"]
			var st: Vector3 = seats[(i * 2 + int(i / 3.0)) % seats.size()]
			var tz := 1.5 if st.z < 4.25 else 7.0
			var out := signf(st.z - tz)
			# sıranın dış yanına yürü, sonra oturup masaya dön
			return {"pos": Vector3(st.x, 0, tz + out * 1.3), "look": Vector3(st.x, 0, tz), "seat": st}
		"rest":
			var sx := -17.0 + i * 1.5
			return {"pos": Vector3(sx, 0, 13.6), "look": Vector3(sx, 0, 10.0), "seat": Vector3(sx, SEAT_H, 14.75)}
		"mill":
			return {"pos": points["mill"] + Vector3(2.2, 0, 0), "look": points["mill"]}
		"horses":
			# her biri bir atın böğrünün karşısında, çitin dışında
			var hx := 20.0 + float(i % 3) * 5.0 + (0.35 if i < 3 else -0.45)
			return {"pos": Vector3(hx, 0, 21.35), "look": Vector3(hx, 0, HORSE_Z), "horse": i % 3}
		"latrine":
			var lp: Array = points.get("latrine_seats", [])
			if lp.is_empty():
				return {"pos": Vector3(30.5, 0, 17.0), "look": Vector3(33, 0, 17.0)}
			var st: Vector3 = lp[i % lp.size()]
			# sırtı duvara, yüzü odaya (batıya) dönük oturur
			return {"pos": Vector3(st.x - 0.9, 0, st.z), "look": Vector3(st.x - 3.0, 0, st.z), "seat": st}
		"chat":
			# sohbet edenler aynı yerde, yüzleri ortaya dönük bir halka olur
			var spot := Vector3(17.5, 0, 11.5) if Game.phase() == "work" else Vector3(-17.5, 0, -11.5)
			var a := TAU * float(i) / 5.0
			return {"pos": spot + Vector3(cos(a), 0, sin(a)) * 1.1, "look": spot}
	return {"pos": f.global_position, "look": f.global_position + Vector3(0, 0, -1)}

func after_spawn() -> void:
	Sfx.play_music("ludus", 2.0, -8.0)
	_update_ambience()
	Game.phase_changed.connect(func(_ph): _update_ambience())
	Game.day_started.connect(_on_day_started)
	Game.level_up.connect(_on_level_up)
	if not bool(Game.p.get("intro_seen", false)) and (not Net.online or Net.is_host()):
		Game.p["intro_seen"] = true
		await get_tree().create_timer(1.2).timeout
		_intro()
	elif Game.spawn_tag == "medicus":
		Game.say("Hekim Asklepiades", "Kendine geldin mi? Arenada fena hırpalandın. Yaraların sarıldı, biraz dinlen.", 6.0)
	_refresh_objective()

func _update_ambience() -> void:
	var ph := Game.phase()
	if ph == _amb_phase:
		return
	_amb_phase = ph
	if ph == "night":
		Sfx.amb("night", -10.0, 3.0)
		Sfx.stop_amb("day", 3.0)
	else:
		Sfx.amb("day", -12.0, 3.0)
		Sfx.stop_amb("night", 3.0)
	Sfx.amb("wind", -20.0, 2.0)

func _intro() -> void:
	hud.dialog("Doktore", "Demek yeni köle sensin. Ben Doktore'yim; bu okulda sözüm kanundur. Lanista Kallistratos seni Efes pazarından aldı. Artık sen bir tirosun: acemi. Arenaya çıkmayı hak edene kadar ter dökeceksin.", [
		["Anladım, Doktore.", _intro2],
	])

func _intro2() -> void:
	hud.dialog("Doktore", "Her sabah 07:00'de içtima. Avluda, kürsümün önünde sıraya girersin. Sonra sana verdiğim görevleri yaparsın: palusa vur, dönen direğe dayan, değirmeni çevir, taş kaldır, atları tımarla. Yemek, uyku, tuvalet... hepsinin vakti var. Kaçırırsan güvenimi kaybedersin.", [
		["Ya arena?", _intro3],
	])

func _intro3() -> void:
	hud.dialog("Doktore", "Arena mı? Ha! Önce üçüncü seviyeye ulaş. Turnuvalar her üç günde bir. Lanista'yla konuşursun. Ve unutma: kimse bir günde Spartalı olmaz. Kılıç da yok sana! Önce yumruklarınla palusu döv. Hak ettiğinde tahta kılıcını ben veririm. Şimdi git, palus seni bekliyor.", [
		["(Saldırı: dokun/tıkla · Ağır saldırı: basılı tut · Kalkan: basılı tut · C: karakter)", Callable()],
	])

func _refresh_objective() -> void:
	var ph := Game.phase()
	var t := ""
	match ph:
		"dawn":
			t = "Şafak. İçtima 07:00'de: avluda kürsünün önüne git."
		"rollcall":
			t = "İÇTİMA! Avlunun kuzeyinde, beyaz çizginin önünde sıraya gir."
		"training":
			t = "İdman vakti. Doktore'nin görevlerini yap (%s: görevler)." % ("miğfer düğmesi" if hud.touch.visible else "C")
		"meal", "supper":
			t = "Yemek vakti! Doğudaki mutfaktan yemeğini al."
		"work":
			t = "Çalışma vakti: görevlerini bitir, arkadaşlarınla idman yap."
		"free":
			t = "Serbest zaman. Uyumak için koğuşundaki yatağına git."
		"night":
			t = "Gece. Koğuşuna dön ve uyu."
	if Game.is_tournament_day() and int(Game.p["level"]) >= 3:
		t += "\nBugün turnuva günü! Lanista ile konuş."
	if Game.gift_pending() != "":
		t = "Doktore seni çağırıyor! Kürsüye git ve onunla konuş.\n" + t
	hud.set_objective(t)
	hud.set_waypoints(_objective_marks(ph))

## Hedef işaretleri: önce ana hedef (Doktore çağrısı, içtima, yemek, yatak), sonra bitmemiş
## görevlerin yerleri ve sıkışan ihtiyaçlar (tuvalet, mutfak).
func _objective_marks(ph: String) -> Array:
	var m: Array = []
	if Game.gift_pending() != "" and doctore:
		m.append({"target": doctore, "text": "Doktore", "icon": "helmet"})
	if Game.is_tournament_day() and int(Game.p["level"]) >= 3 and lanista and int(Game.p.get("tournament_day", -1)) != int(Game.p["day"]) and ph not in ["night", "dawn", "rollcall"]:
		m.append({"target": lanista, "text": "Lanista — turnuva", "icon": "coin"})
	match ph:
		"dawn", "rollcall":
			if not Game.rollcall_done_today:
				m.append({"target": Vector3(0, 0, -7.2), "text": "İçtima yeri", "icon": "helmet", "h": 0.6})
		"training", "work":
			for tk in Game.p.get("tasks", []):
				if not tk["done"]:
					var st := _task_mark(String(tk["id"]))
					if not st.is_empty():
						m.append(st)
		"meal", "supper":
			if _ate_meal != "%d_%s" % [int(Game.p["day"]), ph]:
				m.append({"target": Vector3(32.2, 0, -8), "text": "Mutfak — yemek", "icon": "hunger"})
		"free", "night":
			if points.has("bed"):
				m.append({"target": points["bed"], "text": "Yatağın", "icon": "energy", "h": 0.9})
	if float(Game.p.get("bladder", 0.0)) >= 75.0:
		m.append({"target": Vector3(32, 0, 18), "text": "Tuvalet", "icon": "bladder"})
	if float(Game.p.get("hunger", 100.0)) <= 25.0 and ph not in ["meal", "supper"]:
		m.append({"target": Vector3(32.2, 0, -8), "text": "Mutfak", "icon": "hunger"})
	return m

func _task_mark(id: String) -> Dictionary:
	match id:
		"palus":
			return {"target": Vector3(-15.2, 0, -3), "text": "Palus", "icon": "attack", "h": 2.4}
		"pole":
			return {"target": Vector3(11, 0, -6), "text": "Dönen direk", "icon": "dodge", "h": 2.8}
		"mill":
			return {"target": Vector3(9, 0, 22.2), "text": "Değirmen", "icon": "stamina", "h": 2.2}
		"horses":
			return {"target": Vector3(25, 0, 23.5), "text": "Ahır", "icon": "interact", "h": 2.3}
		"stone":
			return {"target": Vector3(-23, 0, 23), "text": "Kaldırma taşları", "icon": "heavy", "h": 1.6}
		"spar":
			# en yakın uyanık okul arkadaşı
			var best: Node3D = null
			var bd := INF
			for c in comrades:
				if not is_instance_valid(c) or String(c.routine) == "sleep" or String(c.state) in ["yielded", "dead"]:
					continue
				var d: float = c.global_position.distance_to(player.global_position) if player else 0.0
				if d < bd:
					bd = d
					best = c
			if best:
				return {"target": best, "text": "İdman dövüşü: %s" % best.display_name, "icon": "block"}
	return {}

## Seviye atlayınca Doktore bekleyen teçhizat için seslenir.
func _on_level_up(_lv: int) -> void:
	_refresh_objective()
	if Game.gift_pending() != "" and doctore:
		doctore.say("Tiro! Buraya gel. Sana vereceğim bir şey var.", 5.0, 60.0)

## Doktore'nin verdiği teçhizat (Sv.2 rudis, Sv.3 hasır kalkan).
func _give_gift(id: String) -> void:
	if id == "rudis":
		hud.dialog("Doktore", "Yumruklarınla palusu dövdün, kardeşlerinle boğuştun. Yeter! Al şu rudisi. Tahtadandır ama kafanı yarar. Kabzayı sıkı tut, bileğini kilitle.", [
			["Rudisi al.", func():
				Game.grant_item("rudis")
				_after_gift()],
		])
	else:
		hud.dialog("Doktore", "Kalkansız bir gladyatör, ölü bir gladyatördür. Bu hasır kalkan senin artık. Sol kolun bir duvar olacak. Darbeyi karşıla, sonra kılıcınla cevap ver!", [
			["Kalkanı al.", func():
				Game.grant_item("wicker")
				_after_gift()],
		])

func _after_gift() -> void:
	Net.update_my_info()
	if player and player.has_method("refresh_gear"):
		player.refresh_gear()
	_refresh_objective()
	hud.big_message("YENİ TEÇHİZAT", "%s %s" % [DB.item(Game.p["weapon"])["tr"], ("· " + DB.item(Game.p["shield"])["tr"]) if Game.p["shield"] != "none" else ""], 2.5)

func _process(delta: float) -> void:
	super._process(delta)
	_update_stone_lift(delta)
	_convo_update(delta)
	# tembellik kontrolü (yerel)
	if Game.phase() == "training" and player and not player.downed:
		_lazy_t -= delta
		if _lazy_t <= 0.0:
			_lazy_t = 75.0
			if player.activity_level < 0.6 and doctore and doctore.global_position.distance_to(player.global_position) < 30.0:
				Game.say("Doktore", "Sen! Orada dikilip duruyorsun! " + Lines.DOCTORE_SCOLD[randi() % 3], 5.0)
				Game.add_trust(-1)
			player.activity_level = 0.0
	if Engine.get_process_frames() % 30 == 0:
		_refresh_objective()
	# değirmen taşı dönüşü
	if mill_wheel and _mill_spin > 0.0:
		_mill_spin = maxf(0.0, _mill_spin - delta)
		mill_wheel.rotation.y += delta * 0.6

var _mill_spin := 0.0

# ------------------------------------------------------------------ okul arkadaşları sohbeti
## Yakındaki iki-üç arkadaş (sohbet, yemek, dinlenme vakti) kendi aralarında konuşur; oyuncu
## yanlarındaysa duyar. Sırayla konuşurlar: biri susmadan öteki başlamaz, dinleyen konuşana döner.
var _convo := {}
var _convo_cd := 10.0
var _convo_recent: Array = []

func _convo_update(delta: float) -> void:
	if Net.online and not Net.is_host():
		return
	if not _convo.is_empty():
		_convo_step(delta)
		return
	_convo_cd -= delta
	if _convo_cd > 0.0 or player == null:
		return
	_convo_cd = randf_range(4.0, 7.0)
	var ph := Game.phase()
	if ph not in ["meal", "supper", "work", "free"]:
		return
	var idle: Array = []
	for c: Comrade in comrades:
		if not is_instance_valid(c) or c.state != "idle" or c.sleeping or c.is_moving():
			continue
		if c.routine not in ["chat", "eat", "rest"]:
			continue
		if c.global_position.distance_to(player.global_position) > 16.0:
			continue
		idle.append(c)
	if idle.size() < 2:
		return
	var best: Array = []
	var bd := 1e9
	for i in idle.size():
		for j in range(i + 1, idle.size()):
			var d: float = idle[i].global_position.distance_to(idle[j].global_position)
			if d < 4.5 and d < bd:
				bd = d
				best = [idle[i], idle[j]]
	if best.is_empty():
		return
	for c in idle:
		if c not in best and c.global_position.distance_to(best[0].global_position) < 4.5:
			best.append(c)
			break
	var meal := ph in ["meal", "supper"]
	var pool: Array = Lines.COMRADE_MEAL_DIALOGUES if meal else Lines.COMRADE_DIALOGUES
	if not meal and (int(Game.p.get("level", 1)) >= 2 or int(Game.p.get("wins", 0)) > 0) and randf() < 0.3:
		pool = Lines.COMRADE_TIRO_DIALOGUES
	var opts: Array = []
	for d: Array in pool:
		if _convo_recent.has(d[0][1]):
			continue
		var cast := _convo_cast(d, best)
		if not cast.is_empty():
			opts.append([d, cast])
	if opts.is_empty():
		_convo_recent.clear()
		return
	var pick: Array = opts[randi() % opts.size()]
	var dlg: Array = pick[0]
	_convo_recent.append(dlg[0][1])
	if _convo_recent.size() > 10:
		_convo_recent.pop_front()
	for c in best:
		c.set_meta("in_convo", true)
	_convo = {"lines": dlg, "who": best, "cast": pick[1], "i": 0, "t": 0.5, "gap": 0.0}
	_convo_cd = randf_range(25.0, 45.0)

## Diyaloğun rollerini gruptaki kişilere dağıtır: kökene/sınıfa bağlı roller sahibine gider, kimse
## kendi adının geçtiği satırı söylemez. Uygun dağılım yoksa boş dizi.
func _convo_cast(dlg: Array, group: Array) -> Array:
	var roles := 0
	for ln: Array in dlg:
		roles = maxi(roles, int(ln[0]) + 1)
	if group.size() < roles:
		return []
	var req: Array = Lines.DIALOGUE_CAST.get(dlg[0][1], [])
	var perms: Array = []
	_perms(group, roles, [], perms)
	perms.shuffle()
	for p: Array in perms:
		var ok := true
		for r in roles:
			var need: String = req[r] if r < req.size() else ""
			if need != "" and not (p[r].display_name in need.split("|")):
				ok = false
				break
		if ok:
			for ln: Array in dlg:
				if String(ln[1]).contains(p[int(ln[0])].display_name):
					ok = false
					break
		if ok:
			return p
	return []

func _perms(pool: Array, k: int, cur: Array, out: Array) -> void:
	if cur.size() == k:
		out.append(cur.duplicate())
		return
	for c in pool:
		if c in cur:
			continue
		cur.append(c)
		_perms(pool, k, cur, out)
		cur.pop_back()

func _convo_end() -> void:
	for c in _convo.get("who", []):
		if is_instance_valid(c):
			c.remove_meta("in_convo")
	_convo = {}

func _convo_step(delta: float) -> void:
	var who: Array = _convo["who"]
	for c in who:
		if not is_instance_valid(c) or c.state != "idle" or c.is_moving() or c.sleeping:
			_convo_end()
			return
	_convo["t"] = float(_convo["t"]) - delta
	# önceki konuşan susana kadar bekle (en fazla 9 sn), sonra kısa bir nefes payı
	var prev: Variant = _convo.get("spk")
	if prev != null and is_instance_valid(prev) and Voice.is_speaking(prev) and float(_convo["t"]) > -9.0:
		_convo["gap"] = 0.35
		return
	_convo["gap"] = float(_convo["gap"]) - delta
	if float(_convo["t"]) > 0.0 or float(_convo["gap"]) > 0.0:
		return
	var lines: Array = _convo["lines"]
	var i: int = _convo["i"]
	if i >= lines.size():
		_convo_end()
		return
	var ln: Array = lines[i]
	var cast: Array = _convo["cast"]
	var spk: Comrade = cast[int(ln[0])]
	var text: String = ln[1]
	var dur := clampf(text.length() * 0.065, 2.2, 6.5)
	spk.say(text, dur + 0.8, 12.0)
	if not spk.seated:
		spk.act("talk", dur, true)
	for c in who:
		if c != spk and not c.seated:
			c.face(spk.global_position)
	_convo["spk"] = spk
	_convo["i"] = i + 1
	_convo["t"] = dur * 0.6

# ------------------------------------------------------------------ etkileşimler
func _use_bed(_by: Node) -> void:
	var h := Game.hour()
	var opts: Array = []
	if h >= 20.0 or h < 5.0 or float(Game.p["energy"]) < 35.0:
		opts.append(["Sabaha kadar uyu (oyun kaydedilir)", _sleep])
	opts.append(["Biraz dinlen (1 saat)", func():
		Game.time_min += 60.0
		Game.change_need("energy", 12.0)
		Game.change_need("hp", 10.0)
		Game.toast("Bir saat dinlendin.", Color(0.8, 0.9, 1))])
	opts.append(["Kalk", Callable()])
	hud.dialog("Koğuşun", "Saman yatak, yün bir battaniye ve taş duvarlar. Gladyatörün tek mülkü uykusudur.", opts)

func _sleep() -> void:
	if Net.online and not Net.is_host():
		Game.toast("Ev sahibi uyuyunca sabah olur. Şimdilik dinlendin.", Color(0.8, 0.9, 1))
		Game.change_need("energy", 20.0)
		return
	broadcast_event("sleep")

func _do_sleep() -> void:
	player.cancel_activity()
	hud.big_message("Gün %d" % (int(Game.p["day"]) + 1), "Gece geçti... Şafak sökerken boru çalıyor.", 3.5)
	Game.sleep_until_morning()
	if player:
		var t: Transform3D = spawns["cell"]
		player.global_position = t.origin
	if Game.is_tournament_day():
		Game.toast("Bugün turnuva günü! Lanista seni bekliyor.", Color(1, 0.75, 0.4))

func _on_day_started(_d: int) -> void:
	_refresh_objective()

func _use_kitchen(_by: Node) -> void:
	var ph := Game.phase()
	var key := "%d_%s" % [int(Game.p["day"]), ph]
	if ph in ["meal", "supper"]:
		if _ate_meal == key:
			Game.say("Aşçı Phoebus", "Payını aldın! Bir kase daha istiyorsan denarius göster.", 4.0)
			return
		if player.in_activity():
			return
		Game.say("Aşçı Phoebus", Lines.COOK_LINES[0], 4.0)
		Sfx.play("eat")
		player.start_activity("Puls yiyorsun", 4.5, 0.0, func():
			_ate_meal = key
			Game.change_need("hunger", 55.0)
			Game.change_need("energy", 8.0)
			Game.toast("Puls (arpa lapası) ve bakla yedin. Tokluk +55", Color(0.8, 1, 0.7)), 0.0, "eat")
		_chore_sfx("eat")
	else:
		Game.say("Aşçı Phoebus", "Yemek vakti değil! Öğlen 12'de ve akşam 18'de gel. Ama acıktıysan bir şeyler satabilirim.", 5.0)

var _chore_tok := 0
## İş sürerken aralıklı ses: tımarda fırça darbeleri, yemekte çiğneme (görüntüdeki hareketle aynı ritimde).
func _chore_sfx(kind: String) -> void:
	_chore_tok += 1
	var tok := _chore_tok
	await get_tree().create_timer(0.45 if kind == "groom" else 1.1).timeout
	while tok == _chore_tok and is_instance_valid(player) and player.in_activity() and player.chore_kind == kind:
		if kind == "groom":
			Sfx.play("brush", -5.0, 0.12)
		else:
			Sfx.play("chew", -3.0, 0.1)
		await get_tree().create_timer(0.8 if kind == "groom" else 1.9).timeout

func _use_well(_by: Node) -> void:
	player.start_activity("Kuyudan su çekiyorsun", 2.0, 0.0, func():
		Game.change_need("energy", 4.0)
		Game.change_need("stamina", 30.0)
		Sfx.play("drink")
		Game.toast("Serin su. Enerji +4", Color(0.7, 0.9, 1)))

func _use_latrine(_by: Node) -> void:
	if float(Game.p["bladder"]) < 15.0:
		Game.toast("Şu an ihtiyacın yok.", Color(0.8, 0.8, 0.8))
		return
	player.start_activity("Forica'dasın... (sünger çubuğu hazır)", 4.0, 0.0, func():
		Game.p["bladder"] = 0.0
		Game.stats_changed.emit()
		Sfx.play("water")
		Game.toast("Rahatladın.", Color(0.7, 0.9, 1)), 0.0, "toilet")
	# mermer sıranın ucuna, yüzün odaya dönük oturursun (arkadaşların oturduğu yerlerin arasında)
	player.sit_at(Vector3(31.95, 0.05, 18.45), 90.0)

func _use_horse(_by: Node, i: int = 0) -> void:
	if Game.phase() == "night":
		Game.toast("Atlar uyuyor.", Color(0.8, 0.8, 0.8))
		return
	if player.in_activity():
		return
	var h: Horse = horses[i] if i < horses.size() and is_instance_valid(horses[i]) else null
	if h:
		h.calm(9.0)
	player.start_activity("Atı tımarlıyorsun", 5.0, 4.0, func():
		if h and is_instance_valid(h):
			h.calm(3.0)
			Sfx.play_at("snort", h.head_pos(), -2.0, 20.0)
		else:
			Sfx.play("snort")
		Game.task_progress("horses")
		Game.train_stat("end", 0.6)
		Game.change_need("energy", -2.0), 0.4, "groom")
	_chore_sfx("groom")

func _use_mill(_by: Node) -> void:
	player.start_activity("Değirmen taşını itiyorsun", 7.0, 7.0, func():
		_mill_spin = 0.0
		Sfx.play("stone_grind")
		Game.task_progress("mill")
		Game.train_stat("end", 1.0)
		Game.train_stat("str", 0.4)
		Game.change_need("energy", -3.0)
		Game.toast("Değirmen bir tur döndü.", Color(0.9, 0.85, 0.6)), 0.5)
	_mill_spin = 7.0

func _use_stone(_by: Node, i: int) -> void:
	var need := 3 + i * 3
	if int(Game.p["str"]) < need:
		Game.toast("Bu taş için Güç %d gerekli." % need, Color(1, 0.6, 0.4))
		return
	if player.in_activity():
		return
	var st: MeshInstance3D = _stones[i] if i < _stones.size() else null
	var base_y := st.position.y if st else 0.0
	player.start_activity("Taşı kaldırıyorsun (%d kg)" % (40 + i * 25), 4.0 + i, 12.0 + i * 3.0, func():
		Sfx.play("effort")
		Sfx.play("stone_drop", -2.0)
		Game.task_progress("stone")
		Game.train_stat("str", 0.8 + i * 0.5)
		Game.change_need("energy", -1.5)
		player.shake(0.5), 0.45)
	# taş ilerlemeyle birlikte göğüs hizasına kalkar; bitince ya da bırakınca yere düşer
	_lift_stone = {"node": st, "y0": base_y}

var _stones: Array = []
var _lift_stone := {}

func _update_stone_lift(delta: float) -> void:
	if _lift_stone.is_empty():
		return
	var st: MeshInstance3D = _lift_stone["node"]
	if st == null or not is_instance_valid(st):
		_lift_stone = {}
		return
	var y0: float = _lift_stone["y0"]
	if player and player.in_activity():
		var f: float = player.activity_frac()
		var target := y0 + 1.05 * smoothstep(0.0, 0.7, f)
		st.position.y = lerpf(st.position.y, target, 1.0 - exp(-delta * 6.0))
	else:
		st.position.y = maxf(y0, st.position.y - delta * 5.0)
		if st.position.y <= y0 + 0.001:
			_lift_stone = {}

var _granite: StandardMaterial3D

## Gri granit: gürültü dokulu, hafif pürüzlü.
func _hay_mat() -> Material:
	return B.mat("dry_grass", 1.5, Color(1.12, 1.0, 0.7))

func _granite_mat() -> StandardMaterial3D:
	if _granite:
		return _granite
	var m := StandardMaterial3D.new()
	var nt := NoiseTexture2D.new()
	var fn := FastNoiseLite.new()
	fn.frequency = 0.09
	fn.fractal_octaves = 4
	nt.noise = fn
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	var g := Gradient.new()
	g.set_color(0, Color(0.36, 0.35, 0.33))
	g.set_color(1, Color(0.66, 0.64, 0.6))
	g.add_point(0.55, Color(0.5, 0.49, 0.46))
	nt.color_ramp = g
	m.albedo_texture = nt
	var nn := NoiseTexture2D.new()
	nn.noise = fn
	nn.width = 256
	nn.height = 256
	nn.seamless = true
	nn.as_normal_map = true
	nn.bump_strength = 6.0
	m.normal_enabled = true
	m.normal_texture = nn
	m.normal_scale = 0.6
	m.roughness = 0.82
	m.uv1_scale = Vector3(2, 2, 2)
	_granite = m
	return m

func _use_shrine(_by: Node) -> void:
	var d := int(Game.p["day"])
	if _prayed_day == d:
		Game.toast("Bugün zaten dua ettin.", Color(0.8, 0.8, 0.8))
		return
	_prayed_day = d
	player.start_activity("Nemesis'e dua ediyorsun", 3.0, 0.0, func():
		Game.change_need("energy", 6.0)
		Game.change_need("hp", 15.0)
		Game.add_fame(1)
		Game.say("", "Kaderin tanrıçası Nemesis... arenada adaletini göster.", 4.0))

# ------------------------------------------------------------------ konuşmalar
func _talk_doctore(_by: Node) -> void:
	doctore.face(player.global_position)
	var p: Dictionary = Game.p
	var gift := Game.gift_pending()
	if gift != "":
		_give_gift(gift)
		return
	var greet: String = Lines.DOCTORE_GREET[randi() % Lines.DOCTORE_GREET.size()]
	if int(p["trust"]) < 5:
		greet = "Gözümün önünden kaybol. Sana güvenim kalmadı. Görevlerini yap da yüzüne bakayım."
	var opts: Array = []
	opts.append(["Bugünkü görevlerim neler?", func():
		var lines: Array = []
		for t in p["tasks"]:
			lines.append(("✔ " if t["done"] else "• ") + "%s (%d/%d)" % [t["text"], int(t["prog"]), int(t["goal"])])
		hud.dialog("Doktore", "Dinle:\n" + "\n".join(lines), [["Emredersin.", Callable()]])])
	if Game.tasks_all_done() and _report_day != int(p["day"]):
		opts.append(["Görevlerimi tamamladım, Doktore.", func():
			_report_day = int(p["day"])
			Game.add_xp(30 + int(p["level"]) * 4, "Doktore'ye rapor")
			Game.add_trust(4)
			Game.add_money(5)
			hud.dialog("Doktore", Lines.DOCTORE_PRAISE[randi() % Lines.DOCTORE_PRAISE.size()] + " Al şu birkaç sikkeyi. Lanista bilmesin.", [])])
	opts.append(["Bana bir idman eşi bul.", func():
		var best: Comrade = null
		for c in comrades:
			if c.state == "idle" and (best == null or absi(c.level - int(p["level"])) < absi(best.level - int(p["level"]))):
				best = c
		if best:
			if Game.p.get("weapon", "fists") == "fists":
				hud.dialog("Doktore", "%s! Bu tiro seninle yumruk çalışacak. Kemiklerini kırma." % best.display_name, [["Tamam.", func(): _start_spar(best)]])
			else:
				hud.dialog("Doktore", "%s! Bu tiro seninle kılıç çalışacak. Kemiklerini kırma." % best.display_name, [["Tamam.", func(): _start_spar(best)]])
		else:
			hud.dialog("Doktore", "Herkes meşgul. Palusa git.", [])])
	opts.append(["Arenaya ne zaman çıkacağım?", func():
		var lv := int(p["level"])
		var txt := ""
		if lv < 3:
			txt = "Sen mi? Daha seviye %d bir tirosun. Üçüncü seviyeye ulaş, sonra Lanista seni Taşra Oyunları'na yazdırır. Turnuvalar her üç günde bir." % lv
		else:
			txt = "Lanista Kallistratos turnuvaları ayarlar. Villanın önünde bulursun. Bugün %s." % ("turnuva günü" if Game.is_tournament_day() else "oyun yok, ama gösteri dövüşleri olabilir")
		hud.dialog("Doktore", txt, [])])
	opts.append(["Kasabaya çıkabilir miyim?", func():
		if int(p["level"]) >= 3:
			hud.dialog("Doktore", "Agora'ya git, ama gece olmadan dön. Kaçmaya kalkarsan seni kendi ellerimle çarmıha gererim.", [])
		else:
			hud.dialog("Doktore", "Sen daha okulun kapısından çıkacak adam değilsin. Önce üçüncü seviyeye ulaş.", [])])
	opts.append(["Hiçbir şey, Doktore.", Callable()])
	hud.dialog("Doktore", greet, opts)

func _talk_comrade(_by: Node, f: Comrade) -> void:
	if f.state != "idle":
		Game.toast("%s şu an meşgul." % f.display_name, Color(0.8, 0.8, 0.8))
		return
	f.face(player.global_position)
	var line: String = f.own_line()
	hud.dialog("%s (%s, Sv.%d)" % [f.display_name, f.origin_text, f.level], line, [
		["İdman dövüşü yapalım mı?", func():
			if float(Game.p["hp"]) < Game.max_hp() * 0.3:
				hud.dialog(f.display_name, "Bu hâlinle mi? Önce hekime görün, kardeşim.", [])
			else:
				hud.dialog(f.display_name, Lines.COMRADE_SPAR_OFFER, [["Başlayalım!", func(): _start_spar(f)], ["Sonra.", Callable()]])],
		["Başka ne var ne yok?", func(): _talk_comrade(null, f)],
		["Görüşürüz.", Callable()],
	])

func _start_spar(f: Comrade) -> void:
	request("spar", [f.net_name, Game.p.get("weapon", "fists"), Game.p.get("shield", "none")])
	hud.big_message("İDMAN DÖVÜŞÜ", "%s ile. Canı biten pes eder." % f.display_name, 2.5)
	Sfx.play("horn_short", -4.0)
	Game.combat_hint()

func on_request(peer: int, kind: String, args: Array) -> void:
	match kind:
		"spar":
			var f: Comrade = npcs.get(args[0])
			var c := combatant_for(peer)
			if f and c and f.state == "idle":
				if f.partner and f.partner.opponent == f:
					f.partner.disengage()
				f.vs_player = true
				# adil dövüş: oyuncu yumrukla dövüşüyorsa arkadaş da silahını bırakır
				var pw: String = args[1] if args.size() > 1 else "rudis"
				var ps: String = args[2] if args.size() > 2 else "wicker"
				f.arm("fists" if pw == "fists" else "rudis", "none" if ps == "none" else "wicker")
				f.engage(c, false)
		"spar_lost":
			var f2: Comrade = npcs.get(args[0])
			if f2:
				f2.disengage()
				f2.say(Lines.COMRADE_WIN[randi() % Lines.COMRADE_WIN.size()], 3.5)

func on_event(kind: String, args: Array) -> void:
	match kind:
		"sleep":
			_do_sleep()
		"rollcall":
			_check_rollcall()
		"spar_won":
			_spar_won(args[0])

func _on_fighter_defeated(f: Fighter) -> void:
	# ev sahibinde çalışır
	if not (f is Comrade) or not (f as Comrade).vs_player:
		return
	var opp := f.opponent
	f.opponent = null
	if opp == player:
		_spar_won(f.display_name)
	elif opp is RemotePlayer:
		send_event((opp as RemotePlayer).peer_id, "spar_won", [f.display_name])

func _spar_won(fname: String) -> void:
	Game.p["spar_wins"] = int(Game.p["spar_wins"]) + 1
	Game.task_progress("spar")
	Game.add_xp(22 + int(Game.p["level"]) * 3, "İdman zaferi: " + fname)
	Game.train_stat("tec", 1.0)
	hud.big_message("ZAFER", "%s pes etti!" % fname, 2.5)
	# okul arkadaşları (birkaç kişi) bağırır, alkışlar
	Sfx.play("crowd_shout", -6.0)
	Sfx.play("applause", -14.0)
	if doctore and player and doctore.global_position.distance_to(player.global_position) < 20.0:
		Game.say("Doktore", Lines.DOCTORE_PRAISE[randi() % Lines.DOCTORE_PRAISE.size()], 4.0)
		Game.add_trust(1)

func on_player_yield(_p: Player, by: String) -> void:
	hud.big_message("PES ETTİN", "%s seni yendi. Yenilgi de öğretir." % by, 2.5)
	Game.add_xp(8, "İdman tecrübesi")
	Game.p["hp"] = maxf(float(Game.p["hp"]), Game.max_hp() * 0.25)
	for c in comrades:
		if c.display_name == by:
			request("spar_lost", [c.net_name])
			break

func rollcall_count() -> void:
	broadcast_event("rollcall")

func _check_rollcall() -> void:
	if player == null:
		return
	var pp := player.global_position
	if pp.x > -11 and pp.x < 11 and pp.z > -11.5 and pp.z < -2.5:
		Game.add_trust(2)
		Game.add_xp(5, "İçtima")
		Game.toast("İçtimada hazır bulundun.", Color(0.6, 1, 0.6))
	else:
		Game.add_trust(-5)
		Game.say("Doktore", Lines.DOCTORE_SCOLD[3], 5.0)
	Game.rollcall_done_today = true

func _talk_lanista(_by: Node) -> void:
	lanista.face(player.global_position)
	var p: Dictionary = Game.p
	var lv := int(p["level"])
	var opts: Array = []
	var h := Game.hour()
	if Game.is_tournament_day():
		for tr in DB.TOURNAMENTS:
			var t: Dictionary = tr
			var label := "%s (Sv.%d) — ödül %d den." % [t["tr"], int(t["lv"]), int(t["reward"])]
			if lv >= int(t["lv"]):
				opts.append([label, func(): _go_arena("tournament", t["id"])])
	if lv >= 2 and h >= 9.0 and h < 18.0 and int(p.get("exhibition_day", -1)) != int(p["day"]):
		opts.append(["Gösteri dövüşü (tek maç, küçük ödül)", func(): _go_arena("exhibition", "")])
	opts.append(["Sadece selam vermek istedim.", Callable()])
	var line: String = Lines.LANISTA_LINES[randi() % Lines.LANISTA_LINES.size()]
	if not Game.is_tournament_day():
		var next := 3 - int(p["day"]) % 3
		line += "\nBir sonraki oyunlar %d gün sonra." % next
	if lv < 2:
		line += "\n(Gösteri dövüşleri için seviye 2, turnuvalar için seviye 3 gerekir.)"
	hud.dialog("Lanista Kallistratos", line, opts)

func _go_arena(mode: String, id: String) -> void:
	if mode == "exhibition":
		Game.p["exhibition_day"] = int(Game.p["day"])
	else:
		Game.p["tournament_day"] = int(Game.p["day"])
	Game.save_game()
	Net.travel("res://scenes/arena.tscn", "%s:%s" % [mode, id])

func _talk_cook(_by: Node) -> void:
	hud.shop("Aşçı Phoebus", Lines.COOK_LINES[1], ["bread", "figs", "wine"])

func _talk_medicus(_by: Node) -> void:
	var p: Dictionary = Game.p
	var hurt := float(p["hp"]) < Game.max_hp() - 1.0
	var opts: Array = []
	if hurt:
		var cost := 0 if float(p["hp"]) < Game.max_hp() * 0.35 else 8
		opts.append(["Yaralarımı sar (%s)" % ("ücretsiz" if cost == 0 else "%d den." % cost), func():
			if int(p["denarii"]) < cost:
				hud.dialog("Hekim Asklepiades", "Asklepios bedava çalışmaz. Paran yok.", [])
				return
			Game.add_money(-cost)
			player.start_activity("Hekim yaralarını sarıyor", 4.0, 0.0, func():
				Game.change_need("hp", Game.max_hp())
				Sfx.play("bandage")
				Game.toast("Yaraların sarıldı. Can doldu.", Color(0.6, 1, 0.6)))])
	opts.append(["İlaç satın al", func(): hud.shop("Hekim Asklepiades", Lines.MERCHANT_GREET["healer"], DB.SHOP_HEALER)])
	opts.append(["Teşekkürler.", Callable()])
	hud.dialog("Hekim Asklepiades", Lines.MEDICUS_LINES[randi() % Lines.MEDICUS_LINES.size()], opts)

func _talk_armorer(_by: Node) -> void:
	hud.dialog("Silahtar Gaius", "Okulun silahları bende emanet. Kendi teçhizatını kuşanmak istersen söyle. Yeni silah zırh için Agora'daki demircilere git; ben sadece talim teçhizatı satarım.", [
		["Teçhizatımı değiştir", func(): hud.open_character()],
		["Talim teçhizatı satın al", func(): hud.shop("Silahtar Gaius", "Basit ama sağlam.", ["gladius", "parma", "leather", "padded"])],
		["Sonra.", Callable()],
	])

func _talk_guard(_by: Node) -> void:
	if int(Game.p["level"]) < 3:
		hud.dialog("Nöbetçi", Lines.GUARD_BLOCK, [])
		return
	if int(Game.p["trust"]) < 20:
		hud.dialog("Nöbetçi", "Doktore sana henüz güvenmiyor. İçtimaya çık, görevlerini yap, raporunu ver. (Doktore'nin güveni: %d/20)" % int(Game.p["trust"]), [])
		return
	var h := Game.hour()
	if h >= 21.0 or h < 5.0:
		hud.dialog("Nöbetçi", "Gece kapılar kapalı. Sabahı bekle.", [])
		return
	hud.dialog("Nöbetçi", Lines.GUARD_PASS, [
		["Efes Agorası'na git", func():
			Game.save_game()
			Net.travel("res://scenes/town.tscn", "from_ludus")],
		["Kal.", Callable()],
	])
