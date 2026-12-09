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
	"gladiator_a": [0.7, 0.95, false], "gladiator_b": [0.86, 1.02, false], "gladiator_c": [0.78, 0.98, false],
	"gladiator_d": [0.95, 1.06, false], "hero": [0.9, 1.04, false],
}

var _speaking := {} # anahtar -> {"p": oynatıcı, "q": [AudioStream]}
var _cache := {}
## Telefon TTS
var tts_voices: Array = [] # Türkçe motor sesleri [{name, id}]
var _tts_id := 0
## Şu an TTS ile okunan söz: {key, voice, at, has_at, loud, q: [cümle], id, narr, deadline}.
## Telefonun konuşma motoru tek kanaldır: aynı anda tek söz okunur.
var _tts_cur := {}
## Anlatıcının (sunucu) sözü sürerken bağıran NPC'nin sözü: anlatım bitince okunur (tek yer).
var _tts_after := {}

## Anlatım kuyruğu: sunucu anonsları, Doktore'nin ipuçları gibi konumsuz sözler. Bir söz asla
## yarıda kesilmez; yenisi öncekinin bitmesini bekler. Altyazı, söz başlarken gösterilir.
const NARR_MAX := 4 # bekleyen en çok söz (fazlası en eskiden düşer)
const NARR_STALE := 20.0 # bundan uzun beklemiş söz artık güncel değil: atlanır
var _narr_q: Array = [] # [{voice, text, on_start, born}]
var _narr_hold := 0.0 # sesi olmayan sözün altyazısı için anlatım bu ana dek meşgul sayılır
## Söz sırası ayırtanlar (örn. açılış lafını bekleyen arena rakibi): {kimlik: son geçerlilik anı}.
## Ayırtma sürerken kuyruktaki yeni anlatım başlamaz; o an konuşan sözünü bitirir.
var _narr_claims := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_tts_init()

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

func _process(_delta: float) -> void:
	# TTS bekçisi: bazı motorlar "bitti" bildirmez; tahmini süre aşılınca sıradakine geç
	if not _tts_cur.is_empty() and _now() > float(_tts_cur["deadline"]):
		_tts_advance()
	if not _narr_q.is_empty() and not _narr_busy() and not _claimed():
		_narr_start(_narr_q.pop_front())
	elif not _tts_after.is_empty() and _tts_cur.is_empty() and _narr_q.is_empty():
		var a := _tts_after
		_tts_after = {}
		if _now() - float(a["born"]) < 6.0:
			_tts_begin(a)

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
	call_deferred("_tts_finished", id)

func _on_tts_cancel(_id: int) -> void:
	pass # iptali yalnız biz yaparız (yerine yenisi geçtiğinde); sıradaki zaten başlatıldı

## Bir cümle bitti: sözün kalan cümlesi varsa onu (güncel uzaklıkla) okut, yoksa söz biter.
func _tts_finished(id: int) -> void:
	if _tts_cur.is_empty() or int(_tts_cur["id"]) != id:
		return
	_tts_advance()

func _tts_advance() -> void:
	if _tts_cur.is_empty():
		return
	if (_tts_cur["q"] as Array).is_empty():
		_tts_cur = {}
		return
	_tts_say_next(false)

## Tahmini okunuş süresi (saniye): altyazı süresi ve TTS bekçisi için.
static func est_duration(text: String) -> float:
	return maxf(1.2, text.length() * 0.068)

## Tamamı büyük harfle yazılmış kelimeler ("İÇTİMA", "EFES HALKI") telefon sesinde harf harf
## kısaltma gibi okunur; ilk harf büyük kalacak şekilde küçültülür ("İçtima").
## Türkçe küçük harf (I -> ı, İ -> i).
static func tr_lower(t: String) -> String:
	return t.replace("I", "ı").replace("İ", "i").to_lower()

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

