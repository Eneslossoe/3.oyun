extends Node
## Oyun durumu: oyuncu profili, ihtiyaçlar, zaman, görevler, kayıt, sahne geçişleri.

signal stats_changed
signal notify(text: String, color: Color)
signal subtitle(speaker: String, text: String, time: float)
signal level_up(new_level: int)
signal day_started(day: int)
signal phase_changed(phase: String)
## Büyük ekran duyurusu ("Antrenman Tamamlandı! +20 Deneyim", "Yeni Yetenek")
signal banner(title: String, sub: String)

const SAVE_PATH := "user://ludus_save.json"
const SETTINGS_PATH := "user://ludus_settings.json"
const GAME_MINUTES_PER_SEC := 2.0 # 1 oyun günü = 12 gerçek dakika

var p: Dictionary = {} # oyuncu profili
var settings := {"sens": 1.0, "quality": 1, "music": 0.7, "sfx": 0.9, "voice": 1.0, "invert_y": false}
var time_min := 6.0 * 60.0 # günün dakikası
var paused_time := false
var current_phase := ""
var in_arena := false
var tournament: Dictionary = {}
var tournament_round := 0
var rollcall_done_today := false
var last_scene := ""
var spawn_tag := "" # sahneye girince hangi noktada doğulacak

var _fade: ColorRect
var _fade_layer: CanvasLayer
var _need_timer := 0.0

## Telefonda tam ekran (sürükleyici kip): durum çubuğu ve gezinme çubuğu gizlenir.
## Not: Android'de "--fullscreen" ile açılınca motor kipi zaten tam ekran sayar ve çubukları gizleme
## komutunu hiç göndermez (oyun çubukların altına çizilir, saat/pil üstte kalır). Kipi önce
## pencereye alıp sonra tam ekrana geçirmek gizlemeyi zorlar. Açılıştan biraz sonra ve uygulamaya
## geri dönüldüğünde bir kez yapılır.
func _immersive() -> void:
	if not OS.has_feature("mobile"):
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_RESUMED:
			crumb("uygulamaya dönüldü")
			_immersive_later(0.4)
		NOTIFICATION_APPLICATION_PAUSED:
			crumb("~arka plana alındı")
		NOTIFICATION_WM_CLOSE_REQUEST:
			crumb("~çıkış")

var _imm_pending := false

func _immersive_later(delay: float) -> void:
	if _imm_pending or not OS.has_feature("mobile") or not is_inside_tree():
		return
	_imm_pending = true
	await get_tree().create_timer(delay, true, false, true).timeout
	_imm_pending = false
	_immersive()

# ---------------------------------------------------------------- kara kutu
## Telefonda çökmeyi teşhis için: önemli adımlar user://crumbs.log'a anında yazılır. "~" ile
## başlayan satır temiz durumdur (arka plan, çıkış). Bir sonraki açılışta son satır temiz değilse
## oyun çökmüştür: son adımlar ve önceki günlükteki hata satırları ana menüde gösterilir.
const CRUMB_PATH := "user://crumbs.log"
var _crumb_f: FileAccess
var _crumb_n := 0
## Önceki oturum çöktüyse: [son adımlar..., "--", hata satırları...]
var last_crash := PackedStringArray()
## Çökme sahne kurulurken/ilk çizimde olduysa grafik kalitesi düşürüldü (menüde bildirilir).
var crash_lowered_quality := false

func _crumbs_init() -> void:
	if FileAccess.file_exists(CRUMB_PATH):
		var lines := FileAccess.get_file_as_string(CRUMB_PATH).strip_edges().split("\n", false)
		if lines.size() > 0 and not lines[lines.size() - 1].substr(lines[lines.size() - 1].find(" ") + 1).begins_with("~"):
			last_crash = lines.slice(maxi(0, lines.size() - 12))
			var errs := _prev_log_errors()
			if not errs.is_empty():
				last_crash.append("--")
				last_crash.append_array(errs)
	_crumb_f = FileAccess.open(CRUMB_PATH, FileAccess.WRITE)
	if not last_crash.is_empty():
		var last := ""
		for l in last_crash:
			if l == "--":
				break
			last = l
		for k in ["sahne", "kuruluyor", "kuruldu", "şehir", "insanlar", "kişi:", "dövüşçü:", "oyuncu", "hazır"]:
			if last.contains(k):
				crash_lowered_quality = true
				break
	crumb("açılış %s %s %s" % [ProjectSettings.get_setting("application/config/version", ""), OS.get_name(), OS.get_model_name()])

