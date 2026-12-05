class_name Flora
extends RefCounted
## Doğa yapı taşları: ağaç toplulukları (uzakta çapraz düzlem, yakında 3B), rüzgârda salınan çimen
## öbekleri ve kır çiçekleri, taşlar, sazlı ve nilüferli gölet. Hepsi bölgelere ayrılmış MultiMesh:
## telefonda az çizim çağrısı; uzaktaki bölgeler hiç çizilmez.

const CHUNK := 20.0
static var _mesh := {}
static var _mat := {}
static var _water: Array[ShaderMaterial] = []

# ------------------------------------------------------------------ yardımcılar
static func multimesh(xfs: Array, mesh: Mesh, m: Material, custom: Array = []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = not custom.is_empty()
	# Uyumluluk çiziminde (GLES3) örnek rengi ile özel veri aynı pakette gider: yalnız özel veri
	# açıkken örnek rengi 0 okunur ve COLOR kapkara olur. Beyaz örnek rengi bunu önler.
	mm.use_colors = mm.use_custom_data
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		if not custom.is_empty():
			mm.set_instance_custom_data(i, custom[i])
			mm.set_instance_color(i, Color.WHITE)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	if m:
		mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi

## Poisson diski: `rect` içinde birbirine en az `min_d` uzak noktalar (accept(p) -> bool süzgeci).
static func poisson(rect: Rect2, min_d: float, rng: RandomNumberGenerator, accept: Callable, tries_per := 6) -> PackedVector2Array:
	var cell := min_d / sqrt(2.0)
	var gw := int(ceil(rect.size.x / cell)) + 1
	var gh := int(ceil(rect.size.y / cell)) + 1
	var grid := PackedInt32Array()
	grid.resize(gw * gh)
	grid.fill(-1)
	var pts := PackedVector2Array()
	var n := int(rect.size.x * rect.size.y / (min_d * min_d) * tries_per)
	var d2 := min_d * min_d
	for i in n:
		var p := rect.position + Vector2(rng.randf() * rect.size.x, rng.randf() * rect.size.y)
		var gx := int((p.x - rect.position.x) / cell)
		var gy := int((p.y - rect.position.y) / cell)
		var ok := true
		for yy in range(maxi(gy - 2, 0), mini(gy + 3, gh)):
			for xx in range(maxi(gx - 2, 0), mini(gx + 3, gw)):
				var k := grid[yy * gw + xx]
				if k >= 0 and pts[k].distance_squared_to(p) < d2:
					ok = false
					break
			if not ok:
				break
		if not ok or not bool(accept.call(p)):
			continue
		grid[gy * gw + gx] = pts.size()
		pts.append(p)
	return pts

static func _tree_xf(rng: RandomNumberGenerator, p: Vector3, s: float) -> Transform3D:
	var sc := s * rng.randf_range(0.82, 1.2)
	var tilt := Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.05))
	return Transform3D(tilt * Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), p)

