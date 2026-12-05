class_name Soundscape
extends Node
## Doğanın sesi ve mekân akustiği. Günün saatine göre katmanlar: öğle sıcağında ağustos
## böcekleri (ağaçların arasında daha gür), gece cırcır böcekleri, akşamdan sabaha gölette
## kurbağa korosu. Hayvan çağrıları sahnede gerçek bir yerden gelir (konumlu): sürünün olduğu
## yerden karga, ormandan ağaçkakan, tepelerden keçi çanları, kentten şafakta horoz ve gece
## köpekler, ağaçlardan ishakkuşu. Dinleyicinin çevresi ışınlarla ölçülür: çatı altında ve dört
## yanı duvarlıyken yankı artar, dışarının sesi boğuklaşır.

var world: WorldBase
var cfg := {}
var _t := 0.0
var _space_t := 0.0
var _timers := {}
var _owl_left := 0
var _owl_pos := Vector3.ZERO
var _owl_t := 0.0
var _loops: Array = [] # [oynatıcı, tür, merkez]
var _layer_db := {}
var indoor := 0.0 # 0 açık hava, 1 kapalı oda

const EVENTS := ["crow", "gull", "pigeon", "woodpecker", "goats", "rooster", "dog", "owl", "hawk", "plop"]

func _ready() -> void:
	cfg = world.soundscape_config()
	for p: Vector3 in cfg.get("ponds", []):
		var fr := Sfx.loop_at(world, "frogs", p + Vector3(0, 0.3, 0), -60.0, 90.0, 9.0)
		if fr:
			_loops.append([fr, "frogs", p])
		var pd := Sfx.loop_at(world, "pond", p + Vector3(0, 0.2, 0), -60.0, 32.0, 4.0)
		if pd:
			_loops.append([pd, "pond", p])
	for k in EVENTS:
		_timers[k] = randf_range(4.0, 18.0)

func _process(delta: float) -> void:
	_owl_t -= delta
	if _owl_left > 0 and _owl_t <= 0.0:
		_owl_t = randf_range(2.35, 2.75)
		_owl_left -= 1
		Sfx.play_at("scops", _owl_pos, -6.0, 140.0, 14.0)
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var lp := cam.global_position
	var h := Game.hour()
	_space_t -= 0.25
	if _space_t <= 0.0:
		_space_t = 0.5
		_measure_space(lp)
	_layers(lp, h)
	for k in EVENTS:
		_timers[k] = float(_timers[k]) - 0.25
		if float(_timers[k]) <= 0.0:
			_timers[k] = _event(k, lp, h)

# ------------------------------------------------------------------ katmanlar
func _layer(name: String, db: float) -> void:
	var last: float = _layer_db.get(name, -999.0)
	if absf(last - db) < 0.6:
		return
	_layer_db[name] = db
	if db <= -55.0:
		Sfx.amb_volume(name, -60.0, 1.5)
	else:
		Sfx.amb(name, db, 1.2)

func _layers(lp: Vector3, h: float) -> void:
	var ins: float = cfg.get("insects", 1.0)
	var trees := world.forest_f
	# ağustos böcekleri: 9'dan sonra başlar, öğleden sonra en gür, akşamüstü susar
	var c := smoothstep(8.3, 11.0, h) * (1.0 - smoothstep(18.3, 20.2, h)) * ins
	var c_db := -60.0 if c < 0.03 else lerpf(-34.0, -10.0, c * (0.45 + 0.55 * trees)) - indoor * 10.0
	_layer("cicadas", c_db)
	# cırcır böcekleri: akşam karanlığından şafağa
	var n := (1.0 - smoothstep(4.8, 6.3, h)) if h < 12.0 else smoothstep(19.3, 21.3, h)
	n *= ins
	var n_db := -60.0 if n < 0.03 else lerpf(-34.0, -12.0, n) - indoor * 10.0
	_layer("crickets", n_db)
	# gölet: gündüz su şıpırtısı, akşamdan sabaha kurbağalar
	var frog := 1.0 if (h >= 18.6 or h < 5.6) else 0.0
	for e in _loops:
		var pl: AudioStreamPlayer3D = e[0]
		if not is_instance_valid(pl):
			continue
		var target := -60.0
		match String(e[1]):
			"frogs":
				target = -4.0 if frog > 0.5 else -60.0
			"pond":
				target = -8.0 if frog < 0.5 else -14.0
		pl.volume_db = move_toward(pl.volume_db, target, 3.0)

# ------------------------------------------------------------------ olaylar
func _pick(key: String, lp: Vector3, near: float, far: float) -> Variant:
	var pts: Array = cfg.get(key, [])
	if pts.is_empty():
		return null
	var ok: Array = []
	for p: Vector3 in pts:
		var d := Vector2(p.x - lp.x, p.z - lp.z).length()
		if d >= near and d <= far:
			ok.append(p)
	if ok.is_empty():
		return null
	return ok[randi() % ok.size()]

func _scatter(p: Vector3, r: float, up: float) -> Vector3:
	var a := randf() * TAU
	return p + Vector3(cos(a) * r * randf(), up, sin(a) * r * randf())

