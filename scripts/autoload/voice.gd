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
	"Fırıncı Myrtale": "myrtale", "Herbalist Nikandros": "nikandros",
	"Demirci Hephaistion": "hephaistion", "Şarapçı Lydia": "lydia",
}

var _speaking := {} # anahtar -> {"p": oynatıcı, "q": [AudioStream]}
var _cache := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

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
		p3.unit_size = 5.0 + loud * 3.0
		p3.max_distance = 35.0 + loud * 15.0
		p3.attenuation_filter_cutoff_hz = 9000.0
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
	return _speaking.has("ui" if n == null else str(n.get_instance_id()))
