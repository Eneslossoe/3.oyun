extends Node
## Hesap düzeyi kalıcı veriler (kariyerden bağımsız): VIP hakkı, günlük ödül serisi ve geçmişi,
## ödüllü reklam sayacı, bekleyen ödüller. Para (denarius) kariyer profilinde durur; buradan
## verilen her ödül önce "bekleyen" olarak kaydedilir, sonra profile tek seferlik kimlikle işlenir.
## Böylece uygulama yarıda kapansa da ödül ne kaybolur ne de iki kez verilir.
##
## Saat güvenliği: günlük ödül yalnızca internetten alınan saatle (HTTPS Date başlığı) verilir;
## cihaz saatini ileri/geri almak bir şey kazandırmaz.

signal changed
signal time_synced(ok: bool)

const PATH := "user://losso_meta.json"
const TIME_URLS := ["https://www.google.com/generate_204", "https://clients3.google.com/generate_204"]
const HISTORY_MAX := 30
const SUB_GRACE_SEC := 3 * 86400 # abonelik doğrulanamazsa (çevrimdışı) VIP bu kadar süre korunur

var d: Dictionary = {}
var cfg := ConfigFile.new()

var _net_unix := 0.0
var _net_ticks := 0
var _http: HTTPRequest
var _url_i := 0
var time_state := "pending" # pending / ok / failed


func _ready() -> void:
	cfg.load("res://config/services.cfg")
	_load()
	_http = HTTPRequest.new()
	_http.timeout = 8.0
	add_child(_http)
	_http.request_completed.connect(_on_time)
	sync_time()


func _defaults() -> Dictionary:
	return {
		"vip": {"active": false, "product": "", "token": "", "verified_unix": 0, "lifetime": false},
		"daily": {"streak": 0, "last_day": -1, "history": []},
		"ads": {"day": -1, "count": 0},
		"pending": [],
		"tokens": [],
	}


func _load() -> void:
	d = _defaults()
	var got := SaveIO.read_json(PATH)
	for k in got:
		if d.has(k) and typeof(got[k]) == typeof(d[k]):
			d[k] = got[k]


func _save() -> bool:
	return SaveIO.write_json(PATH, d)

# ------------------------------------------------------------------ güvenilir saat

func sync_time() -> void:
	if time_state == "ok":
		return
	time_state = "pending"
	_url_i = 0
	_request_time()


func _request_time() -> void:
	if _http.request(TIME_URLS[_url_i], [], HTTPClient.METHOD_HEAD) != OK:
		_on_time(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())


func _on_time(result: int, _code: int, headers: PackedStringArray, _body: PackedByteArray) -> void:
	var t := -1.0
	if result == HTTPRequest.RESULT_SUCCESS:
		for h in headers:
			if h.to_lower().begins_with("date:"):
				t = parse_http_date(h.substr(5).strip_edges())
	if t > 0.0:
		_net_unix = t
		_net_ticks = Time.get_ticks_msec()
		time_state = "ok"
		time_synced.emit(true)
		changed.emit()
		return
	_url_i += 1
	if _url_i < TIME_URLS.size():
		_request_time()
	else:
		time_state = "failed"
		time_synced.emit(false)
		changed.emit()


## "Wed, 09 Dec 2026 18:04:05 GMT" -> unix saniye (hata: -1)
static func parse_http_date(s: String) -> float:
	const MONTHS := ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
	var parts := s.replace(",", "").split(" ", false)
	if parts.size() < 5:
		return -1.0
	var mi := MONTHS.find(parts[2].to_lower().left(3))
	var hms := parts[4].split(":")
	if mi < 0 or hms.size() != 3 or not parts[1].is_valid_int() or not parts[3].is_valid_int():
		return -1.0
	return float(Time.get_unix_time_from_datetime_dict({
		"year": int(parts[3]), "month": mi + 1, "day": int(parts[1]),
		"hour": int(hms[0]), "minute": int(hms[1]), "second": int(hms[2]),
	}))


func time_trusted() -> bool:
	return _net_unix > 0.0


## İnternetten doğrulanmış şimdiki zaman (yoksa -1).
func now_unix() -> float:
	if not time_trusted():
		return -1.0
	return _net_unix + float(Time.get_ticks_msec() - _net_ticks) / 1000.0


func today() -> int:
	var n := now_unix()
	return int(floor(n / 86400.0)) if n > 0.0 else -1

# ------------------------------------------------------------------ bekleyen ödüller

## Ödülü kaydet ve (kariyer varsa) hemen işle. id benzersiz olmalı.
func queue_grant(id: String, denarii: int, items: Dictionary = {}, reason: String = "") -> void:
	for g in d["pending"]:
		if g["id"] == id:
			return
	(d["pending"] as Array).append({"id": id, "denarii": denarii, "items": items, "reason": reason})
	_save()
	apply_pending()


func pending_count() -> int:
	return (d["pending"] as Array).size()


## Bekleyen ödülleri yüklü kariyere işler (kariyer yoksa bekler).
func apply_pending() -> void:
	if (d["pending"] as Array).is_empty() or not Game.has_save() or Game.p.is_empty():
		return
	var applied: Array = Game.p.get("grants", [])
	var done := []
	for g in d["pending"]:
		if not String(g["id"]) in applied:
			if int(g["denarii"]) > 0:
				Game.add_money(int(g["denarii"]))
			var inv: Dictionary = Game.p["inventory"]
			for it in (g.get("items", {}) as Dictionary):
				inv[it] = int(inv.get(it, 0)) + int(g["items"][it])
			applied.append(String(g["id"]))
			if String(g.get("reason", "")) != "":
				Game.notify.emit(String(g["reason"]), Color(1, 0.85, 0.4))
		done.append(g)
	while applied.size() > 200:
		applied.pop_front()
	Game.p["grants"] = applied
	Game.save_game(true)
	for g in done:
		(d["pending"] as Array).erase(g)
	_save()
	changed.emit()

