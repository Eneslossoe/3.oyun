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

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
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
		for i in range(1, 7):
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

func play_at(name: String, pos: Vector3, vol_db: float = 0.0, max_dist: float = 30.0) -> void:
	var s := _pick(name)
	if s == null:
		return
	var tree := get_tree()
	if tree.current_scene == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.bus = "SFX"
	p.volume_db = vol_db
	p.max_distance = max_dist
	p.unit_size = 4.0
	p.pitch_scale = 1.0 + randf_range(-0.08, 0.08)
	tree.current_scene.add_child(p)
	p.global_position = pos
	p.play()
	p.finished.connect(p.queue_free)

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
