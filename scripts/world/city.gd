class_name City
extends RefCounted
## Efes şehri (MS 155): tepeler, insula evleri (sıvalı duvar, kiremit çatı, pencere/kapı/dükkân),
## sütunlu caddeler, tepeye oyulmuş Büyük Tiyatro, Lysimakhos surları ve kuleler, kemerli su yolu,
## çiftlikler ve zeytinlikler. Her malzeme tek bir birleşik ağdır; ağaçlar ve sütunlar MultiMesh'tir
## (mobilde birkaç çizim çağrısı). Oynanış alanı düz kalır (yükseklik merkezde sıfır).

## Godot'da ön yüz saat yönündedir; üçgenler verilen normale göre kendiliğinden çevrilir.
const FRONT_CW := true
const WALL_COLORS := [Color(0.96, 0.93, 0.86), Color(0.94, 0.87, 0.73), Color(0.9, 0.79, 0.63),
	Color(0.9, 0.75, 0.64), Color(0.84, 0.82, 0.77), Color(0.97, 0.9, 0.8), Color(0.86, 0.7, 0.55)]
const ROOF_COLORS := [Color(0.78, 0.4, 0.27), Color(0.7, 0.34, 0.23), Color(0.84, 0.5, 0.34),
	Color(0.64, 0.32, 0.24), Color(0.75, 0.45, 0.33)]

static var _cache := {}

## Aynı sahneye yeniden girişte şehri yeniden kurma: ilk kurulumun kopyasını ver.
static func cached(key: String, builder: Callable) -> Node3D:
	if not _cache.has(key):
		_cache[key] = builder.call()
	return (_cache[key] as Node3D).duplicate()

## Çıkışta önbellekteki (ağaçta olmayan) şehir düğümlerini motor kapanmadan önce serbest bırak.
static func clear_cache() -> void:
	for v in _cache.values():
		if is_instance_valid(v):
			(v as Node).free()
	_cache.clear()
	_minfo.clear()

class Buf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()

var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var hills: Array = [] # [cx, cz, rx, rz, h, rot, cos, sin]
var flat_center := Vector2.ZERO
var flat_r := 90.0
var flat_fade := 70.0
var coast_x := -1.0e9
var carves: Array = [] # Callable(x, z, h) -> h
var flatten: Array = [] # [Rect2, kalan oran]
var keep_out: Array = [] # Rect2: buraya bina konmaz
var collide_center := Vector2.ZERO
var collide_r := -1.0
var max_drop := 7.0
var _b := {}
var _occ := {}
var _cols: Array = [] # [Transform3D, Vector3]
var _cyp: Array = []
var _oli: Array = []
var _bush: Array = []
var _colmn: Array = [] # [Vector3 taban, yükseklik]
var house_count := 0
## Arazi malzemesi (boşsa ortak B.terrain_mat): sahnenin düz zeminiyle aynı olmalı.
var terrain_material: Material = null
## Hazır (Meshy) modeller: id -> Array[Transform3D]; derlemede bölge bölge MultiMesh olur.
var _models := {}
## Yakın, düz parsellerdeki evlerin bu oranı hazır ev modeliyle kurulur.
var model_p := 0.0
## Modelin ön yüzünü yerel -Z'ye (sokağa) çeviren ek dönüş.
const MODEL_YAW := {"city_house": PI, "city_insula": PI, "celsus": PI, "city_gate": PI}
## Modelin dokusunu sahneye uydurmak için çarpan renk.
const MODEL_TINT := {"crag": Color(0.66, 0.64, 0.6), "rock_a": Color(0.9, 0.88, 0.84), "rock_b": Color(0.9, 0.88, 0.84)}
static var _minfo := {}

func _init(seed_v: int) -> void:
	rng.seed = seed_v
	noise.seed = seed_v
	noise.frequency = 0.006
	noise.fractal_octaves = 3

# ------------------------------------------------------------------ arazi
func add_hill(cx: float, cz: float, rx: float, rz: float, h: float, rot: float = 0.0) -> void:
	hills.append([cx, cz, rx, rz, h, rot, cos(rot), sin(rot)])

## Uzak dağ halkası (ufuk). `skip_from`..`skip_to` açı aralığı (radyan) boş kalır (deniz).
func add_mountain_ring(c: Vector2, r: float, count: int, skip_from: float = 0.0, skip_to: float = 0.0) -> void:
	for i in count:
		var a := TAU * float(i) / float(count) + rng.randf_range(-0.12, 0.12)
		var aw := fposmod(a, TAU)
		if skip_to > skip_from and aw > skip_from and aw < skip_to:
			continue
		var rr := r + rng.randf_range(-40.0, 60.0)
		add_hill(c.x + cos(a) * rr, c.y + sin(a) * rr, rng.randf_range(110, 180), rng.randf_range(90, 140), rng.randf_range(110, 230), rng.randf() * PI)

func height(x: float, z: float) -> float:
	var h := 0.0
	for hl in hills:
		var dx: float = x - float(hl[0])
		var dz: float = z - float(hl[1])
		var u: float = (dx * float(hl[6]) + dz * float(hl[7])) / float(hl[2])
		var w: float = (-dx * float(hl[7]) + dz * float(hl[6])) / float(hl[3])
		var q := u * u + w * w
		if q < 9.0:
			h += float(hl[4]) * exp(-q)
	h += (noise.get_noise_2d(x, z) + 0.35) * 6.0
	for f in flatten:
		var rc: Rect2 = f[0]
		var gx := maxf(maxf(rc.position.x - x, x - rc.end.x), 0.0)
		var gz := maxf(maxf(rc.position.y - z, z - rc.end.y), 0.0)
		var k := 1.0 - smoothstep(0.0, 40.0, sqrt(gx * gx + gz * gz))
		h = lerpf(h, h * float(f[1]), k)
	var d := Vector2(x, z).distance_to(flat_center)
	h *= smoothstep(flat_r, flat_r + flat_fade, d)
	if x < coast_x + 60.0:
		h = minf(h, (x - coast_x) * 0.1)
	for cv in carves:
		h = (cv as Callable).call(x, z, h)
	return h

