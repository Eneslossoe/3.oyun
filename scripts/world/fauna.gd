class_name Fauna
extends RefCounted
## Canlılar: gündüz kuş sürüleri (karga, kırlangıç, martı, güvercin), gece yarasalar, çiçekli
## çayırda kelebekler, gölet ve orman kıyısında ateşböcekleri. Her öbek tek bir MultiMesh (tek
## çizim çağrısı); uçuş yolları gölgelendiricide hesaplanır, işlemciye her karede yük bindirmez.

## [malzeme, "day" | "night" | "butterfly" | "firefly"]
static var _mats: Array = []
static var _mesh := {}

const BIRDS := {
	# renk, boy, çırpış/sn, süzülme, irtifa dalgası, zikzak, hız (m/sn), gece mi
	"crow": [Color(0.06, 0.06, 0.07), 0.9, 3.2, 0.6, 3.0, 0.0, 9.0, false],
	"swallow": [Color(0.06, 0.07, 0.11), 0.42, 7.0, 0.25, 4.0, 0.6, 12.0, false],
	"gull": [Color(0.88, 0.88, 0.86), 1.25, 2.2, 1.0, 5.0, 0.0, 8.0, false],
	"pigeon": [Color(0.42, 0.44, 0.48), 0.62, 4.6, 0.4, 2.0, 0.1, 10.0, false],
	"bat": [Color(0.09, 0.07, 0.06), 0.36, 9.0, 0.0, 1.2, 1.0, 6.0, true],
}

const WINGS := [
	Color(0.97, 0.97, 0.93), Color(0.97, 0.97, 0.93), Color(1.0, 0.82, 0.18), Color(0.95, 0.42, 0.06),
	Color(0.28, 0.42, 0.95), Color(0.5, 0.3, 0.16), Color(0.95, 0.55, 0.12),
]

