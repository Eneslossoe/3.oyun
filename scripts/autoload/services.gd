extends Node
## Google Play Faturalandırma ve AdMob ödüllü reklam köprüsü (Android "LossoServices" eklentisi).
## Eklenti yoksa (PC sürümü, eklentisiz derleme) hiçbir şey taklit edilmez: durumlar
## "kullanılamaz" olarak kalır ve arayüz bunu açıkça yazar.
##
## Kurallar:
##  - VIP / paket yalnızca imzası doğrulanmış, durumu PURCHASED olan satın almayla verilir.
##  - Bekleyen (PENDING) ödemede hiçbir şey verilmez.
##  - Reklam ödülü yalnızca SDK'nın OnUserEarnedReward geri çağrısıyla verilir.
##  - Savaş sırasında (oynanış sahnesinde) reklam gösterilmez.

signal changed
signal message(text: String, ok: bool)

const TEST_REWARDED := "ca-app-pub-3940256099942544/5224354917"

var plugin: Object = null
var cfg := ConfigFile.new()

var billing_state := "unavailable" # unavailable / connecting / ready / error
var billing_note := ""
var products := {} # id -> {title, price, type, ...}
var missing_products: Array = []

var ads_state := "unavailable" # unavailable / consent / initializing / loading / ready / showing / error
var ads_note := ""
var _ad_rewarded := false
var _token_product := {} # satın alma jetonu -> ürün kimliği (tüketim sonucu için)
var _ad_retry := 0.0


func _ready() -> void:
	cfg.load("res://config/services.cfg")
	if Engine.has_singleton("LossoServices"):
		plugin = Engine.get_singleton("LossoServices")
		for s in ["billing_ready", "billing_unavailable", "products_loaded", "purchase_update", "purchase_failed",
				"acknowledge_result", "consume_result", "purchases_restored", "consent_finished", "ads_ready",
				"ad_loaded", "ad_load_failed", "ad_reward_earned", "ad_closed", "ad_show_failed"]:
			plugin.connect(s, Callable(self, "_on_" + s))
		start_billing()
		start_ads()
	else:
		billing_note = "Google Play ödemeleri yalnızca Google Play'den kurulan Android sürümünde çalışır."
		ads_note = "Ödüllü reklamlar yalnızca Android sürümünde çalışır."


func available() -> bool:
	return plugin != null


func _process(delta: float) -> void:
	if _ad_retry > 0.0:
		_ad_retry -= delta
		if _ad_retry <= 0.0 and ads_state == "error":
			load_rewarded()

# ------------------------------------------------------------------ yapılandırma

func vip_sub_id() -> String:
	return str(cfg.get_value("billing", "vip_subscription_id", "")).strip_edges()


func vip_lifetime_id() -> String:
	return str(cfg.get_value("billing", "vip_lifetime_id", "")).strip_edges()


func packs() -> Dictionary:
	return cfg.get_value("billing", "denarii_packs", {})


func is_vip_product(id: String) -> bool:
	return id != "" and (id == vip_sub_id() or id == vip_lifetime_id())


func license_key() -> String:
	return str(cfg.get_value("billing", "license_key", "")).strip_edges()


func test_ads() -> bool:
	return bool(cfg.get_value("admob", "use_test_ids", true))


func rewarded_unit() -> String:
	if test_ads():
		return TEST_REWARDED
	return str(cfg.get_value("admob", "rewarded_unit_id", "")).strip_edges()


func privacy_url() -> String:
	return str(cfg.get_value("legal", "privacy_policy_url", "")).strip_edges()

# ------------------------------------------------------------------ faturalandırma

func start_billing() -> void:
	if plugin == null:
		return
	billing_state = "connecting"
	billing_note = ""
	plugin.billingStart(license_key())
	changed.emit()


func _on_billing_ready() -> void:
	billing_state = "ready"
	billing_note = "" if license_key() != "" else "Lisans anahtarı ayarlanmadı: satın almalar doğrulanamaz."
	var inapp := PackedStringArray()
	if vip_lifetime_id() != "":
		inapp.append(vip_lifetime_id())
	for k in packs():
		inapp.append(String(k))
	if not inapp.is_empty():
		plugin.queryProducts(inapp, "inapp")
	if vip_sub_id() != "":
		plugin.queryProducts(PackedStringArray([vip_sub_id()]), "subs")
	plugin.restorePurchases()
	changed.emit()