## Arazi ağı: düz oynanış alanındaki hücreler atlanır (orada B.ground zemini var).
func build_terrain(size: float, cells: int, ground_half: float, m: Material) -> MeshInstance3D:
	var n := cells + 1
	var step := size / float(cells)
	var x0 := flat_center.x - size * 0.5
	var z0 := flat_center.y - size * 0.5
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	for j in n:
		for i in n:
			hs[j * n + i] = height(x0 + i * step, z0 + j * step)
	var nrm := PackedVector3Array()
	nrm.resize(n * n)
	for j in n:
		for i in n:
			var hl := hs[j * n + maxi(i - 1, 0)]
			var hr := hs[j * n + mini(i + 1, n - 1)]
			var hd := hs[maxi(j - 1, 0) * n + i]
			var hu := hs[mini(j + 1, n - 1) * n + i]
			nrm[j * n + i] = Vector3(hl - hr, 2.0 * step, hd - hu).normalized()
	var b := Buf.new()
	for j in cells:
		for i in cells:
			var ia := j * n + i
			var ib := j * n + i + 1
			var ic := (j + 1) * n + i + 1
			var id := (j + 1) * n + i
			var cx := x0 + (i + 0.5) * step
			var cz := z0 + (j + 0.5) * step
			var mx := maxf(maxf(absf(hs[ia]), absf(hs[ib])), maxf(absf(hs[ic]), absf(hs[id])))
			if mx < 0.03 and absf(cx) < ground_half - step and absf(cz) < ground_half - step:
				continue
			var pa := Vector3(x0 + i * step, hs[ia], z0 + j * step)
			var pb := Vector3(x0 + (i + 1) * step, hs[ib], z0 + j * step)
			var pc := Vector3(x0 + (i + 1) * step, hs[ic], z0 + (j + 1) * step)
			var pd := Vector3(x0 + i * step, hs[id], z0 + (j + 1) * step)
			_tri_smooth(b, pa, pb, pc, nrm[ia], nrm[ib], nrm[ic])
			_tri_smooth(b, pa, pc, pd, nrm[ia], nrm[ic], nrm[id])
	return _mesh_from(b, m, false)

func _terrain_color(p: Vector3, nr: Vector3) -> Color:
	# alçakta kuru altın çayır, yamaçlarda koyu maki, deniz kıyısında kum
	var slope := 1.0 - nr.y
	var hk := clampf(p.y / 60.0, 0.0, 1.0)
	var c := Color(0.95, 0.92, 0.8).lerp(Color(0.4, 0.48, 0.3), clampf(hk * 0.95 + slope * 1.8, 0.0, 0.95))
	if p.y < 0.6:
		c = c.lerp(Color(1.05, 0.98, 0.82), clampf((0.6 - p.y) * 0.8, 0.0, 1.0))
	var nz := noise.get_noise_2d(p.x * 3.0, p.z * 3.0)
	return c * (0.92 + nz * 0.12)