# ------------------------------------------------------------------ ağaçlar
## Ağaç örnekleri: uzakta çapraz düzlemler (tek MultiMesh), yakında (B.tree_lod()) 64 m'lik
## bölgelerde 3B ağaçlar. `collide(konum) -> bool` verilirse o ağaçlara gövde çarpışması eklenir.
static func add_trees(root: Node3D, kind: String, xfs: Array, collide: Callable = Callable()) -> void:
	if xfs.is_empty():
		return
	var hq := Game.quality() >= 1
	var far := multimesh(xfs, B.tree_mesh(kind), B.tree_mat(kind, B.tree_lod() if hq else 0.0))
	far.name = "Trees_" + kind
	root.add_child(far)
	if hq:
		var chunks := {}
		for x in xfs:
			var xf: Transform3D = x
			var key := Vector2i(floori(xf.origin.x / 64.0), floori(xf.origin.z / 64.0))
			if not chunks.has(key):
				chunks[key] = []
			(chunks[key] as Array).append(xf)
		for key: Vector2i in chunks:
			var c := Vector3((key.x + 0.5) * 64.0, 0.0, (key.y + 0.5) * 64.0)
			var rel := []
			for x in chunks[key]:
				var xf: Transform3D = x
				rel.append(Transform3D(xf.basis, xf.origin - c))
			var near := multimesh(rel, B.tree3d_mesh(kind), null)
			near.name = "Trees3D_" + kind
			near.position = c
			near.visibility_range_end = B.tree_lod() + 48.0
			near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			root.add_child(near)
	if not collide.is_valid():
		return
	var r: float = B.TREES[kind][6]
	if r <= 0.0:
		return
	var sb := StaticBody3D.new()
	sb.name = "Trunks_" + kind
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = 3.0
	for x in xfs:
		var xf: Transform3D = x
		if not bool(collide.call(xf.origin)):
			continue
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = xf.origin + Vector3(0, 1.5, 0)
		sb.add_child(cs)
	root.add_child(sb)

# ------------------------------------------------------------------ çimen, çiçek, taş
static func _bv(st: SurfaceTool, p: Vector3, t: float, u: float, c: Color, a: float = 0.0) -> void:
	st.set_normal(Vector3.UP)
	st.set_color(Color(c.r, c.g, c.b, a))
	st.set_uv(Vector2(u, t))
	st.add_vertex(p)

## Tek bir ince yaprak/sap şeridi (dipten uca daralan, kıvrık).
static func _blade(st: SurfaceTool, root: Vector3, h: float, lean: Vector3, side: Vector3, cb: Color, ct: Color, shade: float, u: float, segs: int = 3, taper: float = 0.9) -> void:
	var rows := []
	for i in segs + 1:
		var t := float(i) / segs
		var c := root + Vector3(0, h * t, 0) + lean * t * t
		var ww := 1.0 - t * taper
		rows.append([c - side * ww, c + side * ww, t])
	for i in segs:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		var ca: Color = cb.lerp(ct, a[2]) * shade
		var cbb: Color = cb.lerp(ct, b[2]) * shade
		_bv(st, a[0], a[2], u, ca)
		_bv(st, b[0], b[2], u, cbb)
		_bv(st, b[1], b[2], u, cbb)
		_bv(st, a[0], a[2], u, ca)
		_bv(st, b[1], b[2], u, cbb)
		_bv(st, a[1], a[2], u, ca)

## Çimen öbeği: "dry" (yazın sararmış), "green" (su kenarı, gölge), "reed" (kamış/saz).
static func grass_mesh(kind: String) -> ArrayMesh:
	if _mesh.has(kind):
		return _mesh[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind) + 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_bl := 22
	var h0 := 0.22
	var h1 := 0.56
	var w := 0.03
	var spread := 0.24
	var segs := 2
	var cb := Color(0.5, 0.42, 0.24)
	var ct := Color(0.93, 0.82, 0.52)
	match kind:
		"green":
			cb = Color(0.16, 0.23, 0.08)
			ct = Color(0.44, 0.52, 0.22)
		"reed":
			n_bl = 14
			h0 = 1.0
			h1 = 1.9
			w = 0.022
			spread = 0.24
			segs = 3
			cb = Color(0.22, 0.3, 0.11)
			ct = Color(0.58, 0.62, 0.32)
	for b in n_bl:
		var a := rng.randf() * TAU
		var r0 := sqrt(rng.randf()) * spread
		var root := Vector3(cos(a) * r0, -0.03, sin(a) * r0)
		var h := rng.randf_range(h0, h1)
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.12, 0.38) * h
		var face := rng.randf() * TAU
		var side := Vector3(cos(face), 0, sin(face)) * w * rng.randf_range(0.8, 1.25)
		_blade(st, root, h, lean, side, cb, ct, rng.randf_range(0.82, 1.12), rng.randf(), segs)
		if kind == "reed" and b % 4 == 0:
			# kamış başağı: uçta koyu kahve, kalınca bir püskül
			var tip := root + Vector3(0, h, 0) + lean
			var hs := Vector3(0.022, 0, 0)
			var hz := Vector3(0, 0, 0.022)
			var br := Color(0.3, 0.18, 0.09)
			for sd in [hs, hz]:
				_bv(st, tip - sd, 1.0, 0.5, br)
				_bv(st, tip - sd + Vector3(0, 0.2, 0), 1.0, 0.5, br)
				_bv(st, tip + sd + Vector3(0, 0.2, 0), 1.0, 0.5, br)
				_bv(st, tip - sd, 1.0, 0.5, br)
				_bv(st, tip + sd + Vector3(0, 0.2, 0), 1.0, 0.5, br)
				_bv(st, tip + sd, 1.0, 0.5, br)
	var m := st.commit()
	_mesh[kind] = m
	return m

