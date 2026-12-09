extends Node
## Ses yöneticisi: efektler (varyasyonlu), 3B efektler, müzik ve ortam sesi (çapraz geçişli).

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const AMB_DIR := "res://assets/audio/amb/"

var _cache := {}
var _variants := {}
var _pool: Array[AudioStreamPlayer] = []
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_cur: AudioStreamPlayer
var _amb_players := {}
var _amb_tw := {} # ad -> Tween (yeni bir geçiş eskisini iptal eder: durdurma/başlatma yarışı olmasın)
var music_name := ""
var _pool3d: Array[AudioStreamPlayer3D] = []
## Mekân akustiği: efekt ve ses kanallarında yankı (iç mekânda belirgin, açık arazide neredeyse
## yok), ortam kanalında alçak geçiren süzgeç (içerideyken dışarının sesi boğuklaşır).
var _verbs: Array[AudioEffectReverb] = []
var _verb_idx: Array = [] # [kanal, efekt sırası]
var _muffle: AudioEffectLowPassFilter
var _muffle_bus := -1
var _space := Vector3(0.0, 0.3, 0.0) # ıslaklık, oda büyüklüğü, boğukluk (yumuşatılmış)
var _space_target := Vector3(0.0, 0.3, 0.0)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	for i in 14:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "SFX"
		p3.attenuation_filter_cutoff_hz = 9000.0
		p3.attenuation_filter_db = -14.0
		add_child(p3)
		_pool3d.append(p3)
	_setup_space()
	_music_a = AudioStreamPlayer.new()
	_music_b = AudioStreamPlayer.new()
	for m in [_music_a, _music_b]:
		m.bus = "Music"
		m.volume_db = -80
		add_child(m)
	_music_cur = _music_a

func _find(dir: String, name: String) -> AudioStream:
	var key := dir + name
	if _cache.has(key):
		return _cache[key]
	var s: AudioStream = null
	for ext in [".ogg", ".wav", ".mp3"]:
		if ResourceLoader.exists(dir + name + ext):
			s = load(dir + name + ext)
			break
	# müzik ve ortam sesleri döngülü (zafer fanfarı hariç)
	if s and dir != SFX_DIR and name != "victory":
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		elif s is AudioStreamMP3:
			(s as AudioStreamMP3).loop = true
	_cache[key] = s
	return s

## "hit" -> hit_1, hit_2, hit_3 ... arasından rastgele
func _pick(name: String) -> AudioStream:
	if not _variants.has(name):
		var arr: Array = []
		var base := _find(SFX_DIR, name)
		if base:
			arr.append(base)
		for i in range(1, 17):
			var v := _find(SFX_DIR, "%s_%d" % [name, i])
			if v:
				arr.append(v)
		_variants[name] = arr
	var a: Array = _variants[name]
	if a.is_empty():
		return null
	return a[randi() % a.size()]

func play(name: String, vol_db: float = 0.0, pitch_var: float = 0.08) -> void:
	var s := _pick(name)
	if s == null:
		return
	var p: AudioStreamPlayer = null
	for x in _pool:
		if not x.playing:
			p = x
			break
	if p == null:
		p = _pool[randi() % _pool.size()]
	p.stream = s
	p.volume_db = vol_db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()

## Konumlu tek seferlik ses. `unit`: sesin kısılmaya başladığı uzaklık (uzaktan duyulan hayvan
## çağrılarında büyük). Oynatıcılar havuzdan: her adımda yeni düğüm açılmaz.
## `pitch`: 0 = hafif rastgele perde; verilirse o perde (kişiye özgü ses rengi) ± küçük sapma.
func play_at(name: String, pos: Vector3, vol_db: float = 0.0, max_dist: float = 30.0, unit: float = 4.0, pitch: float = 0.0) -> void:
	var s := _pick(name)
	if s == null:
		return
	if get_tree().current_scene == null:
		return
	var p: AudioStreamPlayer3D = null
	for x in _pool3d:
		if not x.playing:
			p = x
			break
	if p == null:
		# hepsi doluysa en uzaktakini (ya da rastgele birini) kes
		p = _pool3d[randi() % _pool3d.size()]
	p.stream = s
	p.volume_db = vol_db
	p.max_distance = max_dist
	p.unit_size = unit
	p.pitch_scale = (pitch if pitch > 0.0 else 1.0) + randf_range(-0.08, 0.08) * (0.4 if pitch > 0.0 else 1.0)
	p.global_position = pos
	p.play()

## Konumlu döngü (gölette kurbağalar, çeşme, ateş): sahneye bağlı, sahneyle birlikte silinir.
func loop_at(parent: Node, name: String, pos: Vector3, vol_db: float, max_dist: float, unit: float, bus := "Amb") -> AudioStreamPlayer3D:
	var s := _find(AMB_DIR, name)
	if s == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.bus = bus
	p.volume_db = vol_db
	p.max_distance = max_dist
	p.unit_size = unit
	p.attenuation_filter_cutoff_hz = 7000.0
	parent.add_child(p)
	p.global_position = pos
	# döngüler aynı noktadan başlamasın
	p.play(randf() * maxf(0.0, s.get_length() - 1.0))
	return p