## Önceki oturumun günlük dosyasındaki son hata satırları (motor günlüğü açılışta döndürülür).
func _prev_log_errors() -> PackedStringArray:
	var out := PackedStringArray()
	var dir := "user://logs"
	if not DirAccess.dir_exists_absolute(dir):
		return out
	var files := Array(DirAccess.get_files_at(dir)).filter(func(f): return f.begins_with("godot") and f != "godot.log")
	if files.is_empty():
		return out
	files.sort()
	var txt := FileAccess.get_file_as_string(dir + "/" + String(files[files.size() - 1]))
	for l in txt.split("\n"):
		if l.contains("ERROR") or l.contains("SCRIPT") or l.contains("CrashHandler") or l.contains("signal") or l.contains("FATAL"):
			out.append(l.strip_edges().left(140))
	return out.slice(maxi(0, out.size() - 8))

func crumb(text: String) -> void:
	if _crumb_f == null:
		return
	_crumb_n += 1
	if _crumb_n > 600:
		# dosya büyümesin: baştan aç
		_crumb_f = FileAccess.open(CRUMB_PATH, FileAccess.WRITE)
		_crumb_n = 0
	_crumb_f.store_line("%.1f %s" % [Time.get_ticks_msec() / 1000.0, text])
	_crumb_f.flush()

func _exit_tree() -> void:
	crumb("~çıkış")
	City.clear_cache()
	FPHand._mesh_cache.clear()

## Ad değişikliği (Ludus Ephesius → Losso-i Ludus): masaüstünde kullanıcı klasörü de değişti;
## yeni klasörde kayıt yoksa eski klasördeki kayıt, ayar ve meta dosyalarını kopyala (eskiler silinmez).
func _migrate_user_dir() -> void:
	if OS.has_feature("android") or OS.has_feature("web") or OS.has_feature("ios"):
		return
	var cur := OS.get_user_data_dir()
	var old := cur.get_base_dir().path_join("Ludus Ephesius- Efes Gladyatörleri")
	if cur == old or FileAccess.file_exists(SAVE_PATH) or not DirAccess.dir_exists_absolute(old):
		return
	for f in ["ludus_save.json", "ludus_save.json.bak", "ludus_settings.json", "losso_meta.json"]:
		var src := old.path_join(f)
		if FileAccess.file_exists(src):
			DirAccess.copy_absolute(src, cur.path_join(f))

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_migrate_user_dir()
	_crumbs_init()
	_immersive_later(0.5)
	_setup_input()
	_load_settings()
	if crash_lowered_quality:
		if int(settings.get("quality", 1)) > 0:
			settings["quality"] = 0
			save_settings()
		else:
			crash_lowered_quality = false
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	add_child(_fade_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_fade)
	new_profile("Gladyatör", "trak")

# ---------------------------------------------------------------- girdi
func _setup_input() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE], "sprint": [KEY_SHIFT], "dodge": [KEY_Q, KEY_CTRL],
		"interact": [KEY_E, KEY_F], "pause": [KEY_ESCAPE], "character": [KEY_C, KEY_TAB],
		"attack_key": [KEY_J], "block_key": [KEY_K],
	}
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for k in keys[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)
	for a in ["attack", "block"]:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
	var lm := InputEventMouseButton.new()
	lm.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("attack", lm)
	var rm := InputEventMouseButton.new()
	rm.button_index = MOUSE_BUTTON_RIGHT
	InputMap.action_add_event("block", rm)

# ---------------------------------------------------------------- profil
func new_profile(pname: String, origin: String) -> void:
	p = _profile_template(pname, origin)
	p["hp"] = max_hp()
	time_min = 6.0 * 60.0 + 30.0
	rollcall_done_today = false
	generate_tasks()

## Yeni profilin tüm alanları (eski kayıtlarda eksik alanlar buradan tamamlanır).
func _profile_template(pname: String, origin: String) -> Dictionary:
	var o: Dictionary = DB.ORIGINS.get(origin, DB.ORIGINS["trak"])
	return {
		"name": pname, "origin": origin, "level": 1, "xp": 0, "points": 0,
		"str": 3 + int(o["str"]), "agi": 3 + int(o["agi"]), "end": 3 + int(o["end"]), "tec": 3 + int(o["tec"]),
		"stat_xp": {"str": 0.0, "agi": 0.0, "end": 0.0, "tec": 0.0},
		"hp": 100.0, "stamina": 100.0, "energy": 100.0, "hunger": 85.0, "bladder": 10.0,
		"denarii": 15, "fame": 0, "trust": 10, "day": 1,
		"inventory": {"bread": 1},
		"owned": ["fists", "none", "rags"],
		"weapon": "fists", "shield": "none", "armor": "rags",
		"tasks": [], "wins": 0, "losses": 0, "spar_wins": 0,
		"tournaments_won": [], "freed": false, "intro_seen": false,
		"class": "tiro", "upgrades": {}, "grants": [],
		"cosmetics": DB.COSMETIC_DEFAULT.values(), "look": DB.COSMETIC_DEFAULT.duplicate(),
	}