## Kır çiçeği öbeği: "cup" (gelincik gibi kadeh), "ray" (papatya gibi ışınsal), "spike" (lavanta
## başağı). Taç yaprakları köşe alfası 1: rengini örnek özel verisinden alır.
static func flower_mesh(kind: String) -> ArrayMesh:
	var key := "flower_" + kind
	if _mesh.has(key):
		return _mesh[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stem_b := Color(0.16, 0.24, 0.08)
	var stem_t := Color(0.32, 0.45, 0.16)
	# dipte birkaç yeşil yaprak
	for i in 6:
		var a := rng.randf() * TAU
		var root := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.1) + Vector3(0, -0.02, 0)
		var face := rng.randf() * TAU
		_blade(st, root, rng.randf_range(0.1, 0.2), Vector3(cos(a), 0, sin(a)) * 0.07, Vector3(cos(face), 0, sin(face)) * 0.018, stem_b, stem_t, 1.0, rng.randf(), 2)
	var n_fl := rng.randi_range(4, 6)
	for f in n_fl:
		var a := rng.randf() * TAU
		var root := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.17)
		var h := rng.randf_range(0.26, 0.48) if kind != "spike" else rng.randf_range(0.3, 0.55)
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.02, 0.08)
		var face := rng.randf() * TAU
		_blade(st, root, h, lean, Vector3(cos(face), 0, sin(face)) * 0.006, stem_b, stem_t, 1.0, rng.randf(), 3, 0.3)
		var top := root + Vector3(0, h, 0) + lean
		var white := Color(0.95, 0.95, 0.93)
		match kind:
			"cup":
				var np := 4
				var r := rng.randf_range(0.035, 0.05)
				for k in np:
					var az := TAU * k / np + rng.randf() * 0.3
					var d := Vector3(cos(az), 0, sin(az))
					var s := Vector3(-d.z, 0, d.x)
					var tip := top + d * r + Vector3(0, r * 0.75, 0)
					_bv(st, top, 1.0, 0.5, white, 1.0)
					_bv(st, tip + s * r * 0.55, 1.0, 0.5, white, 1.0)
					_bv(st, tip - s * r * 0.55, 1.0, 0.5, white, 1.0)
				var dk := Color(0.07, 0.06, 0.05)
				for k in 3:
					var az := TAU * k / 3.0
					_bv(st, top + Vector3(0, 0.02, 0), 1.0, 0.5, dk)
					_bv(st, top + Vector3(cos(az), 0, sin(az)) * 0.012, 1.0, 0.5, dk)
					_bv(st, top + Vector3(cos(az + 2.1), 0, sin(az + 2.1)) * 0.012, 1.0, 0.5, dk)
			"ray":
				var np := 11
				var r := rng.randf_range(0.028, 0.04)
				for k in np:
					var az := TAU * k / np
					var d := Vector3(cos(az), 0.18, sin(az)).normalized()
					var s := Vector3(-d.z, 0, d.x)
					_bv(st, top + s * 0.005, 1.0, 0.5, white, 1.0)
					_bv(st, top + d * r + s * 0.004, 1.0, 0.5, white, 1.0)
					_bv(st, top + d * r - s * 0.004, 1.0, 0.5, white, 1.0)
					_bv(st, top + s * 0.005, 1.0, 0.5, white, 1.0)
					_bv(st, top + d * r - s * 0.004, 1.0, 0.5, white, 1.0)
					_bv(st, top - s * 0.005, 1.0, 0.5, white, 1.0)
				var ye := Color(0.95, 0.72, 0.1)
				for k in 6:
					var az := TAU * k / 6.0
					_bv(st, top + Vector3(0, 0.008, 0), 1.0, 0.5, ye)
					_bv(st, top + Vector3(cos(az), 0.3, sin(az)) * 0.011, 1.0, 0.5, ye)
					_bv(st, top + Vector3(cos(az + TAU / 6.0), 0.3, sin(az + TAU / 6.0)) * 0.011, 1.0, 0.5, ye)
			_:
				# başak: üst üste küçük eşkenar dörtgenler
				for k in 6:
					var y := -0.11 + k * 0.022
					var c := top + Vector3(0, y, 0)
					var az := rng.randf() * TAU
					var d := Vector3(cos(az), 0, sin(az)) * 0.012
					_bv(st, c - Vector3(0, 0.014, 0), 1.0, 0.5, white, 1.0)
					_bv(st, c + d, 1.0, 0.5, white, 1.0)
					_bv(st, c + Vector3(0, 0.014, 0), 1.0, 0.5, white, 1.0)
					_bv(st, c - Vector3(0, 0.014, 0), 1.0, 0.5, white, 1.0)
					_bv(st, c + Vector3(0, 0.014, 0), 1.0, 0.5, white, 1.0)
					_bv(st, c - d, 1.0, 0.5, white, 1.0)
	var m := st.commit()
	_mesh[key] = m
	return m

