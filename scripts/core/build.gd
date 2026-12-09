class_name B
## Prosedürel sahne inşa yardımcıları: malzemeler, kutular, Meshy objeleri, ışık, ateş.

const PROPS := {
	# id: [ölçü tipi, değer, çarpışma]
	"gladius": ["max", 0.72, "none"], "scutum": ["h", 1.05, "none"], "palus": ["h", 1.95, "trunk"],
	"stall": ["max", 3.4, "box"], "amphorae": ["max", 1.3, "box"], "horse": ["max", 2.4, "box"],
	"mill": ["h", 1.9, "box"], "temple": ["max", 18.0, "box"], "house": ["max", 9.5, "box"],
	"barracks": ["max", 26.0, "box"], "weaponrack": ["max", 2.2, "box"], "table": ["max", 3.2, "box"],
	"latrine": ["max", 4.2, "box"], "brazier": ["max", 0.95, "box"], "statue": ["h", 3.4, "box"],
	"cypress": ["h", 8.5, "trunk"], "olive": ["h", 5.0, "trunk"], "bed": ["max", 2.0, "box"],
	"well": ["max", 1.9, "box"], "crates": ["max", 2.1, "box"], "crowd_male": ["h", 1.35, "none"],
	"crowd_female": ["h", 1.3, "none"], "armorstand": ["h", 1.95, "box"], "cauldron": ["h", 1.5, "box"],
}

static var _mats := {}
static var _scenes := {}
static var _aabbs := {}

static func tex(name: String) -> Texture2D:
	var p := "res://assets/textures/%s.png" % name
	if ResourceLoader.exists(p):
		return load(p)
	return null

## Dünya-hizalı (triplanar) dokulu malzeme: kutular arasında doku kesintisiz akar.
static func mat(name: String, uv: float = 0.25, tint: Color = Color.WHITE, rough: float = 0.92) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [name, uv, tint]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(name)
	m.albedo_color = tint
	m.roughness = rough
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * uv
	m.metallic_specular = 0.2
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var n := tex(name + "_n")
	if n and Game.quality() >= 1:
		m.normal_enabled = true
		m.normal_texture = n
		m.normal_scale = 0.85
	# fotoğraf taramalı dokularda ARM haritası: R ortam kapanması (derz/oyuk kararır), G pürüzlülük
	var arm := tex(name + "_arm")
	if arm:
		m.roughness_texture = arm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.roughness = clampf(rough + 0.08, 0.0, 1.0)
		if Game.quality() >= 1:
			m.ao_enabled = true
			m.ao_texture = arm
			m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
			m.ao_light_affect = 0.35
	_mats[key] = m
	return m

## Kent zemini: merkezde toprak sokaklar, dışa doğru kuru çayır (arazi ile aynı malzeme).
static func ground_mix(center: Vector2, r0: float, r1: float) -> ShaderMaterial:
	var m := terrain_mat().duplicate() as ShaderMaterial
	m.set_shader_parameter("center", center)
	m.set_shader_parameter("r0", r0)
	m.set_shader_parameter("r1", r1)
	return m

static var _terrain: ShaderMaterial

## Düz zemin ve tepeler için ortak arazi malzemesi (çayır, toprak lekeleri, maki, kaya).
static func terrain_mat() -> ShaderMaterial:
	if _terrain:
		return _terrain
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/terrain.gdshader")
	m.set_shader_parameter("grass", tex("dry_grass"))
	m.set_shader_parameter("dirt", tex("dirt"))
	m.set_shader_parameter("rock", tex("rock") if tex("rock") else tex("sandstone"))
	m.set_shader_parameter("hq", Game.quality() >= 1)
	if tex("dry_grass_n") and tex("dirt_n") and tex("dry_grass_arm") and tex("dirt_arm"):
		m.set_shader_parameter("grass_n", tex("dry_grass_n"))
		m.set_shader_parameter("dirt_n", tex("dirt_n"))
		m.set_shader_parameter("grass_arm", tex("dry_grass_arm"))
		m.set_shader_parameter("dirt_arm", tex("dirt_arm"))
		m.set_shader_parameter("has_pbr", true)
	_terrain = m
	return m