# ------------------------------------------------------------------ VIP

func is_vip() -> bool:
	var v: Dictionary = d["vip"]
	if not v.get("active", false):
		return false
	if v.get("lifetime", false):
		return true
	# abonelik: son doğrulamadan bu yana süre (çevrimdışı tolerans)
	var now := now_unix()
	if now < 0.0:
		now = Time.get_unix_time_from_system()
	return now - float(v.get("verified_unix", 0)) < SUB_GRACE_SEC


func vip_xp_bonus() -> float:
	return float(cfg.get_value("vip", "xp_bonus_pct", 10)) / 100.0


func vip_daily_bonus() -> int:
	return int(cfg.get_value("vip", "daily_bonus_denarii", 100))


## Yalnızca Services, imzası doğrulanmış bir Play satın alması için çağırır.
func set_vip(product: String, token: String, lifetime: bool) -> void:
	var now := now_unix()
	d["vip"] = {"active": true, "product": product, "token": token,
		"verified_unix": now if now > 0.0 else Time.get_unix_time_from_system(), "lifetime": lifetime}
	_save()
	changed.emit()


## Play'den başarılı bir sorgu VIP ürünü döndürmediyse (abonelik bitti / iade).
func clear_vip() -> void:
	if not d["vip"].get("active", false):
		return
	d["vip"] = _defaults()["vip"]
	_save()
	changed.emit()


func token_used(token: String) -> bool:
	return token in d["tokens"]


func mark_token(token: String) -> void:
	if token_used(token):
		return
	(d["tokens"] as Array).append(token)
	while (d["tokens"] as Array).size() > 100:
		(d["tokens"] as Array).pop_front()
	_save()

# ------------------------------------------------------------------ günlük ödül

## "" = alınabilir; değilse nedeni.
func daily_block_reason() -> String:
	if not Game.has_save():
		return "Önce bir kariyer başlat"
	if not time_trusted():
		return "Saat doğrulanamadı — internet bağlantısı gerekli" if time_state == "failed" else "Saat doğrulanıyor…"
	if today() <= int(d["daily"]["last_day"]):
		return "Bugünün ödülü alındı"
	return ""


## Bir sonraki talepte seri kaçıncı gün olacak (1..)
func next_streak() -> int:
	var dd: Dictionary = d["daily"]
	var t := today()
	if t >= 0 and int(dd["last_day"]) >= 0 and t == int(dd["last_day"]) + 1:
		return int(dd["streak"]) + 1
	if t >= 0 and t == int(dd["last_day"]):
		return int(dd["streak"])
	return 1


func streak() -> int:
	var dd: Dictionary = d["daily"]
	var t := today()
	if t >= 0 and t > int(dd["last_day"]) + 1:
		return 0 # seri kırıldı
	return int(dd["streak"])


func seconds_to_next_day() -> int:
	var n := now_unix()
	if n < 0.0:
		return -1
	return int((floor(n / 86400.0) + 1.0) * 86400.0 - n)


func claim_daily() -> String:
	var why := daily_block_reason()
	if why != "":
		return why
	var dd: Dictionary = d["daily"]
	var day := today()
	var s := next_streak()
	var r: Dictionary = DB.DAILY_REWARDS[(s - 1) % DB.DAILY_REWARDS.size()]
	var bonus := vip_daily_bonus() if is_vip() else 0
	var items := {}
	if r.has("item"):
		items[r["item"]] = 1
	# önce talep kaydı (yeniden başlatma ile tekrar alınamaz), sonra ödül işlenir
	dd["streak"] = s
	dd["last_day"] = day
	var hist: Array = dd["history"]
	hist.push_front({"day": day, "streak": s, "denarii": int(r["denarii"]), "vip": bonus, "item": r.get("item", "")})
	while hist.size() > HISTORY_MAX:
		hist.pop_back()
	if not _save():
		return "Kayıt yazılamadı"
	queue_grant("daily:%d" % day, int(r["denarii"]) + bonus, items, "Günlük ödül: %d. gün" % s)
	changed.emit()
	return "OK"


func history() -> Array:
	return d["daily"]["history"]

# ------------------------------------------------------------------ ödüllü reklam

func ad_day() -> int:
	var t := today()
	return t if t >= 0 else int(floor(Time.get_unix_time_from_system() / 86400.0))


func ads_left_today() -> int:
	var limit := int(cfg.get_value("admob", "daily_ad_limit", 5))
	var a: Dictionary = d["ads"]
	if int(a["day"]) != ad_day():
		return limit
	return maxi(0, limit - int(a["count"]))


func ad_reward_amount() -> int:
	return int(cfg.get_value("admob", "reward_denarii", 150))


## Yalnızca reklam SDK'sının ödül geri çağrısında (OnUserEarnedReward) çağrılır.
func grant_ad_reward() -> int:
	var a: Dictionary = d["ads"]
	var day := ad_day()
	if int(a["day"]) != day:
		a["day"] = day
		a["count"] = 0
	a["count"] = int(a["count"]) + 1
	var amount := ad_reward_amount()
	queue_grant("ad:%d:%d:%d" % [day, int(a["count"]), Time.get_ticks_usec()], amount, {}, "Reklam ödülü")
	return amount