## Alçak, gömülü kaya: gürültüyle bozulmuş küre, düz taban.
static func rock_mesh(i: int) -> ArrayMesh:
	var key := "rock_%d" % i
	if _mesh.has(key):
		return _mesh[key]
	var sm := SphereMesh.new()
	sm.radial_segments = 9
	sm.rings = 5
	sm.radius = 0.5
	sm.height = 1.0
	var arr := sm.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var fn := FastNoiseLite.new()
	fn.seed = 31 + i * 17
	fn.frequency = 1.3
	for k in v.size():
		var d := v[k].normalized()
		var r := 0.5 * (0.78 + 0.45 * fn.get_noise_3dv(d * 1.0))
		var p := d * r
		p.y *= 0.62
		if p.y < -0.04:
			p.y = -0.04 + (p.y + 0.04) * 0.15
		v[k] = p
	arr[Mesh.ARRAY_VERTEX] = v
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	st.generate_normals()
	var m := st.commit()
	_mesh[key] = m
	return m

static func _grass_mat(far: float, petals: bool) -> ShaderMaterial:
	var key := "g|%s|%s" % [far, petals]
	if _mat.has(key):
		return _mat[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/grass.gdshader")
	m.set_shader_parameter("fade_far", far)
	m.set_shader_parameter("petals", petals)
	m.set_shader_parameter("sway", 0.05 if petals else 0.08)
	_mat[key] = m
	return m

static func rock_mat() -> StandardMaterial3D:
	if _mat.has("rock"):
		return _mat["rock"]
	var m: StandardMaterial3D = B.mat("rock", 0.55, Color(0.86, 0.83, 0.77)).duplicate()
	_mat["rock"] = m
	return m

## Zemin örtüsü saçar. `density(x, z) -> Vector4(çimen, çiçek, taş, yeşillik)`, her biri 0..1.
## Kalite 0: çimen yok, seyrek çiçek; 2: sık çimen, daha uzak görüş.
static func cover(root: Node3D, area: Rect2, density: Callable, seed_v: int = 17) -> void:
	var q := clampi(Game.quality(), 0, 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var grass_d: float = [0.0, 0.42, 0.7][q]
	var flower_d: float = [0.06, 0.22, 0.32][q]
	var rock_d := 0.014
	var grass_far: float = [1.0, 30.0, 46.0][q]
	var flower_far: float = [32.0, 42.0, 58.0][q]
	var buckets := {} # "tür|bx|bz" -> [xfs, custom]
	var tn := FastNoiseLite.new()
	tn.seed = seed_v + 3
	tn.frequency = 0.035
	# çimen
	if grass_d > 0.0:
		var step := 1.0 / sqrt(grass_d)
		var y := area.position.y
		while y < area.end.y:
			var x := area.position.x
			while x < area.end.x:
				var p := Vector2(x + rng.randf() * step, y + rng.randf() * step)
				var dv: Vector4 = density.call(p.x, p.y)
				if dv.x > 0.0 and rng.randf() < dv.x:
					var green := rng.randf() < dv.w
					var sc := rng.randf_range(0.7, 1.3) * (1.15 if green else 1.0)
					var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.2), sc)), Vector3(p.x, 0.0, p.y))
					var tnv := tn.get_noise_2d(p.x, p.y)
					var tint := Color(1, 1, 1).lerp(Color(0.86, 1.02, 0.78), clampf(tnv + 0.3, 0.0, 1.0)) * rng.randf_range(0.85, 1.12)
					_bucket(buckets, "green" if green else "dry", p, xf, tint)
				x += step
			y += step
	# çiçekler: türler lekeler halinde (aynı yerde aynı tür)
	var fstep := 1.0 / sqrt(flower_d)
	var fy := area.position.y
	while fy < area.end.y:
		var fx := area.position.x
		while fx < area.end.x:
			var p := Vector2(fx + rng.randf() * fstep, fy + rng.randf() * fstep)
			var dv: Vector4 = density.call(p.x, p.y)
			if dv.y > 0.0 and rng.randf() < dv.y:
				var tnv := tn.get_noise_2d(p.x * 1.7 + 40.0, p.y * 1.7)
				var kind := "cup" if tnv > 0.12 else ("ray" if tnv > -0.25 else "spike")
				var col := Color(0.86, 0.09, 0.06)
				match kind:
					"cup":
						col = Color(0.88, 0.08, 0.05) if rng.randf() < 0.85 else Color(1.0, 0.8, 0.12)
					"ray":
						col = Color(1.0, 1.0, 0.96) if rng.randf() < 0.75 else Color(1.0, 0.86, 0.2)
					_:
						col = Color(0.56, 0.38, 0.8) if rng.randf() < 0.8 else Color(0.9, 0.5, 0.75)
				var sc := rng.randf_range(0.85, 1.2)
				var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(p.x, 0.0, p.y))
				_bucket(buckets, "f_" + kind, p, xf, col * rng.randf_range(0.9, 1.08))
			fx += fstep
		fy += fstep
	# taşlar
	var rstep := 1.0 / sqrt(rock_d)
	var ry := area.position.y
	while ry < area.end.y:
		var rx := area.position.x
		while rx < area.end.x:
			var p := Vector2(rx + rng.randf() * rstep, ry + rng.randf() * rstep)
			var dv: Vector4 = density.call(p.x, p.y)
			if dv.z > 0.0 and rng.randf() < dv.z:
				var s := rng.randf_range(0.25, 0.9) * (2.2 if rng.randf() < 0.08 else 1.0)
				var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * rng.randf_range(0.8, 1.4), s, s * rng.randf_range(0.8, 1.3))), Vector3(p.x, 0.0, p.y))
				_bucket(buckets, "rock_%d" % rng.randi_range(0, 2), p, xf, Color(1, 1, 1))
			rx += rstep
		ry += rstep
	_emit(root, buckets, grass_far, flower_far)