static func color_mat(c: Color, rough: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
	var key := "c|%s|%s|%s" % [c, rough, metal]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.3
	_mats[key] = m
	return m

static func box(parent: Node, size: Vector3, pos: Vector3, m: Material, collide: bool = true, rot_y: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.add_child(cs)
		mi.add_child(sb)
	return mi

static func cyl(parent: Node, r: float, h: float, pos: Vector3, m: Material, collide: bool = true, sides: int = 12, r_top: float = -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r if r_top < 0 else r_top
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = sides
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = r
		sh.height = h
		cs.shape = sh
		sb.add_child(cs)
		mi.add_child(sb)
	return mi

## Ahşap masa (uzun kenarı yerel X): tabla 0.78 m yükseklikte; `food` ise gerçek boyutlu ekmek,
## puls kâseleri, testi ve meyve.
static func table(parent: Node, pos: Vector3, rot_y: float, length: float = 2.6, food: bool = true) -> Node3D:
	var h := Node3D.new()
	h.position = pos
	h.rotation.y = rot_y
	parent.add_child(h)
	var dark := mat("wood", 0.9, Color(0.62, 0.5, 0.4))
	var depth := 0.92 if length > 2.0 else 0.8
	box(h, Vector3(length, 0.07, depth), Vector3(0, 0.745, 0), dark)
	for lx in [-length * 0.5 + 0.15, length * 0.5 - 0.15]:
		for lz in [-depth * 0.5 + 0.1, depth * 0.5 - 0.1]:
			box(h, Vector3(0.09, 0.71, 0.09), Vector3(lx, 0.355, lz), dark, false)
	box(h, Vector3(length - 0.4, 0.06, 0.05), Vector3(0, 0.16, 0), dark, false)
	if not food:
		return h
	var bread := color_mat(Color(0.66, 0.45, 0.22), 0.85)
	var bowl := mat("sandstone", 2.0, Color(0.72, 0.42, 0.28), 0.6)
	var puls := color_mat(Color(0.86, 0.8, 0.62), 0.9)
	var fruit := color_mat(Color(0.55, 0.62, 0.2), 0.55)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(pos.x * 7.0 + pos.z * 13.0))
	var n := maxi(1, int(length / 0.9))
	for k in n:
		var bx := -length * 0.5 + (k + 0.5) * length / n
		for side in [-1.0, 1.0]:
			var bp := Vector3(bx + rng.randf_range(-0.1, 0.1), 0.808, side * depth * 0.22)
			cyl(h, 0.06, 0.055, bp, bowl, false, 14, 0.09)
			cyl(h, 0.078, 0.01, bp + Vector3(0, 0.026, 0), puls, false, 14)
		var loaf := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.11
		sm.height = 0.09
		loaf.mesh = sm
		loaf.material_override = bread
		loaf.position = Vector3(bx + 0.3, 0.815, rng.randf_range(-0.05, 0.05))
		h.add_child(loaf)
	cyl(h, 0.06, 0.2, Vector3(-length * 0.15, 0.88, 0.0), bowl, false, 12, 0.035)
	for k in 5:
		var f := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.035
		fm.height = 0.07
		f.mesh = fm
		f.material_override = fruit
		f.position = Vector3(length * 0.36 + rng.randf_range(-0.07, 0.07), 0.815, rng.randf_range(-0.07, 0.07))
		h.add_child(f)
	return h

## Ahşap sıra (uzun kenarı yerel X); oturak yüzeyi `seat_h` yüksekliğinde.
static func bench(parent: Node, pos: Vector3, rot_y: float, length: float, seat_h: float = 0.47) -> Node3D:
	var h := Node3D.new()
	h.position = pos
	h.rotation.y = rot_y
	parent.add_child(h)
	var w := mat("wood", 0.6)
	box(h, Vector3(length, 0.06, 0.3), Vector3(0, seat_h - 0.03, 0), w)
	var n := maxi(2, int(length / 1.2) + 1)
	for k in n:
		var x := -length * 0.5 + 0.15 + (length - 0.3) * float(k) / float(n - 1)
		box(h, Vector3(0.07, seat_h - 0.06, 0.24), Vector3(x, (seat_h - 0.06) * 0.5, 0), w, false)
	return h

## Sütun: kaide + gövde + başlık
## Görünmez rampa çarpışması: `a` (alt) noktasından `b` (üst) noktasına, verilen genişlikte.
static func ramp(parent: Node, a: Vector3, b: Vector3, width: float) -> StaticBody3D:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var d := b - a
	var L := d.length()
	bs.size = Vector3(width, 0.1, L)
	cs.shape = bs
	sb.add_child(cs)
	var fwd := d.normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var up := right.cross(fwd).normalized()
	# kutunun +Z ekseni aşağı yönde (a'ya doğru)
	sb.transform = Transform3D(Basis(right, up, -fwd), (a + b) * 0.5 - up * 0.05)
	parent.add_child(sb)
	return sb

static func column(parent: Node, pos: Vector3, h: float = 5.0, r: float = 0.35) -> void:
	var mm := mat("marble", 0.5)
	cyl(parent, r * 1.35, 0.3, pos + Vector3(0, 0.15, 0), mm, false, 10)
	cyl(parent, r, h - 0.6, pos + Vector3(0, h * 0.5, 0), mm, true, 12, r * 0.88)
	box(parent, Vector3(r * 3.0, 0.3, r * 3.0), pos + Vector3(0, h - 0.15, 0), mm, false)

static func ground(parent: Node, size: float, m: Material, y: float = 0.0) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size)
	pm.subdivide_depth = 0
	pm.subdivide_width = 0
	mi.mesh = pm
	mi.material_override = m
	mi.position.y = y
	parent.add_child(mi)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := WorldBoundaryShape3D.new()
	cs.shape = sh
	sb.add_child(cs)
	sb.position.y = y
	parent.add_child(sb)

## Meshy objesi yerleştir (boyut normalize, tabanı y=0, isteğe bağlı çarpışma)
## Fotoğraf kesitinden çapraz düzlemli ağaçlar:
## [yükseklik m, en/boy, gövde dibinin x oranı, düzlem sayısı, taç merkezi oranı, renk çarpanı, gövde yarıçapı]
const TREES := {
	"olive": [5.0, 0.841, 0.585, 3, 0.62, Color(1.12, 1.12, 1.02), 0.22],
	"cypress": [8.5, 0.183, 0.524, 2, 0.45, Color(1.05, 1.08, 1.0), 0.3],
	"bush": [1.7, 1.807, 0.515, 3, 0.4, Color(1.08, 1.08, 1.0), 0.0],
	# 3B modelden pişirilen (tools/bake_trees.gd) kesitler
	"pine": [13.5, 0.56, 0.561, 3, 0.7, Color(1.0, 1.0, 1.0), 0.3],
	"stone_pine": [10.6, 1.034, 0.486, 3, 0.86, Color(1.0, 1.0, 1.0), 0.34],
	"oak": [7.1, 0.883, 0.628, 3, 0.62, Color(1.0, 1.0, 1.0), 0.28],
	"oleander": [2.5, 1.025, 0.51, 3, 0.6, Color(1.0, 1.0, 1.0), 0.0],
}
## 3B modelin üretim yüksekliği (TREES[0] pişirilmiş kesitin tepesidir)
const TREE_GEN_H := {"pine": 13.0, "stone_pine": 11.0, "oak": 8.0, "oleander": 2.6}
static var _tree_meshes := {}
static var _tree_mats := {}
## Uzaklık geçişi (LOD) kullanan ağaç malzemeleri: bakış noktası her kare bunlara yazılır.
static var _lod_mats: Array[ShaderMaterial] = []

static func update_lod_view(p: Vector3) -> void:
	for m in _lod_mats:
		m.set_shader_parameter("view_pos", p)

static func tree_mesh(kind: String) -> ArrayMesh:
	if _tree_meshes.has(kind):
		return _tree_meshes[kind]
	var t: Array = TREES[kind]
	var h: float = t[0]
	var w: float = h * float(t[1])
	var tc: float = t[2]
	var n: int = t[3]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:
		var a := PI * i / n + 0.3
		var d := Vector3(cos(a), 0.0, sin(a))
		var y0 := -0.1
		var p := [d * (-w * tc) + Vector3(0, y0, 0), d * (w * (1.0 - tc)) + Vector3(0, y0, 0),
			d * (w * (1.0 - tc)) + Vector3(0, h, 0), d * (-w * tc) + Vector3(0, h, 0)]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3(-d.z, 0.0, d.x))
			st.set_uv(uv[k])
			st.add_vertex(p[k])
	var m := st.commit()
	_tree_meshes[kind] = m
	return m

static func tree_mat(kind: String, lod_near: float = 0.0) -> ShaderMaterial:
	var key := "%s/%.0f" % [kind, lod_near]
	if _tree_mats.has(key):
		return _tree_mats[key]
	var t: Array = TREES[kind]
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/foliage.gdshader")
	m.set_shader_parameter("lod_near", lod_near)
	if lod_near > 0.0:
		_lod_mats.append(m)
	m.set_shader_parameter("tex", load("res://assets/textures/trees/%s.png" % kind))
	m.set_shader_parameter("height", float(t[0]))
	m.set_shader_parameter("crown", float(t[4]))
	var c: Color = t[5]
	m.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("sway", TREE_SWAY.get(kind, 0.02))
	_tree_mats[key] = m
	return m