## Konumlu söz TTS'e: anlatım sürüyorsa onu kesmez (bağırıyorsa ardından okunur); başka bir NPC
## konuşurken sıradan bir söz araya girmez; bağırma/diyalog öbür NPC'yi keser.
func _tts_speak(voice: String, text: String, at: Node3D, loud: float, key: String) -> void:
	var has_at := at != null
	if _tts_volume(at, loud, has_at) < 0.0:
		return # duyulmayacak kadar uzak
	var q: Array = Array(split(text))
	if q.is_empty():
		q = [text]
	var item := {"key": key, "voice": voice, "at": at, "has_at": has_at, "loud": loud, "q": q, "narr": false, "born": _now()}
	if _tts_cur.is_empty():
		_tts_begin(item)
	elif bool(_tts_cur["narr"]) or (_narr_busy() and key != "ui"):
		if loud > 0.0:
			_tts_after = item
	elif String(_tts_cur["key"]) == key or loud > 0.0 or key == "ui":
		_tts_begin(item)

func _tts_begin(item: Dictionary) -> void:
	var replacing := not _tts_cur.is_empty()
	_tts_cur = item
	_tts_cur["id"] = 0
	_tts_cur["deadline"] = _now() + 30.0
	_tts_say_next(replacing)

func _tts_say_next(interrupt: bool) -> void:
	var d := _tts_cur
	var at: Node3D = d["at"] if is_instance_valid(d["at"]) else null
	var vol := _tts_volume(at, float(d["loud"]), bool(d["has_at"]))
	if vol < 0.0:
		# konuşan duyulmayacak kadar uzaklaştı: sözün kalanı duyulmaz
		_tts_cur = {}
		if interrupt:
			DisplayServer.tts_stop()
		return
	vol *= float(Game.settings.get("voice", 1.0))
	var st: Array = TTS_STYLE.get(String(d["voice"]), [1.0, 1.0, false])
	var sentence: String = (d["q"] as Array).pop_front()
	_tts_id += 1
	d["id"] = _tts_id
	d["deadline"] = _now() + est_duration(sentence) / maxf(0.5, float(st[1])) * 1.8 + 2.5
	DisplayServer.tts_speak(_tts_text(sentence), _tts_engine_voice(bool(st[2])), clampi(int(round(vol * 100.0)), 1, 100),
		float(st[0]), float(st[1]), _tts_id, interrupt)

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

func _clips(voice: String, text: String) -> Array:
	var q: Array = []
	for s in split(text):
		var c := _clip(voice, s)
		if c:
			q.append(c)
	return q

## Sözün seslendirme süresi (hazır kayıtların toplamı; yoksa tahmin).
func line_duration(voice: String, text: String) -> float:
	if use_tts():
		return est_duration(text)
	var t := 0.0
	for c in _clips(voice, text):
		t += (c as AudioStream).get_length() + GAP
	return t if t > 0.0 else est_duration(text)

## Repliği seslendir. `at` verilirse ses o düğümün ağzından (3B) gelir; yoksa arayüz sesi
## (diyalog penceresi: yeni söz öncekini keser). `loud`: bağırma/anons için menzil artışı.
func speak(voice: String, text: String, at: Node3D = null, loud: float = 0.0) -> void:
	if voice == "" or float(Game.settings.get("voice", 1.0)) <= 0.001:
		return
	var key := "ui"
	if at and is_instance_valid(at) and at.is_inside_tree():
		key = str(at.get_instance_id())
	if use_tts():
		_tts_speak(voice, text, at if key != "ui" else null, loud, key)
		return
	var q := _clips(voice, text)
	if q.is_empty():
		return
	_play(key, q, at if key != "ui" else null, loud)

func _play(key: String, q: Array, at: Node3D, loud: float) -> void:
	stop(key)
	var p: Node
	if at != null:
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

## Konumsuz anlatım (sunucu anonsu, ipucu): sırayla seslendirilir, hiçbiri öbürünü kesmez.
## `on_start(süre)` söz başlarken çağrılır (altyazı o an gösterilsin); ses kapalıysa ya da
## kaydı yoksa yine çağrılır. Sözün sesi olmasa da altyazısı okunsun diye anlatım bir süre
## meşgul sayılır.
func narrate(voice: String, text: String, on_start: Callable = Callable()) -> void:
	var item := {"voice": voice, "text": text, "on_start": on_start, "born": _now()}
	if not _narr_busy() and _narr_q.is_empty() and not _claimed():
		_narr_start(item)
		return
	_narr_q.append(item)
	while _narr_q.size() > NARR_MAX:
		_narr_q.pop_front()