static func _bucket(b: Dictionary, kind: String, p: Vector2, xf: Transform3D, c: Color) -> void:
	var key := "%s|%d|%d" % [kind, floori(p.x / CHUNK), floori(p.y / CHUNK)]
	if not b.has(key):
		b[key] = [[], []]
	b[key][0].append(xf)
	b[key][1].append(c)

static func _emit(root: Node3D, buckets: Dictionary, grass_far: float, flower_far: float) -> void:
	for key: String in buckets:
		var parts := key.split("|")
		var kind := parts[0]
		var c := Vector3((int(parts[1]) + 0.5) * CHUNK, 0.0, (int(parts[2]) + 0.5) * CHUNK)
		var xfs: Array = buckets[key][0]
		var rel := []
		for x in xfs:
			var xf: Transform3D = x
			rel.append(Transform3D(xf.basis, xf.origin - c))
		var mmi: MultiMeshInstance3D
		if kind.begins_with("rock_"):
			mmi = multimesh(rel, rock_mesh(int(kind.substr(5))), rock_mat())
			mmi.visibility_range_end = 95.0
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Game.quality() >= 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif kind.begins_with("f_"):
			mmi = multimesh(rel, flower_mesh(kind.substr(2)), _grass_mat(flower_far, true), buckets[key][1])
			mmi.visibility_range_end = flower_far + 4.0
		else:
			var gf := grass_far * (2.2 if kind == "reed" else 1.0)
			mmi = multimesh(rel, grass_mesh(kind), _grass_mat(gf, false), buckets[key][1])
			mmi.visibility_range_end = gf + 4.0
		mmi.name = "Cover_" + kind
		mmi.position = c
		root.add_child(mmi)