# ------------------------------------------------------------------ 3B ağaçlar
## Yakında çizilen gerçek hacimli ağaç: dallanan gövde (kabuk dokusu) + taç hacmine dağılmış,
## kameraya dönük yaprak öbeği kartları (leaves.png atlası). TREE_LOD metreden ötesi eski
## çapraz düzlemlerle çizilir; geçiş titreşimli karışımla.
const TREE_LOD := 60.0
## Kaliteye göre 3B ağaç mesafesi (ötesi çapraz düzlem): orta kalitede telefon yükü için daha yakın.
static func tree_lod() -> float:
	return 62.0 if Game.quality() >= 2 else 44.0
## atlas satırı, kabuk rengi, yaprak atlası (ATLAS sırası), kabuk dokusu
const TREE3D := {
	"olive": [0, Color(0.95, 0.92, 0.88), 0, "bark"],
	"cypress": [1, Color(0.62, 0.5, 0.42), 0, "bark"],
	"bush": [2, Color(0.55, 0.46, 0.38), 0, "bark"],
	"pine": [0, Color(1.0, 1.0, 1.0), 1, "bark_pine"],
	"stone_pine": [1, Color(0.92, 0.9, 0.88), 1, "bark_pine"],
	"oak": [2, Color(0.62, 0.58, 0.55), 1, "bark"],
	"oleander": [3, Color(0.6, 0.55, 0.48), 1, "bark"],
}
## yaprak atlasları: [doku adı, satır sayısı] (hücre 256 px, 4 sütun)
const ATLAS := [["leaves", 3], ["leaves2", 4]]
## rüzgârda salınım (tepe yüksekliğine oranla)
const TREE_SWAY := {"cypress": 0.012, "pine": 0.01, "stone_pine": 0.008, "oak": 0.014}
static var _tree3d := {}
static var _tree3d_mats := {}

## [kabuk, yaprak] malzemeleri; far: bu mesafeden ötede kaybolur.
static func tree3d_mats(kind: String, far: float) -> Array:
	var key := "%s/%.0f" % [kind, far]
	if _tree3d_mats.has(key):
		return _tree3d_mats[key]
	var h: float = TREES[kind][0]
	var sway: float = TREE_SWAY.get(kind, 0.02)
	var info: Array = TREE3D[kind]
	var bark := ShaderMaterial.new()
	bark.shader = load("res://assets/shaders/tree_bark.gdshader")
	bark.set_shader_parameter("tex", load("res://assets/textures/trees/%s.png" % info[3]))
	var leaves := ShaderMaterial.new()
	leaves.shader = load("res://assets/shaders/tree_leaves.gdshader")
	leaves.set_shader_parameter("tex", load("res://assets/textures/trees/%s.png" % ATLAS[int(info[2])][0]))
	for m in [bark, leaves]:
		m.set_shader_parameter("height", h)
		m.set_shader_parameter("sway", sway)
		m.set_shader_parameter("lod_far", far)
		if far < 100000.0:
			_lod_mats.append(m)
	_tree3d_mats[key] = [bark, leaves]
	return _tree3d_mats[key]