func max_hp() -> float:
	return (80.0 + float(p.get("end", 3)) * 10.0 + float(p.get("level", 1)) * 4.0) * float(player_class().get("hp", 1.0))

# ---------------------------------------------------------------- sınıf, geliştirme, kozmetik
## Üçüncü şahıs gövde modeli ve rengi: sınıf seçildiyse sınıfın modeli, acemide zırha göre.
static func body_model_for(cls: String, armor: String) -> Array:
	var c: Dictionary = DB.CLASSES.get(cls, {})
	if cls != "tiro" and String(c.get("model", "")) != "":
		return [String(c["model"]), Color.WHITE]
	match armor:
		"murmillo":
			return ["murmillo", Color.WHITE]
		"hoplomachus", "bronze":
			return ["hoplo", Color.WHITE]
		"spartan":
			return ["hoplo", Color(1.0, 0.75, 0.7)]
		"champion":
			return ["hoplo", Color(1.0, 0.9, 0.6)]
	return ["tiro", Color.WHITE]

func body_model() -> Array:
	return body_model_for(String(p.get("class", "tiro")), String(p.get("armor", "rags")))

## Kuşanılan silah/kalkanın kozmetikli görselleri.
func weapon_visual(id: String = "") -> Node3D:
	return Gear.weapon(id if id != "" else eq_weapon(), look_color("weapon_finish"))

func shield_visual(id: String = "", fp: bool = false) -> Node3D:
	return Gear.shield(id if id != "" else eq_shield(), fp, look_color("shield_paint"))

## Kozmetik görünüm anahtarı (değişince görseller yeniden kurulur).
func look_key() -> String:
	return "%s|%s|%s|%s" % [p.get("class", "tiro"), look("weapon_finish"), look("shield_paint"), look("costume")]

func player_class() -> Dictionary:
	return DB.CLASSES.get(String(p.get("class", "tiro")), DB.CLASSES["tiro"])

## Sınıf açık mı: "" = açık, değilse nedeni.
func class_lock(id: String) -> String:
	var c: Dictionary = DB.CLASSES.get(id, {})
	if c.is_empty():
		return "Yok"
	if c.get("soon", false):
		return "Yakında"
	if int(p.get("level", 1)) < int(c["lv"]):
		return "Seviye %d gerekli" % int(c["lv"])
	return ""

func set_class(id: String) -> String:
	var why := class_lock(id)
	if why != "":
		return why
	var frac := float(p.get("hp", 1.0)) / maxf(1.0, max_hp())
	p["class"] = id
	p["hp"] = max_hp() * frac
	save_game(true)
	stats_changed.emit()
	return "OK"

## Sınıf ve teçhizatla toplam değerler (kadro/teçhizat ekranları için, 0..100'e yakın ölçek).
func class_stats(cls_id: String) -> Dictionary:
	var c: Dictionary = DB.CLASSES.get(cls_id, DB.CLASSES["tiro"])
	var base_hp := 80.0 + float(p.get("end", 3)) * 10.0 + float(p.get("level", 1)) * 4.0
	var w := DB.item(String(p.get("weapon", "fists")))
	var dmg := float(w.get("dmg", 5)) * item_mult(String(p.get("weapon", "fists"))) * (1.0 + float(p.get("str", 3)) * 0.07)
	var arm := float(DB.item(String(p.get("armor", "rags"))).get("armor", 0)) * item_mult(String(p.get("armor", "rags")))
	var blk := float(DB.item(String(p.get("shield", "none"))).get("block", 0.2)) * item_mult(String(p.get("shield", "none")))
	return {
		"health": base_hp * float(c["hp"]),
		"attack": dmg * float(c["atk"]),
		"defense": (arm + blk * 40.0) * float(c["def"]),
		"speed": (0.85 + float(p.get("agi", 3)) * 0.03) * float(c["spd"]) * 100.0,
	}

func item_level(id: String) -> int:
	return int((p.get("upgrades", {}) as Dictionary).get(id, 0))

func item_mult(id: String) -> float:
	return 1.0 + DB.UPGRADE_STEP * item_level(id)

func upgrade_item(id: String) -> String:
	var it := DB.item(id)
	if it.is_empty() or not String(it.get("type", "")) in ["weapon", "shield", "armor"] or id in ["fists", "none", "rags"]:
		return "Bu eşya geliştirilemez"
	if not id in p.get("owned", []):
		return "Önce satın almalısın"
	var lv := item_level(id)
	if lv >= DB.UPGRADE_MAX:
		return "En yüksek seviyede"
	var cost := DB.upgrade_cost(id, lv)
	if int(p["denarii"]) < cost:
		return "Yeterli denarius yok"
	p["denarii"] = int(p["denarii"]) - cost
	var up: Dictionary = p.get("upgrades", {})
	up[id] = lv + 1
	p["upgrades"] = up
	Sfx.play("equip")
	save_game(true)
	stats_changed.emit()
	return "OK"