# ------------------------------------------------------------------ gölet
## Sazlı, nilüferli gölet: düzensiz kıyılı su yüzeyi, ıslak çamur halkası, kıyıda sazlar ve taşlar.
## Sığdır: içinden yürünebilir (ayak sesi suya dönüşür: Flora.in_water).
static var ponds: Array = [] # [merkez, yarıçap]

static func pond(root: Node3D, c: Vector2, r: float, seed_v: int = 5) -> Node3D:
	var node := Node3D.new()
	node.name = "Pond"
	node.position = Vector3(c.x, 0.0, c.y)
	root.add_child(node)
	ponds.append([c, r])
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var fn := FastNoiseLite.new()
	fn.seed = seed_v
	fn.frequency = 0.9
	var n := 48
	var radii := PackedFloat32Array()
	for i in n:
		var a := TAU * i / n
		radii.append(r * (0.86 + 0.28 * (fn.get_noise_2d(cos(a) * 1.2, sin(a) * 1.2) * 0.5 + 0.5)))
	# su yüzeyi: merkez, iç halka (0.7) ve kıyı (1.0); UV.x = kıyıya uzaklık oranı
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var r0 := radii[i]
		var r1 := radii[(i + 1) % n]
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var ring := [[Vector3.ZERO, 0.0], [d0 * r0 * 0.7, 0.7], [d1 * r1 * 0.7, 0.7], [d0 * r0 * 1.02, 1.0], [d1 * r1 * 1.02, 1.0]]
		for tri in [[0, 1, 2], [1, 4, 2], [1, 3, 4]]: # yukarıdan bakınca saat yönü (ön yüz)
			for k in tri:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(ring[k][1], 0))
				st.add_vertex(ring[k][0])
	var water := MeshInstance3D.new()
	water.mesh = st.commit()
	water.position.y = 0.045
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wm := ShaderMaterial.new()
	wm.shader = load("res://assets/shaders/water.gdshader")
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.as_normal_map = true
	nt.bump_strength = 6.0
	var wn := FastNoiseLite.new()
	wn.frequency = 0.035
	wn.fractal_octaves = 3
	nt.noise = wn
	wm.set_shader_parameter("nmap", nt)
	water.material_override = wm
	_water.append(wm)
	node.add_child(water)
	# ıslak çamur halkası (kıyıdan dışa doğru solar)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var pts := [d0 * radii[i] * 0.6, d1 * radii[(i + 1) % n] * 0.6, d0 * (radii[i] + 2.6), d1 * (radii[(i + 1) % n] + 2.6)]
		var al := [1.0, 1.0, 0.0, 0.0]
		for k in [0, 3, 1, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_color(Color(1, 1, 1, al[k]))
			st.add_vertex(pts[k])
	var mud := MeshInstance3D.new()
	mud.mesh = st.commit()
	mud.position.y = 0.018
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.2, 0.15, 0.09)
	mm.vertex_color_use_as_albedo = true
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.roughness = 0.4
	mm.metallic_specular = 0.45
	mm.albedo_texture = B.tex("dirt")
	mm.uv1_triplanar = true
	mm.uv1_world_triplanar = true
	mm.uv1_scale = Vector3.ONE * 0.3
	mud.material_override = mm
	mud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mud)
	# sazlar: kıyı boyunca öbek öbek; nilüferler: suyun iç kısmında
	var reeds := []
	var rt := []
	for i in int(r * 9.0):
		var a := rng.randf() * TAU
		var k := int(a / TAU * n) % n
		var rr := radii[k] * rng.randf_range(0.82, 1.12)
		if fn.get_noise_2d(cos(a) * 3.0, sin(a) * 3.0) < -0.15:
			continue # sazsız açıklıklar (suya inilen yerler)
		var p := Vector3(cos(a) * rr, 0.0, sin(a) * rr)
		var sc := rng.randf_range(0.75, 1.25)
		reeds.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.8, 1.2), sc)), p))
		rt.append(Color(1, 1, 1) * rng.randf_range(0.85, 1.1))
	if not reeds.is_empty():
		var rm := multimesh(reeds, grass_mesh("reed"), _grass_mat(90.0, false), rt)
		rm.name = "Reeds"
		node.add_child(rm)
	var pads := []
	for i in int(r * 1.6):
		var a := rng.randf() * TAU
		var rr := sqrt(rng.randf()) * r * 0.6
		pads.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.3)), Vector3(cos(a) * rr, 0.06, sin(a) * rr)))
	if not pads.is_empty():
		var pm := CylinderMesh.new()
		pm.top_radius = 0.22
		pm.bottom_radius = 0.22
		pm.height = 0.01
		pm.radial_segments = 10
		pm.rings = 1
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.17, 0.32, 0.1)
		pmat.roughness = 0.45
		var pmi := multimesh(pads, pm, pmat)
		pmi.name = "LilyPads"
		node.add_child(pmi)
	var rocks := []
	for i in int(r * 1.2):
		var a := rng.randf() * TAU
		var k := int(a / TAU * n) % n
		var rr := radii[k] * rng.randf_range(0.95, 1.25)
		var s := rng.randf_range(0.4, 1.1)
		rocks.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.8, s)), Vector3(cos(a) * rr, 0.0, sin(a) * rr)))
	if not rocks.is_empty():
		var rk := multimesh(rocks, rock_mesh(1), rock_mat())
		rk.name = "ShoreRocks"
		node.add_child(rk)
	return node

static func in_water(p: Vector3) -> bool:
	for pd in ponds:
		var c: Vector2 = pd[0]
		if Vector2(p.x, p.z).distance_to(c) < float(pd[1]) * 0.85:
			return true
	return false

## Günün saatine göre su yansıma rengi (world_base ışık güncellemesinden).
static func set_daylight(day: float) -> void:
	for m in _water:
		if is_instance_valid(m):
			m.set_shader_parameter("day", day)

static func clear() -> void:
	ponds.clear()
	_water.clear()