func _tri_smooth(b: Buf, a: Vector3, bb: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var fn := (bb - a).cross(c - a)
	if (fn.dot(Vector3.UP) > 0.0) == FRONT_CW:
		var t := bb
		bb = c
		c = t
		var tn := nb
		nb = nc
		nc = tn
	b.v.append(a)
	b.v.append(bb)
	b.v.append(c)
	b.n.append(na)
	b.n.append(nb)
	b.n.append(nc)
	b.c.append(_terrain_color(a, na))
	b.c.append(_terrain_color(bb, nb))
	b.c.append(_terrain_color(c, nc))

# ------------------------------------------------------------------ ilkel geometri
func _buf(k: String) -> Buf:
	if not _b.has(k):
		_b[k] = Buf.new()
	return _b[k]

func _tri(k: String, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
	var bf := _buf(k)
	if ((b - a).cross(c - a).dot(n) > 0.0) == FRONT_CW:
		var t := b
		b = c
		c = t
	bf.v.append(a)
	bf.v.append(b)
	bf.v.append(c)
	bf.n.append(n)
	bf.n.append(n)
	bf.n.append(n)
	bf.c.append(col)
	bf.c.append(col)
	bf.c.append(col)

func _quad(k: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	_tri(k, a, b, c, n, col)
	_tri(k, a, c, d, n, col)

## Yüz merkezi, normal ve iki yarı-kenar vektörüyle dörtgen.
func _quadc(k: String, fc: Vector3, n: Vector3, u: Vector3, v: Vector3, col: Color) -> void:
	_quad(k, fc - u - v, fc + u - v, fc + u + v, fc - u + v, n, col)

func box(k: String, center: Vector3, size: Vector3, yaw: float, col: Color, top: bool = true) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var hx := bs.x * size.x * 0.5
	var hz := bs.z * size.z * 0.5
	var hy := Vector3(0, size.y * 0.5, 0)
	_quadc(k, center + hx, bs.x, hz, hy, col)
	_quadc(k, center - hx, -bs.x, hz, hy, col)
	_quadc(k, center + hz, bs.z, hx, hy, col)
	_quadc(k, center - hz, -bs.z, hx, hy, col)
	if top:
		_quadc(k, center + hy, Vector3.UP, hx, hz, col)

const OCC := 8.0

func _in_keep_out(p: Vector2, r: float) -> bool:
	for kr in keep_out:
		if (kr as Rect2).grow(r).has_point(p):
			return true
	return false

func _occupied(p: Vector2, r: float) -> bool:
	if _in_keep_out(p, r):
		return true
	var key := Vector2i(floori(p.x / OCC), floori(p.y / OCC))
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			var lst: Array = _occ.get(Vector2i(key.x + dx, key.y + dz), [])
			for e in lst:
				if (e[0] as Vector2).distance_to(p) < r + float(e[1]):
					return true
	return false

func _mark(p: Vector2, r: float) -> void:
	var key := Vector2i(floori(p.x / OCC), floori(p.y / OCC))
	if not _occ.has(key):
		_occ[key] = []
	(_occ[key] as Array).append([p, r])

# ------------------------------------------------------------------ hazır modeller
## GLB'deki ilk ağın [mesh, malzeme, düğüm dönüşümü, AABB] bilgisi (bir kez okunur).
static func model_info(id: String) -> Array:
	if _minfo.has(id):
		return _minfo[id]
	var res: Array = []
	var path := "res://assets/models/props/%s.glb" % id
	if ResourceLoader.exists(path):
		var inst: Node = (load(path) as PackedScene).instantiate()
		var mis := inst.find_children("*", "MeshInstance3D", true, false)
		if not mis.is_empty():
			var mi: MeshInstance3D = mis[0]
			var xf := mi.transform
			var par := mi.get_parent()
			while par != null and par != inst:
				if par is Node3D:
					xf = (par as Node3D).transform * xf
				par = par.get_parent()
			var m: Material = mi.get_active_material(0)
			if MODEL_TINT.has(id) and m is BaseMaterial3D:
				m = m.duplicate()
				(m as BaseMaterial3D).albedo_color = MODEL_TINT[id]
			res = [mi.mesh, m, xf, xf * mi.mesh.get_aabb()]
		inst.free()
	_minfo[id] = res
	return res

## Hazır modeli yerleştir. `mode` "max": en büyük yatay boyut = size.x; "h": yükseklik = size.x;
## "fit": size (genişlik × derinlik) parseline sığar. `sink`: yüksekliğin bu oranı gömülür.
## `ground`: taban yüksekliği (verilmezse arazi). Döner: ölçeklenmiş boyut (model yoksa ZERO).
func add_model(id: String, p: Vector2, yaw: float, size: Vector2, mode: String = "max", sink: float = 0.0, ground: float = NAN) -> Vector3:
	var info := model_info(id)
	if info.is_empty():
		return Vector3.ZERO
	var ab: AABB = info[3]
	var s := 1.0
	match mode:
		"h":
			s = size.x / maxf(ab.size.y, 0.001)
		"fit":
			s = minf(size.x / maxf(ab.size.x, 0.001), size.y / maxf(ab.size.z, 0.001))
		_:
			s = size.x / maxf(maxf(ab.size.x, ab.size.z), 0.001)
	var gy := height(p.x, p.y) if is_nan(ground) else ground
	var bs := Basis(Vector3.UP, yaw + float(MODEL_YAW.get(id, 0.0))) * Basis.from_scale(Vector3.ONE * s)
	var anchor := Vector3(ab.get_center().x, ab.position.y + ab.size.y * sink, ab.get_center().z)
	var xf := Transform3D(bs, Vector3(p.x, gy, p.y) - bs * anchor) * (info[2] as Transform3D)
	if not _models.has(id):
		_models[id] = []
	(_models[id] as Array).append(xf)
	return ab.size * s

## Dağ doruklarına yarı gömülü kayalık zirveler (yalnız `min_h`den yüksek tepelere).
func add_crags(min_h: float) -> void:
	if model_info("crag").is_empty():
		return
	for hl in hills:
		if float(hl[4]) < min_h:
			continue
		var p := Vector2(float(hl[0]), float(hl[1]))
		var size := minf(float(hl[2]), float(hl[3])) * rng.randf_range(0.7, 1.0)
		add_model("crag", p, rng.randf() * TAU, Vector2(size, 0), "max", 0.5, height(p.x, p.y))

func model_counts() -> String:
	var parts: Array[String] = []
	for id in _models:
		parts.append("%s×%d" % [id, (_models[id] as Array).size()])
	return ", ".join(parts)

## Kayalar: tepelerde ve yamaçlarda sık, ovada seyrek.
func scatter_rocks(count: int, r_min: float, r_max: float) -> void:
	for i in count:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf_range(r_min * r_min, r_max * r_max))
		var p := flat_center + Vector2(cos(a), sin(a)) * r
		var h := height(p.x, p.y)
		var slope := absf(height(p.x + 4.0, p.y) - h) + absf(height(p.x, p.y + 4.0) - h)
		if h < 3.0 and slope < 1.0 and rng.randf() < 0.75:
			continue
		var sz := rng.randf_range(1.4, 3.6) * (1.0 + clampf(h / 70.0, 0.0, 2.0)) * (1.6 if rng.randf() < 0.12 else 1.0)
		if _occupied(p, sz * 0.6):
			continue
		_mark(p, sz * 0.5)
		add_model("rock_a" if rng.randf() < 0.45 else "rock_b", p, rng.randf() * TAU, Vector2(sz, 0), "max", 0.22, h - 0.15)

# ------------------------------------------------------------------ evler
## Tek bir ev: zemin eğimliyse teraslı temel; kat sayısınca pencere; ön yüzde kapı ya da dükkân.
## Ön yüz yerel -Z'dir. `shop`: zemin katta geniş dükkân ağzı ve tente.
## `check`: 0 denetim yok, 1 yalnız yasak alanlar, 2 komşu yapılarla çakışma da.
func add_house(c: Vector2, yaw: float, w: float, d: float, floors: int, shop: bool = false, check: int = 2) -> bool:
	var bs := Basis(Vector3.UP, yaw)
	var X := Vector2(bs.x.x, bs.x.z)
	var Z := Vector2(bs.z.x, bs.z.z)
	var r := Vector2(w, d).length() * 0.5
	if check == 2 and _occupied(c, r * 0.7):
		return false
	if check == 1 and _in_keep_out(c, r * 0.5):
		return false
	var hs: Array[float] = []
	for p: Vector2 in [c, c + X * w * 0.5 + Z * d * 0.5, c - X * w * 0.5 + Z * d * 0.5, c + X * w * 0.5 - Z * d * 0.5, c - X * w * 0.5 - Z * d * 0.5]:
		hs.append(height(p.x, p.y))
	var lo: float = hs.min()
	var hi: float = hs.max()
	if hi - lo > max_drop or lo < 0.2 and coast_x > -1.0e8 and c.x < coast_x + 20.0:
		return false
	_mark(c, r * 0.7)
	house_count += 1
	if model_p > 0.0 and floors >= 2 and hi - lo < 1.6 and rng.randf() < model_p \
			and c.distance_to(collide_center if collide_r > 0.0 else flat_center) < 160.0:
		var mid := "city_insula" if shop or floors >= 3 or w > 10.0 else "city_house"
		var sz := add_model(mid, c, yaw, Vector2(w, d), "fit", 0.0, lo - 0.25)
		if sz != Vector3.ZERO:
			if collide_r > 0.0 and c.distance_to(collide_center) < collide_r:
				_cols.append([Transform3D(bs, Vector3(c.x, lo + sz.y * 0.5, c.y)), Vector3(sz.x, sz.y, sz.z) * 0.92])
			return true
	var fh := 3.3
	var base := lo - 0.8
	var top := hi + floors * fh
	var wc: Color = WALL_COLORS[rng.randi() % WALL_COLORS.size()] * rng.randf_range(0.93, 1.03)
	var c3 := Vector3(c.x, 0, c.y)
	box("plaster", c3 + Vector3(0, (base + top) * 0.5, 0), Vector3(w, top - base, d), yaw, wc, false)
	# temel kuşağı (taş) eğimli zeminde görünür
	if hi - lo > 1.2:
		box("stone", c3 + Vector3(0, (base + hi + 0.3) * 0.5, 0), Vector3(w + 0.3, hi + 0.3 - base, d + 0.3), yaw, Color(0.9, 0.85, 0.78), true)
	# çatı
	var rc: Color = ROOF_COLORS[rng.randi() % ROOF_COLORS.size()] * rng.randf_range(0.9, 1.05)
	var roll := rng.randf()
	if roll < 0.12 and floors >= 2:
		# düz dam + korkuluk (teras)
		box("plaster", c3 + Vector3(0, top + 0.45, 0), Vector3(w + 0.1, 0.9, d + 0.1), yaw, wc * 0.97, true)
		_quadc("roof", c3 + Vector3(0, top + 0.92, 0), Vector3.UP, bs.x * (w * 0.5 - 0.3), bs.z * (d * 0.5 - 0.3), rc * 0.85)
	else:
		var ridge_x := w >= d
		_roof(c3 + Vector3(0, top, 0), w if ridge_x else d, d if ridge_x else w, yaw if ridge_x else yaw + PI * 0.5, rc, wc, roll < 0.5)
	if c.distance_to(collide_center if collide_r > 0.0 else flat_center) > 175.0:
		# uzak (sisli) evlerde pencere ayrıntısı yok, yalnız ön kapı
		_quadc("dark", c3 - bs.z * (d * 0.5 + 0.03) + Vector3(0, hi + 1.2, 0), -bs.z, bs.x * 0.7, Vector3(0, 1.2, 0), Color(0.07, 0.06, 0.055))
		return true
	# pencereler ve kapılar
	var dark := Color(0.07, 0.06, 0.055)
	var wood := Color(0.3, 0.19, 0.1)
	for side: float in [-1.0, 1.0]:
		var n := bs.z * side
		var fc := c3 + n * (d * 0.5 + 0.03)
		var nwin := maxi(1, int(w / 3.4))
		for f in floors:
			for k in nwin:
				var off := (float(k) + 0.5) / float(nwin) - 0.5
				var py := hi + f * fh + (1.7 if f > 0 else 1.25)
				if f == 0:
					if side < 0.0 and k == nwin / 2:
						if shop:
							_quadc("dark", fc + bs.x * off * w + Vector3(0, hi + 1.35, 0), n, bs.x * minf(1.4, w / nwin * 0.4), Vector3(0, 1.35, 0), dark)
							_awning(fc + bs.x * off * w + Vector3(0, hi + 2.9, 0), n, bs.x, minf(1.7, w / nwin * 0.48))
						else:
							_quadc("dark", fc + bs.x * off * w + Vector3(0, hi + 1.15, 0), n, bs.x * 0.6, Vector3(0, 1.15, 0), wood)
						continue
					if rng.randf() < 0.5:
						continue
				_quadc("dark", fc + bs.x * off * w + Vector3(0, py, 0), n, bs.x * 0.38, Vector3(0, 0.52 if f > 0 else 0.4, 0), dark)
	if d > 6.0:
		for side: float in [-1.0, 1.0]:
			var n2 := bs.x * side
			var fc2 := c3 + n2 * (w * 0.5 + 0.03)
			for f in range(1, floors):
				_quadc("dark", fc2 + Vector3(0, hi + f * fh + 1.7, 0), n2, bs.z * 0.36, Vector3(0, 0.5, 0), dark)
	if collide_r > 0.0 and c.distance_to(collide_center) < collide_r:
		_cols.append([Transform3D(bs, c3 + Vector3(0, (base + top) * 0.5, 0)), Vector3(w, top - base, d)])
	return true

func _awning(p: Vector3, n: Vector3, along: Vector3, half: float) -> void:
	var cols := [Color(0.75, 0.2, 0.15), Color(0.85, 0.7, 0.4), Color(0.3, 0.45, 0.6), Color(0.85, 0.85, 0.78)]
	var col: Color = cols[rng.randi() % cols.size()]
	var a := p - along * half
	var b := p + along * half
	var o := n * 1.5 + Vector3(0, -0.55, 0)
	var nn := (n * 0.35 + Vector3.UP).normalized()
	_quad("cloth", a, b, b + o, a + o, nn, col)

## Kırma (hip) ya da beşik (gable) kiremit çatı. Mahya yerel X boyuncadır.
func _roof(c: Vector3, w: float, d: float, yaw: float, col: Color, wall_col: Color, hip: bool) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var X := bs.x
	var Z := bs.z
	var o := 0.45
	var W := w * 0.5 + o
	var D := d * 0.5 + o
	var pitch := 0.42
	var rh := D * pitch
	var ey := Vector3(0, -o * pitch, 0)
	var e1 := c - X * W - Z * D + ey
	var e2 := c + X * W - Z * D + ey
	var e3 := c + X * W + Z * D + ey
	var e4 := c - X * W + Z * D + ey
	var up := Vector3(0, rh - o * pitch, 0)
	var rx := maxf(W - D, 0.0) if hip else W
	var r1 := c - X * rx + up
	var r2 := c + X * rx + up
	var nf := (e2 - e1).cross(r1 - e1).normalized()
	if nf.y < 0.0:
		nf = -nf
	var nb := (e3 - e4).cross(r1 - e4).normalized()
	if nb.y < 0.0:
		nb = -nb
	_quad("roof", e1, e2, r2, r1, nf, col)
	_quad("roof", e4, e3, r2, r1, nb, col)
	if hip:
		var nl := (e4 - e1).cross(r1 - e1).normalized()
		if nl.y < 0.0:
			nl = -nl
		var nr := (e3 - e2).cross(r2 - e2).normalized()
		if nr.y < 0.0:
			nr = -nr
		_tri("roof", e1, e4, r1, nl, col)
		_tri("roof", e2, e3, r2, nr, col)
	else:
		# alınlık duvarları (sıva)
		for s: float in [-1.0, 1.0]:
			var g0 := c + X * (w * 0.5) * s - Z * (d * 0.5)
			var g1 := c + X * (w * 0.5) * s + Z * (d * 0.5)
			var g2 := c + X * (w * 0.5) * s + Vector3(0, d * 0.5 * pitch, 0)
			_tri("plaster", g0, g1, g2, X * s, wall_col)

## Izgara mahalle: bloklar parsellere bölünür; uzak bloklarda daha büyük yapılar.
func add_district(rect: Rect2, yaw: float, block: Vector2 = Vector2(34, 26), street: float = 6.0, density: float = 0.92, floors_near: int = 3, ring: Vector2 = Vector2(0, 1.0e9)) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var X := Vector2(bs.x.x, bs.x.z)
	var Z := Vector2(bs.z.x, bs.z.z)
	var c := rect.get_center()
	var ext := rect.size.length() * 0.5
	var pitch := block + Vector2(street, street)
	var nx := ceili(ext / pitch.x)
	var nz := ceili(ext / pitch.y)
	for bi in range(-nx, nx + 1):
		for bj in range(-nz, nz + 1):
			var bc := c + X * (bi * pitch.x) + Z * (bj * pitch.y)
			if not rect.has_point(bc):
				continue
			var dist := bc.distance_to(collide_center if collide_r > 0.0 else flat_center)
			if dist < ring.x or dist > ring.y:
				continue
			var far := dist > 170.0
			# iki sıra parsel (ön/arka), her sırada değişken genişlikler
			for row: float in [-1.0, 1.0]:
				var depth := block.y * 0.5 - 0.6
				var x := -block.x * 0.5
				while x < block.x * 0.5 - 4.0:
					var lw := rng.randf_range(12.0, 20.0) if far else rng.randf_range(6.5, 12.5)
					lw = minf(lw, block.x * 0.5 - x)
					if lw < 4.5:
						break
					if rng.randf() < density:
						var hd := depth - rng.randf_range(0.0, 2.5)
						var lc := bc + X * (x + lw * 0.5) + Z * (row * (block.y * 0.5 - hd * 0.5 - 0.3))
						var fl := rng.randi_range(1, floors_near) if dist < 140.0 else rng.randi_range(1, 2)
						# ön yüz sokağa baksın
						add_house(lc, yaw + (0.0 if row < 0.0 else PI), lw - 0.35, hd, fl, rng.randf() < 0.18 and fl >= 2, 1)
					x += lw

## Sütunlu cadde: iki yanda sütun, üstte arşitrav, ortada taş döşeme.
func add_colonnade(a: Vector2, b: Vector2, width: float = 11.0, spacing: float = 4.2, col_h: float = 5.6) -> void:
	var L := a.distance_to(b)
	var dirv := (b - a) / L
	var side := Vector2(-dirv.y, dirv.x)
	var yaw := atan2(-dirv.y, dirv.x)
	keep_out.append(Rect2(a, Vector2.ZERO).expand(b).grow(width * 0.5 + 1.0))
	var n := int(L / spacing)
	for s: float in [-1.0, 1.0]:
		for i in n + 1:
			var p := a + dirv * (i * spacing) + side * (width * 0.5) * s
			var h := height(p.x, p.y)
			_colmn.append([Vector3(p.x, h, p.y), col_h])
		# arşitrav parçaları (araziyi izler)
		var seg := 12.0
		var m := ceili(L / seg)
		for k in m:
			var p0 := a + dirv * (k * L / m) + side * (width * 0.5) * s
			var p1 := a + dirv * ((k + 1) * L / m) + side * (width * 0.5) * s
			var hm := (height(p0.x, p0.y) + height(p1.x, p1.y)) * 0.5
			var mid := (p0 + p1) * 0.5
			box("marble", Vector3(mid.x, hm + col_h + 0.35, mid.y), Vector3(L / m + 0.05, 0.7, 0.9), yaw, Color(0.95, 0.93, 0.88), true)
	# döşeme
	var segs := ceili(L / 10.0)
	for k in segs:
		var p0 := a + dirv * (k * L / segs)
		var p1 := a + dirv * ((k + 1) * L / segs)
		var h0 := height(p0.x, p0.y) + 0.12
		var h1 := height(p1.x, p1.y) + 0.12
		var hw := side * (width * 0.5 + 0.6)
		_quad("paving", Vector3(p0.x - hw.x, h0, p0.y - hw.y), Vector3(p0.x + hw.x, h0, p0.y + hw.y), Vector3(p1.x + hw.x, h1, p1.y + hw.y), Vector3(p1.x - hw.x, h1, p1.y - hw.y), Vector3.UP, Color.WHITE)
	# arkada dükkân sırası
	for s: float in [-1.0, 1.0]:
		var x := 4.0
		while x < L - 4.0:
			var lw := rng.randf_range(6.0, 9.0)
			var p := a + dirv * (x + lw * 0.5) + side * (width * 0.5 + 6.5) * s
			add_house(p, yaw + (PI if s > 0.0 else 0.0), lw - 0.3, 8.0, rng.randi_range(1, 2), true, 0)
			x += lw

## Büyük Tiyatro: yamaca oyulmuş basamaklı oturma yeri (cavea), orkestra ve sahne binası.
## `fwd`: orkestradan sahneye doğru (seyircinin baktığı yön).
func add_theater(o: Vector2, fwd: Vector2, r0: float = 13.0, r1: float = 62.0, tiers: int = 26) -> void:
	fwd = fwd.normalized()
	var base := height(o.x, o.y) - 1.0
	var slope := 0.6
	var back := -fwd
	var A := deg_to_rad(105.0)
	var segs := 30
	var dr := (r1 - r0) / float(tiers)
	var rise := dr * slope
	var ang0 := atan2(back.y, back.x)
	var seat := Color(0.93, 0.9, 0.84)
	for t in tiers:
		var ra := r0 + t * dr
		var rb := ra + dr
		var yt := base + (t + 1) * rise
		var cl := seat * (0.97 if t % 2 == 0 else 1.02)
		if t == 9 or t == 18:
			cl = seat * 0.82 # diazoma (yürüme yolu)
		for j in segs:
			var a0 := ang0 - A + 2.0 * A * float(j) / segs
			var a1 := ang0 - A + 2.0 * A * float(j + 1) / segs
			var d0 := Vector2(cos(a0), sin(a0))
			var d1 := Vector2(cos(a1), sin(a1))
			var aisle := j % 5 == 0
			var c2 := cl * (0.86 if aisle else 1.0)
			var p00 := Vector3(o.x + d0.x * ra, yt, o.y + d0.y * ra)
			var p01 := Vector3(o.x + d1.x * ra, yt, o.y + d1.y * ra)
			var p10 := Vector3(o.x + d0.x * rb, yt, o.y + d0.y * rb)
			var p11 := Vector3(o.x + d1.x * rb, yt, o.y + d1.y * rb)
			_quad("marble", p00, p01, p11, p10, Vector3.UP, c2)
			var dn := -(d0 + d1).normalized()
			_quad("marble", p00 - Vector3(0, rise, 0), p01 - Vector3(0, rise, 0), p01, p00, Vector3(dn.x, 0, dn.y), c2 * 0.88)
	# arka duvar ve yan duvarlar (analemmata)
	var top := base + tiers * rise
	for j in segs:
		var a0 := ang0 - A + 2.0 * A * float(j) / segs
		var a1 := ang0 - A + 2.0 * A * float(j + 1) / segs
		var d0 := Vector2(cos(a0), sin(a0))
		var d1 := Vector2(cos(a1), sin(a1))
		var q0 := Vector3(o.x + d0.x * r1, 0, o.y + d0.y * r1)
		var q1 := Vector3(o.x + d1.x * r1, 0, o.y + d1.y * r1)
		var gy := minf(height(q0.x, q0.z), height(q1.x, q1.z)) - 2.0
		var dn2 := (d0 + d1).normalized()
		_quad("stone", Vector3(q0.x, gy, q0.z), Vector3(q1.x, gy, q1.z), Vector3(q1.x, top + 2.2, q1.z), Vector3(q0.x, top + 2.2, q0.z), Vector3(dn2.x, 0, dn2.y), Color(0.95, 0.9, 0.82))
		_quad("stone", Vector3(q0.x, top + 2.2, q0.z), Vector3(q1.x, top + 2.2, q1.z), Vector3(q1.x - dn2.x * 2.5, top + 2.2, q1.z - dn2.y * 2.5), Vector3(q0.x - dn2.x * 2.5, top + 2.2, q0.z - dn2.y * 2.5), Vector3.UP, Color(0.95, 0.9, 0.82))
		# üst galeri sütunları
		if j % 2 == 0:
			_colmn.append([Vector3(q0.x - dn2.x * 1.5, top + 2.2, q0.z - dn2.y * 1.5), 3.4])
	for s: float in [-1.0, 1.0]:
		var ae := ang0 + A * s
		var de := Vector2(cos(ae), sin(ae))
		var tn := Vector2(-de.y, de.x) * s
		for t in tiers:
			var ra := r0 + t * dr
			var rb := ra + dr
			var yt := base + (t + 1) * rise
			var pa := Vector3(o.x + de.x * ra, base - 2.0, o.y + de.y * ra)
			var pb := Vector3(o.x + de.x * rb, base - 2.0, o.y + de.y * rb)
			_quad("stone", pa, pb, Vector3(pb.x, yt, pb.z), Vector3(pa.x, yt, pa.z), Vector3(tn.x, 0, tn.y), Color(0.9, 0.86, 0.78))
	# orkestra zemini
	for j in 16:
		var a0 := TAU * j / 16.0
		var a1 := TAU * (j + 1) / 16.0
		_tri("marble", Vector3(o.x, base + 0.05, o.y), Vector3(o.x + cos(a0) * r0, base + 0.05, o.y + sin(a0) * r0), Vector3(o.x + cos(a1) * r0, base + 0.05, o.y + sin(a1) * r0), Vector3.UP, Color(0.98, 0.96, 0.92))
	# sahne binası (scaenae frons): iki katlı cephe, kapılar, sütunlar
	var sc := o + fwd * (r0 + 5.0)
	var yaw := atan2(-fwd.x, -fwd.y) # yerel -Z cavea'ya baksın
	var sw := 2.0 * r0 + 26.0
	var shp := Vector3(sc.x, base, sc.y)
	var bsy := Basis(Vector3.UP, yaw)
	box("stone", shp + Vector3(0, 9.0, 0) + bsy.z * 4.0, Vector3(sw, 18.0, 8.0), yaw, Color(0.96, 0.92, 0.85), true)
	var face := shp - bsy.z * 0.03
	for lv in 3:
		for k in 7:
			var off := (float(k) - 3.0) / 7.0 * sw
			var hgt := 2.6 if lv == 0 else 1.8
			var y := 2.0 + lv * 5.6
			_quadc("dark", face + bsy.x * off + Vector3(0, y, 0), -bsy.z, bsy.x * (1.1 if lv == 0 else 0.8), Vector3(0, hgt * 0.5 + 0.6, 0), Color(0.08, 0.07, 0.06))
		for k in 12:
			var off2 := (float(k) - 5.5) / 12.0 * sw
			_colmn.append([shp + bsy.x * off2 - bsy.z * 1.2 + Vector3(0, lv * 5.6, 0), 5.0])
		box("marble", shp - bsy.z * 1.2 + Vector3(0, lv * 5.6 + 5.3, 0), Vector3(sw - 2.0, 0.6, 1.4), yaw, Color(0.97, 0.95, 0.9), true)
	# sahne (logeion)
	box("stone", shp - bsy.z * 4.0 + Vector3(0, 1.4, 0), Vector3(sw - 4.0, 2.8, 6.0), yaw, Color(0.9, 0.86, 0.78), true)
	keep_out.append(Rect2(o - Vector2(r1 + 8.0, r1 + 8.0), Vector2(r1 + 8.0, r1 + 8.0) * 2.0))
	# araziyi oy: cavea altında ve orkestra/sahne önünde arazi alçalsın
	var oo := o
	var ff := fwd
	carves.append(func(x: float, z: float, h: float) -> float:
		var dv := Vector2(x, z) - oo
		var r := dv.length()
		if r > r1 + 10.0:
			return h
		var behind := dv.dot(ff) < r * 0.3
		if behind:
			var lim := base + clampf(r - r0, 0.0, r1 - r0) * slope - 1.0
			return minf(h, lim)
		return minf(h, base - 0.3))

## Sur: araziyi izleyen duvar parçaları, mazgallar, aralıklı kuleler.
func add_wall(pts: Array, H: float = 8.0, T: float = 2.8, tower_every: int = 2) -> void:
	var col := Color(0.88, 0.84, 0.76)
	for i in pts.size():
		var a: Vector2 = pts[i]
		if i % tower_every == 0:
			var ha := height(a.x, a.y)
			box("stone", Vector3(a.x, ha + (H + 4.0) * 0.5 - 1.5, a.y), Vector3(7.5, H + 5.5, 7.5), rng.randf() * 0.3, col * 0.96, true)
			for k in 4:
				var bs := Basis(Vector3.UP, float(k) * PI * 0.5)
				for m in 3:
					box("stone", Vector3(a.x, ha + H + 4.5, a.y) + bs.z * 3.4 + bs.x * (float(m) - 1.0) * 2.4, Vector3(1.1, 1.3, 0.8), float(k) * PI * 0.5, col * 0.96, true)
		if i == pts.size() - 1:
			break
		var b: Vector2 = pts[i + 1]
		var L := a.distance_to(b)
		var n := maxi(1, ceili(L / 10.0))
		var dirv := (b - a) / L
		var yaw := atan2(-dirv.y, dirv.x)
		for k in n:
			var p0 := a.lerp(b, float(k) / n)
			var p1 := a.lerp(b, float(k + 1) / n)
			var h0 := height(p0.x, p0.y)
			var h1 := height(p1.x, p1.y)
			var lo := minf(h0, h1) - 2.0
			var hi := maxf(h0, h1) + H
			var mid := (p0 + p1) * 0.5
			box("stone", Vector3(mid.x, (lo + hi) * 0.5, mid.y), Vector3(L / n + 0.3, hi - lo, T), yaw, col * rng.randf_range(0.95, 1.02), true)
			var nm := int(L / n / 2.4)
			for m in nm:
				var pm := p0.lerp(p1, (float(m) + 0.5) / nm)
				box("stone", Vector3(pm.x, hi + 0.6, pm.y) + Vector3(-dirv.y, 0, dirv.x) * (T * 0.5 - 0.4), Vector3(1.1, 1.2, 0.8), yaw, col, true)

## Kemerli su yolu: ayaklar, kemer aralıkları (yarım daire), üstte su kanalı. Kanal `deck_a`dan
## `deck_b`ye hafif eğimle iner; arazi kanaldan yüksekse yer altına girer (o aralık çizilmez).
## Yüksek vadilerde (>18 m) ayaklar ikinci bir kemer sırasıyla birbirine bağlanır (iki katlı).
func add_aqueduct(a: Vector2, b: Vector2, deck_a: float, deck_b: float = -1.0, span: float = 9.0, pier: float = 2.2, depth: float = 2.8) -> void:
	if deck_b < 0.0:
		deck_b = deck_a
	var L := a.distance_to(b)
	var dirv := (b - a) / L
	var yaw := atan2(-dirv.y, dirv.x)
	var bs := Basis(Vector3.UP, yaw)
	var X := bs.x
	var n := int(L / span)
	var col := Color(0.86, 0.78, 0.66)
	var R := (span - pier) * 0.5
	for i in n:
		var p := a + dirv * (i * span)
		var deck := lerpf(deck_a, deck_b, float(i) / float(maxi(n - 1, 1)))
		var top := deck - 1.6
		var g := height(p.x, p.y)
		if g > top - R - 1.0:
			continue
		_mark(p, pier + 1.5)
		_mark(p + dirv * span * 0.5, 2.0)
		var p3 := Vector3(p.x, 0, p.y)
		# ayak (tabanda biraz kalın)
		box("stone", p3 + Vector3(0, (g - 1.0 + top) * 0.5, 0), Vector3(pier, top - g + 1.0, depth), yaw, col * rng.randf_range(0.94, 1.02), false)
		box("stone", p3 + Vector3(0, g + 0.6, 0), Vector3(pier + 0.8, 2.2, depth + 0.8), yaw, col * 0.9, true)
		# kanal
		box("stone", p3 + X * span * 0.5 + Vector3(0, deck - 0.8, 0), Vector3(span + 0.02, 1.6, depth + 0.4), yaw, col * 0.97, true)
		_quadc("dark", p3 + X * span * 0.5 + Vector3(0, deck + 0.01, 0), Vector3.UP, X * span * 0.5, bs.z * 0.45, Color(0.2, 0.3, 0.35))
		# sonraki ayak da çizilecekse kemer(ler)
		var q := a + dirv * ((i + 1) * span)
		var gq := height(q.x, q.y)
		if i + 1 < n and gq <= top - R - 1.0:
			_arch(p3 + X * (pier * 0.5), X, bs.z, R, top - R - 0.8, top, depth, col)
			var lo := maxf(g, gq)
			if top - lo > 18.0:
				var mid_y := lo + (top - lo) * 0.45
				_arch(p3 + X * (pier * 0.5), X, bs.z, R, mid_y - R, mid_y + 1.4, depth * 0.9, col * 0.97)

	# bitişte dağıtım kulesi (castellum divisorium): son kanal parçasının ucuna yaslanır
	b = a + dirv * (n * span + 3.75)
	var ge := height(b.x, b.y)
	var tw_h := deck_b + 3.0 - ge + 1.0
	box("stone", Vector3(b.x, ge - 1.0 + tw_h * 0.5, b.y), Vector3(7.5, tw_h, 7.5), yaw, col * 0.95, true)
	box("stone", Vector3(b.x, ge + tw_h - 0.6, b.y), Vector3(8.4, 0.8, 8.4), yaw, col, true)
	_roof(Vector3(b.x, ge - 1.0 + tw_h, b.y), 8.0, 8.0, yaw, ROOF_COLORS[0], col, true)
	_mark(b, 6.0)

## Roma kent kapısı: iki ayak, ortada kemerli geçit, yan yüzlerde pilastrlar, korniş ve attika.
func add_gate(p: Vector2, yaw: float, W: float = 22.0, D: float = 6.0) -> void:
	var gy := height(p.x, p.y)
	var bs := Basis(Vector3.UP, yaw)
	var X := bs.x
	var Z := bs.z
	var p3 := Vector3(p.x, gy, p.y)
	var col := Color(0.9, 0.84, 0.74)
	var R := 3.6
	var ys := 6.2 # kemer başlangıcı
	var top := 10.2 # kemer üstü / korniş altı
	var pw := W * 0.5 - R # ayak genişliği
	for sd: float in [-1.0, 1.0]:
		var c := p3 + X * sd * (R + pw * 0.5)
		box("stone", c + Vector3(0, top * 0.5 - 0.5, 0), Vector3(pw, top + 1.0, D), yaw, col * 0.97, false)
		# kaide
		box("stone", c + Vector3(0, 0.45, 0), Vector3(pw + 0.5, 1.4, D + 0.5), yaw, col * 0.86, true)
		# ön ve arka yüzde iki pilastr
		for f: float in [-1.0, 1.0]:
			for k: float in [-0.3, 0.3]:
				var q := c + X * pw * k + Z * f * (D * 0.5 + 0.2)
				box("stone", q + Vector3(0, top * 0.5 + 0.2, 0), Vector3(0.9, top - 0.6, 0.4), yaw, col, true)
	# kemerli geçit ve üst dolgu
	var left := Vector3(p.x, 0, p.y) - X * R
	_arch(left, X, Z, R, gy + ys, gy + top, D, col)
	# kemer anahtar taşı
	box("stone", p3 + Vector3(0, ys + R + 0.15, 0) + Z * (D * 0.5 + 0.05), Vector3(0.9, 1.3, 0.25), yaw, col * 1.04, true)
	box("stone", p3 + Vector3(0, ys + R + 0.15, 0) - Z * (D * 0.5 + 0.05), Vector3(0.9, 1.3, 0.25), yaw, col * 1.04, true)
	# korniş ve attika
	box("stone", p3 + Vector3(0, top + 0.3, 0), Vector3(W + 1.2, 0.6, D + 1.2), yaw, col * 1.02, true)
	box("stone", p3 + Vector3(0, top + 1.9, 0), Vector3(W - 0.4, 2.6, D - 0.2), yaw, col * 0.95, true)
	box("stone", p3 + Vector3(0, top + 3.35, 0), Vector3(W + 0.2, 0.35, D + 0.6), yaw, col, true)
	# yazıt levhası
	_quadc("dark", p3 + Vector3(0, top + 1.9, 0) + Z * (D * 0.5 - 0.08), Z, X * 4.5, Vector3(0, 0.75, 0), Color(0.55, 0.5, 0.42))
	_quadc("dark", p3 + Vector3(0, top + 1.9, 0) - Z * (D * 0.5 - 0.08), -Z, X * 4.5, Vector3(0, 0.75, 0), Color(0.55, 0.5, 0.42))
	_mark(p, W * 0.6)

## Yarım daire kemer: `left` açıklığın sol alt köşesi, kemer başlangıcı `ys`, üst düz kenar `top_y`.
func _arch(left: Vector3, X: Vector3, Z: Vector3, R: float, ys: float, top_y: float, depth: float, col: Color) -> void:
	var segs := 8
	for side: float in [-1.0, 1.0]:
		var off := Z * depth * 0.5 * side
		for k in segs:
			var t0 := PI - PI * k / segs
			var t1 := PI - PI * (k + 1) / segs
			var a0 := left + X * (R + R * cos(t0)) + Vector3(0, ys + R * sin(t0), 0) + off
			var a1 := left + X * (R + R * cos(t1)) + Vector3(0, ys + R * sin(t1), 0) + off
			var u0 := left + X * (2.0 * R * k / segs) + Vector3(0, top_y, 0) + off
			var u1 := left + X * (2.0 * R * (k + 1) / segs) + Vector3(0, top_y, 0) + off
			_quad("stone", a0, a1, u1, u0, Z * side, col)
			if side > 0.0:
				var mid := (t0 + t1) * 0.5
				var inn := -(X * cos(mid) + Vector3(0, sin(mid), 0))
				_quad("stone", a0, a1, a1 - Z * depth, a0 - Z * depth, inn, col * 0.8)
	# kemer bandının üstü (alt kat kemerinde görünür)
	_quadc("stone", left + X * R + Vector3(0, top_y, 0), Vector3.UP, X * R, Z * depth * 0.5, col)

## Çiftlik: avlulu ev, ahır, taş duvar ve zeytinlik.
func add_farm(c: Vector2, yaw: float) -> void:
	if _occupied(c, 18.0):
		return
	if not add_house(c, yaw, rng.randf_range(9, 13), rng.randf_range(7, 9), rng.randi_range(1, 2), false, 0):
		return
	var bs := Basis(Vector3.UP, yaw)
	var X := Vector2(bs.x.x, bs.x.z)
	var Z := Vector2(bs.z.x, bs.z.z)
	add_house(c + X * 11.0 + Z * 2.0, yaw + PI * 0.5, 6.0, 5.0, 1, false, 0)
	for s: float in [-1.0, 1.0]:
		var p := c - Z * 9.0 + X * 8.0 * s
		var h := height(p.x, p.y)
		box("stone", Vector3(p.x, h + 0.6, p.y), Vector3(0.6, 1.6, 12.0), yaw, Color(0.8, 0.75, 0.66), true)
	var p2 := c - Z * 15.0
	box("stone", Vector3(p2.x, height(p2.x, p2.y) + 0.6, p2.y), Vector3(16.0, 1.6, 0.6), yaw, Color(0.8, 0.75, 0.66), true)
	# zeytin sıraları
	var g0 := c + Z * 14.0 - X * 18.0
	for i in 6:
		for j in 4:
			var tp := g0 + X * (i * 7.0) + Z * (j * 7.0) + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			add_tree("olive", tp)

func add_tree(kind: String, p: Vector2, s: float = 1.0) -> void:
	var h := height(p.x, p.y)
	var sc := s * rng.randf_range(0.8, 1.25)
	var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(p.x, h, p.y))
	match kind:
		"cypress":
			_cyp.append(xf)
		"olive":
			_oli.append(xf)
		_:
			_bush.append(xf)

## Tepeleri ve boş araziyi ağaçla/çalıyla kapla.
func scatter_trees(count: int, r_min: float, r_max: float) -> void:
	for i in count:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf_range(r_min * r_min, r_max * r_max))
		var p := flat_center + Vector2(cos(a), sin(a)) * r
		if _occupied(p, 2.0):
			continue
		var h := height(p.x, p.y)
		if h < 0.3 and p.x < coast_x + 40.0:
			continue
		var roll := rng.randf()
		if h > 25.0:
			add_tree("bush" if roll < 0.75 else "cypress", p, 1.0 + h / 120.0)
		else:
			add_tree("olive" if roll < 0.55 else ("cypress" if roll < 0.8 else "bush"), p)