func _on_billing_unavailable(code: int, msg: String) -> void:
	billing_state = "error"
	billing_note = "Google Play ödeme hizmetine bağlanılamadı (%d). %s" % [code, msg]
	changed.emit()


func _on_products_loaded(json: String) -> void:
	var r = JSON.parse_string(json)
	if typeof(r) != TYPE_DICTIONARY:
		return
	for pr in r.get("products", []):
		products[String(pr["id"])] = pr
	for u in r.get("unfetched", []):
		if not u in missing_products:
			missing_products.append(u)
	changed.emit()


func product_price(id: String) -> String:
	return String(products.get(id, {}).get("price", ""))


## "" = satın alınabilir; değilse nedeni.
func purchase_block_reason(id: String) -> String:
	if plugin == null:
		return billing_note
	if billing_state != "ready":
		return billing_note if billing_note != "" else "Google Play'e bağlanılıyor…"
	if not products.has(id):
		return "Bu ürün Google Play'de bulunamadı (Play Console'da \"%s\" kimliğiyle tanımlanmalı)." % id
	if is_vip_product(id) and Meta.is_vip():
		return "VIP zaten etkin"
	return ""


func buy(id: String) -> void:
	var why := purchase_block_reason(id)
	if why != "":
		message.emit(why, false)
		return
	plugin.purchase(id)


func restore() -> void:
	if plugin == null or billing_state != "ready":
		message.emit(billing_note if billing_note != "" else "Google Play'e bağlı değil.", false)
		return
	plugin.restorePurchases()


func _on_purchase_update(json: String) -> void:
	var pu = JSON.parse_string(json)
	if typeof(pu) == TYPE_DICTIONARY:
		_handle_purchase(pu, false)


func _handle_purchase(pu: Dictionary, quiet: bool) -> bool:
	var ids: Array = pu.get("products", [])
	var state := int(pu.get("state", 0))
	var token := String(pu.get("token", ""))
	if state == 2:
		if not quiet:
			message.emit("Ödeme beklemede. Onaylandığında ödülün otomatik verilecek.", true)
		return false
	if state != 1:
		return false
	if not bool(pu.get("verified", false)):
		if not quiet:
			message.emit("Satın alma doğrulanamadı; hiçbir şey verilmedi." if bool(pu.get("key_configured", false))
				else "Satın alma doğrulanamadı: lisans anahtarı ayarlanmamış (config/services.cfg).", false)
		return false
	var vip_found := false
	for id in ids:
		var pid := String(id)
		_token_product[token] = pid
		if is_vip_product(pid):
			vip_found = true
			Meta.set_vip(pid, token, pid == vip_lifetime_id())
			if not bool(pu.get("acknowledged", false)):
				plugin.acknowledge(token)
			if not quiet:
				message.emit("VIP etkinleştirildi. Teşekkürler!", true)
		elif packs().has(pid):
			# tüketilebilir: önce Play'de tüket, başarılıysa ver (çift verme olmaz)
			if not Meta.token_used(token):
				plugin.consume(token)
	return vip_found


func _on_consume_result(token: String, ok: bool, msg: String) -> void:
	if not ok:
		message.emit("Satın alma tamamlanamadı, sonra yeniden denenecek. (%s)" % msg, false)
		return
	if Meta.token_used(token):
		return
	var pid := String(_token_product.get(token, ""))
	var amount := int(packs().get(pid, 0))
	Meta.mark_token(token)
	if amount > 0:
		Meta.queue_grant("iap:" + token, amount, {}, "Satın alma: +%d denarius" % amount)
		message.emit("+%d denarius hesabına eklendi." % amount, true)



func _on_purchase_failed(product: String, code: int, msg: String) -> void:
	match code:
		1:
			message.emit("Satın alma iptal edildi.", false)
		7:
			message.emit("Bu ürün zaten sende; satın almalar geri yükleniyor…", true)
		_:
			message.emit("Satın alma başarısız (%d) %s" % [code, msg], false)
	if product != "":
		Game.crumb("satın alma başarısız: %s %d" % [product, code])


func _on_acknowledge_result(_token: String, ok: bool, msg: String) -> void:
	if not ok:
		push_warning("Services: onaylama başarısız, bir sonraki açılışta yeniden denenecek: " + msg)