# ------------------------------------------------------------------ mekân akustiği
func _setup_space() -> void:
	for bus_name in ["SFX", "Voice"]:
		var bi := AudioServer.get_bus_index(bus_name)
		if bi < 0:
			continue
		var r := AudioEffectReverb.new()
		r.dry = 1.0
		r.wet = 0.0
		r.room_size = 0.3
		r.damping = 0.55
		r.spread = 0.8
		r.hipass = 0.15
		r.predelay_msec = 18.0
		r.predelay_feedback = 0.25
		AudioServer.add_bus_effect(bi, r, 0)
		_verbs.append(r)
		_verb_idx.append([bi, 0])
		AudioServer.set_bus_effect_enabled(bi, 0, false)
	_muffle_bus = AudioServer.get_bus_index("Amb")
	if _muffle_bus >= 0:
		_muffle = AudioEffectLowPassFilter.new()
		_muffle.cutoff_hz = 20000.0
		_muffle.resonance = 0.5
		AudioServer.add_bus_effect(_muffle_bus, _muffle, 0)
		AudioServer.set_bus_effect_enabled(_muffle_bus, 0, false)

## Dünya her yarım saniyede bir dinleyicinin çevresini ölçüp çağırır (Soundscape).
## wet: yankı oranı (0..0.4), room: oda büyüklüğü (0..1), muffle: içeride olma (0..1).
func set_space(wet: float, room: float, muffle: float) -> void:
	_space_target = Vector3(clampf(wet, 0.0, 0.45), clampf(room, 0.0, 1.0), clampf(muffle, 0.0, 1.0))

func _process(delta: float) -> void:
	if _verbs.is_empty():
		return
	var k := minf(1.0, delta * 2.5)
	var prev := _space
	_space = _space.lerp(_space_target, k)
	if prev.distance_squared_to(_space) < 1e-7:
		return
	var on := _space.x > 0.012
	for i in _verbs.size():
		var r: AudioEffectReverb = _verbs[i]
		r.wet = _space.x
		r.room_size = _space.y
		r.dry = 1.0 - _space.x * 0.35
		AudioServer.set_bus_effect_enabled(_verb_idx[i][0], _verb_idx[i][1], on)
	if _muffle:
		_muffle.cutoff_hz = lerpf(20000.0, 1400.0, pow(_space.z, 0.6))
		AudioServer.set_bus_effect_enabled(_muffle_bus, 0, _space.z > 0.02)

func play_music(name: String, fade: float = 1.5, vol_db: float = -4.0) -> void:
	if name == music_name:
		return
	music_name = name
	var s := _find(MUSIC_DIR, name)
	var old := _music_cur
	var nxt := _music_b if _music_cur == _music_a else _music_a
	_music_cur = nxt
	if not old.playing and s == null:
		return
	var tw := create_tween().set_parallel(true)
	if old.playing:
		tw.tween_property(old, "volume_db", -60.0, fade)
	if s:
		nxt.stream = s
		nxt.volume_db = -50
		nxt.play()
		tw.tween_property(nxt, "volume_db", vol_db, fade)
	await tw.finished
	if old != _music_cur:
		old.stop()

func stop_music(fade: float = 1.0) -> void:
	music_name = ""
	var tw := create_tween()
	tw.tween_property(_music_cur, "volume_db", -60.0, fade)

## Ortam döngüsü (aynı anda birden çok): kalabalık, ağustos böceği, rüzgar...
func amb(name: String, vol_db: float = -6.0, fade: float = 1.5) -> void:
	var p: AudioStreamPlayer = _amb_players.get(name)
	if p == null:
		var s := _find(AMB_DIR, name)
		if s == null:
			return
		p = AudioStreamPlayer.new()
		p.bus = "Amb"
		p.stream = s
		p.volume_db = -60
		add_child(p)
		_amb_players[name] = p
		p.play()
	elif not p.playing:
		p.play()
	_amb_fade(name, p, vol_db, fade, false)

func _amb_fade(name: String, p: AudioStreamPlayer, vol_db: float, fade: float, stop_after: bool) -> void:
	var old: Tween = _amb_tw.get(name)
	if old and old.is_valid():
		old.kill()
	var tw := create_tween()
	tw.tween_property(p, "volume_db", vol_db, fade)
	if stop_after:
		tw.tween_callback(p.stop)
	_amb_tw[name] = tw

func amb_volume(name: String, vol_db: float, fade: float = 0.5) -> void:
	var p: AudioStreamPlayer = _amb_players.get(name)
	if p and p.playing:
		_amb_fade(name, p, vol_db, fade, false)

func stop_amb(name: String = "", fade: float = 1.0) -> void:
	for k in _amb_players.keys():
		if name == "" or k == name:
			var p: AudioStreamPlayer = _amb_players[k]
			if p.playing:
				_amb_fade(k, p, -60.0, fade, true)