func tree_line(a: Vector2, b: Vector2, spacing: float, kind: String = "cypress") -> void:
	var L := a.distance_to(b)
	for i in int(L / spacing) + 1:
		add_tree(kind, a.lerp(b, i * spacing / L))

## Oyuncu dışarı çıkmasın: görünmez çember duvar.
func add_boundary(c: Vector2, r: float, segs: int = 48) -> void:
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		var p0 := c + Vector2(cos(a0), sin(a0)) * r
		var p1 := c + Vector2(cos(a1), sin(a1)) * r
		var mid := (p0 + p1) * 0.5
		var dv := p1 - p0
		_cols.append([Transform3D(Basis(Vector3.UP, atan2(-dv.y, dv.x)), Vector3(mid.x, 4.0, mid.y)), Vector3(dv.length() + 0.5, 10.0, 1.0)])

# ------------------------------------------------------------------ düğüm üretimi
func _mesh_from(b: Buf, m: Material, shadows: bool) -> MeshInstance3D:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = b.v
	arr[Mesh.ARRAY_NORMAL] = b.n
	arr[Mesh.ARRAY_COLOR] = b.c
	var am := ArrayMesh.new()
	if b.v.size() > 0:
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func _vc(m: StandardMaterial3D, cull_off: bool = false) -> StandardMaterial3D:
	var d: StandardMaterial3D = m.duplicate()
	d.vertex_color_use_as_albedo = true
	d.normal_enabled = false
	if cull_off:
		d.cull_mode = BaseMaterial3D.CULL_DISABLED
	return d