## Bir sürü: `center` çevresinde, `height` irtifada, `radius` yarıçaplı daireler çizerek uçar.
static func flock(root: Node3D, kind: String, center: Vector3, count: int, radius: float, height: float, seed_v: int) -> MultiMeshInstance3D:
	var d: Array = BIRDS[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var xfs := []
	var cu := []
	var tight := kind == "crow" or kind == "pigeon"
	var base := rng.randf()
	var dir := -1.0 if rng.randf() < 0.5 else 1.0
	for i in count:
		xfs.append(Transform3D.IDENTITY)
		var r := radius * rng.randf_range(0.7, 1.3)
		var ph := fposmod(base + rng.randf() * 0.22, 1.0) if tight else rng.randf()
		var sgn := dir
		if kind == "swallow" and rng.randf() < 0.3:
			sgn = -dir
		var w := float(d[6]) / r * rng.randf_range(0.9, 1.1) * sgn
		var hv := height + rng.randf_range(-1.0, 1.0) * (1.5 if kind == "bat" else 4.0)
		cu.append(Color(ph, r, w, hv))
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/critter.gdshader")
	m.set_shader_parameter("mode", 0)
	m.set_shader_parameter("body_color", d[0])
	m.set_shader_parameter("size", d[1])
	m.set_shader_parameter("flap_hz", d[2])
	m.set_shader_parameter("glide", d[3])
	m.set_shader_parameter("wobble", d[4])
	m.set_shader_parameter("erratic", d[5])
	var mmi := Flora.multimesh(xfs, bird_mesh(), m, cu)
	mmi.name = "Flock_" + kind
	mmi.position = center
	var R := radius * 1.6 + 2.0
	mmi.custom_aabb = AABB(Vector3(-R, height - 12.0, -R), Vector3(R * 2.0, 24.0, R * 2.0))
	root.add_child(mmi)
	_mats.append([m, "night" if bool(d[7]) else "day"])
	return mmi

## Kelebek öbekleri: her merkezin çevresinde `per` kelebek, çiçeklerin üstünde sekerek uçar.
static func butterflies(root: Node3D, centers: Array, per: int, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/critter.gdshader")
	m.set_shader_parameter("mode", 1)
	m.set_shader_parameter("size", 1.5)
	m.set_shader_parameter("flap_hz", 6.5)
	m.set_shader_parameter("wobble", 2.4)
	_mats.append([m, "butterfly"])
	for c: Vector3 in centers:
		var xfs := []
		var cu := []
		# öbekte çoğunlukla aynı tür (aynı renk), arada başkaları
		var main: Color = WINGS[rng.randi() % WINGS.size()]
		for i in per:
			var a := rng.randf() * TAU
			var rr := sqrt(rng.randf()) * 5.0
			xfs.append(Transform3D(Basis(), Vector3(cos(a) * rr, 0.0, sin(a) * rr)))
			var col: Color = main if rng.randf() < 0.65 else WINGS[rng.randi() % WINGS.size()]
			cu.append(Color(rng.randf(), col.r, col.g, col.b))
		var mmi := Flora.multimesh(xfs, butterfly_mesh(), m, cu)
		mmi.name = "Butterflies"
		mmi.position = c
		mmi.custom_aabb = AABB(Vector3(-9, -0.5, -9), Vector3(18, 3.0, 18))
		mmi.visibility_range_end = 38.0
		root.add_child(mmi)

## Ateşböcekleri: `center` çevresinde `spread` yarıçapında, yalnız geceleri.
static func fireflies(root: Node3D, center: Vector3, count: int, spread: float, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var xfs := []
	var cu := []
	for i in count:
		var a := rng.randf() * TAU
		var rr := sqrt(rng.randf()) * spread
		xfs.append(Transform3D(Basis(), Vector3(cos(a) * rr, 0.0, sin(a) * rr)))
		cu.append(Color(rng.randf(), rng.randf(), 0.0, 0.0))
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/firefly.gdshader")
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mmi := Flora.multimesh(xfs, q, m, cu)
	mmi.name = "Fireflies"
	mmi.position = center
	var R := spread + 4.0
	mmi.custom_aabb = AABB(Vector3(-R, -0.5, -R), Vector3(R * 2.0, 3.0, R * 2.0))
	mmi.visibility_range_end = 80.0
	root.add_child(mmi)
	_mats.append([m, "firefly"])

## Gün ışığına göre kim ortada: gündüz kuşları ve kelebekler, gece yarasalar ve ateşböcekleri.
static func set_daylight(day: float) -> void:
	for e in _mats:
		var m: ShaderMaterial = e[0]
		if not is_instance_valid(m):
			continue
		match String(e[1]):
			"day":
				m.set_shader_parameter("shown", 1.0 if day > 0.3 else 0.0)
			"night":
				m.set_shader_parameter("shown", 1.0 if day < 0.25 else 0.0)
			"butterfly":
				m.set_shader_parameter("shown", 1.0 if day > 0.55 else 0.0)
			"firefly":
				m.set_shader_parameter("night", 1.0 - smoothstep(0.05, 0.3, day))

static func clear() -> void:
	_mats.clear()

# ------------------------------------------------------------------ örgüler
## Kuş: ileri +Z, kanat açıklığı 1 m (boy 1). UV.x = kanat ucuna uzaklık (0 gövde, 1 uç).
static func bird_mesh() -> ArrayMesh:
	if _mesh.has("bird"):
		return _mesh["bird"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := [
		# gövde
		[Vector3(0, 0, 0.22), Vector3(0.035, 0, 0.02), Vector3(0, 0, -0.16)],
		[Vector3(0, 0, 0.22), Vector3(0, 0, -0.16), Vector3(-0.035, 0, 0.02)],
		# kuyruk
		[Vector3(0, 0, -0.12), Vector3(-0.06, 0, -0.3), Vector3(0.06, 0, -0.3)],
	]
	for sx in [-1.0, 1.0]:
		var rf := Vector3(0.03 * sx, 0, 0.07)
		var rb := Vector3(0.03 * sx, 0, -0.06)
		var mf := Vector3(0.25 * sx, 0, 0.07)
		var mb := Vector3(0.25 * sx, 0, -0.07)
		var tip := Vector3(0.5 * sx, 0, -0.12)
		tris.append([rf, mf, rb])
		tris.append([rb, mf, mb])
		tris.append([mf, tip, mb])
	for t in tris:
		for v: Vector3 in t:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(absf(v.x) / 0.5, 0.0))
			st.add_vertex(v)
	var m := st.commit()
	_mesh["bird"] = m
	return m

## Kelebek: ön ve arka kanat çiftleri, ince gövde; kanat açıklığı ~9 cm (boy 1).
static func butterfly_mesh() -> ArrayMesh:
	if _mesh.has("butterfly"):
		return _mesh["butterfly"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quads := [
		[Vector3(0.002, 0, -0.026), Vector3(0.002, 0, 0.012), Vector3(-0.002, 0, 0.012), Vector3(-0.002, 0, -0.026)],
	]
	for sx in [-1.0, 1.0]:
		quads.append([Vector3(0.003 * sx, 0, 0.008), Vector3(0.042 * sx, 0, 0.022), Vector3(0.038 * sx, 0, -0.006), Vector3(0.003 * sx, 0, -0.002)])
		quads.append([Vector3(0.003 * sx, 0, -0.002), Vector3(0.033 * sx, 0, -0.008), Vector3(0.024 * sx, 0, -0.031), Vector3(0.003 * sx, 0, -0.022)])
	for q in quads:
		for k in [0, 1, 2, 0, 2, 3]:
			var v: Vector3 = q[k]
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(absf(v.x) / 0.042, 0.0))
			st.add_vertex(v)
	var m := st.commit()
	_mesh["butterfly"] = m
	return m