static func tree3d_mesh(kind: String) -> ArrayMesh:
	if _tree3d.has(kind):
		return _tree3d[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind) + 77
	var H: float = TREE_GEN_H.get(kind, TREES[kind][0])
	var limbs: Array = [] # [a, b, ra, rb]
	var tips: Array = []
	var cards: Array = [] # [merkez, boyut(Vector2), dönüş, ton]
	var center := Vector3.ZERO
	var radii := Vector3.ONE
	match kind:
		"olive":
			_grow(limbs, tips, rng, Vector3(0, -0.15, 0), Vector3(rng.randf_range(-0.15, 0.15), 1, rng.randf_range(-0.15, 0.15)).normalized(), 1.55, 0.26, 0.17, 0, [3, 2], [0.72, 0.55], 0.72, 0.3)
		"cypress":
			limbs.append([Vector3(0, -0.15, 0), Vector3(0, 1.4, 0), 0.17, 0.12])
			limbs.append([Vector3(0, 1.4, 0), Vector3(0.05, H * 0.92, 0.03), 0.12, 0.02])
		"pine":
			_grow_pine(limbs, tips, rng, H)
		"stone_pine":
			_grow_stone_pine(limbs, tips, rng, H)
		"oak":
			_grow(limbs, tips, rng, Vector3(0, -0.15, 0), Vector3(rng.randf_range(-0.1, 0.1), 1, rng.randf_range(-0.1, 0.1)).normalized(), 2.7, 0.3, 0.2, 0, [3, 3, 2], [0.55, 0.62, 0.6], 0.66, 0.24)
		"oleander":
			for i in 7:
				var a := TAU * (i + rng.randf() * 0.7) / 7.0
				var d := Vector3(cos(a) * 0.45, 1.0, sin(a) * 0.45).normalized()
				var L := rng.randf_range(1.6, 2.3)
				limbs.append([Vector3(cos(a) * 0.1, -0.1, sin(a) * 0.1), d * L, 0.045, 0.02])
				tips.append(d * L)
		_:
			for i in 4:
				var a := TAU * (i + rng.randf() * 0.6) / 4.0
				var d := Vector3(cos(a) * 0.7, 1.0, sin(a) * 0.7).normalized()
				limbs.append([Vector3(0, -0.1, 0), d * 0.9, 0.06, 0.025])
				tips.append(d * 0.9)
	# taç hacmi ve kartlar
	match kind:
		"olive":
			var lo := Vector3(1e9, 1e9, 1e9)
			var hi := -lo
			for t: Vector3 in tips:
				lo = lo.min(t)
				hi = hi.max(t)
			center = (lo + hi) * 0.5 + Vector3(0, 0.35, 0)
			radii = Vector3(maxf(1.6, (hi.x - lo.x) * 0.5 + 0.9), 1.35, maxf(1.6, (hi.z - lo.z) * 0.5 + 0.9))
			for t: Vector3 in tips:
				for k in 3:
					var p: Vector3 = t + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.2, 0.55), rng.randf_range(-0.5, 0.5))
					cards.append(_card(rng, p, rng.randf_range(1.05, 1.5), 1.0))
			_fill_cards(cards, rng, center, radii, 46, 1.0, 1.45, 1.0)
		"cypress":
			# sütun: 1.1 m'den tepeye; en geniş yeri tabana yakın, tepeye doğru sivrilir
			var y0 := 1.1
			var R := H * float(TREES[kind][1]) * 0.5
			center = Vector3(0, H * 0.5, 0)
			radii = Vector3(R, H * 0.5, R)
			for i in 125:
				var t := pow(rng.randf(), 0.85)
				var y := y0 + t * (H - y0 - 0.25)
				var rt := R * pow(1.0 - t, 0.8) * clampf(0.55 + t * 4.0, 0.0, 1.0)
				var a := rng.randf() * TAU
				var rr := rt * (0.25 + 0.7 * sqrt(rng.randf()))
				var p := Vector3(cos(a) * rr, y, sin(a) * rr)
				var sz := lerpf(0.55, 1.05, clampf(rt / R, 0.0, 1.0) * 0.8 + 0.2)
				var c := _card(rng, p, sz, 1.3)
				c[2] = rng.randf_range(-0.25, 0.25)
				cards.append(c)
		"pine":
			var lo := Vector3(1e9, 1e9, 1e9)
			var hi := -lo
			for t: Vector3 in tips:
				lo = lo.min(t)
				hi = hi.max(t)
			center = (lo + hi) * 0.5
			radii = ((hi - lo) * 0.5).max(Vector3(1.5, 1.5, 1.5)) + Vector3(0.6, 0.6, 0.6)
			# dal uçlarında iğne yastıkları: uç çevresinde yatay, yassı öbek
			for t: Vector3 in tips:
				for k in rng.randi_range(4, 6):
					var a := rng.randf() * TAU
					var rr := rng.randf_range(0.0, 0.95)
					var p: Vector3 = t + Vector3(cos(a) * rr, rng.randf_range(-0.3, 0.45), sin(a) * rr)
					cards.append(_card(rng, p, rng.randf_range(1.7, 2.4), 0.8))
			# dalların dış yarısı boyunca seyrek kartlar (tacın içi tamamen boş görünmesin)
			for l in limbs:
				var la: Vector3 = l[0]
				var lb: Vector3 = l[1]
				if float(l[2]) < 0.06 and la.y > H * 0.4 and rng.randf() < 0.8:
					cards.append(_card(rng, la.lerp(lb, rng.randf_range(0.3, 0.7)) + Vector3(0, 0.2, 0), rng.randf_range(1.4, 1.9), 0.8))
		"stone_pine":
			var R := H * 0.43 * rng.randf_range(0.92, 1.08)
			var yc := H * 0.86
			center = Vector3(0, yc, 0)
			radii = Vector3(R, 1.3, R)
			for i in 150:
				var a := rng.randf() * TAU
				var rr := R * sqrt(rng.randf())
				var dome := sqrt(maxf(0.0, 1.0 - pow(rr / R, 2.0)))
				var yy := yc - 0.55 + dome * 1.6 * rng.randf_range(0.55, 1.0)
				cards.append(_card(rng, Vector3(cos(a) * rr, yy, sin(a) * rr), rng.randf_range(1.7, 2.4), 0.8))
			for t: Vector3 in tips:
				cards.append(_card(rng, t + Vector3(0, 0.2, 0), rng.randf_range(1.6, 2.0), 0.8))
		"oak":
			var lo := Vector3(1e9, 1e9, 1e9)
			var hi := -lo
			for t: Vector3 in tips:
				lo = lo.min(t)
				hi = hi.max(t)
			center = (lo + hi) * 0.5 + Vector3(0, 0.4, 0)
			radii = Vector3(maxf(2.2, (hi.x - lo.x) * 0.5 + 1.1), maxf(1.8, (hi.y - lo.y) * 0.5 + 0.9), maxf(2.2, (hi.z - lo.z) * 0.5 + 1.1))
			for t: Vector3 in tips:
				for k in 2:
					var p: Vector3 = t + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.2, 0.6), rng.randf_range(-0.6, 0.6))
					cards.append(_card(rng, p, rng.randf_range(1.3, 1.8), 1.0))
			_fill_cards(cards, rng, center, radii, 60, 1.3, 1.8, 1.0)
		"oleander":
			center = Vector3(0, 1.6, 0)
			radii = Vector3(1.35, 1.05, 1.35)
			_fill_cards(cards, rng, center, radii, 40, 0.9, 1.3, 1.0)
		_:
			center = Vector3(0, 0.62, 0)
			radii = Vector3(H * float(TREES[kind][1]) * 0.42, 0.95, H * float(TREES[kind][1]) * 0.42)
			_fill_cards(cards, rng, center, radii, 42, 0.8, 1.15, 1.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bcol: Color = TREE3D[kind][1]
	for l in limbs:
		_limb(st, l[0], l[1], l[2], l[3], 8 if float(l[2]) > 0.2 else (6 if float(l[2]) > 0.07 else 4), bcol)
	var m := st.commit()
	m.surface_set_material(0, tree3d_mats(kind, tree_lod())[0])
	# yapraklar
	var row: int = TREE3D[kind][0]
	var rows_n: float = float(ATLAS[int(TREE3D[kind][2])][1])
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var maxs := 0.0
	for c in cards:
		var p: Vector3 = c[0]
		var sz: Vector2 = c[1]
		maxs = maxf(maxs, maxf(sz.x, sz.y))
		var col := rng.randi_range(0, 3)
		var flip := rng.randf() < 0.5
		var u0 := (col * 256.0 + 3.0) / 1024.0
		var u1 := ((col + 1) * 256.0 - 3.0) / 1024.0
		if flip:
			var tmp := u0
			u0 = u1
			u1 = tmp
		var v0 := (row * 256.0 + 3.0) / (256.0 * rows_n)
		var v1 := ((row + 1) * 256.0 - 3.0) / (256.0 * rows_n)
		# ışık normali: taç merkezinden dışa (elipsoit uzayında) + yukarı
		var q := (p - center) / radii
		var n := (q.normalized() * 0.75 + Vector3.UP * 0.5).normalized()
		# iç kısım karanlık (öz gölge), dış kabuk aydınlık; yukarısı biraz daha açık
		var ao := clampf(0.55 + q.length() * 0.5 + q.y * 0.08, 0.5, 1.08)
		var tint: Color = c[3] * ao
		var rot: float = c[2]
		var cs := cos(rot)
		var sn := sin(rot)
		var corners := [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]
		var uvs := [Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v0)]
		for k in [0, 2, 1, 0, 3, 2]:
			var o: Vector2 = corners[k] * sz
			st.set_normal(n)
			st.set_color(tint)
			st.set_uv(uvs[k])
			st.set_uv2(Vector2(o.x * cs - o.y * sn, o.x * sn + o.y * cs))
			st.add_vertex(p)
	st.commit(m)
	m.surface_set_material(1, tree3d_mats(kind, tree_lod())[1])
	# köşeler kart merkezlerinde: görünürlük kutusu kart boyunca genişletilmeli
	var bb := m.get_aabb().grow(maxs * 0.75 + 0.4)
	m.custom_aabb = bb
	_tree3d[kind] = m
	return m

