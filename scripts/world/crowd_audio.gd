class_name CrowdAudio
extends Node3D
## Arena kalabalığının sesi (tools/gen_crowd.py ile sentezlenen kayıtlar):
## - sürekli konuşma uğultusu + heyecana göre açılan coşku katmanı,
## - tribünün rastgele noktalarından (3B) parmak ıslıkları, bağırışlar, kısa alkışlar,
## - dövüş olaylarına tepki (vuruş, kombo, ustaca vuruş, yere seriliş, zafer, yenilgi),
## - sunucu (ya da biri) konuşurken kalabalık kısılır, tepkiler konuşma bitince gelir.

## tüm tepkilerin ortak kazancı: kalabalık dövüş seslerini ve konuşmayı bastırmasın
const GAIN := -3.0
var excite := 0.25 # 0..1, olaylarla yükselir, zamanla iner
var calm := 0.25 # inilecek taban (dövüşte daha yüksek)
var center := Vector3.ZERO
var ra := 30.0 # tribün iç yarı eksenleri
var rb := 22.0
var _bed: AudioStreamPlayer
var _hype: AudioStreamPlayer
var _pool: Array[AudioStreamPlayer] = []
var _pool3d: Array[AudioStreamPlayer3D] = []
var _cache := {}
var _t_whistle := 3.0
var _t_shout := 2.0
var _t_clap := 6.0
var _duck := 0.0
var _bus_idx := -1
var _queued: Array = [] # konuşma bitince çalınacak [ad, dB]
var _chant_t := -1.0

func _ready() -> void:
	_bus_idx = AudioServer.get_bus_index("Crowd")
	var bus := "Crowd" if _bus_idx >= 0 else "SFX"
	_bed = _loop("crowd", bus)
	_hype = _loop("crowd_hype", bus)
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = bus
		add_child(p)
		_pool.append(p)
	for i in 8:
		var p := AudioStreamPlayer3D.new()
		p.bus = bus
		p.unit_size = 14.0
		p.max_distance = 160.0
		p.attenuation_filter_cutoff_hz = 9000.0
		add_child(p)
		_pool3d.append(p)