func _narr_start(item: Dictionary) -> void:
	if _now() - float(item["born"]) > NARR_STALE:
		return # çok beklemiş: atla (sıradaki bir sonraki karede başlar)
	var voice: String = item["voice"]
	var text: String = item["text"]
	var dur := est_duration(text)
	var voiced := voice != "" and float(Game.settings.get("voice", 1.0)) > 0.001
	if voiced and use_tts():
		var q: Array = Array(split(text))
		if q.is_empty():
			q = [text]
		if not _tts_cur.is_empty():
			DisplayServer.tts_stop() # konuşan bir NPC olabilir: anlatım önceliklidir
			_tts_cur = {}
		_tts_begin({"key": "ui", "voice": voice, "at": null, "has_at": false, "loud": 0.0, "q": q, "narr": true, "born": _now()})
	elif voiced:
		var q := _clips(voice, text)
		if not q.is_empty():
			var t := 0.0
			for c in q:
				t += (c as AudioStream).get_length() + GAP
			dur = t
			_play("ui", q, null, 0.0)
	# sesi olmayan (ya da kısmen olan) söz: altyazısı okunana dek sıradaki beklesin
	_narr_hold = _now() + minf(dur, est_duration(text)) * 0.85
	var cb: Callable = item["on_start"]
	if cb.is_valid():
		cb.call(dur)

func _narr_busy() -> bool:
	if _now() < _narr_hold:
		return true
	if _speaking.has("ui"):
		return true
	return not _tts_cur.is_empty() and bool(_tts_cur["narr"])

## Anlatım sürüyor ya da sırada söz var.
func narrating() -> bool:
	return _narr_busy() or not _narr_q.is_empty()

## Şu an bir anlatım sözü okunuyor mu (sıradakiler sayılmaz).
func narration_playing() -> bool:
	return _narr_busy()

## Söz sırası ayırt: o an okunan anlatım bitince sıradaki anlatım `id` konuşana dek bekler
## (en çok `max_wait` saniye).
func claim_gap(id: int, max_wait: float = 12.0) -> void:
	_narr_claims[id] = _now() + max_wait

## Ayırtmayı bırak; `hold` > 0 ise anlatım o kadar daha bekler (konuşanın sözü bitsin).
func release_gap(id: int, hold: float = 0.0) -> void:
	_narr_claims.erase(id)
	if hold > 0.0:
		_narr_hold = maxf(_narr_hold, _now() + hold)

func _claimed() -> bool:
	if _narr_claims.is_empty():
		return false
	var t := _now()
	for k in _narr_claims.keys():
		if float(_narr_claims[k]) < t:
			_narr_claims.erase(k)
	return not _narr_claims.is_empty()

## Anlatım kuyruğunu boşalt (sahne değişirken: eski sahnenin anonsları yenisinde okunmasın).
func clear_narration() -> void:
	_narr_q.clear()
	_narr_claims.clear()
	_narr_hold = 0.0
	stop("ui")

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
			get_tree().create_timer(GAP, true).timeout.connect(_next.bind(key)), CONNECT_ONE_SHOT)

## Konuşmacıyı sustur (anahtar: "ui" ya da düğüm kimliği).
func stop(key: String) -> void:
	if not _tts_cur.is_empty() and String(_tts_cur["key"]) == key:
		DisplayServer.tts_stop()
		_tts_cur = {}
	if not _tts_after.is_empty() and String(_tts_after["key"]) == key:
		_tts_after = {}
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

## n verilmezse: anlatıcı (konumsuz ses) konuşuyor mu / sırada sözü var mı.
func is_speaking(n: Node = null) -> bool:
	if n == null:
		return narrating()
	var k := str(n.get_instance_id())
	return _speaking.has(k) or (not _tts_cur.is_empty() and String(_tts_cur["key"]) == k)
