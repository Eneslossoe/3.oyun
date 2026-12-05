extends Node
## Seslendirme: her karakterin kendine özgü sesi. Replikler cümlelere bölünür; her cümle
## tools/gen_voices.py'nin ürettiği assets/voice/<ses>/<md5(ses|cümle)[:12]>.ogg dosyasıdır.
## Birleştirilmiş replikler ("Sen! " + azar) de böylece cümle cümle seslendirilir.

const DIR := "res://assets/voice/"
const GAP := 0.12

## Konuşmacı adı -> ses (tools/gen_voices.py NAME_VOICES ile aynı)
const NAME_VOICES := {
	"Doktore": "doctore", "Brennus": "brennus", "Sitalkes": "sitalkes", "Juba": "juba",
	"Lykos": "lykos", "Dorkas": "dorkas", "Lanista Kallistratos": "lanista",
	"Hekim Asklepiades": "medicus", "Aşçı Phoebus": "cook", "Silahtar Gaius": "armorer",
	"Nöbetçi": "guard", "Kent Nöbetçisi": "guard", "Arena Nöbetçisi": "guard",
	"Praeco (Sunucu)": "praeco", "Filozof Kleon": "philosopher", "Efesli": "man1",
	"Fırıncı Myrtale": "myrtale", "Aktar Nikandros": "nikandros",
	"Demirci Hephaistion": "hephaistion", "Şarapçı Lydia": "lydia",
}

## Telefonun Türkçe konuşma sentezi (Android TTS) için karakter sesleri: [perde, hız, kadın mı]
## Perde/hız aynı motor sesinde karakterleri ayırır; erkek ve kadın için ayrı motor sesi seçilebilir.
const TTS_STYLE := {
	"doctore": [0.72, 0.9, false], "brennus": [0.78, 0.95, false], "sitalkes": [0.92, 1.0, false],
	"juba": [0.84, 0.94, false], "lykos": [1.04, 1.08, false], "dorkas": [0.95, 1.0, false],
	"lanista": [0.98, 0.9, false], "medicus": [0.93, 0.92, false], "cook": [1.08, 1.08, false],
	"armorer": [0.76, 0.94, false], "guard": [0.82, 1.0, false], "praeco": [0.9, 0.86, false],
	"philosopher": [0.86, 0.84, false], "man1": [0.9, 1.0, false], "man2": [1.0, 1.05, false],
	"woman1": [1.08, 1.0, true], "woman2": [1.18, 1.05, true], "kid": [1.45, 1.1, true],
	"myrtale": [1.12, 1.02, true], "lydia": [1.02, 0.95, true], "nikandros": [0.95, 0.95, false],
	"hephaistion": [0.74, 0.94, false],
}

var _speaking := {} # anahtar -> {"p": oynatıcı, "q": [AudioStream]}
var _cache := {}
## Telefon TTS
var tts_voices: Array = [] # Türkçe motor sesleri [{name, id}]
var _tts_owner := "" # şu an TTS ile konuşanın anahtarı
var _tts_id := 0
var _tts_live := {} # konuşma kimliği -> anahtar
## TTS repliği cümle cümle okunur; her cümlenin sesi o anki uzaklığa göre yeniden hesaplanır
## (konuşan uzaklaşınca sesi de uzaktan gelir). anahtar -> {voice, at, loud, q, id}
var _tts_rest := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_tts_init()

func _tts_init() -> void:
	if not ProjectSettings.get_setting("audio/general/text_to_speech", false):
		return
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return
	# masaüstü Linux'ta konuşma sunucusu yoksa motor hata basar; telefon sesleri için yeter
	if not OS.has_feature("mobile"):
		return
	for v in DisplayServer.tts_get_voices():
		var lang := String(v.get("language", "")).to_lower()
		if lang.begins_with("tr"):
			tts_voices.append({"name": String(v.get("name", "")), "id": String(v.get("id", ""))})
	if tts_voices.is_empty():
		return
	DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_ENDED, _on_tts_end)
	DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_CANCELED, _on_tts_cancel)

## Ayarlarda açılırsa ve telefonda Türkçe ses varsa telefonun konuşma sentezi (TTS) kullanılır.
func use_tts() -> bool:
	return not tts_voices.is_empty() and bool(Game.settings.get("phone_tts", false))

func _tts_engine_voice(female: bool) -> String:
	var key := "tts_female" if female else "tts_male"
	var i := int(Game.settings.get(key, 1 if female and tts_voices.size() > 1 else 0))
	return String(tts_voices[clampi(i, 0, tts_voices.size() - 1)]["id"])

func _on_tts_end(id: int) -> void:
	call_deferred("_tts_finished", id, true)