func _loop(name: String, bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var s = load("res://assets/audio/amb/%s.ogg" % name)
	if s is AudioStreamOggVorbis:
		s.loop = true
	p.stream = s
	p.bus = bus
	p.volume_db = -60.0
	add_child(p)
	if s:
		p.play(randf() * 8.0)
	return p

func _stream(name: String) -> AudioStream:
	if not _cache.has(name):
		var arr: Array = []
		for i in range(1, 9):
			var path := "res://assets/audio/sfx/%s_%d.ogg" % [name, i]
			if ResourceLoader.exists(path):
				arr.append(load(path))
		if arr.is_empty() and ResourceLoader.exists("res://assets/audio/sfx/%s.ogg" % name):
			arr.append(load("res://assets/audio/sfx/%s.ogg" % name))
		_cache[name] = arr
	var a: Array = _cache[name]
	return null if a.is_empty() else a[randi() % a.size()]

## Tüm kalabalıktan gelen (2B, geniş stereo) ses.
func play(name: String, db: float = 0.0) -> void:
	var s := _stream(name)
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
	p.volume_db = db + GAIN
	p.pitch_scale = randf_range(0.95, 1.05)
	p.play()

## Tribünde rastgele bir noktadan (3B) ses: tek bir ıslık, bağırış, alkış.
func play_seat(name: String, db: float = 0.0) -> void:
	var s := _stream(name)
	if s == null:
		return
	var p: AudioStreamPlayer3D = null
	for x in _pool3d:
		if not x.playing:
			p = x
			break
	if p == null:
		return
	var a := randf() * TAU
	var k := randf_range(1.15, 1.6)
	p.global_position = center + Vector3(cos(a) * ra * k, randf_range(4.0, 12.0), sin(a) * rb * k)
	p.stream = s
	p.volume_db = db + GAIN
	p.pitch_scale = randf_range(0.93, 1.07)
	p.play()

## Konuşma sürüyorsa bitince çal (sunucunun sözü anlaşılsın).
func play_after_speech(name: String, db: float = 0.0) -> void:
	if Voice.is_speaking():
		_queued.append([name, db])
	else:
		play(name, db)

func bump(amount: float) -> void:
	excite = clampf(excite + amount, 0.0, 1.0)

## Dövüş olayına tepki.
func react(kind: String) -> void:
	match kind:
		"hit":
			bump(0.08)
			play("cheer_small", -7.0)
			if randf() < 0.4:
				play_seat("whistle", -4.0)
		"combo":
			bump(0.25)
			play("cheer", -4.0)
			play_seat("whistle", -2.0)
			play_seat("applause", -6.0)
		"master":
			bump(0.4)
			play("crowd_roar", -3.0)
			play("applause", -6.0)
			for i in 3:
				play_seat("whistle", -2.0)
		"blocked":
			bump(0.05)
			if randf() < 0.3:
				play_seat("crowd_shout", -6.0)
		"player_hurt":
			bump(0.1)
			if randf() < 0.5:
				play("crowd_gasp", -9.0)
		"player_down":
			bump(0.3)
			play("crowd_gasp", -1.0)
		"enemy_down", "round_won":
			excite = 1.0
			play("crowd_roar", 0.0)
			play("applause", -3.0)
			for i in 4:
				play_seat("whistle", -1.0)
			_chant_t = 2.8
		"victory":
			excite = 1.0
			play("crowd_roar", 1.0)
			play("applause", -2.0)
			for i in 5:
				play_seat("whistle", 0.0)
			_chant_t = 3.0
		"defeat":
			bump(0.3)
			play("boo", -2.0)
			play_seat("whistle", -3.0)
		"fight_start":
			bump(0.3)
			play("cheer", -3.0)
			_chant_t = 1.6
		"announce":
			bump(0.15)
			play_after_speech("cheer", -4.0)

func _process(delta: float) -> void:
	var speaking := Voice.is_speaking()
	_duck = move_toward(_duck, 1.0 if speaking else 0.0, delta * (4.0 if speaking else 1.5))
	if _bus_idx >= 0:
		AudioServer.set_bus_volume_db(_bus_idx, -14.0 * _duck)
	excite = move_toward(excite, calm, delta * 0.1)
	# uğultu her zaman; coşku katmanı heyecanla açılır
	_bed.volume_db = lerpf(-15.0, -11.0, excite)
	var h := clampf((excite - 0.2) / 0.8, 0.0, 1.0)
	_hype.volume_db = linear_to_db(maxf(h * h, 0.0005)) - 10.0
	if not speaking and not _queued.is_empty():
		var q: Array = _queued.pop_front()
		play(q[0], q[1])
	if _chant_t > 0.0:
		_chant_t -= delta
		if _chant_t <= 0.0 and not speaking:
			play("crowd_chant", -3.0)
	if speaking:
		return
	# kendiliğinden: ıslıklar, bağırışlar, kısa alkışlar (heyecan arttıkça sıklaşır)
	_t_whistle -= delta
	if _t_whistle <= 0.0:
		_t_whistle = randf_range(0.6, 1.6) * lerpf(7.0, 1.2, excite)
		play_seat("whistle", lerpf(-8.0, -2.0, excite))
	_t_shout -= delta
	if _t_shout <= 0.0:
		_t_shout = randf_range(0.6, 1.5) * lerpf(4.5, 1.0, excite)
		play_seat("crowd_shout", lerpf(-7.0, -1.0, excite))
	_t_clap -= delta
	if _t_clap <= 0.0:
		_t_clap = randf_range(0.7, 1.4) * lerpf(9.0, 3.0, excite)
		play_seat("applause", lerpf(-12.0, -6.0, excite))

func _exit_tree() -> void:
	if _bus_idx >= 0:
		AudioServer.set_bus_volume_db(_bus_idx, 0.0)