func has_cosmetic(id: String) -> bool:
	var c: Dictionary = DB.COSMETICS.get(id, {})
	if c.is_empty():
		return false
	if c.get("vip", false):
		return Meta.is_vip()
	return id in p.get("cosmetics", []) or int(c.get("price", 0)) == 0

func buy_cosmetic(id: String) -> String:
	var c: Dictionary = DB.COSMETICS.get(id, {})
	if c.is_empty():
		return "Yok"
	if has_cosmetic(id):
		return "Zaten sende var"
	if c.get("vip", false):
		return "Yalnızca VIP"
	if int(p["denarii"]) < int(c["price"]):
		return "Yeterli denarius yok"
	p["denarii"] = int(p["denarii"]) - int(c["price"])
	var own: Array = p.get("cosmetics", [])
	own.append(id)
	p["cosmetics"] = own
	(p["look"] as Dictionary)[c["slot"]] = id
	Sfx.play("coin")
	save_game(true)
	stats_changed.emit()
	return "OK"

func set_look(id: String) -> void:
	if not has_cosmetic(id):
		return
	(p["look"] as Dictionary)[DB.COSMETICS[id]["slot"]] = id
	save_game(true)
	stats_changed.emit()

## Bu yuvada kuşanılan kozmetik (VIP bittiyse VIP kozmetiği varsayılana döner).
func look(slot: String) -> String:
	var id := String((p.get("look", {}) as Dictionary).get(slot, DB.COSMETIC_DEFAULT[slot]))
	if not has_cosmetic(id):
		id = DB.COSMETIC_DEFAULT[slot]
	return id

func look_color(slot: String) -> Color:
	return DB.COSMETICS[look(slot)]["color"]

func max_stamina() -> float:
	var base := 70.0 + float(p.get("end", 3)) * 5.0 + float(p.get("agi", 3)) * 3.0
	var e: float = p.get("energy", 100.0)
	if e < 30.0:
		base *= 0.6 + e / 75.0
	return base

## Kentte silah taşınmaz: teçhizat kent kapısında emanete bırakılır (kayıtlı teçhizat değişmez).
var weapons_stowed := false

func set_weapons_stowed(on: bool) -> void:
	if weapons_stowed == on:
		return
	weapons_stowed = on
	stats_changed.emit()

## Şu an elde olan silah/kalkan kimliği (emanetteyse yumruk / kalkansız).
func eq_weapon() -> String:
	return "fists" if weapons_stowed else String(p.get("weapon", "fists"))

func eq_shield() -> String:
	return "none" if weapons_stowed else String(p.get("shield", "none"))

func weapon() -> Dictionary:
	return DB.item(eq_weapon())

func shield() -> Dictionary:
	return DB.item(eq_shield())

func armor_value() -> float:
	return float(DB.item(p.get("armor", "rags")).get("armor", 0)) * item_mult(String(p.get("armor", "rags")))

func attack_damage(heavy: bool) -> float:
	var w := weapon()
	var d: float = float(w.get("dmg", 8)) * item_mult(eq_weapon()) * float(player_class().get("atk", 1.0)) * (1.0 + float(p["str"]) * 0.07)
	if heavy:
		d *= 1.8
	# yorgun kol zayıf vurur
	if float(p.get("stamina", 100.0)) < 15.0:
		d *= 0.7
	return d * randf_range(0.9, 1.1)

func attack_speed() -> float:
	return float(weapon().get("speed", 1.0)) * (0.85 + float(p["agi"]) * 0.03)

func block_factor() -> float:
	return clampf(float(shield().get("block", 0.4)) * item_mult(eq_shield()) + float(p["tec"]) * 0.012, 0.0, 0.95)

func damage_reduction() -> float:
	var a := armor_value() * float(player_class().get("def", 1.0))
	return a / (a + 60.0)

func rank_name() -> String:
	return DB.rank_for_level(p["level"])["tr"]

func add_xp(amount: int, why: String = "") -> void:
	if Meta.is_vip() and amount > 0:
		amount = int(round(amount * (1.0 + Meta.vip_xp_bonus())))
	p["xp"] += amount
	if why != "":
		notify.emit("+%d TP  %s" % [amount, why], Color(1, 0.85, 0.4))
	while p["xp"] >= DB.xp_needed(p["level"]):
		p["xp"] -= DB.xp_needed(p["level"])
		p["level"] += 1
		p["points"] += 2
		p["hp"] = max_hp()
		level_up.emit(p["level"])
		if gift_pending() != "":
			notify.emit("Doktore seni çağırıyor! Kürsüye git.", Color(1, 0.8, 0.4))
		notify.emit("SEVİYE %d! Rütbe: %s  (+2 nitelik puanı)" % [p["level"], rank_name()], Color(1, 0.6, 0.2))
		Sfx.play("level_up")
	stats_changed.emit()