## Kızılçam: hafif eğik, alt yarısı çıplak gövde; üst yarıda katlar halinde yukarı kıvrık dallar.
static func _grow_pine(limbs: Array, tips: Array, rng: RandomNumberGenerator, H: float) -> void:
	var lean := Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7))
	var prev := Vector3(0, -0.15, 0)
	var pts: Array = [prev]
	for i in 6:
		var t := float(i + 1) / 6.0
		var p := Vector3(0, H * 0.94 * t, 0) + lean * t * t + Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1)) * (1.0 - t)
		limbs.append([prev, p, lerpf(0.32, 0.05, float(i) / 6.0), lerpf(0.32, 0.05, t)])
		prev = p
		pts.append(p)
	# kuruyup kırılmış alt dal kalıntıları
	for i in 3:
		var y := H * rng.randf_range(0.18, 0.36)
		var b := _on_polyline(pts, y)
		var az := rng.randf() * TAU
		limbs.append([b, b + Vector3(cos(az), 0.1, sin(az)) * rng.randf_range(0.3, 0.6), 0.04, 0.015])
	var y := H * 0.42
	while y < H * 0.9:
		var t := (y / H - 0.42) / 0.48
		for k in rng.randi_range(2, 3):
			var az := rng.randf() * TAU
			var el := lerpf(0.12, 0.65, t) + rng.randf_range(-0.12, 0.15)
			var dv := Vector3(cos(az) * cos(el), sin(el), sin(az) * cos(el))
			var base := _on_polyline(pts, y)
			var L := lerpf(3.8, 1.5, t) * rng.randf_range(0.75, 1.15)
			var mid := base + dv * L * 0.55 + Vector3(0, -0.12, 0)
			var tip := base + dv * L + Vector3(0, 0.4, 0)
			limbs.append([base, mid, 0.1, 0.055])
			limbs.append([mid, tip, 0.055, 0.02])
			tips.append(tip)
			if rng.randf() < 0.7:
				var sd := (dv + Vector3(rng.randf_range(-0.8, 0.8), 0.35, rng.randf_range(-0.8, 0.8))).normalized()
				var s2 := mid + sd * L * 0.42
				limbs.append([mid, s2, 0.035, 0.015])
				tips.append(s2)
		y += rng.randf_range(0.9, 1.4)
	tips.append(prev + Vector3(0, 0.35, 0))

## Fıstıkçamı: düz gövde yarı boyda 3-5 kola ayrılır; kollar yayılıp şemsiye tacı taşır.
static func _grow_stone_pine(limbs: Array, tips: Array, rng: RandomNumberGenerator, H: float) -> void:
	var top := Vector3(rng.randf_range(-0.35, 0.35), H * 0.52, rng.randf_range(-0.35, 0.35))
	var mid := top * Vector3(0.4, 0.5, 0.4)
	limbs.append([Vector3(0, -0.15, 0), mid, 0.38, 0.32])
	limbs.append([mid, top, 0.32, 0.26])
	var n := rng.randi_range(3, 5)
	var az0 := rng.randf() * TAU
	for k in n:
		var az := az0 + TAU * (k + rng.randf_range(-0.2, 0.2)) / n
		var e1 := deg_to_rad(rng.randf_range(38.0, 55.0))
		var d1 := Vector3(cos(az) * sin(e1), cos(e1), sin(az) * sin(e1))
		var p1 := top + d1 * H * rng.randf_range(0.22, 0.3)
		limbs.append([top, p1, 0.2, 0.13])
		for j in rng.randi_range(2, 3):
			var az2 := az + rng.randf_range(-0.9, 0.9)
			var e2 := deg_to_rad(rng.randf_range(62.0, 80.0))
			var d2 := Vector3(cos(az2) * sin(e2), cos(e2), sin(az2) * sin(e2))
			var p2 := p1 + d2 * rng.randf_range(2.0, 3.0)
			limbs.append([p1, p2, 0.11, 0.04])
			tips.append(p2)

## Gövde çizgisi üzerinde verilen yükseklikteki nokta.
static func _on_polyline(pts: Array, y: float) -> Vector3:
	for i in range(1, pts.size()):
		var a: Vector3 = pts[i - 1]
		var b: Vector3 = pts[i]
		if y <= b.y:
			return a.lerp(b, clampf((y - a.y) / maxf(0.001, b.y - a.y), 0.0, 1.0))
	return pts[pts.size() - 1]

static func _card(rng: RandomNumberGenerator, p: Vector3, s: float, elong: float) -> Array:
	var g := rng.randf_range(0.82, 1.1)
	var tint := Color(g * rng.randf_range(0.95, 1.05), g, g * rng.randf_range(0.9, 1.02))
	return [p, Vector2(s, s * elong), rng.randf_range(-0.6, 0.6), tint]

## Elipsoit taç hacmine kart serp (çoğu dış kabukta).
static func _fill_cards(cards: Array, rng: RandomNumberGenerator, c: Vector3, r: Vector3, n: int, s0: float, s1: float, elong: float) -> void:
	for i in n:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.7, 1), rng.randf_range(-1, 1)).normalized()
		var rr := pow(rng.randf(), 0.4) * 0.95
		var p := c + d * r * rr
		p.y = maxf(p.y, 0.25)
		cards.append(_card(rng, p, rng.randf_range(s0, s1), elong))

## Yinelemeli dal: üç parçalı, hafif kıvrık konik silindirler; uçlar `tips`'e.
static func _grow(limbs: Array, tips: Array, rng: RandomNumberGenerator, p: Vector3, d: Vector3, L: float, r0: float, r1: float, depth: int, splits: Array, spread: Array, shrink: float, gnarl: float) -> void:
	var cur := p
	var dir := d
	for i in 3:
		var nd := (dir + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 0.5), rng.randf_range(-1, 1)) * gnarl).normalized()
		var nxt := cur + nd * (L / 3.0)
		limbs.append([cur, nxt, lerpf(r0, r1, i / 3.0), lerpf(r0, r1, (i + 1) / 3.0)])
		cur = nxt
		dir = nd
		if depth > 0 and i == 1:
			tips.append(cur)
	if depth >= splits.size():
		tips.append(cur)
		return
	var n: int = splits[depth]
	var ref := Vector3.RIGHT if absf(dir.y) > 0.9 else Vector3.UP
	var bx := dir.cross(ref).normalized()
	var bz := dir.cross(bx)
	var az0 := rng.randf() * TAU
	for k in n:
		var az := az0 + TAU * (k + rng.randf_range(-0.2, 0.2)) / n
		var out := bx * cos(az) + bz * sin(az)
		var sp: float = float(spread[depth]) * rng.randf_range(0.8, 1.2)
		var cd := (dir * cos(sp) + out * sin(sp) + Vector3.UP * 0.15).normalized()
		_grow(limbs, tips, rng, cur, cd, L * shrink * rng.randf_range(0.85, 1.1), r1, r1 * 0.5, depth + 1, splits, spread, shrink, gnarl * 0.8)