## Olayı çalar (koşullar uygunsa); sonraki olaya kalan süreyi döndürür.
func _event(k: String, lp: Vector3, h: float) -> float:
	var day := h >= 6.0 and h < 19.5
	match k:
		"crow":
			if not day:
				return 30.0
			var c: Variant = _pick("crows", lp, 0.0, 170.0)
			if c != null:
				Sfx.play_at("crow", _scatter(c, 25.0, 20.0), -3.0, 220.0, 16.0)
			return randf_range(9.0, 28.0)
		"gull":
			if not day:
				return 40.0
			var c: Variant = _pick("gulls", lp, 0.0, 260.0)
			if c != null:
				Sfx.play_at("gull", _scatter(c, 35.0, 30.0), -2.0, 300.0, 22.0)
			return randf_range(10.0, 30.0)
		"pigeon":
			if not day:
				return 40.0
			var c: Variant = _pick("pigeons", lp, 0.0, 60.0)
			if c != null:
				Sfx.play_at("pigeon", _scatter(c, 12.0, randf_range(5.0, 12.0)), -8.0, 45.0, 5.0)
			return randf_range(7.0, 20.0)
		"woodpecker":
			if h < 7.0 or h > 17.5:
				return 60.0
			var c: Variant = _pick("woodpecker", lp, 20.0, 95.0)
			if c != null:
				Sfx.play_at("woodpecker", c + Vector3(0, 7, 0), -3.0, 140.0, 12.0)
			return randf_range(25.0, 70.0)
		"goats":
			if h < 8.0 or h > 18.5:
				return 60.0
			var c: Variant = _pick("goats", lp, 0.0, 400.0)
			if c != null:
				var p := _scatter(c, 20.0, 2.0)
				Sfx.play_at("goatbell", p, -2.0, 450.0, 45.0)
				if randf() < 0.55:
					get_tree().create_timer(randf_range(0.6, 2.4)).timeout.connect(func():
						Sfx.play_at("bleat", p + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)), -1.0, 450.0, 40.0))
			return randf_range(30.0, 85.0)
		"rooster":
			var dawn := h >= 4.8 and h < 7.6
			if not dawn and (h < 7.6 or h > 11.0):
				return 45.0
			var c: Variant = _pick("rooster", lp, 0.0, 450.0)
			if c != null:
				Sfx.play_at("rooster", c + Vector3(0, 3, 0), -2.0, 500.0, 45.0)
			return randf_range(12.0, 35.0) if dawn else randf_range(80.0, 170.0)
		"dog":
			var night := h >= 19.0 or h < 5.5
			var c: Variant = _pick("dogs", lp, 0.0, 400.0)
			if c != null:
				Sfx.play_at("dog", _scatter(c, 30.0, 1.0), -2.0 if night else -8.0, 450.0, 40.0)
			return randf_range(20.0, 60.0) if night else randf_range(90.0, 220.0)
		"owl":
			if not (h >= 21.0 or h < 4.6) or _owl_left > 0:
				return 15.0
			var c: Variant = _pick("owls", lp, 12.0, 70.0)
			if c != null:
				if randf() < 0.25:
					Sfx.play_at("owl", c + Vector3(0, 8, 0), -4.0, 160.0, 16.0)
				else:
					_owl_pos = c + Vector3(0, 7, 0)
					_owl_left = randi_range(6, 18)
					_owl_t = 0.0
			return randf_range(20.0, 55.0)
		"hawk":
			if h < 9.0 or h > 17.0 or not bool(cfg.get("hawk", false)):
				return 90.0
			var a := randf() * TAU
			Sfx.play_at("hawk", lp + Vector3(cos(a) * 60.0, 70.0, sin(a) * 60.0), -5.0, 260.0, 30.0)
			return randf_range(70.0, 160.0)
		"plop":
			for e in _loops:
				if String(e[1]) != "pond":
					continue
				var c: Vector3 = e[2]
				if c.distance_to(lp) < 35.0:
					Sfx.play_at("plop", _scatter(c, 5.0, 0.1), -9.0, 35.0, 3.0)
					break
			return randf_range(8.0, 24.0)
	return 30.0

# ------------------------------------------------------------------ mekân
## Dinleyicinin çevresini ışınlarla ölç: yukarıda çatı, yanlarda duvarlar.
func _measure_space(lp: Vector3) -> void:
	var w3 := world.get_world_3d()
	if w3 == null:
		return
	var space := w3.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(lp, lp + Vector3(0, 14, 0), 1)
	var roof := space.intersect_ray(q)
	var hits := 0
	var sum := 0.0
	for i in 8:
		var a := TAU * i / 8.0
		var dir := Vector3(cos(a), 0.0, sin(a))
		q = PhysicsRayQueryParameters3D.create(lp, lp + dir * 26.0, 1)
		var r := space.intersect_ray(q)
		if not r.is_empty():
			hits += 1
			sum += lp.distance_to(r["position"])
	var enc := hits / 8.0
	var avg := sum / hits if hits > 0 else 26.0
	var cov := world.covered_at(lp)
	if cov == 0 and not roof.is_empty() and float(roof["position"].y) - lp.y < 8.0:
		cov = 2 if enc >= 0.6 else 1
	var target_in := 0.0
	var wet := 0.0
	var room := 0.3
	match cov:
		2: # kapalı oda: belirgin yankı, dışarısı boğuk
			target_in = maxf(enc, 0.75)
			room = clampf(avg / 14.0, 0.22, 0.85)
			wet = 0.12 + 0.16 * enc
		1: # revak/sundurma altı: hafif yankı
			target_in = 0.15
			room = 0.55
			wet = 0.08 + 0.05 * enc
		_:
			var out_wet: float = cfg.get("outdoor_wet", 0.0)
			wet = out_wet + 0.09 * enc * (1.0 - clampf(avg / 26.0, 0.0, 1.0))
			room = cfg.get("outdoor_room", 0.6)
	indoor = lerpf(indoor, target_in, 0.5)
	Sfx.set_space(wet, room, indoor)