## Antrenmanla nitelik gelişimi (kullandıkça gelişir)
func train_stat(stat: String, amount: float) -> void:
	var sx: Dictionary = p["stat_xp"]
	sx[stat] = float(sx.get(stat, 0.0)) + amount
	var need := 20.0 + float(p[stat]) * 8.0
	if sx[stat] >= need:
		sx[stat] -= need
		p[stat] += 1
		notify.emit("%s arttı: %d" % [DB.STAT_TR[stat], p[stat]], Color(0.5, 1, 0.5))
		Sfx.play("stat_up")
		for pk in DB.PERKS:
			if pk["stat"] == stat and int(pk["lv"]) == int(p[stat]):
				banner.emit("YENİ YETENEK: " + String(pk["tr"]).to_upper(), pk["desc"])
	stats_changed.emit()

## Yetenek açık mı (ilgili nitelik gereken düzeyde mi).
func has_perk(id: String) -> bool:
	var pk := DB.perk(id)
	if pk.is_empty() or p.is_empty():
		return false
	return int(p.get(pk["stat"], 0)) >= int(pk["lv"])

func spend_point(stat: String) -> void:
	if p["points"] > 0:
		p["points"] -= 1
		p[stat] += 1
		for pk in DB.PERKS:
			if pk["stat"] == stat and int(pk["lv"]) == int(p[stat]):
				banner.emit("YENİ YETENEK: " + String(pk["tr"]).to_upper(), pk["desc"])
		stats_changed.emit()

func add_money(n: int) -> void:
	p["denarii"] = max(0, int(p["denarii"]) + n)
	if n > 0:
		notify.emit("+%d denarius" % n, Color(1, 0.9, 0.3))
		Sfx.play("coin")
	stats_changed.emit()

func add_trust(n: int) -> void:
	p["trust"] = clampi(int(p["trust"]) + n, 0, 100)
	if n != 0:
		notify.emit(("Doktore'nin güveni +%d" if n > 0 else "Doktore'nin güveni %d") % n, Color(0.6, 0.8, 1) if n > 0 else Color(1, 0.4, 0.4))
	stats_changed.emit()

func add_fame(n: int) -> void:
	p["fame"] = int(p["fame"]) + n
	notify.emit("Şöhret +%d" % n, Color(1, 0.7, 0.9))
	stats_changed.emit()

func change_need(key: String, delta: float) -> void:
	var mx := 100.0
	if key == "hp":
		mx = max_hp()
	elif key == "stamina":
		mx = max_stamina()
	p[key] = clampf(float(p[key]) + delta, 0.0, mx)
	stats_changed.emit()

func buy(id: String) -> String:
	var it := DB.item(id)
	if it.is_empty():
		return "Yok"
	if int(p["level"]) < int(it.get("lv", 1)):
		return "Seviye %d gerekli" % int(it["lv"])
	if int(p["denarii"]) < int(it["price"]):
		return "Yeterli denarius yok"
	var t: String = it["type"]
	if t in ["weapon", "shield", "armor"]:
		if id in p["owned"]:
			return "Zaten sende var"
		p["owned"].append(id)
		p[t] = id
	else:
		var inv: Dictionary = p["inventory"]
		inv[id] = int(inv.get(id, 0)) + 1
	p["denarii"] = int(p["denarii"]) - int(it["price"])
	Sfx.play("coin")
	stats_changed.emit()
	return "OK"

## Doktore'nin seviyeyle verdiği teçhizat: Sv.2 rudis, Sv.3 hasır kalkan. Bekleyen hediye yoksa "".
func gift_pending() -> String:
	var lv := int(p.get("level", 1))
	var owned: Array = p.get("owned", [])
	if lv >= 2 and not "rudis" in owned:
		return "rudis"
	if lv >= 3 and not "wicker" in owned:
		return "wicker"
	return ""

func grant_item(id: String) -> void:
	var it := DB.item(id)
	if it.is_empty():
		return
	if not id in p["owned"]:
		p["owned"].append(id)
	p[it["type"]] = id
	notify.emit("%s kuşanıldı" % it["tr"], Color(0.6, 1, 0.6))
	Sfx.play("equip")
	stats_changed.emit()

func equip(id: String) -> void:
	var it := DB.item(id)
	if id in p["owned"]:
		p[it["type"]] = id
		stats_changed.emit()

func use_item(id: String) -> bool:
	var inv: Dictionary = p["inventory"]
	if int(inv.get(id, 0)) <= 0:
		return false
	var it := DB.item(id)
	inv[id] = int(inv[id]) - 1
	if inv[id] <= 0:
		inv.erase(id)
	if it.has("hunger"):
		change_need("hunger", it["hunger"])
	if it.has("energy"):
		change_need("energy", it["energy"])
	if it.has("heal"):
		change_need("hp", it["heal"])
	Sfx.play("eat" if it["type"] == "food" else "drink")
	notify.emit("%s kullanıldı" % it["tr"], Color(0.8, 1, 0.8))
	return true