## a'dan b'ye konik silindir (kabuk UV'si: u çevre, v uzunluk).
static func _limb(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, sides: int, col: Color) -> void:
	var d := (b - a).normalized()
	var ref := Vector3.RIGHT if absf(d.y) > 0.9 else Vector3.UP
	var x := d.cross(ref).normalized()
	var z := d.cross(x)
	var L := a.distance_to(b)
	var a2 := a - d * ra * 0.5 # eklem boşluğu kalmasın
	var vlen := (L + ra * 0.5) / (TAU * maxf(ra, 0.05) * 2.0)
	for i in sides:
		var t0 := TAU * i / sides
		var t1 := TAU * (i + 1) / sides
		var n0 := x * cos(t0) + z * sin(t0)
		var n1 := x * cos(t1) + z * sin(t1)
		var u0 := float(i) / sides
		var u1 := float(i + 1) / sides
		var p00 := a2 + n0 * ra
		var p01 := a2 + n1 * ra
		var p10 := b + n0 * rb
		var p11 := b + n1 * rb
		var q := [[p00, n0, Vector2(u0, 0)], [p10, n0, Vector2(u0, vlen)], [p11, n1, Vector2(u1, vlen)], [p01, n1, Vector2(u1, 0)]]
		# saat yönü ön yüz: dışarıdan bakınca (B-A)x(C-A) içeri bakmalı
		var order := [0, 1, 2, 0, 2, 3]
		if ((p10 - p00).cross(p11 - p00)).dot(n0 + n1) > 0.0:
			order = [0, 2, 1, 0, 3, 2]
		for k in order:
			st.set_normal(q[k][1])
			st.set_color(col)
			st.set_uv(q[k][2])
			st.add_vertex(q[k][0])

## Tek ağaç (avlu, bahçe): 3B ağaç + gövde çarpışması.
static func tree(parent: Node, kind: String, pos: Vector3, rot_y: float = 0.0, scale_mul: float = 1.0, collide: String = "") -> Node3D:
	var mi := MeshInstance3D.new()
	mi.name = kind.capitalize()
	# tek ağaçlar (avlu, bahçe) her mesafede 3B; düşük kalitede çapraz düzlemler
	if Game.quality() >= 1:
		mi.mesh = tree3d_mesh(kind)
		var ms := tree3d_mats(kind, 100000.0)
		mi.set_surface_override_material(0, ms[0])
		mi.set_surface_override_material(1, ms[1])
	else:
		mi.mesh = tree_mesh(kind)
		mi.material_override = tree_mat(kind)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.rotation.y = rot_y
	mi.scale = Vector3.ONE * scale_mul
	parent.add_child(mi)
	var r: float = TREES[kind][6]
	if collide != "none" and r > 0.0:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = r
		cy.height = 2.5
		cs.shape = cy
		cs.position.y = 1.25
		sb.add_child(cs)
		mi.add_child(sb)
	mi.set_meta("size", Vector3(1, float(TREES[kind][0]), 1) * scale_mul)
	return mi

static func prop(parent: Node, id: String, pos: Vector3, rot_y: float = 0.0, scale_mul: float = 1.0, collide_override: String = "") -> Node3D:
	if TREES.has(id):
		return tree(parent, id, pos, rot_y, scale_mul, collide_override)
	var root := Node3D.new()
	root.name = id.capitalize().replace(" ", "")
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var path := "res://assets/models/props/%s.glb" % id
	if not _scenes.has(path):
		_scenes[path] = load(path) if ResourceLoader.exists(path) else null
	var ps: PackedScene = _scenes[path]
	var spec: Array = PROPS.get(id, ["max", 1.0, "box"])
	if ps == null:
		box(root, Vector3.ONE * float(spec[1]) * 0.5, Vector3(0, float(spec[1]) * 0.25, 0), color_mat(Color(0.6, 0.5, 0.4)), true)
		return root
	var inst: Node3D = ps.instantiate()
	root.add_child(inst)
	var aabb := _aabb_of(path, inst)
	var s := 1.0
	match spec[0]:
		"h":
			s = float(spec[1]) / maxf(aabb.size.y, 0.001)
		_:
			s = float(spec[1]) / maxf(maxf(aabb.size.x, aabb.size.z), maxf(aabb.size.y, 0.001))
	s *= scale_mul
	inst.scale = Vector3.ONE * s
	var c := aabb.get_center()
	inst.position = Vector3(-c.x * s, -aabb.position.y * s, -c.z * s)
	var col: String = collide_override if collide_override != "" else String(spec[2])
	if col != "none":
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sz := aabb.size * s
		if col == "trunk":
			var cy := CylinderShape3D.new()
			cy.radius = maxf(0.12, minf(sz.x, sz.z) * 0.12)
			cy.height = sz.y
			cs.shape = cy
		else:
			var bx := BoxShape3D.new()
			bx.size = Vector3(sz.x * 0.92, sz.y, sz.z * 0.92)
			cs.shape = bx
		cs.position.y = sz.y * 0.5
		sb.add_child(cs)
		root.add_child(sb)
	root.set_meta("size", aabb.size * s)
	return root

static func _aabb_of(path: String, inst: Node3D) -> AABB:
	if _aabbs.has(path):
		return _aabbs[path]
	var res := AABB()
	var first := true
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m
		var b: AABB = mi.transform * mi.get_aabb()
		# ara düğüm dönüşümleri
		var p := mi.get_parent()
		while p != null and p != inst:
			if p is Node3D:
				b = (p as Node3D).transform * b
			p = p.get_parent()
		if first:
			res = b
			first = false
		else:
			res = res.merge(b)
	_aabbs[path] = res
	return res

## Sadece görsel (çarpışmasız, ölçekli) Meshy objesi: silah/kalkan için
static func prop_visual(id: String, size_mul: float = 1.0) -> Node3D:
	var holder := Node3D.new()
	var path := "res://assets/models/props/%s.glb" % id
	if not _scenes.has(path):
		_scenes[path] = load(path) if ResourceLoader.exists(path) else null
	var ps: PackedScene = _scenes[path]
	if ps == null:
		return holder
	var inst: Node3D = ps.instantiate()
	holder.add_child(inst)
	var aabb := _aabb_of(path, inst)
	var spec: Array = PROPS.get(id, ["max", 1.0])
	var s := float(spec[1]) * size_mul / maxf(maxf(aabb.size.x, aabb.size.y), aabb.size.z)
	if spec[0] == "h":
		s = float(spec[1]) * size_mul / maxf(aabb.size.y, 0.001)
	inst.scale = Vector3.ONE * s
	inst.position = -aabb.get_center() * s
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return holder