func _on_tts_cancel(id: int) -> void:
	call_deferred("_tts_finished", id, false)

## Bir cümle bitti: aynı konuşmacının sırada cümlesi varsa onu (güncel uzaklıkla) okut.
func _tts_finished(id: int, ended: bool) -> void:
	var k: String = _tts_live.get(id, "")
	_tts_live.erase(id)
	if k == "" or k != _tts_owner:
		return
	var d: Dictionary = _tts_rest.get(k, {})
	if ended and not d.is_empty() and int(d["id"]) == id and not (d["q"] as Array).is_empty():
		_tts_next(k)
	elif not _tts_live.values().has(k):
		_tts_rest.erase(k)
		_tts_owner = ""

## Türkçe küçük harf (I -> ı, İ -> i).
static func tr_lower(t: String) -> String:
	return t.replace("I", "ı").replace("İ", "i").to_lower()

## Tamamı büyük harfle yazılmış kelimeler ("İÇTİMA", "EFES HALKI") telefon sesinde harf harf
## kısaltma gibi okunur; ilk harf büyük kalacak şekilde küçültülür ("İçtima").
static func _decaps(t: String) -> String:
	var out := ""
	var word := ""
	for i in t.length() + 1:
		var c := t[i] if i < t.length() else " "
		if c.to_lower() != c.to_upper():
			word += c
			continue
		if word.length() >= 2 and word == word.to_upper():
			word = word.substr(0, 1) + tr_lower(word.substr(1))
		out += word
		word = ""
		if i < t.length():
			out += c
	return out

## TTS'in Türkçeyi doğru okuması için küçük düzeltmeler.
static func _tts_text(t: String) -> String:
	t = t.replace("…", ",").replace("...", ",").replace(" — ", ", ").replace("—", ", ")
	t = t.replace("Sv.", "seviye ").replace("  ", " ").replace("MISSIO", "missio")
	return _decaps(t)

## Konuşanın dinleyiciye (kameraya) uzaklığına göre ses: 3B seslerle aynı ters-mesafe yasası,
## menzil sonuna doğru yumuşakça sıfıra iner. -1: duyulmaz / konuşan yok oldu.
func _tts_volume(at: Node3D, loud: float, has_at: bool) -> float:
	if not has_at:
		return 1.0
	if at == null or not is_instance_valid(at) or not at.is_inside_tree():
		return -1.0
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return 1.0
	var d := cam.global_position.distance_to(at.global_position + Vector3(0, 1.6, 0))
	var ref := 2.5 + loud * 4.0 # bu mesafeye kadar tam ses
	var far := 30.0 + loud * 30.0 # bunun ötesi duyulmaz
	if d >= far:
		return -1.0
	var v := ref / maxf(d, ref)
	v *= clampf((far - d) / (far * 0.25), 0.0, 1.0)
	return v if v >= 0.03 else -1.0

func _tts_speak(voice: String, text: String, at: Node3D, loud: float, key: String) -> bool:
	var has_at := at != null
	if _tts_volume(at, loud, has_at) < 0.0:
		return true # duyulmayacak kadar uzak
	# başka biri konuşurken uzaktaki sıradan bir söz araya girmesin; diyalog/anons her zaman keser
	var interrupt := key == "ui" or loud > 0.0 or _tts_owner == "" or _tts_owner == key
	if not interrupt:
		return true
	var q: Array = Array(split(text))
	if q.is_empty():
		q = [text]
	_tts_rest.clear() # yeni konuşma öncekini keser: onun kalan cümleleri de düşer
	_tts_rest[key] = {"voice": voice, "at": at, "has_at": has_at, "loud": loud, "q": q, "id": 0}
	_tts_next(key)
	return true

func _tts_next(key: String) -> void:
	var d: Dictionary = _tts_rest.get(key, {})
	if d.is_empty() or (d["q"] as Array).is_empty():
		_tts_rest.erase(key)
		return
	var at: Node3D = d["at"] if is_instance_valid(d["at"]) else null
	var vol := _tts_volume(at, float(d["loud"]), bool(d["has_at"]))
	if vol < 0.0:
		# konuşan duyulmayacak kadar uzaklaştı: repliğin kalanı duyulmaz
		_tts_rest.erase(key)
		if _tts_owner == key:
			_tts_owner = ""
		return
	vol *= float(Game.settings.get("voice", 1.0))
	var st: Array = TTS_STYLE.get(String(d["voice"]), [1.0, 1.0, false])
	var sentence: String = (d["q"] as Array).pop_front()
	_tts_id += 1
	_tts_live[_tts_id] = key
	_tts_owner = key
	d["id"] = _tts_id
	DisplayServer.tts_speak(_tts_text(sentence), _tts_engine_voice(bool(st[2])), clampi(int(round(vol * 100.0)), 1, 100),
		float(st[0]), float(st[1]), _tts_id, true)