# ---------------------------------------------------------------- görevler
func generate_tasks() -> void:
	var keys := DB.TASKS.keys()
	keys.shuffle()
	var tasks: Array = []
	var n := 3 if int(p.get("level", 1)) < 6 else 4
	for i in range(min(n, keys.size())):
		var k: String = keys[i]
		var d: Dictionary = DB.TASKS[k]
		var goal := randi_range(int(d["min"]), int(d["max"]))
		tasks.append({"id": k, "goal": goal, "prog": 0, "done": false, "text": d["tr"] % goal})
	p["tasks"] = tasks
	stats_changed.emit()

func task_progress(id: String, amount: int = 1) -> void:
	for t in p.get("tasks", []):
		if t["id"] == id and not t["done"]:
			t["prog"] = min(int(t["goal"]), int(t["prog"]) + amount)
			if t["prog"] >= t["goal"]:
				t["done"] = true
				var d: Dictionary = DB.TASKS[id]
				Sfx.play("task_done")
				var gain := int(d["xp"]) + int(p["level"]) * 3
				banner.emit("Antrenman Tamamlandı!", "%s   ·   +%d Deneyim" % [t["text"], gain])
				add_xp(gain)
				add_trust(3)
	stats_changed.emit()

func tasks_all_done() -> bool:
	for t in p.get("tasks", []):
		if not t["done"]:
			return false
	return true

# ---------------------------------------------------------------- zaman
func hour() -> float:
	return time_min / 60.0

func time_text() -> String:
	var h := int(time_min / 60.0) % 24
	var m := int(time_min) % 60
	return "%02d:%02d" % [h, m]

func phase() -> String:
	var h := hour()
	if h < 5.0 or h >= 22.0:
		return "night"
	if h < 7.0:
		return "dawn"
	if h < 8.0:
		return "rollcall"
	if h < 12.0:
		return "training"
	if h < 13.0:
		return "meal"
	if h < 18.0:
		return "work"
	if h < 19.0:
		return "supper"
	return "free"

func phase_text() -> String:
	return {"night": "Gece - Uyku", "dawn": "Şafak", "rollcall": "İçtima", "training": "İdman", "meal": "Öğle Yemeği", "work": "Çalışma / Serbest", "supper": "Akşam Yemeği", "free": "Serbest Zaman"}[phase()]

func day_name() -> String:
	return "Gün %d" % int(p.get("day", 1))

func is_tournament_day() -> bool:
	return int(p.get("day", 1)) % 3 == 0

## Gerçek saat (sn): oyun içi süre pencereleri (mükemmel savunma, kombo, anons sırası) bununla
## ölçülür. Movie Maker kaydında (tanıtım videosu) kare saatine bağlanır: kayıt gerçek zamandan
## çok yavaş ilerlese de bu süreler oyunda olduğu gibi kalır.
var _movie := OS.has_feature("movie")
var _movie_clock := 0.0

func clock() -> float:
	return _movie_clock if _movie else Time.get_ticks_msec() / 1000.0

func _process(delta: float) -> void:
	if _movie:
		_movie_clock += delta / maxf(Engine.time_scale, 0.01)
	# ağaç LOD'u (yakın 3B / uzak düzlem) için bakış noktası; gölge geçişinde de aynı kalsın
	var cam := get_viewport().get_camera_3d()
	if cam:
		B.update_lod_view(cam.global_position)
	if get_tree().paused or paused_time or p.is_empty():
		return
	var scene := get_tree().current_scene
	if scene == null or not scene.has_meta("gameplay"):
		return
	time_min += delta * GAME_MINUTES_PER_SEC
	if time_min >= 1440.0:
		time_min -= 1440.0
	var ph := phase()
	if ph != current_phase:
		current_phase = ph
		phase_changed.emit(ph)
	_need_timer += delta
	if _need_timer >= 1.0:
		_need_timer = 0.0
		var gm := GAME_MINUTES_PER_SEC # oyun dakikası / saniye
		p["hunger"] = clampf(p["hunger"] - gm * 0.12, 0, 100) # ~14 saatte biter
		p["bladder"] = clampf(p["bladder"] + gm * 0.11, 0, 100)
		p["energy"] = clampf(p["energy"] - gm * 0.06, 0, 100)
		# açlık: yavaşça can kaybı, ama açlık tek başına bayıltmaz (canın dörtte birinde durur)
		if p["hunger"] <= 0.0 and float(p["hp"]) > max_hp() * 0.25:
			p["hp"] = maxf(max_hp() * 0.25, float(p["hp"]) - 0.25)
		_need_warnings()
		if p["bladder"] >= 100.0:
			p["bladder"] = 20.0
			notify.emit("Kendini tutamadın... Herkes sana gülüyor. (Güven -5)", Color(1, 0.5, 0.3))
			add_trust(-5)
		stats_changed.emit()