static func tint_tree(n: Node, c: Color) -> void:
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m
		var src := mi.get_active_material(0)
		if src is StandardMaterial3D:
			var m2: StandardMaterial3D = src.duplicate()
			m2.albedo_color = c
			mi.material_override = m2

static func omni(parent: Node, pos: Vector3, c: Color, energy: float = 1.5, rng: float = 8.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = c
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	parent.add_child(l)
	return l

## Ateş parçacıkları (meşale/mangal)
static func fire(parent: Node, pos: Vector3, size: float = 1.0) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var p := CPUParticles3D.new()
	p.amount = 18 if Game.quality() > 0 else 10
	p.lifetime = 0.7
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.12 * size
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 1.6, 0)
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.8
	p.scale_amount_min = 0.25 * size
	p.scale_amount_max = 0.5 * size
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.6))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	# toplamalı karışımda üst üste binen parçacıklar beyaza doymasın: düşük alfa, turuncu-kızıl
	grad.set_color(0, Color(1.0, 0.62, 0.2, 0.5))
	grad.set_color(1, Color(0.55, 0.08, 0.02, 0))
	grad.add_point(0.35, Color(0.95, 0.38, 0.08, 0.42))
	p.color_ramp = grad
	var qm := QuadMesh.new()
	qm.size = Vector2(0.5, 0.5)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fm.vertex_color_use_as_albedo = true
	fm.albedo_texture = _soft_dot()
	qm.material = fm
	p.mesh = qm
	root.add_child(p)
	var l := omni(root, Vector3(0, 0.4, 0), Color(1.0, 0.6, 0.3), 1.6 * size, 7.0 * size)
	l.set_meta("flicker", true)
	l.add_to_group("flicker")
	return root

static var _dot: Texture2D
static func _soft_dot() -> Texture2D:
	if _dot:
		return _dot
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	_dot = ImageTexture.create_from_image(img)
	return _dot

static func label3d(parent: Node, text: String, pos: Vector3, size: int = 48, c: Color = Color(1, 0.9, 0.6)) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.font_size = size
	l.pixel_size = 0.006
	l.modulate = c
	l.outline_size = 10
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = false
	parent.add_child(l)
	return l

## Tabela: başlık (Latince) + alt yazı (Türkçe).
## mode: "post" = iki direkli, çift yüzlü ahşap tabela; "wall" = duvara asılı ahşap levha;
## "plaque" = duvara gömülü mermer kitabe (kırmızı boyalı harfler). Ön yüz yerel +Z yönüne bakar.
static func sign(parent: Node, title: String, sub: String, pos: Vector3, yaw: float, mode: String = "post", k: float = 1.0) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	parent.add_child(root)
	var tf: Font = UIK.title_font()
	var bf: Font = UIK.body_font()
	var px := 0.0042 * k
	var tw := tf.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * px
	var sw := bf.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x * px if sub != "" else 0.0
	var w := maxf(tw, sw) + 0.34 * k
	var h := (0.62 if sub != "" else 0.42) * k
	var plaque := mode == "plaque"
	var cy := 1.85 if mode == "post" else 0.0
	var board_m: Material = mat("marble", 0.6) if plaque else mat("wood", 0.6, Color(0.5, 0.33, 0.2))
	var frame_m: Material = mat("marble", 0.6, Color(0.8, 0.78, 0.72)) if plaque else color_mat(Color(0.22, 0.14, 0.08), 0.8)
	var depth := 0.06
	box(root, Vector3(w, h, depth), Vector3(0, cy, 0), board_m, false)
	# çerçeve
	var fz := depth * 0.5 + 0.012
	box(root, Vector3(w + 0.06, 0.05, depth + 0.03), Vector3(0, cy + h * 0.5, 0), frame_m, false)
	box(root, Vector3(w + 0.06, 0.05, depth + 0.03), Vector3(0, cy - h * 0.5, 0), frame_m, false)
	box(root, Vector3(0.05, h, depth + 0.03), Vector3(-w * 0.5, cy, 0), frame_m, false)
	box(root, Vector3(0.05, h, depth + 0.03), Vector3(w * 0.5, cy, 0), frame_m, false)
	if mode == "post":
		var post_m := color_mat(Color(0.3, 0.2, 0.12), 0.85)
		var top := cy + h * 0.5 + 0.08
		for sx in [-w * 0.5 - 0.04, w * 0.5 + 0.04]:
			cyl(root, 0.06, top, Vector3(sx, top * 0.5, 0), post_m, true, 8)
	var txt_c := Color(0.42, 0.08, 0.05) if plaque else Color(0.98, 0.86, 0.55)
	var sides := [1.0, -1.0] if mode == "post" else [1.0]
	for sd in sides:
		var holder := Node3D.new()
		holder.rotation.y = 0.0 if sd > 0.0 else PI
		holder.position.y = cy
		root.add_child(holder)
		var lt := _sign_text(title, tf, 64, px, txt_c, plaque)
		lt.position = Vector3(0, 0.09 * k if sub != "" else 0.0, fz)
		holder.add_child(lt)
		if sub != "":
			var ls := _sign_text(sub, bf, 40, px, txt_c.lerp(Color(0.9, 0.9, 0.85) if not plaque else Color(0.2, 0.1, 0.05), 0.25), plaque)
			ls.position = Vector3(0, -0.14 * k, fz)
			holder.add_child(ls)
	return root

static func _sign_text(t: String, f: Font, size: int, px: float, c: Color, plaque: bool) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font = f
	l.font_size = size
	l.pixel_size = px
	l.modulate = c
	l.outline_size = 0 if plaque else 6
	l.outline_modulate = Color(0.12, 0.07, 0.03, 0.9)
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.double_sided = false
	l.shaded = true
	l.no_depth_test = false
	return l

## pos'tan hedef noktaya bakan yaw (tabelanın ön yüzü +Z).
static func face_yaw(pos: Vector3, target: Vector3) -> float:
	var d := target - pos
	return atan2(d.x, d.z)

## Gökyüzü + güneş + ortam
static var _sky_shader: Shader