## "Brennus (Galyalı, Sv.3)" gibi başlıkları da tanır.
func voice_for_name(n: String) -> String:
	if NAME_VOICES.has(n):
		return NAME_VOICES[n]
	for k in NAME_VOICES:
		if n.begins_with(k + " "):
			return NAME_VOICES[k]
	return ""

static func _has_letter(s: String) -> bool:
	for i in s.length():
		var c := s[i]
		if c.to_lower() != c.to_upper():
			return true
	return false

## Cümle bölme: gen_voices.py sentences() ile birebir aynı kural.
static func split(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	var n := text.length()
	for i in n:
		var ch := text[i]
		if ch == "\n":
			out.append(cur)
			cur = ""
			continue
		cur += ch
		if ".!?…".contains(ch) and (i + 1 >= n or " \n\t".contains(text[i + 1])):
			out.append(cur)
			cur = ""
	out.append(cur)
	var res := PackedStringArray()
	for s in out:
		var t := s.strip_edges()
		if t != "" and _has_letter(t):
			res.append(t)
	return res

func _clip(voice: String, sentence: String) -> AudioStream:
	var key := (voice + "|" + sentence).md5_text().substr(0, 12)
	var path := DIR + voice + "/" + key + ".ogg"
	if _cache.has(path):
		return _cache[path]
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	if _cache.size() > 160:
		_cache.clear()
	_cache[path] = s
	return s

func has_voice(voice: String, text: String) -> bool:
	for s in split(text):
		if _clip(voice, s):
			return true
	return false

## Repliği seslendir. `at` verilirse ses o düğümün ağzından (3B) gelir; yoksa arayüz sesi.
## `loud`: bağırma/anons için menzil artışı.
func speak(voice: String, text: String, at: Node3D = null, loud: float = 0.0) -> void:
	if voice == "" or float(Game.settings.get("voice", 1.0)) <= 0.001:
		return
	if use_tts():
		var k := "ui"
		if at and is_instance_valid(at) and at.is_inside_tree():
			k = str(at.get_instance_id())
		_tts_speak(voice, text, at if k != "ui" else null, loud, k)
		return
	var q: Array = []
	for s in split(text):
		var c := _clip(voice, s)
		if c:
			q.append(c)
	if q.is_empty():
		return
	var key := "ui"
	if at and is_instance_valid(at) and at.is_inside_tree():
		key = str(at.get_instance_id())
	stop(key)
	var p: Node
	if key != "ui":
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "Voice"
		# TTS ile aynı menzil: yakında tam ses, uzaklaştıkça ters-mesafe ile kısılır ve boğuklaşır
		p3.unit_size = 2.5 + loud * 4.0
		p3.max_distance = 30.0 + loud * 30.0
		p3.attenuation_filter_cutoff_hz = 4500.0
		p3.attenuation_filter_db = -18.0
		p3.position = Vector3(0, 1.6, 0)
		at.add_child(p3)
		p = p3
	else:
		var p2 := AudioStreamPlayer.new()
		p2.bus = "Voice"
		add_child(p2)
		p = p2
	_speaking[key] = {"p": p, "q": q}
	_next(key)

func _next(key: String) -> void:
	var d: Dictionary = _speaking.get(key, {})
	if d.is_empty():
		return
	var p: Node = d["p"]
	if not is_instance_valid(p) or not p.is_inside_tree():
		_speaking.erase(key)
		return
	var q: Array = d["q"]
	if q.is_empty():
		_speaking.erase(key)
		p.queue_free()
		return
	p.stream = q.pop_front()
	p.play()
	p.finished.connect(func():
		if _speaking.get(key, {}).get("p") == p:
			get_tree().create_timer(GAP).timeout.connect(_next.bind(key)), CONNECT_ONE_SHOT)

## Konuşmacıyı sustur (anahtar: "ui" ya da düğüm kimliği).
func stop(key: String) -> void:
	_tts_rest.erase(key)
	if _tts_owner != "" and _tts_owner == key:
		DisplayServer.tts_stop()
		_tts_owner = ""
	var d: Dictionary = _speaking.get(key, {})
	if d.is_empty():
		return
	_speaking.erase(key)
	var p: Node = d["p"]
	if is_instance_valid(p):
		p.stop()
		p.queue_free()

func stop_node(n: Node) -> void:
	if n:
		stop(str(n.get_instance_id()))

func is_speaking(n: Node = null) -> bool:
	var k := "ui" if n == null else str(n.get_instance_id())
	return _speaking.has(k) or (_tts_owner != "" and _tts_owner == k)