func _multimesh(xfs: Array, mesh: Mesh, m: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi

## Her şeyi tek bir düğümde topla. `terrain_size`/`cells`: arazi ızgarası; `ground_half`: düz zeminin yarı boyu.
func build(terrain_size: float = 1200.0, cells: int = 96, ground_half: float = 260.0) -> Node3D:
	var root := Node3D.new()
	root.name = "City"
	var tm: Material = terrain_material if terrain_material else B.terrain_mat()
	root.add_child(build_terrain(terrain_size, cells, ground_half, tm))
	var mats := {
		"plaster": _vc(B.mat("plaster", 0.3)),
		"roof": _vc(B.mat("roof_tiles", 0.4), true),
		"stone": _vc(B.mat("sandstone", 0.3)),
		"marble": _vc(B.mat("marble", 0.4)),
		"paving": _vc(B.mat("cobble", 0.45)),
		"dark": _vc(B.color_mat(Color.WHITE, 0.9)),
		"cloth": _vc(B.color_mat(Color.WHITE, 0.9), true),
	}
	for k in _b:
		root.add_child(_mesh_from(_b[k], mats.get(k, mats["stone"]), false))
	# sütunlar: gövde + başlık
	if not _colmn.is_empty():
		var shafts := []
		var caps := []
		for cdata in _colmn:
			var p: Vector3 = cdata[0]
			var hgt: float = cdata[1]
			shafts.append(Transform3D(Basis().scaled(Vector3(1, hgt, 1)), p + Vector3(0, hgt * 0.5, 0)))
			caps.append(Transform3D(Basis(), p + Vector3(0, hgt - 0.05, 0)))
		var cm := CylinderMesh.new()
		cm.top_radius = 0.27
		cm.bottom_radius = 0.33
		cm.height = 1.0
		cm.radial_segments = 8
		cm.rings = 1
		cm.cap_bottom = false
		root.add_child(_multimesh(shafts, cm, B.mat("marble", 0.5)))
		var bm := BoxMesh.new()
		bm.size = Vector3(0.95, 0.4, 0.95)
		root.add_child(_multimesh(caps, bm, B.mat("marble", 0.5)))
	# ağaçlar: uzakta fotoğraf kesitinden çapraz düzlemler (tek MultiMesh), yakında (B.TREE_LOD)
	# 3B ağaçlar; 3B olanlar 64 m'lik bölgelerde, bölge uzaktaysa hiç çizilmez
	for pair in [["cypress", _cyp], ["olive", _oli], ["bush", _bush]]:
		var xs: Array = pair[1]
		if xs.is_empty():
			continue
		var kind: String = pair[0]
		var hq := Game.quality() >= 1
		var far := _multimesh(xs, B.tree_mesh(kind), B.tree_mat(kind, B.TREE_LOD if hq else 0.0))
		far.name = "Trees_" + kind
		root.add_child(far)
		if not hq:
			continue # düşük kalite: yalnız düzlemler
		var chunks := {}
		for x in xs:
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
			var near := _multimesh(rel, B.tree3d_mesh(kind), null)
			near.name = "Trees3D_" + kind
			near.position = c
			near.visibility_range_end = B.TREE_LOD + 48.0
			near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			root.add_child(near)
	# hazır modeller: 150 m'lik bölgelere ayrılmış MultiMesh (görüş dışı bölgeler çizilmez)
	for id in _models:
		var info := model_info(id)
		var chunks := {}
		for x in _models[id]:
			var xf: Transform3D = x
			var key := Vector2i(floori(xf.origin.x / 150.0), floori(xf.origin.z / 150.0))
			if not chunks.has(key):
				chunks[key] = []
			(chunks[key] as Array).append(xf)
		for key in chunks:
			var mmi := _multimesh(chunks[key], info[0], info[1])
			mmi.name = "M_%s" % id
			root.add_child(mmi)
	# çarpışmalar
	if not _cols.is_empty():
		var sb := StaticBody3D.new()
		sb.name = "CityCollision"
		for cd in _cols:
			var cs := CollisionShape3D.new()
			var bx := BoxShape3D.new()
			bx.size = cd[1]
			cs.shape = bx
			cs.transform = cd[0]
			sb.add_child(cs)
		root.add_child(sb)
	return root