func _on_purchases_restored(json: String, ok: bool) -> void:
	var arr = JSON.parse_string(json)
	if typeof(arr) != TYPE_ARRAY:
		return
	var vip_found := false
	for pu in arr:
		if typeof(pu) != TYPE_DICTIONARY:
			continue
		if _handle_purchase(pu, true):
			vip_found = true
	# yalnızca Play sorgusu başarılıysa ve VIP ürünü dönmediyse VIP kaldırılır
	if ok and not vip_found:
		Meta.clear_vip()
	changed.emit()


## Uygulamaya dönünce (ör. Play'de bekleyen ödeme onaylandıysa) satın almaları yeniden sorgula.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and plugin and billing_state == "ready":
		plugin.restorePurchases()

# ------------------------------------------------------------------ reklam

func start_ads() -> void:
	if plugin == null:
		return
	ads_state = "consent"
	ads_note = ""
	plugin.consentRequest(bool(cfg.get_value("admob", "debug_consent_eea", false)),
		str(cfg.get_value("admob", "consent_test_device_hash", "")), false)
	changed.emit()


func _on_consent_finished(can_request: bool, err: String) -> void:
	if can_request:
		if ads_state in ["consent", "error", "unavailable"]:
			ads_state = "initializing"
			plugin.adsInitialize(PackedStringArray(cfg.get_value("admob", "test_device_ids", PackedStringArray())))
	else:
		ads_state = "error"
		ads_note = "Reklam izni verilmedi%s" % ((": " + err) if err != "" else ".")
	changed.emit()


func privacy_options_required() -> bool:
	return plugin != null and plugin.privacyOptionsRequired()


func show_privacy_options() -> void:
	if plugin:
		plugin.showPrivacyOptions()


func _on_ads_ready() -> void:
	load_rewarded()


func load_rewarded() -> void:
	if plugin == null:
		return
	var unit := rewarded_unit()
	if unit == "":
		ads_state = "error"
		ads_note = "Reklam birimi kimliği ayarlanmadı (config/services.cfg)."
		changed.emit()
		return
	ads_state = "loading"
	plugin.loadRewarded(unit)
	changed.emit()


func _on_ad_loaded() -> void:
	ads_state = "ready"
	ads_note = ""
	changed.emit()


func _on_ad_load_failed(code: int, msg: String) -> void:
	ads_state = "error"
	ads_note = "Reklam yüklenemedi (%d) %s" % [code, msg]
	_ad_retry = 45.0
	changed.emit()


## "" = gösterilebilir; değilse nedeni.
func ad_block_reason() -> String:
	if plugin == null:
		return ads_note
	var sc := get_tree().current_scene
	if sc and sc.has_meta("gameplay"):
		return "Reklamlar dövüş ve oynanış sırasında gösterilmez."
	if Meta.ads_left_today() <= 0:
		return "Bugünkü reklam ödülü hakkın doldu."
	if not Game.has_save():
		return "Önce bir kariyer başlat"
	match ads_state:
		"ready":
			return ""
		"loading", "initializing":
			return "Reklam yükleniyor…"
		"consent":
			return "Gizlilik izni bekleniyor…"
		"showing":
			return "Reklam gösteriliyor…"
	return ads_note if ads_note != "" else "Reklam hazır değil."


func show_rewarded() -> void:
	var why := ad_block_reason()
	if why != "":
		message.emit(why, false)
		return
	_ad_rewarded = false
	ads_state = "showing"
	plugin.showRewarded()
	changed.emit()


func _on_ad_reward_earned(_type: String, _amount: int) -> void:
	if _ad_rewarded:
		return
	_ad_rewarded = true
	var n := Meta.grant_ad_reward()
	message.emit("+%d denarius (reklam ödülü)" % n, true)


func _on_ad_closed(rewarded: bool) -> void:
	if not rewarded and not _ad_rewarded:
		message.emit("Reklam tamamlanmadı; ödül verilmedi.", false)
	ads_state = "idle"
	load_rewarded()


func _on_ad_show_failed(code: int, msg: String) -> void:
	message.emit("Reklam gösterilemedi (%d) %s" % [code, msg], false)
	ads_state = "idle"
	load_rewarded()