static func environment(parent: Node, sun_dir: Vector3 = Vector3(-50, -35, 0), warm: float = 1.0) -> Dictionary:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	if _sky_shader == null:
		_sky_shader = load("res://assets/shaders/sky.gdshader")
	var sm := ShaderMaterial.new()
	sm.shader = _sky_shader
	sm.set_shader_parameter("octaves", 3 if Game.quality() == 0 else 4)
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.69, 0.82)
	env.ambient_light_energy = 0.42
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.tonemap_white = 6.0
	# hava perspektifi: uzak tepeler gökyüzü rengine karışır ama gri bir perdeye boğulmaz;
	# alçakta biraz daha yoğun pus (ova üstünde sıcak hava), güneşe bakınca parlayan sis
	env.fog_enabled = true
	env.fog_light_color = Color(0.74, 0.79, 0.86)
	env.fog_density = 0.00075
	env.fog_sky_affect = 0.06
	env.fog_aerial_perspective = 0.7
	env.fog_sun_scatter = 0.18
	env.fog_height = 6.0
	env.fog_height_density = 0.0016
	if Game.quality() >= 1:
		env.glow_enabled = true
		env.glow_intensity = 0.32 if Game.quality() == 1 else 0.42
		env.glow_strength = 0.9
		env.glow_bloom = 0.03
		env.glow_hdr_threshold = 1.05
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# renk düzenleme: canlı ama abartısız Akdeniz renkleri, biraz daha belirgin kontrast
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.0
	env.adjustment_contrast = 1.1
	env.adjustment_brightness = 0.99
	we.environment = env
	parent.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = sun_dir
	sun.light_color = Color(1.0, 0.93, 0.8).lerp(Color.WHITE, 1.0 - warm)
	sun.light_energy = 1.3
	sun.shadow_enabled = Game.quality() >= 1
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.2
	sun.directional_shadow_max_distance = 70.0 if Game.quality() >= 2 else 55.0
	sun.directional_shadow_blend_splits = Game.quality() >= 2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if Game.quality() == 0 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	parent.add_child(sun)
	var e := {"env": env, "sun": sun, "sky": sm}
	apply_time(e, 12.0)
	return e

## Saate göre güneş/ay konumu, ışık, gök renkleri, bulut ve yıldızlar. Gündüz oranını döndürür (0..1).
static func apply_time(e: Dictionary, h: float, day_n: int = 1) -> float:
	var sun: DirectionalLight3D = e["sun"]
	var env: Environment = e["env"]
	var sky: ShaderMaterial = e["sky"]
	h = fposmod(h, 24.0)
	# güneş 05:30'da doğar, 19:30'da batar; gece ay karşı tarafta
	var a: float
	if h >= 5.5 and h <= 19.5:
		a = (h - 5.5) / 14.0 * PI
	else:
		var hn: float = h - 19.5 if h > 19.5 else h + 4.5
		a = PI + hn / 10.0 * PI
	var sv := Vector3(cos(a), sin(a) * 0.92, 0.38).normalized()
	var mv := Vector3(-cos(a), -sin(a) * 0.92, 0.22).normalized()
	var day := smoothstep(-0.06, 0.22, sv.y)
	var dusk := clampf(1.0 - absf(sv.y - 0.05) * 7.0, 0.0, 1.0)
	var night := 1.0 - smoothstep(-0.2, 0.02, sv.y)
	var moon_up := smoothstep(-0.05, 0.15, mv.y)
	var phase := fposmod(0.42 + day_n * 0.034, 1.0)
	var full := 1.0 - absf(phase - 0.5) * 2.0
	# ışık: gündüz güneş, gece ay
	if sv.y > -0.03:
		sun.basis = Basis.looking_at(-sv, Vector3.UP)
		sun.light_energy = 1.32 * smoothstep(-0.03, 0.2, sv.y)
		sun.light_color = Color(1.0, 0.93, 0.8).lerp(Color(1.0, 0.55, 0.3), dusk)
	else:
		sun.basis = Basis.looking_at(-mv, Vector3.UP)
		sun.light_energy = 0.34 * moon_up * (0.45 + 0.55 * full)
		sun.light_color = Color(0.62, 0.72, 1.0)
	# gök renkleri
	var top := Color(0.035, 0.05, 0.12).lerp(Color(0.22, 0.45, 0.78), day)
	var hor := Color(0.1, 0.13, 0.24).lerp(Color(0.8, 0.78, 0.7), day)
	top = top.lerp(Color(0.25, 0.3, 0.55), dusk * 0.5)
	hor = hor.lerp(Color(0.98, 0.55, 0.32), dusk * 0.8)
	sky.set_shader_parameter("top_color", top)
	sky.set_shader_parameter("horizon_color", hor)
	sky.set_shader_parameter("ground_color", hor.darkened(0.35))
	sky.set_shader_parameter("sun_dir", sv)
	sky.set_shader_parameter("sun_color", Color(1.0, 0.92, 0.75).lerp(Color(1.0, 0.5, 0.25), dusk))
	sky.set_shader_parameter("sun_vis", smoothstep(-0.04, 0.02, sv.y))
	sky.set_shader_parameter("moon_dir", mv)
	sky.set_shader_parameter("moon_vis", moon_up * (0.35 + 0.65 * night))
	sky.set_shader_parameter("moon_phase", phase)
	sky.set_shader_parameter("night", night)
	sky.set_shader_parameter("star_rot", h / 24.0 * TAU)
	# bulutluluk güne göre değişir (Ege yazı: çoğunlukla açık)
	var cov := 0.22 + 0.4 * fposmod(sin(day_n * 12.9898) * 43758.5453, 1.0)
	sky.set_shader_parameter("cloud_cover", cov)
	var cc := Color(0.16, 0.18, 0.26).lerp(Color(1.0, 0.98, 0.95), day).lerp(Color(1.0, 0.68, 0.5), dusk * 0.7)
	sky.set_shader_parameter("cloud_color", cc)
	sky.set_shader_parameter("cloud_shade", Color(0.07, 0.08, 0.12).lerp(Color(0.62, 0.66, 0.74), day).lerp(Color(0.6, 0.38, 0.4), dusk * 0.5))
	# ortam ışığı: gece mavimsi ama okunur
	# gündüz gölgeler gökyüzünden mavimsi dolgu alır (güneşle sıcak/soğuk karşıtlığı)
	env.ambient_light_energy = lerpf(0.5, 0.42, day)
	env.ambient_light_color = Color(0.4, 0.48, 0.74).lerp(Color(0.62, 0.69, 0.82), day).lerp(Color(0.72, 0.6, 0.6), dusk * 0.4)
	env.fog_light_color = Color(0.1, 0.12, 0.2).lerp(Color(0.74, 0.79, 0.86), day).lerp(Color(0.92, 0.62, 0.46), dusk * 0.6)
	env.fog_sun_scatter = 0.18 * day + 0.25 * dusk
	env.tonemap_exposure = lerpf(1.15, 0.92, day)
	return day