## İhtiyaç uyarıları: eşik aşılınca bir kez söylenir; ihtiyaç giderilince yeniden kurulur.
var _warned := {}
const NEED_WARN := [
	["hunger", 25.0, -1, "Karnın guruldıyor. Yemek vaktinde mutfağa git ya da agoradan yiyecek al.", Color(1, 0.8, 0.45)],
	["hunger", 8.0, -1, "Açlıktan dizlerin titriyor! Hemen bir şeyler ye; yoksa canın azalacak.", Color(1, 0.45, 0.35)],
	["bladder", 75.0, 1, "Tuvalete gitmen gerek (Ludus'ta avlunun doğusunda, ahırın yanında).", Color(0.6, 0.9, 1)],
	["bladder", 92.0, 1, "Daha fazla tutamayacaksın! Hemen tuvalete koş!", Color(1, 0.45, 0.35)],
	["energy", 15.0, -1, "Gözlerin kapanıyor. Yatağında dinlen ya da uyu.", Color(0.7, 0.8, 1)],
]

func _need_warnings() -> void:
	for w in NEED_WARN:
		var key: String = "%s_%d" % [w[0], int(w[1])]
		var v := float(p[w[0]])
		var crossed: bool = (v <= w[1]) if int(w[2]) < 0 else (v >= w[1])
		var cleared: bool = (v > w[1] + 8.0) if int(w[2]) < 0 else (v < w[1] - 8.0)
		if crossed and not _warned.get(key, false):
			_warned[key] = true
			notify.emit(w[3], w[4])
			Sfx.play("ui_click", -4.0)
		elif cleared:
			_warned[key] = false

func sleep_until_morning() -> void:
	var slept_hours := fmod(24.0 + 6.0 - hour(), 24.0)
	if slept_hours < 1.0:
		slept_hours = 8.0
	p["day"] = int(p["day"]) + 1
	time_min = 6.0 * 60.0
	p["energy"] = clampf(float(p["energy"]) + slept_hours * 12.0, 0, 100)
	p["hp"] = minf(max_hp(), float(p["hp"]) + slept_hours * 6.0)
	p["hunger"] = maxf(10.0, float(p["hunger"]) - 20.0)
	p["bladder"] = minf(90.0, float(p["bladder"]) + 30.0)
	if not tasks_all_done():
		add_trust(-3)
	rollcall_done_today = false
	generate_tasks()
	day_started.emit(p["day"])
	save_game()
	stats_changed.emit()

# ---------------------------------------------------------------- kayıt
## Güvenli kayıt: önce geçici dosyaya yazılır, eski kayıt .bak olarak saklanır, sonra yer değiştirilir.
## Yazma yarıda kesilse bile (uygulama kapanırsa) geçerli bir kayıt kalır.
func save_game(quiet: bool = false) -> void:
	if p.is_empty():
		return
	if not SaveIO.write_json(SAVE_PATH, {"p": p, "time": time_min, "rollcall": rollcall_done_today, "v": 2}):
		notify.emit("Kayıt yazılamadı!", Color(1, 0.4, 0.3))
		return
	if not quiet:
		notify.emit("Oyun kaydedildi", Color(0.7, 0.7, 0.7))

func has_save() -> bool:
	return SaveIO.exists(SAVE_PATH)

func load_game() -> bool:
	var d := SaveIO.read_json(SAVE_PATH)
	if d.is_empty() or typeof(d.get("p")) != TYPE_DICTIONARY:
		return false
	var defaults := _profile_template("Gladyatör", "trak")
	p = d["p"]
	for k in defaults:
		if not p.has(k):
			p[k] = defaults[k]
	for k in ["level", "xp", "points", "str", "agi", "end", "tec", "denarii", "fame", "trust", "day", "wins", "losses", "spar_wins"]:
		p[k] = int(p[k])
	var up: Dictionary = p.get("upgrades", {})
	for k in up:
		up[k] = clampi(int(up[k]), 0, DB.UPGRADE_MAX)
	for slot in DB.COSMETIC_DEFAULT:
		if not (p["look"] as Dictionary).has(slot):
			p["look"][slot] = DB.COSMETIC_DEFAULT[slot]
	if not DB.CLASSES.has(String(p.get("class", ""))):
		p["class"] = "tiro"
	Meta.apply_pending.call_deferred()
	time_min = float(d.get("time", 400.0))
	rollcall_done_today = bool(d.get("rollcall", false))
	stats_changed.emit()
	return true

func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(settings))
	apply_settings()

func _load_settings() -> void:
	if FileAccess.file_exists(SETTINGS_PATH):
		var d = JSON.parse_string(FileAccess.open(SETTINGS_PATH, FileAccess.READ).get_as_text())
		if typeof(d) == TYPE_DICTIONARY:
			for k in d:
				settings[k] = d[k]
	apply_settings()

func apply_settings() -> void:
	var mi := AudioServer.get_bus_index("Music")
	var si := AudioServer.get_bus_index("SFX")
	if mi >= 0:
		AudioServer.set_bus_volume_db(mi, linear_to_db(maxf(0.001, float(settings["music"]))))
	if si >= 0:
		AudioServer.set_bus_volume_db(si, linear_to_db(maxf(0.001, float(settings["sfx"]))))
	var vi := AudioServer.get_bus_index("Voice")
	if vi >= 0:
		AudioServer.set_bus_volume_db(vi, linear_to_db(maxf(0.001, float(settings.get("voice", 1.0)))))

func quality() -> int:
	return int(settings.get("quality", 1))

# ---------------------------------------------------------------- sahne
func goto_scene(path: String, tag: String = "") -> void:
	crumb("sahne -> %s (%s)" % [path.get_file(), tag])
	Fx.reset()
	spawn_tag = tag
	last_scene = get_tree().current_scene.scene_file_path if get_tree().current_scene else ""
	var tw := create_tween()
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	tw.tween_property(_fade, "color:a", 1.0, 0.35)
	await tw.finished
	get_tree().paused = false
	Voice.clear_narration() # eski sahnenin anonsları yenisinde okunmasın
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	crumb("sahne kuruldu, ilk kare")
	await get_tree().process_frame
	await get_tree().process_frame
	crumb("sahne çiziliyor")
	var tw2 := create_tween()
	tw2.tween_property(_fade, "color:a", 0.0, 0.6)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE

## Altyazı göster; `voiced` ise konuşmacının sesiyle de seslendir. Konuşan sahnedeki bir kişiyse
## ses onun ağzından gelir (uzaktaysa uzaktan, kısık); değilse (anlatıcı, sunucu) arayüz sesi.
func say(speaker: String, text: String, t: float = 4.0, voiced: bool = true) -> void:
	var at := speaker_node(speaker) if voiced else null
	if voiced and at == null:
		# konumsuz söz (sunucu, ipucu): sıraya girer, öncekini kesmez; altyazı söz başlarken çıkar
		Voice.narrate(Voice.voice_for_name(speaker), text, func(dur: float) -> void:
			subtitle.emit(speaker, text, maxf(t, dur + 0.6)))
		return
	subtitle.emit(speaker, text, t)
	if voiced:
		Voice.speak(Voice.voice_for_name(speaker), text, at, 0.5)

## Sahnede bu adla görünen kişi (Doktore, Aşçı Phoebus...) ya da null.
func speaker_node(speaker: String) -> Node3D:
	if speaker == "":
		return null
	var scene := get_tree().current_scene
	if scene == null or not ("npcs" in scene):
		return null
	var npcs = scene.get("npcs")
	if not (npcs is Dictionary):
		return null
	for a in npcs.values():
		if a is Node3D and is_instance_valid(a) and a.is_inside_tree() and String(a.get("display_name")) == speaker:
			return a
	return null

## İlk dövüşte bir kez: yön yıldızının nasıl okunacağı (Doktore'den); ardından yeni teknikler.
func combat_hint() -> void:
	if not bool(p.get("hint_combat", false)):
		p["hint_combat"] = true
		await get_tree().create_timer(2.6).timeout
		var how := "Saldırı düğmesine bas ve parmağını o yana kaydır" if bool(settings.get("touch", is_mobile())) else "Bakışını o yana oynatıp vur"
		say("Doktore", "Nişangâhın etrafına bak: mavi yay rakibin gardı, oraya vurma. %s; altın ok açık yanı gösterince vur! Kırmızı halka yeşile dönünce kalkanı kaldır." % how, 10.0)
		await get_tree().create_timer(11.0).timeout
	if bool(p.get("hint_combat2", false)):
		return
	p["hint_combat2"] = true
	await get_tree().create_timer(3.0).timeout
	say("Doktore", "Yüzüne nişan al: kafaya inen darbe daha çok yaralar, bacağa vurursan topallar. Kalkanın kalkıkken saldırırsan kalkanınla itip gardını kırarsın.", 9.0)
	await get_tree().create_timer(9.5).timeout
	var btn := "El düğmesine" if bool(settings.get("touch", is_mobile())) else "E tuşuna"
	say("Doktore", "Halka turuncu yanarsa kalkan darbesi geliyor: savunma işe yaramaz, kaç! Canı azalmış rakip sersemleyip sendelediğinde İNFAZ ET yazar: o an %s bas, işini bitir." % btn, 9.0)

func toast(text: String, c: Color = Color.WHITE) -> void:
	notify.emit(text, c)

func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
